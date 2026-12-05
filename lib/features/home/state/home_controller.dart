import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/models/map_layers.dart';
import '../../../core/models/models.dart';
import '../../../core/repositories/transport_repository.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/services/local_favorites_service.dart';
import '../../../core/services/maps_service.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/geo_math.dart';
import '../../../core/widgets/trip_details_widget.dart';
import '../map/home_map_layers.dart';
import 'user_location_notifier.dart';

enum HomeLoadStatus { loading, ready, error }

typedef CurrentLocationFetcher = Future<Position?> Function({bool forceFresh});
typedef WalkingRouteFetcher = Future<WalkingRouteToLineResult> Function(
  LatLng userLocation,
  List<LatLng> routePolyline,
);

/// ViewModel managing Home screen nearby bus lines, map overlays, selected
/// directions/expansion keyed by `lineId`, memoised landmark distances, and
/// throttled GPS updates.
class HomeController extends ChangeNotifier {
  static const List<double> snapDetents = <double>[0.18, 0.42, 0.85];

  final ITransportRepository _repository;
  final LocalFavoritesService _favoritesService;
  final CurrentLocationFetcher _fetchCurrentLocation;
  final WalkingRouteFetcher _fetchWalkingRoute;
  final UserLocationNotifier locationNotifier;
  final String _cityId;

  HomeLoadStatus status = HomeLoadStatus.loading;
  List<BusLine> busLines = const <BusLine>[];
  SettingsModel? systemSettings;
  bool isMaintenanceBannerDismissed = false;
  String? errorMessage;

  String? expandedLineId;
  String? focusedLineId;
  String searchQuery = '';
  String? selectedCapacityFilter;
  final Map<String, String> _directionByLineId = <String, String>{};
  final Map<String, List<LandmarkDistanceInfo>> _landmarksCache =
      <String, List<LandmarkDistanceInfo>>{};

  List<BusLine> get filteredBusLines {
    final String normalizedQuery = ArabicNormalizer.normalize(searchQuery);
    final String? capFilter = selectedCapacityFilter;
    if (normalizedQuery.isEmpty && (capFilter == null || capFilter.isEmpty)) {
      return busLines;
    }
    return busLines.where((BusLine line) {
      if (!PassengerCapacityFormatter.matchesFilter(
        line.passengerCapacity,
        capFilter,
      )) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;

      if (ArabicNormalizer.normalize(line.nameAr).contains(normalizedQuery) ||
          ArabicNormalizer.normalize(line.lineCode).contains(normalizedQuery) ||
          ArabicNormalizer.normalize(line.goDirection?.displayNameAr ?? '')
              .contains(normalizedQuery) ||
          ArabicNormalizer.normalize(line.backDirection?.displayNameAr ?? '')
              .contains(normalizedQuery)) {
        return true;
      }

      for (final LandmarkModel lm in line.composite.landmarksGo) {
        if (ArabicNormalizer.normalize(lm.nameAr).contains(normalizedQuery)) {
          return true;
        }
      }
      for (final LandmarkModel lm in line.composite.landmarksBack) {
        if (ArabicNormalizer.normalize(lm.nameAr).contains(normalizedQuery)) {
          return true;
        }
      }
      return false;
    }).toList();
  }

  void setSearchQuery(String query) {
    if (_isDisposed || searchQuery == query) return;
    searchQuery = query;
    notifyListeners();
  }

  void setCapacityFilter(String? capacity) {
    if (_isDisposed || selectedCapacityFilter == capacity) return;
    selectedCapacityFilter = capacity;
    notifyListeners();
  }

  final ValueNotifier<MapLayers> mapLayers =
      ValueNotifier<MapLayers>(MapLayers.empty);

  double _mapBottomPadding = 180.0;
  double get mapBottomPadding => _mapBottomPadding;

  Position? get userLocation => locationNotifier.value;

  int _landmarksComputeCount = 0;

  @visibleForTesting
  int get landmarksComputeCount => _landmarksComputeCount;

  bool _isDisposed = false;

  HomeController({
    ITransportRepository? repository,
    LocalFavoritesService? favoritesService,
    CurrentLocationFetcher? fetchCurrentLocation,
    WalkingRouteFetcher? fetchWalkingRoute,
    UserLocationNotifier? locationNotifier,
    String cityId = 'sanaa',
  })  : _repository = repository ?? TransportRepository.instance,
        _favoritesService = favoritesService ?? LocalFavoritesService.instance,
        _fetchCurrentLocation =
            fetchCurrentLocation ?? MapsService.getCurrentLocation,
        _fetchWalkingRoute =
            fetchWalkingRoute ?? MapsService.getWalkingRouteToBusLine,
        locationNotifier = locationNotifier ?? UserLocationNotifier(),
        _cityId = cityId {
    this.locationNotifier.addListener(_onThrottledLocationChanged);
  }

