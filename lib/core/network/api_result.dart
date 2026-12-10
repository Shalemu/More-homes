/// Parsed form of the backend's standard envelope:
/// `{success, status_code, detail, total_item, data, errors?, pagination?}`.
class ApiResult {
  final bool success;
  final int statusCode;
  final String message;
  final dynamic data;
  final Map<String, dynamic> json;
  final Map<String, dynamic>? errors;
  final Pagination? pagination;

  /// True when the request never reached the server (offline, timeout, DNS...).
  final bool isNetworkError;

  const ApiResult({
    required this.success,
    required this.statusCode,
    required this.message,
    this.data,
    this.json = const {},
    this.errors,
    this.pagination,
    this.isNetworkError = false,
  });

  factory ApiResult.fromResponse(int statusCode, dynamic decoded) {
    final map = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    final ok = statusCode >= 200 && statusCode < 300;
    return ApiResult(
      success: ok,
      statusCode: statusCode,
      message: _message(map, ok),
      data: map.containsKey('data') ? map['data'] : decoded,
      json: map,
      errors: map['errors'] is Map<String, dynamic> ? map['errors'] : null,
      pagination: map['pagination'] is Map<String, dynamic>
          ? Pagination.fromJson(map['pagination'])
          : null,
    );
  }

  factory ApiResult.network(String message) => ApiResult(
        success: false,
        statusCode: 0,
        message: message,
        isNetworkError: true,
      );

  static String _message(Map<String, dynamic> map, bool ok) {
    final raw = map['detail'] ?? map['message'];
    if (raw != null && raw.toString().trim().isNotEmpty) return raw.toString();
    return ok ? 'Success' : 'Something went wrong. Please try again.';
  }

  /// `data` as a list of maps (empty when missing).
  List<Map<String, dynamic>> get dataList {
    final d = data;
    if (d is List) return d.whereType<Map<String, dynamic>>().toList();
    return const [];
  }

  Map<String, dynamic>? get dataMap => data is Map<String, dynamic> ? data : null;
}

class Pagination {
  final int page;
  final int pageSize;
  final int totalPages;
  final int totalItems;
  final bool hasNext;

  const Pagination({
    required this.page,
    required this.pageSize,
    required this.totalPages,
    required this.totalItems,
    required this.hasNext,
  });

  factory Pagination.fromJson(Map<String, dynamic> json) => Pagination(
        page: json['page'] ?? 1,
        pageSize: json['page_size'] ?? 20,
        totalPages: json['total_pages'] ?? 1,
        totalItems: json['total_items'] ?? 0,
        hasNext: json['has_next'] ?? false,
      );
}

/// One loaded page of a paginated endpoint.
class PageResult<T> {
  final List<T> items;
  final Pagination? pagination;
  final ApiResult result;

  const PageResult(this.items, this.pagination, this.result);

  bool get hasNext => pagination?.hasNext ?? false;
  int get total => pagination?.totalItems ?? items.length;
}
