import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../data/city_icon_assets.dart';
import '../data/city_name_utils.dart';
import '../data/hot_city_pool.dart';
import '../map/city_tap_resolver.dart';
import '../map/china_geo.dart';
import '../map/home_map_camera.dart';
import '../map/map_tap_event.dart';
import '../map/map_platform.dart';
import '../map/route_geometry.dart';
import '../map/travel_map_view.dart';
import '../config/api_config.dart';
import '../models/subscription_plan.dart';
import '../models/travel_city.dart';
import '../models/visited_records.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../utils/device_location.dart';
import '../utils/home_onboarding_prefs.dart';
import '../utils/viewed_recommended_prefs.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/city_lit_success_sheet.dart';
import '../widgets/home_map_tools_rail.dart';
import '../widgets/home_onboarding_overlay.dart';
import '../widgets/wishlist_sheet.dart';
import 'ai_city_recommend_page.dart';
import 'ai_voice_add_city_page.dart';
import 'city_detail_page.dart';
import 'city_info_page.dart';
import 'login_page.dart';
import 'my_profile_page.dart';
import 'travel_poster_page.dart';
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
  List<List<LatLng>> _animatedRouteSegments = <List<LatLng>>[];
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
  TravelCity? _selectedVisitedCity;
  String? _focusedProvincePrefix;
  bool _syncing = false;
  bool _showOnboarding = false;
  bool _onboardingResolved = false;
  /// 本页生命周期内是否已完成「定位自动点亮」检查。
  bool _autoLightChecked = false;
  bool _autoLightInFlight = false;
  /// 底部 Tab：0 地图 / 1 足迹 / 2 心愿 / 3 我的。
  int _homeTabIndex = 0;
  /// 足迹 / 心愿 / 我的：首次进入后再构建，减轻首页启动负担。
  bool _footprintTabBuilt = false;
  bool _wishlistTabBuilt = false;
  bool _profileTabBuilt = false;
  /// 专注模式：隐藏底部旅行总览 + AI 推荐，只留导航栏。默认开启。
  bool _focusMode = true;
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

  /// 地图搜索联想：已点亮优先，再补行政区名。
  List<String> get _mapSearchSuggestions {
    final LinkedHashSet<String> names = LinkedHashSet<String>();
    for (final TravelCity city in _visitedCities) {
      final String n = city.name.trim();
      if (n.isNotEmpty) {
        names.add(n);
      }
    }
    for (final String n in _cityNameOptions) {
      if (n.trim().isNotEmpty) {
        names.add(n.trim());
      }
    }
    return names.toList(growable: false);
  }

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
    _subscription.addListener(_onAuthOrLocationsChanged);
    _routeAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    _refreshRoutePoints();
    _initOnboarding();
    _loadViewedRecommended();
    HomeOnboardingPrefs.replayTicket.addListener(_onOnboardingReplay);
    unawaited(_loadChinaGeoJson());
  }

  void _onOnboardingReplay() {
    if (!mounted) {
      return;
    }
    // 先切回地图并退出专注，让底部总览参与布局，再弹出指引。
    setState(() {
      _homeTabIndex = 0;
      _focusMode = false;
      _showOnboarding = false;
      _onboardingResolved = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _homeTabIndex = 0;
        _focusMode = false;
        _showOnboarding = true;
      });
    });
  }

  Future<void> _loadViewedRecommended() async {
    final Set<String> names = await ViewedRecommendedPrefs.load();
    if (mounted) {
      setState(() => _viewedRecommendedCityNames.addAll(names));
    }
  }

  Future<void> _initOnboarding() async {
    final bool seen = await HomeOnboardingPrefs.hasSeen();
    if (!mounted) {
      return;
    }
    setState(() {
      _showOnboarding = !seen;
      _onboardingResolved = true;
      if (!seen) {
        _homeTabIndex = 0;
        _focusMode = false;
      }
    });
    if (seen) {
      unawaited(_maybeAutoLightCurrentCity());
    }
  }

  void _dismissOnboarding() {
    HomeOnboardingPrefs.markSeen();
    if (mounted) {
      setState(() {
        _showOnboarding = false;
        _focusMode = true;
      });
      unawaited(_maybeAutoLightCurrentCity());
    }
  }

  void _rebuildCityNameOptions() {
    final Set<String> names = <String>{};
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      final String? rawName = r.name;
      if (rawName == null || rawName.isEmpty) {
        continue;
      }
      if (r.level == 'city') {
        if (_isSpecialMunicipalityOrSar(r.adcode)) {
          continue;
        }
        final String display = normalizeCityDisplayName(rawName);
        if (display.isNotEmpty) {
          names.add(display);
        }
      } else if (r.level == 'district' && isCountyLevelAdminName(rawName)) {
        // 县 / 旗 / 自治县：保留官方名，并加入去后缀短名便于联想
        names.add(rawName);
        final String shortName = normalizeCityDisplayName(rawName);
        if (shortName.isNotEmpty) {
          names.add(shortName);
        }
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
    // 地点 refresh 自身也会触发本回调，勿在此再次 refresh，避免请求风暴
    if (!_autoLightChecked && !_autoLightInFlight) {
      unawaited(_maybeAutoLightCurrentCity());
    }
  }

  /// 轨迹线排序：有日期按 visitStartDate 升序；无日期排最后，按城市名。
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
    final List<LatLng> points = buildCurvedRoute(
      ordered.map((TravelCity e) => e.coordinate).toList(),
    );
    _animatedRouteSegments = points.length >= 2
        ? <List<LatLng>>[points]
        : <List<LatLng>>[];
    _replayRouteAnimation();
  }

  void _replayRouteAnimation() {
    if (!_showRoute ||
        !_animatedRouteSegments.any((List<LatLng> s) => s.length >= 2)) {
      if (_routeAnimationController.value != 1) {
        _routeAnimationController.value = 1;
      }
      return;
    }
    _routeAnimationController.forward(from: 0);
  }

  void _toggleRouteVisibility() {
    final bool next = !_showRoute;
    if (next) {
      // 先复位再显示，确保打开时一定重播动画
      _routeAnimationController.value = 0;
    } else {
      _routeAnimationController.stop();
    }
    setState(() {
      _showRoute = next;
    });
    if (next) {
      _replayRouteAnimation();
    }
  }

  @override
  void dispose() {
    HomeOnboardingPrefs.replayTicket.removeListener(_onOnboardingReplay);
    _auth.removeListener(_onAuthOrLocationsChanged);
    _locations.removeListener(_onAuthOrLocationsChanged);
    _subscription.removeListener(_onAuthOrLocationsChanged);
    _routeAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isLoggedIn = _auth.isLoggedIn;
    final bool isGuestPreview = !isLoggedIn;
    final List<TravelCity> displayVisitedCities = _visitedCities;

    final double tabBottomInset = _HomeBottomNavBar.contentBottomInset(context);
    final bool onMapTab = _homeTabIndex == 0;

    return Scaffold(
      backgroundColor: onMapTab ? Colors.transparent : AppTheme.surfaceMuted,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: IndexedStack(
              index: _homeTabIndex,
              sizing: StackFit.expand,
              children: <Widget>[
                _buildMapTab(
                  isGuestPreview: isGuestPreview,
                  displayVisitedCities: displayVisitedCities,
                ),
                _footprintTabBuilt
                    ? _HomeTabScaffold(
                        color: AppTheme.surfaceMuted,
                        bottomInset: tabBottomInset,
                        child: const VisitedCitiesPage(embeddedInTab: true),
                      )
                    : const SizedBox.shrink(),
                _wishlistTabBuilt
                    ? _HomeTabScaffold(
                        color: const Color(0xFFF2F4F7),
                        bottomInset: tabBottomInset,
                        child: WishlistSheet(
                          embedded: true,
                          cityNameOptions: _cityNameOptions,
                          onFocusCity: (TravelCity city) {
                            unawaited(_showCityBottomSheet(city));
                          },
                          onRemoveCity: _removeFromWishlist,
                          onAddCity: _addWishlistCityByName,
                          onAiRecommend: () {
                            unawaited(_openAiCityRecommend());
                          },
                        ),
                      )
                    : const SizedBox.shrink(),
                _profileTabBuilt
                    ? _HomeTabScaffold(
                        color: AppTheme.surfaceMuted,
                        bottomInset: tabBottomInset,
                        child: const MyProfilePage(embeddedInTab: true),
                      )
                    : const SizedBox.shrink(),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _HomeBottomDock(
              visitedCities: displayVisitedCities,
              showOverview: onMapTab && (!_focusMode || _showOnboarding),
              selectedTabIndex: _homeTabIndex,
              onFeaturedCityTap: _openCityDetail,
              onMapTap: () => unawaited(_selectHomeTab(0)),
              onListTap: () => unawaited(_selectHomeTab(1)),
              onCheckInTap: _showAddVisitedCityDialog,
              onWishlistTap: () => unawaited(_selectHomeTab(2)),
              onMineTap: () => unawaited(_selectHomeTab(3)),
              onAiRecommendTap: _openAiCityRecommend,
            ),
          ),
          if (_showOnboarding && onMapTab)
            Positioned.fill(
              child: HomeOnboardingOverlay(onDismiss: _dismissOnboarding),
            ),
        ],
      ),
    );
  }

  Widget _buildMapTab({
    required bool isGuestPreview,
    required List<TravelCity> displayVisitedCities,
  }) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: TravelMapView(
            camera: _mapCamera,
            routeSegments: _animatedRouteSegments,
            routeAnimation: _routeAnimationController,
            showRoute: _showRoute,
            // 点亮改由照片标记呈现，不再用行政区橙色填色。
            litAdcodes: const <String>{},
            litPolygons: const <ChinaGeoRegion>[],
            visitedCities: displayVisitedCities,
            selectedVisitedCity: _selectedVisitedCity,
            onVisitedMarkerTap: _onVisitedPhotoTap,
            onViewTravelogue: (TravelCity city) {
              unawaited(_openCityDetail(city));
            },
            onDismissSelectedVisited: () {
              if (_selectedVisitedCity != null) {
                setState(() => _selectedVisitedCity = null);
              }
            },
            onMapTap: _handleMapTap,
            onZoomChanged: (double zoom) {
              setState(() => _currentZoom = zoom);
            },
            // 仅原生高德叠层需要；WebView 用原生 Marker，不再每帧 setState。
            onCameraChanged: useAmapWebView
                ? null
                : () {
                    if (mounted) {
                      setState(() {});
                    }
                  },
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _HomeBrandHeader(
            cityNames: _mapSearchSuggestions,
            onSearchSubmitted: _onMapPlaceSearch,
          ),
        ),
        if (isGuestPreview)
          Positioned(
            left: 16,
            right: 16,
            top: MediaQuery.paddingOf(context).top + 118,
            child: _GuestSyncBanner(
              syncing: _syncing,
              onSync: _openLogin,
            ),
          ),
        Positioned(
          right: 16,
          top: 0,
          bottom: 0,
          child: Center(
            child: HomeMapToolsRail(
              showRoute: _showRoute,
              focusMode: _focusMode,
              onToggleRoute: _toggleRouteVisibility,
              onToggleFocus: () => setState(() => _focusMode = !_focusMode),
              onResetView: _resetMapView,
              onFocusMyLocation: _focusOnMyLocation,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _selectHomeTab(int index) async {
    if ((index == 1 || index == 2) && !_auth.isLoggedIn) {
      await _openLogin();
      if (!mounted || !_auth.isLoggedIn) {
        return;
      }
    }
    if (index == _homeTabIndex &&
        (index == 0 ||
            (index == 1 && _footprintTabBuilt) ||
            (index == 2 && _wishlistTabBuilt) ||
            (index == 3 && _profileTabBuilt))) {
      return;
    }
    if (index == 2 &&
        _cityNameOptions.isEmpty &&
        _chinaGeoPolygons.isEmpty) {
      unawaited(_loadChinaGeoJson());
    }
    setState(() {
      _homeTabIndex = index;
      if (index == 1) {
        _footprintTabBuilt = true;
      } else if (index == 2) {
        _wishlistTabBuilt = true;
      } else if (index == 3) {
        _profileTabBuilt = true;
      }
    });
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

  Future<void> _addWishlistCityByName(String cityName) async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    if (_chinaGeoPolygons.isEmpty) {
      await _loadChinaGeoJson();
    }
    final _AdminMatchResult? matched = _resolveAdminPlace(cityName);
    if (matched == null) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(
        context,
        '未找到「$cityName」。请输入地级市或县名',
      );
      return;
    }
    if (_wishlistCityNames.contains(matched.displayCityName)) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, '「${matched.displayCityName}」已在想去清单');
      return;
    }
    try {
      await _locations.create(
        name: matched.displayCityName,
        coordinate: matched.displayCenter,
        status: 'wishlist',
        adcodePrefix: matched.adcodePrefix,
      );
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, '已加入想去「${matched.displayCityName}」');
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, e.message);
    }
  }

  Future<void> _removeFromWishlist(TravelCity city) async {
    await _toggleWishlist(city);
  }

  Future<void> _showAddVisitedCityDialog() async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    if (_cityNameOptions.isEmpty && _chinaGeoPolygons.isEmpty) {
      await _loadChinaGeoJson();
    }
    if (!mounted) {
      return;
    }

    final String? mode = await AppDialogs.sheet<String>(
      context,
      title: '添加旅行记录',
      subtitle: '说一句，点亮一座城市',
      icon: Icons.add_location_alt_outlined,
      edgeToEdge: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _AddModeTile(
            icon: Icons.mic_none_rounded,
            title: '说一句添加',
            subtitle: '例如：去年国庆我和朋友去了成都，玩了4天',
            onTap: () => Navigator.pop(context, 'voice'),
          ),
          const SizedBox(height: 10),
          _AddModeTile(
            icon: Icons.edit_note_rounded,
            title: '文字描述整理',
            subtitle: '打一句话，交给 AI 整理城市与日期',
            onTap: () => Navigator.pop(context, 'text'),
          ),
        ],
      ),
    );

    if (!mounted || mode == null) {
      return;
    }
    if (mode == 'voice') {
      await _openAiVoiceAddCity(textOnly: false);
      return;
    }
    if (mode == 'text') {
      await _openAiVoiceAddCity(textOnly: true);
    }
  }

  Future<void> _openAiVoiceAddCity({required bool textOnly}) async {
    if (_cityNameOptions.isEmpty && _chinaGeoPolygons.isEmpty) {
      await _loadChinaGeoJson();
    }
    if (!mounted) {
      return;
    }
    final TravelCity? lit = await Navigator.of(context).push<TravelCity>(
      MaterialPageRoute<TravelCity>(
        builder: (_) => AiVoiceAddCityPage(
          cityNameOptions: _cityNameOptions,
          textOnly: textOnly,
          resolveCity: (String name) {
            final _AdminMatchResult? matched = _resolveAdminPlace(name);
            if (matched == null) {
              return null;
            }
            return (
              displayName: matched.displayCityName,
              center: matched.displayCenter,
              adcodePrefix: matched.adcodePrefix,
            );
          },
        ),
      ),
    );
    if (!mounted || lit == null) {
      return;
    }
    _onRecommendedCityTap(lit);
    await _presentLitSuccess(lit, messagePrefix: '语音点亮');
  }

  /// 本地 GeoJSON / 兜底表解析行政区。
  _AdminMatchResult? _resolveAdminPlace(String name) {
    final String input = name.trim();
    if (input.isEmpty) {
      return null;
    }
    _AdminMatchResult? matched = _matchToDisplayCity(input);
    matched ??= _matchByFallback(input);
    return matched;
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
    await Navigator.of(context).push<Object?>(
      MaterialPageRoute<Object?>(
        builder: (_) => CityDetailPage(city: toShow),
      ),
    );
    try {
      await _locations.refresh();
    } catch (_) {
      // 忽略刷新失败
    }
  }

  /// 从未点亮城市进入详情编辑；保存点亮后返回并展示成功弹窗。
  Future<void> _openCityDetailToCreateMemory(TravelCity city) async {
    final Object? result = await Navigator.of(context).push<Object?>(
      MaterialPageRoute<Object?>(
        builder: (_) => CityDetailPage(city: city),
      ),
    );
    try {
      await _locations.refresh();
    } catch (_) {
      // 忽略刷新失败
    }
    if (!mounted || result is! TravelCity) {
      return;
    }
    _onRecommendedCityTap(result);
    await _presentLitSuccess(result);
  }

  _AdminMatchResult? _matchByFallback(String input) {
    final String key = input.trim();
    final bool knownCounty = _countyToCityFallback.containsKey(key) ||
        _countyToCityFallback.containsKey('${key}县');
    if (!knownCounty) {
      return null;
    }

    final List<String> countyCandidates = <String>[
      key,
      if (!key.endsWith('县') && !key.endsWith('旗')) '${key}县',
    ];
    for (final String candidate in countyCandidates) {
      for (final ChinaGeoRegion r in _chinaGeoPolygons) {
        if (r.level == 'district' &&
            r.center != null &&
            r.name != null &&
            isCountyLevelAdminName(r.name!) &&
            _nameLooseMatch(r.name, candidate)) {
          return _AdminMatchResult(
            inputName: input,
            displayCityName: r.name!,
            displayCenter: r.center!,
            adcodePrefix: _adcodePrefixFromRegion(r),
          );
        }
      }
    }

    // 县级面缺失时，退化为所属地级市
    final String? mappedCity =
        _countyToCityFallback[key] ?? _countyToCityFallback['${key}县'];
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

    // 2) 匹配县 / 旗 / 自治县：直接使用县级（不再归并到市）
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      if (r.level == 'district' &&
          r.center != null &&
          r.name != null &&
          isCountyLevelAdminName(r.name!) &&
          _nameLooseMatch(r.name, input)) {
        return _AdminMatchResult(
          inputName: input,
          displayCityName: r.name!,
          displayCenter: r.center!,
          adcodePrefix: _adcodePrefixFromRegion(r),
        );
      }
    }

    // 3) 普通「区」仍归并到所属地级市
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      if (r.level == 'district' &&
          r.adcode != null &&
          r.adcode!.length >= 6 &&
          r.name != null &&
          !isCountyLevelAdminName(r.name!) &&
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

    // 4) 兜底：任意级别模糊匹配
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      if (r.center == null || r.name == null) {
        continue;
      }
      if (!_nameLooseMatch(r.name, input)) {
        continue;
      }
      if (r.level == 'city') {
        return _AdminMatchResult(
          inputName: input,
          displayCityName: r.name ?? input,
          displayCenter: r.center!,
          adcodePrefix: _adcodePrefixFromRegion(r),
        );
      }
      if (r.level == 'district' && isCountyLevelAdminName(r.name!)) {
        return _AdminMatchResult(
          inputName: input,
          displayCityName: r.name!,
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
    return null;
  }

  String? _adcodePrefixFromRegion(ChinaGeoRegion region) {
    final String? adcode = region.adcode;
    if (adcode == null || adcode.length < 4) {
      return null;
    }
    // 县级保留 6 位，便于只点亮该县面
    if (region.level == 'district' && adcode.length >= 6) {
      return adcode.substring(0, 6);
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

  Future<void> _onMapPlaceSearch(String raw) async {
    final String query = raw.trim();
    if (query.isEmpty) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();

    TravelCity? hit;
    for (final TravelCity city in _visitedCities) {
      if (_nameLooseMatch(city.name, query) || city.name.contains(query)) {
        hit = city;
        break;
      }
    }
    if (hit == null) {
      if (_chinaGeoPolygons.isEmpty) {
        await _loadChinaGeoJson();
      }
      final _AdminMatchResult? matched = _resolveAdminPlace(query);
      if (matched == null) {
        if (!mounted) {
          return;
        }
        AppDialogs.tip(context, '未找到「$query」');
        return;
      }
      hit = TravelCity(
        name: matched.displayCityName,
        coordinate: matched.displayCenter,
        days: 0,
        photos: 0,
        adcodePrefix: matched.adcodePrefix,
      );
      final TravelCity? visited = _findVisitedCity(hit);
      if (visited != null) {
        hit = visited;
      }
    }

    await _highlightCityOnMap(hit);
  }

  /// 聚焦城市并高亮地图上方主图标记（不切换取消选中）。
  Future<void> _highlightCityOnMap(TravelCity city) async {
    TravelCity selected = _findVisitedCity(city) ?? city;
    setState(() => _selectedVisitedCity = selected);

    final double targetZoom = _mapCamera.zoom < 6.2 ? 6.8 : _mapCamera.zoom;
    await _mapCamera.move(selected.coordinate, targetZoom);
    if (!mounted) {
      return;
    }
    setState(() => _currentZoom = targetZoom);

    if (selected.isPersisted &&
        (selected.companions.isEmpty ||
            selected.photoItems.isEmpty ||
            selected.visitStartDate == null)) {
      try {
        selected = await _locations.fetchDetail(selected.id!);
        if (!mounted) {
          return;
        }
        if (_selectedVisitedCity != null &&
            (_selectedVisitedCity!.id == selected.id ||
                _nameLooseMatch(_selectedVisitedCity!.name, selected.name))) {
          setState(() => _selectedVisitedCity = selected);
        }
      } catch (_) {
        // 详情失败仍保留列表摘要高亮
      }
    }
  }

  Future<void> _openAiCityRecommend() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AiCityRecommendPage(
          visited: _visitedCities,
          wishlist: List<TravelCity>.of(_locations.wishlist),
          onFocusCity: _onRecommendedCityTap,
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    try {
      await _locations.refresh();
    } catch (_) {}
    setState(() {});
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
      AppDialogs.tip(context, wasInList ? '已移出想去' : '已加入想去');
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, e.message);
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
      AppDialogs.tip(context, '已从云端同步旅行地点');
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _syncing = false;
      });
      AppDialogs.tip(context, e.message);
    }
  }

  void _resetMapView() {
    unawaited(
      _mapCamera.move(
        HomeMapCameraController.initialCenter,
        HomeMapCameraController.initialZoom,
      ),
    );
    setState(() {
      _currentZoom = HomeMapCameraController.initialZoom;
      _focusedProvincePrefix = null;
      _selectedCityAdcode = null;
      _selectedVisitedCity = null;
    });
  }

  Future<void> _focusOnMyLocation() async {
    try {
      final position = await getCurrentDevicePosition(context);
      final LatLng center = LatLng(position.latitude, position.longitude);
      const double zoom = 12;
      await _mapCamera.move(center, zoom);
      if (!mounted) {
        return;
      }
      setState(() {
        _currentZoom = zoom;
        _focusedProvincePrefix = null;
        _selectedCityAdcode = null;
        _selectedVisitedCity = null;
      });
    } on DeviceLocationException catch (e) {
      if (!mounted) {
        return;
      }
      final String message = e.message;
      final bool openSettings =
          message.contains('永久拒绝') || message.contains('系统设置');
      if (openSettings) {
        AppDialogs.tipWithAction(
          context,
          message: message,
          actionLabel: '去设置',
          onAction: openLocationSettings,
        );
      } else {
        AppDialogs.tip(context, message);
      }
    } catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, '定位失败，请稍后重试');
    }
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

  void _handleMapTap(MapTapEvent event) {
    if (_isTaiwanMapTap(event)) {
      _showTaiwanUnsupportedTip();
      return;
    }

    if (useAmapWebView) {
      final String? cityName = _resolveWebCityTapName(event);
      if (cityName != null) {
        unawaited(_openCityFromMapTap(
          TravelCity(
            name: cityName,
            coordinate: event.point,
            days: 0,
            photos: 0,
          ),
        ));
        return;
      }

      final double zoom = event.zoom ?? _mapCamera.zoom;
      final ({
        List<ChinaGeoRegion> cityRegions,
        List<ChinaGeoRegion> cityPolygons,
        List<ChinaGeoRegion> specialMunicipalityPolygons,
        Map<String, ChinaGeoRegion> specialMainCityAnchors,
      }) context = _cityTapContext();
      final ChinaGeoRegion? region = CityTapResolver.nearestRegion(
        point: event.point,
        zoom: zoom,
        cityRegions: context.cityRegions,
        cityPolygons: context.cityPolygons,
        specialMunicipalityPolygons: context.specialMunicipalityPolygons,
        specialMainCityAnchors: context.specialMainCityAnchors,
      );
      if (region != null) {
        _selectRegionThenShowSheet(region);
      } else {
        setState(() => _selectedVisitedCity = null);
      }
      return;
    }

    final double zoom = event.zoom ?? _mapCamera.zoom;
    final ({
      List<ChinaGeoRegion> cityRegions,
      List<ChinaGeoRegion> cityPolygons,
      List<ChinaGeoRegion> specialMunicipalityPolygons,
      Map<String, ChinaGeoRegion> specialMainCityAnchors,
    }) context = _cityTapContext();
    final ChinaGeoRegion? region = CityTapResolver.nearestRegion(
      point: event.point,
      zoom: zoom,
      cityRegions: context.cityRegions,
      cityPolygons: context.cityPolygons,
      specialMunicipalityPolygons: context.specialMunicipalityPolygons,
      specialMainCityAnchors: context.specialMainCityAnchors,
    );
    if (region != null) {
      _selectRegionThenShowSheet(region);
    } else {
      setState(() => _selectedVisitedCity = null);
    }
  }

  Future<void> _openCityFromMapTap(TravelCity city) async {
    final TravelCity? visited = _findVisitedCity(city);
    if (visited != null) {
      await _onVisitedPhotoTap(visited);
      return;
    }
    setState(() => _selectedVisitedCity = null);
    await _showCityBottomSheet(city, delayToNextFrame: true);
  }

  Future<void> _onVisitedPhotoTap(TravelCity city) async {
    final bool sameSelected = _selectedVisitedCity != null &&
        ((_selectedVisitedCity!.id != null &&
                city.id != null &&
                _selectedVisitedCity!.id == city.id) ||
            _nameLooseMatch(_selectedVisitedCity!.name, city.name));
    if (sameSelected) {
      setState(() => _selectedVisitedCity = null);
      return;
    }

    TravelCity selected = city;
    setState(() => _selectedVisitedCity = selected);

    final double targetZoom = _mapCamera.zoom < 6.2 ? 6.8 : _mapCamera.zoom;
    // 直接居中城市坐标，避免额外平移造成「点一下就偏移」的感觉。
    await _mapCamera.move(city.coordinate, targetZoom);
    if (!mounted) {
      return;
    }
    setState(() => _currentZoom = targetZoom);

    if (city.isPersisted &&
        (city.companions.isEmpty ||
            city.photoItems.isEmpty ||
            city.visitStartDate == null)) {
      try {
        selected = await _locations.fetchDetail(city.id!);
        if (!mounted) {
          return;
        }
        if (_selectedVisitedCity != null &&
            (_selectedVisitedCity!.id == city.id ||
                _nameLooseMatch(_selectedVisitedCity!.name, city.name))) {
          setState(() => _selectedVisitedCity = selected);
        }
      } catch (_) {
        // 详情拉取失败时仍展示列表摘要
      }
    }
  }

  /// 台湾省在 GeoJSON 仅有省级面、无地级市，点击需单独提示。
  bool _isTaiwanMapTap(MapTapEvent event) {
    final List<String?> nameHints = <String?>[
      event.hotspotName,
      event.regeocodeCity,
      event.regeocodeProvince,
      event.regeocodeDistrict,
    ];
    for (final String? raw in nameHints) {
      if (_isTaiwanPlaceName(raw)) {
        return true;
      }
    }
    return _isPointInTaiwanProvince(event.point);
  }

  bool _isTaiwanPlaceName(String? raw) {
    final String name = raw?.trim() ?? '';
    if (name.isEmpty) {
      return false;
    }
    return name.contains('台湾') || name.contains('台灣');
  }

  bool _isTaiwanAdcode(String? adcode) {
    return adcode != null && adcode.startsWith('71');
  }

  bool _isPointInTaiwanProvince(LatLng point) {
    for (final ChinaGeoRegion region in _chinaGeoPolygons) {
      if (!_isTaiwanAdcode(region.adcode) || region.points.length < 3) {
        continue;
      }
      if (geoPointInRing(point, region.points)) {
        return true;
      }
    }
    return false;
  }

  void _showTaiwanUnsupportedTip() {
    AppDialogs.alert(
      context,
      title: '暂不支持台湾地区',
      message: '当前版本暂不支持在台湾地区点亮城市或添加游记。\n\n'
          '台湾是中国不可分割的一部分。我们会持续完善全国足迹能力，敬请期待。',
    );
  }

  String? _resolveWebCityTapName(MapTapEvent event) {
    final double zoom = event.zoom ?? _mapCamera.zoom;

    // zoom 足够大时优先县级（高德底图才会显示县名；普通「区」仍不响应）
    if (zoom >= 7) {
      final String? county = _normalizeCountyAdminName(event.regeocodeDistrict);
      if (county != null) {
        return county;
      }
      final String? hotspotCounty = _normalizeCountyAdminName(event.hotspotName);
      if (hotspotCounty != null) {
        return hotspotCounty;
      }
    }

    final List<String?> candidates = <String?>[
      event.hotspotName,
      event.regeocodeCity,
      event.regeocodeProvince,
    ];
    for (final String? raw in candidates) {
      final String? resolved = _normalizeKnownCityName(raw);
      if (resolved != null) {
        return resolved;
      }
    }
    return null;
  }

  String? _normalizeCountyAdminName(String? rawName) {
    final String name = rawName?.trim() ?? '';
    if (name.isEmpty || !isCountyLevelAdminName(name)) {
      return null;
    }
    // 县名保留「县/旗」后缀，便于和地级市区分，也方便高德按县搜景点
    return name;
  }

  String? _normalizeKnownCityName(String? rawName) {
    final String name = rawName?.trim() ?? '';
    if (name.isEmpty || !isCityLevelAdminName(name)) {
      return null;
    }
    final String display = normalizeCityDisplayName(name);
    if (display.isEmpty) {
      return null;
    }
    if (_cityNameOptions.isEmpty) {
      return display;
    }
    if (_cityNameOptions.contains(display) ||
        _specialMainCityNames.containsValue(display)) {
      return display;
    }
    return null;
  }

  ({
    List<ChinaGeoRegion> cityRegions,
    List<ChinaGeoRegion> cityPolygons,
    List<ChinaGeoRegion> specialMunicipalityPolygons,
    Map<String, ChinaGeoRegion> specialMainCityAnchors,
  }) _cityTapContext() {
    final Map<String, ChinaGeoRegion> uniqueRegionsByAdcode =
        <String, ChinaGeoRegion>{};
    for (final ChinaGeoRegion region in _chinaGeoPolygons) {
      final String? adcode = region.adcode;
      if (adcode == null || adcode.isEmpty) {
        continue;
      }
      uniqueRegionsByAdcode.putIfAbsent(adcode, () => region);
    }
    final List<ChinaGeoRegion> cityRegions = uniqueRegionsByAdcode.values
        .where(
          (ChinaGeoRegion r) =>
              r.level == 'city' &&
              r.center != null &&
              !_isSpecialMunicipalityOrSar(r.adcode),
        )
        .toList();
    final List<ChinaGeoRegion> cityPolygons = _chinaGeoPolygons
        .where(
          (ChinaGeoRegion r) => r.level == 'city' && r.points.length >= 3,
        )
        .toList();
    final List<ChinaGeoRegion> specialMunicipalityPolygons = _chinaGeoPolygons
        .where(
          (ChinaGeoRegion r) =>
              r.level == 'district' &&
              r.points.length >= 3 &&
              _isSpecialMunicipalityOrSar(r.adcode),
        )
        .toList();
    final Map<String, ChinaGeoRegion> specialMainCityAnchors =
        _buildSpecialMainCityAnchors(uniqueRegionsByAdcode);
    return (
      cityRegions: cityRegions,
      cityPolygons: cityPolygons,
      specialMunicipalityPolygons: specialMunicipalityPolygons,
      specialMainCityAnchors: specialMainCityAnchors,
    );
  }

  Map<String, ChinaGeoRegion> _buildSpecialMainCityAnchors(
    Map<String, ChinaGeoRegion> uniqueRegionsByAdcode,
  ) {
    final Map<String, ChinaGeoRegion> anchors = <String, ChinaGeoRegion>{};
    for (final MapEntry<String, String> entry in _specialMainCityNames.entries) {
      double latSum = 0;
      double lngSum = 0;
      int count = 0;
      for (final ChinaGeoRegion region in uniqueRegionsByAdcode.values) {
        final String? adcode = region.adcode;
        final LatLng? center = region.center;
        if (center == null ||
            adcode == null ||
            adcode.length < 2 ||
            adcode.substring(0, 2) != entry.key) {
          continue;
        }
        latSum += center.latitude;
        lngSum += center.longitude;
        count++;
      }
      if (count == 0) {
        continue;
      }
      anchors[entry.key] = ChinaGeoRegion(
        points: const <LatLng>[],
        adcode: '${entry.key}0000',
        level: 'city',
        name: entry.value,
        center: LatLng(latSum / count, lngSum / count),
      );
    }
    return anchors;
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
    if (_isTaiwanAdcode(region.adcode) || _isTaiwanPlaceName(region.name)) {
      _showTaiwanUnsupportedTip();
      return;
    }
    _toggleSelectedCity(region);
    final TravelCity draft = _toTravelCity(region);
    final TravelCity? visited = _findVisitedCity(draft);
    if (visited != null) {
      unawaited(_onVisitedPhotoTap(visited));
      return;
    }
    setState(() => _selectedVisitedCity = null);
    _showCityBottomSheet(draft, delayToNextFrame: true);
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
    final TravelCity displayCity = visitedRecord ?? city;
    await CityInfoPage.open(
      context,
      city: displayCity,
      isVisited: isVisited,
      inWishlist: _wishlistCityNames.contains(city.name),
      onPrimary: () async {
        if (isVisited && visitedRecord != null) {
          await _openCityDetail(visitedRecord);
          return;
        }
        if (!await AuthGate.requireLogin(this.context)) {
          return;
        }
        await _openCityDetailToCreateMemory(city);
      },
      onWishlist: () async {
        final bool wasInList = _wishlistCityNames.contains(city.name);
        if (!await AuthGate.requireLogin(this.context)) {
          return false;
        }
        try {
          await _locations.toggleWishlist(city);
          if (!mounted) {
            return false;
          }
          AppDialogs.tip(
            this.context,
            wasInList ? '已移出想去' : '已加入想去',
          );
          return true;
        } on LocationException catch (e) {
          if (mounted) {
            AppDialogs.tip(this.context, e.message);
          }
          return false;
        }
      },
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
      unawaited(_maybeAutoLightCurrentCity());
    } catch (_) {
      // Keep map usable even if local geojson is missing/corrupted.
    }
  }

  /// 进入首页：按定位解析当前城市，若未点亮则自动点亮并提示。
  Future<void> _maybeAutoLightCurrentCity() async {
    if (!mounted ||
        _autoLightChecked ||
        _autoLightInFlight ||
        !_onboardingResolved ||
        _showOnboarding ||
        _chinaGeoPolygons.isEmpty ||
        !_auth.isLoggedIn) {
      return;
    }

    _autoLightInFlight = true;
    try {
      try {
        await _locations.refresh();
      } catch (_) {
        // 拉列表失败时仍用本地缓存判断
      }
      if (!mounted) {
        return;
      }

      LatLng? point;
      bool usedMock = false;
      final position = await tryGetCurrentDevicePosition();
      if (position != null) {
        point = LatLng(position.latitude, position.longitude);
      } else if (useAmapWebView) {
        // Windows 常无法授权定位：用杭州坐标做开发模拟，便于测点亮弹窗
        point = const LatLng(30.2741, 120.1551);
        usedMock = true;
      }
      if (!mounted || point == null) {
        _autoLightChecked = true;
        return;
      }

      await _lightCityAtPoint(
        point,
        skipIfAlreadyLit: true,
        messagePrefix: usedMock ? '（模拟定位）' : '',
      );
      _autoLightChecked = true;
    } on LocationException {
      _autoLightChecked = true;
    } catch (_) {
      _autoLightChecked = true;
    } finally {
      _autoLightInFlight = false;
    }
  }

  Future<void> _lightCityAtPoint(
    LatLng point, {
    required bool skipIfAlreadyLit,
    String messagePrefix = '',
  }) async {
    final ({
      List<ChinaGeoRegion> cityRegions,
      List<ChinaGeoRegion> cityPolygons,
      List<ChinaGeoRegion> specialMunicipalityPolygons,
      Map<String, ChinaGeoRegion> specialMainCityAnchors,
    }) tapContext = _cityTapContext();
    final ChinaGeoRegion? region = CityTapResolver.nearestRegion(
      point: point,
      zoom: 10,
      cityRegions: tapContext.cityRegions,
      cityPolygons: tapContext.cityPolygons,
      specialMunicipalityPolygons: tapContext.specialMunicipalityPolygons,
      specialMainCityAnchors: tapContext.specialMainCityAnchors,
    );
    if (region == null) {
      if (mounted) {
        AppDialogs.tip(context, '当前位置未匹配到城市，请放大地图后重试');
      }
      return;
    }

    TravelCity city = _toTravelCity(region);
    final String displayName = normalizeCityDisplayName(city.name);
    String? adcodePrefix = city.adcodePrefix;
    final String? adcode = region.adcode;
    if (adcode != null &&
        adcode.length >= 2 &&
        _isSpecialMunicipalityOrSar(adcode)) {
      adcodePrefix = adcode.substring(0, 2);
    }
    city = city.copyWith(
      name: displayName.isEmpty ? city.name : displayName,
      adcodePrefix: adcodePrefix,
    );

    if (skipIfAlreadyLit &&
        (_isVisitedCity(city) || _isVisitedRegion(region))) {
      return;
    }

    final TravelCity saved = await _locations.ensureVisited(city);
    if (!mounted) {
      return;
    }
    _onRecommendedCityTap(saved);
    await _presentLitSuccess(saved, messagePrefix: messagePrefix);
  }

  Future<void> _presentLitSuccess(
    TravelCity city, {
    String messagePrefix = '',
  }) async {
    if (!mounted) {
      return;
    }
    final CityLitSuccessAction? action = await CityLitSuccessSheet.show(
      context,
      city: city,
      litCityCount: _visitedCities.length,
      messagePrefix: messagePrefix,
    );
    if (!mounted || action == null) {
      return;
    }
    if (action == CityLitSuccessAction.viewFootprint) {
      unawaited(_selectHomeTab(1));
      return;
    }
    if (action == CityLitSuccessAction.share) {
      await _openLitSharePoster(city);
    }
  }

  Future<void> _openLitSharePoster(TravelCity city) async {
    final DateTime date = city.visitStartDate ?? DateTime.now();
    final String m = date.month.toString().padLeft(2, '0');
    final String d = date.day.toString().padLeft(2, '0');
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => TravelPosterPage(
          cityName: city.name,
          cityCoordinate: city.coordinate,
          dateRangeLabel: '${date.year}.$m.$d',
          thought: '已点亮${normalizeCityDisplayName(city.name)}',
          photos: city.photoItems,
          companions: city.companions,
          visitDate: city.visitStartDate ?? date,
          accessToken: _auth.accessToken,
        ),
      ),
    );
  }
}

