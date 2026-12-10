import 'package:timeago/timeago.dart' as timeago;

class FeedbackModel {
  final String uuid;
  final String message;
  final String propertyUuid;
  final String propertyName;
  final String? propertyThumbnail;
  final String senderName;
  final DateTime createdAt;

  FeedbackModel({
    required this.uuid,
    required this.message,
    required this.propertyUuid,
    this.propertyName = '',
    this.propertyThumbnail,
    required this.senderName,
    required this.createdAt,
  });

  factory FeedbackModel.fromJson(Map<String, dynamic> json) {
    return FeedbackModel(
      uuid: json['uuid']?.toString() ?? '',
      message: json['message'] ?? '',
      propertyUuid: json['property_uuid']?.toString() ?? '',
      propertyName: json['property_name'] ?? '',
      propertyThumbnail: json['property_thumbnail'],
      senderName: (json['sender_name'] ?? '').toString().trim().isEmpty ? 'Unknown' : json['sender_name'],
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
    );
  }

  String get createdAtFormatted => timeago.format(createdAt);
}
