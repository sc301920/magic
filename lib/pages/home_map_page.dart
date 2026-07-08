import 'dart:ui' show PointerDeviceKind;
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../data/city_name_utils.dart';
import '../data/hot_city_pool.dart';
import '../data/city_icon_assets.dart';
import '../map/china_geo.dart';
import '../map/home_map_camera.dart';
import '../map/map_platform.dart';
import '../map/route_geometry.dart';
import '../map/travel_map_view.dart';
import '../models/travel_city.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../utils/home_onboarding_prefs.dart';
import '../utils/viewed_recommended_prefs.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/map_approval_badge.dart';
import '../widgets/map_backend_badge.dart';
import '../widgets/city_name_autocomplete_field.dart';
import '../widgets/city_icon_thumbnail.dart';
import '../widgets/home_map_tools_rail.dart';
import '../widgets/home_onboarding_overlay.dart';
import '../widgets/profile_avatar.dart';
import 'city_detail_page.dart';
import 'login_page.dart';
import 'my_profile_page.dart';
import 'visited_cities_page.dart';

class HomeMapPage extends StatefulWidget {
  const HomeMapPage({super.key});

  @override
  State<HomeMapPage> createState() => _HomeMapPageState();
}

class _HomeMapPageState extends State<HomeMapPage>
    with SingleTickerProviderStateMixin {
  final HomeMapCameraController _mapCamera = HomeMapCameraController();
  late final AnimationController _routeAnimationController;
  List<LatLng> _animatedRoutePoints = <LatLng>[];
  static const Map<String, String> _provinceNamesByCodePrefix =
      <String, String>{
    '11': '北京市',
    '12': '天津市',
    '13': '河北省',
    '14': '山西省',
    '15': '内蒙古',
    '21': '辽宁省',
    '22': '吉林省',
    '23': '黑龙江',
    '31': '上海市',
    '32': '江苏省',
    '33': '浙江省',
    '34': '安徽省',
    '35': '福建省',
    '36': '江西省',
    '37': '山东省',
    '41': '河南省',
    '42': '湖北省',
    '43': '湖南省',
    '44': '广东省',
    '45': '广西',
    '46': '海南省',
    '50': '重庆市',
    '51': '四川省',
    '52': '贵州省',
    '53': '云南省',
    '54': '西藏',
    '61': '陕西省',
    '62': '甘肃省',
    '63': '青海省',
    '64': '宁夏',
    '65': '新疆',
    '71': '台湾省',
    '81': '香港',
    '82': '澳门',
  };
  static const Map<String, String> _specialMainCityNames = kSpecialMainCityNames;

  List<ChinaGeoRegion> _chinaGeoPolygons = <ChinaGeoRegion>[];
  List<TravelCity> _hotRecommendPool = <TravelCity>[];
  double _currentZoom = HomeMapCameraController.initialZoom;
  bool _showRoute = true;
  String? _selectedCityAdcode;
  String? _focusedProvincePrefix;
  bool _syncing = false;
  bool _showOnboarding = false;
  List<String> _cityNameOptions = <String>[];
  final AuthService _auth = AuthService.instance;
  final LocationService _locations = LocationService.instance;
  final SubscriptionService _subscription = SubscriptionService.instance;
  final Set<String> _viewedRecommendedCityNames = <String>{};
  _RecommendFilter _recommendFilter = _RecommendFilter.all;
  static const Map<String, String> _countyToCityFallback = <String, String>{
    '婺源': '上饶市',
    '婺源县': '上饶市',
    '平潭': '福州市',
    '平潭县': '福州市',
    '平潭综合实验区': '福州市',
  };

  List<TravelCity> get _visitedCities => _locations.displayVisited;

  Set<String> get _wishlistCityNames => _locations.wishlistNames;

  List<TravelCity> get _wishlistCitiesList => _locations.wishlist;

  List<TravelCity> get _hotRecommendUnvisited {
    final Set<String> visited =
        _visitedCities.map((TravelCity c) => c.name).toSet();
    return _hotRecommendPool
        .where((TravelCity c) => !visited.contains(c.name))
        .toList(growable: false);
  }

  List<TravelCity> get _hotRecommendDisplay {
    final List<TravelCity> cities = _hotRecommendUnvisited;
    switch (_recommendFilter) {
      case _RecommendFilter.all:
        return cities;
      case _RecommendFilter.nearby:
        final LatLng center = _mapCamera.center;
        final Distance distance = const Distance();
        final List<TravelCity> sorted = <TravelCity>[...cities];
        sorted.sort(
          (TravelCity a, TravelCity b) =>
              distance.as(LengthUnit.Kilometer, center, a.coordinate).compareTo(
                    distance.as(LengthUnit.Kilometer, center, b.coordinate),
                  ),
        );
        return sorted;
      case _RecommendFilter.coastal:
        return cities
            .where(
              (TravelCity c) =>
                  c.name.contains('海') || c.coordinate.longitude > 118,
            )
            .toList(growable: false);
    }
  }

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthOrLocationsChanged);
    _locations.addListener(_onAuthOrLocationsChanged);
    _refreshRoutePoints();
    _routeAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();
    _loadChinaGeoJson();
    _initOnboarding();
    _loadViewedRecommended();
  }

  Future<void> _loadViewedRecommended() async {
    final Set<String> names = await ViewedRecommendedPrefs.load();
    if (mounted) {
      setState(() => _viewedRecommendedCityNames.addAll(names));
    }
  }

  Future<void> _initOnboarding() async {
    final bool seen = await HomeOnboardingPrefs.hasSeen();
    if (!seen && mounted) {
      setState(() {
        _showOnboarding = true;
      });
    }
  }

  void _dismissOnboarding() {
    HomeOnboardingPrefs.markSeen();
    if (mounted) {
      setState(() {
        _showOnboarding = false;
      });
    }
  }

  void _rebuildCityNameOptions() {
    final Set<String> names = <String>{};
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      if (r.level != 'city' || r.name == null || r.name!.isEmpty) {
        continue;
      }
      if (_isSpecialMunicipalityOrSar(r.adcode)) {
        continue;
      }
      final String display = normalizeCityDisplayName(r.name!);
      if (display.isNotEmpty) {
        names.add(display);
      }
    }
    names.addAll(_specialMainCityNames.values);
    _cityNameOptions = names.toList()..sort();
  }

  void _onAuthOrLocationsChanged() {
    if (!mounted) {
      return;
    }
    setState(_refreshRoutePoints);
  }

  /// 轨迹线排序：visitStartDate 升序；无日期排最后，按城市名。
  List<TravelCity> _citiesSortedForRoute(List<TravelCity> cities) {
    final List<TravelCity> withDate = cities
        .where((TravelCity c) => c.visitStartDate != null)
        .toList()
      ..sort((TravelCity a, TravelCity b) =>
          a.visitStartDate!.compareTo(b.visitStartDate!));
    final List<TravelCity> withoutDate = cities
        .where((TravelCity c) => c.visitStartDate == null)
        .toList()
      ..sort((TravelCity a, TravelCity b) => a.name.compareTo(b.name));
    return <TravelCity>[...withDate, ...withoutDate];
  }

  void _refreshRoutePoints() {
    final List<TravelCity> ordered = _citiesSortedForRoute(_visitedCities);
    _animatedRoutePoints = buildCurvedRoute(
        ordered.map((TravelCity e) => e.coordinate).toList());
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthOrLocationsChanged);
    _locations.removeListener(_onAuthOrLocationsChanged);
    _routeAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isLoggedIn = _auth.isLoggedIn;
    final bool isGuestPreview = !isLoggedIn;
    final List<TravelCity> displayVisitedCities = _visitedCities;
    final int totalPhotos = displayVisitedCities.fold<int>(
      0,
      (int sum, TravelCity city) => sum + city.photos,
    );
    final int cityCount = displayVisitedCities.length;
    final bool showProvinceCapitals = _currentZoom <= 5;
    // 缩放 > 5 鎵嶆樉绀哄煄甯傚悕绉帮紱绛変簬 5 鏃跺彧淇濈暀省会绛夛紝涓嶆樉绀哄煄甯傚悕
    final bool showCityNames = _currentZoom > 5;
    final bool showDistrictNames = _currentZoom > 8;
    final Map<String, ChinaGeoRegion> uniqueRegionsByAdcode =
        <String, ChinaGeoRegion>{};
    for (final ChinaGeoRegion region in _chinaGeoPolygons) {
      final String? adcode = region.adcode;
      if (adcode == null || adcode.isEmpty) {
        continue;
      }
      uniqueRegionsByAdcode.putIfAbsent(adcode, () => region);
    }
    final List<ChinaGeoRegion> provinceCapitals =
        uniqueRegionsByAdcode.values.where(_isProvinceCapitalRegion).toList();
    final List<ChinaGeoRegion> cityRegions = uniqueRegionsByAdcode.values
        .where((ChinaGeoRegion r) =>
            r.level == 'city' &&
            r.center != null &&
            !_isSpecialMunicipalityOrSar(r.adcode))
        .toList();
    final List<ChinaGeoRegion> districtRegions = uniqueRegionsByAdcode.values
        .where((ChinaGeoRegion r) =>
            r.level == 'district' &&
            r.center != null &&
            !_isSpecialMunicipalityOrSar(r.adcode))
        .toList();
    final Map<String, ChinaGeoRegion> specialMainCityAnchorsByPrefix =
        <String, ChinaGeoRegion>{};
    for (final ChinaGeoRegion region in uniqueRegionsByAdcode.values) {
      final String? adcode = region.adcode;
      if (region.center == null || adcode == null || adcode.length < 2) {
        continue;
      }
      final String prefix = adcode.substring(0, 2);
      if (_specialMainCityNames.containsKey(prefix) &&
          !specialMainCityAnchorsByPrefix.containsKey(prefix)) {
        specialMainCityAnchorsByPrefix[prefix] = region;
      }
    }
    final List<ChinaGeoRegion> visiblePolygons = _chinaGeoPolygons
        .where((ChinaGeoRegion r) =>
            r.level != 'province' || _isAlwaysVisibleRegion(r.adcode))
        .toList();
    final List<ChinaGeoRegion> specialRegionNameMarkers = uniqueRegionsByAdcode
        .values
        .where((ChinaGeoRegion r) =>
            r.center != null && (r.adcode == '710000' || r.adcode == '460300'))
        .toList();

    return Scaffold(
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: TravelMapView(
              camera: _mapCamera,
              visiblePolygons: visiblePolygons,
              provinceCapitals: provinceCapitals,
              cityRegions: cityRegions,
              districtRegions: districtRegions,
              specialMainCityAnchors: specialMainCityAnchorsByPrefix,
              specialMainCityNames: _specialMainCityNames,
              specialRegionNameMarkers: specialRegionNameMarkers,
              visitedCities: displayVisitedCities,
              routePoints: _animatedRoutePoints,
              routeAnimation: _routeAnimationController,
              showRoute: _showRoute,
              showProvinceCapitals: showProvinceCapitals,
              showCityNames: showCityNames,
              showDistrictNames: showDistrictNames,
              selectedCityAdcode: _selectedCityAdcode,
              currentZoom: _currentZoom,
              isSelectedRegion: _isSelectedRegion,
              isFocusedProvinceRegion: _isFocusedProvinceRegion,
              isVisitedRegion: _isVisitedRegion,
              isSelectedCity: _isSelectedCity,
              isSpecialMunicipalityOrSar: _isSpecialMunicipalityOrSar,
              onProvinceCapitalTap: _focusOnProvinceCapital,
              onCityRegionTap: _selectRegionThenShowSheet,
              onVisitedCityTap: (TravelCity city) => _showCityBottomSheet(
                city,
                delayToNextFrame: true,
              ),
              onMapTap: _handleMapTap,
              onZoomChanged: (double zoom) {
                setState(() => _currentZoom = zoom);
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Align(
                alignment: Alignment.topLeft,
                child: _ProfileSummaryCard(
                  isLoggedIn: isLoggedIn,
                  isGuestPreview: isGuestPreview,
                  displayName: _auth.user?.displayName,
                  avatarUrl: _auth.user?.avatarUrl,
                  cityCount: cityCount,
                  photoCount: totalPhotos,
                  onProfileTap: _openProfileEntry,
                  onVisitedTap: _openVisitedCitiesPage,
                ),
              ),
            ),
          ),
          if (isGuestPreview)
            Positioned(
              left: 16,
              right: 16,
              top: 64,
              child: _GuestSyncBanner(
                syncing: _syncing,
                onSync: _openLogin,
              ),
            ),
          Positioned(
            right: 16,
            top: 16,
            child: HomeMapToolsRail(
              showRoute: _showRoute,
              zoom: _currentZoom,
              onToggleRoute: _toggleRouteVisibility,
              onZoomIn: _zoomIn,
              onZoomOut: _zoomOut,
              onResetView: _resetMapView,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _HomeBottomDock(
              hotCities: _hotRecommendDisplay,
              wishlistCities: _wishlistCitiesList,
              filter: _recommendFilter,
              viewedCityNames: _viewedRecommendedCityNames,
              wishlistCityNames: _wishlistCityNames,
              onCityTap: _onRecommendedCityTap,
              onToggleWishlist: _toggleWishlist,
              onFilterChanged: _changeRecommendFilter,
              onAddTap: _showAddVisitedCityDialog,
            ),
          ),
          if (_showOnboarding)
            Positioned.fill(
              child: HomeOnboardingOverlay(onDismiss: _dismissOnboarding),
            ),
          if (!useNativeAmap) const MapApprovalBadge(bottom: 72),
          const MapBackendBadge(bottom: 72),
        ],
      ),
    );
  }

  Future<void> _openLogin() async {
    await Navigator.of(context).push<dynamic>(
      MaterialPageRoute<dynamic>(builder: (_) => const LoginPage()),
    );
    if (!mounted) {
      return;
    }
    if (_auth.isLoggedIn) {
      setState(() {});
      try {
        await _locations.refresh();
      } catch (_) {
        // 后端未就绪时仍可使用本地状态
      }
    }
  }

  Future<void> _openProfileEntry() async {
    if (!_auth.isLoggedIn) {
      await _openLogin();
      return;
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MyProfilePage(
          visitedCities: _locations.visited,
        ),
      ),
    );
  }

  Future<void> _openVisitedCitiesPage() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const VisitedCitiesPage(),
      ),
    );
  }

  Future<void> _showAddVisitedCityDialog() async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    if (!_subscription.canAddAlbum(_locations.visited.length)) {
      if (!mounted) {
        return;
      }
      await AppDialogs.alert(
        context,
        title: '已达套餐上限',
        message: '旅行记录已达当前套餐上限，升级后可继续添加。已有记录仍可查看。',
      );
      return;
    }
    final TextEditingController cityCtrl = TextEditingController();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();

    if (_cityNameOptions.isEmpty && _chinaGeoPolygons.isEmpty) {
      await _loadChinaGeoJson();
    }

    await AppDialogs.dialog<void>(
      context,
      title: '添加去过城市',
      content: Form(
        key: formKey,
        child: CityNameAutocompleteField(
          controller: cityCtrl,
          cityNames: _cityNameOptions,
          validator: (String? value) {
            if (value == null || value.trim().isEmpty) {
              return '请输入或选择地级市名';
            }
            return null;
          },
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: AppDialogs.cancelButtonStyle,
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () async {
            if (formKey.currentState?.validate() != true) {
              return;
            }
            final String cityName = cityCtrl.text.trim();
            if (cityName.isEmpty) {
              return;
            }
            Navigator.of(context).pop();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) {
                return;
              }
              _startAddMemoryByCityName(cityName);
            });
          },
          style: AppDialogs.primaryButtonStyle,
          child: const Text('添加'),
        ),
      ],
    );
  }

  Future<void> _startAddMemoryByCityName(String cityName) async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    if (_chinaGeoPolygons.isEmpty) {
      await _loadChinaGeoJson();
    }
    _AdminMatchResult? matched = _matchToDisplayCity(cityName);
    matched ??= _matchByFallback(cityName);
    if (matched == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '未找到「$cityName」。只支持市级别，'
            '如果去过的是县，请输入对应的地级市',
          ),
        ),
      );
      return;
    }
    TravelCity city = TravelCity(
      name: matched.displayCityName,
      coordinate: matched.displayCenter,
      days: 0,
      photos: 0,
      adcodePrefix: matched.adcodePrefix,
    );
    try {
      city = await _locations.ensureVisited(city);
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
      return;
    }
    _onRecommendedCityTap(city);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已点亮「${matched.displayCityName}」')),
    );
    await _openCityDetail(city);
  }

  Future<void> _openCityDetail(TravelCity city) async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    TravelCity toShow = city;
    if (city.isPersisted) {
      try {
        toShow = await _locations.fetchDetail(city.id!);
      } on LocationException {
        // 使用列表摘要继续展示
      }
    }
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push<bool?>(
      MaterialPageRoute<bool?>(
        builder: (_) => CityDetailPage(city: toShow),
      ),
    );
    try {
      await _locations.refresh();
    } catch (_) {
      // 忽略刷新失败
    }
  }

  _AdminMatchResult? _matchByFallback(String input) {
    final String key = input.trim();
    final String? mappedCity = _countyToCityFallback[key];
    if (mappedCity == null) {
      return null;
    }
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      if (r.level == 'city' &&
          r.center != null &&
          _nameLooseMatch(r.name, mappedCity)) {
        return _AdminMatchResult(
          inputName: input,
          displayCityName: r.name ?? mappedCity,
          displayCenter: r.center!,
          adcodePrefix: _adcodePrefixFromRegion(r),
        );
      }
    }
    return null;
  }

  _AdminMatchResult? _matchToDisplayCity(String name) {
    final String input = name.trim();
    if (input.isEmpty) {
      return null;
    }

    // 1) 优先精确匹配地级市
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      if (r.level == 'city' &&
          r.center != null &&
          _nameLooseMatch(r.name, input)) {
        return _AdminMatchResult(
          inputName: input,
          displayCityName: r.name ?? input,
          displayCenter: r.center!,
          adcodePrefix: _adcodePrefixFromRegion(r),
        );
      }
    }

    // 2) 匹配区县，再归并到所属地级市
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      if (r.level == 'district' &&
          r.adcode != null &&
          r.adcode!.length >= 6 &&
          _nameLooseMatch(r.name, input)) {
        final String cityAdcode = '${r.adcode!.substring(0, 4)}00';
        final ChinaGeoRegion cityRegion = _chinaGeoPolygons.firstWhere(
          (ChinaGeoRegion c) =>
              c.level == 'city' && c.adcode == cityAdcode && c.center != null,
          orElse: () => r,
        );
        if (cityRegion.center != null) {
          return _AdminMatchResult(
            inputName: input,
            displayCityName: cityRegion.name ?? input,
            displayCenter: cityRegion.center!,
            adcodePrefix: _adcodePrefixFromRegion(cityRegion),
          );
        }
      }
    }

    // 3) 兜底：任意级别模糊匹配后，尽量归并到市
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      if (r.center == null || r.name == null) {
        continue;
      }
      if (_nameLooseMatch(r.name, input)) {
        if (r.level == 'city') {
          return _AdminMatchResult(
            inputName: input,
            displayCityName: r.name ?? input,
            displayCenter: r.center!,
            adcodePrefix: _adcodePrefixFromRegion(r),
          );
        }
        if (r.level == 'district' &&
            r.adcode != null &&
            r.adcode!.length >= 6) {
          final String cityAdcode = '${r.adcode!.substring(0, 4)}00';
          final ChinaGeoRegion cityRegion = _chinaGeoPolygons.firstWhere(
            (ChinaGeoRegion c) =>
                c.level == 'city' && c.adcode == cityAdcode && c.center != null,
            orElse: () => r,
          );
          return _AdminMatchResult(
            inputName: input,
            displayCityName: cityRegion.name ?? input,
            displayCenter: cityRegion.center!,
            adcodePrefix: _adcodePrefixFromRegion(cityRegion),
          );
        }
      }
    }
    return null;
  }

  String? _adcodePrefixFromRegion(ChinaGeoRegion region) {
    final String? adcode = region.adcode;
    if (adcode == null || adcode.length < 4) {
      return null;
    }
    return adcode.substring(0, 4);
  }

  bool _nameLooseMatch(String? a, String b) {
    if (a == null || a.isEmpty) {
      return false;
    }
    final String x = a.trim();
    final String y = b.trim();
    if (x == y) {
      return true;
    }
    final String x0 = x.replaceAll(RegExp(r'(省|市|区|县|自治州|自治县|特别行政区)$'), '');
    final String y0 = y.replaceAll(RegExp(r'(省|市|区|县|自治州|自治县|特别行政区)$'), '');
    return x0 == y0 || x0.contains(y0) || y0.contains(x0);
  }

  void _onRecommendedCityTap(TravelCity city) {
    const double targetZoom = 7;
    _mapCamera.move(city.coordinate, targetZoom);
    setState(() {
      _currentZoom = targetZoom;
      _viewedRecommendedCityNames.add(city.name);
    });
    // 仅用于热门池去重/视觉，见 ViewedRecommendedPrefs。
    unawaited(ViewedRecommendedPrefs.markViewed(city.name));
  }

  Future<void> _toggleWishlist(TravelCity city) async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    final bool wasInList = _wishlistCityNames.contains(city.name);
    try {
      await _locations.toggleWishlist(city);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(wasInList ? '已移出想去' : '已加入想去'),
        ),
      );
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  void _changeRecommendFilter(_RecommendFilter filter) {
    setState(() {
      _recommendFilter = filter;
    });
  }

  Future<void> _syncNow() async {
    if (_syncing) {
      return;
    }
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    setState(() {
      _syncing = true;
    });
    try {
      await _locations.refresh();
      if (!mounted) {
        return;
      }
      setState(() {
        _syncing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已从云端同步旅行地点')),
      );
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _syncing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  void _resetMapView() {
    _mapCamera.resetView();
    setState(() {
      _currentZoom = HomeMapCameraController.initialZoom;
      _focusedProvincePrefix = null;
      _selectedCityAdcode = null;
    });
  }

  void _zoomIn() => _changeZoom(1);

  void _zoomOut() => _changeZoom(-1);

  void _changeZoom(double delta) {
    final double targetZoom =
        (_mapCamera.zoom + delta).clamp(
          HomeMapCameraController.minZoom,
          HomeMapCameraController.maxZoom,
        );
    if (targetZoom == _mapCamera.zoom) {
      return;
    }
    _mapCamera.changeZoom(delta);
    setState(() {
      _currentZoom = targetZoom;
    });
  }

  void _toggleRouteVisibility() {
    setState(() {
      _showRoute = !_showRoute;
    });
  }

  void _focusOnProvinceCapital(ChinaGeoRegion region) {
    final LatLng? center = region.center;
    final String? provincePrefix = _provincePrefixFromAdcode(region.adcode);
    final String? cityAdcode = region.adcode;
    if (center == null) {
      return;
    }
    _mapCamera.move(center, 7);
    setState(() {
      _currentZoom = 7;
      _focusedProvincePrefix = provincePrefix;
      // Keep city selection single-choice: clicking province capital
      // replaces any previously selected city.
      _selectedCityAdcode = cityAdcode;
    });
  }

  void _handleMapTap(LatLng point) {
    final ChinaGeoRegion? hitRegion = _findHitRegion(point);
    if (hitRegion == null) {
      return;
    }
    _selectRegionThenShowSheet(hitRegion);
  }

  ChinaGeoRegion? _findHitRegion(LatLng point) {
    for (final ChinaGeoRegion region in _chinaGeoPolygons) {
      if (region.level != 'city' &&
          region.level != 'district' &&
          region.level != 'province') {
        continue;
      }
      if (_pointInPolygon(point, region.points)) {
        return region;
      }
    }
    return null;
  }

  bool _pointInPolygon(LatLng point, List<LatLng> polygon) {
    if (polygon.length < 3) {
      return false;
    }
    bool inside = false;
    final double px = point.longitude;
    final double py = point.latitude;
    for (int i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final double xi = polygon[i].longitude;
      final double yi = polygon[i].latitude;
      final double xj = polygon[j].longitude;
      final double yj = polygon[j].latitude;
      final bool intersects = ((yi > py) != (yj > py)) &&
          (px <
              (xj - xi) * (py - yi) / ((yj - yi) == 0 ? 1e-12 : (yj - yi)) +
                  xi);
      if (intersects) {
        inside = !inside;
      }
    }
    return inside;
  }

  TravelCity? _findVisitedCity(TravelCity city) {
    for (final TravelCity visited in _visitedCities) {
      if (visited.id != null && city.id != null && visited.id == city.id) {
        return visited;
      }
      if (_nameLooseMatch(visited.name, city.name)) {
        return visited;
      }
      if (city.adcodePrefix != null &&
          visited.adcodePrefix != null &&
          city.adcodePrefix == visited.adcodePrefix) {
        return visited;
      }
    }
    return null;
  }

  bool _isVisitedCity(TravelCity city) => _findVisitedCity(city) != null;

  bool _isVisitedRegion(ChinaGeoRegion region) {
    final String? adcode = region.adcode;
    if (adcode == null || adcode.isEmpty) {
      return false;
    }
    for (final TravelCity city in _visitedCities) {
      if (city.adcodePrefix != null &&
          city.adcodePrefix!.isNotEmpty &&
          adcode.startsWith(city.adcodePrefix!)) {
        return true;
      }
      if (region.name != null && _nameLooseMatch(region.name, city.name)) {
        return true;
      }
    }
    return false;
  }

  bool _isSelectedCity(ChinaGeoRegion region) {
    final String? selectedAdcode = _selectedCityAdcode;
    final String? regionAdcode = region.adcode;
    return selectedAdcode != null &&
        regionAdcode != null &&
        selectedAdcode == regionAdcode;
  }

  bool _isSelectedRegion(ChinaGeoRegion region) {
    return _isSelectedCity(region);
  }

  bool _isFocusedProvinceRegion(ChinaGeoRegion region) {
    final String? prefix = _provincePrefixFromAdcode(region.adcode);
    return _focusedProvincePrefix != null && prefix == _focusedProvincePrefix;
  }

  void _toggleSelectedCity(ChinaGeoRegion region) {
    final String? targetAdcode = region.adcode;
    if (targetAdcode == null || targetAdcode.isEmpty) {
      return;
    }
    final String? targetProvincePrefix =
        _provincePrefixFromAdcode(targetAdcode);
    setState(() {
      if (_selectedCityAdcode == targetAdcode) {
        _selectedCityAdcode = null;
        _focusedProvincePrefix = null;
      } else {
        _selectedCityAdcode = targetAdcode;
        _focusedProvincePrefix = targetProvincePrefix;
      }
    });
  }

  TravelCity _toTravelCity(ChinaGeoRegion region) {
    final String name = region.name ?? '未命名城市';
    final LatLng coordinate = region.center ??
        (region.points.isNotEmpty
            ? region.points.first
            : HomeMapCameraController.initialCenter);
    String? adcodePrefix;
    final String? adcode = region.adcode;
    if (adcode != null && adcode.length >= 4) {
      adcodePrefix = adcode.substring(0, 4);
    }
    return TravelCity(
      name: name,
      coordinate: coordinate,
      days: 0,
      photos: 0,
      adcodePrefix: adcodePrefix,
    );
  }

  void _selectRegionThenShowSheet(ChinaGeoRegion region) {
    _toggleSelectedCity(region);
    _showCityBottomSheet(_toTravelCity(region), delayToNextFrame: true);
  }

  Future<void> _showCityBottomSheet(
    TravelCity city, {
    bool delayToNextFrame = false,
  }) async {
    if (!mounted) {
      return;
    }
    if (delayToNextFrame) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) {
        return;
      }
    }
    final TravelCity? visitedRecord = _findVisitedCity(city);
    final bool isVisited = visitedRecord != null;
    await AppDialogs.actionBar<void>(
      context,
      title: visitedRecord?.name ?? city.name,
      actions: <Widget>[
        FilledButton(
          onPressed: () async {
            Navigator.of(context).pop();
            if (isVisited && visitedRecord != null) {
              await _openCityDetail(visitedRecord);
              return;
            }
            if (!await AuthGate.requireLogin(this.context)) {
              return;
            }
            try {
              final TravelCity saved = await _locations.ensureVisited(city);
              if (!mounted) {
                return;
              }
              await _openCityDetail(saved);
            } on LocationException catch (e) {
              if (!mounted) {
                return;
              }
              ScaffoldMessenger.of(this.context).showSnackBar(
                SnackBar(content: Text(e.message)),
              );
            }
          },
          style: AppDialogs.primaryButtonStyle,
          child: Text(isVisited ? '查看记忆' : '添加记忆'),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: () async {
            Navigator.of(context).pop();
            await _toggleWishlist(city);
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.primary,
            side: const BorderSide(color: AppTheme.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            _wishlistCityNames.contains(city.name) ? '移出想去' : '加入想去',
          ),
        ),
      ],
    );
  }

  String? _provincePrefixFromAdcode(String? adcode) {
    if (adcode == null || adcode.length < 2) {
      return null;
    }
    return adcode.substring(0, 2);
  }

  bool _isProvinceCapitalRegion(ChinaGeoRegion region) {
    final String? adcode = region.adcode;
    if (adcode == null || adcode.length < 6 || region.center == null) {
      return false;
    }
    if (region.level == 'city' && adcode.endsWith('0100')) {
      return true;
    }
    if (region.level == 'province' &&
        (adcode.startsWith('11') ||
            adcode.startsWith('12') ||
            adcode.startsWith('31') ||
            adcode.startsWith('50'))) {
      return true;
    }
    return false;
  }

  bool _isAlwaysVisibleRegion(String? adcode) {
    return adcode == '710000' || adcode == '460300';
  }

  bool _isSpecialMunicipalityOrSar(String? adcode) {
    return isSpecialMunicipalityOrSarAdcode(adcode);
  }

  String? _provinceNameFromAdcode(String? adcode) {
    if (adcode == null || adcode.length < 2) {
      return null;
    }
    return _provinceNamesByCodePrefix[adcode.substring(0, 2)];
  }

  Future<void> _loadChinaGeoJson() async {
    try {
      final List<ChinaGeoRegion> polygons =
          await ChinaGeoRepository.ensureLoaded();
      if (!mounted) {
        return;
      }
      setState(() {
        _chinaGeoPolygons = polygons;
        _hotRecommendPool = buildHotRecommendPool(polygons);
        _rebuildCityNameOptions();
      });
    } catch (_) {
      // Keep map usable even if local geojson is missing/corrupted.
    }
  }
}

enum _HomeDockPanel { none, hot, wishlist }

/// 底部 dock 城市列表：支持触摸/鼠标左右拖拽与滚轮横向滚动。
class _DockHorizontalScrollBehavior extends MaterialScrollBehavior {
  const _DockHorizontalScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
}

/// 底部 dock：上方列表 + 底栏 [热门] [+] [想去]。
class _HomeBottomDock extends StatefulWidget {
  const _HomeBottomDock({
    required this.hotCities,
    required this.wishlistCities,
    required this.filter,
    required this.viewedCityNames,
    required this.wishlistCityNames,
    required this.onCityTap,
    required this.onToggleWishlist,
    required this.onFilterChanged,
    required this.onAddTap,
  });

  final List<TravelCity> hotCities;
  final List<TravelCity> wishlistCities;
  final _RecommendFilter filter;
  final Set<String> viewedCityNames;
  final Set<String> wishlistCityNames;
  final ValueChanged<TravelCity> onCityTap;
  final ValueChanged<TravelCity> onToggleWishlist;
  final ValueChanged<_RecommendFilter> onFilterChanged;
  final VoidCallback onAddTap;

  @override
  State<_HomeBottomDock> createState() => _HomeBottomDockState();
}

class _HomeBottomDockState extends State<_HomeBottomDock> {
  _HomeDockPanel _panel = _HomeDockPanel.none;
  final ScrollController _listScrollController = ScrollController();

  static const BoxDecoration _panelDecoration = BoxDecoration(
    color: Color(0xF7FFFFFF),
    borderRadius: BorderRadius.all(Radius.circular(16)),
    border: Border.fromBorderSide(
      BorderSide(color: Color(0xFFD6E4F3)),
    ),
    boxShadow: <BoxShadow>[
      BoxShadow(
        color: Color(0x14000000),
        blurRadius: 16,
        offset: Offset(0, -2),
      ),
    ],
  );

  void _togglePanel(_HomeDockPanel target) {
    final _HomeDockPanel next = _panel == target ? _HomeDockPanel.none : target;
    setState(() {
      _panel = next;
    });
    if (_listScrollController.hasClients) {
      _listScrollController.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _listScrollController.dispose();
    super.dispose();
  }

  Widget _buildHorizontalCityList({
    required List<TravelCity> cities,
    required bool isHot,
  }) {
    return ScrollConfiguration(
      behavior: const _DockHorizontalScrollBehavior(),
      child: Listener(
        onPointerSignal: (PointerSignalEvent event) {
          if (event is! PointerScrollEvent ||
              !_listScrollController.hasClients) {
            return;
          }
          final double maxExtent =
              _listScrollController.position.maxScrollExtent;
          final double target = (_listScrollController.offset +
                  event.scrollDelta.dy +
                  event.scrollDelta.dx)
              .clamp(0.0, maxExtent);
          _listScrollController.jumpTo(target);
        },
        child: ListView.separated(
          controller: _listScrollController,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          clipBehavior: Clip.hardEdge,
          itemCount: cities.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (BuildContext context, int index) {
            final TravelCity city = cities[index];
            return _HotRecommendCityTile(
              city: city,
              viewed: widget.viewedCityNames.contains(city.name),
              wished: widget.wishlistCityNames.contains(city.name),
              subtitle: isHot ? null : '想去',
              onTap: () => widget.onCityTap(city),
              onLongPress: () => widget.onToggleWishlist(city),
            );
          },
        ),
      ),
    );
  }

  Widget _buildListPanel() {
    if (_panel == _HomeDockPanel.none) {
      return const SizedBox.shrink();
    }
    final bool isHot = _panel == _HomeDockPanel.hot;
    final List<TravelCity> cities =
        isHot ? widget.hotCities : widget.wishlistCities;

    final String panelTitle = isHot
        ? '${cities.length} 个待探索'
        : cities.isEmpty
            ? '还没有想去城市'
            : '${cities.length} 个想去';
    final String emptyHint = isHot ? '暂无热门推荐' : '长按推荐卡可加入想去';

    return DecoratedBox(
      decoration: _panelDecoration,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (isHot)
              Row(
                children: <Widget>[
                  Text(
                    panelTitle,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.blueGrey.shade600,
                    ),
                  ),
                  const Spacer(),
                  _RecommendFilterChip(
                    filter: widget.filter,
                    onChanged: widget.onFilterChanged,
                  ),
                ],
              )
            else
              Text(
                panelTitle,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.blueGrey.shade600,
                ),
              ),
            const SizedBox(height: 8),
            if (cities.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  emptyHint,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.blueGrey.shade500,
                  ),
                ),
              )
            else
              SizedBox(
                height: 76,
                child: _buildHorizontalCityList(
                  cities: cities,
                  isHot: isHot,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              child: _buildListPanel(),
            ),
            if (_panel != _HomeDockPanel.none) const SizedBox(height: 8),
            Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    _HomeDockTabButton(
                      icon: Icons.local_fire_department_outlined,
                      iconColor: Colors.orange.shade700,
                      label: '热门',
                      count: widget.hotCities.length,
                      selected: _panel == _HomeDockPanel.hot,
                      onTap: () => _togglePanel(_HomeDockPanel.hot),
                    ),
                    _HomeDockTabButton(
                      icon: Icons.bookmark_rounded,
                      iconColor: const Color(0xFF3E7FC2),
                      label: '想去',
                      count: widget.wishlistCities.length,
                      selected: _panel == _HomeDockPanel.wishlist,
                      onTap: () => _togglePanel(_HomeDockPanel.wishlist),
                    ),
                  ],
                ),
                _AddVisitedEntryButton(onTap: widget.onAddTap),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeDockTabButton extends StatelessWidget {
  const _HomeDockTabButton({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEFF6FF) : const Color(0xF7FFFFFF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  selected ? const Color(0xFF90CAF9) : const Color(0xFFD6E4F3),
              width: selected ? 1.5 : 1,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x0F000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2E3E4F),
                ),
              ),
              const SizedBox(width: 2),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: iconColor,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                selected
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_up_rounded,
                size: 18,
                color: const Color(0xFF5A6F85),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HotRecommendCityTile extends StatelessWidget {
  const _HotRecommendCityTile({
    required this.city,
    required this.viewed,
    required this.wished,
    required this.onTap,
    required this.onLongPress,
    this.subtitle,
  });

  final TravelCity city;
  final bool viewed;
  final bool wished;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final String? iconPath = cityIconAssetPathForName(city.name);
    final bool hasIcon = iconPath != null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          width: 104,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F8FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF90CAF9).withOpacity(0.8)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Row(
                children: <Widget>[
                  if (hasIcon) ...<Widget>[
                    CityIconThumbnail(cityName: city.name),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      city.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2E3E4F),
                      ),
                    ),
                  ),
                  if (wished)
                    const Icon(
                      Icons.bookmark_rounded,
                      size: 14,
                      color: Color(0xFF3E7FC2),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                subtitle ?? (viewed ? '已看过' : '去看看'),
                style: TextStyle(
                  fontSize: 11,
                  color: subtitle != null
                      ? const Color(0xFF3E7FC2)
                      : viewed
                          ? Colors.blueGrey.shade500
                          : const Color(0xFF3E7FC2),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecommendFilterChip extends StatelessWidget {
  const _RecommendFilterChip({
    required this.filter,
    required this.onChanged,
  });

  final _RecommendFilter filter;
  final ValueChanged<_RecommendFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final List<(_RecommendFilter, String)> items = <(_RecommendFilter, String)>[
      (_RecommendFilter.all, '全部'),
      (_RecommendFilter.nearby, '就近'),
      (_RecommendFilter.coastal, '沿海'),
    ];
    return PopupMenuButton<_RecommendFilter>(
      tooltip: '筛选推荐',
      onSelected: onChanged,
      itemBuilder: (_) => items
          .map(
            (item) => PopupMenuItem<_RecommendFilter>(
              value: item.$1,
              child: Row(
                children: <Widget>[
                  if (filter == item.$1)
                    const Icon(Icons.check_rounded, size: 14)
                  else
                    const SizedBox(width: 14),
                  const SizedBox(width: 6),
                  Text(item.$2),
                ],
              ),
            ),
          )
          .toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFB8D2EE)),
        ),
        child: Text(
          switch (filter) {
            _RecommendFilter.all => '全部',
            _RecommendFilter.nearby => '就近',
            _RecommendFilter.coastal => '沿海',
          },
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFF355470),
          ),
        ),
      ),
    );
  }
}

