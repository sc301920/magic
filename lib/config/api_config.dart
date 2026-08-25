/// API 基址（`flutter run --dart-define=API_URL=http://localhost:8080` 可覆盖）。
class ApiConfig {
  ApiConfig._();

  /// 正式服默认地址；本地调试可用 `--dart-define=API_URL=http://127.0.0.1:8080`。
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://119.91.155.38',
  );

  static Uri uri(String path) {
    final String normalized =
        path.startsWith('/') ? path : '/$path';
    return Uri.parse('$baseUrl$normalized');
  }
}
