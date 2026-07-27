import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:webview_windows/webview_windows.dart';

import '../../config/amap_config.dart';
import '../home_map_camera.dart';
import 'amap_web_bridge.dart';
import 'amap_web_html.dart';
import 'amap_web_scene.dart';
import '../map_tap_event.dart';

/// Windows 端高德 JS API 地图（WebView2）。
class AmapWebMapView extends StatefulWidget {
  const AmapWebMapView({
    super.key,
    required this.camera,
    required this.scene,
    required this.bridge,
    required this.onMapTap,
    required this.onZoomChanged,
    required this.currentZoom,
  });

  final HomeMapCameraController camera;
  final AmapWebScene scene;
  final AmapWebBridge bridge;
  final ValueChanged<MapTapEvent> onMapTap;
  final ValueChanged<double> onZoomChanged;
  final double currentZoom;

  @override
  State<AmapWebMapView> createState() => _AmapWebMapViewState();
}

class _AmapWebMapViewState extends State<AmapWebMapView> {
  final WebviewController _controller = WebviewController();
  StreamSubscription<dynamic>? _webMessageSub;
  StreamSubscription<LoadingState>? _loadingSub;
  bool _initialized = false;
  String? _errorMessage;
  String? _lastSceneSignature;

  @override
  void initState() {
    super.initState();
    unawaited(_initWebView());
  }

  @override
  void didUpdateWidget(covariant AmapWebMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _pushSceneIfNeeded(force: false);
  }

  void _pushSceneIfNeeded({required bool force}) {
    if (!widget.bridge.isReady) {
      return;
    }
    final String signature = widget.scene.signature;
    if (!force && signature == _lastSceneSignature) {
      return;
    }
    _lastSceneSignature = signature;
    unawaited(widget.bridge.updateScene(widget.scene.payload));
  }

  @override
  void dispose() {
    _webMessageSub?.cancel();
    _loadingSub?.cancel();
    widget.bridge.detach();
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _initWebView() async {
    if (!AmapConfig.hasWebKeys) {
      if (mounted) {
        setState(() {
          _errorMessage =
              '未找到 Web 端 Key\n'
              '请复制 config/amap.local.properties.example\n'
              '为 config/amap.local.properties 并填入 Key';
        });
      }
      return;
    }

    try {
      await _controller.initialize();
      widget.bridge.attach(_controller);
      widget.camera.attachWeb(widget.bridge);

      _webMessageSub = _controller.webMessage.listen(_onWebMessage);
      _loadingSub = _controller.loadingState.listen((LoadingState state) {
        if (state == LoadingState.navigationCompleted && mounted) {
          setState(() {});
        }
      });

      await _controller.loadStringContent(
        AmapWebHtml.build(
          webKey: AmapConfig.webKey,
          securityCode: AmapConfig.webSecurityCode,
          centerLat: widget.camera.center.latitude,
          centerLng: widget.camera.center.longitude,
          zoom: widget.camera.zoom,
          minZoom: HomeMapCameraController.minZoom,
          maxZoom: HomeMapCameraController.maxZoom,
        ),
      );

      if (mounted) {
        setState(() => _initialized = true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'WebView 初始化失败: $error';
        });
      }
    }
  }

  void _onWebMessage(dynamic message) {
    Map<String, dynamic>? payload;
    if (message is Map) {
      payload = Map<String, dynamic>.from(message);
    } else if (message is String) {
      try {
        final dynamic decoded = jsonDecode(message);
        if (decoded is Map) {
          payload = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        return;
      }
    }
    if (payload == null) {
      return;
    }

    switch (payload['type']) {
      case 'ready':
        widget.bridge.markReady();
        _pushSceneIfNeeded(force: true);
      case 'camera':
        final double? lng = _asDouble(payload['lng']);
        final double? lat = _asDouble(payload['lat']);
        final double? zoom = _asDouble(payload['zoom']);
        if (lng == null || lat == null || zoom == null) {
          return;
        }
        widget.camera.updateCamera(LatLng(lat, lng), zoom);
        if ((widget.currentZoom - zoom).abs() >= 0.001) {
          widget.onZoomChanged(zoom);
        }
      case 'hotspotTap':
        final double? lng = _asDouble(payload['lng']);
        final double? lat = _asDouble(payload['lat']);
        final String? name = payload['name']?.toString();
        if (lng == null || lat == null || name == null || name.isEmpty) {
          return;
        }
        widget.onMapTap(
          MapTapEvent.fromHotspot(
            point: LatLng(lat, lng),
            name: name,
            zoom: _asDouble(payload['zoom']),
          ),
        );
      case 'mapTap':
        final double? lng = _asDouble(payload['lng']);
        final double? lat = _asDouble(payload['lat']);
        if (lng == null || lat == null) {
          return;
        }
        widget.onMapTap(
          MapTapEvent.fromMapClick(
            point: LatLng(lat, lng),
            zoom: _asDouble(payload['zoom']) ?? widget.camera.zoom,
            district: payload['district']?.toString(),
            city: payload['city']?.toString(),
            province: payload['province']?.toString(),
          ),
        );
      case 'error':
        if (mounted) {
          setState(() {
            _errorMessage = payload!['message']?.toString() ?? '地图加载失败';
          });
        }
    }
  }

  double? _asDouble(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '');
  }

  @override
  Widget build(BuildContext context) {
    if (_errorMessage != null) {
      return _buildMessage(_errorMessage!, isError: true);
    }
    if (!_initialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Webview(_controller);
  }

  Widget _buildMessage(String message, {required bool isError}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isError ? Icons.map_outlined : Icons.info_outline,
              size: 40,
              color: isError ? Colors.orange : Colors.blueGrey,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
            if (isError) ...<Widget>[
              const SizedBox(height: 8),
              const Text(
                '注意：Key 应写在 amap.local.properties，\n'
                '不是 .example 文件',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
