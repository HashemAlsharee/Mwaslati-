import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import '../utils/arabic_normalizer.dart';
import '../utils/geo_math.dart';
import 'maps_service.dart';

typedef NativeGeocoderCallback = Future<List<GooglePlacePrediction>> Function(
  String query,
);

/// Represents an autocomplete place prediction returned by Google Places API,
/// Android Geocoder, Photon OSM search, or local Greater Sana'a transit stops.
class GooglePlacePrediction {
  final String placeId;
  final String mainText;
  final String secondaryText;
  final String fullText;
  final List<String> types;
  final LatLng? preResolvedLocation;

  const GooglePlacePrediction({
    required this.placeId,
    required this.mainText,
    this.secondaryText = '',
    this.fullText = '',
    this.types = const <String>[],
    this.preResolvedLocation,
  });
}

/// Resolved place metadata + exact coordinates from Google Places Details / Text Search.
class GooglePlaceDetails {
  final String placeId;
  final String name;
  final String formattedAddress;
  final LatLng location;

  const GooglePlaceDetails({
    required this.placeId,
    required this.name,
    this.formattedAddress = '',
    required this.location,
  });
}

/// Multi-tier place search client restricted strictly to Greater Sana'a & its
/// suburbs (`أمانة العاصمة صنعاء وضواحيها`).
///
/// Tier 1: Google Places API (New) & Classic Places Web Service (when Billing is enabled).
/// Tier 2 (Zero-Billing): Concurrent Android Play Services Geocoder + Photon OSM
/// bounding-box search (`https://photon.komoot.io/api/`).
class GooglePlacesService {
  static const double sanaaSouthLat = 15.2000;
  static const double sanaaWestLng = 44.0800;
  static const double sanaaNorthLat = 15.5200;
  static const double sanaaEastLng = 44.3200;

  static const double sanaaCenterLat = 15.3694;
  static const double sanaaCenterLng = 44.1910;
  static const int sanaaRadiusMeters = 20000;

  static const Duration _timeout = Duration(seconds: 6);
  static const MethodChannel _geocoderChannel =
      MethodChannel('com.hashem.yemenbus/geocoder');

  final http.Client _httpClient;
  final String Function() _apiKeyProvider;
  final NativeGeocoderCallback _nativeGeocoder;
  final Random _random = Random();
  String? _sessionToken;
  bool _googlePlacesDenied = false;

  GooglePlacesService({
    http.Client? httpClient,
    String Function()? apiKeyProvider,
    NativeGeocoderCallback? nativeGeocoder,
  })  : _httpClient = httpClient ?? http.Client(),
        _apiKeyProvider = apiKeyProvider ?? (() => MapsService.apiKey),
        _nativeGeocoder = nativeGeocoder ?? _defaultAndroidGeocoder;

  /// Strict coordinate validation ensuring resolved places fall inside
  /// Greater Sana'a & its suburbs.
  static bool isWithinGreaterSanaa(LatLng point) {
    return point.latitude >= 15.1800 &&
        point.latitude <= 15.5400 &&
        point.longitude >= 44.0500 &&
        point.longitude <= 44.3500;
  }

  /// Maps Google Place / OSM `types` to clean Material outline icons.
  static IconData iconForTypes(List<String> types) {
    for (final String type in types) {
      switch (type) {
        case 'hospital':
        case 'health':
        case 'doctor':
        case 'pharmacy':
        case 'medical_lab':
          return Icons.local_hospital_outlined;
        case 'university':
        case 'school':
        case 'secondary_school':
        case 'primary_school':
          return Icons.school_outlined;
        case 'mosque':
        case 'place_of_worship':
          return Icons.mosque_outlined;
        case 'restaurant':
        case 'cafe':
        case 'food':
        case 'bakery':
          return Icons.restaurant_outlined;
        case 'shopping_mall':
        case 'supermarket':
        case 'store':
        case 'department_store':
          return Icons.storefront_outlined;
        case 'park':
        case 'tourist_attraction':
          return Icons.park_outlined;
        case 'bus_station':
        case 'transit_station':
          return Icons.directions_bus_outlined;
        case 'route':
        case 'street_address':
        case 'neighborhood':
        case 'sublocality':
        case 'sublocality_level_1':
          return Icons.signpost_outlined;
      }
    }
    return Icons.place_outlined;
  }

  static Future<List<GooglePlacePrediction>> _defaultAndroidGeocoder(
    String query,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('Native Android Geocoder unavailable');
    }

