import 'dart:io';

import 'package:anx_reader/dao/book.dart';
import 'package:anx_reader/enums/chapter_split_method.dart';
import 'package:anx_reader/models/book.dart';
import 'package:anx_reader/models/chapter_split_rule.dart';
import 'package:anx_reader/models/chapter_split_snapshot.dart';
import 'package:anx_reader/service/convert_to_epub/txt/txt_chapter_converter.dart';
import 'package:anx_reader/service/txt_source_store.dart';
import 'package:anx_reader/utils/book_file_name.dart';
import 'package:anx_reader/utils/get_path/get_base_path.dart';
import 'package:anx_reader/utils/log/common.dart';

enum BookReparseFailure {
  /// 没有副本，或副本缺失/不可读。
  sourceUnavailable,

  /// 所选规则一个标题都没命中。
  noChapterMatched,

  /// 所选规则的正则非法。
  ruleInvalid,

  /// 所选规则执行超过限时。
  ruleTimeout,

  /// 转换、写文件或更新记录失败。
  failed,
}

class BookReparseResult {
  const BookReparseResult.success(Book this.book)
      : ok = true,
        failure = null;

  const BookReparseResult.failure(BookReparseFailure this.failure)
      : ok = false,
        book = null;

  final bool ok;
  final Book? book;
  final BookReparseFailure? failure;
}

/// 用所选规则重建一本书的目录：先建后换，失败不碰旧文件。
class BookReparser {
  BookReparser._();

  static Future<BookReparseResult> reparse({
    required Book book,
    required ChapterSplitRule rule,
  }) async {
    final copyPath = book.sourceTxtPath;
    if (!await TxtSourceStore.isUsable(copyPath)) {
      return const BookReparseResult.failure(
        BookReparseFailure.sourceUnavailable,
      );
    }

    TxtConversion conversion;
    try {
      conversion = await TxtChapterConverter.convertWithRule(
        filePath: getBasePath(copyPath!),
        rule: rule,
        title: book.title,
        author: book.author,
      );
    } on TxtNoChapterMatchedException {
      return const BookReparseResult.failure(
        BookReparseFailure.noChapterMatched,
      );
    } on TxtRuleTimeoutException {
      return const BookReparseResult.failure(BookReparseFailure.ruleTimeout);
    } on TxtInvalidRuleException {
      return const BookReparseResult.failure(BookReparseFailure.ruleInvalid);
    } catch (e) {
      AnxLog.severe('BookReparser: failed to convert. $e');
      return const BookReparseResult.failure(BookReparseFailure.failed);
    }

    final relativePath = 'file/${buildBookFileStem(book.title)}.epub';
    final target = File(getBasePath(relativePath));
    final oldFilePath = book.fileFullPath;

    try {
      final directory = target.parent;
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      await File(conversion.epubPath).copy(target.path);
    } catch (e) {
      AnxLog.severe('BookReparser: failed to write the new EPUB. $e');
      await _deleteQuietly(conversion.epubPath);
      return const BookReparseResult.failure(BookReparseFailure.failed);
    }

    final snapshot = ChapterSplitSnapshot.fromRule(rule);
    try {
      await bookDao.updateAfterReparse(
        bookId: book.id,
        filePath: relativePath,
        splitRuleId: rule.id,
        snapshot: snapshot,
      );
    } catch (e) {
      AnxLog.severe('BookReparser: failed to update the book record. $e');
      await _deleteQuietly(target.path);
      await _deleteQuietly(conversion.epubPath);
      return const BookReparseResult.failure(BookReparseFailure.failed);
    }

    if (oldFilePath != target.path) {
      await _deleteQuietly(oldFilePath);
    }
    await _deleteQuietly(conversion.epubPath);

    book.filePath = relativePath;
    book.lastReadPosition = '';
    book.readingPercentage = 0;
    book.splitRuleId = rule.id;
    book.splitSnapshot = snapshot;
    book.splitMethod = ChapterSplitMethod.rule;

    return BookReparseResult.success(book);
  }

  static Future<void> _deleteQuietly(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      AnxLog.warning('BookReparser: failed to delete $path. $e');
    }
  }
}
