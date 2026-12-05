import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/ui/map_overlay_card.dart';

/// Translucent error banner floating cleanly above the planner map with an
/// explicit dismiss control and optional 4-second auto-dismiss timer.
class PlanErrorBanner extends StatefulWidget {
  final String message;
  final VoidCallback onDismiss;
  final Duration? autoDismissDuration;

  const PlanErrorBanner({
    super.key,
    required this.message,
    required this.onDismiss,
    this.autoDismissDuration = const Duration(seconds: 4),
  });

  @override
  State<PlanErrorBanner> createState() => _PlanErrorBannerState();
}

class _PlanErrorBannerState extends State<PlanErrorBanner> {
  Timer? _dismissTimer;

  @override
  void initState() {
    super.initState();
    _scheduleDismiss();
  }

  @override
  void didUpdateWidget(covariant PlanErrorBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message) {
      _scheduleDismiss();
    }
  }

  void _scheduleDismiss() {
    _dismissTimer?.cancel();
    final Duration? duration = widget.autoDismissDuration;
    if (duration != null && widget.message.isNotEmpty) {
      _dismissTimer = Timer(duration, () {
        if (mounted) {
          widget.onDismiss();
        }
      });
    }
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Semantics(
      liveRegion: true,
      child: MapOverlayCard(
        backgroundColor: scheme.errorContainer.withValues(alpha: 0.96),
        borderColor: scheme.error.withValues(alpha: 0.55),
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpace.md,
          AppSpace.xs,
          AppSpace.xs,
          AppSpace.xs,
        ),
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: scheme.onErrorContainer,
              size: 20,
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(
                widget.message,
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onErrorContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Semantics(
              button: true,
              label: 'إغلاق التنبيه',
              excludeSemantics: true,
              child: IconButton(
                constraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                ),
                tooltip: 'إغلاق',
                onPressed: widget.onDismiss,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: scheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
