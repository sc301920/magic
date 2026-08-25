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
import '../services/amap_place_search_service.dart';
import '../services/feedback_inbox_service.dart';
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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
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
  /// 顶部品牌栏正文高度（不含状态栏），首帧估算；布局后按实测覆盖。
  static const double _mapTopBarBodyHeight = 110;
  double? _measuredMapHeaderHeight;
  final GlobalKey _mapHeaderKey = GlobalKey();
  /// 防止 hotspot + 逆地理连开两次城市详情。
  bool _cityInfoSheetBusy = false;
  List<String> _cityNameOptions = <String>[];
  final AuthService _auth = AuthService.instance;
  final LocationService _locations = LocationService.instance;
  final SubscriptionService _subscription = SubscriptionService.instance;
  final FeedbackInboxService _feedbackInbox = FeedbackInboxService.instance;
  /// 用于区分「刚登录」和改密/刷新资料等其它鉴权通知。
  late bool _wasLoggedIn;
  final Set<String> _viewedRecommendedCityNames = <String>{};
  _RecommendFilter _recommendFilter = _RecommendFilter.all;
  static const Map<String, String> _countyToCityFallback = <String, String>{
    '婺源': '上饶市',
    '婺源县': '上饶市',
    '平潭': '福州市',
    '平潭县': '福州市',
    '平潭综合实验区': '福州市',
    '武穴': '黄冈市',
    '武穴市': '黄冈市',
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

  Set<String> get _wishlistCityNames => _locations.displayWishlistNames;

  List<TravelCity> get _wishlistCitiesList => _locations.displayWishlist;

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
    WidgetsBinding.instance.addObserver(this);
    _wasLoggedIn = _auth.isLoggedIn;
    _auth.addListener(_onAuthOrLocationsChanged);
    _locations.addListener(_onAuthOrLocationsChanged);
    _subscription.addListener(_onAuthOrLocationsChanged);
    _feedbackInbox.addListener(_onFeedbackInboxChanged);
    if (_auth.isLoggedIn) {
      unawaited(_feedbackInbox.refresh());
    }
    _routeAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    _refreshRoutePoints();
    _initOnboarding();
    _loadViewedRecommended();
    HomeOnboardingPrefs.replayTicket.addListener(_onOnboardingReplay);
    // 延后解析 china.geojson，避免与首屏 WebView 抢内存导致真机闪退。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        if (mounted) {
          unawaited(_loadChinaGeoJson());
        }
      });
    });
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
        // 引导刚讲过总览，结束后先留着，方便用户对照着去点亮。
        _focusMode = false;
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
    final bool justLoggedIn = _auth.isLoggedIn && !_wasLoggedIn;
    if (!_auth.isLoggedIn) {
      _autoLightChecked = false;
    }
    _wasLoggedIn = _auth.isLoggedIn;
    setState(_refreshRoutePoints);
    // 地点 refresh 自身也会触发本回调，勿在此再次 refresh，避免请求风暴。
    // 改密会重新下发登录态，不能当成「刚登录」去自动点亮。
    if (justLoggedIn && !_autoLightChecked && !_autoLightInFlight) {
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
    WidgetsBinding.instance.removeObserver(this);
    HomeOnboardingPrefs.replayTicket.removeListener(_onOnboardingReplay);
    _auth.removeListener(_onAuthOrLocationsChanged);
    _locations.removeListener(_onAuthOrLocationsChanged);
    _subscription.removeListener(_onAuthOrLocationsChanged);
    _feedbackInbox.removeListener(_onFeedbackInboxChanged);
    _routeAnimationController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _feedbackInbox.onAppResumed();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _feedbackInbox.onAppPaused();
    }
  }

  void _onFeedbackInboxChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isLoggedIn = _auth.isLoggedIn;
    final bool isGuestPreview = !isLoggedIn;
    final List<TravelCity> displayVisitedCities = _visitedCities;

    final double tabBottomInset = _HomeBottomNavBar.contentBottomInset(context);
    final bool onMapTab = _homeTabIndex == 0;

    return Scaffold(
      backgroundColor: onMapTab ? Colors.white : AppTheme.surfaceMuted,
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
              showMineBadge: _feedbackInbox.hasUnread,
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
    final double mapTop = _measuredMapHeaderHeight ??
        (MediaQuery.paddingOf(context).top + _mapTopBarBodyHeight);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncMapHeaderHeight();
    });
    return Stack(
      children: <Widget>[
        // 顶栏后方白底，避免地图下移后透出黑/蓝色缝。
        const Positioned.fill(
          child: ColoredBox(color: Colors.white),
        ),
        Positioned(
          top: mapTop,
          left: 0,
          right: 0,
          bottom: 0,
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
              unawaited(_openCityFromMarker(city));
            },
            onDismissSelectedVisited: () {
              if (_selectedVisitedCity != null) {
                setState(() => _selectedVisitedCity = null);
              }
            },
            onMapTap: _handleMapTap,
            // WebView：切勿 setState，否则整树重建导致缩放闪白/像「重新加载」。
            onZoomChanged: (double zoom) {
              _currentZoom = zoom;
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
          child: KeyedSubtree(
            key: _mapHeaderKey,
            child: _HomeBrandHeader(
              resolveLocalOptions: _resolveLocalSearchOptions,
              fetchPoiSuggestions: _fetchPoiSearchSuggestions,
              onSearchPick: _onMapSearchPick,
            ),
          ),
        ),
        if (isGuestPreview) ...<Widget>[
          // 顶栏与登录条之间的间距用白底盖住，避免露出地图浅蓝。
          Positioned(
            top: mapTop,
            left: 0,
            right: 0,
            height: 6,
            child: const ColoredBox(color: Colors.white),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: mapTop + 6,
            child: _GuestSyncBanner(
              syncing: _syncing,
              onSync: _openLogin,
            ),
          ),
        ],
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

  void _syncMapHeaderHeight() {
    final BuildContext? headerContext = _mapHeaderKey.currentContext;
    if (headerContext == null) {
      return;
    }
    final double? height = headerContext.size?.height;
    if (height == null || height <= 0) {
      return;
    }
    if (_measuredMapHeaderHeight != null &&
        (_measuredMapHeaderHeight! - height).abs() < 0.5) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => _measuredMapHeaderHeight = height);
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
      // 已在「我的」时再点一次：仍刷新未读，避免角标与列表不同步
      if (index == 3 && _auth.isLoggedIn) {
        unawaited(_feedbackInbox.refresh());
      }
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
    if (index == 3 && _auth.isLoggedIn) {
      unawaited(_feedbackInbox.refresh());
    }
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
    final matched = await _resolvePlaceForRecord(cityName);
    if (matched == null) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(
        context,
        _searchNotFoundMessage(cityName),
      );
      return;
    }
    if (_wishlistCityNames.contains(matched.displayName)) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, '「${matched.displayName}」已在想去清单');
      return;
    }
    if (_locations.findVisitedMatch(
          name: matched.displayName,
          adcodePrefix: matched.adcodePrefix,
        ) !=
        null) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, '「${matched.displayName}」已经去过了，可在足迹中查看');
      return;
    }
    try {
      await _locations.create(
        name: matched.displayName,
        coordinate: matched.center,
        status: 'wishlist',
        adcodePrefix: matched.adcodePrefix,
      );
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, '已加入想去「${matched.displayName}」');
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
          resolveCity: _resolvePlaceForRecord,
        ),
      ),
    );
    if (!mounted || lit == null) {
      return;
    }
    _onRecommendedCityTap(lit);
    await _presentLitSuccess(lit, messagePrefix: '语音点亮');
  }

  /// 行政区 GeoJSON 优先；无匹配时高德 POI 兜底（语音/文字/想去清单共用）。
  Future<
      ({
        String displayName,
        LatLng center,
        String? adcodePrefix,
        String? locationHint,
      })?> _resolvePlaceForRecord(
    String name, {
    String? contextText,
  }) async {
    if (_chinaGeoPolygons.isEmpty) {
      await _loadChinaGeoJson();
    }
    final _AdminMatchResult? admin = _resolveAdminPlace(name);
    if (admin != null && _shouldPreferAdminOverPoi(name, contextText)) {
      return (
        displayName: admin.displayCityName,
        center: admin.displayCenter,
        adcodePrefix: admin.adcodePrefix,
        locationHint: null,
      );
    }
    final AmapPlaceHit? poi = await AmapPlaceSearchService.resolveBestMatch(
      AmapPlaceSearchService.normalizePlaceQuery(name, contextText: contextText),
      contextText: contextText,
      near: _mapCamera.center,
      cityLimit: _poiCityLimitForQuery(name),
    );
    if (poi != null) {
      final String displayName = poi.displayNameFor(
        name,
        contextText: contextText,
      );
      return (
        displayName: displayName,
        center: poi.location,
        adcodePrefix: null,
        locationHint: poi.subtitle,
      );
    }
    if (admin != null) {
      return (
        displayName: admin.displayCityName,
        center: admin.displayCenter,
        adcodePrefix: admin.adcodePrefix,
        locationHint: null,
      );
    }
    return null;
  }

  /// 原文明确提到具体小地名时，优先 POI 而非上级行政区。
  bool _shouldPreferAdminOverPoi(String name, String? contextText) {
    final String context = contextText?.replaceAll(RegExp(r'\s+'), '') ?? '';
    if (context.isEmpty) {
      return true;
    }
    final String key = name.trim();
    if (key.isEmpty) {
      return true;
    }
    if (context.contains(key)) {
      return false;
    }
    if (RegExp(r'(岛|景区|风景区|古镇|公园|博物馆|湾|滩|山|湖|寺|塔)$')
        .hasMatch(key)) {
      return false;
    }
    return true;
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

  _MapSearchOptions _resolveLocalSearchOptions(String raw) {
    final String query = raw.trim();
    if (query.isEmpty) {
      return _MapSearchOptions.empty;
    }
    final String q = query.toLowerCase();
    final List<String> matched = _mapSearchSuggestions
        .where((String name) {
          final String n = name.toLowerCase();
          return n.contains(q) || n.startsWith(q);
        })
        .toList(growable: true)
      ..sort(
        (String a, String b) {
          final bool aExact = _isExactLocalSearchMatch(a, query);
          final bool bExact = _isExactLocalSearchMatch(b, query);
          if (aExact != bExact) {
            return aExact ? -1 : 1;
          }
          if (a == query) {
            return -1;
          }
          if (b == query) {
            return 1;
          }
          return a.length.compareTo(b.length);
        },
      );
    final List<_MapSearchSuggestion> directSuggestions = matched
        .take(12)
        .map(
          (String name) => _MapSearchSuggestion(label: name),
        )
        .toList(growable: false);
    if (directSuggestions.isNotEmpty) {
      return _MapSearchOptions(
        suggestions: directSuggestions,
        parentFallback: false,
        query: query,
      );
    }
    final String? parent = _resolveParentCitySuggestion(query);
    if (parent != null) {
      return _MapSearchOptions(
        suggestions: <_MapSearchSuggestion>[
          _MapSearchSuggestion(
            label: parent,
            subtitle: '未找到「$query」，试试上一级城市',
          ),
        ],
        parentFallback: true,
        query: query,
      );
    }
    return _MapSearchOptions(
      suggestions: const <_MapSearchSuggestion>[],
      parentFallback: false,
      query: query,
      hintOnly: true,
    );
  }

  bool _isExactLocalSearchMatch(String label, String query) {
    final String q = query.trim();
    final String name = label.trim();
    if (q.isEmpty || name.isEmpty) {
      return false;
    }
    if (name == q) {
      return true;
    }
    final String n0 = name.replaceAll(
      RegExp(r'(特别行政区|自治区|市|县|区|盟|州)$'),
      '',
    );
    final String q0 = q.replaceAll(
      RegExp(r'(特别行政区|自治区|市|县|区|盟|州)$'),
      '',
    );
    return n0 == q0;
  }

  Future<List<_MapSearchSuggestion>> _fetchPoiSearchSuggestions(
    String raw,
  ) async {
    final String query = raw.trim();
    if (query.length < 2) {
      return const <_MapSearchSuggestion>[];
    }
    final String? cityLimit = _poiCityLimitForQuery(query);
    final List<AmapPlaceHit> hits = await AmapPlaceSearchService.suggestPlaces(
      query,
      near: _mapCamera.center,
      limit: 8,
      cityLimit: cityLimit,
    );
    return hits
        .map(
          (AmapPlaceHit hit) => _MapSearchSuggestion(
            label: hit.name,
            subtitle: hit.subtitle,
            draftCity: hit.toTravelCity(),
          ),
        )
        .toList(growable: false);
  }

  /// 本地行政区匹配时限定 POI 搜索城市，避免跨省同名干扰（如惠州平潭机场）。
  String? _poiCityLimitForQuery(String query) {
    final _AdminMatchResult? admin = _resolveAdminPlace(query);
    if (admin?.adcodePrefix != null && admin!.adcodePrefix!.length >= 4) {
      return admin.adcodePrefix!;
    }
    if (admin != null) {
      return normalizeCityDisplayName(admin.displayCityName);
    }
    final String? parent = _resolveParentCitySuggestion(query);
    if (parent != null) {
      return parent;
    }
    return null;
  }

  Future<void> _onMapSearchPick(String raw, {TravelCity? draft}) async {
    if (draft != null) {
      await _highlightCityOnMap(draft);
      return;
    }
    await _onMapPlaceSearch(raw);
  }

  String _searchNotFoundMessage(String query) {
    final String? parent = _resolveParentCitySuggestion(query);
    if (parent != null) {
      return '未找到「$query」，请尝试具体地名或在地图顶部搜索，也可搜上一级「$parent」';
    }
    return '未找到「$query」，请尝试具体地名（如涠洲岛、平潭）或在地图顶部搜索';
  }

  /// 搜索失败时建议用户改搜所属地级市。
  String? _resolveParentCitySuggestion(String input) {
    final String key = input.trim();
    if (key.isEmpty) {
      return null;
    }

    final String? mapped = _countyToCityFallback[key] ??
        _countyToCityFallback['${key}县'] ??
        _countyToCityFallback['${key}区'];
    if (mapped != null) {
      return normalizeCityDisplayName(mapped);
    }

    ChinaGeoRegion? best;
    int bestScore = -1;
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      if (r.level != 'district' || r.name == null || r.adcode == null) {
        continue;
      }
      final int score = _placeNameMatchScore(r.name!, key);
      if (score > bestScore) {
        bestScore = score;
        best = r;
      }
    }
    if (best != null && bestScore > 0) {
      final String? parent = _parentCityDisplayName(best);
      if (parent != null && !_nameLooseMatch(parent, key)) {
        return parent;
      }
    }
    return null;
  }

  String? _parentCityDisplayName(ChinaGeoRegion district) {
    final String? adcode = district.adcode;
    if (adcode == null || adcode.length < 6) {
      return null;
    }
    final String cityAdcode = '${adcode.substring(0, 4)}00';
    for (final ChinaGeoRegion r in _chinaGeoPolygons) {
      if (r.level == 'city' &&
          r.adcode == cityAdcode &&
          r.name != null &&
          r.name!.isNotEmpty) {
        return normalizeCityDisplayName(r.name!);
      }
    }
    return null;
  }

  int _placeNameMatchScore(String regionName, String query) {
    if (_nameLooseMatch(regionName, query)) {
      return 100;
    }
    final String shortName = normalizeCityDisplayName(regionName);
    final String q = query.replaceAll(
      RegExp(r'(省|市|区|县|自治州|自治县|特别行政区|旗)$'),
      '',
    );
    if (shortName.contains(q) || q.contains(shortName)) {
      return 60;
    }
    if (regionName.contains(query)) {
      return 40;
    }
    return 0;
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

  /// 地图标记气泡：已点亮城市进游记，未点亮城市进城市详情。
  Future<void> _openCityFromMarker(TravelCity city) async {
    final TravelCity? visited = _findVisitedCity(city);
    final TravelCity target = visited ?? city;
    if (target.hasTravelogue) {
      await _openCityDetail(target);
      return;
    }
    await _showCityBottomSheet(target);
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
    const double targetZoom = HomeMapCameraController.cityFocusZoom;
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
      final matched = await _resolvePlaceForRecord(query);
      if (matched == null) {
        if (!mounted) {
          return;
        }
        AppDialogs.tip(context, _searchNotFoundMessage(query));
        return;
      }
      final TravelCity resolved = TravelCity(
        name: matched.displayName,
        coordinate: matched.center,
        days: 0,
        photos: 0,
        adcodePrefix: matched.adcodePrefix,
      );
      hit = _findVisitedCity(resolved) ?? resolved;
    }

    await _highlightCityOnMap(hit);
  }

  /// 聚焦城市并高亮地图上方主图标记（不切换取消选中）。
  Future<void> _highlightCityOnMap(TravelCity city) async {
    TravelCity selected = _findVisitedCity(city) ?? city;
    setState(() => _selectedVisitedCity = selected);

    final bool placePoi = isPlacePoiRecord(selected);
    final double targetZoom = placePoi
        ? HomeMapCameraController.placeFocusZoom
        : (_mapCamera.zoom < HomeMapCameraController.cityFocusZoom
            ? HomeMapCameraController.cityFocusZoom
            : _mapCamera.zoom);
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
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AiCityRecommendPage(
          visited: _visitedCities,
          wishlist: List<TravelCity>.of(_locations.displayWishlist),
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

    final double zoom = event.zoom ?? _mapCamera.zoom;

    // 1. 县级 GeoJSON 面（最优先，避免误落上级市）
    if (zoom >= 6.5) {
      final ChinaGeoRegion? county = _countyDistrictAtPoint(event.point);
      if (county != null) {
        _selectRegionThenShowSheet(county);
        return;
      }
    }

    // 2. 点太小未命中面：高 zoom 吸附最近县中心（但不抢明显更近的市）
    if (zoom >= 7) {
      final ChinaGeoRegion? nearCounty =
          _nearestCountyRegionAtPoint(event.point, zoom);
      if (nearCounty != null &&
          _shouldPreferCountyRegion(
            point: event.point,
            county: nearCounty,
            zoom: zoom,
          )) {
        _selectRegionThenShowSheet(nearCounty);
        return;
      }
    }

    if (useAmapWebView) {
      final String? countyName = _resolveWebCountyTapName(event);
      if (countyName != null) {
        unawaited(_openCityFromMapTap(
          TravelCity(
            name: countyName,
            coordinate: event.point,
            days: 0,
            photos: 0,
          ),
        ));
        return;
      }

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
    }

    if (_trySelectCityAtPoint(event)) {
      return;
    }
    setState(() => _selectedVisitedCity = null);
    if (zoom >= 5.5) {
      _showMapTapSearchHint(zoom);
    }
  }

  void _showMapTapSearchHint(double zoom) {
    if (!mounted) {
      return;
    }
    final String message = zoom < 7
        ? '此处暂无法识别，请放大地图后再点，或在顶部搜索框输入地名'
        : '此处暂不支持点击识别，请在顶部搜索框输入具体地名（如涠洲岛、平潭）';
    AppDialogs.tip(context, message);
  }

  Future<void> _openCityFromMapTap(TravelCity city) async {
    final TravelCity? visited = _findVisitedCity(city);
    // 已点亮 / 未点亮都先在地图上弹出主图 + 名称卡片，样式一致。
    await _onVisitedPhotoTap(visited ?? city);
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

  String? _resolveWebCountyTapName(MapTapEvent event) {
    final double zoom = event.zoom ?? _mapCamera.zoom;
    if (zoom < 6.5) {
      return null;
    }
    final List<String?> candidates = <String?>[
      event.hotspotName,
      event.regeocodeDistrict,
    ];
    for (final String? raw in candidates) {
      final String? county = _normalizeCountyAdminName(raw);
      if (county != null) {
        return county;
      }
    }
    return null;
  }

  String? _resolveWebCityTapName(MapTapEvent event) {
    final double zoom = event.zoom ?? _mapCamera.zoom;

    // 高 zoom 仅响应底图上的市名热点，不用逆地理的「市」（易误落上级市）
    if (zoom >= 8) {
      return _normalizeKnownCityName(event.hotspotName);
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
    if (name.isEmpty) {
      return null;
    }
    if (isCountyLevelAdminName(name)) {
      return name;
    }
    final _AdminMatchResult? matched = _resolveAdminPlace(name);
    if (matched != null && isCountyLevelAdminName(matched.displayCityName)) {
      return matched.displayCityName;
    }
    return null;
  }

  /// 高 zoom 下用 GeoJSON 县级面匹配点击（如平潭等离岸县域）。
  ChinaGeoRegion? _countyDistrictAtPoint(LatLng point) {
    ChinaGeoRegion? best;
    double bestArea = double.infinity;
    for (final ChinaGeoRegion region in _chinaGeoPolygons) {
      if (region.level != 'district' ||
          region.points.length < 3 ||
          region.name == null ||
          region.name!.isEmpty) {
        continue;
      }
      if (!isCountyLevelAdminName(region.name!) &&
          !_isKnownCountyFallbackName(region.name!)) {
        continue;
      }
      if (!geoPointInRing(point, region.points)) {
        continue;
      }
      final double area = geoPolygonAreaSq(region.points);
      if (area < bestArea) {
        bestArea = area;
        best = region;
      }
    }
    return best;
  }

  bool _isKnownCountyFallbackName(String name) {
    if (_countyToCityFallback.containsKey(name.trim())) {
      return true;
    }
    for (final String key in _countyToCityFallback.keys) {
      if (_nameLooseMatch(name, key)) {
        return true;
      }
    }
    return false;
  }

  ChinaGeoRegion? _nearestCountyRegionAtPoint(LatLng point, double zoom) {
    const Distance distance = Distance();
    final double thresholdMeters = zoom >= 10
        ? 16000
        : zoom >= 8
            ? 26000
            : 38000;
    ChinaGeoRegion? nearest;
    double nearestMeters = double.infinity;

    for (final ChinaGeoRegion region in _chinaGeoPolygons) {
      if (region.level != 'district' ||
          region.center == null ||
          region.name == null ||
          region.name!.isEmpty) {
        continue;
      }
      if (!isCountyLevelAdminName(region.name!) &&
          !_isKnownCountyFallbackName(region.name!)) {
        continue;
      }
      final double meters =
          distance.as(LengthUnit.Meter, point, region.center!);
      if (meters <= thresholdMeters && meters < nearestMeters) {
        nearestMeters = meters;
        nearest = region;
      }
    }
    return nearest;
  }

  ChinaGeoRegion? _cityPolygonAtPoint(LatLng point) {
    final ({
      List<ChinaGeoRegion> cityRegions,
      List<ChinaGeoRegion> cityPolygons,
      List<ChinaGeoRegion> specialMunicipalityPolygons,
      Map<String, ChinaGeoRegion> specialMainCityAnchors,
    }) context = _cityTapContext();
    return CityTapResolver.nearestRegion(
      point: point,
      zoom: 8,
      cityRegions: context.cityRegions,
      cityPolygons: context.cityPolygons,
      specialMunicipalityPolygons: context.specialMunicipalityPolygons,
      specialMainCityAnchors: context.specialMainCityAnchors,
    );
  }

  bool _shouldPreferCountyRegion({
    required LatLng point,
    required ChinaGeoRegion county,
    required double zoom,
  }) {
    final LatLng? countyCenter = county.center;
    if (countyCenter == null) {
      return false;
    }
    const Distance distance = Distance();
    final double countyMeters =
        distance.as(LengthUnit.Meter, point, countyCenter);

    final ChinaGeoRegion? city = _cityPolygonAtPoint(point);
    if (city?.center == null) {
      return true;
    }
    final double cityMeters =
        distance.as(LengthUnit.Meter, point, city!.center!);

    // 县级中心明显更近，或 zoom 很大且县在合理范围内
    if (countyMeters < cityMeters * 0.82) {
      return true;
    }
    if (zoom >= 9 && countyMeters <= 22000 && countyMeters < cityMeters) {
      return true;
    }
    return false;
  }

  bool _trySelectCityAtPoint(MapTapEvent event) {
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
      return true;
    }
    return false;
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
    final bool poiSearch = isPlacePoiRecord(city);
    for (final TravelCity visited in _visitedCities) {
      if (visited.id != null && city.id != null && visited.id == city.id) {
        return visited;
      }
      if (_nameLooseMatch(visited.name, city.name)) {
        return visited;
      }
      if (!poiSearch &&
          city.adcodePrefix != null &&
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
    unawaited(_onVisitedPhotoTap(visited ?? draft));
  }

  Future<void> _showCityBottomSheet(
    TravelCity city, {
    bool delayToNextFrame = false,
  }) async {
    if (!mounted || _cityInfoSheetBusy) {
      return;
    }
    _cityInfoSheetBusy = true;
    try {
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
    } finally {
      _cityInfoSheetBusy = false;
    }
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
      final position = await tryGetCurrentDevicePosition();
      if (position != null) {
        point = LatLng(position.latitude, position.longitude);
      }
      if (!mounted || point == null) {
        _autoLightChecked = true;
        return;
      }

      await _lightCityAtPoint(
        point,
        skipIfAlreadyLit: true,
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
    this.showMineBadge = false,
  });

  final List<TravelCity> visitedCities;
  final bool showOverview;
  final int selectedTabIndex;
  final bool showMineBadge;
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
          showMineBadge: showMineBadge,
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
    this.showMineBadge = false,
  });

  final int selectedTabIndex;
  final bool showMineBadge;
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
                        showBadge: showMineBadge,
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
    this.showBadge = false,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool showBadge;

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
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Icon(
                  selected ? (selectedIcon ?? icon) : icon,
                  size: 22,
                  color: color,
                ),
                if (showBadge)
                  Positioned(
                    right: -3,
                    top: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFA5151),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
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

class _HomeBrandHeader extends StatefulWidget {
  const _HomeBrandHeader({
    required this.resolveLocalOptions,
    required this.fetchPoiSuggestions,
    required this.onSearchPick,
  });

  final _MapSearchOptions Function(String query) resolveLocalOptions;
  final Future<List<_MapSearchSuggestion>> Function(String query)
      fetchPoiSuggestions;
  final Future<void> Function(String label, {TravelCity? draft}) onSearchPick;

  @override
  State<_HomeBrandHeader> createState() => _HomeBrandHeaderState();
}

class _HomeBrandHeaderState extends State<_HomeBrandHeader> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  _MapSearchOptions _lastSearchOptions = _MapSearchOptions.empty;
  List<_MapSearchSuggestion> _poiSuggestions = const <_MapSearchSuggestion>[];
  bool _poiLoading = false;
  bool _suggestionsVisible = false;
  Timer? _poiDebounce;
  Timer? _hideSuggestionsTimer;
  int _poiEpoch = 0;
  String _activeQuery = '';
  bool _pickInFlight = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchTextChanged);
    _searchFocus.addListener(_onSearchFocusChanged);
  }

  @override
  void dispose() {
    _poiDebounce?.cancel();
    _hideSuggestionsTimer?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchFocusChanged() {
    if (_searchFocus.hasFocus) {
      _hideSuggestionsTimer?.cancel();
      setState(() => _suggestionsVisible = true);
      return;
    }
    // 延迟收起，否则点击下拉项时面板会先消失，导致 onTap 不触发。
    _hideSuggestionsTimer?.cancel();
    _hideSuggestionsTimer = Timer(const Duration(milliseconds: 220), () {
      if (!mounted || _searchFocus.hasFocus) {
        return;
      }
      setState(() => _suggestionsVisible = false);
    });
  }

  bool get _shouldShowSuggestions {
    return _searchController.text.trim().isNotEmpty &&
        (_searchFocus.hasFocus || _suggestionsVisible);
  }

  void _onSearchTextChanged() {
    final String query = _searchController.text;
    _schedulePoiFetch(query);
    setState(() {
      _lastSearchOptions = _mergeSearchOptions(query);
    });
  }

  void _schedulePoiFetch(String query) {
    _poiDebounce?.cancel();
    final String trimmed = query.trim();
    if (trimmed.length < 2) {
      setState(() {
        _poiSuggestions = const <_MapSearchSuggestion>[];
        _poiLoading = false;
        _activeQuery = trimmed;
        _lastSearchOptions = _mergeSearchOptions(query);
      });
      return;
    }
    _poiDebounce = Timer(const Duration(milliseconds: 320), () {
      unawaited(_loadPoiSuggestions(trimmed));
    });
  }

  Future<void> _loadPoiSuggestions(String query) async {
    final int epoch = ++_poiEpoch;
    setState(() {
      _poiLoading = true;
      _activeQuery = query;
      _lastSearchOptions = _mergeSearchOptions(_searchController.text);
    });
    final List<_MapSearchSuggestion> items =
        await widget.fetchPoiSuggestions(query);
    if (!mounted || epoch != _poiEpoch || _activeQuery != query) {
      return;
    }
    setState(() {
      _poiSuggestions = items;
      _poiLoading = false;
      _lastSearchOptions = _mergeSearchOptions(_searchController.text);
    });
  }

  _MapSearchOptions _mergeSearchOptions(String query) {
    final _MapSearchOptions local = widget.resolveLocalOptions(query);
    final String trimmed = query.trim();
    final LinkedHashMap<String, _MapSearchSuggestion> merged =
        LinkedHashMap<String, _MapSearchSuggestion>();

    final List<_MapSearchSuggestion> exactAdmin = <_MapSearchSuggestion>[];
    final List<_MapSearchSuggestion> otherLocal = <_MapSearchSuggestion>[];
    if (!local.parentFallback) {
      for (final _MapSearchSuggestion item in local.suggestions) {
        if (_isExactLocalSearchMatch(item.label, trimmed)) {
          exactAdmin.add(item);
        } else {
          otherLocal.add(item);
        }
      }
      exactAdmin.sort(
        (_MapSearchSuggestion a, _MapSearchSuggestion b) {
          if (a.label == trimmed) {
            return -1;
          }
          if (b.label == trimmed) {
            return 1;
          }
          return a.label.length.compareTo(b.label.length);
        },
      );
    }

    // 精确行政区（如搜「深圳」→ 深圳）最前 → POI → 其他本地 → 上级兜底最后。
    for (final _MapSearchSuggestion item in exactAdmin) {
      merged[item.label] = item;
    }
    for (final _MapSearchSuggestion item in _poiSuggestions) {
      merged.putIfAbsent(item.label, () => item);
    }
    for (final _MapSearchSuggestion item in otherLocal) {
      merged.putIfAbsent(item.label, () => item);
    }
    if (local.parentFallback) {
      for (final _MapSearchSuggestion item in local.suggestions) {
        merged[item.label] = item;
      }
    }

    if (merged.isNotEmpty) {
      return _MapSearchOptions(
        suggestions: merged.values.take(12).toList(growable: false),
        parentFallback: local.parentFallback &&
            _poiSuggestions.isEmpty &&
            exactAdmin.isEmpty &&
            merged.length == local.suggestions.length,
        query: trimmed,
        poiLoading: _poiLoading,
      );
    }
    if (_poiLoading) {
      return _MapSearchOptions(
        suggestions: const <_MapSearchSuggestion>[],
        parentFallback: false,
        query: query.trim(),
        poiLoading: true,
      );
    }
    return local;
  }

  bool _isExactLocalSearchMatch(String label, String query) {
    final String q = query.trim();
    final String name = label.trim();
    if (q.isEmpty || name.isEmpty) {
      return false;
    }
    if (name == q) {
      return true;
    }
    final String n0 = name.replaceAll(
      RegExp(r'(特别行政区|自治区|市|县|区|盟|州)$'),
      '',
    );
    final String q0 = q.replaceAll(
      RegExp(r'(特别行政区|自治区|市|县|区|盟|州)$'),
      '',
    );
    return n0 == q0;
  }

  _MapSearchSuggestion? _findSuggestion(String label) {
    for (final _MapSearchSuggestion item in _lastSearchOptions.suggestions) {
      if (item.label == label) {
        return item;
      }
    }
    return null;
  }

  void _pickSuggestion(_MapSearchSuggestion suggestion) {
    if (_pickInFlight) {
      return;
    }
    _pickInFlight = true;
    _hideSuggestionsTimer?.cancel();
    _searchController.text = suggestion.label;
    setState(() {
      _suggestionsVisible = false;
      _lastSearchOptions = _mergeSearchOptions(suggestion.label);
    });
    unawaited(
      widget.onSearchPick(
        suggestion.label,
        draft: suggestion.draftCity,
      ).whenComplete(() {
        if (mounted) {
          _pickInFlight = false;
        }
      }),
    );
    _searchFocus.unfocus();
  }

  void _submitSearch() {
    final String value = _searchController.text.trim();
    if (value.isEmpty) {
      return;
    }
    _hideSuggestionsTimer?.cancel();
    setState(() => _suggestionsVisible = false);
    _searchFocus.unfocus();
    final _MapSearchSuggestion? picked = _findSuggestion(value);
    unawaited(
      widget.onSearchPick(
        value,
        draft: picked?.draftCity,
      ),
    );
  }

  Widget _buildSuggestionsPanel() {
    final _MapSearchOptions opts = _lastSearchOptions;
    if (opts.suggestions.isEmpty) {
      if (!opts.poiLoading && !opts.hintOnly) {
        return const SizedBox.shrink();
      }
      return _SearchSuggestionsPanel(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: opts.poiLoading
              ? Row(
                  children: <Widget>[
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '正在搜索地点…',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                )
              : Text(
                  '未找到「${opts.query}」，请尝试搜索所属地级市或具体地点',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: Colors.grey.shade600,
                  ),
                ),
        ),
      );
    }

    return _SearchSuggestionsPanel(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 240),
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 4),
          shrinkWrap: true,
          itemCount: opts.suggestions.length,
          separatorBuilder: (_, __) => const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Divider(
              height: 1,
              thickness: 1,
              color: Color(0xFFF0F2F5),
            ),
          ),
          itemBuilder: (BuildContext context, int index) {
            final _MapSearchSuggestion suggestion = opts.suggestions[index];
            return _SearchSuggestionTile(
              name: suggestion.label,
              subtitle: suggestion.subtitle,
              onTap: () => _pickSuggestion(suggestion),
              onPointerDown: () => _pickSuggestion(suggestion),
            );
          },
        ),
      ),
    );
  }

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
                TextField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _submitSearch(),
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.title,
                  ),
                  decoration: InputDecoration(
                    hintText: '搜索城市或地点',
                    hintStyle: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade500,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: Colors.grey.shade500,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 42,
                      minHeight: 40,
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.96),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE8EAED)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE8EAED)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppTheme.accent,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
                if (_shouldShowSuggestions) _buildSuggestionsPanel(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchSuggestionsPanel extends StatelessWidget {
  const _SearchSuggestionsPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double panelWidth = MediaQuery.sizeOf(context).width - 32;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: SizedBox(
        width: panelWidth,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE8EAED)),
            boxShadow: AppTheme.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _MapSearchSuggestion {
  const _MapSearchSuggestion({
    required this.label,
    this.subtitle,
    this.draftCity,
  });

  final String label;
  final String? subtitle;
  final TravelCity? draftCity;
}

class _MapSearchOptions {
  const _MapSearchOptions({
    required this.suggestions,
    required this.parentFallback,
    required this.query,
    this.hintOnly = false,
    this.poiLoading = false,
  });

  /// Autocomplete 在 options 为空时不渲染下拉层，用占位 token 触发提示面板。
  static const String hintToken = '__map_search_hint__';

  final List<_MapSearchSuggestion> suggestions;
  final bool parentFallback;
  final String query;
  final bool hintOnly;
  final bool poiLoading;

  List<String> get itemLabels =>
      suggestions.map((_MapSearchSuggestion s) => s.label).toList(growable: false);

  static const _MapSearchOptions empty = _MapSearchOptions(
    suggestions: <_MapSearchSuggestion>[],
    parentFallback: false,
    query: '',
  );
}

class _SearchSuggestionTile extends StatefulWidget {
  const _SearchSuggestionTile({
    required this.name,
    required this.onTap,
    this.subtitle,
    this.onPointerDown,
  });

  final String name;
  final VoidCallback onTap;
  final String? subtitle;
  final VoidCallback? onPointerDown;

  @override
  State<_SearchSuggestionTile> createState() => _SearchSuggestionTileState();
}

class _SearchSuggestionTileState extends State<_SearchSuggestionTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => widget.onPointerDown?.call(),
        child: Material(
          color: _hovered ? const Color(0xFFF8F9FB) : Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.place_rounded,
                    size: 16,
                    color: AppTheme.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.title,
                          height: 1.2,
                        ),
                      ),
                      if (widget.subtitle != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  Icons.north_west_rounded,
                  size: 14,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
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
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.accent.withOpacity(0.16),
            ),
            alignment: Alignment.center,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Icon(
                  Icons.map_outlined,
                  size: 18,
                  color: AppTheme.accent.withOpacity(0.85),
                ),
                const Positioned(
                  right: 6,
                  top: 6,
                  child: Icon(
                    Icons.location_on_rounded,
                    size: 11,
                    color: AppTheme.title,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '· 当前为演示地图 ·',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.muted,
                    height: 1.2,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '登录后保存并同步你的旅行记录',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.title,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: syncing ? null : onSync,
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.accent,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppTheme.accent.withOpacity(0.45),
              disabledForegroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(0, 30),
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: const StadiumBorder(),
              elevation: 0,
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.1,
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

