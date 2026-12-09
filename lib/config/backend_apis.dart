/// All backend endpoints in one place.
class ApiConstants {
  ApiConstants._();

  static const String host = "http://169.58.200.139:9093";
  static const String baseUrl = "$host/api/v1";

  /// Version control (managed in Django admin -> App versions).
  static const String appVersionConfig = "$host/app-version-config/";

  // Auth
  static const String login = "$baseUrl/auth/login/";
  static const String logout = "$baseUrl/auth/logout/";
  static const String tokenRefresh = "$baseUrl/auth/token/refresh/";
  static const String me = "$baseUrl/auth/me/";
  static const String registration = "$baseUrl/auth/registration/";
  static const String otpVerify = "$baseUrl/auth/otp/verify/";
  static const String otpRequest = "$baseUrl/auth/otp/request/";
  static const String otpRequestForPassword = "$baseUrl/auth/request/reset-token";
  static const String resetPassword = "$baseUrl/auth/reset/user-password";
  static const String changePassword = "$baseUrl/auth/user-change-password";
  static const String roles = "$baseUrl/auth/roles/";
  static const String updateProfile = "$baseUrl/auth/update-profile/";
  static const String deleteAccount = "$baseUrl/auth/delete/";

  // Ads / banners
  static const String banners = "$baseUrl/auth/ads/";

  // Properties
  /// GET: paginated public list (filters via query). POST: create (multipart).
  static const String properties = "$baseUrl/homes/properties/";
  static const String myProperties = "$baseUrl/homes/uploader-properties/";
  static const String facilities = "$baseUrl/homes/facilities/";

  /// GET / PUT (multipart) / DELETE.
  static String propertyDetail(String uuid) => "$baseUrl/homes/properties/$uuid/";
  static String toggleBooked(String uuid) => "$baseUrl/homes/property/$uuid/toggle-booked";

  // Feedback
  static const String propertyFeedback = "$baseUrl/homes/property-feedbacks/";
  static const String ownerFeedback = "$baseUrl/homes/property-owner-feedbacks/";

  // Payment
  static const String checkEligibility =
      "$baseUrl/payment/check-eligibility?subscribe_url=subscribe&invoice_url=invoice";
  static const String plans = "$baseUrl/payment/plans";
  static const String mySubscription = "$baseUrl/payment/subscription/me";
  static const String myInvoices = "$baseUrl/payment/invoices/me";
  static String subscribe(String planUuid) => "$baseUrl/payment/subscribe/$planUuid";
  static String changePlan(String planUuid) => "$baseUrl/payment/changes-subscription/$planUuid";
  static String invoiceDetail(String invoiceId) => "$baseUrl/payment/invoice/$invoiceId";
  static String makePayment(String invoiceId) => "$baseUrl/payment/make-payment/$invoiceId";
}
