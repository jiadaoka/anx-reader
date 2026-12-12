import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:anx_reader/enums/chapter_split_method.dart';
import 'package:anx_reader/models/chapter_split_rule.dart';
import 'package:anx_reader/service/convert_to_epub/create_epub.dart';
import 'package:anx_reader/service/convert_to_epub/section.dart';
import 'package:anx_reader/utils/get_path/get_temp_dir.dart';
import 'package:charset/charset.dart';

/// 自动选规则时只读文件的前 512000 字节。
const int kTxtSampleByteLength = 512000;

/// 没有可用规则时按 2 万字符分块。
const int _fallbackChunkLength = 20000;

/// 单条正则的执行上限；超时即放弃该条规则。
const Duration kTxtRuleTimeout = Duration(seconds: 2);

/// 转换整体兜底上限，只用于避免 isolate 静默退出时永久挂起。
const Duration _buildTimeout = Duration(minutes: 10);

const String _errorEncoding = 'encoding';
const String _errorInvalidPattern = 'invalid_pattern';

const List<String> _txtEncodings = [
  'utf8',
  'gbk',
  'latin1',
  'utf16',
  'utf32',
];

const String _garbledPattern =
    r'Õ|Ê|�|Ç|³|¾|Ð|Ó|Î|Á|É|�|Ã|Ä|Å|Æ|Ë|Ì|Í|Ï|Ò|Ó|Ô|Õ|Ö|Ù|Ú|Û|Ü|Ý|à|á|â|ã|ä|å|æ|è|é|ê|ë|ì|í|î|ï|ð|ñ|ò|ó|ô|õ|ö|ù|ú|û|ü|ý|ÿ|\x00-\x1F\x7F|｡｢｣､･ｦｧｨｩｪｫｬｭｮｯｰｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ|€|�';

/// 一次 TXT 转换的结果。
class TxtConversion {
  const TxtConversion({
    required this.epubPath,
    required this.matchCount,
    required this.method,
    this.rule,
  });

  final String epubPath;

  /// 命中的标题数；长度切割时为 0。
  final int matchCount;

  final ChapterSplitMethod method;
  final ChapterSplitRule? rule;
}

class TxtEncodingUnsupportedException implements Exception {
  const TxtEncodingUnsupportedException();

  @override
  String toString() => 'Convert: failed to detect the TXT encoding';
}

class TxtNoChapterMatchedException implements Exception {
  const TxtNoChapterMatchedException();

  @override
  String toString() => 'Convert: the rule matched no chapter headings';
}

class TxtRuleTimeoutException implements Exception {
  const TxtRuleTimeoutException();

  @override
  String toString() => 'Convert: the rule timed out';
}

class TxtInvalidRuleException implements Exception {
  const TxtInvalidRuleException();

  @override
  String toString() => 'Convert: the rule is not a valid regular expression';
}

class TxtConversionFailedException implements Exception {
  const TxtConversionFailedException([this.message]);

  final String? message;

  @override
  String toString() => 'Convert: ${message ?? 'failed to convert the TXT'}';
}

/// TXT 目录解析：在后台 isolate 里做编码识别、规则评分、切分与 EPUB 生成。
class TxtChapterConverter {
  TxtChapterConverter._();

