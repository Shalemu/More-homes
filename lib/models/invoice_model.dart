class InvoiceModel {
  final String uuid;
  final String planName;
  final String billingCycle;
  final double amount;
  final double discount;
  final double amountToPay;
  final double amountPaid;
  final String currency;
  final DateTime? dueDate;
  final String status;
  final String statusDisplay;
  final bool isPayable;
  final String reference;
  final String? channel;
  final String? provider;
  final DateTime? createdAt;

  InvoiceModel({
    required this.uuid,
    required this.planName,
    required this.billingCycle,
    required this.amount,
    required this.discount,
    required this.amountToPay,
    required this.amountPaid,
    required this.currency,
    required this.dueDate,
    required this.status,
    required this.statusDisplay,
    required this.isPayable,
    required this.reference,
    this.channel,
    this.provider,
    this.createdAt,
  });

  bool get isPaid => status == 'paid' || status == 'completed';
  bool get isPending => status == 'pending';
  bool get isOverdue => isPending && dueDate != null && dueDate!.isBefore(DateTime.now());

  static double _d(Object? v) => double.tryParse('$v') ?? 0;

  factory InvoiceModel.fromJson(Map<String, dynamic> json) {
    final status = (json['status'] ?? '').toString().toLowerCase();
    return InvoiceModel(
      uuid: json['uuid']?.toString() ?? '',
      planName: json['plan_name'] ?? json['subscription_name'] ?? 'Subscription',
      billingCycle: json['billing_cycle'] ?? '',
      amount: _d(json['amount']),
      discount: _d(json['discount']),
      amountToPay: _d(json['amount_to_pay']),
      amountPaid: _d(json['amount_paid']),
      currency: json['currency'] ?? 'TZS',
      dueDate: DateTime.tryParse(json['due_date']?.toString() ?? ''),
      status: status,
      statusDisplay: json['status_display'] ?? status,
      isPayable: json['is_payable'] ?? status == 'pending',
      reference: json['reference'] ?? '',
      channel: json['channel_type'],
      provider: json['provider'],
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class SubscriptionModel {
  final String planName;
  final String planUuid;
  final String status;
  final bool isActive;
  final bool isValid;
  final bool inGracePeriod;
  final int daysLeft;
  final DateTime? startDate;
  final DateTime? endDate;

  SubscriptionModel({
    required this.planName,
    required this.planUuid,
    required this.status,
    required this.isActive,
    required this.isValid,
    required this.inGracePeriod,
    required this.daysLeft,
    this.startDate,
    this.endDate,
  });

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    final plan = json['plan'] is Map<String, dynamic> ? json['plan'] as Map<String, dynamic> : const {};
    return SubscriptionModel(
      planName: plan['name'] ?? 'Plan',
      planUuid: plan['uuid']?.toString() ?? '',
      status: (json['status'] ?? '').toString(),
      isActive: json['is_active'] ?? false,
      isValid: json['is_valid'] ?? false,
      inGracePeriod: json['in_grace_period'] ?? false,
      daysLeft: json['days_left'] ?? 0,
      startDate: DateTime.tryParse(json['start_date']?.toString() ?? ''),
      endDate: DateTime.tryParse(json['end_date']?.toString() ?? ''),
    );
  }
}
