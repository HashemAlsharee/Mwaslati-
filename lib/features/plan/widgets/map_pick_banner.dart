import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/transit_colors.dart';
import '../../../core/widgets/ui/map_overlay_card.dart';

/// Map location-picker overlay providing both tap-to-pick and a single-pointer
/// center crosshair pin with an accessible "تأكيد الموقع" confirmation action.
class MapPickOverlay extends StatelessWidget {
  final bool forFromField;
  final VoidCallback onConfirmCenter;
  final VoidCallback onCancel;

  const MapPickOverlay({
    super.key,
    required this.forFromField,
    required this.onConfirmCenter,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TransitColors transit = TransitColors.of(context);
    final double topInset = MediaQuery.paddingOf(context).top;
    final Color pinColor =
        forFromField ? transit.boardStart : transit.alightEnd;

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: Center(
            child: Transform.translate(
              offset: const Offset(0, -18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: pinColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.surface, width: 3),
                      boxShadow: kMapOverlayShadow,
                    ),
                    child: Icon(
                      forFromField
                          ? Icons.trip_origin_rounded
                          : Icons.flag_rounded,
                      color: scheme.surface,
                      size: 20,
                    ),
                  ),
                  Container(
                    width: 3,
                    height: 12,
                    decoration: BoxDecoration(
                      color: pinColor,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: topInset + AppSpace.md,
          start: AppSpace.lg,
          end: AppSpace.lg,
          child: MapOverlayCard(
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: pinColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                  child: Icon(
                    Icons.location_on_rounded,
                    color: pinColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        forFromField
                            ? 'انقر على الخريطة لاختيار نقطة الانطلاق'
                            : 'انقر على الخريطة لاختيار الوجهة',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'أو حرّك الخريطة وضع المؤشر ثم اضغط تأكيد الموقع',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: onCancel,
                  child: const Text('إلغاء'),
                ),
              ],
            ),
          ),
        ),
        PositionedDirectional(
          bottom: 132,
          start: AppSpace.lg,
          end: AppSpace.lg,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: onConfirmCenter,
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('تأكيد الموقع'),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
