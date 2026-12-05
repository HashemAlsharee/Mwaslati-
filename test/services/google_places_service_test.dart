import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:busui/core/services/google_places_service.dart';

class _CapturedRequest {
  final String method;
  final Uri url;
  final Map<String, String> headers;
  final String body;

  const _CapturedRequest({
    required this.method,
    required this.url,
    required this.headers,
    required this.body,
  });
}

class _MockHttpClient extends http.BaseClient {
  final Future<http.Response> Function(_CapturedRequest req) handler;
  final List<_CapturedRequest> captured = <_CapturedRequest>[];

  _MockHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final String bodyText = request is http.Request ? request.body : '';
    final _CapturedRequest cap = _CapturedRequest(
      method: request.method,
      url: request.url,
      headers: Map<String, String>.from(request.headers),
      body: bodyText,
    );
    captured.add(cap);
    final http.Response resp = await handler(cap);
    return http.StreamedResponse(
      Stream<List<int>>.value(resp.bodyBytes),
      resp.statusCode,
      headers: resp.headers,
    );
  }
}

http.Response _utf8JsonResponse(Map<String, dynamic> data, {int status = 200}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(data)),
    status,
    headers: const <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

void main() {
  group('GooglePlacesService (Greater Sana\'a)', () {
    test(
        'autocompleteInSanaa sends Greater Sanaa rectangle, language ar, YE region, and parses predictions',
        () async {
      final _MockHttpClient client = _MockHttpClient((_CapturedRequest req) async {
        expect(req.url.host, equals('places.googleapis.com'));
        expect(req.url.path, equals('/v1/places:autocomplete'));
        expect(req.headers['X-Goog-Api-Key'], equals('test_key'));

        final Map<String, dynamic> body =
            jsonDecode(req.body) as Map<String, dynamic>;
        expect(body['input'], equals('مستشفى الكويت'));
        expect(body['languageCode'], equals('ar'));
        expect(body['includedRegionCodes'], equals(<String>['ye']));

        final Map<String, dynamic> rect =
            (body['locationRestriction'] as Map<String, dynamic>)['rectangle']
                as Map<String, dynamic>;
        expect(rect['low'], equals(<String, double>{'latitude': 15.2, 'longitude': 44.08}));
        expect(rect['high'], equals(<String, double>{'latitude': 15.52, 'longitude': 44.32}));

        return _utf8JsonResponse(<String, dynamic>{
          'suggestions': <Map<String, dynamic>>[
            <String, dynamic>{
              'placePrediction': <String, dynamic>{
                'placeId': 'place_kuwait',
                'text': <String, dynamic>{
                  'text': 'مستشفى الكويت الجامعي، صنعاء',
                },
                'structuredFormat': <String, dynamic>{
                  'mainText': <String, dynamic>{'text': 'مستشفى الكويت الجامعي'},
                  'secondaryText': <String, dynamic>{'text': 'الزبيري، صنعاء'},
                },
                'types': <String>['hospital', 'point_of_interest'],
              },
            },
          ],
        });
      });

      final GooglePlacesService service = GooglePlacesService(
        httpClient: client,
        apiKeyProvider: () => 'test_key',
      );

      final List<GooglePlacePrediction> results =
          await service.autocompleteInSanaa('مستشفى الكويت');

      expect(results, hasLength(1));
      expect(results.first.placeId, equals('place_kuwait'));
      expect(results.first.mainText, equals('مستشفى الكويت الجامعي'));
      expect(results.first.secondaryText, equals('الزبيري، صنعاء'));
      expect(results.first.types, contains('hospital'));
    });

    test(
        'falls back to Classic Places Autocomplete & Details with strictbounds=true when v1 returns 403',
        () async {
      final _MockHttpClient client = _MockHttpClient((_CapturedRequest req) async {
        if (req.url.host == 'places.googleapis.com') {
          return _utf8JsonResponse(<String, dynamic>{'error': 'disabled'}, status: 403);
        }
        if (req.url.path.endsWith('/autocomplete/json')) {
          expect(req.url.queryParameters['strictbounds'], equals('true'));
          expect(req.url.queryParameters['components'], equals('country:ye'));
          expect(req.url.queryParameters['language'], equals('ar'));
          return _utf8JsonResponse(<String, dynamic>{
            'status': 'OK',
            'predictions': <Map<String, dynamic>>[
              <String, dynamic>{
                'place_id': 'classic_1',
                'description': 'السبعين، صنعاء',
                'structured_formatting': <String, dynamic>{
                  'main_text': 'حديقة السبعين',
                  'secondary_text': 'شارع السبعين، صنعاء',
                },
                'types': <String>['park'],
              },
            ],
          });
        }
        if (req.url.path.endsWith('/details/json')) {
          expect(req.url.queryParameters['place_id'], equals('classic_1'));
          return _utf8JsonResponse(<String, dynamic>{
            'status': 'OK',
            'result': <String, dynamic>{
              'place_id': 'classic_1',
              'name': 'حديقة السبعين',
              'formatted_address': 'شارع السبعين، صنعاء',
              'geometry': <String, dynamic>{
                'location': <String, double>{'lat': 15.3240, 'lng': 44.1980},
              },
            },
          });
        }
        return _utf8JsonResponse(<String, dynamic>{}, status: 404);
      });

      final GooglePlacesService service = GooglePlacesService(
        httpClient: client,
        apiKeyProvider: () => 'test_key',
      );

      final List<GooglePlacePrediction> preds =
          await service.autocompleteInSanaa('السبعين');
      expect(preds, hasLength(1));
      expect(preds.first.mainText, equals('حديقة السبعين'));

      final GooglePlaceDetails? details =
          await service.resolvePlaceDetails(preds.first.placeId);
      expect(details, isNotNull);
      expect(details!.location, equals(const LatLng(15.3240, 44.1980)));
    });

    test(
        'resolvePlaceDetails accepts Greater Sanaa coords, clears sessionToken, and rejects out-of-Sanaa coords',
        () async {
      String? token1;
      String? token2;

      final _MockHttpClient client = _MockHttpClient((_CapturedRequest req) async {
        if (req.url.path == '/v1/places:autocomplete') {
          final Map<String, dynamic> body =
              jsonDecode(req.body) as Map<String, dynamic>;
          if (token1 == null) {
            token1 = body['sessionToken'] as String?;
          } else {
            token2 = body['sessionToken'] as String?;
          }
          return _utf8JsonResponse(<String, dynamic>{
            'suggestions': <Map<String, dynamic>>[
              <String, dynamic>{
                'placePrediction': <String, dynamic>{
                  'placeId': 'p_sanaa',
                  'text': <String, dynamic>{'text': 'باب اليمن'},
                },
              },
            ],
          });
        }
        if (req.url.path == '/v1/places/p_sanaa') {
          expect(req.url.queryParameters['sessionToken'], equals(token1));
          return _utf8JsonResponse(<String, dynamic>{
            'id': 'p_sanaa',
            'displayName': <String, dynamic>{'text': 'باب اليمن'},
            'formattedAddress': 'صنعاء القديمة',
            'location': <String, double>{
              'latitude': 15.3545,
              'longitude': 44.1985,
            },
          });
        }
        if (req.url.path == '/v1/places/p_aden') {
          return _utf8JsonResponse(<String, dynamic>{
            'id': 'p_aden',
            'displayName': <String, dynamic>{'text': 'كريتر عدن'},
            'formattedAddress': 'عدن، اليمن',
            'location': <String, double>{
              'latitude': 12.7855,
              'longitude': 45.0187,
            },
          });
        }
        return _utf8JsonResponse(<String, dynamic>{}, status: 404);
      });

      final GooglePlacesService service = GooglePlacesService(
        httpClient: client,
        apiKeyProvider: () => 'test_key',
      );

      await service.autocompleteInSanaa('باب اليمن');
      expect(token1, isNotNull);

      final GooglePlaceDetails? valid =
          await service.resolvePlaceDetails('p_sanaa');
      expect(valid, isNotNull);
      expect(valid!.location, equals(const LatLng(15.3545, 44.1985)));

      // Next autocomplete generates a fresh session token after resolution.
      await service.autocompleteInSanaa('التحرير');
      expect(token2, isNotNull);
      expect(token2, isNot(equals(token1)));

      // Out-of-bounds Aden coordinate must be rejected.
      final GooglePlaceDetails? outOfBounds =
          await service.resolvePlaceDetails('p_aden');
      expect(outOfBounds, isNull);
    });

    test(
        'searchFirstPlaceInSanaa returns first in-bounds result and skips out-of-Sanaa places',
        () async {
      final _MockHttpClient client = _MockHttpClient((_CapturedRequest req) async {
        expect(req.url.path, equals('/v1/places:searchText'));
        return _utf8JsonResponse(<String, dynamic>{
          'places': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'outside_place',
              'displayName': <String, dynamic>{'text': 'مطار عدن'},
              'formattedAddress': 'عدن',
              'location': <String, double>{
                'latitude': 12.8200,
                'longitude': 45.0300,
              },
            },
            <String, dynamic>{
              'id': 'inside_place',
              'displayName': <String, dynamic>{'text': 'مطار صنعاء الدولي'},
              'formattedAddress': 'شمال صنعاء',
              'location': <String, double>{
                'latitude': 15.4760,
                'longitude': 44.2190,
              },
            },
          ],
        });
      });

      final GooglePlacesService service = GooglePlacesService(
        httpClient: client,
        apiKeyProvider: () => 'test_key',
      );

      final GooglePlaceDetails? found =
          await service.searchFirstPlaceInSanaa('مطار');
      expect(found, isNotNull);
      expect(found!.placeId, equals('inside_place'));
      expect(found.location, equals(const LatLng(15.4760, 44.2190)));
    });

    test(
        'falls back to Photon (UTF-8 without charset, no lang=ar) + nativeGeocoder on Billing REQUEST_DENIED and enables circuit breaker',
        () async {
      int googleHits = 0;
      int photonHits = 0;

      final _MockHttpClient client = _MockHttpClient((_CapturedRequest req) async {
        if (req.url.host == 'places.googleapis.com') {
          googleHits++;
          return _utf8JsonResponse(<String, dynamic>{
            'error': <String, dynamic>{'code': 403, 'status': 'PERMISSION_DENIED'},
          }, status: 403);
        }
        if (req.url.host == 'maps.googleapis.com') {
          googleHits++;
          return _utf8JsonResponse(<String, dynamic>{
            'status': 'REQUEST_DENIED',
            'error_message': 'You must enable Billing on the Google Cloud Project',
          });
        }
        if (req.url.host == 'photon.komoot.io') {
          photonHits++;
          expect(req.url.path, equals('/api/'));
          expect(req.url.queryParameters.containsKey('lang'), isFalse);
          expect(
            req.url.queryParameters['bbox'],
            equals('44.08,15.2,44.32,15.52'),
          );
          expect(req.headers['Accept-Language'], equals('ar'));

          // Intentionally omit `charset=utf-8` to test raw UTF-8 `bodyBytes` decoding
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'type': 'FeatureCollection',
                'features': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'geometry': <String, dynamic>{
                      'coordinates': <double>[44.2209, 15.3509],
                    },
                    'properties': <String, dynamic>{
                      'osm_type': 'N',
                      'osm_id': 101,
                      'osm_key': 'amenity',
                      'osm_value': 'hospital',
                      'name': 'مستشفى الثورة',
                      'street': 'شارع مسيك',
                      'district': 'باب السلام',
                    },
                  },
                  <String, dynamic>{
                    // Outside Greater Sana'a (Aden) -> must be filtered out
                    'geometry': <String, dynamic>{
                      'coordinates': <double>[45.0187, 12.7855],
                    },
                    'properties': <String, dynamic>{
                      'osm_type': 'N',
                      'osm_id': 102,
                      'osm_key': 'amenity',
                      'osm_value': 'hospital',
                      'name': 'مستشفى الجمهورية عدن',
                    },
                  },
                ],
              }),
            ),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        }
        return _utf8JsonResponse(<String, dynamic>{}, status: 404);
      });

      final GooglePlacesService service = GooglePlacesService(
        httpClient: client,
        apiKeyProvider: () => 'test_key',
        nativeGeocoder: (String query) async => const <GooglePlacePrediction>[
          GooglePlacePrediction(
            placeId: 'geo_15.35095_44.22092',
            mainText: 'مستشفى الثورة',
            secondaryText: 'صنعاء، اليمن',
            preResolvedLocation: LatLng(15.35095, 44.22092), // Within 120m -> deduplicates Photon hit
          ),
          GooglePlacePrediction(
            placeId: 'geo_15.35450_44.19850',
            mainText: 'مستشفى الكويت',
            secondaryText: 'الزبيري، صنعاء',
            preResolvedLocation: LatLng(15.3545, 44.1985),
          ),
        ],
      );

      final List<GooglePlacePrediction> first =
          await service.autocompleteInSanaa('مستشفى');
      expect(googleHits, equals(2));
      expect(photonHits, equals(1));
      // Native Kuwait + deduplicated Thawra (out-of-Sana'a Aden filtered out)
      expect(first, hasLength(2));
      expect(first[0].mainText, equals('مستشفى الثورة'));
      expect(first[1].mainText, equals('مستشفى الكويت'));
      expect(first[0].preResolvedLocation, isNotNull);

      // Second query must NOT hit Google Places endpoints again (circuit breaker active)
      final int prevGoogleHits = googleHits;
      final List<GooglePlacePrediction> second =
          await service.autocompleteInSanaa('مستشفى الكويت');
      expect(googleHits, equals(prevGoogleHits));
      expect(photonHits, equals(2));
      expect(second, isNotEmpty);

      // Direct search also resolves immediately via preResolvedLocation
      final GooglePlaceDetails? direct =
          await service.searchFirstPlaceInSanaa('مستشفى الثورة');
      expect(direct, isNotNull);
      expect(direct!.location.latitude, closeTo(15.35095, 0.001));
    });
  });
}
