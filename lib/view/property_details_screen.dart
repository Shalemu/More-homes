import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_dialog.dart';
import '../models/feedback_model.dart';
import '../models/property_model.dart';
import '../providers/feedback_provider.dart';
import '../providers/property_provider.dart';
import '../services/payment_service.dart';
import '../theme/app_color.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widget/app_image.dart';
import '../widget/property_card.dart';
import '../widget/state_views.dart';
import '../widget/top_notification.dart';
import 'add_property_screen.dart';
import 'invoices_screen.dart';
import 'plans_screen.dart';

class PropertyDetailScreen extends StatefulWidget {
  const PropertyDetailScreen({super.key, required this.property});

  final PropertyModel property;

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  late PropertyModel _property = widget.property;
  bool _checkingAccess = false;
  List<FeedbackModel> _messages = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Fetches the full record (and counts the view on the server).
  Future<void> _load() async {
    final fresh = await context.read<PropertyProvider>().fetchDetail(widget.property.uuid);
    if (!mounted || fresh == null) return;
    setState(() => _property = fresh);
    if (fresh.isOwner) _loadMessages();
  }

  Future<void> _loadMessages() async {
    final page = await context.read<FeedbackProvider>().forProperty(_property.uuid);
    if (mounted) setState(() => _messages = page.items);
  }

  // ------------------------------------------------------------ contact flow

