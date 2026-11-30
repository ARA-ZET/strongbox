import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_navigation_bar.dart';
import '../../notifications/providers/notification_providers.dart';
import '../providers/shift_providers.dart';

/// A bottom-nav tab: a shell branch, or Scan (opens the camera full screen).
class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon, {this.branch});
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// Branch index in the driver StatefulShellRoute; null for Scan.
  final int? branch;
}

/// Persistent driver layout: the tab pages draw their own headers
/// ([MobilePage]); the shell adds the bottom tab bar. The Shift tab only
/// appears while a shift is open. Mobile-first; on tablets the column stays
/// phone-width, centred.
class DriverShell extends ConsumerWidget {
  const DriverShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasShift = ref.watch(activeShiftProvider).valueOrNull != null;

    final tabs = <_Tab>[
      const _Tab('Jobs', Icons.receipt_long_outlined, Icons.receipt_long,
          branch: 0),
      const _Tab('Scan', Icons.qr_code_scanner, Icons.qr_code_scanner),
      if (hasShift)
        const _Tab('Shift', Icons.badge_outlined, Icons.badge, branch: 1),
      const _Tab('Account', Icons.person_outline, Icons.person, branch: 2),
    ];

    var selected =
        tabs.indexWhere((tab) => tab.branch == navigationShell.currentIndex);
    if (selected < 0) selected = 0;

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: navigationShell,
        ),
      ),
      bottomNavigationBar: AppNavigationBar(
        selectedIndex: selected,
        onSelected: (index) {
          final branch = tabs[index].branch;
          if (branch == null) {
            // Over the tabs, so closing the camera comes back here.
            context.push('/driver/scan');
            return;
          }
          navigationShell.goBranch(
            branch,
            initialLocation: branch == navigationShell.currentIndex,
          );
        },
        destinations: [
          for (final tab in tabs)
            AppNavDestination(
              label: tab.label,
              icon: tab.icon,
              selectedIcon: tab.selectedIcon,
            ),
        ],
      ),
    );
  }
}

/// Bell with the unread count, for driver page headers.
class DriverNotificationBell extends ConsumerWidget {
  const DriverNotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationCountProvider);
    return IconButton(
      tooltip: 'Notifications',
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child:
            const Icon(Icons.notifications_outlined, color: AppColors.navyDeep),
      ),
      onPressed: () => context.push('/driver/notifications'),
    );
  }
}
