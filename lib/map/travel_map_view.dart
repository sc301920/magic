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
    required this.routePoints,
    required this.routeAnimation,
    required this.showRoute,
    required this.onMapTap,
    required this.onZoomChanged,
    this.litAdcodes = const <String>{},
    this.litPolygons = const <ChinaGeoRegion>[],
  });

  final HomeMapCameraController camera;
  final List<LatLng> routePoints;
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
  }

  @override
  void dispose() {
    widget.routeAnimation?.removeListener(_onRouteAnimationTick);
    super.dispose();
  }

  void _onRouteAnimationTick() {
    if (mounted && useNativeAmap) {
      setState(() {});
    }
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

  List<LatLng> _animatedRoutePoints() {
    if (widget.routeAnimation == null) {
      return widget.routePoints;
    }
    return TravelMapRouteOverlayBuilder.visibleRoutePoints(
      widget.routePoints,
      widget.routeAnimation!.value,
    );
  }

  TravelMapOverlayBundle _routeOverlay() {
    return TravelMapRouteOverlayBuilder(
      routePoints: _animatedRoutePoints(),
      showRoute: widget.showRoute,
      litPolygons: widget.litPolygons,
    ).build();
  }

  AmapWebScene _webSceneBuilder() {
    return AmapWebLightSceneBuilder(
      routePoints: widget.routePoints,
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
    );
  }

  Widget _buildFlutterMapFallback() {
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
        if (widget.showRoute && widget.routePoints.length >= 2)
          fm.PolylineLayer(
            polylines: <fm.Polyline>[
              fm.Polyline(
                points: widget.routePoints,
                strokeWidth: 4,
                color: const Color(0xFF1E88E5),
              ),
            ],
          ),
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
