class PlanModel {
  final String uuid;
  final String name;
  final String price; // price after discount (what the user pays)
  final String originalPrice;
  final String billingCycle;
  final int billingDays;
  final String discount; // percent
  final int trialDays;

  PlanModel({
    required this.uuid,
    required this.name,
    required this.price,
    this.originalPrice = '',
    required this.billingCycle,
    this.billingDays = 0,
    required this.discount,
    this.trialDays = 0,
  });

  bool get hasDiscount => (double.tryParse(discount) ?? 0) > 0;

  factory PlanModel.fromJson(Map<String, dynamic> json) {
    return PlanModel(
      uuid: json['uuid']?.toString() ?? '',
      name: json['name'] ?? '',
      price: json['actual_price']?.toString() ?? json['price']?.toString() ?? '0',
      originalPrice: json['price']?.toString() ?? '',
      billingCycle: json['billing_cycle_name'] ?? '',
      billingDays: json['billing_days'] ?? 0,
      discount: json['discount_per']?.toString() ?? '0',
      trialDays: json['trial_days'] ?? 0,
    );
  }
}
