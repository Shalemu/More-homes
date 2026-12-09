import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_dialog.dart';
import '../models/plans_model.dart';
import '../providers/payment_provider.dart';
import '../services/payment_service.dart';
import '../theme/app_color.dart';
import '../utils/formatters.dart';
import '../widget/skeleton.dart';
import '../widget/state_views.dart';
import '../widget/top_notification.dart';
import 'invoices_screen.dart';

class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key, this.standalone = false});

  final bool standalone;

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  String? _busyPlan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() {
    final p = context.read<PaymentProvider>();
    return Future.wait([p.loadPlans(), p.loadStatus()]);
  }

  Future<void> _choose(PlanModel plan) async {
    final provider = context.read<PaymentProvider>();
    final sub = provider.status?.subscription;
    final changing = sub != null;

    final ok = await AppDialog.confirm(
      context,
      icon: Icons.workspace_premium_rounded,
      title: changing ? 'Switch to ${plan.name}?' : 'Subscribe to ${plan.name}?',
      message: 'An invoice of ${Fmt.money(plan.price)} will be created. You can pay it with mobile money.',
      confirmText: 'Continue',
    );
    if (!ok || !mounted) return;

    setState(() => _busyPlan = plan.uuid);
    final result = changing ? await provider.service.changePlan(plan.uuid) : await provider.service.subscribe(plan.uuid);
    if (!mounted) return;
    setState(() => _busyPlan = null);

    // "already subscribed" style answers also point the user to their invoices.
    final goToInvoices = result.success || result.json['path'] == 'invoice';
    if (!result.success) TopNotification.error(context, result.message);
    if (goToInvoices) {
      if (result.success) TopNotification.success(context, result.message);
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => InvoicesScreen(waitForNewInvoice: result.success)),
      );
      if (mounted) provider.loadStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PaymentProvider>();
    final status = provider.status;

    Widget body;
    if (provider.plansLoading && provider.plans.isEmpty) {
      body = ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          Skeleton(height: 120, radius: 20),
          SizedBox(height: 16),
          Skeleton(height: 170, radius: 20),
          SizedBox(height: 16),
          Skeleton(height: 170, radius: 20),
        ],
      );
    } else if (provider.plansError != null && provider.plans.isEmpty) {
      body = ScrollableFill(child: ErrorView(message: provider.plansError!, onRetry: _load));
    } else {
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          _StatusCard(status: status),
          if (status?.pendingInvoice != null) ...[
            const SizedBox(height: 12),
            Card(
              color: const Color(0xFFFFF7E6),
              child: ListTile(
                leading: const Icon(Icons.receipt_long_rounded, color: AppColors.warning),
                title: const Text('You have an unpaid invoice', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(Fmt.money(status!.pendingInvoice!.amountToPay)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InvoicesScreen())),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text('Choose a plan', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'Unlock owner contacts and reach landlords directly.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          if (provider.plans.isEmpty)
            const EmptyView(icon: Icons.workspace_premium_outlined, title: 'No plans available right now')
          else
            ...provider.plans.asMap().entries.map(
                  (e) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _PlanCard(
                      plan: e.value,
                      highlighted: e.key == provider.plans.length ~/ 2,
                      current: status?.subscription?.planUuid == e.value.uuid,
                      busy: _busyPlan == e.value.uuid,
                      onSelect: _busyPlan == null ? () => _choose(e.value) : null,
                    ),
                  ),
                ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.standalone,
        title: const Text('Plans'),
        actions: [
          IconButton(
            tooltip: 'My invoices',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InvoicesScreen())),
          ),
        ],
      ),
      body: RefreshIndicator(onRefresh: _load, child: body),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status});

  final SubscriptionStatus? status;

  @override
  Widget build(BuildContext context) {
    final sub = status?.subscription;
    final active = sub?.isValid ?? false;
    final title = sub == null
        ? (status?.paymentModeOn == false ? 'Free access' : 'No active plan')
        : active
            ? sub.planName
            : '${sub.planName} · inactive';
    final subtitle = sub == null
        ? (status?.paymentModeOn == false
            ? 'Contacts are free for everyone right now.'
            : 'Subscribe to contact property owners.')
        : active
            ? (sub.inGracePeriod
                ? 'Grace period: renew soon to keep access.'
                : '${sub.daysLeft} days left · renews ${Fmt.date(sub.endDate)}')
            : 'Pay your invoice to activate your plan.';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .15), shape: BoxShape.circle),
            child: Icon(
              active ? Icons.verified_rounded : Icons.workspace_premium_outlined,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CURRENT PLAN',
                  style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 11, letterSpacing: 1),
                ),
                const SizedBox(height: 2),
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: .9))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.highlighted,
    required this.current,
    required this.busy,
    required this.onSelect,
  });

  final PlanModel plan;
  final bool highlighted;
  final bool current;
  final bool busy;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: highlighted ? AppColors.primary : AppColors.border, width: highlighted ? 2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(plan.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              if (current)
                const StatusChip('Current', color: AppColors.success)
              else if (highlighted)
                const StatusChip('Popular', color: AppColors.primary),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Fmt.money(plan.price),
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.primary),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4, left: 4),
                child: Text(
                  plan.billingCycle.isEmpty ? '' : '/ ${plan.billingCycle.toLowerCase()}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          if (plan.hasDiscount)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: Fmt.money(plan.originalPrice),
                      style: const TextStyle(decoration: TextDecoration.lineThrough, color: AppColors.textSecondary),
                    ),
                    TextSpan(
                      text: '  Save ${Fmt.toDouble(plan.discount).toStringAsFixed(0)}%',
                      style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          _feature('Unlimited owner contacts'),
          _feature('Call, SMS or WhatsApp owners directly'),
          if (plan.billingDays > 0) _feature('Valid for ${plan.billingDays} days'),
          if (plan.trialDays > 0) _feature('${plan.trialDays} days free trial'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: highlighted
                ? FilledButton(onPressed: current ? null : onSelect, child: _label())
                : OutlinedButton(onPressed: current ? null : onSelect, child: _label()),
          ),
        ],
      ),
    );
  }

  Widget _label() => busy
      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
      : Text(current ? 'Your plan' : 'Choose ${plan.name}');

  Widget _feature(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
      );
}
