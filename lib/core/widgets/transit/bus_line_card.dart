import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_tokens.dart';
import '../../theme/app_typography.dart';
import '../../theme/transit_colors.dart';
import '../trip_details_widget.dart';
import '../ui/direction_toggle.dart';
import '../ui/line_badge.dart';
import 'favorite_button.dart';

/// Shared transit bus line card used on [HomeScreen] and [FavoritesScreen].
///
/// Isolates favorite toggles inside [FavoriteButton] and expands smoothly
/// via [AnimatedSize] wired through [AppMotion.state].
class BusLineCard extends StatelessWidget {
  final BusLine busLine;
  final int index;
  final String selectedDirection;
  final bool isExpanded;
  final bool isFocused;
  final List<LandmarkDistanceInfo> landmarks;
  final ValueChanged<String> onDirectionChanged;
  final VoidCallback? onToggleExpand;
  final VoidCallback? onShowOnMap;
  final ValueChanged<LandmarkModel>? onLandmarkTap;
  final Color? lineColorOverride;

  const BusLineCard({
    super.key,
    required this.busLine,
    this.index = 0,
    required this.selectedDirection,
    required this.isExpanded,
    this.isFocused = false,
    required this.landmarks,
    required this.onDirectionChanged,
    this.onToggleExpand,
    this.onShowOnMap,
    this.onLandmarkTap,
    this.lineColorOverride,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TransitColors transit = TransitColors.of(context);
    final Color color =
        lineColorOverride ?? transit.lineColor(busLine.routeColor, index);
    final RouteDirectionModel? activeDirModel =
        busLine.directionModelFor(selectedDirection);

    return Container(
      margin: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: isFocused ? color : scheme.outlineVariant,
          width: isFocused ? 2.0 : 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onToggleExpand,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpace.md,
                  AppSpace.md,
                  AppSpace.sm,
                  AppSpace.sm,
                ),
                child: Row(
                  children: [
                    LineBadge(lineCode: busLine.lineCode, color: color),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            busLine.nameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (activeDirModel != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              _formatSummaryLine(activeDirModel),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant)
                                  .tabular,
                            ),
                          ],
                        ],
                      ),
                    ),
                    FavoriteButton(
                      lineId: busLine.lineId,
                      lineCode: busLine.lineCode,
                      activeColor: color,
                    ),
                    if (onToggleExpand != null)
                      Semantics(
                        button: true,
                        label: isExpanded ? 'إخفاء المحطات' : 'عرض المحطات',
                        excludeSemantics: true,
                        child: IconButton(
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          tooltip: isExpanded ? 'إخفاء المحطات' : 'عرض المحطات',
                          onPressed: onToggleExpand,
                          icon: Icon(
                            isExpanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpace.md,
                0,
                AppSpace.md,
                AppSpace.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DirectionToggle(
                    selectedDirection: selectedDirection,
                    activeColor: color,
                    hasBackDirection: busLine.hasBackDirection,
                    onChanged: onDirectionChanged,
                  ),
                  if (onShowOnMap != null) ...[
                    const SizedBox(height: AppSpace.sm),
                    Semantics(
                      label: 'عرض في الخريطة',
                      hint: 'عرض مسار الخط واتجاه المشي على الخريطة',
                      button: true,
                      excludeSemantics: true,
                      child: FilledButton.tonalIcon(
                        onPressed: onShowOnMap,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                          backgroundColor: isFocused
                              ? color
                              : scheme.surfaceContainerHigh,
                          foregroundColor: isFocused
                              ? transit.onLineColor(color)
                              : scheme.onSurface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.input),
                          ),
                        ),
                        icon: const Icon(Icons.map_outlined, size: 18),
                        label: const Text('عرض في الخريطة'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            AnimatedSize(
              duration: AppMotion.state(context),
              curve: AppCurves.enter,
              alignment: AlignmentDirectional.topCenter,
              child: isExpanded
                  ? Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpace.md,
                        0,
                        AppSpace.md,
                        AppSpace.md,
                      ),
                      child: TripDetailsWidget(
                        landmarks: landmarks,
                        routeDirection: activeDirModel,
                        color: color,
                        onLandmarkTap: onLandmarkTap,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  String _formatSummaryLine(RouteDirectionModel dir) {
    final String currency = dir.fare.currency == 'YER' ? 'ريال' : dir.fare.currency;
    final String cap = dir.passengerCapacity.isNotEmpty
        ? dir.passengerCapacity
        : busLine.passengerCapacity;
    return '${dir.fare.amount} $currency • سعة ${PassengerCapacityFormatter.format(cap)} • ${dir.distanceKm.toStringAsFixed(1)} كم';
  }
}
