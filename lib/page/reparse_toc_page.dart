import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/models/book.dart';
import 'package:anx_reader/models/chapter_split_rule.dart';
import 'package:anx_reader/service/book_reparse.dart';
import 'package:anx_reader/service/chapter_split_rule_store.dart';
import 'package:anx_reader/utils/toast/common.dart';
import 'package:anx_reader/widgets/common/container/filled_container.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;

/// 重解析目录：选一条启用规则，确认后重建并替换这本书的 EPUB。
class ReparseTocPage extends StatefulWidget {
  const ReparseTocPage({super.key, required this.book});

  final Book book;

  @override
  State<ReparseTocPage> createState() => _ReparseTocPageState();
}

class _ReparseTocPageState extends State<ReparseTocPage> {
  List<ChapterSplitRule> _rules = const [];
  String? _selectedRuleId;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _rules = ChapterSplitRuleStore.loadEnabled();
    _selectedRuleId = _preselectedRuleId();
  }

  String? _preselectedRuleId() {
    final bookRuleId = widget.book.splitRuleId;
    final snapshot = widget.book.splitSnapshot;
    if (bookRuleId == null || snapshot == null) {
      return null;
    }
    for (final rule in _rules) {
      if (rule.id == bookRuleId && snapshot.matchesRule(rule)) {
        return rule.id;
      }
    }
    return null;
  }

  ChapterSplitRule? get _selectedRule {
    for (final rule in _rules) {
      if (rule.id == _selectedRuleId) {
        return rule;
      }
    }
    return null;
  }

  bool get _canStart => !_running && _selectedRule != null;

  Future<void> _onStart() async {
    final rule = _selectedRule;
    if (rule == null || _running) {
      return;
    }
    final l10n = L10n.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.tocReparseConfirmTitle),
        content: Text(l10n.tocReparseConfirmContent(rule.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _running = true;
    });
    AnxToast.show(l10n.tocReparseRunning);

    final result = await BookReparser.reparse(book: widget.book, rule: rule);
    if (!mounted) {
      return;
    }
    setState(() {
      _running = false;
    });

    if (result.ok) {
      AnxToast.show(L10n.of(context).serviceImportSuccess);
      Navigator.of(context).pop(true);
      return;
    }
    AnxToast.show(_failureMessage(L10n.of(context), result.failure));
  }

  String _failureMessage(L10n l10n, BookReparseFailure? failure) {
    if (failure == BookReparseFailure.noChapterMatched) {
      return l10n.tocReparseNoChapter;
    }
    return l10n.tocReparseFailed;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tocReparse),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              children: [
                _buildBookSummary(context),
                const SizedBox(height: 16),
                Text(
                  l10n.tocReparseRules,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                for (final rule in _rules) _buildRuleOption(context, rule),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _running
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: Text(l10n.commonCancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _canStart ? _onStart : null,
                    child: Text(l10n.tocReparseStart),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookSummary(BuildContext context) {
    final extension =
        path.extension(widget.book.filePath).replaceFirst('.', '').toUpperCase();
    return FilledContainer(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            extension.isEmpty
                ? widget.book.author
                : '${widget.book.author} · $extension',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildRuleOption(BuildContext context, ChapterSplitRule rule) {
    final selected = _selectedRuleId == rule.id;
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _running
              ? null
              : () {
                  setState(() {
                    _selectedRuleId = rule.id;
                  });
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rule.name,
                        style: Theme.of(context).textTheme.titleSmall,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
