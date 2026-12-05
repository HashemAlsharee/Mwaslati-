import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/models/map_layers.dart';
import '../../../core/models/models.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/services/google_places_service.dart';
import '../../../core/services/maps_service.dart';
import '../../../core/services/route_service.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/geo_math.dart';
import '../../../core/widgets/trip_details_widget.dart';
import 'landmark_search_controller.dart';
import 'plan_map_layers.dart';

enum PlanRouteStatus { idle, loading, result, error }

enum MapPickMode { none, from, to }

/// ViewModel coordinating origin/destination state, map-pick flow,
/// route calculation, map overlay updates, and timeline segment metadata
/// for [PlanScreen].
class PlanController extends ChangeNotifier {
  static const List<double> snapDetents = <double>[0.15, 0.52, 0.85];

  final LandmarkSearchController searchController;
  final Future<Position?> Function() _fetchUserLocation;
  final Future<List<BusLine>> Function(LatLng location) _fetchNearbyBusLines;
  final Future<List<RouteResult>> Function(LatLng start, LatLng end)
      _multiRoutePlanner;
  final DirectionsPolylineFetcher _fetchDirectionsPolyline;
  final Future<List<BusRouteComposite>> Function() _fetchComposites;

  final TextEditingController fromController = TextEditingController();
  final TextEditingController toController = TextEditingController();
  final ValueNotifier<MapLayers> mapLayers =
      ValueNotifier<MapLayers>(MapLayers.empty);
  final ValueNotifier<double> sheetExtentNotifier = ValueNotifier<double>(0.52);

  PlanRouteStatus routeStatus = PlanRouteStatus.idle;
  MapPickMode mapPickMode = MapPickMode.none;
  bool loadingLocation = true;
  bool isResolvingPlace = false;

  Position? currentPosition;
  LatLng? startLocation;
  LatLng? endLocation;
  LatLng? cameraCenterLocation;
  RouteResult? routeResult;
  List<RouteResult> routeAlternatives = const <RouteResult>[];
  int selectedAlternativeIndex = 0;
  String errorMessage = '';
  double mapBottomPadding = 220.0;

  List<BusRouteComposite> _composites = const <BusRouteComposite>[];
  bool _isDisposed = false;

  bool get isLoadingRoute => routeStatus == PlanRouteStatus.loading;
  bool get isSelectingLocation => mapPickMode != MapPickMode.none;
  bool get selectingForFromField => mapPickMode == MapPickMode.from;

  PlanController({
    LandmarkSearchController? searchController,
    Future<Position?> Function()? fetchUserLocation,
    Future<List<BusLine>> Function(LatLng location)? fetchNearbyBusLines,
    Future<RouteResult> Function(LatLng start, LatLng end)? routePlanner,
    Future<List<RouteResult>> Function(LatLng start, LatLng end)?
        multiRoutePlanner,
    DirectionsPolylineFetcher? fetchDirectionsPolyline,
    Future<List<BusRouteComposite>> Function()? fetchComposites,
  })  : searchController = searchController ?? LandmarkSearchController(),
        _fetchUserLocation = fetchUserLocation ?? RouteService.getUserLocation,
        _fetchNearbyBusLines =
            fetchNearbyBusLines ?? RouteService.findNearbyBusLines,
        _multiRoutePlanner = multiRoutePlanner ??
            (routePlanner != null
                ? ((LatLng start, LatLng end) async =>
                    <RouteResult>[await routePlanner(start, end)])
                : RouteService.planRoutes),
        _fetchDirectionsPolyline =
            fetchDirectionsPolyline ?? MapsService.getDirectionsPolyline,
        _fetchComposites =
            fetchComposites ?? FirestoreService.getCompositeBusRoutes;

  Future<LatLng?> initialize() async {
    if (_isDisposed) return null;
    final Future<void> landmarksFuture = searchController.loadLandmarks();
    final Future<void> compositesFuture = _loadCompositesQuietly();
    final LatLng? location = await detectCurrentLocation();
    await Future.wait(<Future<void>>[landmarksFuture, compositesFuture]);
    return location;
  }

