import 'package:flutter_test/flutter_test.dart';
import 'package:busui/core/services/api_key_service.dart';
import 'package:busui/core/constants.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

void main() {
  group('API Key & Environment Tests', () {
    setUpAll(() async {
      await dotenv.load(fileName: '.env');
    });

    test('Environment variables are loaded', () {
      expect(ApiKeyService.isEnvLoaded, isTrue);
    });

    test('API key is loaded from environment with valid format', () {
      final apiKey = ApiKeyService.googleMapsApiKey;
      expect(apiKey, isNotNull);
      expect(apiKey, isNotEmpty);
      expect(apiKey.length, greaterThan(10));
      expect(apiKey, startsWith('AIza'));
      expect(AppConstants.googleMapsApiKey, equals(apiKey));
    });

    test('AppConstants defaults match Mwasalati Sanaa configuration', () {
      expect(AppConstants.appName, equals('مواصلاتي - Mwasalati'));
      expect(AppConstants.defaultLatitude, closeTo(15.3694, 0.0001));
      expect(AppConstants.defaultLongitude, closeTo(44.1910, 0.0001));
    });
  });
}
