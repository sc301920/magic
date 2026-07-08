import 'package:amap_map/amap_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:latlong2/latlong.dart';
import 'package:x_amap_base/x_amap_base.dart' as xamap;

import '../config/amap_config.dart';
import '../config/map_config.dart';
import '../models/travel_city.dart';
import '../widgets/map_marker_widgets.dart';
import 'china_geo.dart';
import 'geo_coord.dart';
import 'home_map_camera.dart';
import 'map_platform.dart';
import 'travel_map_overlays.dart';

class TravelMapView extends StatefulWidget {
  const TravelMapView({
    super.key,
    required this.camera,
    required this.visiblePolygons,
    required this.provinceCapitals,
    required this.cityRegions,
    required this.districtRegions,
    required this.specialMainCityAnchors,
    required this.specialMainCityNames,
    required this.specialRegionNameMarkers,
    required this.visitedCities,
    required this.routePoints,
    required this.routeAnimation,
    required this.showRoute,
    required this.showProvinceCapitals,
    required this.showCityNames,
    required this.showDistrictNames,
    required this.selectedCityAdcode,
    required this.currentZoom,
    required this.isSelectedRegion,
    required this.isFocusedProvinceRegion,
    required this.isVisitedRegion,
    required this.isSelectedCity,
    required this.isSpecialMunicipalityOrSar,
    required this.onProvinceCapitalTap,
    required this.onCityRegionTap,
    required this.onVisitedCityTap,
    required this.onMapTap,
    required this.onZoomChanged,
  });

  final HomeMapCameraController camera;
  final List<ChinaGeoRegion> visiblePolygons;
  final List<ChinaGeoRegion> provinceCapitals;
  final List<ChinaGeoRegion> cityRegions;
  final List<ChinaGeoRegion> districtRegions;
  final Map<String, ChinaGeoRegion> specialMainCityAnchors;
  final Map<String, String> specialMainCityNames;
  final List<ChinaGeoRegion> specialRegionNameMarkers;
  final List<TravelCity> visitedCities;
  final List<LatLng> routePoints;
  final Animation<double>? routeAnimation;
  final bool showRoute;
  final bool showProvinceCapitals;
  final bool showCityNames;
  final bool showDistrictNames;
  final String? selectedCityAdcode;
  final double currentZoom;
  final bool Function(ChinaGeoRegion region) isSelectedRegion;
  final bool Function(ChinaGeoRegion region) isFocusedProvinceRegion;
  final bool Function(ChinaGeoRegion region) isVisitedRegion;
  final bool Function(ChinaGeoRegion region) isSelectedCity;
  final bool Function(String? adcode) isSpecialMunicipalityOrSar;
  final ValueChanged<ChinaGeoRegion> onProvinceCapitalTap;
  final ValueChanged<ChinaGeoRegion> onCityRegionTap;
  final ValueChanged<TravelCity> onVisitedCityTap;
  final ValueChanged<LatLng> onMapTap;
  final ValueChanged<double> onZoomChanged;

  @override
  State<TravelMapView> createState() => _TravelMapViewState();
}

class _TravelMapViewState extends State<TravelMapView> {
  final fm.MapController _flutterMapController = fm.MapController();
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

  TravelMapOverlayBuilder _overlayBuilder(List<LatLng> routePoints) {
    return TravelMapOverlayBuilder(
      visiblePolygons: widget.visiblePolygons,
      provinceCapitals: widget.provinceCapitals,
      cityRegions: widget.cityRegions,
      districtRegions: widget.districtRegions,
      specialMainCityAnchors: widget.specialMainCityAnchors,
      specialMainCityNames: widget.specialMainCityNames,
      specialRegionNameMarkers: widget.specialRegionNameMarkers,
      visitedCities: widget.visitedCities,
      routePoints: routePoints,
      showRoute: widget.showRoute,
      showProvinceCapitals: widget.showProvinceCapitals,
      showCityNames: widget.showCityNames,
      showDistrictNames: widget.showDistrictNames,
      selectedCityAdcode: widget.selectedCityAdcode,
      currentZoom: widget.currentZoom,
      isSelectedRegion: widget.isSelectedRegion,
      isFocusedProvinceRegion: widget.isFocusedProvinceRegion,
      isVisitedRegion: widget.isVisitedRegion,
      isSelectedCity: widget.isSelectedCity,
      isSpecialMunicipalityOrSar: widget.isSpecialMunicipalityOrSar,
      onProvinceCapitalTap: widget.onProvinceCapitalTap,
      onCityRegionTap: widget.onCityRegionTap,
      onVisitedCityTap: widget.onVisitedCityTap,
    );
  }

  List<LatLng> _animatedRoutePoints() {
    if (widget.routeAnimation == null) {
      return widget.routePoints;
    }
    return TravelMapOverlayBuilder.visibleRoutePoints(
      widget.routePoints,
      widget.routeAnimation!.value,
    );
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
    if ((widget.currentZoom - position.zoom).abs() >= 0.001) {
      widget.onZoomChanged(position.zoom);
    }
  }

