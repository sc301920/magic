import 'dart:async';
import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:webview_windows/webview_windows.dart';

/// Dart ↔ 高德 JS API WebView 通信桥。
class AmapWebBridge {
  WebviewController? _controller;
  bool _mapReady = false;
  LatLng? _pendingCenter;
  double? _pendingZoom;
  Map<String, dynamic>? _pendingScene;
  List<Map<String, dynamic>>? _lastPolylines;

  bool get isReady => _mapReady;

  void attach(WebviewController controller) {
    _controller = controller;
  }

  void detach() {
    _controller = null;
    _mapReady = false;
    _pendingCenter = null;
    _pendingZoom = null;
    _pendingScene = null;
    _lastPolylines = null;
  }

  void markReady() {
    _mapReady = true;
    unawaited(_flushPending());
  }

  Future<void> setCamera(LatLng center, double zoom) async {
    if (!_mapReady || _controller == null) {
      _pendingCenter = center;
      _pendingZoom = zoom;
      return;
    }
    await _postMessage(<String, dynamic>{
      'type': 'setCamera',
      'lng': center.longitude,
      'lat': center.latitude,
      'zoom': zoom,
    });
  }

  Future<void> updateScene(Map<String, dynamic> payload) async {
    if (!_mapReady || _controller == null) {
      _pendingScene = payload;
      return;
    }
    await _postMessage(<String, dynamic>{
      'type': 'updateScene',
      'payload': payload,
    });
    // 不在此处回补折线：场景 payload 可能已含路线；
    // 空的 _lastPolylines 回补会把刚画上的线清掉。由 TravelMapView.onMapReady 再推动画帧。
  }

  /// 仅更新路线折线（动画帧用，避免整场景重建）。
  ///
  /// 使用 executeScript 直调 JS，比 postWebMessage 更可靠。
  Future<void> updatePolylines(List<Map<String, dynamic>> lines) async {
    _lastPolylines = lines;
    if (!_mapReady || _controller == null) {
      return;
    }
    await _applyPolylinesScript(lines);
  }

  Future<void> _applyPolylinesScript(List<Map<String, dynamic>> lines) async {
    final WebviewController? controller = _controller;
    if (controller == null) {
      return;
    }
    final String json = jsonEncode(lines);
    try {
      await controller.executeScript(
        'try{window.__amapBridge&&window.__amapBridge.updatePolylines($json);}catch(e){}',
      );
    } catch (_) {
      // WebView 尚未可执行脚本时忽略，待下次推送
    }
  }

  Future<void> _flushPending() async {
    if (_pendingScene != null) {
      final Map<String, dynamic> scene = _pendingScene!;
      _pendingScene = null;
      await updateScene(scene);
    }
    if (_pendingCenter != null && _pendingZoom != null) {
      final LatLng center = _pendingCenter!;
      final double zoom = _pendingZoom!;
      _pendingCenter = null;
      _pendingZoom = null;
      await setCamera(center, zoom);
    }
    final List<Map<String, dynamic>>? lines = _lastPolylines;
    if (lines != null) {
      await _applyPolylinesScript(lines);
    }
  }

  Future<void> _postMessage(Map<String, dynamic> message) async {
    final WebviewController? controller = _controller;
    if (controller == null) {
      return;
    }
    await controller.postWebMessage(jsonEncode(message));
  }
}
