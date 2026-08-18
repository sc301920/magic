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
    this.onMapReady,
    this.onCameraChanged,
    this.onMarkerTap,
    this.onViewTravelogue,
  });

  final HomeMapCameraController camera;
  final AmapWebScene scene;
  final AmapWebBridge bridge;
  final ValueChanged<MapTapEvent> onMapTap;
  final ValueChanged<double> onZoomChanged;
  final double currentZoom;
  final VoidCallback? onMapReady;
  final VoidCallback? onCameraChanged;
  final ValueChanged<String>? onMarkerTap;
  final ValueChanged<String>? onViewTravelogue;

  @override
  State<AmapWebMapView> createState() => _AmapWebMapViewState();
}

class _AmapWebMapViewState extends State<AmapWebMapView>
    with SingleTickerProviderStateMixin {
  final WebviewController _controller = WebviewController();
  StreamSubscription<dynamic>? _webMessageSub;
  StreamSubscription<LoadingState>? _loadingSub;
  bool _initialized = false;
  bool _mapReady = false;
  String? _errorMessage;
  String? _lastSceneSignature;
  late final AnimationController _loadAnim;

  @override
  void initState() {
    super.initState();
    _loadAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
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
    unawaited(widget.bridge.updateScene(widget.scene.payload).then((_) {
      // 场景重建会清掉折线，通知外层补路线动画帧
      widget.onMapReady?.call();
    }));
  }

  @override
  void dispose() {
    _loadAnim.dispose();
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
        if (mounted && !_mapReady) {
          setState(() => _mapReady = true);
          _loadAnim.stop();
        }
        widget.onMapReady?.call();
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
        // 平移也需要通知外层刷新标记投影
        widget.onCameraChanged?.call();
      case 'markerTap':
        final String? markerId = payload['id']?.toString();
        if (markerId != null && markerId.isNotEmpty) {
          widget.onMarkerTap?.call(markerId);
        }
      case 'viewTravelogue':
        final String? markerId = payload['id']?.toString();
        if (markerId != null && markerId.isNotEmpty) {
          widget.onViewTravelogue?.call(markerId);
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
      return _MapLoadingOverlay(animation: _loadAnim);
    }
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Webview(_controller),
        IgnorePointer(
          ignoring: _mapReady,
          child: AnimatedOpacity(
            opacity: _mapReady ? 0 : 1,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOut,
            child: _MapLoadingOverlay(animation: _loadAnim),
          ),
        ),
      ],
    );
  }

  Widget _buildMessage(String message, {required bool isError}) {
    return ColoredBox(
      color: const Color(0xFFF3F4F6),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                isError ? Icons.map_outlined : Icons.info_outline,
                size: 40,
                color: isError ? Colors.orange : const Color(0xFF111111),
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
      ),
    );
  }
}

/// 高德 Web 地图加载占位动画。
class _MapLoadingOverlay extends StatelessWidget {
  const _MapLoadingOverlay({required this.animation});

  final Animation<double> animation;

  static const Color _bgTop = Color(0xFFF3F4F6);
  static const Color _bgBottom = Color(0xFFFAFAFA);
  static const Color _navy = Color(0xFF111111);
  static const Color _blue = Color(0xFF111111);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? child) {
        final double t = animation.value;
        final double scale = 0.92 + t * 0.08;
        final double glow = 0.25 + t * 0.35;
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[_bgTop, _bgBottom, Colors.white],
              stops: <double>[0.0, 0.55, 1.0],
            ),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: _blue.withOpacity(glow),
                          blurRadius: 22,
                          spreadRadius: 2,
                        ),
                      ],
                      border: Border.all(
                        color: const Color(0xFFE5E7EB),
                        width: 3,
                      ),
                    ),
                    child: const Icon(
                      Icons.travel_explore_rounded,
                      size: 40,
                      color: _navy,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  '地图加载中',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: _navy,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '正在准备高德底图，首次进入可能稍慢',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: 148,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      minHeight: 4,
                      backgroundColor: const Color(0xFFD6E3EF),
                      color: _blue.withOpacity(0.55 + t * 0.45),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
