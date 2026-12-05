import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/models/models.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/transit/bus_line_card.dart';
import '../../../core/widgets/transit/line_filter_bar.dart';
import '../../../core/widgets/trip_details_widget.dart';
import '../../../core/widgets/ui/app_sheet.dart';
import '../state/home_controller.dart';
import 'home_status_views.dart';
import 'nearby_sheet_header.dart';

/// Snap-detent bottom sheet displaying nearby bus lines, skeleton loading, or
/// inline recoverable errors.
class NearbyLinesSheet extends StatelessWidget {
  final DraggableScrollableController? sheetController;
  final void Function(BusLine busLine, int index, String direction)
      onShowLineOnMap;
  final Future<void> Function(
    BusLine busLine,
    int index,
    String direction,
  ) onDirectionChanged;
  final ValueChanged<LandmarkModel> onLandmarkTap;

  const NearbyLinesSheet({
    super.key,
    this.sheetController,
    required this.onShowLineOnMap,
    required this.onDirectionChanged,
    required this.onLandmarkTap,
  });

  @override
  Widget build(BuildContext context) {
    final HomeController controller = context.read<HomeController>();
    final double screenHeight = MediaQuery.sizeOf(context).height;

    return NotificationListener<DraggableScrollableNotification>(
      onNotification: (DraggableScrollableNotification notification) {
        controller.updateSheetExtent(notification.extent, screenHeight);
        return false;
      },
      child: DraggableScrollableSheet(
        controller: sheetController,
        initialChildSize: 0.28,
        minChildSize: 0.18,
        maxChildSize: 0.85,
        snap: true,
        snapSizes: HomeController.snapDetents,
        builder: (BuildContext context, ScrollController scrollController) {
          return AppSheet(
            child: Consumer<HomeController>(
              builder: (
                BuildContext context,
                HomeController vm,
                Widget? _,
              ) {
                final List<BusLine> displayedLines = vm.filteredBusLines;
                return Column(
                  children: [
                    NearbySheetHeader(
                      lineCount: vm.busLines.length,
                      walkingThreshold: vm.systemSettings?.walkingThreshold,
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: switch (vm.status) {
                        HomeLoadStatus.loading => HomeLoadingSheetList(
                            scrollController: scrollController,
                          ),
                        HomeLoadStatus.error => HomeErrorSheetView(
                            scrollController: scrollController,
                            message: vm.errorMessage ?? 'حدث خطأ أثناء تحميل البيانات',
                            onRetry: vm.initialize,
                            onDismiss: vm.dismissErrorToReadyMap,
                          ),
                        HomeLoadStatus.ready when vm.busLines.isEmpty =>
                          HomeEmptySheetView(
                            scrollController: scrollController,
                            onRetry: vm.initialize,
                          ),
                        HomeLoadStatus.ready => CustomScrollView(
                            controller: scrollController,
                            slivers: <Widget>[
                              SliverToBoxAdapter(
                                child: LineFilterBar(
                                  query: vm.searchQuery,
                                  selectedCapacity: vm.selectedCapacityFilter,
                                  onQueryChanged: vm.setSearchQuery,
                                  onCapacityChanged: vm.setCapacityFilter,
                                ),
                              ),
                              if (displayedLines.isEmpty)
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
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                  ),
                                )
                              else
                                SliverPadding(
                                  padding: const EdgeInsetsDirectional.only(
                                    top: AppSpace.xs,
                                    bottom: AppSpace.xl,
                                  ),
                                  sliver: SliverList.builder(
                                    itemCount: displayedLines.length,
                                    itemBuilder:
                                        (BuildContext context, int index) {
                                      final BusLine busLine =
                                          displayedLines[index];
                                      final String direction =
                                          vm.directionFor(busLine.lineId);
                                      final bool isExpanded =
                                          vm.expandedLineId == busLine.lineId;
                                      final bool isFocused =
                                          vm.focusedLineId == busLine.lineId;
                                      final List<LandmarkDistanceInfo>
                                          landmarks = isExpanded
                                              ? vm.landmarksFor(
                                                  busLine,
                                                  direction,
                                                )
                                              : const <LandmarkDistanceInfo>[];

                                      return BusLineCard(
                                        key: ValueKey<String>(busLine.lineId),
                                        busLine: busLine,
                                        index: index,
                                        selectedDirection: direction,
                                        isExpanded: isExpanded,
                                        isFocused: isFocused,
                                        landmarks: landmarks,
                                        onToggleExpand: () =>
                                            vm.toggleExpand(busLine.lineId),
                                        onDirectionChanged: (String nextDir) =>
                                            onDirectionChanged(
                                          busLine,
                                          index,
                                          nextDir,
                                        ),
                                        onShowOnMap: () => onShowLineOnMap(
                                          busLine,
                                          index,
                                          direction,
                                        ),
                                        onLandmarkTap: onLandmarkTap,
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                      },
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}
