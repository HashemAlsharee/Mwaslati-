import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/firestore_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/transit/bus_line_card.dart';
import '../../core/widgets/transit/line_filter_bar.dart';
import '../../core/widgets/trip_details_widget.dart';
import '../../core/widgets/ui/skeleton.dart';
import '../../core/widgets/ui/state_views.dart';
import 'state/favorites_controller.dart';

/// Saved bus lines tab displaying passenger favorites persisted locally in
/// `SharedPreferences`.
class FavoritesScreen extends StatefulWidget {
  final FavoritesController? controller;

  const FavoritesScreen({super.key, this.controller});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late final FavoritesController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? FavoritesController();
    if (_ownsController) {
      _controller.initialize();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Future<void> _handleDismiss(BuildContext context, BusLine busLine) async {
    await _controller.removeFavorite(busLine);
    if (!context.mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text('تمت إزالة خط ${busLine.lineCode} من المفضلة'),
        action: SnackBarAction(
          label: 'تراجع',
          onPressed: () {
            _controller.restoreFavorite(busLine);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ChangeNotifierProvider<FavoritesController>.value(
      value: _controller,
      child: Scaffold(
        backgroundColor: scheme.surface,
        body: Consumer<FavoritesController>(
          builder: (
            BuildContext context,
            FavoritesController vm,
            Widget? _,
          ) {
            final List<BusLine> favorites = vm.favoriteBusLines;
            final List<BusLine> displayedFavorites =
                vm.filteredFavoriteBusLines;
            return RefreshIndicator(
              onRefresh: vm.initialize,
              child: CustomScrollView(
                slivers: <Widget>[
                  SliverAppBar(
                    pinned: true,
                    centerTitle: true,
                    backgroundColor: scheme.surface,
                    foregroundColor: scheme.onSurface,
                    surfaceTintColor: scheme.surfaceTint,
                    title: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Flexible(
                          child: Text(
                            'الخطوط المحفوظة',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!vm.isLoading && favorites.isNotEmpty) ...<Widget>[
                          const SizedBox(width: AppSpace.sm),
                          Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpace.sm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              '${favorites.length}',
                              style: textTheme.labelMedium
                                  ?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  )
                                  .tabular,
                            ),
                          ),
                        ],
                      ],
                    ),
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(1),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: scheme.outlineVariant,
                      ),
                    ),
                  ),
                  if (vm.isLoading)
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (BuildContext context, int index) =>
                            const BusLineCardSkeleton(),
                        childCount: 3,
                      ),
                    )
                  else if (vm.errorMessage != null && favorites.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: ErrorStateView(
                        title: 'تعذر تحميل الخطوط المحفوظة',
                        subtitle: vm.errorMessage!,
                        primaryLabel: 'إعادة المحاولة',
                        onPrimary: vm.initialize,
                      ),
                    )
                  else if (favorites.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyStateView(
                        icon: Icons.favorite_border_rounded,
                        title: 'لا توجد خطوط في المفضلة',
                        subtitle:
                            'أضف خطوطك المفضلة من شاشة الخريطة للوصول السريع إليها',
                        actionLabel: 'استكشف الخطوط القريبة',
                        onAction: () =>
                            MainNavigation.maybeSwitchTab(context, 0),
                      ),
                    )
                  else
                    ...[
                      SliverToBoxAdapter(
                        child: LineFilterBar(
                          query: vm.searchQuery,
                          selectedCapacity: vm.selectedCapacityFilter,
                          onQueryChanged: vm.setSearchQuery,
                          onCapacityChanged: vm.setCapacityFilter,
                        ),
                      ),
                      if (displayedFavorites.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.all(
                                AppSpace.xl,
                              ),
                              child: Text(
                                'لا توجد خطوط مطابقة للبحث أو السعة المختارة',
                                textAlign: TextAlign.center,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsetsDirectional.only(
                            top: AppSpace.sm,
                            bottom: AppSpace.xl,
                          ),
                          sliver: SliverList.builder(
                            itemCount: displayedFavorites.length,
                            itemBuilder: (BuildContext context, int index) {
                              final BusLine busLine = displayedFavorites[index];
                              final String direction =
                                  vm.directionFor(busLine.lineId);
                              final bool isExpanded =
                                  vm.isExpanded(busLine.lineId);
                              final List<LandmarkDistanceInfo> landmarks =
                                  isExpanded
                                      ? vm.landmarksFor(busLine, direction)
                                      : const <LandmarkDistanceInfo>[];

                              return Dismissible(
                                key: ValueKey<String>(
                                  'dismiss_${busLine.lineId}',
                                ),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  margin:
                                      const EdgeInsetsDirectional.symmetric(
                                    horizontal: AppSpace.lg,
                                    vertical: AppSpace.sm,
                                  ),
                                  padding:
                                      const EdgeInsetsDirectional.symmetric(
                                    horizontal: AppSpace.xl,
                                  ),
                                  alignment: AlignmentDirectional.centerEnd,
                                  decoration: BoxDecoration(
                                    color: scheme.errorContainer,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.card,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Text(
                                        'إزالة',
                                        style: textTheme.labelLarge?.copyWith(
                                          color: scheme.onErrorContainer,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpace.sm),
                                      Icon(
                                        Icons.delete_outline_rounded,
                                        color: scheme.onErrorContainer,
                                      ),
                                    ],
                                  ),
                                ),
                                onDismissed: (_) =>
                                    _handleDismiss(context, busLine),
                                child: BusLineCard(
                                  key: ValueKey<String>(busLine.lineId),
                                  busLine: busLine,
                                  index: index,
                                  selectedDirection: direction,
                                  isExpanded: isExpanded,
                                  landmarks: landmarks,
                                  onToggleExpand: () =>
                                      vm.toggleExpand(busLine.lineId),
                                  onDirectionChanged: (String nextDir) =>
                                      vm.selectDirection(
                                          busLine.lineId, nextDir),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
