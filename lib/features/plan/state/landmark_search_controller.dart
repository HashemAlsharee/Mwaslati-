import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/models/models.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/services/google_places_service.dart';
import '../../../core/utils/arabic_normalizer.dart';
import '../../../core/utils/geo_math.dart';
import '../../../core/widgets/trip_details_widget.dart';

enum ActiveSearchField { none, from, to }

class _IndexedLandmark {
  final LandmarkSearchResult item;
  final String nameArNorm;
  final String nameEnNorm;
  final String categoryArNorm;

  const _IndexedLandmark({
    required this.item,
    required this.nameArNorm,
    required this.nameEnNorm,
    required this.categoryArNorm,
  });
}

/// Manages live Google Maps Places search (restricted to Greater Sana'a) on
/// both origin and destination fields, while keeping background transit
/// landmarks loaded for reverse-labeling map taps and offline fallback.
class LandmarkSearchController extends ChangeNotifier {
  final Future<List<LandmarkSearchResult>> Function() _loader;
  final GooglePlacesService _placesService;
  final Duration debounceDuration;

  ActiveSearchField activeField = ActiveSearchField.none;
  String rawQuery = '';
  bool isLoading = false;
  bool isSearchingPlaces = false;
  String searchError = '';

  List<GooglePlacePrediction> placePredictions =
      const <GooglePlacePrediction>[];
  List<_IndexedLandmark> _indexed = const <_IndexedLandmark>[];
  List<LandmarkSearchResult> _allResults = const <LandmarkSearchResult>[];

  Timer? _debounceTimer;
  int _searchRequestId = 0;
  bool _isDisposed = false;

  List<LandmarkSearchResult> get allResults => _allResults;

  LandmarkSearchController({
    Future<List<LandmarkSearchResult>> Function()? loader,
    GooglePlacesService? placesService,
    this.debounceDuration = const Duration(milliseconds: 350),
    List<LandmarkSearchResult>? initialLandmarks,
  })  : _loader = loader ?? FirestoreService.searchLandmarks,
        _placesService = placesService ?? GooglePlacesService() {
    if (initialLandmarks != null) {
      _indexLandmarks(initialLandmarks);
    }
  }