  /// 导入：在样本上给所有启用规则评分，取最优后按整本切分。
  ///
  /// 没有有效规则、整本匹配超时或命中为空时按长度切割兜底。
  static Future<TxtConversion> convertAuto({
    required String filePath,
    required String fallbackTitle,
    required List<ChapterSplitRule> candidateRules,
    required String title,
    required String author,
  }) async {
    final cacheDirPath = (await getAnxTempDir()).path;
    final sample = await _readSample(filePath);

    ChapterSplitRule? bestRule;
    _RuleScore? bestScore;
    for (final rule in _orderedRules(candidateRules)) {
      final ranges = await _matchSample(sample.text, rule);
      if (ranges == null) {
        continue;
      }
      final score = _score(sample.text, ranges);
      if (!score.isValid) {
        continue;
      }
      if (bestScore == null || score.isBetterThan(bestScore)) {
        bestScore = score;
        bestRule = rule;
      }
    }

    if (bestRule != null) {
      final outcome = await _matchFile(filePath, sample.encoding, bestRule);
      if (outcome.ranges != null && outcome.ranges!.isNotEmpty) {
        final epubPath = await _buildEpub(
          filePath: filePath,
          encoding: sample.encoding,
          ranges: outcome.ranges!,
          title: title,
          author: author,
          cacheDirPath: cacheDirPath,
          fallbackTitle: fallbackTitle,
        );
        return TxtConversion(
          epubPath: epubPath,
          matchCount: outcome.ranges!.length ~/ 2,
          method: ChapterSplitMethod.rule,
          rule: bestRule,
        );
      }
    }

    final epubPath = await _buildEpub(
      filePath: filePath,
      encoding: sample.encoding,
      ranges: const [],
      title: title,
      author: author,
      cacheDirPath: cacheDirPath,
      fallbackTitle: fallbackTitle,
    );
    return TxtConversion(
      epubPath: epubPath,
      matchCount: 0,
      method: ChapterSplitMethod.lengthCut,
    );
  }

  /// 重解析：按指定规则切分；命中为空、正则非法或超时都抛异常，不兜底。
  static Future<TxtConversion> convertWithRule({
    required String filePath,
    required ChapterSplitRule rule,
    required String title,
    required String author,
  }) async {
    final cacheDirPath = (await getAnxTempDir()).path;
    final sample = await _readSample(filePath);
    final outcome = await _matchFile(filePath, sample.encoding, rule);
    if (outcome.invalidPattern) {
      throw const TxtInvalidRuleException();
    }
    if (outcome.timedOut) {
      throw const TxtRuleTimeoutException();
    }
    final ranges = outcome.ranges;
    if (ranges == null) {
      throw const TxtConversionFailedException();
    }
    if (ranges.isEmpty) {
      throw const TxtNoChapterMatchedException();
    }
    final epubPath = await _buildEpub(
      filePath: filePath,
      encoding: sample.encoding,
      ranges: ranges,
      title: title,
      author: author,
      cacheDirPath: cacheDirPath,
      fallbackTitle: title,
    );
    return TxtConversion(
      epubPath: epubPath,
      matchCount: ranges.length ~/ 2,
      method: ChapterSplitMethod.rule,
      rule: rule,
    );
  }

  static List<ChapterSplitRule> _orderedRules(List<ChapterSplitRule> rules) {
    final ordered = List<ChapterSplitRule>.from(rules);
    ordered.sort((a, b) => a.order.compareTo(b.order));
    return ordered;
  }

  static Future<_TxtSample> _readSample(String filePath) async {
    final result = await _runIsolate(
      _sampleEntry,
      [filePath],
      timeout: const Duration(seconds: 30),
    );
    if (result.timedOut) {
      throw const TxtConversionFailedException('sample timeout');
    }
    if (result.error != null) {
      if (result.error.toString() == _errorEncoding) {
        throw const TxtEncodingUnsupportedException();
      }
      throw TxtConversionFailedException(result.error.toString());
    }
    final value = result.value as List<Object?>;
    return _TxtSample(value[0] as String, value[1] as String);
  }

  static Future<List<int>?> _matchSample(
    String sample,
    ChapterSplitRule rule,
  ) async {
    final result = await _runIsolate(
      _matchSampleEntry,
      [sample, rule.pattern, rule.caseSensitive, rule.multiLine],
      timeout: kTxtRuleTimeout,
    );
    if (result.timedOut || result.error != null) {
      return null;
    }
    return (result.value as List).cast<int>();
  }

  static Future<_FileMatchOutcome> _matchFile(
    String filePath,
    String encoding,
    ChapterSplitRule rule,
  ) async {
    final result = await _runIsolate(
      _matchFileEntry,
      [filePath, encoding, rule.pattern, rule.caseSensitive, rule.multiLine],
      timeout: kTxtRuleTimeout,
      startupTimeout: const Duration(minutes: 2),
      countTimeoutAfterStart: true,
    );
    if (result.timedOut) {
      return const _FileMatchOutcome(timedOut: true);
    }
    if (result.error != null) {
      return _FileMatchOutcome(
        invalidPattern: result.error.toString() == _errorInvalidPattern,
      );
    }
    return _FileMatchOutcome(ranges: (result.value as List).cast<int>());
  }

