import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_motion.dart';
import '../theme/app_tokens.dart';
import '../theme/app_typography.dart';
import '../theme/transit_colors.dart';
import 'ui/metric_tile.dart';

/// Strongly-typed view model representing a landmark along with its calculated
/// distance from the user's current position.
class LandmarkDistanceInfo {
  final LandmarkModel landmark;
  final double distanceMeters;
  final String formattedDistance;

  const LandmarkDistanceInfo({
    required this.landmark,
    required this.distanceMeters,
    required this.formattedDistance,
  });

  String get landmarkId => landmark.landmarkId;
  String get name => landmark.nameAr;
  String get nameAr => landmark.nameAr;
  String get nameEn => landmark.nameEn;
  LandmarkCategory get category => landmark.category;
}

/// Search result returned when querying the independent `landmarks` collection,
/// linking each matching [LandmarkModel] with the active [RouteDirectionModel]s
/// and [BusLineModel]s that pass through it via `landmarkIds[]`.
class LandmarkSearchResult {
  final LandmarkModel landmark;
  final List<RouteDirectionModel> passingDirections;
  final List<BusLineModel> passingLines;

  const LandmarkSearchResult({
    required this.landmark,
    required this.passingDirections,
    required this.passingLines,
  });
}

/// Helper returning localized Arabic labels and icons for [LandmarkCategory].
class LandmarkCategoryUiHelper {
  const LandmarkCategoryUiHelper._();

  static String labelAr(LandmarkCategory category) => switch (category) {
        LandmarkCategory.EDUCATION => 'تعليمي',
        LandmarkCategory.HOSPITAL => 'مستشفى',
        LandmarkCategory.GOVERNMENT => 'حكومي',
        LandmarkCategory.MARKET => 'سوق',
        LandmarkCategory.MALL => 'مول',
        LandmarkCategory.PARK => 'حديقة',
        LandmarkCategory.STATION => 'محطة',
        LandmarkCategory.OTHER => 'معلم',
      };

  static IconData iconFor(LandmarkCategory category) => switch (category) {
        LandmarkCategory.EDUCATION => Icons.school,
        LandmarkCategory.HOSPITAL => Icons.local_hospital,
        LandmarkCategory.GOVERNMENT => Icons.account_balance,
        LandmarkCategory.MARKET => Icons.storefront,
        LandmarkCategory.MALL => Icons.shopping_bag,
        LandmarkCategory.PARK => Icons.park,
        LandmarkCategory.STATION => Icons.directions_bus,
        LandmarkCategory.OTHER => Icons.place,
      };
}

/// Shared widget displaying the ordered stop rail and calculated distances
/// for a selected bus line direction (`GO` or `BACK`).
class TripDetailsWidget extends StatelessWidget {
  final List<LandmarkDistanceInfo> landmarks;
  final Color color;
  final RouteDirectionModel? routeDirection;
  final ValueChanged<LandmarkModel>? onLandmarkTap;

  const TripDetailsWidget({
    super.key,
    required this.landmarks,
    required this.color,
    this.routeDirection,
    this.onLandmarkTap,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String? startId = routeDirection?.startLandmarkId;
    final String? endId = routeDirection?.endLandmarkId;

    return Container(
      margin: const EdgeInsetsDirectional.only(top: AppSpace.xs),
      padding: const EdgeInsetsDirectional.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (routeDirection != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.md,
                vertical: AppSpace.sm,
              ),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              child: Text(
                routeDirection!.displayNameAr,
                style: textTheme.titleSmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    dense: true,
                    icon: Icons.straighten_rounded,
                    value: '${routeDirection!.distanceKm.toStringAsFixed(1)} كم',
                    label: 'المسافة',
                    accentColor: color,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: MetricTile(
                    dense: true,
                    icon: Icons.groups_rounded,
                    value: PassengerCapacityFormatter.format(
                      routeDirection!.passengerCapacity,
                    ),
                    label: 'سعة الباص',
                    accentColor: color,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: MetricTile(
                    dense: true,
                    icon: Icons.payments_outlined,
                    value:
                        '${routeDirection!.fare.amount} ${routeDirection!.fare.currency == 'YER' ? 'ريال' : routeDirection!.fare.currency}',
                    label: 'التكلفة',
                    accentColor: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  'أماكن المحطات والمعالم',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Text(
                'المسافة',
                style: textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          if (landmarks.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: AppSpace.md,
              ),
              child: Text(
                'لا توجد محطات مسجلة لهذا الاتجاه',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            )
          else
            _CollapsibleStopRailList(
              landmarks: landmarks,
              color: color,
              startId: startId,
              endId: endId,
              onLandmarkTap: onLandmarkTap,
            ),
        ],
      ),
    );
  }
}

class _CollapsibleStopRailList extends StatefulWidget {
  final List<LandmarkDistanceInfo> landmarks;
  final Color color;
  final String? startId;
  final String? endId;
  final ValueChanged<LandmarkModel>? onLandmarkTap;

  const _CollapsibleStopRailList({
    required this.landmarks,
    required this.color,
    this.startId,
    this.endId,
    this.onLandmarkTap,
  });

  @override
  State<_CollapsibleStopRailList> createState() =>
      _CollapsibleStopRailListState();
}

class _CollapsibleStopRailListState extends State<_CollapsibleStopRailList> {
  static const int _collapseThreshold = 8;
  static const int _headCount = 3;
  static const int _tailCount = 2;

  bool _expanded = false;

  @override
  void didUpdateWidget(covariant _CollapsibleStopRailList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startId != widget.startId ||
        oldWidget.endId != widget.endId ||
        oldWidget.landmarks.length != widget.landmarks.length) {
      _expanded = false;
    }
  }

  Widget _buildRowForIndex(BuildContext context, int i) {
    final TransitColors transit = TransitColors.of(context);
    final LandmarkDistanceInfo item = widget.landmarks[i];
    final bool isStart =
        (widget.startId != null && item.landmarkId == widget.startId) ||
            (widget.startId == null && i == 0);
    final bool isEnd =
        (widget.endId != null && item.landmarkId == widget.endId) ||
            (widget.endId == null &&
                i == widget.landmarks.length - 1 &&
                widget.landmarks.length > 1);

    final Color dotColor = isStart
        ? transit.boardStart
        : isEnd
            ? transit.alightEnd
            : widget.color;

    return _StopRailRow(
      item: item,
      isFirst: i == 0,
      isLast: i == widget.landmarks.length - 1,
      isStart: isStart,
      isEnd: isEnd,
      dotColor: dotColor,
      lineColor: widget.color,
      onTap: widget.onLandmarkTap != null
          ? () => widget.onLandmarkTap!(item.landmark)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canCollapse = widget.landmarks.length > _collapseThreshold;
    final int hiddenCount = widget.landmarks.length - (_headCount + _tailCount);

    return AnimatedSize(
      duration: AppMotion.state(context),
      curve: AppCurves.enter,
      alignment: AlignmentDirectional.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!canCollapse || _expanded) ...[
            for (int i = 0; i < widget.landmarks.length; i++)
              _buildRowForIndex(context, i),
            if (canCollapse)
              _StopRailCollapseButton(
                label: 'طي المحطات الفرعية',
                icon: Icons.unfold_less_rounded,
                onTap: () => setState(() => _expanded = false),
              ),
          ] else ...[
            for (int i = 0; i < _headCount; i++) _buildRowForIndex(context, i),
            _StopRailExpandRow(
              hiddenCount: hiddenCount,
              lineColor: widget.color,
              onTap: () => setState(() => _expanded = true),
            ),
            for (int i = widget.landmarks.length - _tailCount;
                i < widget.landmarks.length;
                i++)
              _buildRowForIndex(context, i),
          ],
        ],
      ),
    );
  }
}

