import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:html/parser.dart' as html_parser;

const int _maxTxtImageCount = 100;
const int _maxTxtImageBytes = 8 * 1024 * 1024;
const int _maxTxtImageTotalBytes = 32 * 1024 * 1024;
const Duration _networkImageTimeout = Duration(seconds: 5);
const Duration _networkImageTotalBudget = Duration(seconds: 20);

final RegExp _imageTagStart = RegExp(r'<img(?=\s|/|>)', caseSensitive: false);

typedef TxtImageFetcher = Future<Uint8List?> Function(Uri uri, int maxBytes);

String escapeEpubXml(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

class EpubTxtImage {
  const EpubTxtImage({
    required this.id,
    required this.fileName,
    required this.mediaType,
    required this.bytes,
  });

  final String id;
  final String fileName;
  final String mediaType;
  final Uint8List bytes;
}

/// 把 TXT 正文渲染成 XHTML 段落，并把内嵌或可下载的位图收作 EPUB 资源。
class TxtContentRenderer {
  TxtContentRenderer({TxtImageFetcher? fetchImage})
      : _fetchImage = fetchImage ?? _downloadNetworkImage;

  final List<EpubTxtImage> images = [];
  final TxtImageFetcher _fetchImage;
  final Map<String, EpubTxtImage> _networkImages = {};
  final Set<String> _failedNetworkImages = {};
  int _totalImageBytes = 0;
  DateTime? _networkDeadline;

  Future<List<String>> renderParagraphs(String content) async {
    final lines = _splitLines(await _tokenize(content));
    final paragraphs = <String>[];

    for (final line in lines) {
      final runs = _trimLine(line);
      if (runs.isEmpty) continue;

      final hasImage = runs.any((run) => run is _ImageRun);
      final onlyImages = hasImage &&
          runs.every((run) =>
              run is _ImageRun || (run is _TextRun && run.text.trim().isEmpty));

      if (onlyImages) {
        final markup = runs.whereType<_ImageRun>().map(_renderImage).join();
        paragraphs.add('<p class="txt-image">$markup</p>');
        continue;
      }

      final paragraph = StringBuffer('<p>');
      for (final run in runs) {
        if (run is _ImageRun) {
          paragraph.write(_renderImage(run));
        } else if (run is _TextRun) {
          paragraph.write(escapeEpubXml(run.text));
        }
      }
      paragraph.write('</p>');
      paragraphs.add(paragraph.toString());
    }

    return paragraphs;
  }

  Future<List<_TxtRun>> _tokenize(String content) async {
    final runs = <_TxtRun>[];
    var textStart = 0;
    var searchFrom = 0;

    while (searchFrom < content.length) {
      final match = _imageTagStart.allMatches(content, searchFrom).firstOrNull;
      if (match == null) break;

      final tagEnd = _findTagEnd(content, match.end);
      if (tagEnd == null) {
        searchFrom = match.end;
        continue;
      }

      final rawTag = content.substring(match.start, tagEnd + 1);
      final image = await _parseImageTag(rawTag);
      searchFrom = tagEnd + 1;
      if (image == null) continue;

      if (match.start > textStart) {
        runs.add(_TextRun(content.substring(textStart, match.start)));
      }
      runs.add(image);
      textStart = searchFrom;
    }

    if (textStart < content.length) {
      runs.add(_TextRun(content.substring(textStart)));
    }
    return runs;
  }

  Future<_ImageRun?> _parseImageTag(String rawTag) async {
    final fragment = html_parser.parseFragment(rawTag);
    final element = fragment.querySelector('img');
    if (element == null) return null;

    final source = element.attributes['src'];
    if (source == null) return null;

    final alt = element.attributes['alt'] ?? '';
    final decoded = _decodeInlineImage(source);
    if (decoded != null) {
      final image = _registerImage(decoded);
      if (image != null) return _ImageRun(image, alt);
    }

    final uri = _parseNetworkUri(source);
    if (uri == null) return null;

    final image = await _loadNetworkImage(uri);
    if (image == null) return null;
    return _ImageRun(image, alt);
  }

  _DecodedRaster? _decodeInlineImage(String source) {
    if (images.length >= _maxTxtImageCount) return null;

    final value = source.trim();
    if (!value.toLowerCase().startsWith('data:')) return null;

    final comma = value.indexOf(',');
    if (comma < 0) return null;

    final headerParts = value
        .substring(5, comma)
        .split(';')
        .map((part) => part.trim().toLowerCase())
        .toList();
    if (headerParts.isEmpty ||
        !headerParts.first.startsWith('image/') ||
        !headerParts.skip(1).contains('base64')) {
      return null;
    }

    var payload = value.substring(comma + 1);
    if (payload.contains('%')) {
      try {
        payload = Uri.decodeComponent(payload);
      } catch (_) {
        return null;
      }
    }
    payload = payload.replaceAll(RegExp(r'\s+'), '');
    if (payload.isEmpty) return null;

    final byteLimit = _remainingImageBytes();
    if (byteLimit <= 0) return null;

    final maxEncodedLength = ((byteLimit + 2) ~/ 3) * 4;
    if (payload.length > maxEncodedLength) return null;

    final Uint8List bytes;
    try {
      bytes = base64.decode(base64.normalize(payload));
    } catch (_) {
      return null;
    }
    if (bytes.isEmpty || bytes.length > byteLimit) return null;

    final kind = _detectRasterKind(bytes);
    if (kind == null) return null;

    return _DecodedRaster(bytes, kind);
  }

  int _remainingImageBytes() {
    final remainingBytes = _maxTxtImageTotalBytes - _totalImageBytes;
    if (remainingBytes <= 0) return 0;
    return remainingBytes < _maxTxtImageBytes
        ? remainingBytes
        : _maxTxtImageBytes;
  }

  EpubTxtImage? _registerImage(_DecodedRaster decoded) {
    if (images.length >= _maxTxtImageCount ||
        _totalImageBytes + decoded.bytes.length > _maxTxtImageTotalBytes) {
      return null;
    }

    final number = images.length + 1;
    final image = EpubTxtImage(
      id: 'txt-image-$number',
      fileName: 'txt-image-$number.${decoded.kind.extension}',
      mediaType: decoded.kind.mediaType,
      bytes: decoded.bytes,
    );
    images.add(image);
    _totalImageBytes += decoded.bytes.length;
    return image;
  }

  Future<EpubTxtImage?> _loadNetworkImage(Uri uri) async {
    final key = uri.toString();
    final cached = _networkImages[key];
    if (cached != null) return cached;
    if (_failedNetworkImages.contains(key) ||
        images.length >= _maxTxtImageCount) {
      return null;
    }

    final now = DateTime.now();
    final deadline = _networkDeadline ??= now.add(_networkImageTotalBudget);
    if (!now.isBefore(deadline)) return null;

    final byteLimit = _remainingImageBytes();
    if (byteLimit <= 0) return null;

    Uint8List? bytes;
    try {
      bytes = await _fetchImage(uri, byteLimit);
    } catch (_) {
      bytes = null;
    }
    if (bytes == null || bytes.isEmpty || bytes.length > byteLimit) {
      _failedNetworkImages.add(key);
      return null;
    }

    final kind = _detectRasterKind(bytes);
    if (kind == null) {
      _failedNetworkImages.add(key);
      return null;
    }

    final image = _registerImage(_DecodedRaster(bytes, kind));
    if (image == null) {
      _failedNetworkImages.add(key);
      return null;
    }
    _networkImages[key] = image;
    return image;
  }

  String _renderImage(_ImageRun run) {
    final alt = run.alt.isEmpty ? '' : ' alt="${escapeEpubXml(run.alt)}"';
    return '<img src="../images/${run.image.fileName}"$alt />';
  }
}

Uri? _parseNetworkUri(String source) {
  var value = source.trim();
  if (value.startsWith('//')) value = 'https:$value';

  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      (uri.scheme != 'http' && uri.scheme != 'https')) {
    return null;
  }
  return uri;
}

