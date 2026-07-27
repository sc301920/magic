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
  }

  Future<void> _postMessage(Map<String, dynamic> message) async {
    final WebviewController? controller = _controller;
    if (controller == null) {
      return;
    }
    await controller.postWebMessage(jsonEncode(message));
  }
}