class _ProfileSummaryCard extends StatelessWidget {
  const _ProfileSummaryCard({
    required this.isLoggedIn,
    required this.isGuestPreview,
    this.displayName,
    this.avatarUrl,
    required this.cityCount,
    required this.photoCount,
    this.onProfileTap,
    this.onVisitedTap,
  });

  final bool isLoggedIn;
  final bool isGuestPreview;
  final String? displayName;
  final String? avatarUrl;
  final int cityCount;
  final int photoCount;
  final VoidCallback? onProfileTap;
  final VoidCallback? onVisitedTap;

  @override
  Widget build(BuildContext context) {
    final String title = isLoggedIn
        ? (displayName?.trim().isNotEmpty == true ? displayName!.trim() : '旅行者')
        : '游客预览';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xF7FFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isGuestPreview
              ? const Color(0xFFF2D8AA)
              : const Color(0xFFD6E4F3),
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onProfileTap,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    isLoggedIn
                        ? ProfileAvatar(
                            avatarUrl: avatarUrl,
                            displayName: title,
                            radius: 16,
                          )
                        : const CircleAvatar(
                            radius: 16,
                            backgroundColor: Color(0xFFFFF8E8),
                            child: Icon(
                              Icons.visibility_outlined,
                              size: 16,
                              color: Color(0xFF8B6914),
                            ),
                          ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Color(0xFF4A3A2A),
                          ),
                        ),
                        if (isGuestPreview)
                          const Text(
                            '登录同步真实足迹',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF8B6914),
                            ),
                          ),
                      ],
                    ),
                    if (isGuestPreview) ...<Widget>[
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.login_rounded,
                        size: 16,
                        color: Color(0xFF8B6914),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _ProfileStatChip(
            icon: Icons.location_on_rounded,
            iconColor: const Color(0xFFEB8A4A),
            value: '$cityCount',
            onTap: onVisitedTap,
          ),
          const SizedBox(width: 6),
          _ProfileStatChip(
            icon: Icons.photo_library_rounded,
            value: '$photoCount',
          ),
        ],
      ),
    );
  }
}

