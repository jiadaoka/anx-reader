/// 一本书的目录是怎么得到的。
enum ChapterSplitMethod {
  /// 按规则命中标题切分。
  rule,

  /// 没有可用规则时按固定字符数切分。
  lengthCut;

  /// 写进数据库与规则快照的稳定取值。
  String get storageValue => switch (this) {
        ChapterSplitMethod.rule => 'rule',
        ChapterSplitMethod.lengthCut => 'length_cut',
      };

  static ChapterSplitMethod? fromStorage(String? value) {
    switch (value) {
      case 'rule':
        return ChapterSplitMethod.rule;
      case 'length_cut':
        return ChapterSplitMethod.lengthCut;
      default:
        return null;
    }
  }
}
