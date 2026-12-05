import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/map_widget.dart';
import '../../../core/widgets/ui/map_overlay_card.dart';
import '../../../core/widgets/ui/map_type_toggle_button.dart';
import '../state/plan_controller.dart';

/// Isolated map layer + floating recenter control for [PlanScreen].
///
/// Overlays update exclusively via [PlanController.mapLayers] inside
/// [BusMapWidget]'s [RepaintBoundary], while [mapPadding] updates only
/// when the draggable sheet settles near a snap detent.
class PlanMapLayer extends StatelessWidget {
  final ValueChanged<GoogleMapController>? onMapCreated;
  final ValueChanged<LatLng>? onMapTap;
  final VoidCallback? onRecenterPressed;

  const PlanMapLayer({
    super.key,
    this.onMapCreated,
    this.onMapTap,
    this.onRecenterPressed,
  });

  @override
  Widget build(BuildContext context) {
    final PlanController controller = context.read<PlanController>();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double topInset = MediaQuery.paddingOf(context).top;

    return Stack(
      children: [
        Selector<PlanController, double>(
          selector: (_, PlanController c) => c.mapBottomPadding,
          builder: (BuildContext context, double bottomPadding, Widget? _) {
            return BusMapWidget(
              layers: controller.mapLayers,
              userLocation: controller.currentPosition,
              initialLatitude: controller.startLocation?.latitude,
              initialLongitude: controller.startLocation?.longitude,
              initialZoom: controller.startLocation != null ? 15.0 : null,
              mapPadding: EdgeInsets.only(
                top: topInset + AppSpace.lg,
                bottom: bottomPadding,
              ),
              myLocationButtonEnabled: false,
              onMapCreated: onMapCreated,
              onMapTap: onMapTap,
              onCameraMove: controller.updateCameraCenter,
            );
          },
        ),
        Selector<PlanController, bool>(
          selector: (_, PlanController c) =>
              c.isSelectingLocation || c.errorMessage.isNotEmpty,
          builder: (BuildContext context, bool hasTopBanner, Widget? _) {
            return PositionedDirectional(
              top: topInset + AppSpace.md + (hasTopBanner ? 76.0 : 0.0),
              end: AppSpace.lg,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MapOverlayCard(
                    borderRadius: AppRadius.pill,
                    padding: EdgeInsets.zero,
                    child: Semantics(
                      button: true,
                      label: 'التركيز على موقعي الحالي',
                      excludeSemantics: true,
                      child: IconButton(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        tooltip: 'موقعي الحالي',
                        onPressed: onRecenterPressed,
                        icon: Icon(
                          Icons.my_location_rounded,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  const MapTypeToggleButton(),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
