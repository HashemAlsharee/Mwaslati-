import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/services/route_engine.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/transit_colors.dart';
import '../../../core/utils/geo_math.dart';
import '../../../core/widgets/trip_details_widget.dart';
import '../../../core/widgets/ui/line_badge.dart';

enum TimelineStepType { origin, walk, boardAndRide, transfer, arrive }

/// Immutable step model rendered by [TimelineStepTile].
@immutable
class TimelineStepData {
  final TimelineStepType type;
  final String title;
  final String subtitle;
  final double distanceMeters;
  final int estimatedMinutes;
  final RouteSegment? segment;
  final String? nextLineCode;
  final int segmentIndex;

  const TimelineStepData({
    required this.type,
    required this.title,
    this.subtitle = '',
    this.distanceMeters = 0.0,
    this.estimatedMinutes = 0,
    this.segment,
    this.nextLineCode,
    this.segmentIndex = 0,
  });
}

/// Renders one step along the vertical transit timeline rail.
class TimelineStepTile extends StatefulWidget {
  final TimelineStepData step;
  final bool isFirst;
  final bool isLast;
  final List<LandmarkDistanceInfo> stops;
  final RouteDirectionModel? routeDirection;
  final ValueChanged<LandmarkModel>? onLandmarkTap;

  const TimelineStepTile({
    super.key,
    required this.step,
    required this.isFirst,
    required this.isLast,
    this.stops = const <LandmarkDistanceInfo>[],
    this.routeDirection,
    this.onLandmarkTap,
  });

  @override
  State<TimelineStepTile> createState() => _TimelineStepTileState();
}

class _TimelineStepTileState extends State<TimelineStepTile> {
  bool _stopsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final TransitColors transit = TransitColors.of(context);
    final TimelineStepData step = widget.step;
    final RouteSegment? segment = step.segment;

    final Color nodeColor = switch (step.type) {
      TimelineStepType.origin => transit.boardStart,
      TimelineStepType.walk => transit.walk,
      TimelineStepType.boardAndRide => segment != null
          ? transit.lineColor(segment.routeColor, step.segmentIndex)
          : transit.lineFallbacks.first,
      TimelineStepType.transfer => transit.transfer,
      TimelineStepType.arrive => transit.alightEnd,
    };