/// 底部：旅行总览（含 AI 推荐）+ 悬浮导航栏。
class _HomeTabScaffold extends StatelessWidget {
  const _HomeTabScaffold({
    required this.color,
    required this.bottomInset,
    required this.child,
  });

  final Color color;
  final double bottomInset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: child,
      ),
    );
  }
}

class _HomeBottomDock extends StatelessWidget {
  const _HomeBottomDock({
    required this.visitedCities,
    required this.showOverview,
    required this.selectedTabIndex,
    required this.onFeaturedCityTap,
    required this.onMapTap,
    required this.onListTap,
    required this.onCheckInTap,
    required this.onWishlistTap,
    required this.onMineTap,
    required this.onAiRecommendTap,
  });

  final List<TravelCity> visitedCities;
  final bool showOverview;
  final int selectedTabIndex;
  final ValueChanged<TravelCity> onFeaturedCityTap;
  final VoidCallback onMapTap;
  final VoidCallback onListTap;
  final VoidCallback onCheckInTap;
  final VoidCallback onWishlistTap;
  final VoidCallback onMineTap;
  final VoidCallback onAiRecommendTap;

  @override
  Widget build(BuildContext context) {
    final TravelCity? featured = _latestVisitedCity(visitedCities);
    final VisitedOverview overview =
        VisitedOverview.fromCities(visitedCities);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: showOverview
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: _HomeOverviewPanel(
                    featuredCity: featured,
                    overview: overview,
                    visitedCount: visitedCities.length,
                    onOverviewTap: onListTap,
                    onFeaturedTap: featured == null
                        ? null
                        : () => onFeaturedCityTap(featured),
                    onAiRecommendTap: onAiRecommendTap,
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        _HomeBottomNavBar(
          selectedTabIndex: selectedTabIndex,
          onMapTap: onMapTap,
          onListTap: onListTap,
          onCheckInTap: onCheckInTap,
          onWishlistTap: onWishlistTap,
          onMineTap: onMineTap,
        ),
      ],
    );
  }
}

