import 'package:flutter/material.dart';
import '../../features/favorites/favorites_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/more/more_screen.dart';
import '../../features/plan/plan_screen.dart';

/// Inherited scope exposing the active tab index and programmatic tab switcher
/// to descendant tabs (e.g., jumping from Favorites empty state back to Home).
class MainTabScope extends InheritedWidget {
  final int currentIndex;
  final ValueChanged<int> switchTab;

  const MainTabScope({
    super.key,
    required this.currentIndex,
    required this.switchTab,
    required super.child,
  });

  static MainTabScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MainTabScope>();
  }

  @override
  bool updateShouldNotify(MainTabScope oldWidget) {
    return currentIndex != oldWidget.currentIndex;
  }
}

class MainNavigation extends StatefulWidget {
  /// Optional tab list override primarily for isolated widget testing.
  final List<Widget>? screens;

  const MainNavigation({super.key, this.screens});

  /// Switches the active bottom navigation tab if a [MainTabScope] is present.
  static bool maybeSwitchTab(BuildContext context, int index) {
    final MainTabScope? scope =
        context.getInheritedWidgetOfExactType<MainTabScope>();
    if (scope == null) return false;
    scope.switchTab(index);
    return true;
  }

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;
  final Set<int> _visitedTabs = <int>{0};

  static const List<Widget> _defaultScreens = <Widget>[
    HomeScreen(),
    PlanScreen(),
    FavoritesScreen(),
    MoreScreen(),
  ];

  List<Widget> get _tabs => widget.screens ?? _defaultScreens;

  void _onItemTapped(int index) {
    if (index < 0 || index >= _tabs.length) return;
    if (_selectedIndex == index && _visitedTabs.contains(index)) return;
    setState(() {
      _selectedIndex = index;
      _visitedTabs.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> tabs = _tabs;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return MainTabScope(
      currentIndex: _selectedIndex,
      switchTab: _onItemTapped,
      child: PopScope(
        canPop: _selectedIndex == 0,
        onPopInvokedWithResult: (bool didPop, Object? _) {
          if (!didPop && _selectedIndex != 0) {
            _onItemTapped(0);
          }
        },
        child: Scaffold(
          body: IndexedStack(
            index: _selectedIndex,
            children: List<Widget>.generate(tabs.length, (int i) {
              return TickerMode(
                enabled: i == _selectedIndex,
                child: _visitedTabs.contains(i)
                    ? tabs[i]
                    : const SizedBox.shrink(),
              );
            }),
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: scheme.outlineVariant, width: 1),
              ),
            ),
            child: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _onItemTapped,
              destinations: const <NavigationDestination>[
                NavigationDestination(
                  icon: Icon(Icons.directions_bus_outlined),
                  selectedIcon: Icon(Icons.directions_bus),
                  label: 'ابدأ',
                ),
                NavigationDestination(
                  icon: Icon(Icons.alt_route_outlined),
                  selectedIcon: Icon(Icons.alt_route),
                  label: 'خطط',
                ),
                NavigationDestination(
                  icon: Icon(Icons.favorite_outline),
                  selectedIcon: Icon(Icons.favorite),
                  label: 'المفضل',
                ),
                NavigationDestination(
                  icon: Icon(Icons.menu_outlined),
                  selectedIcon: Icon(Icons.menu),
                  label: 'المزيد',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
