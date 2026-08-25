import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File, Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_windows/webview_windows.dart' as win;

import '../../config/amap_config.dart';
import '../../widgets/map_loading_transition.dart';
import '../home_map_camera.dart';
import 'amap_web_bridge.dart';
import 'amap_web_host.dart';
import 'amap_web_html.dart';
import 'amap_web_scene.dart';
import '../map_tap_event.dart';

/// 高德 JS API 地图（Windows WebView2 / iOS·Android WKWebView·Chrome WebView）。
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
    this.onDismissSelected,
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
  final VoidCallback? onDismissSelected;

  @override
  State<AmapWebMapView> createState() => _AmapWebMapViewState();
}

class _AmapWebMapViewState extends State<AmapWebMapView> {
  win.WebviewController? _winController;
  WebViewController? _mobileController;
  StreamSubscription<dynamic>? _webMessageSub;
  StreamSubscription<win.LoadingState>? _loadingSub;
  Timer? _readyTimeout;
  bool _initialized = false;
  bool _mapReady = false;
  String? _errorMessage;
  String? _lastSceneSignature;

  bool get _useWindowsWebView => !kIsWeb && Platform.isWindows;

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

  void _pushSceneIfNeeded({required bool force, bool notifyReady = false}) {
    if (!widget.bridge.isReady) {
      return;
    }
    final String signature = widget.scene.signature;
    if (!force && signature == _lastSceneSignature) {
      return;
    }
    _lastSceneSignature = signature;
    unawaited(widget.bridge.updateScene(widget.scene.payload).then((_) {
      // 仅首次 ready 通知父层推路线/照片；场景更新不要反复 onMapReady（会闪）。
      if (notifyReady) {
        widget.onMapReady?.call();
      }
    }));
  }

  void _armReadyTimeout() {
    _readyTimeout?.cancel();
    _readyTimeout = Timer(const Duration(seconds: 15), () {
      if (!mounted || _mapReady || _errorMessage != null) {
        return;
      }
      setState(() {
        _errorMessage =
            '地图加载超时。\n'
            '请确认：\n'
            '1) 手机能访问 webapi.amap.com\n'
            '2) 高德控制台 Web 端 Key + 安全密钥正确\n'
            '3) Key 设置「不校验 Referer」或允许空 Referer（App 内 WebView）';
      });
    });
  }

  @override
  void dispose() {
    _readyTimeout?.cancel();
    _webMessageSub?.cancel();
    _loadingSub?.cancel();
    widget.bridge.detach();
    final win.WebviewController? winController = _winController;
    if (winController != null) {
      unawaited(winController.dispose());
    }
    super.dispose();
  }