  static Future<String> _buildEpub({
    required String filePath,
    required String encoding,
    required List<int> ranges,
    required String title,
    required String author,
    required String cacheDirPath,
    required String fallbackTitle,
  }) async {
    final result = await _runIsolate(
      _buildEntry,
      [
        filePath,
        encoding,
        ranges,
        title,
        author,
        cacheDirPath,
        fallbackTitle,
      ],
      timeout: _buildTimeout,
    );
    if (result.timedOut) {
      throw const TxtConversionFailedException('build timeout');
    }
    if (result.error != null) {
      throw TxtConversionFailedException(result.error.toString());
    }
    return result.value as String;
  }

  static _RuleScore _score(String sample, List<int> flatRanges) {
    final matches = flatRanges.length ~/ 2;
    var shortBodies = 0;
    for (var i = 1; i < matches; i++) {
      final previousEnd = flatRanges[(i - 1) * 2 + 1];
      final currentStart = flatRanges[i * 2];
      if (currentStart <= previousEnd) {
        continue;
      }
      final body = sample.substring(previousEnd, currentStart).trim();
      if (body.runes.length < 100) {
        shortBodies += 1;
      }
    }
    return _RuleScore(matches, shortBodies);
  }
}

class _TxtSample {
  const _TxtSample(this.encoding, this.text);

  final String encoding;
  final String text;
}

class _RuleScore {
  const _RuleScore(this.matches, this.shortBodies);

  final int matches;
  final int shortBodies;

  /// 有效规则至少命中 2 个标题，且命中数不少于短正文次数的 3 倍。
  bool get isValid => matches >= 2 && matches >= shortBodies * 3;

  bool isBetterThan(_RuleScore other) {
    if (matches != other.matches) {
      return matches > other.matches;
    }
    return shortBodies < other.shortBodies;
  }
}

class _FileMatchOutcome {
  const _FileMatchOutcome({
    this.ranges,
    this.timedOut = false,
    this.invalidPattern = false,
  });

  final List<int>? ranges;
  final bool timedOut;
  final bool invalidPattern;
}

class _ChapterMatch {
  const _ChapterMatch(this.start, this.end);

  final int start;
  final int end;
}

class _IsolateResult {
  const _IsolateResult({this.value, this.error, this.timedOut = false});

  final Object? value;
  final Object? error;
  final bool timedOut;
}

Future<_IsolateResult> _runIsolate(
  void Function(List<Object?>) entry,
  List<Object?> args, {
  Duration? timeout,
  Duration? startupTimeout,
  bool countTimeoutAfterStart = false,
}) async {
  final receivePort = ReceivePort();
  final errorPort = ReceivePort();
  final exitPort = ReceivePort();
  final completer = Completer<_IsolateResult>();

  Isolate? isolate;
  Timer? timer;
  Timer? startupTimer;

  void complete(_IsolateResult result) {
    if (!completer.isCompleted) {
      completer.complete(result);
    }
  }

  void startRuleTimer() {
    if (timer != null || timeout == null) {
      return;
    }
    timer = Timer(timeout, () {
      isolate?.kill(priority: Isolate.immediate);
      complete(const _IsolateResult(timedOut: true));
    });
  }

  receivePort.listen((message) {
    if (message is! Map) {
      return;
    }
    if (countTimeoutAfterStart && message['started'] == true) {
      startupTimer?.cancel();
      startRuleTimer();
      return;
    }
    complete(_IsolateResult(value: message['ok'], error: message['error']));
  });
  errorPort.listen((message) {
    complete(_IsolateResult(error: message));
  });
  exitPort.listen((_) {
    // 先给正常结果留出送达时间，再判定为异常退出。
    Future<void>.delayed(const Duration(milliseconds: 20), () {
      complete(const _IsolateResult(error: 'isolate exited without result'));
    });
  });

  try {
    isolate = await Isolate.spawn(
      entry,
      [receivePort.sendPort, args],
      onError: errorPort.sendPort,
      onExit: exitPort.sendPort,
    );
  } catch (e) {
    receivePort.close();
    errorPort.close();
    exitPort.close();
    return _IsolateResult(error: e);
  }

  if (countTimeoutAfterStart) {
    if (startupTimeout != null) {
      startupTimer = Timer(startupTimeout, () {
        isolate?.kill(priority: Isolate.immediate);
        complete(const _IsolateResult(error: 'isolate startup timeout'));
      });
    }
  } else {
    startRuleTimer();
  }

  final result = await completer.future;
  timer?.cancel();
  startupTimer?.cancel();
  receivePort.close();
  errorPort.close();
  exitPort.close();
  isolate?.kill(priority: Isolate.immediate);
  return result;
}

