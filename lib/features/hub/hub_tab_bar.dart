import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';

/// The hub's two tabs: games played in a room, each on their own phone,
/// and games for one phone passed around.
enum HubTab {
  partyRoom(
    'Party Room',
    Icons.celebration_outlined,
    Icons.celebration_rounded,
  ),
  onePhone('One Phone', Icons.smartphone_outlined, Icons.smartphone_rounded);

  const HubTab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// A white bar along the bottom of the hub with rounded top corners. The
/// open tab's icon sits on a soft mint pill.
class HubTabBar extends StatelessWidget {
  const HubTabBar({super.key, required this.tab, required this.onSelected});

  final HubTab tab;
  final ValueChanged<HubTab> onSelected;

  static const _corner = Radius.circular(AppRadius.card);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: _corner),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.10),
            blurRadius: AppSpacing.md,
            offset: const Offset(0, -AppSpacing.xxs),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: _corner),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: AppColors.mint.withValues(alpha: 0.28),
            height: 72,
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => AppText.bodySmall.copyWith(
                color: states.contains(WidgetState.selected)
                    ? AppColors.navy
                    : AppColors.navySoft,
              ),
            ),
            iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(
                size: 28,
                color: states.contains(WidgetState.selected)
                    ? AppColors.navy
                    : AppColors.navySoft,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: tab.index,
            onDestinationSelected: (index) => onSelected(HubTab.values[index]),
            destinations: [
              for (final item in HubTab.values)
                NavigationDestination(
                  icon: Icon(item.icon),
                  selectedIcon: Icon(item.selectedIcon),
                  label: item.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
