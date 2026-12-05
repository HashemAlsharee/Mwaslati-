import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

/// Consistent bottom-sheet container with 28dp rounded top corners, subtle top outline,
/// drag handle pill, and bottom safe-area awareness.
class AppSheet extends StatelessWidget {
  final Widget child;
  final bool showHandle;
  final Color? backgroundColor;

  const AppSheet({
    super.key,
    required this.child,
    this.showHandle = true,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? scheme.surfaceContainerLow,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
        border: Border(
          top: BorderSide(color: scheme.outlineVariant, width: 1),
        ),
        boxShadow: kMapOverlayShadow,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            if (showHandle)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  top: AppSpace.sm,
                  bottom: AppSpace.xs,
                ),
                child: Semantics(
                  label: 'مقبض سحب اللوحة',
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.outline.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
              ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}