    final bool isDashed = step.type == TimelineStepType.walk ||
        step.type == TimelineStepType.transfer;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TimelineRail(
            isFirst: widget.isFirst,
            isLast: widget.isLast,
            type: step.type,
            color: nodeColor,
            isDashed: isDashed,
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSpace.sm),
              child: switch (step.type) {
                TimelineStepType.origin => _EndpointCard(
                    title: step.title,
                    subtitle: step.subtitle,
                    accent: transit.boardStart,
                  ),
                TimelineStepType.arrive => _EndpointCard(
                    title: step.title,
                    subtitle: step.subtitle,
                    accent: transit.alightEnd,
                  ),
                TimelineStepType.walk => _WalkStepCard(
                    title: step.title,
                    subtitle: step.subtitle,
                    distanceMeters: step.distanceMeters,
                    estimatedMinutes: step.estimatedMinutes,
                  ),
                TimelineStepType.transfer => _TransferStepCard(
                    title: step.title,
                    distanceMeters: step.distanceMeters,
                  ),
                TimelineStepType.boardAndRide => _RideSegmentCard(
                    segment: segment!,
                    segmentColor: nodeColor,
                    stops: widget.stops,
                    routeDirection: widget.routeDirection,
                    stopsExpanded: _stopsExpanded,
                    onToggleStops: () {
                      setState(() {
                        _stopsExpanded = !_stopsExpanded;
                      });
                    },
                    onLandmarkTap: widget.onLandmarkTap,
                  ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineRail extends StatelessWidget {
  final bool isFirst;
  final bool isLast;
  final TimelineStepType type;
  final Color color;
  final bool isDashed;

  const _TimelineRail({
    required this.isFirst,
    required this.isLast,
    required this.type,
    required this.color,
    required this.isDashed,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TransitColors transit = TransitColors.of(context);
    final IconData icon = switch (type) {
      TimelineStepType.origin => Icons.trip_origin_rounded,
      TimelineStepType.walk => Icons.directions_walk_rounded,
      TimelineStepType.boardAndRide => Icons.directions_bus_rounded,
      TimelineStepType.transfer => Icons.sync_alt_rounded,
      TimelineStepType.arrive => Icons.flag_rounded,
    };

    final bool filled = type == TimelineStepType.origin ||
        type == TimelineStepType.boardAndRide ||
        type == TimelineStepType.arrive;

    final Color iconForeground = type == TimelineStepType.boardAndRide
        ? transit.onLineColor(color)
        : filled
            ? scheme.surface
            : color;

    return SizedBox(
      width: 28,
      child: Column(
        children: [
          Expanded(
            flex: 1,
            child: isFirst
                ? const SizedBox.shrink()
                : _RailConnector(color: scheme.outlineVariant, dashed: isDashed),
          ),
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: filled ? color : color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: filled ? null : Border.all(color: color, width: 1.5),
            ),
            child: Icon(icon, size: 14, color: iconForeground),
          ),
          Expanded(
            flex: 3,
            child: isLast
                ? const SizedBox.shrink()
                : _RailConnector(
                    color: type == TimelineStepType.boardAndRide
                        ? color.withValues(alpha: 0.45)
                        : scheme.outlineVariant,
                    dashed: isDashed,
                  ),
          ),
        ],
      ),
    );
  }
}

class _RailConnector extends StatelessWidget {
  final Color color;
  final bool dashed;

  const _RailConnector({
    required this.color,
    required this.dashed,
  });

  @override
  Widget build(BuildContext context) {
    if (!dashed) {
      return Container(width: 2, color: color);
    }
    return CustomPaint(
      size: const Size(2, double.infinity),
      painter: _DashedLinePainter(color: color),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;

  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    const double dashHeight = 4;
    const double dashSpace = 4;
    final double x = size.width / 2;
    double y = 2;
    while (y < size.height - 2) {
      canvas.drawLine(
        Offset(x, y),
        Offset(x, (y + dashHeight).clamp(0, size.height)),
        paint,
      );
      y += dashHeight + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _EndpointCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color accent;

  const _EndpointCard({
    required this.title,
    required this.subtitle,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: textTheme.labelMedium?.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: textTheme.titleSmall?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WalkStepCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final double distanceMeters;
  final int estimatedMinutes;

  const _WalkStepCard({
    required this.title,
    required this.subtitle,
    required this.distanceMeters,
    required this.estimatedMinutes,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TransitColors transit = TransitColors.of(context);

    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpace.md),
      decoration: BoxDecoration(
        color: transit.walk.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: transit.walk.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Text(
                GeoMath.formatDistance(distanceMeters),
                style: textTheme.labelMedium
                    ?.copyWith(
                      color: transit.walk,
                      fontWeight: FontWeight.w700,
                    )
                    .tabular,
              ),
            ],
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            Text(
              subtitle,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TransferStepCard extends StatelessWidget {
  final String title;
  final double distanceMeters;

  const _TransferStepCard({
    required this.title,
    required this.distanceMeters,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TransitColors transit = TransitColors.of(context);

    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpace.md),
      decoration: BoxDecoration(
        color: transit.transfer.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: transit.transfer.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.sync_alt_rounded,
                size: 18,
                color: transit.transfer,
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  title,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (distanceMeters > 5) ...[
            const SizedBox(height: AppSpace.xs),
            Text(
              'مسافة المشي للتحويل: ${GeoMath.formatDistance(distanceMeters)}',
              style: textTheme.labelSmall
                  ?.copyWith(color: transit.transfer)
                  .tabular,
            ),
          ],
        ],
      ),
    );
  }
}

class _RideSegmentCard extends StatelessWidget {
  final RouteSegment segment;
  final Color segmentColor;
  final List<LandmarkDistanceInfo> stops;
  final RouteDirectionModel? routeDirection;
  final bool stopsExpanded;
  final VoidCallback onToggleStops;
  final ValueChanged<LandmarkModel>? onLandmarkTap;

  const _RideSegmentCard({
    required this.segment,
    required this.segmentColor,
    required this.stops,
    required this.routeDirection,
    required this.stopsExpanded,
    required this.onToggleStops,
    this.onLandmarkTap,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TransitColors transit = TransitColors.of(context);

    final String directionLabel = segment.direction == DirectionType.BACK
        ? 'عودة (BACK)'
        : 'ذهاب (GO)';
    final String currencyLabel =
        segment.fare.currency == 'YER' ? 'ريال' : segment.fare.currency;

    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: segmentColor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              LineBadge(
                lineCode: segment.lineCode,
                color: segmentColor,
                compact: true,
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  segment.displayNameAr.isNotEmpty
                      ? segment.displayNameAr
                      : segment.busLineName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: segmentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                ),
                child: Text(
                  'اتجاه: $directionLabel',
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                GeoMath.formatDistance(segment.distanceMeters),
                style: textTheme.labelMedium
                    ?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    )
                    .tabular,
              ),
              Text(
                'سعة ${PassengerCapacityFormatter.format(segment.passengerCapacity)}',
                style: textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant)
                    .tabular,
              ),
              Text(
                '${segment.fare.amount} $currencyLabel',
                style: textTheme.labelMedium
                    ?.copyWith(
                      color: transit.boardStart,
                      fontWeight: FontWeight.w700,
                    )
                    .tabular,
              ),
            ],
          ),
          const Divider(height: AppSpace.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.login_rounded, color: transit.boardStart, size: 18),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: textTheme.bodySmall?.copyWith(color: scheme.onSurface),
                    children: [
                      const TextSpan(
                        text: 'نقطة الصعود: ',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: segment.startLandmarkName),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.logout_rounded, color: transit.alightEnd, size: 18),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: textTheme.bodySmall?.copyWith(color: scheme.onSurface),
                    children: [
                      const TextSpan(
                        text: 'نقطة النزول: ',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: segment.endLandmarkName),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (stops.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            InkWell(
              onTap: onToggleStops,
              borderRadius: BorderRadius.circular(AppRadius.chip),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        stopsExpanded
                            ? 'إخفاء المحطات'
                            : 'عرض المحطات (${stops.length})',
                        style: textTheme.labelMedium
                            ?.copyWith(color: scheme.primary)
                            .tabular,
                      ),
                    ),
                    Icon(
                      stopsExpanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: scheme.primary,
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: AppMotion.state(context),
              curve: AppCurves.enter,
              alignment: AlignmentDirectional.topCenter,
              child: stopsExpanded
                  ? TripDetailsWidget(
                      landmarks: stops,
                      color: segmentColor,
                      routeDirection: routeDirection,
                      onLandmarkTap: onLandmarkTap,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }
}