  Future<void> _loadCompositesQuietly() async {
    try {
      final List<BusRouteComposite> composites = await _fetchComposites();
      if (_isDisposed) return;
      _composites = List<BusRouteComposite>.unmodifiable(composites);
    } catch (e) {
      debugPrint('Error preloading bus composites for timeline stops: $e');
    }
  }

  /// Detects current GPS coordinates and labels `'موقعي الحالي'` with the
  /// nearest transit landmark when nearby lines exist.
  Future<LatLng?> detectCurrentLocation() async {
    if (_isDisposed) return null;
    loadingLocation = true;
    errorMessage = '';
    notifyListeners();

    try {
      final Position? position = await _fetchUserLocation();
      if (_isDisposed) return null;

      if (position != null) {
        currentPosition = position;
        startLocation = LatLng(position.latitude, position.longitude);

        String locationName = 'موقعي الحالي';
        try {
          final List<BusLine> nearbyLines =
              await _fetchNearbyBusLines(startLocation!);
          if (_isDisposed) return null;

          if (nearbyLines.isNotEmpty) {
            final LatLng closestPoint = RouteService.findClosestPointOnPolyline(
              startLocation!,
              nearbyLines.first.polyline,
            );
            final Landmark nearestLandmark = RouteService.findNearestLandmark(
              closestPoint,
              nearbyLines.first.landmarksGo,
            );
            if (nearestLandmark.name.isNotEmpty) {
              locationName = 'موقعي الحالي (${nearestLandmark.name})';
            }
          }
        } catch (_) {
          // Keep default 'موقعي الحالي' label if nearby lookup fails.
        }

        if (_isDisposed) return null;
        fromController.text = locationName;
        loadingLocation = false;
        notifyListeners();
        return startLocation;
      } else {
        loadingLocation = false;
        errorMessage = 'لم يتم العثور على الموقع الحالي';
        notifyListeners();
        return null;
      }
    } catch (e) {
      if (_isDisposed) return null;
      loadingLocation = false;
      errorMessage = 'حدث خطأ أثناء تحديد الموقع';
      notifyListeners();
      return null;
    }
  }

  /// Selects an item from Google Maps autocomplete results, resolves its
  /// coordinates inside Greater Sana'a, and updates origin or destination.
  Future<LatLng?> selectPlacePrediction(
    GooglePlacePrediction prediction,
  ) async {
    if (_isDisposed) return null;
    final bool forFrom = searchController.activeField == ActiveSearchField.from;

    if (forFrom) {
      fromController.text = prediction.mainText;
      startLocation = null;
    } else {
      toController.text = prediction.mainText;
      endLocation = null;
    }
    errorMessage = '';
    searchController.closeSearch();
    isResolvingPlace = true;
    notifyListeners();

    final LatLng? resolved =
        await searchController.resolvePredictionLocation(prediction);
    if (_isDisposed) return null;
    isResolvingPlace = false;

    if (resolved != null) {
      if (forFrom) {
        startLocation = resolved;
      } else {
        endLocation = resolved;
      }
      routeResult = null;
      routeAlternatives = const <RouteResult>[];
      selectedAlternativeIndex = 0;
      if (routeStatus == PlanRouteStatus.result) {
        routeStatus = PlanRouteStatus.idle;
      }
      mapLayers.value = MapLayers.empty;
      notifyListeners();
      return resolved;
    } else {
      if (forFrom) {
        startLocation = null;
      } else {
        endLocation = null;
      }
      errorMessage = 'تعذر تحديد موقع هذا المكان داخل نطاق صنعاء وضواحيها';
      notifyListeners();
      return null;
    }
  }

  void onFromTextChanged(String query) {
    if (_isDisposed) return;
    startLocation = null;
    searchController.onQueryChanged(query, field: ActiveSearchField.from);
  }

  void onToTextChanged(String query) {
    if (_isDisposed) return;
    endLocation = null;
    searchController.onQueryChanged(query, field: ActiveSearchField.to);
  }

  void clearFromField() {
    if (_isDisposed) return;
    fromController.clear();
    startLocation = null;
    searchController.flushQuery('', field: ActiveSearchField.from);
    notifyListeners();
  }

