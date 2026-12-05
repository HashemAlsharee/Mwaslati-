import 'package:flutter/material.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_tokens.dart';

/// Animated floating chip shown when a single line is focused on the map,
/// allowing the user to restore the overview of all nearby lines.
class ShowAllLinesChip extends StatelessWidget {
  final bool visible;
  final VoidCallback onPressed;

  const ShowAllLinesChip({
    super.key,
    required this.visible,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return AnimatedSwitcher(
      duration: AppMotion.state(context),
      switchInCurve: AppCurves.enter,
      switchOutCurve: AppCurves.exit,
      child: visible
          ? Semantics(
              button: true,
              label: 'إخفاء المسار',
              excludeSemantics: true,
              child: FloatingActionButton.extended(
                key: const ValueKey<String>('reset_all_lines_chip'),
                heroTag: 'reset_all_lines_btn',
                backgroundColor: scheme.surface,
                foregroundColor: scheme.onSurface,
                elevation: AppElevation.overlay,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  side: BorderSide(color: scheme.outlineVariant),
                ),
                onPressed: onPressed,
                icon: Icon(Icons.layers_clear_rounded, color: scheme.primary),
                label: Text(
                  'إخفاء المسار',
                  style: textTheme.labelLarge?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}
