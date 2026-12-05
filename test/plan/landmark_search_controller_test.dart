import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:busui/core/models/models.dart';
import 'package:busui/core/services/google_places_service.dart';
import 'package:busui/core/utils/arabic_normalizer.dart';
import 'package:busui/core/widgets/trip_details_widget.dart';
import 'package:busui/features/plan/state/landmark_search_controller.dart';

LandmarkSearchResult _makeResult({
  required String id,
  required String nameAr,
  required String nameEn,
  LandmarkCategory category = LandmarkCategory.STATION,
  double lat = 15.35,
  double lng = 44.19,
}) {
  final DateTime now = DateTime(2026, 11, 14, 12);
  return LandmarkSearchResult(
    landmark: LandmarkModel(
      landmarkId: id,
      cityId: 'sanaa',
      nameAr: nameAr,
      nameEn: nameEn,
      category: category,
      location: GeoPoint(lat, lng),
      createdAt: now,
      updatedAt: now,
      createdBy: 'test',
      updatedBy: 'test',
    ),
    passingDirections: const <RouteDirectionModel>[],
    passingLines: const <BusLineModel>[],
  );
}

class _FakePlacesService extends GooglePlacesService {
  final Future<List<GooglePlacePrediction>> Function(String query)?
      onAutocomplete;

  _FakePlacesService({this.onAutocomplete})
      : super(apiKeyProvider: () => 'fake_key');

  @override
  Future<List<GooglePlacePrediction>> autocompleteInSanaa(String query) {
    if (onAutocomplete != null) return onAutocomplete!(query);
    return Future<List<GooglePlacePrediction>>.value(
      const <GooglePlacePrediction>[],
    );
  }
}

