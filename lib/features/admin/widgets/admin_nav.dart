import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import '../state/admin_dashboard_controller.dart';

/// Permanent RTL NavigationRail displayed on wide/desktop viewports (`>= 800dp`).
class AdminNavigationRail extends StatelessWidget {
  final int selectedIndex;
  final bool extended;
  final ValueChanged<int> onSelected;

  const AdminNavigationRail({
    super.key,
    required this.selectedIndex,
    required this.extended,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return NavigationRail(
      extended: extended,
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelected,
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: scheme.secondaryContainer,
      selectedIconTheme: IconThemeData(color: scheme.onSecondaryContainer),
      unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      selectedLabelTextStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
      unselectedLabelTextStyle:
          Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
      destinations: kAdminModules.map((AdminModuleMeta m) {
        return NavigationRailDestination(
          icon: Icon(m.icon),
          label: Text(m.titleAr),
        );
      }).toList(),
    );
  }
}

/// Drawer displayed on compact screens (`< 800dp`) for switching Admin modules.
class AdminNavigationDrawer extends StatelessWidget {
  final int selectedIndex;
  final String adminEmail;
  final ValueChanged<int> onSelected;

  const AdminNavigationDrawer({
    super.key,
    required this.selectedIndex,
    required this.adminEmail,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Drawer(
      child: Column(
        children: <Widget>[
          UserAccountsDrawerHeader(
            decoration: BoxDecoration(color: scheme.primaryContainer),
            currentAccountPicture: CircleAvatar(
              backgroundColor: scheme.secondary,
              child: Icon(
                Icons.admin_panel_settings_rounded,
                color: scheme.onSecondary,
                size: 32,
              ),
            ),
            accountName: Text(
              'المشرف العام (SUPER_ADMIN)',
              style: textTheme.titleSmall?.copyWith(
                color: scheme.onPrimaryContainer,
                fontWeight: FontWeight.w800,
              ),
            ),
            accountEmail: Text(
              adminEmail,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: kAdminModules.length,
              itemBuilder: (BuildContext ctx, int idx) {
                final AdminModuleMeta m = kAdminModules[idx];
                final bool selected = selectedIndex == idx;
                return ListTile(
                  leading: Icon(
                    m.icon,
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    m.titleAr,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                      color: scheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    m.collectionName,
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  selected: selected,
                  selectedTileColor:
                      scheme.secondaryContainer.withValues(alpha: 0.35),
                  onTap: () {
                    onSelected(idx);
                    Navigator.of(ctx).pop();
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal chip strip shown at the top of mobile viewports (`< 800dp`).
class AdminMobileModuleStrip extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const AdminMobileModuleStrip({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      color: scheme.surfaceContainerLow,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xs,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List<Widget>.generate(kAdminModules.length, (int idx) {
            final AdminModuleMeta m = kAdminModules[idx];
            final bool selected = selectedIndex == idx;
            return Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: ChoiceChip(
                avatar: Icon(
                  m.icon,
                  size: 16,
                  color: selected
                      ? scheme.onSecondary
                      : scheme.onSurfaceVariant,
                ),
                label: Text(
                  m.titleAr,
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? scheme.onSecondary : scheme.onSurface,
                  ),
                ),
                selectedColor: scheme.secondary,
                selected: selected,
                onSelected: (_) => onSelected(idx),
              ),
            );
          }),
        ),
      ),
    );
  }
}