  void _onThrottledLocationChanged() {
    if (_isDisposed) return;
    final Position? pos = locationNotifier.value;
    if (pos == null) return;

    _landmarksCache.clear();
    mapLayers.value = updateUserMarkerInLayers(mapLayers.value, pos);

    if (expandedLineId != null) {
      notifyListeners();
    }
  }

  /// Loads settings, initial GPS fix, nearby bus lines, and initial overview markers.
  /// Returns the initial [Position] if obtained so the map camera can center on it.
  Future<Position?> initialize() async {
    if (_isDisposed) return null;
    errorMessage = null;
    status = HomeLoadStatus.loading;
    notifyListeners();

    try {
      await _favoritesService.init();
      final SettingsModel settings = await _repository.getSettings();
      if (_isDisposed) return null;
      systemSettings = settings;
      notifyListeners();

      final Position? position = await _fetchCurrentLocation(forceFresh: true);
      if (_isDisposed) return null;

      if (position == null) {
        status = HomeLoadStatus.error;
        errorMessage = 'عذرًا، فشل تحديد موقعك الحالي.';
        notifyListeners();
        return null;
      }

      locationNotifier.updateNow(position);
      locationNotifier.startListening();

      await _repository.testConnection();
      final List<BusRouteComposite> composites =
          await _repository.getCompositeBusRoutes(cityId: _cityId);
      if (_isDisposed) return null;

      final double threshold = settings.walkingThreshold.toDouble();
      final List<BusLine> allLines = composites
          .where((BusRouteComposite c) => c.primaryPolyline.isNotEmpty)
          .map(BusLine.fromComposite)
          .toList();

      final LatLng userLatLng = LatLng(position.latitude, position.longitude);
      final List<({BusLine line, double distance})> nearbyScored =
          <({BusLine line, double distance})>[];
      for (final BusLine line in allLines) {
        final double distGo = line.polylineGo.isNotEmpty
            ? GeoMath.calculateLatLngDistanceToPolyline(
                userLatLng,
                line.polylineGo,
              )
            : double.infinity;
        final double distBack = line.polylineBack.isNotEmpty
            ? GeoMath.calculateLatLngDistanceToPolyline(
                userLatLng,
                line.polylineBack,
              )
            : double.infinity;
        final double minDist = distGo < distBack ? distGo : distBack;
        if (minDist <= threshold) {
          nearbyScored.add((line: line, distance: minDist));
        }
      }

      nearbyScored.sort((a, b) {
        final int cmp = a.distance.compareTo(b.distance);
        if (cmp != 0) return cmp;
        return a.line.lineId.compareTo(b.line.lineId);
      });

      final List<BusLine> nearbyLines =
          nearbyScored.map((e) => e.line).toList();

      if (nearbyLines.isEmpty) {
        busLines = const <BusLine>[];
        focusedLineId = null;
        mapLayers.value = buildOverviewMapLayers(
          busLines: const <BusLine>[],
          userLocation: position,
        );
        status = HomeLoadStatus.error;
        errorMessage = 'للأسف لا توجد باصات بالقرب منك.';
        notifyListeners();
        return position;
      }

      busLines = List<BusLine>.unmodifiable(nearbyLines);
      focusedLineId = null;
      _landmarksCache.clear();
      mapLayers.value = buildOverviewMapLayers(
        busLines: busLines,
        userLocation: position,
      );
      status = HomeLoadStatus.ready;
      notifyListeners();
      return position;
    } catch (e, st) {
      try {
        FirebaseCrashlytics.instance.recordError(
          e,
          st,
          reason: 'Error in HomeController.initialize',
        );
      } catch (_) {
        debugPrint('Error in HomeController.initialize: $e');
      }
      if (_isDisposed) return null;
      status = HomeLoadStatus.error;
      errorMessage = 'حدث خطأ أثناء تحميل البيانات';
      notifyListeners();
      return null;
    }
  }

  /// Active direction (`'go'` or `'back'`) for [lineId], defaulting to `'go'`.
  String directionFor(String lineId) => _directionByLineId[lineId] ?? 'go';

  /// Expands or collapses a card keyed by [lineId].
  void toggleExpand(String lineId) {
    if (_isDisposed) return;
    expandedLineId = expandedLineId == lineId ? null : lineId;
    notifyListeners();
  }

  /// Selects `'go'` or `'back'` for [busLine], expands its stop rail, and updates
  /// the map focus if this line is currently focused.
  Future<LatLngBounds?> selectDirection(
    BusLine busLine,
    String direction, {
    int busLineIndex = 0,
    ValueChanged<String>? onError,
  }) async {
    if (_isDisposed) return null;
    final String normalized =
        direction.toLowerCase() == 'back' ? 'back' : 'go';
    expandedLineId = busLine.lineId;
    _directionByLineId[busLine.lineId] = normalized;
    notifyListeners();

    if (focusedLineId == busLine.lineId) {
      return focusLineOnMap(
        busLine,
        direction: normalized,
        busLineIndex: busLineIndex,
        onError: onError,
      );
    }
    return null;
  }

