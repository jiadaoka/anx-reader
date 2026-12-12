import 'dart:io';

import 'package:anx_reader/enums/chapter_split_method.dart';
import 'package:anx_reader/models/chapter_split_rule.dart';
import 'package:anx_reader/models/chapter_split_snapshot.dart';
import 'package:anx_reader/service/chapter_split_rule_store.dart';
import 'package:anx_reader/service/convert_to_epub/txt/txt_chapter_converter.dart';
import 'package:anx_reader/utils/log/common.dart';
import 'package:path/path.dart' as path;

/// TXT 导入的转换结果：EPUB 文件、解析方式与使用的规则。
class TxtImportOutcome {
  const TxtImportOutcome({
    required this.epubFile,
    required this.matchCount,
    required this.method,
    this.rule,
  });

  final File epubFile;
  final int matchCount;
  final ChapterSplitMethod method;

  /// 命中规则时非空；长度切割兜底时为空。
  final ChapterSplitRule? rule;

  ChapterSplitSnapshot? get snapshot =>
      rule == null ? null : ChapterSplitSnapshot.fromRule(rule!);
}

/// 把导入的 TXT 转成 EPUB：自动选规则、切分并生成文件。
///
/// 没有有效规则、规则整本匹配超时或命中为空时按长度切割兜底。
Future<TxtImportOutcome> convertFromTxt(File file) async {
  final filename = path.basenameWithoutExtension(file.path);

  final titleString =
      RegExp(r'(?<=《)[^》]+').firstMatch(filename)?.group(0) ?? filename;
  final authorString =
      RegExp(r'(?<=作者：).*').firstMatch(filename)?.group(0) ?? 'Unknown';

  final conversion = await TxtChapterConverter.convertAuto(
    filePath: file.path,
    fallbackTitle: filename,
    candidateRules: ChapterSplitRuleStore.loadEnabled(),
    title: titleString,
    author: authorString,
  );

  AnxLog.info(
      'convertFromTxt: $filename, method=${conversion.method.storageValue}, matches=${conversion.matchCount}, rule=${conversion.rule?.name}');

  return TxtImportOutcome(
    epubFile: File(conversion.epubPath),
    matchCount: conversion.matchCount,
    method: conversion.method,
    rule: conversion.rule,
  );
}
