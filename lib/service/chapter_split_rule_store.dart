import 'dart:convert';

import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/models/chapter_split_presets.dart';
import 'package:anx_reader/models/chapter_split_rule.dart';
import 'package:anx_reader/utils/log/common.dart';

/// 目录解析规则库的本地存储。
///
/// 规则只写本机 SharedPreferences，不随 WebDAV 同步；书上的绑定与快照
/// 随书籍记录同步，另一台设备按快照展示。
class ChapterSplitRuleStore {
  ChapterSplitRuleStore._();

  static const String _rulesKey = 'chapterSplitRules';
  static const String _seedVersionKey = 'chapterSplitRulesSeedVersion';
  static const String _legacyCustomRulesKey = 'chapterSplitCustomRules';
  static const String _legacySelectedRuleKey = 'chapterSplitSelectedRuleId';
  static const int _seedVersion = 1;

  /// 启动时调用一次：播种预置规则并消费旧版本遗留的自定义规则。
  ///
  /// 两步都幂等：预置只在规则键不存在时写入，旧键迁完即删除，
  /// 因此重复调用不会产生重复规则，也不会让已删除的规则复活。
  static void ensureReady() {
    _ensureSeeded();
    _migrateLegacyRules();
  }

  static List<ChapterSplitRule> load() {
    ensureReady();
    return _readRules();
  }

  static List<ChapterSplitRule> loadEnabled() {
    return load().where((rule) => rule.enabled).toList(growable: false);
  }

  static ChapterSplitRule? findById(String? id) {
    if (id == null || id.isEmpty) {
      return null;
    }
    for (final rule in load()) {
      if (rule.id == id) {
        return rule;
      }
    }
    return null;
  }

  /// 覆盖保存一条规则；新规则追加到末尾，已有规则保持原位。
  static void saveRule(ChapterSplitRule rule) {
    ensureReady();
    final rules = _sortedByOrder(_readRules());
    final index = rules.indexWhere((existing) => existing.id == rule.id);
    if (index >= 0) {
      rules[index] = rule.copyWith(order: rules[index].order);
    } else {
      rules.add(rule.copyWith(order: rules.length));
    }
    _writeRules(_assignOrder(rules));
  }

  static void deleteRule(String id) {
    ensureReady();
    final rules = _readRules().where((rule) => rule.id != id).toList();
    _writeRules(_assignOrder(_sortedByOrder(rules)));
  }

  static void setEnabled(String id, bool enabled) {
    ensureReady();
    final rules = [
      for (final rule in _sortedByOrder(_readRules()))
        rule.id == id ? rule.copyWith(enabled: enabled) : rule,
    ];
    _writeRules(_assignOrder(rules));
  }

  /// 按给定的 id 顺序重排规则；列表之外的规则追加到末尾。
  static void reorder(List<String> orderedIds) {
    ensureReady();
    final remaining = {for (final rule in _sortedByOrder(_readRules())) rule.id: rule};
    final ordered = <ChapterSplitRule>[];
    for (final id in orderedIds) {
      final rule = remaining.remove(id);
      if (rule != null) {
        ordered.add(rule);
      }
    }
    ordered.addAll(remaining.values);
    _writeRules(_assignOrder(ordered));
  }

  static void _ensureSeeded() {
    final prefs = Prefs().prefs;
    final seededVersion = prefs.getInt(_seedVersionKey);
    if (seededVersion != null && seededVersion >= _seedVersion) {
      return;
    }
    if (!prefs.containsKey(_rulesKey)) {
      _writeRules(_assignOrder(chapterSplitSeedRules));
      AnxLog.info(
          'ChapterSplitRuleStore: seeded ${chapterSplitSeedRules.length} preset rules');
    }
    prefs.setInt(_seedVersionKey, _seedVersion);
  }

  static void _migrateLegacyRules() {
    final prefs = Prefs().prefs;
    if (prefs.containsKey(_legacySelectedRuleKey)) {
      prefs.remove(_legacySelectedRuleKey);
    }
    final raw = prefs.getString(_legacyCustomRulesKey);
    if (raw == null || raw.isEmpty) {
      return;
    }

    List<dynamic> decoded;
    try {
      decoded = jsonDecode(raw) as List<dynamic>;
    } catch (e) {
      AnxLog.warning('ChapterSplitRuleStore: failed to decode legacy rules. $e');
      return;
    }

    final rules = _sortedByOrder(_readRules());
    final existingIds = rules.map((rule) => rule.id).toSet();
    var nextOrder = rules.length;
    for (final entry in decoded) {
      try {
        final legacy =
            ChapterSplitRule.fromMap(Map<String, dynamic>.from(entry as Map));
        if (existingIds.contains(legacy.id)) {
          continue;
        }
        existingIds.add(legacy.id);
        rules.add(legacy.copyWith(enabled: true, order: nextOrder));
        nextOrder += 1;
      } catch (e) {
        AnxLog.warning(
            'ChapterSplitRuleStore: skip invalid legacy rule entry. $e');
      }
    }
    _writeRules(_assignOrder(rules));
    prefs.remove(_legacyCustomRulesKey);
    AnxLog.info('ChapterSplitRuleStore: migrated legacy custom rules');
  }

  static List<ChapterSplitRule> _readRules() {
    final raw = Prefs().prefs.getString(_rulesKey);
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final rules = <ChapterSplitRule>[];
      for (final entry in decoded) {
        try {
          rules.add(ChapterSplitRule.fromMap(
              Map<String, dynamic>.from(entry as Map)));
        } catch (e) {
          AnxLog.warning(
              'ChapterSplitRuleStore: skip invalid rule entry. $e');
        }
      }
      return _sortedByOrder(rules);
    } catch (e) {
      AnxLog.warning('ChapterSplitRuleStore: failed to decode rules. $e');
      return const [];
    }
  }

  static void _writeRules(List<ChapterSplitRule> rules) {
    Prefs().prefs.setString(
      _rulesKey,
      jsonEncode(rules.map((rule) => rule.toMap()).toList()),
    );
  }

  static List<ChapterSplitRule> _sortedByOrder(List<ChapterSplitRule> rules) {
    final indexed = rules.asMap().entries.toList()
      ..sort((a, b) {
        final byOrder = a.value.order.compareTo(b.value.order);
        return byOrder != 0 ? byOrder : a.key.compareTo(b.key);
      });
    return [for (final entry in indexed) entry.value];
  }

  static List<ChapterSplitRule> _assignOrder(List<ChapterSplitRule> rules) {
    return [
      for (var i = 0; i < rules.length; i++) rules[i].copyWith(order: i),
    ];
  }
}
