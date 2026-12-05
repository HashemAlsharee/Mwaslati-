import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/models/map_layers.dart';
import '../../../core/models/models.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/theme/transit_colors.dart';

/// Resolves the map and badge color for [busLine] with deterministic fallback.
Color getBusLineColor(BusLine busLine, int index) {
  return TransitColors.light.lineColor(busLine.routeColor, index);
}

/// Resolves the marker hue for intermediate landmarks of a bus line.
BitmapDescriptor getBusLineMarkerIcon(int index) {
  const List<double> hues = <double>[
    BitmapDescriptor.hueAzure,
    BitmapDescriptor.hueViolet,
    BitmapDescriptor.hueOrange,
    BitmapDescriptor.hueCyan,
    BitmapDescriptor.hueRose,
  ];
  return BitmapDescriptor.defaultMarkerWithHue(hues[index % hues.length]);
}

/// Builds the current-user origin marker with preserved ID and copy.
Marker buildUserOriginMarker(LatLng position) {
  return Marker(
    markerId: const MarkerId('origin_user'),
    position: position,
    icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
    infoWindow: const InfoWindow(title: 'موقعك الحالي'),
  );
}

/// Populates [targetMarkers] for every ordered landmark along a route direction.
void addDirectionLandmarkMarkers({
  required Set<Marker> targetMarkers,
  required List<LandmarkModel> landmarks,
  required RouteDirectionModel? routeDirection,
  required String prefix,
  required int busLineIndex,
  required String lineCode,
  bool highlightStartEnd = false,
}) {
  final String? startId = routeDirection?.startLandmarkId;
  final String? endId = routeDirection?.endLandmarkId;

  for (int i = 0; i < landmarks.length; i++) {
    final LandmarkModel landmark = landmarks[i];
    final bool isStart = (startId != null && landmark.landmarkId == startId) ||
        (startId == null && i == 0);
    final bool isEnd = (endId != null && landmark.landmarkId == endId) ||
        (endId == null && i == landmarks.length - 1 && landmarks.length > 1);

    final BitmapDescriptor markerIcon;
    final String snippetText;

    if (highlightStartEnd && isStart) {
      markerIcon = BitmapDescriptor.defaultMarkerWithHue(
        BitmapDescriptor.hueGreen,
      );
      snippetText = 'محطة البداية ($lineCode)';
    } else if (highlightStartEnd && isEnd) {
      markerIcon = BitmapDescriptor.defaultMarkerWithHue(
        BitmapDescriptor.hueRed,
      );
      snippetText = 'محطة النهاية ($lineCode)';
    } else {
      markerIcon = getBusLineMarkerIcon(busLineIndex);
      snippetText = isStart
          ? 'محطة البداية ($lineCode)'
          : isEnd
              ? 'محطة النهاية ($lineCode)'
              : 'محطة حافلة ($lineCode)';
    }

    targetMarkers.add(
      Marker(
        markerId: MarkerId('${prefix}_${landmark.landmarkId}_$i'),
        position: landmark.latLng,
        infoWindow: InfoWindow(
          title: landmark.nameAr,
          snippet: snippetText,
        ),
        icon: markerIcon,
      ),
    );
  }
}

/// Builds the clean default [MapLayers] showing only the user's current position
/// (bus polylines and stop markers are rendered only when a line is focused).
MapLayers buildOverviewMapLayers({
  required List<BusLine> busLines,
  Position? userLocation,
}) {
  final Set<Marker> markers = <Marker>{};

  if (userLocation != null) {
    markers.add(
      buildUserOriginMarker(
        LatLng(userLocation.latitude, userLocation.longitude),
      ),
    );
  }

  return MapLayers(markers: markers, polylines: const <Polyline>{});
}

/// Builds focused [MapLayers] for a selected [busLine] direction + walking path.
MapLayers buildFocusedDirectionMapLayers({
  required BusLine busLine,
  required int busLineIndex,
  required String activeDirection,
  required LatLng userLatLng,
  required LatLng boardingPoint,
  required List<LatLng> routePolyline,
  required List<LatLng> walkingPolyline,
  Color? walkingColor,
}) {
  final Color lineColor = getBusLineColor(busLine, busLineIndex);
  final RouteDirectionModel? dirModel =
      busLine.directionModelFor(activeDirection);
  final List<LandmarkModel> dirLandmarks =
      busLine.landmarkModelsForDirection(activeDirection);

  final Set<Polyline> polylines = <Polyline>{
    Polyline(
      polylineId: PolylineId('route_${busLine.lineId}_$activeDirection'),
      points: routePolyline,
      color: lineColor,
      width: 5,
      jointType: JointType.round,
      startCap: Cap.roundCap,
      endCap: Cap.roundCap,
    ),
    Polyline(
      polylineId: const PolylineId('walking_directions'),
      points: walkingPolyline,
      color: walkingColor ?? TransitColors.light.walk,
      width: 5,
      geodesic: true,
      jointType: JointType.round,
      startCap: Cap.roundCap,
      endCap: Cap.roundCap,
      patterns: <PatternItem>[PatternItem.dash(14), PatternItem.gap(8)],
    ),
  };

  final Set<Marker> markers = <Marker>{
    buildUserOriginMarker(userLatLng),
    Marker(
      markerId: const MarkerId('boarding_point'),
      position: boardingPoint,
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueYellow),
      infoWindow: InfoWindow(
        title: 'أقرب نقطة صعود (${busLine.lineCode})',
        snippet: dirModel?.displayNameAr ?? busLine.nameAr,
      ),
    ),
  };

  addDirectionLandmarkMarkers(
    targetMarkers: markers,
    landmarks: dirLandmarks,
    routeDirection: dirModel,
    prefix: '${activeDirection}_${busLine.lineId}',
    busLineIndex: busLineIndex,
    lineCode: busLine.lineCode,
    highlightStartEnd: true,
  );

  return MapLayers(markers: markers, polylines: polylines);
}

/// Returns a new [MapLayers] snapshot with `origin_user` moved to [newPosition].
MapLayers updateUserMarkerInLayers(MapLayers current, Position newPosition) {
  final Set<Marker> updated = current.markers
      .where((Marker m) => m.markerId.value != 'origin_user')
      .toSet();
  updated.add(
    buildUserOriginMarker(
      LatLng(newPosition.latitude, newPosition.longitude),
    ),
  );
  return current.copyWith(markers: updated);
}