  void clearToField() {
    if (_isDisposed) return;
    toController.clear();
    endLocation = null;
    searchController.flushQuery('', field: ActiveSearchField.to);
    notifyListeners();
  }

  void swapFields() {
    if (_isDisposed) return;
    final String tempText = fromController.text;
    fromController.text = toController.text;
    toController.text = tempText;

    final LatLng? tempLoc = startLocation;
    startLocation = endLocation;
    endLocation = tempLoc;
    notifyListeners();
  }

  Future<LatLng?> useMyLocation() async {
    if (_isDisposed) return null;
    if (currentPosition != null) {
      startLocation = LatLng(
        currentPosition!.latitude,
        currentPosition!.longitude,
      );
      fromController.text = 'موقعي الحالي';
      searchController.closeSearch();
      notifyListeners();
      return startLocation;
    }
    return detectCurrentLocation();
  }

  void startMapPick({required bool forFromField}) {
    if (_isDisposed) return;
    searchController.closeSearch();
    mapPickMode = forFromField ? MapPickMode.from : MapPickMode.to;
    sheetExtentNotifier.value = 0.15;
    notifyListeners();
  }

  void cancelMapPick() {
    if (_isDisposed || mapPickMode == MapPickMode.none) return;
    mapPickMode = MapPickMode.none;
    sheetExtentNotifier.value = 0.52;
    notifyListeners();
  }

  void updateCameraCenter(CameraPosition position) {
    cameraCenterLocation = position.target;
  }

  String confirmCameraCenterPick() {
    final LatLng fallback =
        startLocation ?? MapsService.getInitialCameraPosition().target;
    return selectLocationFromMap(cameraCenterLocation ?? fallback);
  }

  /// Resolves a coordinate tapped on the map (or confirmed at center crosshair)
  /// into `'قرب <landmark>'` within 350 m or `'موقع مختار من الخريطة'`.
  String selectLocationFromMap(LatLng location) {
    final bool wasFrom = mapPickMode == MapPickMode.from;
    try {
      String locationName = 'موقع مختار من الخريطة';
      final List<LandmarkSearchResult> candidates = searchController.allResults;
      if (candidates.isNotEmpty) {
        LandmarkModel nearest = candidates.first.landmark;
        double minDist = GeoMath.haversineMeters(
          location.latitude,
          location.longitude,
          nearest.location.latitude,
          nearest.location.longitude,
        );
        for (int i = 1; i < candidates.length; i++) {
          final LandmarkModel lm = candidates[i].landmark;
          final double dist = GeoMath.haversineMeters(
            location.latitude,
            location.longitude,
            lm.location.latitude,
            lm.location.longitude,
          );
          if (dist < minDist) {
            minDist = dist;
            nearest = lm;
          }
        }
        if (minDist <= 350 && nearest.nameAr.isNotEmpty) {
          locationName = 'قرب ${nearest.nameAr}';
        }
      }

      if (wasFrom) {
        startLocation = location;
        fromController.text = locationName;
      } else {
        endLocation = location;
        toController.text = locationName;
      }

      mapPickMode = MapPickMode.none;
      sheetExtentNotifier.value = 0.52;
      routeResult = null;
      routeAlternatives = const <RouteResult>[];
      selectedAlternativeIndex = 0;
      routeStatus = PlanRouteStatus.idle;
      mapLayers.value = MapLayers.empty;
      errorMessage = '';
      notifyListeners();
      return 'تم اختيار الموقع بنجاح';
    } catch (_) {
      mapPickMode = MapPickMode.none;
      sheetExtentNotifier.value = 0.52;
      notifyListeners();
      return 'حدث خطأ أثناء اختيار الموقع';
    }
  }

  Future<void> resolveTypedLocationsIfNeeded() async {
    if (startLocation == null &&
        ArabicNormalizer.effectiveQuery(fromController.text).isNotEmpty) {
      final ({LatLng location, String label})? match =
          await searchController.resolveTypedQueryInSanaa(fromController.text);
      if (_isDisposed) return;
      if (match != null) {
        startLocation = match.location;
      }
    }
    if (endLocation == null &&
        ArabicNormalizer.effectiveQuery(toController.text).isNotEmpty) {
      final ({LatLng location, String label})? match =
          await searchController.resolveTypedQueryInSanaa(toController.text);
      if (_isDisposed) return;
      if (match != null) {
        endLocation = match.location;
      }
    }
  }