void main() {
  group('ArabicNormalizer', () {
    test('normalizes Alef variants, Ta-Marbuta, Alef Maqsura, and hamza forms', () {
      expect(
        ArabicNormalizer.normalize('أمام الجامعة الإسلامية'),
        equals('امام الجامعه الاسلاميه'),
      );
      expect(
        ArabicNormalizer.normalize('إب وآسيا ٱلرحمن'),
        equals('اب واسيا الرحمن'),
      );
      expect(
        ArabicNormalizer.normalize('المستشفى الجمهوري'),
        equals('المستشفي الجمهوري'),
      );
      expect(
        ArabicNormalizer.normalize('مؤتة والرؤساء'),
        equals('موته والروساء'),
      );
    });

    test('strips Tashkeel and Tatweel and lowercases Latin with whitespace collapse', () {
      expect(
        ArabicNormalizer.normalize('  مَطَارُ   صَنْعَاءَ  '),
        equals('مطار صنعاء'),
      );
      expect(
        ArabicNormalizer.normalize('صـــنعاء'),
        equals('صنعاء'),
      );
      expect(
        ArabicNormalizer.normalize('  Sanaa   University '),
        equals('sanaa university'),
      );
    });

    test('identifies location placeholder strings and yields empty effective query', () {
      expect(ArabicNormalizer.isLocationPlaceholder('موقعي الحالي'), isTrue);
      expect(
        ArabicNormalizer.isLocationPlaceholder('موقعي الحالي (باب اليمن)'),
        isTrue,
      );
      expect(
        ArabicNormalizer.isLocationPlaceholder('موقع مختار من الخريطة'),
        isTrue,
      );
      expect(ArabicNormalizer.isLocationPlaceholder('جامعة صنعاء'), isFalse);

      expect(ArabicNormalizer.effectiveQuery('موقعي الحالي'), isEmpty);
      expect(
        ArabicNormalizer.effectiveQuery('موقعي الحالي (السبعين)'),
        isEmpty,
      );
      expect(
        ArabicNormalizer.effectiveQuery('موقع مختار من الخريطة'),
        isEmpty,
      );
      expect(
        ArabicNormalizer.effectiveQuery('جامعة صنعاء'),
        equals('جامعه صنعاء'),
      );
    });
  });

  group('LandmarkSearchController (Google Places)', () {
    final List<LandmarkSearchResult> sampleLandmarks = <LandmarkSearchResult>[
      _makeResult(
        id: 'lm_univ',
        nameAr: 'جامعة صنعاء',
        nameEn: 'Sanaa University',
        category: LandmarkCategory.EDUCATION,
        lat: 15.3520,
        lng: 44.1910,
      ),
      _makeResult(
        id: 'lm_bab',
        nameAr: 'باب اليمن',
        nameEn: 'Bab Al-Yaman',
        category: LandmarkCategory.STATION,
        lat: 15.3484,
        lng: 44.2173,
      ),
    ];

    testWidgets(
      'debounces typed queries for 300ms on both from and to fields before querying Google Places',
      (WidgetTester tester) async {
        final List<String> queried = <String>[];
        final _FakePlacesService fakePlaces = _FakePlacesService(
          onAutocomplete: (String q) async {
            queried.add(q);
            return <GooglePlacePrediction>[
              GooglePlacePrediction(
                placeId: 'p_$q',
                mainText: q,
                secondaryText: 'صنعاء',
              ),
            ];
          },
        );

        final LandmarkSearchController controller = LandmarkSearchController(
          placesService: fakePlaces,
          initialLandmarks: sampleLandmarks,
          debounceDuration: const Duration(milliseconds: 300),
        );
        addTearDown(controller.dispose);

        controller.activateField(ActiveSearchField.from);
        controller.onQueryChanged('ا', field: ActiveSearchField.from);
        await tester.pump(const Duration(milliseconds: 100));
        expect(queried, isEmpty);

        controller.onQueryChanged('السبعين', field: ActiveSearchField.from);
        await tester.pump(const Duration(milliseconds: 250));
        expect(queried, isEmpty);

        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump();
        expect(queried, equals(<String>['السبعين']));
        expect(controller.activeField, equals(ActiveSearchField.from));
        expect(controller.placePredictions, hasLength(1));
        expect(controller.placePredictions.first.mainText, equals('السبعين'));

        // Also works on destination (`to`) field
        controller.onQueryChanged('التحرير', field: ActiveSearchField.to);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        expect(queried, equals(<String>['السبعين', 'التحرير']));
        expect(controller.activeField, equals(ActiveSearchField.to));
        expect(controller.placePredictions.first.mainText, equals('التحرير'));
      },
    );

    test('discards stale async Google Places responses when a newer query completes',
        () async {
      final Completer<List<GooglePlacePrediction>> slowFirst =
          Completer<List<GooglePlacePrediction>>();

      final _FakePlacesService fakePlaces = _FakePlacesService(
        onAutocomplete: (String q) {
          if (q == 'الأول') return slowFirst.future;
          return Future<List<GooglePlacePrediction>>.value(
            const <GooglePlacePrediction>[
              GooglePlacePrediction(
                placeId: 'p_second',
                mainText: 'النتيجة الأحدث',
              ),
            ],
          );
        },
      );

      final LandmarkSearchController controller = LandmarkSearchController(
        placesService: fakePlaces,
      );
      addTearDown(controller.dispose);

      controller.flushQuery('الأول', field: ActiveSearchField.to);
      controller.flushQuery('الثاني', field: ActiveSearchField.to);
      await Future<void>.delayed(Duration.zero);

      expect(controller.placePredictions.single.placeId, equals('p_second'));

      // Now resolve the stale first request; it must NOT overwrite newer predictions.
      slowFirst.complete(const <GooglePlacePrediction>[
        GooglePlacePrediction(placeId: 'p_stale', mainText: 'النتيجة القديمة'),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(controller.placePredictions.single.placeId, equals('p_second'));
    });

    test('ignores built-in location placeholders without calling Google Places',
        () async {
      int calls = 0;
      final LandmarkSearchController controller = LandmarkSearchController(
        placesService: _FakePlacesService(
          onAutocomplete: (_) async {
            calls++;
            return const <GooglePlacePrediction>[];
          },
        ),
        initialLandmarks: sampleLandmarks,
      );
      addTearDown(controller.dispose);

      controller.activateField(
        ActiveSearchField.from,
        currentText: 'موقعي الحالي (باب اليمن)',
      );
      controller.flushQuery('موقع مختار من الخريطة');
      await Future<void>.delayed(Duration.zero);

      expect(calls, equals(0));
      expect(controller.placePredictions, isEmpty);
      expect(controller.resolveTypedMatch('موقعي الحالي'), isNull);
      expect(
        controller.resolveTypedMatch('جامعه')?.landmarkId,
        equals('lm_univ'),
      );
    });

    test('falls back to local Sanaa landmarks if Google Places throws offline',
        () async {
      final LandmarkSearchController controller = LandmarkSearchController(
        placesService: _FakePlacesService(
          onAutocomplete: (_) async => throw Exception('No network'),
        ),
        initialLandmarks: sampleLandmarks,
      );
      addTearDown(controller.dispose);

      controller.flushQuery('جامعه', field: ActiveSearchField.to);
      await Future<void>.delayed(Duration.zero);

      expect(controller.searchError, isEmpty);
      expect(controller.placePredictions, hasLength(1));
      expect(controller.placePredictions.first.mainText, equals('جامعة صنعاء'));
      expect(
        controller.placePredictions.first.preResolvedLocation,
        equals(const LatLng(15.3520, 44.1910)),
      );

      final LatLng? resolved = await controller.resolvePredictionLocation(
        controller.placePredictions.first,
      );
      expect(resolved, equals(const LatLng(15.3520, 44.1910)));
    });
  });
}
