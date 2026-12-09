import 'dart:convert';
import 'dart:io';

import '../config/backend_apis.dart';
import '../core/network/api_client.dart';
import '../core/network/api_result.dart';
import '../models/banner_model.dart';
import '../models/property_model.dart';

/// Filters understood by `GET homes/properties/`.
class PropertyFilter {
  final String search;
  final String? category;
  final String? type;
  final String? region;
  final double? minPrice;
  final double? maxPrice;
  final String ordering; // newest | oldest | price_asc | price_desc | popular

  const PropertyFilter({
    this.search = '',
    this.category,
    this.type,
    this.region,
    this.minPrice,
    this.maxPrice,
    this.ordering = 'newest',
  });

  bool get hasAdvanced => region != null || minPrice != null || maxPrice != null || ordering != 'newest';

  int get activeCount =>
      [category, type, region, minPrice, maxPrice].where((e) => e != null).length + (ordering != 'newest' ? 1 : 0);

  PropertyFilter copyWith({
    String? search,
    String? Function()? category,
    String? Function()? type,
    String? Function()? region,
    double? Function()? minPrice,
    double? Function()? maxPrice,
    String? ordering,
  }) =>
      PropertyFilter(
        search: search ?? this.search,
        category: category != null ? category() : this.category,
        type: type != null ? type() : this.type,
        region: region != null ? region() : this.region,
        minPrice: minPrice != null ? minPrice() : this.minPrice,
        maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
        ordering: ordering ?? this.ordering,
      );

  Map<String, dynamic> toQuery() => {
        'search': search.trim(),
        'category': category,
        'type': type,
        'region': region,
        'min_price': minPrice?.toStringAsFixed(0),
        'max_price': maxPrice?.toStringAsFixed(0),
        'ordering': ordering,
      };
}

/// Fields sent when creating / updating a property (multipart).
class PropertyForm {
  final String name;
  final String type;
  final String category;
  final String price;
  final String address;
  final String description;
  final String? region;
  final String? district;
  final double? latitude;
  final double? longitude;
  final List<String> facilities;
  final List<PropertyCost> costs;
  final List<File> newImages;

  /// On update: ids of existing images to keep. `null` on create.
  final List<int>? keepImageIds;

  const PropertyForm({
    required this.name,
    required this.type,
    required this.category,
    required this.price,
    required this.address,
    required this.description,
    this.region,
    this.district,
    this.latitude,
    this.longitude,
    this.facilities = const [],
    this.costs = const [],
    this.newImages = const [],
    this.keepImageIds,
  });

  double get total => (double.tryParse(price) ?? 0) + costs.fold<double>(0, (s, c) => s + c.amount);

  Map<String, String> toFields() => {
        'name': name.trim(),
        'type': type,
        'category': category,
        'price': price,
        'total_price': total.toStringAsFixed(2),
        'address': address.trim(),
        'description': description.trim(),
        if (region != null) 'region': region!,
        if (district != null) 'district': district!,
        if (latitude != null) 'latitude': latitude!.toStringAsFixed(7),
        if (longitude != null) 'longitude': longitude!.toStringAsFixed(7),
        'facilities': jsonEncode(facilities.map((f) => {'name': f}).toList()),
        'property_costs': jsonEncode(costs.map((c) => c.toJson()).toList()),
        if (keepImageIds != null) 'keep_image_ids': jsonEncode(keepImageIds),
      };
}

class PropertyService {
  final ApiClient _api = ApiClient.instance;

  Future<PageResult<PropertyModel>> fetchProperties({int page = 1, PropertyFilter filter = const PropertyFilter()}) =>
      _api.page(ApiConstants.properties, PropertyModel.fromJson, page: page, query: filter.toQuery());

  Future<PageResult<PropertyModel>> fetchMyProperties({int page = 1, String? status}) =>
      _api.page(ApiConstants.myProperties, PropertyModel.fromJson, page: page, query: {'status': status});

  Future<PropertyModel?> fetchDetail(String uuid) async {
    final result = await _api.get(ApiConstants.propertyDetail(uuid));
    final map = result.dataMap;
    return result.success && map != null ? PropertyModel.fromJson(map) : null;
  }

  Future<ApiResult> create(PropertyForm form) => _api.multipart(
        'POST',
        ApiConstants.properties,
        fields: form.toFields(),
        files: {'images': form.newImages},
      );

  Future<ApiResult> update(String uuid, PropertyForm form) => _api.multipart(
        'PUT',
        ApiConstants.propertyDetail(uuid),
        fields: form.toFields(),
        files: {'images': form.newImages},
      );

  Future<ApiResult> delete(String uuid) => _api.delete(ApiConstants.propertyDetail(uuid));

  Future<ApiResult> toggleBooked(String uuid, {bool? booked}) =>
      _api.post(ApiConstants.toggleBooked(uuid), body: booked == null ? {} : {'is_booked': booked});

  Future<List<String>> fetchFacilities() async {
    final result = await _api.get(ApiConstants.facilities);
    return result.dataList.map((f) => f['name']?.toString() ?? '').where((n) => n.isNotEmpty).toList();
  }

  Future<List<BannerModel>> fetchBanners() async {
    final result = await _api.get(ApiConstants.banners, auth: false);
    return result.dataList.map(BannerModel.fromJson).where((b) => b.image.isNotEmpty).toList();
  }
}
