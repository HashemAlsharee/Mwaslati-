import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/models.dart';
import '../repositories/transport_repository.dart';
import '../utils/arabic_normalizer.dart';
import '../utils/geo_math.dart';
import '../widgets/trip_details_widget.dart';
import 'maps_service.dart';

/// Domain-aligned representation of a bus line and its directional routes
/// (`GO` and `BACK` [RouteDirectionModel]s + [LandmarkModel] lists)
/// strictly backed by [BusRouteComposite] from Mwasalati Firestore Architecture v1.1.
class BusLine {
  final BusRouteComposite composite;

  const BusLine({required this.composite});

  factory BusLine.fromComposite(BusRouteComposite composite) {
    return BusLine(composite: composite);
  }

  BusLineModel get busLineModel => composite.busLine;
  RouteDirectionModel? get goDirection => composite.goDirection;
  RouteDirectionModel? get backDirection => composite.backDirection;

  String get lineId => composite.lineId;
  String get lineCode => composite.lineCode;
  String get name => composite.nameAr;
  String get nameAr => composite.nameAr;
  String get nameEn => composite.nameEn;
  String get routeColor => composite.routeColor;
  String get passengerCapacity => composite.passengerCapacity;
  bool get hasBackDirection => composite.hasBackDirection;
  bool get active => composite.busLine.status == RecordStatus.ACTIVE;
  DateTime get createdAt => composite.busLine.createdAt;

  /// Decoded polyline for the `GO` direction.
  List<LatLng> get polylineGo =>
      goDirection != null ? goDirection!.decodedPolyline : const <LatLng>[];

  /// Decoded polyline for the `BACK` direction.
  List<LatLng> get polylineBack =>
      backDirection != null ? backDirection!.decodedPolyline : const <LatLng>[];

  /// Primary decoded polyline (defaults to `GO`, falls back to `BACK`).
  List<LatLng> get polyline => composite.primaryPolyline;

  /// Returns the [RouteDirectionModel] for a specific [direction] (`go` or `back`).
  RouteDirectionModel? directionModelFor(String direction) {
    if (direction.toUpperCase() == 'BACK') {
      return backDirection ?? goDirection;
    }
    return goDirection ?? backDirection;
  }

  /// Returns the ordered [LandmarkModel] list for a specific [direction] (`go` or `back`).
  List<LandmarkModel> landmarkModelsForDirection(String direction) {
    if (direction.toUpperCase() == 'BACK' &&
        composite.landmarksBack.isNotEmpty) {
      return composite.landmarksBack;
    }
    return composite.landmarksGo;
  }

  /// Returns the decoded polyline for a specific [direction] (`GO` or `BACK`).
  List<LatLng> polylineForDirection(String direction) {
    if (direction.toUpperCase() == 'BACK' && polylineBack.isNotEmpty) {
      return polylineBack;
    }
    return polylineGo.isNotEmpty ? polylineGo : polyline;
  }

  /// Ordered [Landmark] views for the `GO` direction.
  List<Landmark> get landmarksGo =>
      composite.landmarksGo.map((lm) => Landmark.fromModel(lm)).toList();

  /// Ordered [Landmark] views for the `BACK` direction.
  List<Landmark> get landmarksBack =>
      composite.landmarksBack.map((lm) => Landmark.fromModel(lm)).toList();
}

/// Strongly-typed wrapper around [LandmarkModel].
class Landmark {
  final LandmarkModel model;

  const Landmark({required this.model});

  factory Landmark.fromModel(LandmarkModel model) {
    return Landmark(model: model);
  }

  String get landmarkId => model.landmarkId;
  String get name => model.nameAr;
  String get nameAr => model.nameAr;
  String get nameEn => model.nameEn;
  LandmarkCategory get category => model.category;
  LatLng get location => model.latLng;
}

/// High-level facade over [TransportRepository] providing strongly-typed
/// Architecture v1.1 queries for bus lines, directional routes, and landmarks.
class FirestoreService {
  static ITransportRepository _repository = TransportRepository.instance;

  /// Allows injecting a custom or mock [ITransportRepository] in tests.
  static void setRepository(ITransportRepository repository) {
    _repository = repository;
  }

  /// Test Firebase connection via [ITransportRepository].
  static Future<bool> testConnection() {
    return _repository.testConnection();
  }

  /// Fetch global system settings (`settings/general`).
  static Future<SettingsModel> getSettings({bool forceRefresh = false}) {
    return _repository.getSettings(forceRefresh: forceRefresh);
  }

  /// Fetch all active [BusRouteComposite] objects for a city.
  static Future<List<BusRouteComposite>> getCompositeBusRoutes({
    String cityId = 'sanaa',
    bool forceRefresh = false,
  }) {
    return _repository.getCompositeBusRoutes(
      cityId: cityId,
      forceRefresh: forceRefresh,
    );
  }

  /// Fetch all active [BusLine] domain wrappers for a city.
  static Future<List<BusLine>> getAllBusLines({
    String cityId = 'sanaa',
    bool forceRefresh = false,
  }) async {
    try {
      final List<BusRouteComposite> composites = await _repository.getCompositeBusRoutes(
        cityId: cityId,
        forceRefresh: forceRefresh,
      );

      return composites
          .where((c) => c.primaryPolyline.isNotEmpty)
          .map((c) => BusLine.fromComposite(c))
          .toList();
    } catch (e) {
      debugPrint('Error fetching bus lines: $e');
      return [];
    }
  }

