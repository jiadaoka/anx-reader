import 'dart:math' as math;

import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/models/book.dart';
import 'package:anx_reader/models/reader_search.dart';
import 'package:anx_reader/models/search_result_model.dart';
import 'package:anx_reader/page/book_player/epub_player.dart';
import 'package:anx_reader/providers/reader_search.dart';
import 'package:anx_reader/widgets/reading_page/search/reader_search_result_group.dart';
import 'package:anx_reader/widgets/reading_page/search/reader_search_settings_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ReaderSearchLayer extends ConsumerStatefulWidget {
  const ReaderSearchLayer({
    super.key,
    required this.book,
    required this.epubPlayerKey,
    required this.onClose,
    required this.onResultSelected,
    required this.onHistoryVisibilityChanged,
  });

  final Book book;
  final GlobalKey<EpubPlayerState> epubPlayerKey;
  final VoidCallback onClose;
  final VoidCallback onResultSelected;
  final ValueChanged<bool> onHistoryVisibilityChanged;

  @override
  ConsumerState<ReaderSearchLayer> createState() => ReaderSearchLayerState();
}

class ReaderSearchLayerState extends ConsumerState<ReaderSearchLayer> {
  final TextEditingController _queryController = TextEditingController();
  final ScrollController _resultsScrollController = ScrollController();
  final FocusNode _queryFocusNode = FocusNode();
  bool _historyOpen = false;
  bool _inputHasText = false;

  int get _bookId => widget.book.id;

  @override
  void initState() {
    super.initState();
    _queryController.text = ref.read(readerSearchProvider(_bookId)).query ?? '';
    _inputHasText = _queryController.text.isNotEmpty;
    _queryController.addListener(_handleInputChanged);
  }

  @override
  void dispose() {
    _queryController.removeListener(_handleInputChanged);
    _queryController.dispose();
    _resultsScrollController.dispose();
    _queryFocusNode.dispose();
    super.dispose();
  }

  void _handleInputChanged() {
    final hasText = _queryController.text.isNotEmpty;
    if (hasText == _inputHasText) return;
    setState(() => _inputHasText = hasText);
  }

  void closeHistory() {
    if (!_historyOpen) return;
    setState(() => _historyOpen = false);
    widget.onHistoryVisibilityChanged(false);
  }

  void _openHistory() {
    if (_historyOpen) return;
    FocusScope.of(context).unfocus();
    setState(() => _historyOpen = true);
    widget.onHistoryVisibilityChanged(true);
  }

  void _selectHistory(String query) {
    _queryController.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    closeHistory();
    _queryFocusNode.requestFocus();
  }

