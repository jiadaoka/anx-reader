import 'package:anx_reader/models/search_result_model.dart';
import 'package:flutter/foundation.dart';

enum ReaderSearchScope { full, forward, backward }

enum ReaderSearchStatus { initial, searching, results, empty, error }

@immutable
class ReaderSearchSettings {
  const ReaderSearchSettings({
    this.scope = ReaderSearchScope.full,
    this.regex = false,
    this.ignoreCase = true,
  });

  final ReaderSearchScope scope;
  final bool regex;
  final bool ignoreCase;
}

@immutable
class ReaderSearchState {
  const ReaderSearchState({
    this.settings = const ReaderSearchSettings(),
    this.query,
    this.results = const [],
    this.progress = 0,
    this.status = ReaderSearchStatus.initial,
    this.errorCode,
    this.requestId = 0,
    this.collapsedGroups = const {},
    this.history = const [],
    this.pendingHistoryQuery,
  });

  final ReaderSearchSettings settings;
  final String? query;
  final List<SearchResultModel> results;
  final double progress;
  final ReaderSearchStatus status;
  final String? errorCode;
  final int requestId;
  final Set<String> collapsedGroups;
  final List<String> history;
  final String? pendingHistoryQuery;

  bool get isSearching => status == ReaderSearchStatus.searching;

  ReaderSearchState copyWith({
    ReaderSearchSettings? settings,
    Object? query = _noValue,
    List<SearchResultModel>? results,
    double? progress,
    ReaderSearchStatus? status,
    Object? errorCode = _noValue,
    int? requestId,
    Set<String>? collapsedGroups,
    List<String>? history,
    Object? pendingHistoryQuery = _noValue,
  }) {
    return ReaderSearchState(
      settings: settings ?? this.settings,
      query: identical(query, _noValue) ? this.query : query as String?,
      results: results ?? this.results,
      progress: progress ?? this.progress,
      status: status ?? this.status,
      errorCode: identical(errorCode, _noValue)
          ? this.errorCode
          : errorCode as String?,
      requestId: requestId ?? this.requestId,
      collapsedGroups: collapsedGroups ?? this.collapsedGroups,
      history: history ?? this.history,
      pendingHistoryQuery: identical(pendingHistoryQuery, _noValue)
          ? this.pendingHistoryQuery
          : pendingHistoryQuery as String?,
    );
  }
}

const _noValue = Object();