  /// Fetch all active independent [LandmarkModel] records for a city.
  static Future<List<LandmarkModel>> getAllLandmarks({
    String cityId = 'sanaa',
    bool forceRefresh = false,
  }) {
    return _repository.getActiveLandmarks(
      cityId: cityId,
      forceRefresh: forceRefresh,
    );
  }

  /// Search independent `landmarks` collection by Arabic name (`nameAr`),
  /// English name (`nameEn`), and optional [LandmarkCategory], linking each
  /// matched landmark with the routes that pass through it via `landmarkIds[]`.
  static Future<List<LandmarkSearchResult>> searchLandmarks({
    String query = '',
    LandmarkCategory? category,
    String cityId = 'sanaa',
  }) async {
    final List<LandmarkModel> allLandmarks =
        await _repository.getActiveLandmarks(cityId: cityId);
    final List<BusRouteComposite> composites =
        await _repository.getCompositeBusRoutes(cityId: cityId);

    final String normalizedQuery = ArabicNormalizer.normalize(query);

    final List<LandmarkModel> matched = allLandmarks.where((lm) {
      if (lm.status != RecordStatus.ACTIVE) return false;
      if (category != null && lm.category != category) return false;
      if (normalizedQuery.isEmpty) return true;
      return ArabicNormalizer.normalize(lm.nameAr).contains(normalizedQuery) ||
          ArabicNormalizer.normalize(lm.nameEn).contains(normalizedQuery);
    }).toList();

    return matched.map((lm) {
      final List<RouteDirectionModel> passingDirs = [];
      final List<BusLineModel> passingLines = [];

      for (final BusRouteComposite comp in composites) {
        bool lineAdded = false;
        if (comp.goDirection != null &&
            comp.goDirection!.landmarkIds.contains(lm.landmarkId)) {
          passingDirs.add(comp.goDirection!);
          passingLines.add(comp.busLine);
          lineAdded = true;
        }
        if (comp.backDirection != null &&
            comp.backDirection!.landmarkIds.contains(lm.landmarkId)) {
          passingDirs.add(comp.backDirection!);
          if (!lineAdded) {
            passingLines.add(comp.busLine);
          }
        }
      }

      return LandmarkSearchResult(
        landmark: lm,
        passingDirections: passingDirs,
        passingLines: passingLines,
      );
    }).toList();
  }

  /// Discover nearby bus lines by decoding `encodedPolyline` for both `GO` and `BACK`
  /// [RouteDirectionModel]s and comparing the user's distance against
  /// `settings/general.walkingThreshold`.
  static Future<List<BusLine>> getNearbyBusLines(
    Position userLocation, {
    double? threshold,
    String cityId = 'sanaa',
  }) async {
    try {
      final SettingsModel settings = await getSettings();
      final double effectiveThreshold =
          threshold ?? settings.walkingThreshold.toDouble();

      final List<BusLine> allBusLines = await getAllBusLines(cityId: cityId);
      final LatLng userLatLng =
          LatLng(userLocation.latitude, userLocation.longitude);
      final List<({BusLine line, double distance})> nearbyScored =
          <({BusLine line, double distance})>[];

      for (final BusLine busLine in allBusLines) {
        final double distGo = busLine.polylineGo.isNotEmpty
            ? GeoMath.calculateLatLngDistanceToPolyline(
                userLatLng,
                busLine.polylineGo,
              )
            : double.infinity;
        final double distBack = busLine.polylineBack.isNotEmpty
            ? GeoMath.calculateLatLngDistanceToPolyline(
                userLatLng,
                busLine.polylineBack,
              )
            : double.infinity;
        final double minDist = distGo < distBack ? distGo : distBack;

        if (minDist <= effectiveThreshold) {
          nearbyScored.add((line: busLine, distance: minDist));
        }
      }

      nearbyScored.sort((a, b) {
        final int cmp = a.distance.compareTo(b.distance);
        if (cmp != 0) return cmp;
        return a.line.lineId.compareTo(b.line.lineId);
      });

      return nearbyScored.map((e) => e.line).toList();
    } catch (e) {
      debugPrint('Error fetching nearby bus lines: $e');
      return [];
    }
  }

  /// Calculate strongly-typed [LandmarkDistanceInfo] items for a list of [LandmarkModel]s.
  static List<LandmarkDistanceInfo> calculateLandmarkDistances(
    Position? userLocation,
    List<LandmarkModel> landmarks,
  ) {
    return landmarks.map((landmark) {
      if (userLocation == null) {
        return LandmarkDistanceInfo(
          landmark: landmark,
          distanceMeters: 0,
          formattedDistance: '—',
        );
      }
      final double distance = MapsService.calculateDistance(
        userLocation.latitude,
        userLocation.longitude,
        landmark.location.latitude,
        landmark.location.longitude,
      );

      return LandmarkDistanceInfo(
        landmark: landmark,
        distanceMeters: distance,
        formattedDistance: MapsService.formatDistance(distance),
      );
    }).toList();
  }

  /// Get strongly-typed [LandmarkDistanceInfo] items for a bus line in a specific direction (`go` or `back`).
  static List<LandmarkDistanceInfo> getLandmarksWithDistances(
    BusLine busLine,
    String direction,
    Position? userLocation,
  ) {
    final List<LandmarkModel> landmarks =
        busLine.landmarkModelsForDirection(direction);

    return calculateLandmarkDistances(userLocation, landmarks);
  }
}