class _ProfileStatChip extends StatelessWidget {
  const _ProfileStatChip({
    required this.icon,
    required this.value,
    this.iconColor = const Color(0xFF5F7FA0),
    this.label,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String? label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget inner = Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color:
            onTap != null ? const Color(0xFFEFF6FF) : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color:
              onTap != null ? const Color(0xFFB8D2EE) : const Color(0xFFE8EAED),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 15, color: iconColor),
          const SizedBox(width: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              height: 1,
              color: Color(0xFF3E4B59),
            ),
          ),
          if (label != null) ...<Widget>[
            const SizedBox(width: 2),
            Text(
              label!,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6C737A),
              ),
            ),
          ],
          if (onTap != null)
            const Padding(
              padding: EdgeInsets.only(left: 2),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 14,
                color: Color(0xFF5F7FA0),
              ),
            ),
        ],
      ),
    );

    if (onTap == null) {
      return inner;
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: inner,
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1DF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF8A6646),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ZoomControls extends StatelessWidget {
  const _ZoomControls({
    required this.onZoomIn,
    required this.onZoomOut,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xF5FFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD6E4F3)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          IconButton(
            onPressed: onZoomIn,
            icon: const Icon(Icons.add_rounded),
            tooltip: '放大',
          ),
          const SizedBox(
            width: 34,
            child: Divider(height: 1),
          ),
          IconButton(
            onPressed: onZoomOut,
            icon: const Icon(Icons.remove_rounded),
            tooltip: '缩小',
          ),
        ],
      ),
    );
  }
}

