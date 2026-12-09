import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/network/api_result.dart';
import '../core/network/paged_list.dart';
import '../models/banner_model.dart';
import '../models/property_model.dart';
import '../services/property_services.dart';

class OwnerSummary {
  final int total;
  final int booked;
  final int available;
  final int views;

  const OwnerSummary({this.total = 0, this.booked = 0, this.available = 0, this.views = 0});

  factory OwnerSummary.fromJson(Map<String, dynamic>? json) => OwnerSummary(
        total: json?['total'] ?? 0,
        booked: json?['booked'] ?? 0,
        available: json?['available'] ?? 0,
        views: json?['views'] ?? 0,
      );
}

class PropertyProvider with ChangeNotifier {
  PropertyProvider() {
    explore = PagedList((page) => _service.fetchProperties(page: page, filter: _filter), notify: notifyListeners);
    mine = PagedList((page) => _service.fetchMyProperties(page: page, status: _myStatus), notify: notifyListeners);
    _loadFavorites();
  }

  final PropertyService _service = PropertyService();

  // ------------------------------------------------------------ explore
  late final PagedList<PropertyModel> explore;
  PropertyFilter _filter = const PropertyFilter();
  PropertyFilter get filter => _filter;

  List<BannerModel> banners = [];

  /// Kept for older widgets reading `properties`.
  List<PropertyModel> get properties => explore.items;
  bool get isLoading => explore.isLoading;

  Future<void> loadExplore() async {
    await Future.wait([explore.refresh(), _loadBanners()]);
  }

  Future<void> applyFilter(PropertyFilter filter) async {
    _filter = filter;
    await explore.refresh();
  }

  Future<void> _loadBanners() async {
    banners = await _service.fetchBanners();
    notifyListeners();
  }

  // ------------------------------------------------------------ my listings
  late final PagedList<PropertyModel> mine;
  OwnerSummary summary = const OwnerSummary();
  String? _myStatus; // null | booked | available
  String? get myStatus => _myStatus;

  Future<void> loadMine({String? status, bool keepStatus = true}) async {
    if (!keepStatus) _myStatus = status;
    await mine.refresh();
    final json = mine.lastResult?.json;
    if (json != null && json['summary'] is Map<String, dynamic>) {
      summary = OwnerSummary.fromJson(json['summary']);
      notifyListeners();
    }
  }

  Future<ApiResult> createProperty(PropertyForm form) async {
    final result = await _service.create(form);
    if (result.success) {
      loadMine();
      explore.refresh();
    }
    return result;
  }

  Future<ApiResult> updateProperty(String uuid, PropertyForm form) async {
    final result = await _service.update(uuid, form);
    if (result.success && result.dataMap != null) {
      final updated = PropertyModel.fromJson(result.dataMap!);
      mine.update((p) => p.uuid == uuid, (_) => updated);
      explore.update((p) => p.uuid == uuid, (_) => updated);
    }
    return result;
  }

  Future<ApiResult> deleteProperty(String uuid) async {
    final result = await _service.delete(uuid);
    if (result.success) {
      mine.remove((p) => p.uuid == uuid);
      explore.remove((p) => p.uuid == uuid);
      _favorites.removeWhere((p) => p.uuid == uuid);
      _saveFavorites();
      loadMine();
    }
    return result;
  }

  Future<ApiResult> toggleBooked(PropertyModel property) async {
    final result = await _service.toggleBooked(property.uuid);
    if (result.success) {
      final booked = result.dataMap?['is_booked'] ?? !property.isBooked;
      mine.update((p) => p.uuid == property.uuid, (p) => p.copyWith(isBooked: booked));
      explore.update((p) => p.uuid == property.uuid, (p) => p.copyWith(isBooked: booked));
      summary = OwnerSummary(
        total: summary.total,
        booked: summary.booked + (booked ? 1 : -1),
        available: summary.available + (booked ? -1 : 1),
        views: summary.views,
      );
      notifyListeners();
    }
    return result;
  }

  Future<PropertyModel?> fetchDetail(String uuid) => _service.fetchDetail(uuid);

  Future<List<String>> fetchFacilities() => _service.fetchFacilities();

  // ------------------------------------------------------------ favourites
  static const _favKey = 'favorite_properties';
  List<PropertyModel> _favorites = [];
  List<PropertyModel> get favorites => List.unmodifiable(_favorites);

  bool isFavorite(PropertyModel property) => _favorites.any((p) => p.uuid == property.uuid);

  void toggleFavorite(PropertyModel property) {
    if (isFavorite(property)) {
      _favorites.removeWhere((p) => p.uuid == property.uuid);
    } else {
      _favorites.insert(0, property);
    }
    notifyListeners();
    _saveFavorites();
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_favKey);
    if (raw == null) return;
    try {
      _favorites = (jsonDecode(raw) as List).whereType<Map<String, dynamic>>().map(PropertyModel.fromJson).toList();
      notifyListeners();
    } catch (_) {
      await prefs.remove(_favKey);
    }
  }

  Future<void> _saveFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_favKey, jsonEncode(_favorites.map((p) => p.toJson()).toList()));
  }

  /// Called on logout.
  void clear() {
    explore.reset();
    mine.reset();
    summary = const OwnerSummary();
    _filter = const PropertyFilter();
    notifyListeners();
  }
}
