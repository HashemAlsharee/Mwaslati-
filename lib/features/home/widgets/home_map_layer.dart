import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/map_widget.dart';
import '../../../core/widgets/ui/map_overlay_card.dart';
import '../../../core/widgets/ui/map_type_toggle_button.dart';
import '../state/home_controller.dart';

/// Base map layer + floating RTL header overlay bar for [HomeScreen].
///
/// Marker/polyline changes flow solely through [HomeController.mapLayers]
/// inside [BusMapWidget]'s [RepaintBoundary], while map padding updates only
/// when the bottom sheet settles at a snap detent.
class HomeMapLayer extends StatelessWidget {
  final ValueChanged<GoogleMapController>? onMapCreated;
  final VoidCallback? onRecenterPressed;

  const HomeMapLayer({
    super.key,
    this.onMapCreated,
    this.onRecenterPressed,
  });

  @override
  Widget build(BuildContext context) {
    final HomeController controller = context.read<HomeController>();
    final double topInset = MediaQuery.paddingOf(context).top;

    return Stack(
      children: [
        Selector<HomeController, double>(
          selector: (_, HomeController c) => c.mapBottomPadding,
          builder: (BuildContext context, double bottomPadding, Widget? _) {
            return ValueListenableBuilder<Position?>(
              valueListenable: controller.locationNotifier,
              builder: (BuildContext context, Position? pos, Widget? _) {
                return BusMapWidget(
                  layers: controller.mapLayers,
                  userLocation: pos,
                  mapPadding: EdgeInsets.only(
                    top: topInset + 68,
                    bottom: bottomPadding,
                  ),
                  myLocationButtonEnabled: false,
                  onMapCreated: onMapCreated,
                );
              },
            );
          },
        ),
        PositionedDirectional(
          top: topInset + AppSpace.sm,
          start: AppSpace.lg,
          end: AppSpace.lg,
          child: _FloatingHeaderBar(onRecenterPressed: onRecenterPressed),
        ),
        Selector<HomeController, bool>(
          selector: (_, HomeController c) {
            final String msg =
                c.systemSettings?.maintenanceMessage.trim() ?? '';
            return msg.isNotEmpty && !c.isMaintenanceBannerDismissed;
          },
          builder: (BuildContext context, bool showBanner, Widget? _) {
            return PositionedDirectional(
              top: topInset + (showBanner ? 138.0 : 78.0),
              start: AppSpace.lg,
              child: const MapTypeToggleButton(),
            );
          },
        ),
      ],
    );
  }
}

class _FloatingHeaderBar extends StatelessWidget {
  final VoidCallback? onRecenterPressed;

  const _FloatingHeaderBar({this.onRecenterPressed});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Selector<HomeController, ({HomeLoadStatus status, int count})>(
      selector: (_, HomeController c) =>
          (status: c.status, count: c.busLines.length),
      builder: (
        BuildContext context,
        ({HomeLoadStatus status, int count}) vm,
        Widget? _,
      ) {
        final String subtitle = switch (vm.status) {
          HomeLoadStatus.loading => 'جارٍ تحديد موقعك والخطوط القريبة...',
          HomeLoadStatus.error => 'تعذر تحميل الخطوط القريبة',
          HomeLoadStatus.ready => vm.count > 0
              ? '${vm.count} خطوط باص قريبة منك'
              : 'اسحب الخريطة لاستكشاف الشبكة',
        };

        return MapOverlayCard(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpace.md,
            AppSpace.xs,
            AppSpace.xs,
            AppSpace.xs,
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                ),
                child: Icon(
                  Icons.directions_bus_rounded,
                  color: scheme.onPrimary,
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
                      'مواصلاتي',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant)
                          .tabular,
                    ),
                  ],
                ),
              ),
              Semantics(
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
            ],
          ),
        );
      },
    );
  }
}
