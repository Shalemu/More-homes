import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../main.dart' show signOut;
import '../providers/auth_providers.dart';
import '../utils/permissions.dart';
import 'favorites_screen.dart';
import 'my_properties_screen.dart';
import 'owner_feedback_screen.dart';
import 'plans_screen.dart';
import 'profile_screen.dart';
import 'property_list_screen.dart';

class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon, this.builder);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final WidgetBuilder builder;
}

/// App shell: bottom navigation with lazily built, state-preserving tabs.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _index = widget.initialTab;
  final Set<int> _visited = {};
  AuthProvider? _auth;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>()..addListener(_onAuthChanged);
    // Permissions may have changed on the server since the last launch.
    WidgetsBinding.instance.addPostFrameCallback((_) => _auth?.refreshProfile());
  }

  @override
  void dispose() {
    _auth?.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (!mounted || _auth!.isAuthenticated) return;
    // Session expired / revoked: go back to login.
    signOut(context, callServer: false);
  }

  List<_Tab> _tabs(bool isOwner) => [
        _Tab('Explore', Icons.explore_outlined, Icons.explore_rounded, (_) => const PropertyListScreen()),
        if (isOwner)
          _Tab('Listings', Icons.home_work_outlined, Icons.home_work_rounded, (_) => const MyPropertiesScreen()),
        if (isOwner)
          _Tab('Inbox', Icons.forum_outlined, Icons.forum_rounded, (_) => const OwnerFeedbackScreen()),
        _Tab('Saved', Icons.favorite_border_rounded, Icons.favorite_rounded, (_) => const FavoritesScreen()),
        if (!isOwner)
          _Tab('Plans', Icons.workspace_premium_outlined, Icons.workspace_premium_rounded, (_) => const PlansScreen()),
        _Tab('Profile', Icons.person_outline_rounded, Icons.person_rounded, (_) => const ProfileScreen()),
      ];

  @override
  Widget build(BuildContext context) {
    final isOwner = context.select<AuthProvider, bool>((a) => a.user?.isOwner ?? false);
    final tabs = _tabs(isOwner);
    if (_index >= tabs.length) _index = 0;
    _visited.add(_index);

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _index = 0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < tabs.length; i++)
              // Only the visible tab may run Hero animations (tags repeat across tabs).
              HeroMode(
                enabled: i == _index,
                child: _visited.contains(i) ? tabs[i].builder(context) : const SizedBox.shrink(),
              ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, -2))],
          ),
          child: NavigationBar(
            selectedIndex: _index,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (i) {
              if (i != _index) HapticFeedback.selectionClick();
              setState(() => _index = i);
            },
            destinations: [
              for (final t in tabs)
                NavigationDestination(icon: Icon(t.icon), selectedIcon: Icon(t.selectedIcon), label: t.label),
            ],
          ),
        ),
      ),
    );
  }
}