  Future<void> _contactOwner() async {
    setState(() => _checkingAccess = true);
    final result = await PaymentService().checkEligibility();
    if (!mounted) return;
    setState(() => _checkingAccess = false);

    switch (result.access) {
      case ContactAccess.allowed:
        _showContactSheet();
      case ContactAccess.needsPlan:
        final go = await AppDialog.confirm(
          context,
          icon: Icons.lock_outline_rounded,
          title: 'Unlock owner contacts',
          message: result.message.isNotEmpty ? result.message : 'Subscribe to a plan to contact property owners.',
          confirmText: 'View plans',
        );
        if (go && mounted) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const PlansScreen(standalone: true)));
        }
      case ContactAccess.needsPayment:
        final go = await AppDialog.confirm(
          context,
          icon: Icons.receipt_long_rounded,
          title: 'Complete your payment',
          message: result.message.isNotEmpty ? result.message : 'Pay your pending invoice to unlock contacts.',
          confirmText: 'Pay invoice',
        );
        if (go && mounted) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const InvoicesScreen()));
        }
      case ContactAccess.error:
        TopNotification.error(context, result.message);
    }
  }

  void _showContactSheet() {
    final phone = _property.uploaderPhone;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              UserAvatar(url: _property.uploaderImageUrl, initials: _initials(_property.uploaderName), size: 64),
              const SizedBox(height: 10),
              Text(_property.uploaderName, style: Theme.of(context).textTheme.titleMedium),
              Text(phone, style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 20),
              Row(
                children: [
                  _ContactAction(
                    icon: const Icon(Icons.call_rounded),
                    label: 'Call',
                    color: AppColors.primary,
                    onTap: () => _launch(Uri(scheme: 'tel', path: phone)),
                  ),
                  _ContactAction(
                    icon: const Icon(Icons.sms_rounded),
                    label: 'SMS',
                    color: AppColors.accent,
                    onTap: () => _launch(Uri(scheme: 'sms', path: phone)),
                  ),
                  _ContactAction(
                    icon: const FaIcon(FontAwesomeIcons.whatsapp),
                    label: 'WhatsApp',
                    color: const Color(0xFF25D366),
                    onTap: () => _launch(
                      Uri.parse('https://wa.me/${phone.replaceAll(RegExp(r'\D'), '')}'
                          '?text=${Uri.encodeComponent('Hello, I am interested in "${_property.name}" on More Homes.')}'),
                    ),
                  ),
                  _ContactAction(
                    icon: const Icon(Icons.copy_rounded),
                    label: 'Copy',
                    color: AppColors.textSecondary,
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: phone));
                      Navigator.pop(ctx);
                      TopNotification.success(context, 'Phone number copied');
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _launch(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) TopNotification.error(context, 'Could not open this app on your device');
  }

  Future<void> _sendMessage() async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _MessageSheet(),
    );
    if (message == null || message.trim().isEmpty || !mounted) return;
    final result = await context.read<FeedbackProvider>().send(propertyUuid: _property.uuid, message: message);
    if (!mounted) return;
    TopNotification.fromResult(context, result, successMessage: 'Message sent to the owner');
  }

  void _openMap() {
    _launch(Uri.parse('https://www.google.com/maps/search/?api=1&query=${_property.latitude},${_property.longitude}'));
  }

  // ------------------------------------------------------------ owner actions

  Future<void> _edit() async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => UploadPropertyScreen(property: _property)),
    );
    if (updated == true) _load();
  }

  Future<void> _toggleBooked() async {
    final result = await context.read<PropertyProvider>().toggleBooked(_property);
    if (!mounted) return;
    TopNotification.fromResult(context, result);
    if (result.success) setState(() => _property = _property.copyWith(isBooked: !_property.isBooked));
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final p = _property;
    final images = p.images;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 320,
            pinned: true,
            stretch: true,
            backgroundColor: AppColors.surface,
            leading: const Padding(padding: EdgeInsets.all(8), child: _CircleBack()),
            actions: [
              Padding(padding: const EdgeInsets.all(8), child: FavoriteButton(property: p)),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Hero(tag: 'property-${p.uuid}', child: _Gallery(images: images)),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      StatusChip(p.category, color: AppColors.primary),
                      const SizedBox(width: 8),
                      StatusChip(p.type, color: AppColors.accent),
                      const Spacer(),
                      if (p.isBooked)
                        const StatusChip('Booked', color: AppColors.danger)
                      else
                        const StatusChip('Available', color: AppColors.success),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(p.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.location_on_outlined, size: 18, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          [p.address, p.locationLabel].where((e) => e.isNotEmpty).toSet().join(' · '),
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Facts(property: p),
                  const SizedBox(height: 20),
                  _PriceCard(property: p),
                  if (p.description.trim().isNotEmpty) ...[
                    const _SectionTitle('About this place'),
                    _ExpandableText(p.description),
                  ],
                  if (p.facilities.isNotEmpty) ...[
                    const _SectionTitle('Facilities'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: p.facilities
                          .map(
                            (f) => Chip(
                              avatar: Icon(PropertyOptions.facilityIcon(f), size: 18, color: AppColors.primary),
                              label: Text(f),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  if (p.hasLocation) ...[
                    const _SectionTitle('Location'),
                    Card(
                      child: ListTile(
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.map_rounded, color: AppColors.primary),
                        ),
                        title: const Text('Open in Maps', style: TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(p.locationLabel),
                        trailing: const Icon(Icons.open_in_new_rounded),
                        onTap: _openMap,
                      ),
                    ),
                  ],
                  const _SectionTitle('Listed by'),
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      leading: UserAvatar(url: p.uploaderImageUrl, initials: _initials(p.uploaderName)),
                      title: Text(p.uploaderName, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        p.uploaderRole.isEmpty ? 'Owner' : p.uploaderRole.split(',').first.trim().toUpperCase(),
                        style: const TextStyle(fontSize: 12, letterSpacing: .5),
                      ),
                      trailing: p.isOwner
                          ? null
                          : IconButton.filledTonal(
                              tooltip: 'Message owner',
                              onPressed: _sendMessage,
                              icon: const Icon(Icons.chat_bubble_outline_rounded),
                            ),
                    ),
                  ),
                  if (p.isOwner) ...[
                    _SectionTitle('Messages (${_messages.length})'),
                    if (_messages.isEmpty)
                      const Text('No messages yet.', style: TextStyle(color: AppColors.textSecondary))
                    else
                      ..._messages.map(
                        (m) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: UserAvatar(initials: _initials(m.senderName), size: 38),
                          title: Text(m.senderName, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(m.message),
                          trailing: Text(m.createdAtFormatted, style: const TextStyle(fontSize: 11)),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BottomBar(
        property: p,
        loading: _checkingAccess,
        onContact: _contactOwner,
        onEdit: _edit,
        onToggleBooked: _toggleBooked,
      ),
    );
  }
}

class _CircleBack extends StatelessWidget {
  const _CircleBack();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: .92),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.maybePop(context),
        child: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
      ),
    );
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.images});

  final List<String> images;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _index = 0;

  void _openFullscreen(int initial) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullscreenGallery(images: widget.images, initial: initial),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) return const AppImage(null);
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: widget.images.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => _openFullscreen(i),
            child: AppImage(widget.images[i]),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
            child: Text(
              '${_index + 1} / ${widget.images.length}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
        ),
      ],
    );
  }
}

