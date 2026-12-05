import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/models/map_layers.dart';
import '../../../core/services/maps_service.dart';
import '../../../core/services/route_engine.dart';
import '../../../core/utils/geo_math.dart';

typedef DirectionsPolylineFetcher = Future<List<LatLng>> Function(
  LatLng origin,
  LatLng destination,
);

final List<PatternItem> _kWalkingDashPattern = <PatternItem>[
  PatternItem.dash(14),
  PatternItem.gap(8),
];

/// Builds the [MapLayers] (markers + polylines) for a planned [RouteResult],
/// preserving the exact marker/polyline IDs, hues, colors, widths, and dash
/// patterns while fetching multiple walking legs concurrently via [Future.wait].
Future<MapLayers> buildPlannedRouteMapLayers({
  required RouteResult result,
  required LatLng startLocation,
  required LatLng endLocation,
  required String startLabel,
  required String endLabel,
  DirectionsPolylineFetcher fetchDirectionsPolyline =
      MapsService.getDirectionsPolyline,
}) async {
  if (result.status != 'success' && result.status != 'walking') {
    return MapLayers.empty;
  }

  final Set<Polyline> polylines = <Polyline>{};
  final Set<Marker> markers = <Marker>{
    Marker(
      markerId: const MarkerId('start_origin'),
      position: startLocation,
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      infoWindow: InfoWindow(
        title: 'نقطة الانطلاق',
        snippet: startLabel,
      ),
    ),
    Marker(
      markerId: const MarkerId('end_destination'),
      position: endLocation,
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      infoWindow: InfoWindow(
        title: 'الوجهة النهائية',
        snippet: endLabel,
      ),
    ),
  };

  if (result.status == 'walking') {
    final List<LatLng> walkingOnlyPoints = await fetchDirectionsPolyline(
      startLocation,
      endLocation,
    );
    polylines.add(
      Polyline(
        polylineId: const PolylineId('walking_only'),
        points: walkingOnlyPoints.isNotEmpty
            ? walkingOnlyPoints
            : <LatLng>[startLocation, endLocation],
        color: Colors.orange,
        width: 5,
        geodesic: true,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        patterns: _kWalkingDashPattern,
      ),
    );
    return MapLayers(markers: markers, polylines: polylines);
  }

  final List<RouteSegment> segments = result.segments;
  if (segments.isEmpty) {
    return MapLayers(markers: markers, polylines: polylines);
  }

  // Launch all required walking-leg direction requests concurrently in
  // deterministic key order.
  final Map<String, Future<List<LatLng>>> pendingWalkFutures =
      <String, Future<List<LatLng>>>{};

  final LatLng firstBoarding = segments.first.startPoint;
  if (GeoMath.haversineMeters(
        startLocation.latitude,
        startLocation.longitude,
        firstBoarding.latitude,
        firstBoarding.longitude,
      ) >
      10) {
    pendingWalkFutures['walk_to_first_boarding'] = fetchDirectionsPolyline(
      startLocation,
      firstBoarding,
    );
  }

  for (int i = 0; i < segments.length - 1; i++) {
    final RouteSegment segment = segments[i];
    final RouteSegment nextSegment = segments[i + 1];
    if (GeoMath.haversineMeters(
          segment.endPoint.latitude,
          segment.endPoint.longitude,
          nextSegment.startPoint.latitude,
          nextSegment.startPoint.longitude,
        ) >
        5) {
      pendingWalkFutures['walk_transfer_$i'] = fetchDirectionsPolyline(
        segment.endPoint,
        nextSegment.startPoint,
      );
    }
  }

  final RouteSegment lastSegment = segments.last;
  if (GeoMath.haversineMeters(
        lastSegment.endPoint.latitude,
        lastSegment.endPoint.longitude,
        endLocation.latitude,
        endLocation.longitude,
      ) >
      10) {
    pendingWalkFutures['walk_from_last_dropoff'] = fetchDirectionsPolyline(
      lastSegment.endPoint,
      endLocation,
    );
  }

  final List<String> walkKeys = pendingWalkFutures.keys.toList(growable: false);
  final List<List<LatLng>> walkResults = walkKeys.isEmpty
      ? const <List<LatLng>>[]
      : await Future.wait(walkKeys.map((String k) => pendingWalkFutures[k]!));

  final Map<String, List<LatLng>> resolvedWalks = <String, List<LatLng>>{
    for (int i = 0; i < walkKeys.length; i++) walkKeys[i]: walkResults[i],
  };

  final List<LatLng>? walkToFirst = resolvedWalks['walk_to_first_boarding'];
  if (walkToFirst != null) {
    polylines.add(
      Polyline(
        polylineId: const PolylineId('walk_to_first_boarding'),
        points: walkToFirst.isNotEmpty
            ? walkToFirst
            : <LatLng>[startLocation, firstBoarding],
        color: Colors.blueAccent,
        width: 5,
        geodesic: true,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        patterns: _kWalkingDashPattern,
      ),
    );
  }

  for (int i = 0; i < segments.length; i++) {
    final RouteSegment segment = segments[i];
    final Color polyColor = MapsService.parseHexColor(
      segment.routeColor,
      fallback: i == 0 ? Colors.blue : Colors.green,
    );

    polylines.add(
      Polyline(
        polylineId: PolylineId('segment_$i'),
        points: segment.segmentPolyline,
        color: polyColor,
        width: 6,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
      ),
    );

    markers.add(
      Marker(
        markerId: MarkerId('boarding_$i'),
        position: segment.startPoint,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        infoWindow: InfoWindow(
          title: 'نقطة صعود (${segment.lineCode})',
          snippet: segment.startLandmarkName,
        ),
      ),
    );

    if (i < segments.length - 1) {
      final RouteSegment nextSegment = segments[i + 1];
      markers.add(
        Marker(
          markerId: MarkerId('transfer_$i'),
          position: segment.endPoint,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueYellow,
          ),
          infoWindow: InfoWindow(
            title: 'نقطة تحويل (${segment.endLandmarkName})',
            snippet: 'من ${segment.lineCode} إلى ${nextSegment.lineCode}',
          ),
        ),
      );

      final List<LatLng>? walkTransfer = resolvedWalks['walk_transfer_$i'];
      if (walkTransfer != null) {
        polylines.add(
          Polyline(
            polylineId: PolylineId('walk_transfer_$i'),
            points: walkTransfer.isNotEmpty
                ? walkTransfer
                : <LatLng>[segment.endPoint, nextSegment.startPoint],
            color: Colors.orange,
            width: 4,
            geodesic: true,
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            patterns: _kWalkingDashPattern,
          ),
        );
      }
    } else {
      markers.add(
        Marker(
          markerId: MarkerId('dropoff_$i'),
          position: segment.endPoint,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange,
          ),
          infoWindow: InfoWindow(
            title: 'نقطة النزول (${segment.lineCode})',
            snippet: segment.endLandmarkName,
          ),
        ),
      );

      final List<LatLng>? walkFromLast =
          resolvedWalks['walk_from_last_dropoff'];
      if (walkFromLast != null) {
        polylines.add(
          Polyline(
            polylineId: const PolylineId('walk_from_last_dropoff'),
            points: walkFromLast.isNotEmpty
                ? walkFromLast
                : <LatLng>[segment.endPoint, endLocation],
            color: Colors.blueAccent,
            width: 5,
            geodesic: true,
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            patterns: _kWalkingDashPattern,
          ),
        );
      }
    }
  }

  return MapLayers(markers: markers, polylines: polylines);
}
