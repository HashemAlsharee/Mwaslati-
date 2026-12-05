import 'package:flutter/material.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/transit_colors.dart';
import 'location_field.dart';

/// Connected origin/destination planner card with a vertical origin-to-destination
/// indicator rail, 48dp animated swap control, and primary route search button.
class RouteSearchCard extends StatefulWidget {
  final TextEditingController fromController;
  final TextEditingController toController;
  final FocusNode fromFocusNode;
  final FocusNode toFocusNode;
  final bool loadingLocation;
  final bool loadingRoute;
  final VoidCallback onFromTap;
  final VoidCallback onToTap;
  final ValueChanged<String> onFromChanged;
  final ValueChanged<String> onToChanged;
  final VoidCallback onClearFrom;
  final VoidCallback onClearTo;
  final VoidCallback onSwap;
  final VoidCallback onMapPickTo;
  final VoidCallback onSearch;

  const RouteSearchCard({
    super.key,
    required this.fromController,
    required this.toController,
    required this.fromFocusNode,
    required this.toFocusNode,
    required this.loadingLocation,
    required this.loadingRoute,
    required this.onFromTap,
    required this.onToTap,
    required this.onFromChanged,
    required this.onToChanged,
    required this.onClearFrom,
    required this.onClearTo,
    required this.onSwap,
    required this.onMapPickTo,
    required this.onSearch,
  });

  @override
  State<RouteSearchCard> createState() => _RouteSearchCardState();
}

class _RouteSearchCardState extends State<RouteSearchCard> {
  double _swapTurns = 0.0;

  void _handleSwapPressed() {
    setState(() {
      _swapTurns += 0.5;
    });
    widget.onSwap();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TransitColors transit = TransitColors.of(context);

    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 18,
                  child: Column(
                    children: [
                      const SizedBox(height: 18),
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: transit.boardStart,
                          shape: BoxShape.circle,
                          border: Border.all(color: scheme.surface, width: 2),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsetsDirectional.symmetric(
                            vertical: AppSpace.xs,
                          ),
                          color: scheme.outlineVariant,
                        ),
                      ),
                      Icon(
                        Icons.flag_rounded,
                        size: 16,
                        color: transit.alightEnd,
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    children: [
                      LocationField(
                        controller: widget.fromController,
                        focusNode: widget.fromFocusNode,
                        labelText: 'من',
                        hintText: widget.loadingLocation
                            ? 'جاري تحديد الموقع...'
                            : 'ابحث في خرائط Google داخل صنعاء...',
                        prefixIcon: Icons.trip_origin_rounded,
                        prefixIconColor: transit.boardStart,
                        onTap: widget.onFromTap,
                        onChanged: widget.onFromChanged,
                        onClear: widget.onClearFrom,
                        clearTooltip: 'مسح نقطة الانطلاق',
                      ),
                      const SizedBox(height: AppSpace.md),
                      LocationField(
                        controller: widget.toController,
                        focusNode: widget.toFocusNode,
                        labelText: 'إلى',
                        hintText: 'ابحث عن أي مكان أو شارع في صنعاء...',
                        prefixIcon: Icons.location_on_rounded,
                        prefixIconColor: transit.alightEnd,
                        onTap: widget.onToTap,
                        onChanged: widget.onToChanged,
                        onClear: widget.onClearTo,
                        onMapPick: widget.onMapPickTo,
                        clearTooltip: 'مسح الوجهة',
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Center(
                  child: Semantics(
                    button: true,
                    label: 'تبديل نقطة الانطلاق والوجهة',
                    excludeSemantics: true,
                    child: IconButton.filledTonal(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      tooltip: 'تبديل',
                      onPressed: _handleSwapPressed,
                      icon: AnimatedRotation(
                        turns: _swapTurns,
                        duration: AppMotion.state(context),
                        curve: AppCurves.enter,
                        child: const Icon(Icons.swap_vert_rounded),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: widget.loadingRoute ? null : widget.onSearch,
              icon: widget.loadingRoute
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.search_rounded),
              label: Text(
                widget.loadingRoute ? 'جارٍ تخطيط المسار...' : 'ابحث عن المسار',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