  /// Plans a route from [startLocation] to [endLocation], validates missing inputs,
  /// updates [mapLayers], and returns bounds for camera framing.
  Future<LatLngBounds?> planRoute() async {
    if (_isDisposed) return null;
    searchController.closeSearch();

    final bool needsResolve = (startLocation == null &&
            ArabicNormalizer.effectiveQuery(fromController.text).isNotEmpty) ||
        (endLocation == null &&
            ArabicNormalizer.effectiveQuery(toController.text).isNotEmpty);
    if (needsResolve) {
      routeStatus = PlanRouteStatus.loading;
      errorMessage = '';
      notifyListeners();
      await resolveTypedLocationsIfNeeded();
      if (_isDisposed) return null;
    }

    if (startLocation == null) {
      errorMessage = 'الرجاء تحديد موقع البداية';
      routeStatus = PlanRouteStatus.error;
      notifyListeners();
      return null;
    }

    if (endLocation == null) {
      errorMessage = 'الرجاء تحديد الوجهة من المعالم أو الخريطة';
      routeStatus = PlanRouteStatus.error;
      notifyListeners();
      return null;
    }

    routeStatus = PlanRouteStatus.loading;
    errorMessage = '';
    routeResult = null;
    routeAlternatives = const <RouteResult>[];
    selectedAlternativeIndex = 0;
    mapLayers.value = MapLayers.empty;
    notifyListeners();

    try {
      final List<RouteResult> alternatives =
          await _multiRoutePlanner(startLocation!, endLocation!);
      if (_isDisposed) return null;

      final List<RouteResult> validAlternatives = alternatives
          .where((RouteResult r) =>
              r.status == 'success' || r.status == 'walking')
          .toList();

      if (validAlternatives.isNotEmpty) {
        routeAlternatives = List<RouteResult>.unmodifiable(validAlternatives);
        selectedAlternativeIndex = 0;
        return await _applySelectedAlternative(validAlternatives.first);
      } else {
        routeStatus = PlanRouteStatus.error;
        errorMessage = alternatives.isNotEmpty
            ? alternatives.first.message
            : 'تعذر العثور على مسار';
        notifyListeners();
        return null;
      }
    } catch (_) {
      if (_isDisposed) return null;
      routeStatus = PlanRouteStatus.error;
      errorMessage = 'حدث خطأ أثناء تخطيط المسار';
      notifyListeners();
      return null;
    }
  }

  /// Switches the active planned route among [routeAlternatives] and rebuilds [mapLayers].
  Future<LatLngBounds?> selectAlternative(int index) async {
    if (_isDisposed ||
        index < 0 ||
        index >= routeAlternatives.length ||
        startLocation == null ||
        endLocation == null) {
      return null;
    }
    if (index == selectedAlternativeIndex && routeResult != null) {
      return null;
    }
    selectedAlternativeIndex = index;
    return _applySelectedAlternative(routeAlternatives[index]);
  }

  Future<LatLngBounds?> _applySelectedAlternative(RouteResult result) async {
    final MapLayers builtLayers = await buildPlannedRouteMapLayers(
      result: result,
      startLocation: startLocation!,
      endLocation: endLocation!,
      startLabel: fromController.text,
      endLabel: toController.text,
      fetchDirectionsPolyline: _fetchDirectionsPolyline,
    );
    if (_isDisposed) return null;

    routeResult = result;
    mapLayers.value = builtLayers;
    routeStatus = PlanRouteStatus.result;
    notifyListeners();

    final List<LatLng> allPoints = <LatLng>[
      startLocation!,
      endLocation!,
      for (final Polyline poly in builtLayers.polylines) ...poly.points,
    ];
    return MapsService.boundsFromLatLngList(allPoints);
  }

