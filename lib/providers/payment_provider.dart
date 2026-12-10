import 'package:flutter/material.dart';

import '../core/network/paged_list.dart';
import '../models/invoice_model.dart';
import '../models/plans_model.dart';
import '../services/payment_service.dart';

class PaymentProvider extends ChangeNotifier {
  PaymentProvider() {
    invoices = PagedList((page) => service.invoices(page: page, status: _invoiceStatus), notify: notifyListeners);
  }

  final PaymentService service = PaymentService();

  // Plans
  List<PlanModel> plans = [];
  bool plansLoading = false;
  String? plansError;

  // Subscription
  SubscriptionStatus? status;
  bool statusLoading = false;

  // Invoices
  late final PagedList<InvoiceModel> invoices;
  String? _invoiceStatus = 'pending';
  String? get invoiceStatus => _invoiceStatus;

  Future<void> loadPlans() async {
    plansLoading = true;
    plansError = null;
    notifyListeners();
    try {
      plans = await service.getPlans();
    } catch (e) {
      plansError = e.toString().replaceFirst('Exception: ', '');
    }
    plansLoading = false;
    notifyListeners();
  }

  Future<void> loadStatus() async {
    statusLoading = true;
    notifyListeners();
    status = await service.mySubscription();
    statusLoading = false;
    notifyListeners();
  }

  Future<void> loadInvoices({String? status}) async {
    _invoiceStatus = status;
    await invoices.refresh();
  }

  void clear() {
    plans = [];
    status = null;
    invoices.reset();
    notifyListeners();
  }
}
