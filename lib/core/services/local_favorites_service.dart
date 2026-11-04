import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service managing Guest User favorite bus lines strictly in local device storage
/// (`SharedPreferences`) per Section 11 of Mwasalati Firestore Architecture v1.1.
///
/// Zero Firestore reads or writes are performed for user favorites.
class LocalFavoritesService extends ChangeNotifier {
  LocalFavoritesService._internal();

  static final LocalFavoritesService instance =
      LocalFavoritesService._internal();

  static const String _prefsKey = 'mwasalati_favorite_bus_lines';

  final Set<String> _favoriteIds = <String>{};
  bool _initialized = false;

  /// Unmodifiable view of currently saved favorite bus line IDs / codes.
  Set<String> get favorites => Set<String>.unmodifiable(_favoriteIds);

  /// Whether the service has loaded initial state from [SharedPreferences].
  bool get isInitialized => _initialized;

  /// Loads favorite bus line IDs from [SharedPreferences].
  Future<void> init({bool forceReload = false}) async {
    if (_initialized && !forceReload) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String> stored =
          prefs.getStringList(_prefsKey) ?? const <String>[];
      _favoriteIds
        ..clear()
        ..addAll(stored);
      _initialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading local favorites: $e');
      _initialized = true;
    }
  }

  /// Checks whether a bus line (by [lineId] or [lineCode]) is marked as favorite.
  bool isFavorite(String lineId, {String? lineCode}) {
    if (_favoriteIds.contains(lineId)) return true;
    if (lineCode != null && _favoriteIds.contains(lineCode)) return true;
    return false;
  }

  /// Toggles favorite status for [lineId] (and cleans up legacy [lineCode] if removing)
  /// and persists the updated set to [SharedPreferences].
  ///
  /// Returns `true` if the line is now a favorite, or `false` if removed.
  Future<bool> toggleFavorite(String lineId, {String? lineCode}) async {
    if (!_initialized) {
      await init();
    }

    final bool currentlyFav = isFavorite(lineId, lineCode: lineCode);
    if (currentlyFav) {
      _favoriteIds.remove(lineId);
      if (lineCode != null) {
        _favoriteIds.remove(lineCode);
      }
    } else {
      _favoriteIds.add(lineId);
    }

    await _persist();
    notifyListeners();
    return !currentlyFav;
  }

  /// Explicitly adds [lineId] to local favorites.
  Future<void> addFavorite(String lineId) async {
    if (!_initialized) {
      await init();
    }
    if (_favoriteIds.add(lineId)) {
      await _persist();
      notifyListeners();
    }
  }

  /// Explicitly removes [lineId] (and optional [lineCode]) from local favorites.
  Future<void> removeFavorite(String lineId, {String? lineCode}) async {
    if (!_initialized) {
      await init();
    }
    final bool removedId = _favoriteIds.remove(lineId);
    final bool removedCode =
        lineCode != null ? _favoriteIds.remove(lineCode) : false;
    if (removedId || removedCode) {
      await _persist();
      notifyListeners();
    }
  }

  /// Clears all saved favorites from memory and [SharedPreferences].
  Future<void> clearFavorites() async {
    _favoriteIds.clear();
    _initialized = true;
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, _favoriteIds.toList());
    } catch (e) {
      debugPrint('Error persisting local favorites: $e');
    }
  }
}
