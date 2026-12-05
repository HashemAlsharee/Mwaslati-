import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';
import '../../theme/transit_colors.dart';

/// Translucent frosted surface (`alpha 0.94`) with 1px outline and soft shadow,
/// without expensive [BackdropFilter] blur passes over the map platform view.
class MapOverlayCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;

  const MapOverlayCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = AppRadius.card,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final TransitColors transit = TransitColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? transit.mapOverlay,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? transit.mapOverlayBorder,
          width: 1,
        ),
        boxShadow: kMapOverlayShadow,
      ),
      child: Padding(
        padding: padding ??
            const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpace.md,
              vertical: AppSpace.sm,
            ),
        child: child,
      ),
    );
  }
}
