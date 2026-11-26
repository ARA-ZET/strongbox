import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

/// One bottom-nav tab: outlined icon at rest, filled when selected.
class AppNavDestination {
  const AppNavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// The phone tab bar for every portal: Material NavigationBar with a
/// hairline top edge, a filled icon for the selected tab and a selection
/// haptic. Labels must fit one line at ~78px (five tabs).
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<AppNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      child: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          HapticFeedback.selectionClick();
          onSelected(index);
        },
        destinations: [
          for (final d in destinations)
            NavigationDestination(
              label: d.label,
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
            ),
        ],
      ),
    );
  }
}
