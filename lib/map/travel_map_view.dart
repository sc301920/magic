import 'dart:async';

import 'package:amap_map/amap_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:latlong2/latlong.dart';
import 'package:x_amap_base/x_amap_base.dart' as xamap;

import '../config/amap_config.dart';
import '../config/map_config.dart';
import 'amap_web/amap_web_bridge.dart';
import 'amap_web/amap_web_map_view.dart';
import 'amap_web/amap_web_scene.dart';
import 'city_fill.dart';
import 'china_geo.dart';
import 'geo_coord.dart';
import 'home_map_camera.dart';
import 'map_platform.dart';
import 'map_tap_event.dart';
import 'travel_map_overlays.dart';

class TravelMapView extends StatefulWidget {
  const TravelMapView({
    super.key,
    required this.camera,
    required this.routeSegments,
    required this.routeAnimation,
    required this.showRoute,
    required this.onMapTap,
    required this.onZoomChanged,
    this.litAdcodes = const <String>{},
    this.litPolygons = const <ChinaGeoRegion>[],
  });

  final HomeMapCameraController camera;
  final List<List<LatLng>> routeSegments;
  final Animation<double>? routeAnimation;
  final bool showRoute;
  final ValueChanged<MapTapEvent> onMapTap;
  final ValueChanged<double> onZoomChanged;
  final Set<String> litAdcodes;
  final List<ChinaGeoRegion> litPolygons;

  @override
  State<TravelMapView> createState() => _TravelMapViewState();
}

