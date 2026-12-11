import 'package:flutter/foundation.dart' show kIsWeb;

/// Build-time settings. Change them with --dart-define, for example:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000
class AppConfig {
  /// Root URL of the Laravel API (without /api/v1).
  /// Default 10.0.2.2 = the PC seen from the Android emulator.
  /// iOS simulator: http://127.0.0.1:8000. Real phone: the PC's LAN IP or the ngrok URL.
  /// In a browser (flutter run -d chrome) the default is http://127.0.0.1:8000.
  static const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static String get apiBaseUrl => _apiBaseUrl.isNotEmpty ? _apiBaseUrl : (kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000');

  /// Public web app, used for the legal pages (terms, privacy, fees, complaints).
  static const webUrl = String.fromEnvironment('WEB_URL', defaultValue: 'https://mywallet-frontend-inky.vercel.app');

  static String get apiRoot {
    final b = apiBaseUrl.endsWith('/') ? apiBaseUrl.substring(0, apiBaseUrl.length - 1) : apiBaseUrl;
    return '$b/api/v1';
  }
}
