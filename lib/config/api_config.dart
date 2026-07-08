/// API 基址（`flutter run --dart-define=API_URL=http://localhost:8080`）。
class ApiConfig {
  ApiConfig._();

  /// Windows 桌面端用 127.0.0.1 比 localhost 更稳（避免 IPv6 解析问题）。
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://127.0.0.1:8080',
  );

  static Uri uri(String path) {
    final String normalized =
        path.startsWith('/') ? path : '/$path';
    return Uri.parse('$baseUrl$normalized');
  }
}
