import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_dialog.dart';
import '../models/property_model.dart';
import '../providers/property_provider.dart';
import '../theme/app_color.dart';
import '../widget/property_card.dart';
import '../widget/skeleton.dart';
import '../widget/state_views.dart';
import '../widget/top_notification.dart';
import 'add_property_screen.dart';

/// Owner's listings with stats, status filter and quick actions.
class MyPropertiesScreen extends StatefulWidget {
  const MyPropertiesScreen({super.key, this.standalone = false});

  /// True when pushed as its own route (shows a back button).
  final bool standalone;

  @override
  State<MyPropertiesScreen> createState() => _MyPropertiesScreenState();
}

class _MyPropertiesScreenState extends State<MyPropertiesScreen> {
  final _scroll = ScrollController();

  PropertyProvider get _provider => context.read<PropertyProvider>();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 500) _provider.mine.loadMore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _provider.loadMine());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const UploadPropertyScreen()));
  }

  Future<void> _edit(PropertyModel p) async {
    // The list item may be a summary; the edit form needs the full record.
    final full = await _provider.fetchDetail(p.uuid) ?? p;
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => UploadPropertyScreen(property: full)));
  }

  Future<void> _delete(PropertyModel p) async {
    final ok = await AppDialog.confirm(
      context,
      title: 'Delete property?',
      message: '"${p.name}" will be removed from More Homes. This cannot be undone.',
      confirmText: 'Delete',
      icon: Icons.delete_outline_rounded,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final result = await _provider.deleteProperty(p.uuid);
    if (mounted) TopNotification.fromResult(context, result, successMessage: 'Property deleted');
  }

  Future<void> _toggle(PropertyModel p) async {
    final result = await _provider.toggleBooked(p);
    if (mounted) TopNotification.fromResult(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PropertyProvider>();
    final list = provider.mine;
    final s = provider.summary;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.standalone,
        title: const Text('My listings'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-property',
        onPressed: _add,
        icon: const Icon(Icons.add_home_rounded),
        label: const Text('Add property'),
      ),
      body: RefreshIndicator(
        onRefresh: provider.loadMine,
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    _Stat('Total', s.total, Icons.home_work_rounded, AppColors.primary),
                    const SizedBox(width: 10),
                    _Stat('Booked', s.booked, Icons.event_available_rounded, AppColors.danger),
                    const SizedBox(width: 10),
                    _Stat('Views', s.views, Icons.visibility_rounded, AppColors.accent),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: SegmentedButton<String?>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: null, label: Text('All')),
                    ButtonSegment(value: 'available', label: Text('Available')),
                    ButtonSegment(value: 'booked', label: Text('Booked')),
                  ],
                  selected: {provider.myStatus},
                  onSelectionChanged: (v) => provider.loadMine(status: v.first, keepStatus: false),
                ),
              ),
            ),
            if (list.initialLoading)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.builder(itemCount: 5, itemBuilder: (_, _) => const ListTileSkeleton()),
              )
            else if (list.error != null && list.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(message: list.error!, onRetry: provider.loadMine),
              )
            else if (list.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  icon: Icons.add_home_work_outlined,
                  title: provider.myStatus == null ? 'No listings yet' : 'Nothing here',
                  message: provider.myStatus == null ? 'List your first property and start receiving tenants.' : null,
                  actionLabel: provider.myStatus == null ? 'Add property' : null,
                  onAction: _add,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                sliver: SliverList.separated(
                  itemCount: list.items.length + (list.hasMore ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    if (i >= list.items.length) return const LoadMoreIndicator();
                    final p = list.items[i];
                    return PropertyTile(
                      property: p,
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          switch (action) {
                            case 'edit':
                              _edit(p);
                            case 'toggle':
                              _toggle(p);
                            case 'delete':
                              _delete(p);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit')),
                          ),
                          PopupMenuItem(
                            value: 'toggle',
                            child: ListTile(
                              leading: Icon(p.isBooked ? Icons.lock_open_rounded : Icons.event_available_outlined),
                              title: Text(p.isBooked ? 'Mark available' : 'Mark booked'),
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: ListTile(
                              leading: Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                              title: Text('Delete', style: TextStyle(color: AppColors.danger)),
                            ),
                          ),
                        ],
                      ),
                      footer: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          children: [
                            StatusChip(
                              p.isBooked ? 'Booked' : 'Available',
                              color: p.isBooked ? AppColors.danger : AppColors.success,
                            ),
                            const Spacer(),
                            const Icon(Icons.visibility_outlined, size: 16, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Text('${p.viewCount} views', style: const TextStyle(color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.icon, this.color);

  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 10),
              TweenAnimationBuilder<int>(
                tween: IntTween(begin: 0, end: value),
                duration: const Duration(milliseconds: 600),
                builder: (_, v, _) => Text('$v', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              ),
              Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
