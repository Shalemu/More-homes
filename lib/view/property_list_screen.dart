import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/network/paged_list.dart';
import '../models/banner_model.dart';
import '../models/property_model.dart';
import '../providers/auth_providers.dart';
import '../providers/property_provider.dart';
import '../services/property_services.dart';
import '../theme/app_color.dart';
import '../utils/constants.dart';
import '../widget/app_image.dart';
import '../widget/property_card.dart';
import '../widget/skeleton.dart';
import '../widget/state_views.dart';

/// Explore tab: search, quick filters, banners and the paginated feed.
class PropertyListScreen extends StatefulWidget {
  const PropertyListScreen({super.key});

  @override
  State<PropertyListScreen> createState() => _PropertyListScreenState();
}

class _PropertyListScreenState extends State<PropertyListScreen> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  Timer? _debounce;

  PropertyProvider get _provider => context.read<PropertyProvider>();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_provider.explore.isEmpty) _provider.loadExplore();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.extentAfter < 600) _provider.explore.loadMore();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      _provider.applyFilter(_provider.filter.copyWith(search: value));
    });
    setState(() {}); // toggles the clear button
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<PropertyFilter>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(initial: _provider.filter),
    );
    if (result != null) _provider.applyFilter(result);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PropertyProvider>();
    final list = provider.explore;
    final filter = provider.filter;
    final firstName = context.select<AuthProvider, String>((a) => a.user?.firstName ?? '');

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: provider.loadExplore,
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _Header(
                name: firstName,
                search: _search,
                onChanged: _onSearchChanged,
                onClear: () {
                  _search.clear();
                  _onSearchChanged('');
                },
                onFilters: _openFilters,
                activeFilters: filter.hasAdvanced
                    ? [filter.region, filter.minPrice, filter.maxPrice].where((e) => e != null).length +
                        (filter.ordering != 'newest' ? 1 : 0)
                    : 0,
              ),
            ),
            if (provider.banners.isNotEmpty && filter.search.isEmpty)
              SliverToBoxAdapter(child: _Banners(banners: provider.banners)),
            SliverToBoxAdapter(
              child: _ChipRow(
                options: PropertyOptions.categories,
                selected: filter.category,
                allLabel: 'All',
                onSelected: (v) => provider.applyFilter(filter.copyWith(category: () => v)),
              ),
            ),
            SliverToBoxAdapter(
              child: _ChipRow(
                options: PropertyOptions.types,
                selected: filter.type,
                allLabel: 'Any type',
                icons: PropertyOptions.typeIcons,
                onSelected: (v) => provider.applyFilter(filter.copyWith(type: () => v)),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Text(
                      filter.search.isNotEmpty ? 'Results' : 'Available homes',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    if (!list.initialLoading && list.error == null)
                      Text('${list.total} found', style: const TextStyle(color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ),
            ..._content(list),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(PagedList<PropertyModel> list) {
    if (list.initialLoading) {
      return [
        SliverPadding(
          padding: const EdgeInsets.all(20),
          sliver: SliverList.builder(itemCount: 3, itemBuilder: (_, _) => const PropertyCardSkeleton()),
        ),
      ];
    }
    if (list.error != null && list.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorView(message: list.error!, onRetry: _provider.loadExplore),
        ),
      ];
    }
    if (list.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyView(
            icon: Icons.search_off_rounded,
            title: 'No homes match your search',
            message: 'Try another area, type or price range.',
            actionLabel: 'Clear filters',
            onAction: () {
              _search.clear();
              _provider.applyFilter(const PropertyFilter());
            },
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        sliver: SliverList.separated(
          itemCount: list.items.length + (list.hasMore ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: 18),
          itemBuilder: (_, i) =>
              i >= list.items.length ? const LoadMoreIndicator() : PropertyCard(property: list.items[i]),
        ),
      ),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.search,
    required this.onChanged,
    required this.onClear,
    required this.onFilters,
    required this.activeFilters,
  });

  final String name;
  final TextEditingController search;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onFilters;
  final int activeFilters;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary, AppColors.primaryDark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name.isEmpty ? 'Hello 👋' : 'Hello, $name 👋',
              style: TextStyle(color: Colors.white.withValues(alpha: .85), fontSize: 15),
            ),
            const SizedBox(height: 4),
            const Text(
              'Find your next home',
              style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: search,
                    onChanged: onChanged,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search by name, area or region',
                      prefixIcon: const Icon(Icons.search_rounded),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      enabledBorder:
                          OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      suffixIcon: search.text.isEmpty
                          ? null
                          : IconButton(icon: const Icon(Icons.close_rounded), onPressed: onClear),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Badge(
                  isLabelVisible: activeFilters > 0,
                  label: Text('$activeFilters'),
                  backgroundColor: AppColors.danger,
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: onFilters,
                      child: const SizedBox(
                        width: 52,
                        height: 52,
                        child: Icon(Icons.tune_rounded, color: AppColors.primary),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Banners extends StatefulWidget {
  const _Banners({required this.banners});

  final List<BannerModel> banners;

  @override
  State<_Banners> createState() => _BannersState();
}

class _BannersState extends State<_Banners> {
  final _page = PageController(viewportFraction: .9);
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    if (widget.banners.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!_page.hasClients) return;
        _page.animateToPage(
          (_index + 1) % widget.banners.length,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
        );
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        children: [
          SizedBox(
            height: 150,
            child: PageView.builder(
              controller: _page,
              itemCount: widget.banners.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: AppImage(widget.banners[i].image, radius: 20, icon: Icons.campaign_outlined),
              ),
            ),
          ),
          if (widget.banners.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  widget.banners.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _index ? 20 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _index ? AppColors.primary : AppColors.border,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({
    required this.options,
    required this.selected,
    required this.allLabel,
    required this.onSelected,
    this.icons = const {},
  });

  final List<String> options;
  final String? selected;
  final String allLabel;
  final ValueChanged<String?> onSelected;
  final Map<String, IconData> icons;

  @override
  Widget build(BuildContext context) {
    final values = <String?>[null, ...options];
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        itemCount: values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final value = values[i];
          final isSelected = value == selected;
          final icon = value == null ? null : icons[value];
          return ChoiceChip(
            showCheckmark: false,
            selected: isSelected,
            avatar: icon == null
                ? null
                : Icon(icon, size: 18, color: isSelected ? Colors.white : AppColors.textSecondary),
            label: Text(value ?? allLabel),
            labelStyle: TextStyle(
              color: isSelected ? Colors.white : AppColors.textPrimary,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
            onSelected: (_) => onSelected(value),
          );
        },
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});

  final PropertyFilter initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _region = widget.initial.region;
  late String _ordering = widget.initial.ordering;
  late final _min = TextEditingController(text: widget.initial.minPrice?.toStringAsFixed(0) ?? '');
  late final _max = TextEditingController(text: widget.initial.maxPrice?.toStringAsFixed(0) ?? '');

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Filters', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.pop(
                    context,
                    PropertyFilter(
                      search: widget.initial.search,
                      category: widget.initial.category,
                      type: widget.initial.type,
                    ),
                  ),
                  child: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: _region,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Region', prefixIcon: Icon(Icons.map_outlined)),
              items: [
                const DropdownMenuItem(value: null, child: Text('All regions')),
                ...PropertyOptions.regions.map((r) => DropdownMenuItem(value: r, child: Text(r))),
              ],
              onChanged: (v) => setState(() => _region = v),
            ),
            const SizedBox(height: 18),
            const Text('Price range (TZS)', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _min,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Min'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _max,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Max'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text('Sort by', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: PropertyOptions.orderings.entries.map((e) {
                final selected = e.key == _ordering;
                return ChoiceChip(
                  showCheckmark: false,
                  selected: selected,
                  label: Text(e.value),
                  labelStyle: TextStyle(color: selected ? Colors.white : AppColors.textPrimary),
                  onSelected: (_) => setState(() => _ordering = e.key),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                widget.initial.copyWith(
                  region: () => _region,
                  minPrice: () => double.tryParse(_min.text),
                  maxPrice: () => double.tryParse(_max.text),
                  ordering: _ordering,
                ),
              ),
              child: const Text('Show results'),
            ),
          ],
        ),
      ),
    );
  }
}
