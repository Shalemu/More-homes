import '../models/user_model.dart';

class Permissions {
  Permissions._();

  static const String addProperty = 'add_property';
  static const String changeProperty = 'change_property';
  static const String addPropertyFeedback = 'add_propertyfeedback';
  static const String viewPlan = 'view_plan';
  static const String viewInvoice = 'view_invoice';
}

extension UserPermissions on UserModel {
  bool hasPermission(String permission) => permissions.contains(permission);

  bool hasAnyPermission(List<String> permissionList) => permissionList.any(permissions.contains);

  /// Owners / brokers can list properties and receive messages.
  bool get isOwner => hasPermission(Permissions.addProperty);

  bool get canAddProperty => hasPermission(Permissions.addProperty);
}
