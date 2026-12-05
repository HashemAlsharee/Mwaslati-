import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'bus_line_model.dart';
import 'landmark_model.dart';
import 'route_direction_model.dart';

/// Logical entity representing the many-to-many association between
/// [RouteDirectionModel] and [LandmarkModel] (conceptual ERD/UML entity).
class DirectionLandmark {
  final String id;
  final String directionId;
  final String landmarkId;

  const DirectionLandmark({
    required this.id,
    required this.directionId,
    required this.landmarkId,
  });
}

/// Composite domain object combining a [BusLineModel], its [GO] and [BACK]
/// [RouteDirectionModel]s, and their ordered resolved [LandmarkModel] lists.
class BusRouteComposite {
  final BusLineModel busLine;
  final RouteDirectionModel? goDirection;
  final RouteDirectionModel? backDirection;
  final List<LandmarkModel> landmarksGo;
  final List<LandmarkModel> landmarksBack;

  const BusRouteComposite({
    required this.busLine,
    this.goDirection,
    this.backDirection,
    this.landmarksGo = const [],
    this.landmarksBack = const [],
  });

  String get lineId => busLine.lineId;
  String get lineCode => busLine.lineCode.isNotEmpty ? busLine.lineCode : busLine.lineId;
  String get nameAr => busLine.nameAr;
  String get nameEn => busLine.nameEn;
  String get routeColor => busLine.routeColor;
  String get passengerCapacity => busLine.passengerCapacity;
  bool get hasBackDirection =>
      backDirection != null && backDirection!.encodedPolyline.isNotEmpty;

  /// Primary decoded polyline (defaults to GO direction, falls back to BACK).
  List<LatLng> get primaryPolyline {
    if (goDirection != null && goDirection!.encodedPolyline.isNotEmpty) {
      return goDirection!.decodedPolyline;
    }
    if (backDirection != null && backDirection!.encodedPolyline.isNotEmpty) {
      return backDirection!.decodedPolyline;
    }
    return const [];
  }
}
