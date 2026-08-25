/// WebView 宿主能力抽象：Windows(WebView2) 与 iOS(WKWebView) 共用同一套 JS 桥。
abstract class AmapWebHost {
  Future<void> runScript(String script);

  /// Windows 可用 postWebMessage；移动端可空实现（统一走 runScript）。
  Future<void> postMessage(String json);
}
