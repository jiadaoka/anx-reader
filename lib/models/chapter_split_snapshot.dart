import 'dart:convert';

import 'package:anx_reader/models/chapter_split_rule.dart';

/// 切割一本书时使用的规则快照，与规则库脱离。
///
/// 只用于书籍详情展示和重解析预勾选判断；[matchesRule] 只比较正则与匹配选项，
/// 规则改名不影响预勾选。
class ChapterSplitSnapshot {
  const ChapterSplitSnapshot({
    required this.name,
    required this.pattern,
    required this.caseSensitive,
    required this.multiLine,
  });

  final String name;
  final String pattern;
  final bool caseSensitive;
  final bool multiLine;

  factory ChapterSplitSnapshot.fromRule(ChapterSplitRule rule) {
    return ChapterSplitSnapshot(
      name: rule.name,
      pattern: rule.pattern,
      caseSensitive: rule.caseSensitive,
      multiLine: rule.multiLine,
    );
  }

  bool matchesRule(ChapterSplitRule rule) {
    return pattern == rule.pattern &&
        caseSensitive == rule.caseSensitive &&
        multiLine == rule.multiLine;
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'pattern': pattern,
      'caseSensitive': caseSensitive,
      'multiLine': multiLine,
    };
  }

  factory ChapterSplitSnapshot.fromMap(Map<String, dynamic> map) {
    return ChapterSplitSnapshot(
      name: map['name'] as String? ?? '',
      pattern: map['pattern'] as String? ?? '',
      caseSensitive: map['caseSensitive'] as bool? ?? false,
      multiLine: map['multiLine'] as bool? ?? true,
    );
  }

  String toJson() => jsonEncode(toMap());

  /// 读取数据库里的快照；内容缺失或损坏时按未记录处理。
  static ChapterSplitSnapshot? tryParse(String? json) {
    if (json == null || json.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(json);
      if (decoded is Map) {
        return ChapterSplitSnapshot.fromMap(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