class _RouteToggleButton extends StatelessWidget {
  const _RouteToggleButton({
    required this.showRoute,
    required this.onToggle,
  });

  final bool showRoute;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xF5FFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD6E4F3)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: TextButton.icon(
        onPressed: onToggle,
        icon: Icon(
          showRoute ? Icons.route_rounded : Icons.route_outlined,
          size: 16,
          color: const Color(0xFF355470),
        ),
        label: Text(
          showRoute ? '隐藏路线' : '显示路线',
          style: const TextStyle(
            color: Color(0xFF355470),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ZoomLevelBadge extends StatelessWidget {
  const _ZoomLevelBadge({required this.zoom});

  final double zoom;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.75,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xF2FFFFFF),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFD6E4F3)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            '缩放 ${zoom.toStringAsFixed(1)}x',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF4A5D6E),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddVisitedEntryButton extends StatelessWidget {
  const _AddVisitedEntryButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF3E7FC2),
      elevation: 6,
      shadowColor: const Color(0x403E7FC2),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: const SizedBox(
          width: 52,
          height: 52,
          child: Icon(
            Icons.add_rounded,
            size: 28,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _WishlistHintText extends StatelessWidget {
  const _WishlistHintText({
    required this.visible,
    required this.text,
  });

  final bool visible;
  final String text;

  @override
  Widget build(BuildContext context) {
    if (!visible) {
      return const SizedBox.shrink();
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xEFFFF8F0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFECCB9A)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFF7E5C38),
          ),
        ),
      ),
    );
  }
}

