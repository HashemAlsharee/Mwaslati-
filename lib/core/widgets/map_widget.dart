import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/map_layers.dart';
import '../services/maps_service.dart';
import '../theme/map_styles.dart';
import 'ui/map_type_toggle_button.dart';

class BusMapWidget extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final double? initialZoom;
  final Set<Marker>? markers;
  final Set<Polyline>? polylines;
  final ValueListenable<MapLayers>? layers;
  final ValueListenable<MapType>? mapTypeListenable;
  final EdgeInsets mapPadding;
  final bool myLocationButtonEnabled;
  final Function(LatLng)? onMapTap;
  final Function(CameraPosition)? onCameraMove;
  final Position? userLocation;
  final Function(GoogleMapController)? onMapCreated;

  const BusMapWidget({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.initialZoom,
    this.markers,
    this.polylines,
    this.layers,
    this.mapTypeListenable,
    this.mapPadding = EdgeInsets.zero,
    this.myLocationButtonEnabled = false,
    this.onMapTap,
    this.onCameraMove,
    this.userLocation,
    this.onMapCreated,
  });

  @override
  State<BusMapWidget> createState() => _BusMapWidgetState();
}

class _BusMapWidgetState extends State<BusMapWidget> {
  GoogleMapController? _mapController;
  Position? _currentPosition;
  bool _hasCenteredOnUser = false;

  @override
  void initState() {
    super.initState();
    _currentPosition = widget.userLocation;
    if (_currentPosition == null) {
      _initializeMap();
    }
  }

  @override
  void didUpdateWidget(covariant BusMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userLocation != null) {
      final bool wasNull = _currentPosition == null;
      _currentPosition = widget.userLocation;
      if ((wasNull || !_hasCenteredOnUser) && _mapController != null) {
        _hasCenteredOnUser = true;
        _mapController!.animateCamera(
          CameraUpdate.newCameraPosition(
            MapsService.createCameraPosition(
              _currentPosition!.latitude,
              _currentPosition!.longitude,
              zoom: widget.initialZoom ?? 15.5,
            ),
          ),
        );
      }
    }
  }

  Future<void> _initializeMap() async {
    try {
      final Position? position = await MapsService.getCurrentLocation();
      if (!mounted) return;
      if (position != null) {
        setState(() {
          _currentPosition = position;
        });

        if (_mapController != null && !_hasCenteredOnUser) {
          _hasCenteredOnUser = true;
          _mapController!.animateCamera(
            CameraUpdate.newCameraPosition(
              MapsService.createCameraPosition(
                position.latitude,
                position.longitude,
                zoom: widget.initialZoom ?? 15.5,
              ),
            ),
          );
        }
      }
    } catch (_) {}
  }

  Widget _buildMap(
    Set<Marker> markers,
    Set<Polyline> polylines,
    MapType mapType,
  ) {
    return GoogleMap(
      initialCameraPosition: _getInitialCameraPosition(),
      mapType: mapType,
      style: kOfficialGoogleMapStyle,
      buildingsEnabled: true,
      indoorViewEnabled: true,
      padding: widget.mapPadding,
      onMapCreated: (GoogleMapController controller) {
        _mapController = controller;
        widget.onMapCreated?.call(controller);
        final Position? targetPos = widget.userLocation ?? _currentPosition;
        if (targetPos != null) {
          _hasCenteredOnUser = true;
          controller.animateCamera(
            CameraUpdate.newCameraPosition(
              MapsService.createCameraPosition(
                targetPos.latitude,
                targetPos.longitude,
                zoom: widget.initialZoom ?? 15.5,
              ),
            ),
          );
        }
      },
      onTap: widget.onMapTap,
      onCameraMove: widget.onCameraMove,
      markers: markers,
      polylines: polylines,
      myLocationEnabled: true,
      myLocationButtonEnabled: widget.myLocationButtonEnabled,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      compassEnabled: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ValueListenable<MapType> effectiveMapType =
        widget.mapTypeListenable ?? BusMapTypeController.notifier;

    return RepaintBoundary(
      child: Semantics(
        label: 'خريطة خطوط الباص',
        hint: 'خريطة تفاعلية لعرض خطوط الباص والمحطات',
        child: ValueListenableBuilder<MapType>(
          valueListenable: effectiveMapType,
          builder: (BuildContext context, MapType mapType, Widget? _) {
            return widget.layers != null
                ? ValueListenableBuilder<MapLayers>(
                    valueListenable: widget.layers!,
                    builder: (
                      BuildContext context,
                      MapLayers layers,
                      Widget? _,
                    ) {
                      return _buildMap(
                        layers.markers,
                        layers.polylines,
                        mapType,
                      );
                    },
                  )
                : _buildMap(
                    widget.markers ?? const <Marker>{},
                    widget.polylines ?? const <Polyline>{},
                    mapType,
                  );
          },
        ),
      ),
    );
  }

  CameraPosition _getInitialCameraPosition() {
    final Position? targetPos = widget.userLocation ?? _currentPosition;
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      return MapsService.createCameraPosition(
        widget.initialLatitude!,
        widget.initialLongitude!,
        zoom: widget.initialZoom ?? 12.0,
      );
    } else if (targetPos != null) {
      return MapsService.createCameraPosition(
        targetPos.latitude,
        targetPos.longitude,
        zoom: widget.initialZoom ?? 15.5,
      );
    } else {
      return MapsService.getInitialCameraPosition();
    }
  }
}
