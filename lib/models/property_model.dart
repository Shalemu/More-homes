import 'package:intl/intl.dart';

class PropertyImage {
  final int? id;
  final String url;

  const PropertyImage({this.id, required this.url});

  factory PropertyImage.fromJson(Map<String, dynamic> json) => PropertyImage(
        id: json['id'] is int ? json['id'] : int.tryParse('${json['id']}'),
        url: (json['image_url'] ?? json['image'] ?? '').toString(),
      );
}

class PropertyCost {
  final String name;
  final double amount;

  const PropertyCost({required this.name, required this.amount});

  factory PropertyCost.fromJson(Map<String, dynamic> json) => PropertyCost(
        name: json['name']?.toString() ?? '',
        amount: double.tryParse('${json['amount']}') ?? 0,
      );

  Map<String, dynamic> toJson() => {'name': name, 'amount': amount.toStringAsFixed(2)};
}

class PropertyModel {
  final String uuid;
  final String name;
  final String type;
  final String address;
  final String price;
  final String maintenance;
  final String? thumbnail;
  final bool isBooked;
  final String description;
  final String totalPrice;
  final String latitude;
  final String longitude;
  final String region;
  final String district;
  final String category;

  final String uploaderName;
  final String uploaderPhone;
  final String uploaderRole;
  final String? uploaderId;
  final String? uploaderImageUrl;

  final List<PropertyImage> gallery;
  final List<String> facilities;
  final List<PropertyCost> costs;
  final double totalCost;
  final int viewCount;
  final bool isOwner;

  final DateTime? createdAt;

  PropertyModel({
    required this.uuid,
    required this.name,
    required this.type,
    required this.address,
    required this.price,
    this.maintenance = "1.00",
    this.thumbnail,
    this.isBooked = false,
    this.description = '',
    this.totalPrice = '',
    this.latitude = '',
    this.longitude = '',
    this.region = '',
    this.district = '',
    required this.category,
    this.uploaderName = '',
    this.uploaderPhone = '',
    this.uploaderRole = '',
    this.uploaderId,
    this.uploaderImageUrl,
    this.gallery = const [],
    this.facilities = const [],
    this.costs = const [],
    this.totalCost = 0.0,
    this.viewCount = 0,
    this.isOwner = false,
    this.createdAt,
  });

  /// Image URLs (kept for screens that only need URLs).
  List<String> get images => gallery.map((e) => e.url).where((u) => u.isNotEmpty).toList();

  String? get cover => thumbnail ?? (images.isNotEmpty ? images.first : null);

  double get priceValue => double.tryParse(price) ?? 0;

  bool get hasLocation => (double.tryParse(latitude) ?? 0) != 0 && (double.tryParse(longitude) ?? 0) != 0;

  String get locationLabel {
    final parts = [district, region].where((e) => e.trim().isNotEmpty).toList();
    return parts.isEmpty ? address : parts.join(', ');
  }

  PropertyModel copyWith({bool? isBooked, int? viewCount}) => PropertyModel(
        uuid: uuid,
        name: name,
        type: type,
        address: address,
        price: price,
        maintenance: maintenance,
        thumbnail: thumbnail,
        isBooked: isBooked ?? this.isBooked,
        description: description,
        totalPrice: totalPrice,
        latitude: latitude,
        longitude: longitude,
        region: region,
        district: district,
        category: category,
        uploaderName: uploaderName,
        uploaderPhone: uploaderPhone,
        uploaderRole: uploaderRole,
        uploaderId: uploaderId,
        uploaderImageUrl: uploaderImageUrl,
        gallery: gallery,
        facilities: facilities,
        costs: costs,
        totalCost: totalCost,
        viewCount: viewCount ?? this.viewCount,
        isOwner: isOwner,
        createdAt: createdAt,
      );

  factory PropertyModel.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> maps(Object? raw) =>
        (raw is List ? raw : const []).whereType<Map<String, dynamic>>().toList();

    return PropertyModel(
      uuid: json['uuid']?.toString() ?? '',
      name: json['name'] ?? '',
      type: json['type'] ?? '',
      address: json['address'] ?? '',
      price: json['price']?.toString() ?? '0',
      maintenance: json['maintenance']?.toString() ?? "1.00",
      thumbnail: json['thumbnail'],
      isBooked: json['is_booked'] ?? false,
      description: json['description'] ?? '',
      totalPrice: json['total_price']?.toString() ?? '',
      latitude: json['latitude']?.toString() ?? '',
      longitude: json['longitude']?.toString() ?? '',
      region: json['region'] ?? '',
      district: json['district'] ?? '',
      category: json['category'] ?? '',
      uploaderName: json['uploader_name'] ?? '',
      uploaderPhone: json['uploader_phone'] ?? '',
      uploaderRole: json['uploader_role'] ?? '',
      uploaderId: json['uploader']?.toString(),
      uploaderImageUrl: json['uploader_image_url'],
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      gallery: maps(json['property_images'] ?? json['images'])
          .map(PropertyImage.fromJson)
          .where((i) => i.url.isNotEmpty)
          .toList(),
      facilities: (json['facilities'] as List? ?? [])
          .map((f) => (f is Map ? f['name'] : f)?.toString() ?? '')
          .where((n) => n.isNotEmpty)
          .toList(),
      costs: maps(json['property_costs']).map(PropertyCost.fromJson).toList(),
      totalCost: double.tryParse('${json['total_cost']}') ?? 0.0,
      viewCount: json['view_count'] ?? 0,
      isOwner: json['is_owner'] ?? false,
    );
  }

  /// Minimal snapshot used to persist favourites locally.
  Map<String, dynamic> toJson() => {
        'uuid': uuid,
        'name': name,
        'type': type,
        'address': address,
        'price': price,
        'thumbnail': cover,
        'is_booked': isBooked,
        'region': region,
        'district': district,
        'category': category,
        'total_cost': totalCost,
        'created_at': createdAt?.toIso8601String(),
      };

  String get formattedUploadTime =>
      createdAt == null ? '' : DateFormat('dd MMM yyyy, hh:mm a').format(createdAt!.toLocal());
}