class _ResetViewButton extends StatelessWidget {
  const _ResetViewButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xF5FFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD6E4F3)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: IconButton(
        onPressed: onTap,
        tooltip: '回到全国',
        icon: const Icon(Icons.home_rounded, color: Color(0xFF355470)),
      ),
    );
  }
}

class _GuestSyncBanner extends StatelessWidget {
  const _GuestSyncBanner({
    required this.syncing,
    required this.onSync,
  });

  final bool syncing;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xF5FFF8F0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF2D8AA)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.cloud_sync_outlined,
              size: 16, color: Color(0xFF8A6646)),
          const SizedBox(width: 6),
          const Expanded(
            child: Text(
              '当前为演示地图，登录后保存并同步你的旅行记录',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6B563C),
              ),
            ),
          ),
          TextButton(
            onPressed: syncing ? null : onSync,
            child: Text(syncing ? '请稍候…' : '登录'),
          ),
        ],
      ),
    );
  }
}

enum _RecommendFilter {
  all,
  nearby,
  coastal,
}

class _AdminMatchResult {
  const _AdminMatchResult({
    required this.inputName,
    required this.displayCityName,
    required this.displayCenter,
    this.adcodePrefix,
  });

  final String inputName;
  final String displayCityName;
  final LatLng displayCenter;
  final String? adcodePrefix;
}