class _StopRailExpandRow extends StatelessWidget {
  final int hiddenCount;
  final Color lineColor;
  final VoidCallback onTap;

  const _StopRailExpandRow({
    required this.hiddenCount,
    required this.lineColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String label = 'عرض $hiddenCount محطات أخرى';

    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: IntrinsicHeight(
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.xs,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 24,
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            width: 2,
                            color: lineColor.withValues(alpha: 0.35),
                          ),
                        ),
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: lineColor.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: lineColor.withValues(alpha: 0.45),
                              width: 1,
                            ),
                          ),
                          child: Icon(
                            Icons.unfold_more_rounded,
                            size: 14,
                            color: lineColor,
                          ),
                        ),
                        Expanded(
                          child: Container(
                            width: 2,
                            color: lineColor.withValues(alpha: 0.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpace.sm,
                          vertical: AppSpace.xs,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(AppRadius.chip),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelMedium
                              ?.copyWith(color: scheme.primary)
                              .tabular,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StopRailCollapseButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _StopRailCollapseButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: scheme.primary),
              const SizedBox(width: AppSpace.xs),
              Text(
                label,
                style: textTheme.labelMedium?.copyWith(color: scheme.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StopRailRow extends StatelessWidget {
  final LandmarkDistanceInfo item;
  final bool isFirst;
  final bool isLast;
  final bool isStart;
  final bool isEnd;
  final Color dotColor;
  final Color lineColor;
  final VoidCallback? onTap;

  const _StopRailRow({
    required this.item,
    required this.isFirst,
    required this.isLast,
    required this.isStart,
    required this.isEnd,
    required this.dotColor,
    required this.lineColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String categoryLabel = LandmarkCategoryUiHelper.labelAr(item.category);

    return Semantics(
      button: onTap != null,
      label: '${item.nameAr}، $categoryLabel، المسافة ${item.formattedDistance}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: IntrinsicHeight(
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.xs,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 24,
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            width: 2,
                            color: isFirst
                                ? Colors.transparent
                                : lineColor.withValues(alpha: 0.35),
                          ),
                        ),
                        Container(
                          width: isStart || isEnd ? 14 : 10,
                          height: isStart || isEnd ? 14 : 10,
                          decoration: BoxDecoration(
                            color: isStart || isEnd
                                ? dotColor
                                : scheme.surface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: dotColor,
                              width: isStart || isEnd ? 2 : 2.5,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            width: 2,
                            color: isLast
                                ? Colors.transparent
                                : lineColor.withValues(alpha: 0.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        vertical: AppSpace.sm,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Wrap(
                                  spacing: AppSpace.xs,
                                  runSpacing: 2,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      item.nameAr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: scheme.onSurface,
                                        fontWeight: isStart || isEnd
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    if (isStart || isEnd)
                                      Container(
                                        padding:
                                            const EdgeInsetsDirectional.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: dotColor.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.chip,
                                          ),
                                        ),
                                        child: Text(
                                          isStart ? 'البداية' : 'النهاية',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.labelSmall?.copyWith(
                                            color: dotColor,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Icon(
                                      LandmarkCategoryUiHelper.iconFor(
                                        item.category,
                                      ),
                                      size: 13,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: AppSpace.xs),
                                    Flexible(
                                      child: Text(
                                        categoryLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpace.sm,
                              vertical: AppSpace.xs,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(AppRadius.chip),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.formattedDistance,
                                  style: textTheme.labelMedium
                                      ?.copyWith(color: scheme.onSurface)
                                      .tabular,
                                ),
                                const SizedBox(width: AppSpace.xs),
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
