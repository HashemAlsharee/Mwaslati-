import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import '../services/maps_service.dart';

class BusMapWidget extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final double? initialZoom;
  final Set<Marker>? markers;
  final Set<Polyline>? polylines;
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

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'خريطة خطوط الباص',
      hint: 'خريطة تفاعلية لعرض خطوط الباص والمحطات',
      child: GoogleMap(
        initialCameraPosition: _getInitialCameraPosition(),
        onMapCreated: (GoogleMapController controller) {
          _mapController = controller;
          if (widget.onMapCreated != null) {
            widget.onMapCreated!(controller);
          }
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
        markers: widget.markers ?? {},
        polylines: widget.polylines ?? {},
        myLocationEnabled: true,
        myLocationButtonEnabled: true,
        zoomControlsEnabled: false,
        mapToolbarEnabled: false,
        compassEnabled: true,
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
