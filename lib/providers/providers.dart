import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api_service.dart';
import '../data/models.dart';

final apiServiceProvider = Provider<ApiService>((ref) => ApiService());

// ---------------------------------------------------------------- search

class SearchState {
  const SearchState({
    this.query = '',
    this.type,
    this.items = const [],
    this.page = 1,
    this.total,
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.error,
    this.searched = false,
  });

  final String query;

  /// null = all, 'movie', or 'series'
  final String? type;
  final List<Work> items;
  final int page;
  final int? total;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final String? error;
  final bool searched;

  SearchState copyWith({
    List<Work>? items,
    int? page,
    int? total,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
  }) =>
      SearchState(
        query: query,
        type: type,
        items: items ?? this.items,
        page: page ?? this.page,
        total: total ?? this.total,
        loading: loading ?? this.loading,
        loadingMore: loadingMore ?? this.loadingMore,
        hasMore: hasMore ?? this.hasMore,
        error: error,
        searched: searched,
      );
}

class SearchNotifier extends Notifier<SearchState> {
  int _ticket = 0; // ignores responses from outdated searches

  @override
  SearchState build() => const SearchState();

  ApiService get _api => ref.read(apiServiceProvider);

  bool _more(int count, int batch, int? total) =>
      batch > 0 && (total == null || count < total);

  Future<void> search(String query, {String? type}) async {
    final q = query.trim();
    final t = ++_ticket;
    if (q.isEmpty) {
      state = SearchState(type: type);
      return;
    }
    state = SearchState(query: q, type: type, loading: true, searched: true);
    try {
      final page = await _api.search(q, type: type);
      if (t != _ticket) return;
      state = SearchState(
        query: q,
        type: type,
        items: page.items,
        total: page.total,
        searched: true,
        hasMore: _more(page.items.length, page.items.length, page.total),
      );
    } on ApiException catch (e) {
      if (t != _ticket) return;
      state = SearchState(query: q, type: type, searched: true, error: e.message);
    }
  }

  Future<void> setType(String? type) async {
    if (state.query.isEmpty) {
      _ticket++;
      state = SearchState(type: type);
    } else {
      await search(state.query, type: type);
    }
  }

  Future<void> loadMore() async {
    final s = state;
    if (s.loading || s.loadingMore || !s.hasMore) return;
    final t = _ticket;
    state = s.copyWith(loadingMore: true);
    try {
      final next = s.page + 1;
      final page = await _api.search(s.query, type: s.type, page: next);
      if (t != _ticket) return;
      final items = [...s.items, ...page.items];
      state = s.copyWith(
        items: items,
        page: next,
        total: page.total ?? s.total,
        loadingMore: false,
        hasMore: _more(items.length, page.items.length, page.total ?? s.total),
      );
    } on ApiException {
      if (t != _ticket) return;
      state = s.copyWith(loadingMore: false, hasMore: false);
    }
  }
}

final searchProvider =
    NotifierProvider<SearchNotifier, SearchState>(SearchNotifier.new);

// ---------------------------------------------------------------- details

/// Argument: (workId, kind) where kind is 'movie', 'series' or null (try both).
final workDetailsProvider =
    FutureProvider.autoDispose.family<List<Work>, (int, String?)>(
  (ref, arg) => ref.read(apiServiceProvider).getWorks(arg.$1, kind: arg.$2),
);

// ---------------------------------------------------------------- episode

final episodeProvider = FutureProvider.autoDispose.family<Episode, int>(
  (ref, id) => ref.read(apiServiceProvider).getEpisode(id),
);