TravelCity? _latestVisitedCity(List<TravelCity> cities) {
  if (cities.isEmpty) {
    return null;
  }
  final List<TravelCity> dated = cities
      .where((TravelCity c) => c.visitStartDate != null)
      .toList()
    ..sort(
      (TravelCity a, TravelCity b) =>
          b.visitStartDate!.compareTo(a.visitStartDate!),
    );
  return dated.isNotEmpty ? dated.first : cities.first;
}

String _formatTripDateRange(DateTime? start, DateTime? end) {
  if (start == null) {
    return '';
  }
  String label(DateTime date) => '${date.month}月${date.day}日';
  if (end == null ||
      (start.year == end.year &&
          start.month == end.month &&
          start.day == end.day)) {
    return label(start);
  }
  return '${label(start)} - ${label(end)}';
}

LocationPhoto? _coverPhotoFor(TravelCity city) {
  for (final LocationPhoto photo in city.photoItems) {
    if (photo.isCover) {
      return photo;
    }
  }
  return city.photoItems.isNotEmpty ? city.photoItems.first : null;
}

/// 合并后的旅行总览：统计 + 最近旅行 + AI 推荐。
class _HomeOverviewPanel extends StatelessWidget {
  const _HomeOverviewPanel({
    required this.featuredCity,
    required this.overview,
    required this.visitedCount,
    required this.onOverviewTap,
    required this.onAiRecommendTap,
    this.onFeaturedTap,
  });

