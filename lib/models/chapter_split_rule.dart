import 'dart:convert';

/// 一条 TXT 目录解析规则。
///
/// [id] 在规则库内唯一，编辑规则时保持不变；[order] 决定展示顺序，
/// 同分时也用它取靠前的规则。
class ChapterSplitRule {
  const ChapterSplitRule({
    required this.id,
    required this.name,
    required this.pattern,
    this.caseSensitive = false,
    this.multiLine = true,
    this.enabled = true,
    this.order = 0,
  });

  final String id;
  final String name;
  final String pattern;
  final bool caseSensitive;
  final bool multiLine;
  final bool enabled;
  final int order;

  /// 编译标题正则；正则非法时抛 [FormatException]。
  RegExp buildRegExp() {
    return RegExp(
      pattern,
      caseSensitive: caseSensitive,
      multiLine: multiLine,
    );
  }

  ChapterSplitRule copyWith({
    String? id,
    String? name,
    String? pattern,
    bool? caseSensitive,
    bool? multiLine,
    bool? enabled,
    int? order,
  }) {
    return ChapterSplitRule(
      id: id ?? this.id,
      name: name ?? this.name,
      pattern: pattern ?? this.pattern,
      caseSensitive: caseSensitive ?? this.caseSensitive,
      multiLine: multiLine ?? this.multiLine,
      enabled: enabled ?? this.enabled,
      order: order ?? this.order,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'pattern': pattern,
      'caseSensitive': caseSensitive,
      'multiLine': multiLine,
      'enabled': enabled,
      'order': order,
    };
  }

  /// 旧版本自定义规则里的 `samples` / `isBuiltin` 不参与解析，直接忽略。
  factory ChapterSplitRule.fromMap(Map<String, dynamic> map) {
    return ChapterSplitRule(
      id: map['id'] as String,
      name: map['name'] as String? ?? '',
      pattern: map['pattern'] as String? ?? '',
      caseSensitive: map['caseSensitive'] as bool? ?? false,
      multiLine: map['multiLine'] as bool? ?? true,
      enabled: map['enabled'] as bool? ?? true,
      order: (map['order'] as num?)?.toInt() ?? 0,
    );
  }

  factory ChapterSplitRule.fromJson(String json) {
    return ChapterSplitRule.fromMap(jsonDecode(json) as Map<String, dynamic>);
  }

  String toJson() => jsonEncode(toMap());
}