  void _handleFlutterPositionChanged(fm.MapCamera camera, bool hasGesture) {
    widget.camera.updateCamera(camera.center, camera.zoom);
    if ((widget.currentZoom - camera.zoom).abs() >= 0.001) {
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
      markers: overlays.markers,
      polylines: overlays.polylines,
      polygons: overlays.polygons,
      onMapCreated: _onAmapCreated,
      onCameraMoveEnd: _handleAmapCameraMove,
      onTap: (xamap.LatLng point) => widget.onMapTap(GeoCoord.fromAmap(point)),
      zoomGesturesEnabled: true,
      scrollGesturesEnabled: true,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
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
        backgroundColor: const Color(0xFFE4F0FF),
        onMapReady: _onFlutterMapReady,
        onPositionChanged: _handleFlutterPositionChanged,
        onTap: (fm.TapPosition tapPosition, LatLng point) =>
            widget.onMapTap(point),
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
          )
        else if (!useNativeAmap)
          fm.TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.globe_app',
          ),
        if (widget.visiblePolygons.isNotEmpty)
          fm.PolygonLayer(
            simplificationTolerance: 0,
            polygons: widget.visiblePolygons
                .map(
                  (ChinaGeoRegion region) => fm.Polygon(
                    points: region.points,
                    color: widget.isSelectedRegion(region)
                        ? const Color(0xFFFFD666)
                        : (widget.isFocusedProvinceRegion(region) &&
                                widget.currentZoom >= 6)
                            ? const Color(0xFFE8F1FF)
                            : widget.isVisitedRegion(region)
                                ? const Color(0xFFFFF4A3)
                                : const Color(0xFFFFFFFF),
                    borderColor: widget.isSelectedRegion(region)
                        ? const Color(0xFFF5A623)
                        : (widget.isFocusedProvinceRegion(region) &&
                                widget.currentZoom >= 6)
                            ? const Color(0xFF4B74A6)
                            : const Color(0xFFDEEBF7),
                    borderStrokeWidth: widget.isSelectedRegion(region)
                        ? 1.4
                        : (widget.isFocusedProvinceRegion(region) &&
                                widget.currentZoom >= 6)
                            ? 1.6
                            : 0.9,
                  ),
                )
                .toList(),
          ),
        if (widget.showProvinceCapitals && widget.provinceCapitals.isNotEmpty)
          fm.MarkerLayer(
            markers: widget.provinceCapitals
                .map(
                  (ChinaGeoRegion region) => fm.Marker(
                    point: region.center!,
                    width: 132,
                    height: 24,
                    alignment: Alignment.center,
                    child: GestureDetector(
                      onTap: () => widget.onProvinceCapitalTap(region),
                      child: ProvinceCapitalMarker(
                        name: region.name ?? '省会',
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        if ((widget.showCityNames || widget.selectedCityAdcode != null) &&
            widget.cityRegions.isNotEmpty)
          fm.MarkerLayer(
            markers: widget.cityRegions
                .where(
                  (ChinaGeoRegion region) =>
                      widget.showCityNames || widget.isSelectedCity(region),
                )
                .map(
                  (ChinaGeoRegion region) => fm.Marker(
                    point: region.center!,
                    width: 100,
                    height: 22,
                    alignment: Alignment.center,
                    child: CityNameLabel(
                      name: region.name ?? '',
                      isSelected: widget.isSelectedCity(region),
                      onTap: () => widget.onCityRegionTap(region),
                    ),
                  ),
                )
                .toList(),
          ),
        if (widget.showDistrictNames && widget.districtRegions.isNotEmpty)
          fm.MarkerLayer(
            markers: widget.districtRegions
                .map(
                  (ChinaGeoRegion region) => fm.Marker(
                    point: region.center!,
                    width: 84,
                    height: 18,
                    alignment: Alignment.center,
                    child: DistrictNameLabel(name: region.name ?? ''),
                  ),
                )
                .toList(),
          ),
        if (widget.specialMainCityAnchors.isNotEmpty)
          fm.MarkerLayer(
            markers: widget.specialMainCityAnchors.entries
                .map(
                  (MapEntry<String, ChinaGeoRegion> entry) => fm.Marker(
                    point: entry.value.center!,
                    width: 56,
                    height: 20,
                    alignment: Alignment.center,
                    child: CityNameLabel(
                      name: widget.specialMainCityNames[entry.key] ?? '',
                      onTap: () => widget.onCityRegionTap(entry.value),
                    ),
                  ),
                )
                .toList(),
          ),
        if (widget.specialRegionNameMarkers.isNotEmpty)
          fm.MarkerLayer(
            markers: widget.specialRegionNameMarkers
                .map(
                  (ChinaGeoRegion region) => fm.Marker(
                    point: region.center!,
                    width: 74,
                    height: 20,
                    alignment: Alignment.center,
                    child: CityNameLabel(
                      name: region.adcode == '710000' ? '台湾' : '南海诸岛',
                      onTap: () => widget.onCityRegionTap(region),
                    ),
                  ),
                )
                .toList(),
          ),
        if (widget.showRoute &&
            widget.visitedCities.length >= 2 &&
            widget.routeAnimation != null)
          AnimatedRouteLayer(
            animation: widget.routeAnimation!,
            points: widget.routePoints,
          ),
        fm.MarkerLayer(
          markers: widget.visitedCities
              .map(
                (TravelCity city) => fm.Marker(
                  point: city.coordinate,
                  width: 92,
                  height: 58,
                  alignment: Alignment.topCenter,
                  child: VisitedCityMarker(
                    city: city,
                    onTap: () => widget.onVisitedCityTap(city),
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (useNativeAmap) {
      _initAmapIfNeeded(context);
    }

    final TravelMapOverlayBundle overlays =
        _overlayBuilder(_animatedRoutePoints()).build();

    return ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: useNativeAmap
          ? _buildNativeMap(overlays)
          : _buildFlutterMapFallback(),
    );
  }
}
