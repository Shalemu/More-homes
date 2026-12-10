import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_dialog.dart';
import '../models/invoice_model.dart';
import '../providers/auth_providers.dart';
import '../providers/payment_provider.dart';
import '../theme/app_color.dart';
import '../utils/formatters.dart';
import '../widget/skeleton.dart';
import '../widget/state_views.dart';
import '../widget/top_notification.dart';

Color invoiceColor(InvoiceModel i) {
  if (i.isPaid) return AppColors.success;
  if (i.isOverdue) return AppColors.danger;
  if (i.isPending) return AppColors.warning;
  return AppColors.textSecondary;
}

/// Starts an STK push for [invoice] and waits briefly for confirmation.
/// Returns true when the invoice is confirmed paid.
Future<bool> payInvoice(BuildContext context, InvoiceModel invoice) async {
  final phone = context.read<AuthProvider>().user?.phone;
  final number = await AppDialog.askPaymentPhone(
    context,
    initial: phone,
    amount: Fmt.money(invoice.amountToPay, currency: invoice.currency),
  );
  if (number == null || !context.mounted) return false;

  final service = context.read<PaymentProvider>().service;
  AppDialog.loading(context, message: 'Sending payment request...');
  final result = await service.pay(invoice.uuid, number);
  if (!context.mounted) return false;
  Navigator.pop(context); // loading

  if (!result.success) {
    TopNotification.error(context, result.message);
    return false;
  }

  AppDialog.loading(context, message: 'Confirm the payment on your phone...');
  // The gateway confirms through a webhook; poll the invoice for ~60s.
  var paid = false;
  for (var i = 0; i < 12 && context.mounted; i++) {
    await Future.delayed(const Duration(seconds: 5));
    final fresh = await service.invoice(invoice.uuid);
    if (fresh?.isPaid ?? false) {
      paid = true;
      break;
    }
  }
  if (!context.mounted) return paid;
  Navigator.pop(context); // loading

  if (paid) {
    await AppDialog.info(
      context,
      title: 'Payment received',
      message: 'Thank you! Your plan is now active.',
      buttonText: 'Great',
    );
  } else {
    await AppDialog.info(
      context,
      title: 'Waiting for confirmation',
      message: 'We have not received the confirmation yet. If you approved it, it will show up here shortly.',
      icon: Icons.hourglass_top_rounded,
      color: AppColors.warning,
    );
  }
  return paid;
}

