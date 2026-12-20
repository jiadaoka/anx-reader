import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/models/chapter_split_rule.dart';
import 'package:anx_reader/service/chapter_split_rule_store.dart';
import 'package:anx_reader/widgets/common/container/filled_container.dart';
import 'package:flutter/material.dart';

/// 独立的目录解析设置页，规则库直接作为内容展示。
class ChapterSplitRulesPage extends StatelessWidget {
  const ChapterSplitRulesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(L10n.of(context).tocParsing),
      ),
      body: const ChapterSplitRulesView(),
    );
  }
}

/// 规则库：全部规则单列展示，可启停、拖动排序、逐行编辑。
class ChapterSplitRulesView extends StatefulWidget {
  const ChapterSplitRulesView({super.key});

  @override
  State<ChapterSplitRulesView> createState() => _ChapterSplitRulesViewState();
}

class _ChapterSplitRulesViewState extends State<ChapterSplitRulesView> {
  List<ChapterSplitRule> _rules = const [];

  @override
  void initState() {
    super.initState();
    _refreshRules();
  }

  void _refreshRules() {
    setState(() {
      _rules = ChapterSplitRuleStore.load();
    });
  }

  Future<void> _onAddRule() async {
    final result = await Navigator.of(context).push<ChapterSplitRuleEditorResult>(
      MaterialPageRoute(
        builder: (context) => const ChapterSplitRuleEditorPage(),
      ),
    );
    _applyEditorResult(result);
  }

  Future<void> _onEditRule(ChapterSplitRule rule) async {
    final result = await Navigator.of(context).push<ChapterSplitRuleEditorResult>(
      MaterialPageRoute(
        builder: (context) => ChapterSplitRuleEditorPage(rule: rule),
      ),
    );
    _applyEditorResult(result);
  }

  void _applyEditorResult(ChapterSplitRuleEditorResult? result) {
    if (result == null) {
      return;
    }
    if (result.rule != null) {
      ChapterSplitRuleStore.saveRule(result.rule!);
    }
    _refreshRules();
  }

  void _onToggleRule(ChapterSplitRule rule, bool enabled) {
    ChapterSplitRuleStore.setEnabled(rule.id, enabled);
    _refreshRules();
  }

  void _onReorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }
    final ids = _rules.map((rule) => rule.id).toList();
    final moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    ChapterSplitRuleStore.reorder(ids);
    _refreshRules();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ReorderableListView.builder(
            header: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(
                L10n.of(context).chapterSplitting,
                style: TextStyle(color: Theme.of(context).primaryColor),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            itemCount: _rules.length,
            onReorder: _onReorder,
            itemBuilder: (context, index) {
              final rule = _rules[index];
              return _buildRuleRow(context, rule, index);
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _onAddRule,
                icon: const Icon(Icons.add_circle_outline),
                label: Text(L10n.of(context).tocRuleNew),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRuleRow(
    BuildContext context,
    ChapterSplitRule rule,
    int index,
  ) {
    return FilledContainer(
      key: ValueKey(rule.id),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.drag_handle),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rule.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rule.pattern,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontFamily: 'monospace'),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: L10n.of(context).commonEdit,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _onEditRule(rule),
            ),
            Switch(
              value: rule.enabled,
              onChanged: (value) => _onToggleRule(rule, value),
            ),
          ],
        ),
      ),
    );
  }
}

/// 规则配置页的返回结果：保存后的规则；页内删除时为空。
class ChapterSplitRuleEditorResult {
  const ChapterSplitRuleEditorResult.saved(ChapterSplitRule this.rule);

  const ChapterSplitRuleEditorResult.deleted() : rule = null;

  final ChapterSplitRule? rule;
}

/// 规则配置：名称、标题正则与两个匹配选项；不校验正则合法性。
class ChapterSplitRuleEditorPage extends StatefulWidget {
  const ChapterSplitRuleEditorPage({super.key, this.rule});

  final ChapterSplitRule? rule;

  @override
  State<ChapterSplitRuleEditorPage> createState() =>
      _ChapterSplitRuleEditorPageState();
}

class _ChapterSplitRuleEditorPageState
    extends State<ChapterSplitRuleEditorPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _patternController;
  late final String _ruleId;
  late bool _caseSensitive;
  late bool _multiLine;

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    _ruleId = rule?.id ?? 'custom_${DateTime.now().millisecondsSinceEpoch}';
    _nameController = TextEditingController(text: rule?.name ?? '');
    _patternController = TextEditingController(text: rule?.pattern ?? '');
    _caseSensitive = rule?.caseSensitive ?? false;
    _multiLine = rule?.multiLine ?? true;
    _nameController.addListener(_onFieldChanged);
    _patternController.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _patternController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    setState(() {});
  }

  bool get _canSave =>
      _nameController.text.trim().isNotEmpty &&
      _patternController.text.trim().isNotEmpty;

  void _onSave() {
    if (!_canSave) {
      return;
    }
    final existing = widget.rule;
    final rule = ChapterSplitRule(
      id: _ruleId,
      name: _nameController.text.trim(),
      pattern: _patternController.text.trim(),
      caseSensitive: _caseSensitive,
      multiLine: _multiLine,
      enabled: existing?.enabled ?? true,
      order: existing?.order ?? 0,
    );
    Navigator.of(context).pop(ChapterSplitRuleEditorResult.saved(rule));
  }

  Future<void> _onDelete() async {
    final rule = widget.rule;
    if (rule == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(L10n.of(context).tocRuleDeleteTitle),
        content: Text(L10n.of(context).removeRule(rule.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(L10n.of(context).commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(L10n.of(context).commonDelete),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }
    ChapterSplitRuleStore.deleteRule(rule.id);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(const ChapterSplitRuleEditorResult.deleted());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.rule == null
            ? L10n.of(context).tocRuleNew
            : L10n.of(context).tocRuleConfig),
        actions: [
          TextButton(
            onPressed: _canSave ? _onSave : null,
            child: Text(L10n.of(context).commonSave),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            decoration: InputDecoration(
              labelText: L10n.of(context).tocRuleNameLabel,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _patternController,
            maxLines: 4,
            minLines: 2,
            decoration: InputDecoration(
              labelText: L10n.of(context).tocRulePatternLabel,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            value: _caseSensitive,
            onChanged: (value) {
              setState(() {
                _caseSensitive = value;
              });
            },
            title: Text(L10n.of(context).caseSensitive),
            contentPadding: EdgeInsets.zero,
          ),
          SwitchListTile(
            value: _multiLine,
            onChanged: (value) {
              setState(() {
                _multiLine = value;
              });
            },
            title: Text(L10n.of(context).multiLine),
            contentPadding: EdgeInsets.zero,
          ),
          if (widget.rule != null) ...[
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _onDelete,
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                child: Text(L10n.of(context).tocRuleDelete),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
