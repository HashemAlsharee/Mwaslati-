import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/models/models.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/services/local_favorites_service.dart';
import '../../../core/services/maps_service.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/widgets/trip_details_widget.dart';

typedef FavoritesLocationFetcher = Future<Position?> Function();
typedef AllBusLinesFetcher = Future<List<BusLine>> Function();
typedef FavoritesLandmarksCalculator = List<LandmarkDistanceInfo> Function(
  BusLine busLine,
  String direction,
  Position? userLocation,
);

/// ViewModel for [FavoritesScreen] managing saved bus lines, expansion and
/// direction state keyed by `lineId` (preventing index-shift bugs when items
/// are removed or restored), and memoised landmark distances.
class FavoritesController extends ChangeNotifier {
  final LocalFavoritesService _favoritesService;
  final AllBusLinesFetcher _fetchAllBusLines;
  final FavoritesLocationFetcher _fetchCurrentLocation;
  final FavoritesLandmarksCalculator _calculateLandmarks;

  List<BusLine> _allBusLines = const <BusLine>[];
  List<BusLine> _favoriteBusLines = const <BusLine>[];
  Position? _userLocation;
  bool _isLoading = true;
  String? _errorMessage;

  String? _expandedLineId;
  String _searchQuery = '';
  String? _selectedCapacityFilter;
  final Map<String, String> _directionByLineId = <String, String>{};
  final Map<String, List<LandmarkDistanceInfo>> _landmarksCache =
      <String, List<LandmarkDistanceInfo>>{};

  bool _isListening = false;
  bool _isDisposed = false;

  FavoritesController({
    LocalFavoritesService? favoritesService,
    AllBusLinesFetcher? fetchAllBusLines,
    FavoritesLocationFetcher? fetchCurrentLocation,
    FavoritesLandmarksCalculator? calculateLandmarks,
  })  : _favoritesService = favoritesService ?? LocalFavoritesService.instance,
        _fetchAllBusLines =
            fetchAllBusLines ?? (() => FirestoreService.getAllBusLines()),
        _fetchCurrentLocation =
            fetchCurrentLocation ?? (() => MapsService.getCurrentLocation()),
        _calculateLandmarks =
            calculateLandmarks ?? FirestoreService.getLandmarksWithDistances;

  List<BusLine> get favoriteBusLines =>
      List<BusLine>.unmodifiable(_favoriteBusLines);
  String get searchQuery => _searchQuery;
  String? get selectedCapacityFilter => _selectedCapacityFilter;

  List<BusLine> get filteredFavoriteBusLines {
    final String normalizedQuery = ArabicNormalizer.normalize(_searchQuery);
    final String? capFilter = _selectedCapacityFilter;
    if (normalizedQuery.isEmpty && (capFilter == null || capFilter.isEmpty)) {
      return favoriteBusLines;
    }
    return _favoriteBusLines.where((BusLine line) {
      if (!PassengerCapacityFormatter.matchesFilter(
        line.passengerCapacity,
        capFilter,
      )) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;
      return ArabicNormalizer.normalize(line.nameAr).contains(normalizedQuery) ||
          ArabicNormalizer.normalize(line.lineCode).contains(normalizedQuery) ||
          ArabicNormalizer.normalize(line.goDirection?.displayNameAr ?? '')
              .contains(normalizedQuery) ||
          ArabicNormalizer.normalize(line.backDirection?.displayNameAr ?? '')
              .contains(normalizedQuery);
    }).toList();
  }

  void setSearchQuery(String query) {
    if (_isDisposed || _searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void setCapacityFilter(String? capacity) {
    if (_isDisposed || _selectedCapacityFilter == capacity) return;
    _selectedCapacityFilter = capacity;
    notifyListeners();
  }
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  Position? get userLocation => _userLocation;
  String? get expandedLineId => _expandedLineId;

  bool isExpanded(String lineId) => _expandedLineId == lineId;

  String directionFor(String lineId) => _directionByLineId[lineId] ?? 'go';

  Future<void> initialize() async {
    if (_isDisposed) return;

    if (!_isListening) {
      _favoritesService.addListener(_onFavoritesUpdated);
      _isListening = true;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _favoritesService.init();
      if (_isDisposed) return;

      final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
        _fetchCurrentLocation().catchError((_) => null),
        _fetchAllBusLines(),
      ]);

      if (_isDisposed) return;

      final Position? pos = results[0] as Position?;
      final List<BusLine> fetchedLines =
          (results[1] as List<BusLine>?) ?? const <BusLine>[];

      _userLocation = pos;
      _allBusLines = fetchedLines;
      _landmarksCache.clear();
      _syncFavoritesFromCache(notify: false);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (_isDisposed) return;
      _isLoading = false;
      _errorMessage = 'تعذر تحميل الخطوط المحفوظة. تحقق من الاتصال وحاول مجدداً.';
      notifyListeners();
    }
  }

  void _onFavoritesUpdated() {
    if (_isDisposed) return;
    _syncFavoritesFromCache();
  }

  void _syncFavoritesFromCache({bool notify = true}) {
    final List<BusLine> matched = <BusLine>[];
    for (final BusLine busLine in _allBusLines) {
      if (_favoritesService.isFavorite(
        busLine.lineId,
        lineCode: busLine.lineCode,
      )) {
        matched.add(busLine);
      }
    }

    _favoriteBusLines = matched;
    if (_expandedLineId != null &&
        !matched.any((BusLine b) => b.lineId == _expandedLineId)) {
      _expandedLineId = null;
    }

    if (notify) {
      notifyListeners();
    }
  }

  void toggleExpand(String lineId) {
    if (_isDisposed) return;
    _expandedLineId = _expandedLineId == lineId ? null : lineId;
    notifyListeners();
  }

  void selectDirection(String lineId, String direction) {
    if (_isDisposed) return;
    _directionByLineId[lineId] = direction;
    _expandedLineId = lineId;
    notifyListeners();
  }

  List<LandmarkDistanceInfo> landmarksFor(BusLine busLine, String direction) {
    final Position? loc = _userLocation;
    final String locKey = loc == null
        ? 'none'
        : '${loc.latitude.toStringAsFixed(4)},${loc.longitude.toStringAsFixed(4)}';
    final String cacheKey = '${busLine.lineId}|$direction|$locKey';
    return _landmarksCache.putIfAbsent(
      cacheKey,
      () => _calculateLandmarks(busLine, direction, loc),
    );
  }

  Future<void> removeFavorite(BusLine busLine) async {
    if (_isDisposed) return;
    await _favoritesService.removeFavorite(
      busLine.lineId,
      lineCode: busLine.lineCode,
    );
  }

  Future<void> restoreFavorite(BusLine busLine) async {
    if (_isDisposed) return;
    await _favoritesService.addFavorite(busLine.lineId);
  }

  @override
  void dispose() {
    _isDisposed = true;
    if (_isListening) {
      _favoritesService.removeListener(_onFavoritesUpdated);
      _isListening = false;
    }
    super.dispose();
  }
}
