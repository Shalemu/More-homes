import '../config/backend_apis.dart';
import '../core/network/api_client.dart';
import '../core/network/api_result.dart';
import '../models/invoice_model.dart';
import '../models/plans_model.dart';

/// Result of `check-eligibility`: what to do when the user taps "contact owner".
enum ContactAccess { allowed, needsPlan, needsPayment, error }

class EligibilityResult {
  final ContactAccess access;
  final String message;

  const EligibilityResult(this.access, this.message);
}

class SubscriptionStatus {
  final bool paymentModeOn;
  final SubscriptionModel? subscription;
  final InvoiceModel? pendingInvoice;

  const SubscriptionStatus({required this.paymentModeOn, this.subscription, this.pendingInvoice});
}

class PaymentService {
  final ApiClient _api = ApiClient.instance;

  Future<List<PlanModel>> getPlans() async {
    final result = await _api.get(ApiConstants.plans);
    if (!result.success) throw Exception(result.message);
    return result.dataList.map(PlanModel.fromJson).toList();
  }

  Future<SubscriptionStatus?> mySubscription() async {
    final result = await _api.get(ApiConstants.mySubscription);
    final data = result.dataMap;
    if (!result.success || data == null) return null;
    return SubscriptionStatus(
      paymentModeOn: data['payment_mode_on'] ?? true,
      subscription: data['subscription'] is Map<String, dynamic>
          ? SubscriptionModel.fromJson(data['subscription'])
          : null,
      pendingInvoice: data['pending_invoice'] is Map<String, dynamic>
          ? InvoiceModel.fromJson(data['pending_invoice'])
          : null,
    );
  }

  Future<EligibilityResult> checkEligibility() async {
    final result = await _api.get(ApiConstants.checkEligibility);
    final json = result.json;
    if (result.isNetworkError) return EligibilityResult(ContactAccess.error, result.message);
    if (json['can_open_contact'] == true) return const EligibilityResult(ContactAccess.allowed, '');
    final path = (json['path'] ?? '').toString();
    if (path == 'invoice') return EligibilityResult(ContactAccess.needsPayment, result.message);
    if (path == 'subscribe') return EligibilityResult(ContactAccess.needsPlan, result.message);
    return EligibilityResult(ContactAccess.error, result.message);
  }

  /// 201 -> subscribed, invoice is being generated. 400 with "active subscription" -> go to invoices.
  Future<ApiResult> subscribe(String planUuid) => _api.post(ApiConstants.subscribe(planUuid));

  Future<ApiResult> changePlan(String planUuid) => _api.post(ApiConstants.changePlan(planUuid));

  Future<PageResult<InvoiceModel>> invoices({int page = 1, String? status}) =>
      _api.page(ApiConstants.myInvoices, InvoiceModel.fromJson, page: page, query: {'status': status});

  Future<InvoiceModel?> invoice(String uuid) async {
    final result = await _api.get(ApiConstants.invoiceDetail(uuid));
    final data = result.dataMap;
    return result.success && data != null ? InvoiceModel.fromJson(data) : null;
  }

  /// Sends an STK push to [phone] (2557XXXXXXXX).
  Future<ApiResult> pay(String invoiceUuid, String phone) =>
      _api.post(ApiConstants.makePayment(invoiceUuid), body: {'phone_number': phone});
}