  Future<void> loadLandmarks() async {
    if (_isDisposed) return;
    isLoading = true;
    notifyListeners();
    try {
      final List<LandmarkSearchResult> results = await _loader();
      if (_isDisposed) return;
      _indexLandmarks(results);
    } catch (e) {
      debugPrint('Error loading landmarks for fallback: $e');
    } finally {
      if (!_isDisposed) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  void setLandmarks(List<LandmarkSearchResult> items) {
    if (_isDisposed) return;
    _indexLandmarks(items);
    notifyListeners();
  }

  void _indexLandmarks(List<LandmarkSearchResult> items) {
    _allResults = List<LandmarkSearchResult>.unmodifiable(items);
    _indexed = items
        .map(
          (LandmarkSearchResult item) => _IndexedLandmark(
            item: item,
            nameArNorm: ArabicNormalizer.normalize(item.landmark.nameAr),
            nameEnNorm: ArabicNormalizer.normalize(item.landmark.nameEn),
            categoryArNorm: ArabicNormalizer.normalize(
              LandmarkCategoryUiHelper.labelAr(item.landmark.category),
            ),
          ),
        )
        .toList(growable: false);
  }

  void activateField(ActiveSearchField field, {String currentText = ''}) {
    if (_isDisposed) return;
    _debounceTimer?.cancel();
    activeField = field;
    rawQuery = currentText;

    final String effective = ArabicNormalizer.effectiveQuery(currentText);
    if (effective.isEmpty) {
      _searchRequestId++;
      placePredictions = const <GooglePlacePrediction>[];
      isSearchingPlaces = false;
      searchError = '';
      notifyListeners();
      return;
    }

    unawaited(_performPlacesSearch(currentText.trim(), effective));
  }

  void closeSearch() {
    if (_isDisposed) return;
    _debounceTimer?.cancel();
    _searchRequestId++;
    isSearchingPlaces = false;
    if (activeField == ActiveSearchField.none) return;
    activeField = ActiveSearchField.none;
    notifyListeners();
  }

  /// Debounces typing queries by [debounceDuration] before querying Google
  /// Places API inside Greater Sana'a.
  void onQueryChanged(String query, {ActiveSearchField? field}) {
    if (_isDisposed) return;
    rawQuery = query;
    if (field != null && activeField != field) {
      activeField = field;
      notifyListeners();
    }

    _debounceTimer?.cancel();
    final String effective = ArabicNormalizer.effectiveQuery(query);
    if (effective.isEmpty) {
      _searchRequestId++;
      placePredictions = const <GooglePlacePrediction>[];
      isSearchingPlaces = false;
      searchError = '';
      notifyListeners();
      return;
    }

    _debounceTimer = Timer(debounceDuration, () {
      if (_isDisposed) return;
      unawaited(_performPlacesSearch(query.trim(), effective));
    });
  }

  /// Applies [query] immediately without waiting for the debounce timer
  /// (e.g., when clearing a field).
  void flushQuery(String query, {ActiveSearchField? field}) {
    if (_isDisposed) return;
    _debounceTimer?.cancel();
    if (field != null) {
      activeField = field;
    }
    rawQuery = query;

    final String effective = ArabicNormalizer.effectiveQuery(query);
    if (effective.isEmpty) {
      _searchRequestId++;
      placePredictions = const <GooglePlacePrediction>[];
      isSearchingPlaces = false;
      searchError = '';
      notifyListeners();
      return;
    }

    unawaited(_performPlacesSearch(query.trim(), effective));
  }

  Future<void> _performPlacesSearch(
    String rawText,
    String effectiveQuery,
  ) async {
    final int reqId = ++_searchRequestId;
    isSearchingPlaces = true;
    searchError = '';
    notifyListeners();

    try {
      final List<GooglePlacePrediction> remote =
          await _placesService.autocompleteInSanaa(rawText);
      if (_isDisposed || reqId != _searchRequestId) return;

      final List<GooglePlacePrediction> combined =
          List<GooglePlacePrediction>.from(remote);
      final List<GooglePlacePrediction> localMatches =
          _matchingLocalPredictions(effectiveQuery, maxItems: 3);

      for (final GooglePlacePrediction local in localMatches) {
        final String localNorm = ArabicNormalizer.normalize(local.mainText);
        final LatLng? localPos = local.preResolvedLocation;
        final bool isDup = combined.any((GooglePlacePrediction r) {
          if (ArabicNormalizer.normalize(r.mainText) != localNorm) {
            return false;
          }
          final LatLng? rPos = r.preResolvedLocation;
          if (localPos == null || rPos == null) return true;
          return GeoMath.haversineMeters(
                localPos.latitude,
                localPos.longitude,
                rPos.latitude,
                rPos.longitude,
              ) <=
              120.0;
        });
        if (!isDup) {
          combined.add(local);
        }
      }

      placePredictions = List<GooglePlacePrediction>.unmodifiable(combined);
      isSearchingPlaces = false;
      notifyListeners();
    } catch (_) {
      if (_isDisposed || reqId != _searchRequestId) return;

      final List<GooglePlacePrediction> localFallback =
          _matchingLocalPredictions(effectiveQuery);

      if (localFallback.isNotEmpty) {
        placePredictions =
            List<GooglePlacePrediction>.unmodifiable(localFallback);
        searchError = '';
      } else {
        placePredictions = const <GooglePlacePrediction>[];
        searchError = 'تعذر الاتصال بمحرك بحث الخرائط';
      }
      isSearchingPlaces = false;
      notifyListeners();
    }
  }

  List<GooglePlacePrediction> _matchingLocalPredictions(
    String effectiveQuery, {
    int? maxItems,
  }) {
    final Iterable<GooglePlacePrediction> mapped = _indexed
        .where(
          (_IndexedLandmark entry) =>
              entry.nameArNorm.contains(effectiveQuery) ||
              entry.nameEnNorm.contains(effectiveQuery) ||
              entry.categoryArNorm.contains(effectiveQuery),
        )
        .map(
          (_IndexedLandmark entry) => GooglePlacePrediction(
            placeId: entry.item.landmark.landmarkId,
            mainText: entry.item.landmark.nameAr,
            secondaryText: LandmarkCategoryUiHelper.labelAr(
              entry.item.landmark.category,
            ),
            fullText: entry.item.landmark.nameAr,
            types: const <String>['bus_station'],
            preResolvedLocation: entry.item.landmark.latLng,
          ),
        );
    return (maxItems != null ? mapped.take(maxItems) : mapped)
        .toList(growable: false);
  }

  /// Resolves a selected prediction into exact coordinates inside Greater Sana'a.
  Future<LatLng?> resolvePredictionLocation(
    GooglePlacePrediction prediction,
  ) async {
    if (prediction.preResolvedLocation != null) {
      return GooglePlacesService.isWithinGreaterSanaa(
        prediction.preResolvedLocation!,
      )
          ? prediction.preResolvedLocation
          : null;
    }
    final GooglePlaceDetails? details =
        await _placesService.resolvePlaceDetails(prediction.placeId);
    return details?.location;
  }

  /// Resolves directly-typed text via Google Places Text Search (Greater Sana'a)
  /// with fallback to normalized local Sana'a landmarks when offline.
  Future<({LatLng location, String label})?> resolveTypedQueryInSanaa(
    String rawText,
  ) async {
    final String effective = ArabicNormalizer.effectiveQuery(rawText);
    if (effective.isEmpty) return null;

    final GooglePlaceDetails? remote =
        await _placesService.searchFirstPlaceInSanaa(rawText.trim());
    if (remote != null) {
      return (
        location: remote.location,
        label: remote.name.isNotEmpty ? remote.name : rawText.trim(),
      );
    }

    final LandmarkModel? local = resolveTypedMatch(rawText);
    if (local != null &&
        GooglePlacesService.isWithinGreaterSanaa(local.latLng)) {
      return (location: local.latLng, label: local.nameAr);
    }
    return null;
  }

  /// Attempts to resolve typed text to a cached local [LandmarkModel],
  /// ignoring built-in location placeholder labels.
  LandmarkModel? resolveTypedMatch(String rawText) {
    final String effective = ArabicNormalizer.effectiveQuery(rawText);
    if (effective.isEmpty) return null;

    for (final _IndexedLandmark entry in _indexed) {
      if (entry.nameArNorm.contains(effective) ||
          entry.nameEnNorm.contains(effective)) {
        return entry.item.landmark;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _debounceTimer?.cancel();
    super.dispose();
  }
}