  void _submit(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _clearSearch();
      return;
    }
    final settings = ref.read(readerSearchProvider(_bookId)).settings;
    final query = settings.regex ? value : trimmed;
    final notifier = ref.read(readerSearchProvider(_bookId).notifier);
    final requestId = notifier.startSearch(
      rawQuery: value,
      settings: settings,
    );
    _jumpResultsToTop();
    widget.epubPlayerKey.currentState?.startReaderSearch(
      query: query,
      settings: settings,
      requestId: requestId,
    );
  }

  void _clearSearch() {
    _queryController.clear();
    ref.read(readerSearchProvider(_bookId).notifier).clearSearch();
    widget.epubPlayerKey.currentState?.clearReaderSearch();
    _jumpResultsToTop();
    closeHistory();
  }

  void _jumpResultsToTop() {
    if (_resultsScrollController.hasClients) {
      _resultsScrollController.jumpTo(0);
    }
  }

  Future<void> _openSettings() async {
    FocusScope.of(context).unfocus();
    final current = ref.read(readerSearchProvider(_bookId)).settings;
    final result = await showDialog<ReaderSearchSettings>(
      context: context,
      builder: (context) => ReaderSearchSettingsDialog(
        initialSettings: current,
      ),
    );
    if (!mounted || result == null) return;
    ref.read(readerSearchProvider(_bookId).notifier).updateSettings(result);
  }

  void _selectResult(SearchResultSubitemModel subItem) {
    widget.onResultSelected();
    widget.epubPlayerKey.currentState?.goToCfi(subItem.cfi);
  }

  String _scopeLabel(L10n l10n, ReaderSearchScope scope) {
    return switch (scope) {
      ReaderSearchScope.full => l10n.readerSearchScopeFull,
      ReaderSearchScope.forward => l10n.readerSearchScopeForward,
      ReaderSearchScope.backward => l10n.readerSearchScopeBackward,
    };
  }

  String _errorRowText(L10n l10n, String? errorCode) {
    return switch (errorCode) {
      'invalid_regex' => l10n.invalidPattern,
      'current_page_unavailable' => l10n.readerSearchScopeUnavailable,
      _ => l10n.commonError,
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(readerSearchProvider(_bookId));
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    return Listener(
      behavior: HitTestBehavior.opaque,
      child: Material(
        color: theme.scaffoldBackgroundColor,
        child: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  _buildHeader(context, l10n, state),
                  Expanded(child: _buildBody(context, l10n, state)),
                  if (state.errorCode != null)
                    _buildErrorRow(context, l10n, state),
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(context).bottom,
                    ),
                    child: _buildFooter(context, l10n, state),
                  ),
                ],
              ),
            ),
            _buildHistoryLayer(context, l10n, state),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    L10n l10n,
    ReaderSearchState state,
  ) {
    final theme = Theme.of(context);
    final status = _scopeLabel(l10n, state.settings.scope) +
        (state.settings.regex ? ' · ${l10n.regularExpression}' : '');
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              icon: const Icon(Icons.arrow_back),
              onPressed: widget.onClose,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 72),
            child: Text(
              l10n.readerSearchTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    L10n l10n,
    ReaderSearchState state,
  ) {
    final children = <Widget>[];
    if (state.isSearching) {
      children.add(
        LinearProgressIndicator(
          value: state.progress <= 0
              ? null
              : state.progress.clamp(0.0, 1.0).toDouble(),
        ),
      );
    }
    children.add(
      Expanded(child: _buildContent(context, l10n, state)),
    );
    return Column(children: children);
  }

  Widget _buildContent(
    BuildContext context,
    L10n l10n,
    ReaderSearchState state,
  ) {
    switch (state.status) {
      case ReaderSearchStatus.initial:
        return _buildEmptyState(context, l10n);
      case ReaderSearchStatus.error:
        return _buildErrorState(context, l10n, state);
      case ReaderSearchStatus.empty:
        return _buildNoResultsState(context, l10n, state);
      case ReaderSearchStatus.searching:
      case ReaderSearchStatus.results:
        if (state.results.isEmpty) return const SizedBox.shrink();
        return _buildResults(context, state);
    }
  }

  Widget _buildEmptyState(BuildContext context, L10n l10n) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              l10n.readerSearchEmptyPrompt(widget.book.title),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.readerSearchEmptyHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoResultsState(
    BuildContext context,
    L10n l10n,
    ReaderSearchState state,
  ) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 56,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.readerSearchNoResults(state.query ?? ''),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.readerSearchNoResultsHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(
    BuildContext context,
    L10n l10n,
    ReaderSearchState state,
  ) {
    final theme = Theme.of(context);
    final isInvalidRegex = state.errorCode == 'invalid_regex';
    final title = isInvalidRegex
        ? l10n.readerSearchInvalidRegexTitle
        : state.errorCode == 'current_page_unavailable'
            ? l10n.readerSearchScopeUnavailable
            : l10n.commonError;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 56,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (isInvalidRegex) ...[
              const SizedBox(height: 8),
              Text(
                l10n.readerSearchInvalidRegexHint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResults(BuildContext context, ReaderSearchState state) {
    return ListView.builder(
      controller: _resultsScrollController,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      itemCount: state.results.length,
      itemBuilder: (context, index) {
        final result = state.results[index];
        final key = readerSearchGroupKey(result);
        return ReaderSearchResultGroup(
          result: result,
          expanded: !state.collapsedGroups.contains(key),
          onToggle: () {
            ref.read(readerSearchProvider(_bookId).notifier).toggleGroup(key);
          },
          onSelect: _selectResult,
        );
      },
    );
  }

  Widget _buildErrorRow(
    BuildContext context,
    L10n l10n,
    ReaderSearchState state,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Row(
        children: [
          Icon(
            Icons.error_outline,
            size: 16,
            color: theme.colorScheme.error,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _errorRowText(l10n, state.errorCode),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    L10n l10n,
    ReaderSearchState state,
  ) {
    final theme = Theme.of(context);
    final hasError = state.errorCode != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: l10n.readerSearchHistory,
            icon: const Icon(Icons.history),
            onPressed: _openHistory,
          ),
          Expanded(
            child: SizedBox(
              height: 40,
              child: SearchBar(
                controller: _queryController,
                focusNode: _queryFocusNode,
                hintText: l10n.readerSearchPlaceholder,
                leading: const Icon(Icons.search),
                trailing: [
                  if (_inputHasText)
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: _clearSearch,
                    ),
                ],
                elevation: const WidgetStatePropertyAll<double>(0),
                backgroundColor: WidgetStatePropertyAll(
                  hasError
                      ? theme.colorScheme.errorContainer
                      : theme.colorScheme.surfaceContainerHigh,
                ),
                onSubmitted: _submit,
                textInputAction: TextInputAction.search,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.readerSearchSettings,
            icon: const Icon(Icons.tune),
            onPressed: _openSettings,
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryLayer(
    BuildContext context,
    L10n l10n,
    ReaderSearchState state,
  ) {
    final theme = Theme.of(context);
    final width = math.min(MediaQuery.sizeOf(context).width * 0.8, 420.0);
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !_historyOpen,
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedOpacity(
                opacity: _historyOpen ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: closeHistory,
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.3),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: AnimatedSlide(
                offset: _historyOpen ? Offset.zero : const Offset(-1, 0),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: SizedBox(
                  width: width,
                  height: double.infinity,
                  child: Material(
                    color: theme.colorScheme.surface,
                    elevation: 8,
                    child: SafeArea(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.readerSearchHistory,
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '《${widget.book.title}》',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: state.history.isEmpty
                                ? Center(
                                    child: Text(
                                      l10n.readerSearchHistoryEmpty,
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    itemCount: state.history.length,
                                    itemBuilder: (context, index) {
                                      final query = state.history[index];
                                      return ListTile(
                                        title: Text(query),
                                        onTap: () => _selectHistory(query),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