  void dismissError() {
    if (_isDisposed || errorMessage.isEmpty) return;
    errorMessage = '';
    if (routeStatus == PlanRouteStatus.error) {
      routeStatus =
          routeResult != null ? PlanRouteStatus.result : PlanRouteStatus.idle;
    }
    notifyListeners();
  }

  /// Tracks sheet extent in [sheetExtentNotifier] without rebuilding the screen,
  /// updating [mapBottomPadding] only when the sheet rests near a snap detent.
  bool onSheetExtentChanged(double extent, {double viewportHeight = 800.0}) {
    if (_isDisposed) return false;
    sheetExtentNotifier.value = extent;
    if (viewportHeight <= 0) return false;

    bool settledAtDetent = false;
    for (final double detent in snapDetents) {
      if ((extent - detent).abs() <= 0.015) {
        settledAtDetent = true;
        break;
      }
    }
    if (!settledAtDetent) return false;

    final double cappedExtent = extent > 0.55 ? 0.52 : extent;
    final double nextPadding =
        (cappedExtent * viewportHeight).clamp(96.0, viewportHeight * 0.52);
    if ((nextPadding - mapBottomPadding).abs() < 4.0) {
      return false;
    }

    mapBottomPadding = nextPadding;
    notifyListeners();
    return true;
  }

  /// Returns ordered intermediate stops for [segment] between its boarding
  /// and drop-off landmarks (when loaded composites match).
  List<LandmarkDistanceInfo> landmarksForSegment(RouteSegment segment) {
    BusRouteComposite? match;
    for (final BusRouteComposite comp in _composites) {
      if (comp.goDirection?.directionId == segment.directionId ||
          comp.backDirection?.directionId == segment.directionId) {
        match = comp;
        break;
      }
      if (comp.lineId == segment.busLineId) {
        match = comp;
      }
    }
    if (match == null) return const <LandmarkDistanceInfo>[];

    final List<LandmarkModel> directionStops =
        segment.direction == DirectionType.BACK && match.landmarksBack.isNotEmpty
            ? match.landmarksBack
            : match.landmarksGo;
    if (directionStops.isEmpty) return const <LandmarkDistanceInfo>[];

    int startIndex = directionStops.indexWhere(
      (LandmarkModel lm) => lm.landmarkId == segment.startLandmarkId,
    );
    int endIndex = directionStops.indexWhere(
      (LandmarkModel lm) => lm.landmarkId == segment.endLandmarkId,
    );

    if (startIndex < 0) startIndex = 0;
    if (endIndex < 0) endIndex = directionStops.length - 1;
    final List<LandmarkModel> sliced = startIndex <= endIndex
        ? directionStops.sublist(startIndex, endIndex + 1)
        : directionStops;

    final Position? pos = currentPosition;
    return sliced
        .map((LandmarkModel landmark) {
          if (pos == null) {
            return LandmarkDistanceInfo(
              landmark: landmark,
              distanceMeters: 0,
              formattedDistance: '—',
            );
          }
          final double distance = GeoMath.haversineMeters(
            pos.latitude,
            pos.longitude,
            landmark.location.latitude,
            landmark.location.longitude,
          );
          return LandmarkDistanceInfo(
            landmark: landmark,
            distanceMeters: distance,
            formattedDistance: GeoMath.formatDistance(distance),
          );
        })
        .toList(growable: false);
  }

  RouteDirectionModel? directionModelForSegment(RouteSegment segment) {
    for (final BusRouteComposite comp in _composites) {
      if (comp.goDirection?.directionId == segment.directionId) {
        return comp.goDirection;
      }
      if (comp.backDirection?.directionId == segment.directionId) {
        return comp.backDirection;
      }
      if (comp.lineId == segment.busLineId) {
        return segment.direction == DirectionType.BACK
            ? (comp.backDirection ?? comp.goDirection)
            : (comp.goDirection ?? comp.backDirection);
      }
    }
    return null;
  }

  @override
  void dispose() {
    _isDisposed = true;
    fromController.dispose();
    toController.dispose();
    mapLayers.dispose();
    sheetExtentNotifier.dispose();
    searchController.dispose();
    super.dispose();
  }
}