  final TravelCity? featuredCity;
  final VisitedOverview overview;
  final int visitedCount;
  final VoidCallback onOverviewTap;
  final VoidCallback onAiRecommendTap;
  final VoidCallback? onFeaturedTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Material(
            color: Colors.transparent,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOverviewTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 16, 8, 14),
                child: IntrinsicHeight(
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: _HomeOverviewStatCell(
                          value: '${overview.cityCount}',
                          label: '去过城市',
                        ),
                      ),
                      const VerticalDivider(
                        width: 1,
                        color: AppTheme.border,
                      ),
                      Expanded(
                        child: _HomeOverviewStatCell(
                          value: '${overview.photoCount}',
                          label: '张照片',
                        ),
                      ),
                      const VerticalDivider(
                        width: 1,
                        color: AppTheme.border,
                      ),
                      Expanded(
                        child: _HomeOverviewStatCell(
                          value: '${overview.totalVisitDays}',
                          label: '旅行天数',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1, color: AppTheme.border),
          featuredCity == null
              ? const _RecentTripEmptyRow()
              : _RecentTripRow(
                  city: featuredCity!,
                  onTap: onFeaturedTap,
                ),
          const Divider(height: 1, color: AppTheme.border),
          Material(
            color: Colors.transparent,
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onAiRecommendTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppTheme.accent.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.auto_awesome,
                        color: AppTheme.accent,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'AI 推荐下一站',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.title,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            visitedCount <= 0
                                ? '告诉小游你的偏好，发现下一段旅程'
                                : '根据你的 $visitedCount 座城市足迹推荐',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.subtitle,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeOverviewStatCell extends StatelessWidget {
  const _HomeOverviewStatCell({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppTheme.title,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.subtitle,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

class _RecentTripEmptyRow extends StatelessWidget {
  const _RecentTripEmptyRow();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          '暂无最近旅行，点击「打卡」开始记录',
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.subtitle,
            height: 1.4,
          ),
        ),
      ),
    );
  }
}

class _RecentTripRow extends StatelessWidget {
  const _RecentTripRow({
    required this.city,
    this.onTap,
  });