class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key, this.waitForNewInvoice = false});

  /// Set right after subscribing: the invoice is generated in the background,
  /// so retry a few times while the list is still empty.
  final bool waitForNewInvoice;

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  final _scroll = ScrollController();
  String? _status = 'pending';

  PaymentProvider get _provider => context.read<PaymentProvider>();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) _provider.invoices.loadMore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialLoad());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _initialLoad() async {
    await _load();
    if (!widget.waitForNewInvoice) return;
    for (var i = 0; i < 5 && mounted && _provider.invoices.isEmpty; i++) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) await _load();
    }
  }

  Future<void> _load() => _provider.loadInvoices(status: _status);

  Future<void> _pay(InvoiceModel invoice) async {
    final paid = await payInvoice(context, invoice);
    if (mounted) {
      _load();
      if (paid) _provider.loadStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = context.watch<PaymentProvider>().invoices;

    Widget body;
    if (list.initialLoading) {
      body = ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: 4,
        itemBuilder: (_, _) =>
            const Padding(padding: EdgeInsets.only(bottom: 12), child: Skeleton(height: 120, radius: 18)),
      );
    } else if (list.error != null && list.isEmpty) {
      body = ScrollableFill(child: ErrorView(message: list.error!, onRetry: _load));
    } else if (list.isEmpty) {
      body = ScrollableFill(
        child: EmptyView(
          icon: Icons.receipt_long_outlined,
          title: _status == 'pending' ? 'No unpaid invoices' : 'No invoices yet',
          message: widget.waitForNewInvoice && _status == 'pending'
              ? 'Your invoice is being prepared. Pull down to refresh.'
              : _status == 'pending'
                  ? "You're all caught up."
                  : null,
        ),
      );
    } else {
      body = ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        itemCount: list.items.length + (list.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          if (i >= list.items.length) return const LoadMoreIndicator();
          final invoice = list.items[i];
          return _InvoiceCard(
            invoice: invoice,
            onPay: () => _pay(invoice),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoice: invoice)),
              );
              if (mounted) _load();
            },
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Invoices')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String?>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'pending', label: Text('Unpaid')),
                  ButtonSegment(value: 'paid,completed', label: Text('Paid')),
                  ButtonSegment(value: null, label: Text('All')),
                ],
                selected: {_status},
                onSelectionChanged: (v) {
                  setState(() => _status = v.first);
                  _load();
                },
              ),
            ),
          ),
          Expanded(child: RefreshIndicator(onRefresh: _load, child: body)),
        ],
      ),
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard({required this.invoice, required this.onPay, required this.onTap});

  final InvoiceModel invoice;
  final VoidCallback onPay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final i = invoice;
    final color = invoiceColor(i);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(i.isPaid ? Icons.check_rounded : Icons.receipt_long_rounded, color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.planName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        Text(
                          i.reference.isEmpty ? Fmt.date(i.createdAt) : i.reference,
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  StatusChip(i.isOverdue ? 'Overdue' : i.statusDisplay, color: color),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Fmt.money(i.isPaid ? i.amountPaid : i.amountToPay, currency: i.currency),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        i.isPaid ? 'Paid' : 'Due ${Fmt.date(i.dueDate)}',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (i.isPayable)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
                      onPressed: onPay,
                      icon: const Icon(Icons.phone_iphone_rounded, size: 18),
                      label: const Text('Pay'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class InvoiceDetailScreen extends StatefulWidget {
  const InvoiceDetailScreen({super.key, required this.invoice});

  final InvoiceModel invoice;

  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  late InvoiceModel _invoice = widget.invoice;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final fresh = await context.read<PaymentProvider>().service.invoice(_invoice.uuid);
    if (mounted && fresh != null) setState(() => _invoice = fresh);
  }

  Future<void> _pay() async {
    await payInvoice(context, _invoice);
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final i = _invoice;
    final color = invoiceColor(i);

    Widget row(String label, String value, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Text(label, style: const TextStyle(color: AppColors.textSecondary)),
              const Spacer(),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600),
                ),
              ),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Invoice')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(color: color.withValues(alpha: .12), shape: BoxShape.circle),
                      child: Icon(
                        i.isPaid ? Icons.check_rounded : Icons.receipt_long_rounded,
                        color: color,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      Fmt.money(i.amountToPay, currency: i.currency),
                      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    StatusChip(i.isOverdue ? 'Overdue' : i.statusDisplay, color: color),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                child: Column(
                  children: [
                    row('Plan', i.planName),
                    if (i.billingCycle.isNotEmpty) row('Billing', i.billingCycle),
                    row('Reference', i.reference.isEmpty ? '-' : i.reference),
                    row('Issued', Fmt.dateTime(i.createdAt)),
                    row('Due date', Fmt.date(i.dueDate)),
                    const Divider(),
                    row('Amount', Fmt.money(i.amount, currency: i.currency)),
                    if (i.discount > 0) row('Discount', '- ${Fmt.money(i.discount, currency: i.currency)}'),
                    row('Paid', Fmt.money(i.amountPaid, currency: i.currency)),
                    row('To pay', Fmt.money(i.amountToPay, currency: i.currency), bold: true),
                    if (i.provider != null && i.provider!.isNotEmpty) row('Paid via', i.provider!),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: i.isPayable
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: FilledButton.icon(
                  onPressed: _pay,
                  icon: const Icon(Icons.phone_iphone_rounded),
                  label: Text('Pay ${Fmt.money(i.amountToPay, currency: i.currency)}'),
                ),
              ),
            )
          : null,
    );
  }
}
