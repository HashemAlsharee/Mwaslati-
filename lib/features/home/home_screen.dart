import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/firestore_service.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import 'state/home_controller.dart';
import 'widgets/home_map_layer.dart';
import 'widgets/maintenance_banner.dart';
import 'widgets/nearby_lines_sheet.dart';
import 'widgets/show_all_lines_chip.dart';

class HomeScreen extends StatefulWidget {
  final HomeController? controller;

  const HomeScreen({super.key, this.controller});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  late final HomeController _controller;
  late final bool _ownsController;
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  GoogleMapController? _mapController;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? HomeController();
    if (_ownsController) {
      _bootstrap();
    }
  }

  Future<void> _bootstrap() async {
    final Position? pos = await _controller.initialize();
    if (!mounted || _isDisposed) return;
    if (_controller.status == HomeLoadStatus.error &&
        _sheetController.isAttached &&
        _sheetController.size < 0.42) {
      final Duration duration = AppMotion.sheet(context);
      if (duration == Duration.zero) {
        _sheetController.jumpTo(0.42);
      } else {
        await _sheetController.animateTo(
          0.42,
          duration: duration,
          curve: AppCurves.enter,
        );
      }
    }
    if (pos == null) return;
    _centerMapOn(LatLng(pos.latitude, pos.longitude), zoom: 15.5);
  }

  void _centerMapOn(LatLng target, {double zoom = 15.5}) {
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(target, zoom),
    );
  }

  Future<void> _collapseSheetIfTall() async {
    if (!_sheetController.isAttached) return;
    if (_sheetController.size <= 0.45) return;
    final Duration duration = AppMotion.sheet(context);
    if (duration == Duration.zero) {
      _sheetController.jumpTo(0.28);
    } else {
      await _sheetController.animateTo(
        0.28,
        duration: duration,
        curve: AppCurves.enter,
      );
    }
  }

  Future<void> _handleShowOnMap(
    BusLine busLine,
    int index,
    String direction,
  ) async {
    await _collapseSheetIfTall();
    if (!mounted || _isDisposed) return;

    final LatLngBounds? bounds = await _controller.focusLineOnMap(
      busLine,
      direction: direction,
      busLineIndex: index,
      onError: _showErrorSnackBar,
    );
    if (!mounted || _isDisposed || bounds == null || _mapController == null) {
      return;
    }

    try {
      await _mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, 60),
      );
    } catch (_) {
      final List<LatLng> pts = busLine.polylineForDirection(direction);
      if (pts.isNotEmpty) {
        _centerMapOn(pts.first, zoom: 15.0);
      }
    }
  }

  Future<void> _handleDirectionChanged(
    BusLine busLine,
    int index,
    String nextDirection,
  ) async {
    final LatLngBounds? bounds = await _controller.selectDirection(
      busLine,
      nextDirection,
      busLineIndex: index,
      onError: _showErrorSnackBar,
    );
    if (!mounted || _isDisposed || bounds == null || _mapController == null) {
      return;
    }
    try {
      await _mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, 60),
      );
    } catch (_) {}
  }

  void _showErrorSnackBar(String message) {
    if (!mounted || _isDisposed) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _sheetController.dispose();
    _mapController?.dispose();
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.paddingOf(context).top;

    return ChangeNotifierProvider<HomeController>.value(
      value: _controller,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: HomeMapLayer(
                  onMapCreated: (GoogleMapController controller) {
                    _mapController = controller;
                  },
                  onRecenterPressed: () {
                    final Position? pos = _controller.userLocation;
                    if (pos != null) {
                      _centerMapOn(
                        LatLng(pos.latitude, pos.longitude),
                        zoom: 15.5,
                      );
                    }
                  },
                ),
              ),
              Selector<HomeController, ({String msg, bool dismissed})>(
                selector: (_, HomeController c) => (
                  msg: c.systemSettings?.maintenanceMessage.trim() ?? '',
                  dismissed: c.isMaintenanceBannerDismissed,
                ),
                builder: (
                  BuildContext context,
                  ({String msg, bool dismissed}) banner,
                  Widget? _,
                ) {
                  if (banner.msg.isEmpty || banner.dismissed) {
                    return const SizedBox.shrink();
                  }
                  return PositionedDirectional(
                    top: topInset + 76,
                    start: AppSpace.lg,
                    end: AppSpace.lg,
                    child: MaintenanceBanner(
                      message: banner.msg,
                      onDismiss: _controller.dismissMaintenanceBanner,
                    ),
                  );
                },
              ),
              Selector<HomeController,
                  ({bool focused, bool ready, bool showBanner})>(
                selector: (_, HomeController c) {
                  final String msg =
                      c.systemSettings?.maintenanceMessage.trim() ?? '';
                  return (
                    focused: c.focusedLineId != null,
                    ready: c.status == HomeLoadStatus.ready,
                    showBanner: msg.isNotEmpty && !c.isMaintenanceBannerDismissed,
                  );
                },
                builder: (
                  BuildContext context,
                  ({bool focused, bool ready, bool showBanner}) chip,
                  Widget? _,
                ) {
                  return PositionedDirectional(
                    top: topInset + (chip.showBanner ? 138 : 78),
                    end: AppSpace.lg,
                    child: ShowAllLinesChip(
                      visible: chip.focused && chip.ready,
                      onPressed: _controller.resetAllNearbyLinesOnMap,
                    ),
                  );
                },
              ),
              NearbyLinesSheet(
                sheetController: _sheetController,
                onShowLineOnMap: _handleShowOnMap,
                onDirectionChanged: _handleDirectionChanged,
                onLandmarkTap: (LandmarkModel landmark) {
                  _centerMapOn(landmark.latLng, zoom: 16.0);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
