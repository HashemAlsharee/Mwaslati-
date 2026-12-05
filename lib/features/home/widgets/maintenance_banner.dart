import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/ui/map_overlay_card.dart';

/// Floating dismissible maintenance notice banner rendered below the top header.
class MaintenanceBanner extends StatelessWidget {
  final String message;
  final VoidCallback onDismiss;

  const MaintenanceBanner({
    super.key,
    required this.message,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Semantics(
      liveRegion: true,
      label: 'تنبيه صيانة: $message',
      child: MapOverlayCard(
        backgroundColor: scheme.secondaryContainer.withValues(alpha: 0.96),
        borderColor: scheme.secondary,
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpace.md,
          AppSpace.xs,
          AppSpace.xs,
          AppSpace.xs,
        ),
        child: Row(
          children: [
            Icon(
              Icons.campaign_rounded,
              color: scheme.onSecondaryContainer,
              size: 22,
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(
                message,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSecondaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Semantics(
              button: true,
              label: 'إغلاق التنبيه',
              excludeSemantics: true,
              child: IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                tooltip: 'إغلاق التنبيه',
                onPressed: onDismiss,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: scheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
