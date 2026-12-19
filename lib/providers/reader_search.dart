import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/models/reader_search.dart';
import 'package:anx_reader/models/search_result_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final readerSearchProvider = StateNotifierProvider.autoDispose
    .family<ReaderSearchNotifier, ReaderSearchState, int>(
  (ref, bookId) => ReaderSearchNotifier(bookId),
);

class ReaderSearchNotifier extends StateNotifier<ReaderSearchState> {
  ReaderSearchNotifier(this.bookId)
      : super(
          ReaderSearchState(
            history: Prefs().getReaderSearchHistory(bookId),
          ),
        );

  final int bookId;
  int _requestCounter = 0;

  int startSearch({
    required String rawQuery,
    required ReaderSearchSettings settings,
  }) {
    final requestId = ++_requestCounter;
    state = state.copyWith(
      settings: settings,
      query: rawQuery,
      results: const [],
      progress: 0,
      status: ReaderSearchStatus.searching,
      errorCode: null,
      requestId: requestId,
      collapsedGroups: const {},
      pendingHistoryQuery: rawQuery,
    );
    return requestId;
  }

  void updateSettings(ReaderSearchSettings settings) {
    state = state.copyWith(settings: settings);
  }

  void onSearchStarted(int requestId) {
    if (requestId != state.requestId) return;
    _recordPendingHistory();
  }

  void onSearchProgress(int requestId, double progress, {bool done = false}) {
    if (requestId != state.requestId) return;
    _recordPendingHistory();
    if (done) {
      state = state.copyWith(
        progress: 1,
        status: state.results.isEmpty
            ? ReaderSearchStatus.empty
            : ReaderSearchStatus.results,
        errorCode: null,
      );
      return;
    }
    state = state.copyWith(progress: progress.clamp(0.0, 1.0).toDouble());
  }

  void onSearchResult(int requestId, SearchResultModel result) {
    if (requestId != state.requestId) return;
    _recordPendingHistory();
    state = state.copyWith(
      results: List<SearchResultModel>.unmodifiable([
        ...state.results,
        result,
      ]),
    );
  }

  void onSearchError(int requestId, String errorCode) {
    if (requestId != state.requestId) return;
    state = state.copyWith(
      results: const [],
      progress: 0,
      status: ReaderSearchStatus.error,
      errorCode: errorCode,
      pendingHistoryQuery: null,
    );
  }

  void toggleGroup(String key) {
    final collapsedGroups = Set<String>.from(state.collapsedGroups);
    if (!collapsedGroups.add(key)) {
      collapsedGroups.remove(key);
    }
    state = state.copyWith(collapsedGroups: Set.unmodifiable(collapsedGroups));
  }

  void clearSearch() {
    state = state.copyWith(
      query: null,
      results: const [],
      progress: 0,
      status: ReaderSearchStatus.initial,
      errorCode: null,
      requestId: 0,
      collapsedGroups: const {},
      pendingHistoryQuery: null,
    );
  }

  void _recordPendingHistory() {
    final query = state.pendingHistoryQuery;
    if (query == null || query.isEmpty) return;
    final history = List<String>.from(state.history)
      ..remove(query)
      ..insert(0, query);
    Prefs().setReaderSearchHistory(bookId, history);
    state = state.copyWith(
      history: List<String>.unmodifiable(history),
      pendingHistoryQuery: null,
    );
  }
}