    final List<dynamic>? rawList = await _geocoderChannel
        .invokeListMethod<dynamic>('searchInBounds', <String, dynamic>{
          'query': query,
          'maxResults': 6,
          'southLat': sanaaSouthLat,
          'westLng': sanaaWestLng,
          'northLat': sanaaNorthLat,
          'eastLng': sanaaEastLng,
        })
        .timeout(const Duration(seconds: 4));

    if (rawList == null || rawList.isEmpty) {
      return const <GooglePlacePrediction>[];
    }

    final List<GooglePlacePrediction> parsed = <GooglePlacePrediction>[];
    for (final dynamic item in rawList) {
      if (item is! Map) continue;
      final String name = (item['name'] as String? ?? '').trim();
      final String secondary = (item['secondary'] as String? ?? '').trim();
      final num? lat = item['lat'] as num?;
      final num? lng = item['lng'] as num?;
      if (name.isEmpty || lat == null || lng == null) continue;

      final LatLng point = LatLng(lat.toDouble(), lng.toDouble());
      if (!isWithinGreaterSanaa(point)) continue;

      parsed.add(
        GooglePlacePrediction(
          placeId:
              'geo_${point.latitude.toStringAsFixed(5)}_${point.longitude.toStringAsFixed(5)}',
          mainText: name,
          secondaryText: secondary,
          fullText: secondary.isNotEmpty ? '$name، $secondary' : name,
          types: const <String>['point_of_interest'],
          preResolvedLocation: point,
        ),
      );
    }
    return parsed;
  }

  String _ensureSessionToken() {
    return _sessionToken ??= _generateSessionToken();
  }

  String _generateSessionToken() {
    String hex(int len) => List<String>.generate(
          len,
          (_) => _random.nextInt(16).toRadixString(16),
        ).join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-a${hex(3)}-${hex(12)}';
  }

  /// Queries autocomplete places restricted strictly to Greater Sana'a.
  ///
  /// Uses Google Places API when available & billed, and automatically fails over
  /// to Android Geocoder + Photon OSM search when Places API rejects billing/auth.
  /// Throws only when all available online/native search providers fail.
  Future<List<GooglePlacePrediction>> autocompleteInSanaa(String query) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const <GooglePlacePrediction>[];
    }

    final String key = _apiKeyProvider().trim();
    if (key.isNotEmpty && !_googlePlacesDenied) {
      final String token = _ensureSessionToken();
      bool v1Denied = false;

      // 1a. Places API (New) Autocomplete
      try {
        final http.Response response = await _httpClient
            .post(
              Uri.parse('https://places.googleapis.com/v1/places:autocomplete'),
              headers: <String, String>{
                'Content-Type': 'application/json',
                'X-Goog-Api-Key': key,
                'X-Goog-FieldMask':
                    'suggestions.placePrediction.placeId,suggestions.placePrediction.text,suggestions.placePrediction.structuredFormat,suggestions.placePrediction.types',
              },
              body: jsonEncode(<String, dynamic>{
                'input': trimmed,
                'languageCode': 'ar',
                'includedRegionCodes': <String>['ye'],
                'sessionToken': token,
                'locationRestriction': <String, dynamic>{
                  'rectangle': <String, dynamic>{
                    'low': <String, double>{
                      'latitude': sanaaSouthLat,
                      'longitude': sanaaWestLng,
                    },
                    'high': <String, double>{
                      'latitude': sanaaNorthLat,
                      'longitude': sanaaEastLng,
                    },
                  },
                },
              }),
            )
            .timeout(_timeout);

        if (response.statusCode == 200) {
          return _parseNewAutocompleteResponse(
            utf8.decode(response.bodyBytes),
          );
        }
        v1Denied = response.statusCode == 401 || response.statusCode == 403;
      } catch (_) {}

      // 1b. Classic Google Places Autocomplete Web Service
      try {
        final Uri classicUri = Uri.https(
          'maps.googleapis.com',
          '/maps/api/place/autocomplete/json',
          <String, String>{
            'input': trimmed,
            'language': 'ar',
            'components': 'country:ye',
            'location': '$sanaaCenterLat,$sanaaCenterLng',
            'radius': '$sanaaRadiusMeters',
            'strictbounds': 'true',
            'sessiontoken': token,
            'key': key,
          },
        );
        final http.Response response =
            await _httpClient.get(classicUri).timeout(_timeout);
        if (response.statusCode == 200) {
          final Map<String, dynamic> data =
              jsonDecode(utf8.decode(response.bodyBytes))
                  as Map<String, dynamic>;
          final String status = data['status'] as String? ?? '';
          if (status == 'OK') {
            return _parseClassicAutocompleteResponse(data);
          }
          if (status == 'ZERO_RESULTS') {
            return const <GooglePlacePrediction>[];
          }
          final bool classicDenied = status == 'REQUEST_DENIED' ||
              status == 'OVER_DAILY_LIMIT' ||
              status == 'OVER_QUERY_LIMIT';
          if (classicDenied && v1Denied) {
            _googlePlacesDenied = true;
          }
        } else if ((response.statusCode == 401 || response.statusCode == 403) &&
            v1Denied) {
          _googlePlacesDenied = true;
        }
      } catch (_) {}
    }

    // 2. Zero-billing live search (Android Play Services Geocoder + Photon OSM)
    return _searchZeroBillingSanaa(trimmed);
  }

  Future<List<GooglePlacePrediction>> _searchZeroBillingSanaa(
    String query,
  ) async {
    Object? lastError;
    bool nativeSucceeded = false;
    bool photonSucceeded = false;

    final Future<List<GooglePlacePrediction>> nativeFuture =
        _nativeGeocoder(query).then((List<GooglePlacePrediction> res) {
      nativeSucceeded = true;
      return res;
    }).catchError((Object e) {
      lastError = e;
      return const <GooglePlacePrediction>[];
    });

    final Future<List<GooglePlacePrediction>> photonFuture =
        _queryPhotonSanaa(query).then((List<GooglePlacePrediction> res) {
      photonSucceeded = true;
      return res;
    }).catchError((Object e) {
      lastError = e;
      return const <GooglePlacePrediction>[];
    });

    final List<List<GooglePlacePrediction>> batches =
        await Future.wait(<Future<List<GooglePlacePrediction>>>[
      nativeFuture,
      photonFuture,
    ]);

    if (!nativeSucceeded && !photonSucceeded && lastError != null) {
      throw lastError!;
    }

    return _mergeAndDeduplicate(batches[0], batches[1]);
  }

  Future<List<GooglePlacePrediction>> _queryPhotonSanaa(String query) async {
    final Uri uri = Uri.https(
      'photon.komoot.io',
      '/api/',
      <String, String>{
        'q': query,
        'lat': '$sanaaCenterLat',
        'lon': '$sanaaCenterLng',
        'limit': '8',
        'bbox': '$sanaaWestLng,$sanaaSouthLat,$sanaaEastLng,$sanaaNorthLat',
      },
    );

    final http.Response response = await _httpClient.get(
      uri,
      headers: const <String, String>{
        'Accept-Language': 'ar',
        'User-Agent': 'MwasalatiApp/1.0',
      },
    ).timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception('Photon HTTP ${response.statusCode}');
    }

    final Map<String, dynamic> data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final List<dynamic>? features = data['features'] as List<dynamic>?;
    if (features == null || features.isEmpty) {
      return const <GooglePlacePrediction>[];
    }

    final List<GooglePlacePrediction> results = <GooglePlacePrediction>[];
    for (int i = 0; i < features.length; i++) {
      final dynamic f = features[i];
      if (f is! Map<String, dynamic>) continue;

      final Map<String, dynamic>? geom =
          f['geometry'] as Map<String, dynamic>?;
      final List<dynamic>? coords = geom?['coordinates'] as List<dynamic>?;
      if (coords == null || coords.length < 2) continue;

      final double lng = (coords[0] as num).toDouble();
      final double lat = (coords[1] as num).toDouble();
      final LatLng point = LatLng(lat, lng);
      if (!isWithinGreaterSanaa(point)) continue;

      final Map<String, dynamic>? props =
          f['properties'] as Map<String, dynamic>?;
      if (props == null) continue;

      final String rawName = (props['name'] as String? ?? '').trim();
      final String street = (props['street'] as String? ?? '').trim();
      final String district = (props['district'] as String? ?? '').trim();
      final String locality = (props['locality'] as String? ?? '').trim();
      final String city = (props['city'] as String? ?? '').trim();

      final String mainText = rawName.isNotEmpty
          ? rawName
          : (street.isNotEmpty ? street : district);
      if (mainText.isEmpty) continue;

      final List<String> subParts = <String>[
        if (street.isNotEmpty && street != mainText) street,
        if (district.isNotEmpty && district != mainText && district != street)
          district
        else if (locality.isNotEmpty &&
            locality != mainText &&
            locality != street)
          locality,
        if (city.isNotEmpty && city != mainText)
          city
        else
          'صنعاء',
      ];
      final String secondaryText = subParts.join('، ');

      final String osmType = (props['osm_type'] as String? ?? 'N').trim();
      final String osmId = '${props['osm_id'] ?? i}';

      results.add(
        GooglePlacePrediction(
          placeId: 'photon_${osmType}_$osmId',
          mainText: mainText,
          secondaryText: secondaryText,
          fullText:
              secondaryText.isNotEmpty ? '$mainText، $secondaryText' : mainText,
          types: _mapOsmTagsToTypes(
            osmKey: props['osm_key'] as String? ?? '',
            osmValue: props['osm_value'] as String? ?? '',
          ),
          preResolvedLocation: point,
        ),
      );
    }
    return results;
  }

  static List<String> _mapOsmTagsToTypes({
    required String osmKey,
    required String osmValue,
  }) {
    final String v = osmValue.toLowerCase();
    final String k = osmKey.toLowerCase();

    if (v == 'hospital' ||
        v == 'clinic' ||
        v == 'doctors' ||
        v == 'pharmacy') {
      return const <String>['hospital'];
    }
    if (v == 'university' || v == 'college' || v == 'school') {
      return const <String>['university'];
    }
    if (v == 'place_of_worship' || v == 'mosque') {
      return const <String>['mosque'];
    }
    if (v == 'restaurant' ||
        v == 'cafe' ||
        v == 'fast_food' ||
        v == 'bakery') {
      return const <String>['restaurant'];
    }
    if (v == 'mall' || v == 'supermarket' || k == 'shop') {
      return const <String>['store'];
    }
    if (v == 'park' || v == 'garden') {
      return const <String>['park'];
    }
    if (v == 'bus_station' || v == 'bus_stop') {
      return const <String>['bus_station'];
    }
    if (k == 'highway') {
      return const <String>['route'];
    }
    if (k == 'place') {
      return const <String>['sublocality'];
    }
    return const <String>['point_of_interest'];
  }

  static List<GooglePlacePrediction> _mergeAndDeduplicate(
    List<GooglePlacePrediction> primary,
    List<GooglePlacePrediction> secondary,
  ) {
    final List<GooglePlacePrediction> merged = <GooglePlacePrediction>[];
    for (final GooglePlacePrediction candidate in <GooglePlacePrediction>[
      ...primary,
      ...secondary,
    ]) {
      final String normName = ArabicNormalizer.normalize(candidate.mainText);
      final LatLng? pos = candidate.preResolvedLocation;

      final bool duplicate = merged.any((GooglePlacePrediction existing) {
        if (ArabicNormalizer.normalize(existing.mainText) != normName) {
          return false;
        }
        final LatLng? existingPos = existing.preResolvedLocation;
        if (pos == null || existingPos == null) return true;
        return GeoMath.haversineMeters(
              pos.latitude,
              pos.longitude,
              existingPos.latitude,
              existingPos.longitude,
            ) <=
            120.0;
      });
      if (!duplicate) {
        merged.add(candidate);
      }
    }
    return merged;
  }

  /// Resolves a prediction's [placeId] to coordinates and clears the active
  /// session token. Returns `null` if the coordinates fall outside Greater Sana'a.
  Future<GooglePlaceDetails?> resolvePlaceDetails(String placeId) async {
    final String trimmedId = placeId.trim();
    if (trimmedId.isEmpty) return null;

    final String key = _apiKeyProvider().trim();
    if (key.isEmpty || _googlePlacesDenied) return null;

    final String? token = _sessionToken;
    _sessionToken = null;

    // 1. Places API (New) Place Details
    try {
      final Uri newUri = Uri.https(
        'places.googleapis.com',
        '/v1/places/$trimmedId',
        <String, String>{
          'languageCode': 'ar',
          if (token != null) 'sessionToken': token,
        },
      );
      final http.Response response = await _httpClient.get(
        newUri,
        headers: <String, String>{
          'X-Goog-Api-Key': key,
          'X-Goog-FieldMask': 'id,displayName,formattedAddress,location',
        },
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final String decoded = utf8.decode(response.bodyBytes);
        final GooglePlaceDetails? parsed =
            _parseNewPlaceDetails(decoded, fallbackId: trimmedId);
        if (parsed != null) return parsed;
        final Map<String, dynamic> raw =
            jsonDecode(decoded) as Map<String, dynamic>;
        if (raw['location'] != null) {
          return null;
        }
      }
    } catch (_) {}

    // 2. Classic Place Details fallback
    try {
      final Uri classicUri = Uri.https(
        'maps.googleapis.com',
        '/maps/api/place/details/json',
        <String, String>{
          'place_id': trimmedId,
          'fields': 'place_id,name,formatted_address,geometry/location',
          'language': 'ar',
          if (token != null) 'sessiontoken': token,
          'key': key,
        },
      );
      final http.Response response =
          await _httpClient.get(classicUri).timeout(_timeout);
      if (response.statusCode == 200) {
        return _parseClassicPlaceDetails(
          utf8.decode(response.bodyBytes),
          fallbackId: trimmedId,
        );
      }
    } catch (_) {}

    return null;
  }

  /// Resolves a directly-typed freeform query into the first matching place inside
  /// Greater Sana'a using Text Search (New) with Autocomplete+Details / zero-billing fallback.
  Future<GooglePlaceDetails?> searchFirstPlaceInSanaa(String query) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) return null;

    final String key = _apiKeyProvider().trim();
    if (key.isNotEmpty && !_googlePlacesDenied) {
      try {
        final http.Response response = await _httpClient
            .post(
              Uri.parse('https://places.googleapis.com/v1/places:searchText'),
              headers: <String, String>{
                'Content-Type': 'application/json',
                'X-Goog-Api-Key': key,
                'X-Goog-FieldMask':
                    'places.id,places.displayName,places.formattedAddress,places.location',
              },
              body: jsonEncode(<String, dynamic>{
                'textQuery': trimmed,
                'languageCode': 'ar',
                'regionCode': 'ye',
                'maxResultCount': 3,
                'locationRestriction': <String, dynamic>{
                  'rectangle': <String, dynamic>{
                    'low': <String, double>{
                      'latitude': sanaaSouthLat,
                      'longitude': sanaaWestLng,
                    },
                    'high': <String, double>{
                      'latitude': sanaaNorthLat,
                      'longitude': sanaaEastLng,
                    },
                  },
                },
              }),
            )
            .timeout(_timeout);

        if (response.statusCode == 200) {
          final Map<String, dynamic> data =
              jsonDecode(utf8.decode(response.bodyBytes))
                  as Map<String, dynamic>;
          final List<dynamic>? places = data['places'] as List<dynamic>?;
          if (places != null) {
            for (final dynamic item in places) {
              if (item is Map<String, dynamic>) {
                final GooglePlaceDetails? details =
                    _extractNewPlaceDetails(item);
                if (details != null) return details;
              }
            }
          }
          return null;
        }
      } catch (_) {}
    }

    // 2. Fallback: Autocomplete -> preResolved or Place Details
    try {
      final List<GooglePlacePrediction> predictions =
          await autocompleteInSanaa(trimmed);
      for (final GooglePlacePrediction p in predictions.take(3)) {
        if (p.preResolvedLocation != null &&
            isWithinGreaterSanaa(p.preResolvedLocation!)) {
          return GooglePlaceDetails(
            placeId: p.placeId,
            name: p.mainText,
            formattedAddress: p.secondaryText,
            location: p.preResolvedLocation!,
          );
        }
        final GooglePlaceDetails? details =
            await resolvePlaceDetails(p.placeId);
        if (details != null) return details;
      }
    } catch (_) {}

    return null;
  }

  List<GooglePlacePrediction> _parseNewAutocompleteResponse(String body) {
    final Map<String, dynamic> data =
        jsonDecode(body) as Map<String, dynamic>;
    final List<dynamic>? suggestions = data['suggestions'] as List<dynamic>?;
    if (suggestions == null || suggestions.isEmpty) {
      return const <GooglePlacePrediction>[];
    }

    final List<GooglePlacePrediction> results = <GooglePlacePrediction>[];
    for (final dynamic s in suggestions) {
      if (s is! Map<String, dynamic>) continue;
      final Map<String, dynamic>? pred =
          s['placePrediction'] as Map<String, dynamic>?;
      if (pred == null) continue;

      final String placeId = pred['placeId'] as String? ?? '';
      if (placeId.isEmpty) continue;

      final Map<String, dynamic>? fullTextMap =
          pred['text'] as Map<String, dynamic>?;
      final String fullText = fullTextMap?['text'] as String? ?? '';

      final Map<String, dynamic>? structured =
          pred['structuredFormat'] as Map<String, dynamic>?;
      final String mainText =
          (structured?['mainText'] as Map<String, dynamic>?)?['text']
                  as String? ??
              fullText;
      final String secondaryText =
          (structured?['secondaryText'] as Map<String, dynamic>?)?['text']
                  as String? ??
              '';

      final List<String> types = (pred['types'] as List<dynamic>?)
              ?.whereType<String>()
              .toList() ??
          const <String>[];

      if (mainText.isEmpty) continue;
      results.add(
        GooglePlacePrediction(
          placeId: placeId,
          mainText: mainText,
          secondaryText: secondaryText,
          fullText: fullText.isNotEmpty ? fullText : mainText,
          types: types,
        ),
      );
    }
    return results;
  }

  List<GooglePlacePrediction> _parseClassicAutocompleteResponse(
    Map<String, dynamic> data,
  ) {
    final List<dynamic>? predictions = data['predictions'] as List<dynamic>?;
    if (predictions == null || predictions.isEmpty) {
      return const <GooglePlacePrediction>[];
    }

    final List<GooglePlacePrediction> results = <GooglePlacePrediction>[];
    for (final dynamic p in predictions) {
      if (p is! Map<String, dynamic>) continue;
      final String placeId = p['place_id'] as String? ?? '';
      if (placeId.isEmpty) continue;

      final String fullText = p['description'] as String? ?? '';
      final Map<String, dynamic>? structured =
          p['structured_formatting'] as Map<String, dynamic>?;
      final String mainText =
          structured?['main_text'] as String? ?? fullText;
      final String secondaryText =
          structured?['secondary_text'] as String? ?? '';
      final List<String> types =
          (p['types'] as List<dynamic>?)?.whereType<String>().toList() ??
              const <String>[];

      if (mainText.isEmpty) continue;
      results.add(
        GooglePlacePrediction(
          placeId: placeId,
          mainText: mainText,
          secondaryText: secondaryText,
          fullText: fullText.isNotEmpty ? fullText : mainText,
          types: types,
        ),
      );
    }
    return results;
  }

  GooglePlaceDetails? _parseNewPlaceDetails(
    String body, {
    String fallbackId = '',
  }) {
    final Map<String, dynamic> data =
        jsonDecode(body) as Map<String, dynamic>;
    return _extractNewPlaceDetails(data, fallbackId: fallbackId);
  }

  GooglePlaceDetails? _extractNewPlaceDetails(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final Map<String, dynamic>? loc =
        data['location'] as Map<String, dynamic>?;
    if (loc == null) return null;

    final num? lat = loc['latitude'] as num?;
    final num? lng = loc['longitude'] as num?;
    if (lat == null || lng == null) return null;

    final LatLng point = LatLng(lat.toDouble(), lng.toDouble());
    if (!isWithinGreaterSanaa(point)) {
      return null;
    }

    final String id = data['id'] as String? ?? fallbackId;
    final String name =
        (data['displayName'] as Map<String, dynamic>?)?['text'] as String? ??
            '';
    final String formattedAddress = data['formattedAddress'] as String? ?? '';

    return GooglePlaceDetails(
      placeId: id,
      name: name.isNotEmpty ? name : formattedAddress,
      formattedAddress: formattedAddress,
      location: point,
    );
  }

  GooglePlaceDetails? _parseClassicPlaceDetails(
    String body, {
    String fallbackId = '',
  }) {
    final Map<String, dynamic> data =
        jsonDecode(body) as Map<String, dynamic>;
    if ((data['status'] as String? ?? '') != 'OK') return null;

    final Map<String, dynamic>? result =
        data['result'] as Map<String, dynamic>?;
    if (result == null) return null;

    final Map<String, dynamic>? geometry =
        result['geometry'] as Map<String, dynamic>?;
    final Map<String, dynamic>? loc =
        geometry?['location'] as Map<String, dynamic>?;
    if (loc == null) return null;

    final num? lat = loc['lat'] as num?;
    final num? lng = loc['lng'] as num?;
    if (lat == null || lng == null) return null;

    final LatLng point = LatLng(lat.toDouble(), lng.toDouble());
    if (!isWithinGreaterSanaa(point)) {
      return null;
    }

    final String id = result['place_id'] as String? ?? fallbackId;
    final String name = result['name'] as String? ?? '';
    final String formattedAddress =
        result['formatted_address'] as String? ?? '';

    return GooglePlaceDetails(
      placeId: id,
      name: name.isNotEmpty ? name : formattedAddress,
      formattedAddress: formattedAddress,
      location: point,
    );
  }
}
