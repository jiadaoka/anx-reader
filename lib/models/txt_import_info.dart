import 'package:anx_reader/enums/chapter_split_method.dart';
import 'package:anx_reader/models/chapter_split_snapshot.dart';

/// 一次 TXT 导入或替换产生的目录解析信息，随书籍记录落库。
class TxtImportInfo {
  const TxtImportInfo({
    required this.method,
    this.ruleId,
    this.snapshot,
    this.sourceTxtPath,
    this.sourceTxtSize,
  });

  final ChapterSplitMethod method;
  final String? ruleId;
  final ChapterSplitSnapshot? snapshot;

  /// 副本在应用内的相对路径；复制失败时为空。
  final String? sourceTxtPath;
  final int? sourceTxtSize;
}