class _TravelMapViewState extends State<TravelMapView> {
  final fm.MapController _flutterMapController = fm.MapController();
  final AmapWebBridge _amapWebBridge = AmapWebBridge();
  bool _amapInitialized = false;
  DateTime _lastWebRoutePush = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    widget.routeAnimation?.addListener(_onRouteAnimationTick);
  }

  @override
  void didUpdateWidget(covariant TravelMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.routeAnimation != widget.routeAnimation) {
      oldWidget.routeAnimation?.removeListener(_onRouteAnimationTick);
      widget.routeAnimation?.addListener(_onRouteAnimationTick);
    }
    if (oldWidget.showRoute != widget.showRoute ||
        oldWidget.routeSegments != widget.routeSegments) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _pushWebRoute(force: true);
        }
      });
    }
    if (oldWidget.litAdcodes != widget.litAdcodes ||
        oldWidget.litPolygons != widget.litPolygons) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _pushWebRoute(force: true);
        }
      });
    }
  }

  @override
  void dispose() {
    widget.routeAnimation?.removeListener(_onRouteAnimationTick);
    super.dispose();
  }

  void _onRouteAnimationTick() {
    if (!mounted) {
      return;
    }
    if (useAmapWebView) {
      _pushWebRoute(force: false);
      return;
    }
    setState(() {});
  }

  void _pushWebRoute({required bool force}) {
    if (!useAmapWebView) {
      return;
    }
    final DateTime now = DateTime.now();
    if (!force &&
        now.difference(_lastWebRoutePush) <
            const Duration(milliseconds: 48)) {
      return;
    }
    _lastWebRoutePush = now;
    unawaited(_amapWebBridge.updatePolylines(_webPolylinePayload()));
  }

  List<Map<String, dynamic>> _webPolylinePayload() {
    if (!widget.showRoute) {
      return const <Map<String, dynamic>>[];
    }
    final List<Map<String, dynamic>> lines = <Map<String, dynamic>>[];
    for (final List<LatLng> segment in _animatedRouteSegments()) {
      if (segment.length < 2) {
        continue;
      }
      final List<List<double>> path = segment
          .map((LatLng p) => <double>[p.longitude, p.latitude])
          .toList(growable: false);
      lines.add(<String, dynamic>{
        'path': path,
        'strokeColor': TravelRouteStyle.hexLine,
        'strokeWeight': TravelRouteStyle.glowWidth,
        'strokeOpacity': TravelRouteStyle.webGlowOpacity,
        'zIndex': 110,
      });
      lines.add(<String, dynamic>{
        'path': path,
        'strokeColor': TravelRouteStyle.hexLine,
        'strokeWeight': TravelRouteStyle.lineWidth,
        'strokeOpacity': TravelRouteStyle.webLineOpacity,
        'showDir': false,
        'zIndex': 120,
      });
    }
    return lines;
  }

  void _initAmapIfNeeded(BuildContext context) {
    if (_amapInitialized || !useNativeAmap) {
      return;
    }
    AMapInitializer.init(
      context,
      apiKey: AmapConfig.hasDartSideKeys ? AmapConfig.apiKeys : null,
    );
    AMapInitializer.updatePrivacyAgree(AmapConfig.privacyStatement);
    _amapInitialized = true;
  }

  List<List<LatLng>> _animatedRouteSegments() {
    if (widget.routeAnimation == null) {
      return widget.routeSegments;
    }
    return TravelMapRouteOverlayBuilder.visibleRouteSegments(
      widget.routeSegments,
      widget.routeAnimation!.value,
    );
  }

  TravelMapOverlayBundle _routeOverlay() {
    return TravelMapRouteOverlayBuilder(
      routeSegments: _animatedRouteSegments(),
      showRoute: widget.showRoute,
      litPolygons: widget.litPolygons,
    ).build();
  }

  AmapWebScene _webSceneBuilder() {
    return AmapWebLightSceneBuilder(
      routeSegments:
          widget.showRoute ? widget.routeSegments : const <List<LatLng>>[],
      showRoute: widget.showRoute,
      litAdcodes: widget.litAdcodes,
      litPolygons: widget.litPolygons,
    ).build();
  }

  void _onAmapCreated(AMapController controller) {
    widget.camera.attachAmap(controller);
  }

  void _onFlutterMapReady() {
    widget.camera.attachFlutter(_flutterMapController);
  }

  void _handleAmapCameraMove(CameraPosition position) {
    final LatLng center = GeoCoord.fromAmap(position.target);
    widget.camera.updateCamera(center, position.zoom);
    if ((widget.camera.zoom - position.zoom).abs() >= 0.001) {
      widget.onZoomChanged(position.zoom);
    }
  }

  void _handleFlutterPositionChanged(fm.MapCamera camera, bool hasGesture) {
    widget.camera.updateCamera(camera.center, camera.zoom);
    if ((widget.camera.zoom - camera.zoom).abs() >= 0.001) {
      widget.onZoomChanged(camera.zoom);
    }
  }

  Widget _buildNativeMap(TravelMapOverlayBundle overlays) {
    return AMapWidget(
      initialCameraPosition: CameraPosition(
        target: GeoCoord.toAmap(widget.camera.center),
        zoom: widget.camera.zoom,
      ),
      minMaxZoomPreference: MinMaxZoomPreference(
        HomeMapCameraController.minZoom,
        HomeMapCameraController.maxZoom,
      ),
      limitBounds: xamap.LatLngBounds(
        southwest: const xamap.LatLng(3.5, 73.0),
        northeast: const xamap.LatLng(53.8, 135.5),
      ),
      polylines: overlays.polylines,
      polygons: overlays.polygons,
      onMapCreated: _onAmapCreated,
      onCameraMoveEnd: _handleAmapCameraMove,
      onTap: (xamap.LatLng point) =>
          widget.onMapTap(MapTapEvent.fromPoint(GeoCoord.fromAmap(point))),
      zoomGesturesEnabled: true,
      scrollGesturesEnabled: true,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
    );
  }

  Widget _buildAmapWebMap(AmapWebScene scene) {
    return AmapWebMapView(
      camera: widget.camera,
      scene: scene,
      bridge: _amapWebBridge,
      currentZoom: widget.camera.zoom,
      onMapTap: widget.onMapTap,
      onZoomChanged: widget.onZoomChanged,
      onMapReady: () => _pushWebRoute(force: true),
    );
  }

  Widget _buildFlutterMapFallback() {
    final List<List<LatLng>> segments = _animatedRouteSegments();
    final List<fm.Polyline> lines = <fm.Polyline>[];
    if (widget.showRoute) {
      for (final List<LatLng> route in segments) {
        if (route.length < 2) {
          continue;
        }
        lines.add(
          fm.Polyline(
            points: route,
            strokeWidth: TravelRouteStyle.glowWidth,
            color: TravelRouteStyle.glow,
          ),
        );
        lines.add(
          fm.Polyline(
            points: route,
            strokeWidth: TravelRouteStyle.lineWidth,
            color: TravelRouteStyle.line,
          ),
        );
      }
    }
    return fm.FlutterMap(
      mapController: _flutterMapController,
      options: fm.MapOptions(
        initialCenter: widget.camera.center,
        initialZoom: widget.camera.zoom,
        minZoom: HomeMapCameraController.minZoom,
        maxZoom: HomeMapCameraController.maxZoom,
        backgroundColor: const Color(0xFFE8F1FA),
        cameraConstraint: fm.CameraConstraint.containCenter(
          bounds: fm.LatLngBounds(
            const LatLng(3.5, 73.0),
            const LatLng(53.8, 135.5),
          ),
        ),
        onMapReady: _onFlutterMapReady,
        onPositionChanged: _handleFlutterPositionChanged,
        onTap: (fm.TapPosition tapPosition, LatLng point) =>
            widget.onMapTap(MapTapEvent.fromPoint(point)),
        interactionOptions: const fm.InteractionOptions(
          flags: fm.InteractiveFlag.pinchZoom |
              fm.InteractiveFlag.drag |
              fm.InteractiveFlag.scrollWheelZoom,
        ),
      ),
      children: <Widget>[
        if (MapConfig.tiandituTileUrl != null)
          fm.TileLayer(
            urlTemplate: MapConfig.tiandituTileUrl!,
            userAgentPackageName: 'com.travelalbum.globe_app',
          ),
        if (widget.litPolygons.isNotEmpty)
          fm.PolygonLayer(
            polygons: widget.litPolygons
                .where((ChinaGeoRegion r) => r.points.length >= 3)
                .map(
                  (ChinaGeoRegion r) => fm.Polygon(
                    points: r.points,
                    color: Color.fromRGBO(
                      255,
                      152,
                      0,
                      kLitCityFillOpacity,
                    ),
                    borderColor: const Color(0x00EF6C00),
                    borderStrokeWidth: 0,
                  ),
                )
                .toList(growable: false),
          ),
        if (lines.isNotEmpty) fm.PolylineLayer(polylines: lines),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (useNativeAmap) {
      _initAmapIfNeeded(context);
    }

    return ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: useNativeAmap
          ? _buildNativeMap(_routeOverlay())
          : useAmapWebView
              ? _buildAmapWebMap(_webSceneBuilder())
              : _buildFlutterMapFallback(),
    );
  }
}
