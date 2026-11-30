import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/models/client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_navigation_bar.dart';
import '../../../core/widgets/brand_logo.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/providers/notification_providers.dart';
import '../providers/client_providers.dart';
import 'new_order_button.dart';

class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon, this.route,
      {this.shortLabel});
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;

  /// Bottom-nav label on phones, where five tabs get ~78px each.
  final String? shortLabel;
}

/// The portal's tabs, in branch order (see the StatefulShellRoute in
/// app_router.dart). Desktop shows the first four as links; Account is the
/// avatar there.
const _tabs = [
  _Tab('Home', Icons.home_outlined, Icons.home_rounded, '/client/dashboard'),
  _Tab('My Storage', Icons.inventory_2_outlined, Icons.inventory_2,
      '/client/storage',
      shortLabel: 'Storage'),
  _Tab('Orders', Icons.local_shipping_outlined, Icons.local_shipping,
      '/client/orders'),
  _Tab('Billing', Icons.receipt_long_outlined, Icons.receipt_long,
      '/client/subscription'),
  _Tab('Account', Icons.person_outline, Icons.person, '/client/account'),
];

/// Persistent client layout (doc 15), styled after the marketing site's
/// navbar.
///
/// * Desktop: white top bar with logo, nav links, "New order", bell and
///   avatar, over the page.
/// * Phone: the page draws its own header ([MobilePage]); the shell adds
///   the bottom tab bar. Pages that cover the tabs (notifications, order
///   flows) pass [child] instead of [navigationShell] and get no tab bar.
class ClientShell extends ConsumerWidget {
  const ClientShell({super.key, this.navigationShell, this.child})
      : assert((navigationShell == null) != (child == null));

  /// The tabs (StatefulShellRoute), or null for a page over the tabs.
  final StatefulNavigationShell? navigationShell;

  /// A page over the tabs.
  final Widget? child;

  bool _isActive(String location, String route) =>
      location == route || location.startsWith('$route/');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).matchedLocation;
    final user = ref.watch(currentUserProvider).valueOrNull;
    final client = ref.watch(currentClientProvider).valueOrNull;
    final shell = navigationShell;
    final page = shell ?? child!;
    // Account settings shows the closure in full.
    final closing = client != null &&
        client.isClosing &&
        !_isActive(location, '/client/account');

    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth > 900;

      if (desktop) {
        void open(int index) => shell != null
            ? shell.goBranch(index, initialLocation: true)
            : context.go(_tabs[index].route);

        return Scaffold(
          backgroundColor: AppColors.scaffold,
          body: Column(
            children: [
              Container(
                height: 72,
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  boxShadow: AppShadow.card,
                ),
                child: Row(
                  children: [
                    const BrandLogo(fontSize: 22),
                    const SizedBox(width: AppSpacing.xl),
                    for (final (index, tab) in _tabs.indexed.take(4))
                      _NavLink(
                        label: tab.label,
                        active: _isActive(location, tab.route),
                        onTap: () => open(index),
                      ),
                    const Spacer(),
                    const NewOrderMenu(),
                    const SizedBox(width: AppSpacing.sm),
                    const NotificationBell(),
                    const SizedBox(width: AppSpacing.sm),
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => open(4),
                      child: InitialsAvatar(name: user?.name, size: 36),
                    ),
                  ],
                ),
              ),
              if (closing) _ClosingBanner(client: client),
              Expanded(child: page),
            ],
          ),
        );
      }

      // Phone: a page over the tabs owns the whole screen.
      if (shell == null) return page;

      return Scaffold(
        backgroundColor: AppColors.scaffold,
        body: page,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (closing) _ClosingBanner(client: client),
            AppNavigationBar(
              selectedIndex: shell.currentIndex,
              // Tapping the current tab again goes back to its first page.
              onSelected: (index) => shell.goBranch(
                index,
                initialLocation: index == shell.currentIndex,
              ),
              destinations: [
                for (final tab in _tabs)
                  AppNavDestination(
                    label: tab.shortLabel ?? tab.label,
                    icon: tab.icon,
                    selectedIcon: tab.selectedIcon,
                  ),
              ],
            ),
          ],
        ),
      );
    });
  }
}

/// Bell with the unread count; opens notifications over the current page.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationCountProvider);
    return IconButton(
      tooltip: 'Notifications',
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child: const Icon(Icons.notifications_outlined,
            color: AppColors.navyDeep),
      ),
      onPressed: () => context.push('/client/notifications'),
    );
  }
}

/// The header actions on a client tab's phone page: new order and the bell.
class ClientHeaderActions {
  ClientHeaderActions._();

  static const List<Widget> all = [
    NewOrderMenu(compact: true),
    NotificationBell(),
  ];
}

class _NavLink extends StatelessWidget {
  const _NavLink({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.sm,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? AppColors.accentDeep : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: active ? AppColors.accentDeep : AppColors.navyDeep,
          ),
        ),
      ),
    );
  }
}

/// Shown across the portal while the client's account is closing.
class _ClosingBanner extends StatelessWidget {
  const _ClosingBanner({required this.client});

  final Client client;

  @override
  Widget build(BuildContext context) {
    final due = client.closure?.scheduledFor;
    final when =
        due == null ? '' : ' on ${DateFormat('d MMMM y').format(due)}';
    final tt = Theme.of(context).textTheme;

    return Material(
      color: AppColors.statusPastDueBg,
      child: InkWell(
        onTap: () => context.go('/client/account'),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          child: Row(
            children: [
              const Icon(Icons.event_busy,
                  size: 18, color: AppColors.statusPastDue),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Your account closes$when.',
                    style: tt.bodyMedium
                        ?.copyWith(color: AppColors.statusPastDue)),
              ),
              Text('Manage',
                  style: tt.labelLarge?.copyWith(
                      color: AppColors.statusPastDue,
                      decoration: TextDecoration.underline)),
            ],
          ),
        ),
      ),
    );
  }
}
