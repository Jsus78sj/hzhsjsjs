/// App-wide configuration.
///
/// The API key is NOT hardcoded. Pass it at run/build time:
///   flutter run --dart-define=ARABY_KEY=your_key
///   flutter build apk --release --dart-define=ARABY_KEY=your_key
class AppConfig {
  AppConfig._();

  static const String apiKey = String.fromEnvironment('ARABY_KEY');
  static const String baseUrl = 'https://arabypros.dfkz.site/$apiKey/api';
  static const Duration timeout = Duration(seconds: 20);
}