  Future<void> _initWebView() async {
    if (!AmapConfig.hasWebKeys) {
      if (mounted) {
        setState(() {
          _errorMessage =
              '未找到 Web 端 Key\n'
              '请确认 assets/amap.local.properties 已打进安装包';
        });
      }
      return;
    }

    final String html = AmapWebHtml.build(
      webKey: AmapConfig.webKey,
      securityCode: AmapConfig.webSecurityCode,
      centerLat: widget.camera.center.latitude,
      centerLng: widget.camera.center.longitude,
      zoom: widget.camera.zoom,
      minZoom: HomeMapCameraController.minZoom,
      maxZoom: HomeMapCameraController.maxZoom,
    );

    try {
      if (_useWindowsWebView) {
        await _initWindows(html);
      } else {
        await _initMobile(html);
      }
      if (mounted) {
        setState(() => _initialized = true);
        _armReadyTimeout();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'WebView 初始化失败: $error';
        });
      }
    }
  }

  Future<void> _initWindows(String html) async {
    final win.WebviewController controller = win.WebviewController();
    _winController = controller;
    await controller.initialize();
    widget.bridge.attach(_WindowsAmapWebHost(controller));
    widget.camera.attachWeb(widget.bridge);

    _webMessageSub = controller.webMessage.listen(_onWebMessage);
    _loadingSub = controller.loadingState.listen((win.LoadingState state) {
      if (state == win.LoadingState.navigationCompleted && mounted) {
        setState(() {});
      }
    });

    await controller.loadStringContent(html);
  }

  Future<void> _initMobile(String html) async {
    final WebViewController controller = WebViewController();
    _mobileController = controller;

    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    // 与 whitesmoke 底图接近，减少瓦片加载时的色差闪烁
    await controller.setBackgroundColor(const Color(0xFFE8EEF3));
    await controller.enableZoom(false);
    await controller.addJavaScriptChannel(
      'AmapDartChannel',
      onMessageReceived: (JavaScriptMessage message) {
        _onWebMessage(message.message);
      },
    );
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onWebResourceError: (WebResourceError error) {
          if (!mounted || _mapReady) {
            return;
          }
          final String url = error.url ?? '';
          if (url.contains('webapi.amap.com/loader') ||
              url.contains('webapi.amap.com/maps') ||
              error.errorType == WebResourceErrorType.hostLookup ||
              error.errorType == WebResourceErrorType.connect) {
            setState(() {
              _errorMessage =
                  '地图资源加载失败: ${error.description}\n$url';
            });
          }
        },
        onPageFinished: (String url) {
          unawaited(
            controller.runJavaScript(
              'try{if(typeof AMapLoader==="undefined"){'
              'window.__amapLoadError&&window.__amapLoadError('
              '"页面已打开但 AMapLoader 不存在");}}catch(e){}',
            ),
          );
        },
      ),
    );

    widget.bridge.attach(_MobileAmapWebHost(controller));
    widget.camera.attachWeb(widget.bridge);

    // baseUrl 决定 Referer；需在高德控制台放行 webapi.amap.com，或勾选不校验 Referer。
    // iOS 上再用临时文件作为兜底（部分机型 loadHtmlString 脚本不执行）。
    try {
      await controller.loadHtmlString(
        html,
        baseUrl: 'https://webapi.amap.com/',
      );
    } catch (_) {
      final Directory temp = await getTemporaryDirectory();
      final File file = File('${temp.path}/amap_web_map.html');
      await file.writeAsString(html, flush: true);
      await controller.loadFile(file.path);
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
        _readyTimeout?.cancel();
        widget.bridge.markReady();
        _pushSceneIfNeeded(force: true, notifyReady: true);
        if (mounted && !_mapReady) {
          setState(() => _mapReady = true);
        }
        return;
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
        widget.onCameraChanged?.call();
        return;
      case 'markerTap':
        final String? markerId = payload['id']?.toString();
        if (markerId != null && markerId.isNotEmpty) {
          widget.onMarkerTap?.call(markerId);
        }
        return;
      case 'viewTravelogue':
        final String? markerId = payload['id']?.toString();
        if (markerId != null && markerId.isNotEmpty) {
          widget.onViewTravelogue?.call(markerId);
        }
        return;
      case 'closeMarker':
        widget.onDismissSelected?.call();
        return;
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
        return;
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
        return;
      case 'error':
        _readyTimeout?.cancel();
        if (mounted) {
          setState(() {
            _errorMessage = payload!['message']?.toString() ?? '地图加载失败';
          });
        }
        return;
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
      return const MapLoadingTransition();
    }

    final Widget webView;
    if (_useWindowsWebView) {
      webView = win.Webview(_winController!);
    } else {
      webView = WebViewWidget(controller: _mobileController!);
    }

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        webView,
        IgnorePointer(
          ignoring: _mapReady,
          child: AnimatedOpacity(
            opacity: _mapReady ? 0 : 1,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOut,
            child: const MapLoadingTransition(),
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
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _errorMessage = null;
                      _initialized = false;
                      _mapReady = false;
                    });
                    unawaited(_initWebView());
                  },
                  child: const Text('重试'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WindowsAmapWebHost implements AmapWebHost {
  _WindowsAmapWebHost(this._controller);

  final win.WebviewController _controller;

  @override
  Future<void> runScript(String script) => _controller.executeScript(script);

  @override
  Future<void> postMessage(String json) => _controller.postWebMessage(json);
}

class _MobileAmapWebHost implements AmapWebHost {
  _MobileAmapWebHost(this._controller);

  final WebViewController _controller;

  @override
  Future<void> runScript(String script) => _controller.runJavaScript(script);

  @override
  Future<void> postMessage(String json) => _controller.runJavaScript(
        'try{window.__amapBridge&&window.__amapBridge.handleMessage($json);}'
        'catch(e){}',
      );
}