class _FullscreenGallery extends StatelessWidget {
  const _FullscreenGallery({required this.images, required this.initial});

  final List<String> images;
  final int initial;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: PageView.builder(
        controller: PageController(initialPage: initial),
        itemCount: images.length,
        itemBuilder: (_, i) => InteractiveViewer(child: Center(child: AppImage(images[i], fit: BoxFit.contain))),
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({required this.property});

  final PropertyModel property;

  @override
  Widget build(BuildContext context) {
    Widget fact(IconData icon, String label, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                Icon(icon, color: AppColors.primary, size: 22),
                const SizedBox(height: 6),
                Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
              ],
            ),
          ),
        );

    return Row(
      children: [
        fact(PropertyOptions.typeIcons[property.type] ?? Icons.home_rounded, 'Type', property.type),
        const SizedBox(width: 10),
        fact(Icons.visibility_outlined, 'Views', '${property.viewCount}'),
        const SizedBox(width: 10),
        fact(Icons.calendar_today_outlined, 'Listed', Fmt.date(property.createdAt)),
      ],
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.property});

  final PropertyModel property;

  @override
  Widget build(BuildContext context) {
    final p = property;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          _row('${p.category == 'Sale' ? 'Price' : 'Rent'}${Fmt.period(p.category)}', Fmt.money(p.price)),
          ...p.costs.map((c) => _row(c.name, Fmt.money(c.amount))),
          if (p.costs.isNotEmpty) ...[
            const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider()),
            _row('Total', Fmt.money(p.totalCost), bold: true),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: bold ? AppColors.textPrimary : AppColors.textSecondary,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: bold ? AppColors.primary : AppColors.textPrimary,
                fontSize: bold ? 16 : 14,
              ),
            ),
          ],
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 12),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _ExpandableText extends StatefulWidget {
  const _ExpandableText(this.text);

  final String text;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final long = widget.text.length > 220;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: Text(
            widget.text,
            maxLines: _expanded || !long ? null : 4,
            overflow: _expanded || !long ? null : TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.textSecondary, height: 1.55),
          ),
        ),
        if (long)
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _expanded ? 'Show less' : 'Read more',
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }
}

class _ContactAction extends StatelessWidget {
  const _ContactAction({required this.icon, required this.label, required this.color, required this.onTap});

  final Widget icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: color.withValues(alpha: .12), shape: BoxShape.circle),
                child: IconTheme(data: IconThemeData(color: color), child: Center(child: icon)),
              ),
              const SizedBox(height: 6),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageSheet extends StatefulWidget {
  const _MessageSheet();

  @override
  State<_MessageSheet> createState() => _MessageSheetState();
}

class _MessageSheetState extends State<_MessageSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Message the owner', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text(
            'Ask about availability, viewing times or the price.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Hi, is this place still available?'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Send message'),
            onPressed: () => Navigator.pop(context, _text.text),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.property,
    required this.loading,
    required this.onContact,
    required this.onEdit,
    required this.onToggleBooked,
  });

  final PropertyModel property;
  final bool loading;
  final VoidCallback onContact;
  final VoidCallback onEdit;
  final VoidCallback onToggleBooked;

  @override
  Widget build(BuildContext context) {
    final p = property;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: p.isOwner
          ? Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onToggleBooked,
                    icon: Icon(p.isBooked ? Icons.lock_open_rounded : Icons.event_available_rounded),
                    label: Text(p.isBooked ? 'Mark available' : 'Mark booked'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Edit'),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Fmt.money(p.costs.isEmpty ? p.price : p.totalCost),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.primary),
                      ),
                      Text(
                        p.costs.isEmpty ? Fmt.period(p.category).replaceFirst('/', 'per ') : 'total incl. costs',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: FilledButton.icon(
                    onPressed: loading || p.isBooked ? null : onContact,
                    icon: loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.call_rounded),
                    label: Text(p.isBooked ? 'Booked' : 'Contact owner'),
                  ),
                ),
              ],
            ),
    );
  }
}
