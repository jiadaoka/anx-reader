import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/models/reader_search.dart';
import 'package:flutter/material.dart';

class ReaderSearchSettingsDialog extends StatefulWidget {
  const ReaderSearchSettingsDialog({
    super.key,
    required this.initialSettings,
  });

  final ReaderSearchSettings initialSettings;

  @override
  State<ReaderSearchSettingsDialog> createState() =>
      _ReaderSearchSettingsDialogState();
}

class _ReaderSearchSettingsDialogState
    extends State<ReaderSearchSettingsDialog> {
  late ReaderSearchScope _scope;
  late bool _regex;
  late bool _ignoreCase;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialSettings.scope;
    _regex = widget.initialSettings.regex;
    _ignoreCase = widget.initialSettings.ignoreCase;
  }

  void _confirm() {
    Navigator.of(context).pop(
      ReaderSearchSettings(
        scope: _scope,
        regex: _regex,
        ignoreCase: _ignoreCase,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(l10n.readerSearchSettings),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.readerSearchScopeSection, style: textTheme.labelLarge),
            RadioListTile<ReaderSearchScope>(
              value: ReaderSearchScope.full,
              groupValue: _scope,
              onChanged: (value) => setState(() => _scope = value!),
              title: Text(l10n.readerSearchScopeFull),
              subtitle: Text(l10n.readerSearchScopeFullDescription),
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
            RadioListTile<ReaderSearchScope>(
              value: ReaderSearchScope.forward,
              groupValue: _scope,
              onChanged: (value) => setState(() => _scope = value!),
              title: Text(l10n.readerSearchScopeForward),
              subtitle: Text(l10n.readerSearchScopeForwardDescription),
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
            RadioListTile<ReaderSearchScope>(
              value: ReaderSearchScope.backward,
              groupValue: _scope,
              onChanged: (value) => setState(() => _scope = value!),
              title: Text(l10n.readerSearchScopeBackward),
              subtitle: Text(l10n.readerSearchScopeBackwardDescription),
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
            const Divider(),
            SwitchListTile(
              value: _regex,
              onChanged: (value) => setState(() => _regex = value),
              title: Text(l10n.regularExpression),
              subtitle: Text(l10n.readerSearchRegexDescription),
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
            SwitchListTile(
              value: _ignoreCase,
              onChanged: (value) => setState(() => _ignoreCase = value),
              title: Text(l10n.readerSearchIgnoreCase),
              subtitle: Text(l10n.readerSearchIgnoreCaseDescription),
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.readerSearchSettingsNote,
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _confirm,
          child: Text(l10n.commonConfirm),
        ),
      ],
    );
  }
}
