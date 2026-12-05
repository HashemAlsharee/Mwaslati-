import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/services/route_engine.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/transit_colors.dart';
import '../../../core/utils/geo_math.dart';
import '../../../core/widgets/ui/metric_tile.dart';

/// Displays the hero total distance, direct/transfer status pill, and
/// tabular distance/capacity/fare/transfer metrics for a planned [RouteResult].
class TripSummaryHeader extends StatelessWidget {
  final RouteResult result;

  const TripSummaryHeader({
    super.key,
    required this.result,
  });

  String _capacityLabel(bool isWalkingOnly) {
    if (isWalkingOnly || result.segments.isEmpty) {
      return 'مشي';
    }
    final List<String> caps = result.segments
        .map((RouteSegment s) => s.passengerCapacity.trim())
        .where((String c) => c.isNotEmpty)
        .toList();
    if (caps.isEmpty) return 'غير محدد';
    final Set<String> unique = caps.toSet();
    if (unique.length == 1) {
      return PassengerCapacityFormatter.format(unique.first);
    }
    return '${caps.join(' ← ')} راكب';
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TransitColors transit = TransitColors.of(context);

    final bool isWalkingOnly = result.status == 'walking';
    final bool isDirect = !isWalkingOnly && result.transferCount == 0;

    final Color pillColor = isWalkingOnly
        ? transit.walk
        : isDirect
            ? transit.boardStart
            : transit.transfer;
    final IconData pillIcon = isWalkingOnly
        ? Icons.directions_walk_rounded
        : isDirect
            ? Icons.check_circle_outline_rounded
            : Icons.sync_alt_rounded;
    final String pillLabel = isWalkingOnly
        ? 'مشي مباشر'
        : isDirect
            ? 'مباشر'
            : '${result.transferCount} تحويل';

    final String currencyLabel =
        result.totalFare.currency == 'YER' ? 'ريال' : result.totalFare.currency;

    final List<Widget> tiles = <Widget>[
      MetricTile(
        dense: true,
        icon: Icons.straighten_rounded,
        label: 'إجمالي المسافة',
        value: GeoMath.formatDistance(result.totalDistanceMeters),
        accentColor: scheme.primary,
      ),
      MetricTile(
        dense: true,
        icon: Icons.groups_rounded,
        label: 'سعة الباص',
        value: _capacityLabel(isWalkingOnly),
        accentColor: transit.boardStart,
      ),
      MetricTile(
        dense: true,
        icon: Icons.payments_outlined,
        label: 'إجمالي التكلفة',
        value: '${result.totalFare.amount} $currencyLabel',
        accentColor: scheme.secondary == const Color(0xFFFFC107)
            ? scheme.primary
            : scheme.secondary,
      ),
      MetricTile(
        dense: true,
        icon: Icons.transfer_within_a_station_rounded,
        label: 'عدد التحويلات',
        value: '${result.transferCount}',
        accentColor: isDirect ? transit.boardStart : transit.transfer,
      ),
    ];

    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'تفاصيل الرحلة',
            style: textTheme.titleMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  GeoMath.formatDistance(result.totalDistanceMeters),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.displaySmall
                      ?.copyWith(color: scheme.onSurface)
                      .tabular,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.md,
                  vertical: AppSpace.xs,
                ),
                decoration: BoxDecoration(
                  color: pillColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: pillColor.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(pillIcon, size: 16, color: pillColor),
                    const SizedBox(width: AppSpace.xs),
                    Text(
                      pillLabel,
                      style: textTheme.labelMedium
                          ?.copyWith(
                            color: pillColor,
                            fontWeight: FontWeight.w700,
                          )
                          .tabular,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              if (constraints.maxWidth < 330) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: tiles[0]),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(child: tiles[1]),
                      ],
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Row(
                      children: [
                        Expanded(child: tiles[2]),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(child: tiles[3]),
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  for (int i = 0; i < tiles.length; i++) ...[
                    Expanded(child: tiles[i]),
                    if (i < tiles.length - 1) const SizedBox(width: AppSpace.xs),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
