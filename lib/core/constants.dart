import 'services/api_key_service.dart';

class AppConstants {
  // Google Maps API Key
  static String get googleMapsApiKey => ApiKeyService.googleMapsApiKey;

  // Firebase Configuration
  static const String firebaseProjectId = 'yemenbus-2c9e3';
  static const String firebaseProjectNumber = '1051040199369';

  // App Configuration
  static const String appName = 'مواصلاتي - Mwasalati';
  static const String appVersion = '1.0.0';

  // Map Configuration (Default: Sana'a City Center, Yemen)
  static const double defaultLatitude = 15.3694;
  static const double defaultLongitude = 44.1910;
  static const double defaultZoom = 12.0;
}
