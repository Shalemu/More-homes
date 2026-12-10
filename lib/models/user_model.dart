class UserModel {
  final String uuid;
  final String firstName;
  final String lastName;
  final String phone;
  final String email;
  final String location;
  final String password; // only used when registering, never stored
  final List<int> groups;
  final List<String> groupNames;
  final List<String> permissions;
  final String? profilePictureUrl;
  final bool verified;

  UserModel({
    required this.uuid,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.email,
    required this.location,
    this.password = '',
    this.groups = const [],
    this.groupNames = const [],
    this.permissions = const [],
    this.profilePictureUrl,
    this.verified = true,
  });

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final f = firstName.isNotEmpty ? firstName[0] : '';
    final l = lastName.isNotEmpty ? lastName[0] : '';
    final value = '$f$l'.toUpperCase();
    return value.isEmpty ? '?' : value;
  }

  String get roleLabel => groupNames.isEmpty ? 'Member' : _title(groupNames.first);

  static String _title(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// Stored locally (never contains the password).
  Map<String, dynamic> toJson() => {
        "uuid": uuid,
        "first_name": firstName,
        "last_name": lastName,
        "phone": phone,
        "email": email,
        "location": location,
        "groups": groups,
        "group_names": groupNames,
        "permissions": permissions,
        "profile_picture_url": profilePictureUrl,
        "verified": verified,
      };

  /// Body for the registration endpoint.
  Map<String, dynamic> toRegisterJson() => {
        "username": email,
        "first_name": firstName,
        "last_name": lastName,
        "phone": phone,
        "email": email,
        "location": location,
        "password": password,
        "groups": groups,
      };

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      uuid: json["uuid"]?.toString() ?? '',
      firstName: json["first_name"] ?? '',
      lastName: json["last_name"] ?? '',
      phone: json["phone"] ?? '',
      email: json["email"] ?? '',
      location: json["location"] ?? '',
      groups: (json["groups"] as List? ?? []).whereType<num>().map((e) => e.toInt()).toList(),
      groupNames: (json["group_names"] as List? ?? []).map((e) => e.toString()).toList(),
      permissions: (json["permissions"] as List? ?? []).map((e) => e.toString()).toList(),
      profilePictureUrl: json["profile_picture_url"] ?? json["profile_image_url"],
      verified: json["verified"] ?? true,
    );
  }
}
