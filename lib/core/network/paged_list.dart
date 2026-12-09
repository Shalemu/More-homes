import 'package:flutter/foundation.dart';

import 'api_result.dart';

/// State + logic for an infinitely scrolling, paginated list.
///
/// Providers own one of these per list, call [refresh] / [loadMore] and
/// forward [notify] to `notifyListeners`.
class PagedList<T> {
  PagedList(this._fetch, {required this.notify});

  final Future<PageResult<T>> Function(int page) _fetch;
  final VoidCallback notify;

  List<T> items = [];
  bool isLoading = false; // first page
  bool isLoadingMore = false;
  bool hasMore = true;
  String? error;
  int total = 0;
  ApiResult? lastResult;

  int _page = 0;
  int _generation = 0; // ignore responses from a superseded refresh

  bool get isEmpty => items.isEmpty;
  bool get initialLoading => isLoading && items.isEmpty;

  Future<void> refresh() async {
    final generation = ++_generation;
    isLoading = true;
    error = null;
    notify();

    final result = await _fetch(1);
    if (generation != _generation) return;

    isLoading = false;
    lastResult = result.result;
    if (result.result.success) {
      items = result.items;
      _page = 1;
      hasMore = result.hasNext;
      total = result.total;
    } else {
      error = result.result.message;
      hasMore = false;
    }
    notify();
  }

  Future<void> loadMore() async {
    if (isLoading || isLoadingMore || !hasMore || error != null) return;
    final generation = _generation;
    isLoadingMore = true;
    notify();

    final result = await _fetch(_page + 1);
    if (generation != _generation) return;

    isLoadingMore = false;
    if (result.result.success) {
      items = [...items, ...result.items];
      _page += 1;
      hasMore = result.hasNext;
      total = result.total;
    } else {
      hasMore = false;
    }
    notify();
  }

  void reset() {
    _generation++;
    items = [];
    _page = 0;
    hasMore = true;
    error = null;
    isLoading = false;
    isLoadingMore = false;
    total = 0;
  }

  void update(bool Function(T) test, T Function(T) change) {
    items = [for (final item in items) test(item) ? change(item) : item];
    notify();
  }

  void remove(bool Function(T) test) {
    final before = items.length;
    items = items.where((e) => !test(e)).toList();
    total = (total - (before - items.length)).clamp(0, 1 << 31);
    notify();
  }
}