void _sampleEntry(List<Object?> message) {
  final sendPort = message[0] as SendPort;
  final args = message[1] as List<Object?>;
  final filePath = args[0] as String;
  try {
    final handle = File(filePath).openSync();
    final length = handle.lengthSync();
    final readLength =
        length > kTxtSampleByteLength ? kTxtSampleByteLength : length;
    final bytes = handle.readSync(readLength);
    handle.closeSync();

    final encoding = _detectEncoding(bytes);
    if (encoding == null) {
      sendPort.send({'error': _errorEncoding});
      return;
    }
    final text = _decodeSample(
      bytes,
      encoding,
      truncated: length > kTxtSampleByteLength,
    );
    sendPort.send({
      'ok': [encoding, text],
    });
  } catch (e) {
    sendPort.send({'error': e.toString()});
  }
}

void _matchSampleEntry(List<Object?> message) {
  final sendPort = message[0] as SendPort;
  final args = message[1] as List<Object?>;
  final sample = args[0] as String;
  final pattern = args[1] as String;
  final caseSensitive = args[2] as bool;
  final multiLine = args[3] as bool;
  try {
    final regexp = RegExp(
      pattern,
      caseSensitive: caseSensitive,
      multiLine: multiLine,
    );
    final ranges = <int>[];
    for (final match in regexp.allMatches(sample)) {
      ranges.add(match.start);
      ranges.add(match.end);
    }
    sendPort.send({'ok': ranges});
  } catch (e) {
    sendPort.send({
      'error': e is FormatException ? _errorInvalidPattern : e.toString(),
    });
  }
}

void _matchFileEntry(List<Object?> message) {
  final sendPort = message[0] as SendPort;
  final args = message[1] as List<Object?>;
  final filePath = args[0] as String;
  final encoding = args[1] as String;
  final pattern = args[2] as String;
  final caseSensitive = args[3] as bool;
  final multiLine = args[4] as bool;
  try {
    final content = _decodeBytes(
      File(filePath).readAsBytesSync(),
      encoding,
      allowMalformed: true,
    );
    // 读文件与解码不计入「单条正则 2 秒」；从这里开始计时。
    sendPort.send({'started': true});
    final regexp = RegExp(
      pattern,
      caseSensitive: caseSensitive,
      multiLine: multiLine,
    );
    final ranges = <int>[];
    for (final match in regexp.allMatches(content)) {
      ranges.add(match.start);
      ranges.add(match.end);
    }
    sendPort.send({'ok': ranges});
  } catch (e) {
    sendPort.send({
      'error': e is FormatException ? _errorInvalidPattern : e.toString(),
    });
  }
}

void _buildEntry(List<Object?> message) {
  unawaited(_buildAsync(message));
}

Future<void> _buildAsync(List<Object?> message) async {
  final sendPort = message[0] as SendPort;
  final args = message[1] as List<Object?>;
  final filePath = args[0] as String;
  final encoding = args[1] as String;
  final ranges = (args[2] as List).cast<int>();
  final title = args[3] as String;
  final author = args[4] as String;
  final cacheDirPath = args[5] as String;
  final fallbackTitle = args[6] as String;
  try {
    final content = _decodeBytes(
      File(filePath).readAsBytesSync(),
      encoding,
      allowMalformed: true,
    );
    final sections = ranges.isEmpty
        ? _fallbackSections(fallbackTitle, content)
        : _buildSections(content: content, ranges: ranges);
    final epub = await createEpub(
      title,
      author,
      sections,
      cacheDirPath: cacheDirPath,
    );
    sendPort.send({'ok': epub.path});
  } catch (e) {
    sendPort.send({'error': e.toString()});
  }
}