Future<Uint8List?> _downloadNetworkImage(Uri uri, int maxBytes) async {
  final client = HttpClient()..connectionTimeout = _networkImageTimeout;
  try {
    return await _readNetworkImage(client, uri, maxBytes)
        .timeout(_networkImageTimeout);
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

Future<Uint8List?> _readNetworkImage(
  HttpClient client,
  Uri uri,
  int maxBytes,
) async {
  final request = await client.getUrl(uri);
  request.followRedirects = true;
  request.maxRedirects = 5;
  request.headers.set(
    HttpHeaders.acceptHeader,
    'image/webp,image/apng,image/*,*/*;q=0.8',
  );
  final response = await request.close();
  if (response.statusCode < 200 || response.statusCode >= 300) return null;
  if (response.contentLength > maxBytes) return null;

  final builder = BytesBuilder(copy: false);
  var total = 0;
  await for (final chunk in response) {
    total += chunk.length;
    if (total > maxBytes) return null;
    builder.add(chunk);
  }
  return builder.takeBytes();
}

int? _findTagEnd(String source, int start) {
  int? quote;
  for (var index = start; index < source.length; index++) {
    final codeUnit = source.codeUnitAt(index);
    if (quote != null) {
      if (codeUnit == quote) quote = null;
    } else if (codeUnit == 0x22 || codeUnit == 0x27) {
      quote = codeUnit;
    } else if (codeUnit == 0x3e) {
      return index;
    }
  }
  return null;
}

List<List<_TxtRun>> _splitLines(List<_TxtRun> runs) {
  final lines = <List<_TxtRun>>[[]];
  for (final run in runs) {
    if (run is _ImageRun) {
      lines.last.add(run);
    } else if (run is _TextRun) {
      final parts = run.text.split('\n');
      for (var index = 0; index < parts.length; index++) {
        if (index > 0) lines.add([]);
        if (parts[index].isNotEmpty) {
          lines.last.add(_TextRun(parts[index]));
        }
      }
    }
  }
  return lines;
}

List<_TxtRun> _trimLine(List<_TxtRun> line) {
  final runs = List<_TxtRun>.of(line);

  while (runs.isNotEmpty && runs.first is _TextRun) {
    final trimmed = (runs.first as _TextRun).text.trimLeft();
    if (trimmed.isNotEmpty) {
      runs[0] = _TextRun(trimmed);
      break;
    }
    runs.removeAt(0);
  }
  while (runs.isNotEmpty && runs.last is _TextRun) {
    final trimmed = (runs.last as _TextRun).text.trimRight();
    if (trimmed.isNotEmpty) {
      runs[runs.length - 1] = _TextRun(trimmed);
      break;
    }
    runs.removeLast();
  }
  return runs;
}

_RasterKind? _detectRasterKind(Uint8List bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4e &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0d &&
      bytes[5] == 0x0a &&
      bytes[6] == 0x1a &&
      bytes[7] == 0x0a) {
    return _RasterKind.png;
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff) {
    return _RasterKind.jpeg;
  }
  if (bytes.length >= 6 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38 &&
      (bytes[4] == 0x37 || bytes[4] == 0x39) &&
      bytes[5] == 0x61) {
    return _RasterKind.gif;
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return _RasterKind.webp;
  }
  return null;
}

enum _RasterKind {
  png('png', 'image/png'),
  jpeg('jpg', 'image/jpeg'),
  gif('gif', 'image/gif'),
  webp('webp', 'image/webp');

  const _RasterKind(this.extension, this.mediaType);

  final String extension;
  final String mediaType;
}

sealed class _TxtRun {
  const _TxtRun();
}

class _TextRun extends _TxtRun {
  const _TextRun(this.text);

  final String text;
}

class _ImageRun extends _TxtRun {
  const _ImageRun(this.image, this.alt);

  final EpubTxtImage image;
  final String alt;
}

class _DecodedRaster {
  const _DecodedRaster(this.bytes, this.kind);

  final Uint8List bytes;
  final _RasterKind kind;
}