  final TravelCity city;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final String dateRange =
        _formatTripDateRange(city.visitStartDate, city.visitEndDate);

    final Widget content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  '最近一次：',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.muted,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        city.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.title,
                        ),
                      ),
                    ),
                    if (dateRange.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          dateRange,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.subtitle,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _RecentTripThumb(city: city),
        ],
      ),
    );

    if (onTap == null) {
      return content;
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
        child: content,
      ),
    );
  }
}

class _RecentTripThumb extends StatelessWidget {
  const _RecentTripThumb({required this.city});

  final TravelCity city;

  @override
  Widget build(BuildContext context) {
    final String? assetPath = cityIconAssetPathForName(city.name);
    final LocationPhoto? cover = _coverPhotoFor(city);
    final String? token = AuthService.instance.accessToken;

    Widget image;
    if (cover != null) {
      image = Image.network(
        ApiConfig.uri(cover.url).toString(),
        fit: BoxFit.cover,
        headers: <String, String>{
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
        errorBuilder: (_, __, ___) {
          if (assetPath != null) {
            return Image.asset(
              assetPath,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _placeholder(),
            );
          }
          return _placeholder();
        },
      );
    } else if (assetPath != null) {
      image = Image.asset(
        assetPath,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    } else {
      image = _placeholder();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 56,
        height: 40,
        child: image,
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      color: const Color(0xFFFFF8E8),
      alignment: Alignment.center,
      child: Icon(
        Icons.landscape_rounded,
        size: 22,
        color: Colors.brown.shade200,
      ),
    );
  }
}

class _HomeBottomNavBar extends StatelessWidget {
  const _HomeBottomNavBar({
    required this.selectedTabIndex,
    required this.onMapTap,
    required this.onListTap,
    required this.onCheckInTap,
    required this.onWishlistTap,
    required this.onMineTap,
  });

  final int selectedTabIndex;
  final VoidCallback onMapTap;
  final VoidCallback onListTap;
  final VoidCallback onCheckInTap;
  final VoidCallback onWishlistTap;
  final VoidCallback onMineTap;

  static const double _fabSize = 56;
  static const double _fabRing = 3;
  static const double _fabOuter = _fabSize + _fabRing * 2;
  /// FAB 沉入底栏的深度；越小按钮越高、与下方文字间距越大。
  static const double _fabOverlap = 28;
  static const double _fabRise = _fabOuter - _fabOverlap;
  static const double _barHeight = 64;
  static const double _topRadius = 20;
  static const Color _checkInColor = AppTheme.accent;

  /// 非地图 Tab 内容需预留的底部高度（底栏白底 + 安全区）。
  /// FAB 上探叠在内容之上，由页面底色填满空隙，避免透出黑底。
  static double contentBottomInset(BuildContext context) {
    return _barHeight + MediaQuery.paddingOf(context).bottom;
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final double stackHeight = _barHeight + bottomInset + _fabRise;

    return SizedBox(
      height: stackHeight,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: _barHeight + bottomInset,
              padding: EdgeInsets.only(bottom: bottomInset),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(_topRadius),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 14,
                    offset: Offset(0, -3),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _HomeBottomNavItem(
                        icon: Icons.map_outlined,
                        selectedIcon: Icons.map_rounded,
                        label: '地图',
                        selected: selectedTabIndex == 0,
                        onTap: onMapTap,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _HomeBottomNavItem(
                        icon: Icons.directions_walk_outlined,
                        selectedIcon: Icons.directions_walk_rounded,
                        label: '足迹',
                        selected: selectedTabIndex == 1,
                        onTap: onListTap,
                      ),
                    ),
                  ),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        '打卡',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: _HomeBottomNavBar._checkInColor,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _HomeBottomNavItem(
                        icon: Icons.favorite_border_rounded,
                        selectedIcon: Icons.favorite_rounded,
                        label: '心愿',
                        selected: selectedTabIndex == 2,
                        onTap: onWishlistTap,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _HomeBottomNavItem(
                        icon: Icons.person_outline_rounded,
                        selectedIcon: Icons.person_rounded,
                        label: '我的',
                        selected: selectedTabIndex == 3,
                        onTap: onMineTap,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: _barHeight + bottomInset - _fabOverlap,
            child: Center(
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                elevation: 0,
                child: InkWell(
                  onTap: onCheckInTap,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: _fabOuter,
                    height: _fabOuter,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: _checkInColor.withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                        const BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Container(
                      width: _fabSize,
                      height: _fabSize,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _checkInColor,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: const Icon(
                        Icons.photo_camera_rounded,
                        size: 26,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeBottomNavItem extends StatelessWidget {
  const _HomeBottomNavItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selectedIcon,
    this.selected = false,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final Color color =
        selected ? AppTheme.accent : AppTheme.subtitle;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              selected ? (selectedIcon ?? icon) : icon,
              size: 22,
              color: color,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeBrandHeader extends StatelessWidget {
  const _HomeBrandHeader({
    required this.cityNames,
    required this.onSearchSubmitted,
  });

  final List<String> cityNames;
  final ValueChanged<String> onSearchSubmitted;

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.paddingOf(context).top;

    return Material(
      color: Colors.transparent,
      child: ClipRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              border: Border(
                bottom: BorderSide(
                  color: Colors.white.withValues(alpha: 0.35),
                ),
              ),
            ),
            padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    ClipOval(
                      child: Image.asset(
                        'assets/app_icon.png',
                        width: 36,
                        height: 36,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 36,
                          height: 36,
                          color: AppTheme.primary,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.map_rounded,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      '自游记',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                        letterSpacing: 0.5,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Autocomplete<String>(
                  optionsBuilder: (TextEditingValue value) {
                    final String query = value.text.trim();
                    if (query.isEmpty) {
                      return const Iterable<String>.empty();
                    }
                    final String q = query.toLowerCase();
                    return cityNames.where((String name) {
                      final String n = name.toLowerCase();
                      return n.contains(q) || n.startsWith(q);
                    }).take(12);
                  },
                  onSelected: onSearchSubmitted,
                  fieldViewBuilder: (
                    BuildContext context,
                    TextEditingController fieldController,
                    FocusNode fieldFocusNode,
                    VoidCallback onFieldSubmitted,
                  ) {
                    return TextField(
                      controller: fieldController,
                      focusNode: fieldFocusNode,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (String v) => onSearchSubmitted(v),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.title,
                      ),
                      decoration: InputDecoration(
                        hintText: '搜索地图上的城市 / 县名',
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: Colors.grey.shade500,
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.92),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFFE8EAED)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFFE8EAED)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppTheme.accent,
                            width: 1.4,
                          ),
                        ),
                      ),
                    );
                  },
                  optionsViewBuilder: (
                    BuildContext context,
                    AutocompleteOnSelected<String> onSelected,
                    Iterable<String> options,
                  ) {
                    final List<String> list = options.toList();
                    if (list.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        elevation: 6,
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxHeight: 240,
                            minWidth: 280,
                          ),
                          child: ListView.separated(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            itemCount: list.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (BuildContext context, int index) {
                              final String name = list[index];
                              return ListTile(
                                dense: true,
                                leading: const Icon(
                                  Icons.location_on_outlined,
                                  size: 20,
                                  color: AppTheme.accent,
                                ),
                                title: Text(
                                  name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                onTap: () => onSelected(name),
                              );
                            },
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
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
        border: Border.all(color: AppTheme.border),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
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
          color: AppTheme.primary,
        ),
        label: Text(
          showRoute ? '隐藏路线' : '显示路线',
          style: const TextStyle(
            color: AppTheme.primary,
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
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            '缩放 ${zoom.toStringAsFixed(1)}x',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.subtitle,
            ),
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
        border: Border.all(color: AppTheme.primarySoftBorder),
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
        icon: const Icon(Icons.map_outlined, color: AppTheme.primary),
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
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.accent.withValues(alpha: 0.18),
            ),
            alignment: Alignment.center,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Icon(
                  Icons.map_outlined,
                  size: 22,
                  color: AppTheme.accent.withValues(alpha: 0.85),
                ),
                const Positioned(
                  right: 8,
                  top: 8,
                  child: Icon(
                    Icons.location_on_rounded,
                    size: 14,
                    color: AppTheme.title,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '· 当前为演示地图 ·',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.muted,
                    height: 1.2,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  '登录后保存并同步你的旅行记录',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.title,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: syncing ? null : onSync,
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.accent,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppTheme.accent.withValues(alpha: 0.45),
              disabledForegroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: const StadiumBorder(),
              elevation: 0,
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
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

class _AddModeTile extends StatelessWidget {
  const _AddModeTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppTheme.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.title,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: AppTheme.subtitle,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.subtitle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