  /// Returns memoised [LandmarkDistanceInfo] items for `(busLine.lineId, direction)`
  /// and the rounded current location so widget `build()` does zero repeated math.
  List<LandmarkDistanceInfo> landmarksFor(BusLine busLine, String direction) {
    final String normalizedDir =
        direction.toLowerCase() == 'back' ? 'back' : 'go';
    final Position? pos = userLocation;
    final String locKey = pos == null
        ? 'none'
        : '${(pos.latitude * 10000).round()},${(pos.longitude * 10000).round()}';
    final String cacheKey = '${busLine.lineId}|$normalizedDir|$locKey';

    final List<LandmarkDistanceInfo>? cached = _landmarksCache[cacheKey];
    if (cached != null) {
      return cached;
    }

    _landmarksComputeCount++;
    final List<LandmarkModel> landmarks =
        busLine.landmarkModelsForDirection(normalizedDir);
    final List<LandmarkDistanceInfo> computed = List<LandmarkDistanceInfo>.unmodifiable(
      landmarks.map((LandmarkModel landmark) {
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
      }),
    );

    _landmarksCache[cacheKey] = computed;
    return computed;
  }

  /// Focuses [busLine] on the map along [direction], computes walking directions
  /// to the nearest boarding point, updates [mapLayers], and returns bounds to frame.
  Future<LatLngBounds?> focusLineOnMap(
    BusLine busLine, {
    String? direction,
    int busLineIndex = 0,
    ValueChanged<String>? onError,
  }) async {
    if (_isDisposed) return null;
    final String activeDirection =
        (direction ?? directionFor(busLine.lineId)).toLowerCase() == 'back'
            ? 'back'
            : 'go';
    final List<LatLng> routePolyline =
        busLine.polylineForDirection(activeDirection);
    final Position? pos = userLocation;
    if (pos == null || routePolyline.isEmpty) return null;

    final LatLng userLatLng = LatLng(pos.latitude, pos.longitude);

    try {
      final WalkingRouteToLineResult walkingResult =
          await _fetchWalkingRoute(userLatLng, routePolyline);
      if (_isDisposed) return null;

      final LatLng boardingPoint = walkingResult.boardingPoint;
      final List<LatLng> walkingPolyline =
          walkingResult.walkingPolyline.isNotEmpty
              ? walkingResult.walkingPolyline
              : <LatLng>[userLatLng, boardingPoint];

      focusedLineId = busLine.lineId;
      mapLayers.value = buildFocusedDirectionMapLayers(
        busLine: busLine,
        busLineIndex: busLineIndex,
        activeDirection: activeDirection,
        userLatLng: userLatLng,
        boardingPoint: boardingPoint,
        routePolyline: routePolyline,
        walkingPolyline: walkingPolyline,
      );
      notifyListeners();

      final List<LatLng> allPoints = <LatLng>[
        ...routePolyline,
        ...walkingPolyline,
      ];
      return MapsService.boundsFromLatLngList(allPoints);
    } catch (e, st) {
      try {
        FirebaseCrashlytics.instance.recordError(
          e,
          st,
          reason: 'Directions API error',
        );
      } catch (_) {
        debugPrint('Directions API error: $e');
      }
      if (!_isDisposed) {
        onError?.call('تعذر جلب الاتجاهات');
      }
      return null;
    }
  }

  /// Clears focus on any single line and restores overview markers/polylines.
  void resetAllNearbyLinesOnMap() {
    if (_isDisposed) return;
    focusedLineId = null;
    mapLayers.value = buildOverviewMapLayers(
      busLines: busLines,
      userLocation: userLocation,
    );
    notifyListeners();
  }

  void dismissMaintenanceBanner() {
    if (_isDisposed || isMaintenanceBannerDismissed) return;
    isMaintenanceBannerDismissed = true;
    notifyListeners();
  }

  void dismissErrorToReadyMap() {
    if (_isDisposed) return;
    errorMessage = null;
    status = HomeLoadStatus.ready;
    notifyListeners();
  }

  /// Updates [mapBottomPadding] only when the sheet settles on one of its snap
  /// detents, preventing frame-by-frame GoogleMap rebuilds during drags.
  bool updateSheetExtent(double extent, double screenHeight) {
    if (_isDisposed || screenHeight <= 0) return false;
    bool settledAtDetent = false;
    for (final double detent in snapDetents) {
      if ((extent - detent).abs() <= 0.015) {
        settledAtDetent = true;
        break;
      }
    }
    if (!settledAtDetent) return false;

    final double cappedExtent = extent > 0.45 ? 0.42 : extent;
    final double nextPadding =
        (cappedExtent * screenHeight).clamp(96.0, screenHeight * 0.45);
    if ((nextPadding - _mapBottomPadding).abs() < 4.0) {
      return false;
    }

    _mapBottomPadding = nextPadding;
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _isDisposed = true;
    locationNotifier.removeListener(_onThrottledLocationChanged);
    locationNotifier.dispose();
    mapLayers.dispose();
    super.dispose();
  }
}