String? _detectEncoding(List<int> bytes) {
  final probe = bytes.length > kTxtSampleByteLength
      ? bytes.sublist(0, kTxtSampleByteLength)
      : bytes;
  for (final encoding in _txtEncodings) {
    try {
      final content = _decodeBytes(probe, encoding, allowMalformed: true);
      if (!_looksGarbled(content)) {
        return encoding;
      }
    } catch (_) {
      continue;
    }
  }
  return null;
}

bool _looksGarbled(String content) {
  final sample =
      content.length > 500 ? content.substring(0, 500) : content;
  if (sample.isEmpty) {
    return false;
  }
  final garbledCount = RegExp(_garbledPattern).allMatches(sample).length;
  return garbledCount / sample.length > 20 / 500;
}

String _decodeSample(
  List<int> bytes,
  String encoding, {
  required bool truncated,
}) {
  final content = _decodeBytes(bytes, encoding, allowMalformed: true);
  if (!truncated) {
    return content;
  }
  final lastLineBreak = content.lastIndexOf('\n');
  if (lastLineBreak > 0) {
    return content.substring(0, lastLineBreak);
  }
  return content;
}

String _decodeBytes(
  List<int> bytes,
  String encoding, {
  bool allowMalformed = false,
}) {
  switch (encoding) {
    case 'utf8':
      return utf8.decode(bytes, allowMalformed: allowMalformed);
    case 'gbk':
      return gbk.decode(bytes, allowMalformed: allowMalformed);
    case 'latin1':
      return latin1.decode(bytes);
    case 'utf16':
      return utf16.decode(bytes);
    case 'utf32':
      return utf32.decode(bytes);
  }
  throw ArgumentError.value(encoding, 'encoding');
}

List<Section> _buildSections({
  required String content,
  required List<int> ranges,
}) {
  final sections = <Section>[];
  const level = 1;
  final matches = <_ChapterMatch>[
    for (var i = 0; i < ranges.length; i += 2)
      _ChapterMatch(ranges[i], ranges[i + 1]),
  ];
  final firstStart = matches.first.start;
  if (firstStart > 0) {
    final intro = content.substring(0, firstStart).trim();
    if (intro.isNotEmpty) {
      sections.add(Section('前言', intro, level));
    }
  }
  for (var i = 0; i < matches.length; i++) {
    final match = matches[i];
    final title = content.substring(match.start, match.end).trim();
    final startPos = match.end;
    final endPos =
        i + 1 < matches.length ? matches[i + 1].start : content.length;
    final body = content.substring(startPos, endPos).trim();
    sections.add(Section(
      title.isEmpty ? 'Chapter ${i + 1}' : title,
      body,
      level,
    ));
  }
  return sections;
}

List<Section> _fallbackSections(String filename, String content) {
  final sections = <Section>[];
  const level = 1;
  if (content.length <= _fallbackChunkLength) {
    sections.add(Section(filename, content.trim(), level));
    return sections;
  }

  var startIndex = 0;
  while (startIndex < content.length) {
    final endIndex = startIndex + _fallbackChunkLength;
    if (endIndex >= content.length) {
      sections.add(Section(
        'No.${sections.length + 1}',
        content.substring(startIndex).trim(),
        level,
      ));
      break;
    }

    final nextNewline = content.indexOf('\n', endIndex);
    final chapterEndIndex =
        nextNewline == -1 ? content.length : math.min(nextNewline, content.length);

    sections.add(Section(
      'No.${sections.length + 1}',
      content.substring(startIndex, chapterEndIndex).trim(),
      level,
    ));
    startIndex = chapterEndIndex + 1;
  }

  return sections;
}
