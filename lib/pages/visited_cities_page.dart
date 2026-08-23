import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../data/city_icon_assets.dart';
import '../models/city_achievement.dart';
import '../models/travel_city.dart';
import '../models/visited_records.dart';
import '../services/achievement_service.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../utils/auth_gate.dart';
import '../widgets/app_dialogs.dart';
import 'city_detail_page.dart';
import 'login_page.dart';
import 'annual_journey_page.dart';

abstract final class _FootprintUi {
  static const Color border = Color(0xFFD0D7DE);
  static const Color divider = Color(0xFFC5CDD6);
  static const Color timelineLine = Color(0xFFD0D7DE);
  static const Color timelineDot = AppTheme.primary;
  static const Color titleBlue = AppTheme.primary;
  static const Color badgeBg = AppTheme.primarySoft;
  static const Color metaGray = Color(0xFF6C737A);
}

/// 足迹页：搜索、年度筛选、总览图表、按年分组的城市记录。
class VisitedCitiesPage extends StatefulWidget {
  const VisitedCitiesPage({
    super.key,
    this.embeddedInTab = false,
  });

  /// 作为首页底部 Tab 嵌入时隐藏「返回主页」，并去掉底部 SafeArea。
  final bool embeddedInTab;

  @override
  State<VisitedCitiesPage> createState() => _VisitedCitiesPageState();
}

class _VisitedCitiesPageState extends State<VisitedCitiesPage> {
  static const Color _pageBg = Color(0xFFF5F7FA);
  static const Color _primary = AppTheme.primary;
  static const int _pageSize = 15;

  final AuthService _auth = AuthService.instance;
  final LocationService _locations = LocationService.instance;
  final ScrollController _scrollController = ScrollController();
  final FocusNode _searchFocus = FocusNode();
  final TextEditingController _searchController = TextEditingController();

  VisitedOverview? _overview;
  final List<TravelCity> _items = <TravelCity>[];
  int? _filterYear;
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  String _keyword = '';

  static const List<Color> _thumbColors = <Color>[
    Color(0xFF9EC5E8),
    Color(0xFFFFD6B0),
    Color(0xFFC8E6C9),
    Color(0xFFD1C4E9),
    Color(0xFFB3E5FC),
    Color(0xFFFFCCBC),
  ];

  bool get _isGuestPreview => !_auth.isLoggedIn;

  /// 成就按累计点亮城市数计算（不受年份筛选影响）。
  int get _achievementCityCount {
    if (_isGuestPreview) {
      return TravelCity.demoVisited.length;
    }
    return _overview?.cityCount ?? 0;
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _auth.addListener(_onAuthChanged);
    _locations.addListener(_onLocationsChanged);
    AchievementService.instance.addListener(_onAchievementsChanged);
    // 先用首页已缓存的足迹填一屏，避免进入时空白→转圈→内容的闪烁
    _applyLocalCache();
    _reload(reset: true);
  }

  /// 同步填充：登录用 LocationService 缓存，游客用演示数据。
  void _applyLocalCache({bool notify = false}) {
    final List<TravelCity> all = _sortedCities(
      _isGuestPreview ? TravelCity.demoVisited : _locations.displayVisited,
    );
    if (all.isEmpty) {
      return;
    }
    final List<TravelCity> filtered = _filterCities(all);
    final VisitedOverview overview = VisitedOverview.fromCities(all);
    final int end = math.min(_pageSize, filtered.length);
    void apply() {
      _overview = overview;
      _items
        ..clear()
        ..addAll(filtered.take(end));
      _hasMore = end < filtered.length;
      _page = 0;
    }

    if (notify) {
      setState(apply);
    } else {
      apply();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    _auth.removeListener(_onAuthChanged);
    _locations.removeListener(_onLocationsChanged);
    AchievementService.instance.removeListener(_onAchievementsChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (mounted) {
      _reload(reset: true);
    }
  }

  void _onLocationsChanged() {
    if (!mounted || _isGuestPreview) {
      return;
    }
    _applyLocalCache(notify: true);
  }

  void _onAchievementsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// 分页接口可能略滞后于本地 create/update，首页需合并本地缓存避免闪没。
  List<TravelCity> _mergePageWithLocal(List<TravelCity> apiItems, {required int page}) {
    if (_isGuestPreview || page != 0) {
      return apiItems;
    }
    final Set<String?> seen =
        apiItems.map((TravelCity city) => city.id).toSet();
    final List<TravelCity> extras = <TravelCity>[];
    for (final TravelCity city in _locations.displayVisited) {
      final String? id = city.id;
      if (id == null || seen.contains(id)) {
        continue;
      }
      if (!_filterCities(<TravelCity>[city]).isEmpty) {
        extras.add(city);
        seen.add(id);
      }
    }
    if (extras.isEmpty) {
      return apiItems;
    }
    return _sortedCities(<TravelCity>[...apiItems, ...extras]);
  }

  /// 点亮后 overview 接口可能尚未统计到新城市，优先展示较新的本地汇总。
  VisitedOverview _preferNewerOverview(VisitedOverview api) {
    if (_isGuestPreview) {
      return api;
    }
    final VisitedOverview local = VisitedOverview.fromCities(
      _sortedCities(_locations.displayVisited),
    );
    if (local.cityCount > api.cityCount) {
      return local;
    }
    return api;
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _loading || _loadingMore || !_hasMore) {
      return;
    }
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 240) {
      _loadMore();
    }
  }

  List<TravelCity> _sortedCities(Iterable<TravelCity> source) {
    final List<TravelCity> all = List<TravelCity>.from(source);
    all.sort((TravelCity a, TravelCity b) {
      final DateTime? da = a.visitStartDate;
      final DateTime? db = b.visitStartDate;
      if (da == null && db == null) {
        return a.name.compareTo(b.name);
      }
      if (da == null) {
        return 1;
      }
      if (db == null) {
        return -1;
      }
      return db.compareTo(da);
    });
    return all;
  }

  List<TravelCity> _filterCities(List<TravelCity> source) {
    return source.where((TravelCity city) {
      final DateTime? d = city.visitStartDate;
      if (_filterYear != null && (d == null || d.year != _filterYear)) {
        return false;
      }
      if (_keyword.isNotEmpty &&
          !city.name.toLowerCase().contains(_keyword.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _reload({
    required bool reset,
    bool refreshOverview = true,
  }) async {
    if (_loading) {
      return;
    }
    // 已有内容时不先清空，等新数据到位再一次性替换，避免闪白/闪转圈
    final bool hadContent = _items.isNotEmpty || _overview != null;
    if (hadContent) {
      _loading = true;
      _error = null;
      if (reset) {
        _page = 0;
      }
    } else {
      setState(() {
        _loading = true;
        _error = null;
        if (reset) {
          _page = 0;
          _hasMore = true;
        }
      });
    }

    try {
      if (_isGuestPreview) {
        final List<TravelCity> allDemo =
            _sortedCities(TravelCity.demoVisited);
        final List<TravelCity> demo = _filterCities(allDemo);
        // 总览按全部足迹统计，不受当前筛选影响
        final VisitedOverview overview = VisitedOverview.fromCities(allDemo);
        final int end = math.min(_pageSize, demo.length);
        if (!mounted) {
          return;
        }
        setState(() {
          _overview = overview;
          _items
            ..clear()
            ..addAll(demo.take(end));
          _hasMore = end < demo.length;
          _page = 0;
          _loading = false;
        });
        return;
      }

      final VisitedOverview apiOverview =
          (!refreshOverview && _overview != null)
              ? _overview!
              : await _locations.fetchVisitedOverview();
      final VisitedOverview overview = _preferNewerOverview(apiOverview);
      final PagedLocations page = await _locations.fetchVisitedPage(
        page: 0,
        size: _pageSize,
        year: _filterYear,
        keyword: _keyword,
      );
      if (!mounted) {
        return;
      }
      final List<TravelCity> merged =
          _mergePageWithLocal(page.items, page: 0);
      final List<TravelCity> display = merged.take(_pageSize).toList();
      setState(() {
        _overview = overview;
        _items
          ..clear()
          ..addAll(display);
        _hasMore = page.hasMore || merged.length > _pageSize;
        _page = 0;
        _loading = false;
      });
      await _hydrateTimelineDetails();
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } finally {
      if (mounted && _loading) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) {
      return;
    }
    setState(() {
      _loadingMore = true;
    });

    try {
      final int nextPage = _page + 1;
      if (_isGuestPreview) {
        final List<TravelCity> demo =
            _filterCities(_sortedCities(TravelCity.demoVisited));
        final int start = nextPage * _pageSize;
        if (start >= demo.length) {
          if (!mounted) {
            return;
          }
          setState(() {
            _hasMore = false;
          });
          return;
        }
        final int end = math.min(start + _pageSize, demo.length);
        if (!mounted) {
          return;
        }
        setState(() {
          _items.addAll(demo.sublist(start, end));
          _hasMore = end < demo.length;
          _page = nextPage;
        });
        return;
      }

      final PagedLocations page = await _locations.fetchVisitedPage(
        page: nextPage,
        size: _pageSize,
        year: _filterYear,
        keyword: _keyword,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _items.addAll(page.items);
        _hasMore = page.hasMore;
        _page = nextPage;
      });
      await _hydrateTimelineDetails(
        startIndex: _items.length - page.items.length,
      );
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, e.message);
    } finally {
      if (mounted) {
        setState(() {
          _loadingMore = false;
        });
      }
    }
  }

  void _applyYearFilter(int? year) {
    if (_filterYear == year) {
      return;
    }
    setState(() {
      _filterYear = year;
    });
    _reload(reset: true, refreshOverview: false);
  }

  void _submitSearch(String value) {
    setState(() => _keyword = value.trim());
    _reload(reset: true, refreshOverview: false);
  }

  Future<void> _openLogin() async {
    await Navigator.of(context).push<dynamic>(
      MaterialPageRoute<dynamic>(builder: (_) => const LoginPage()),
    );
    if (!mounted) {
      return;
    }
    if (_auth.isLoggedIn) {
      try {
        await _locations.refresh();
      } catch (_) {}
      _reload(reset: true);
    }
  }

  void _openAnnualJourney() {
    final List<TravelCity> source = _items.isNotEmpty
        ? _items
        : (_isGuestPreview
            ? TravelCity.demoVisited
            : _locations.displayVisited);
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AnnualJourneyPage(
          cities: source,
          year: _filterYear ?? DateTime.now().year,
        ),
      ),
    );
  }

  Future<void> _hydrateTimelineDetails({int startIndex = 0}) async {
    if (_isGuestPreview || startIndex >= _items.length) {
      return;
    }

    // 列表页不并行拉全量详情（会打爆后端并触发 Token 刷新风暴）；
    // 仅用本地已缓存详情补齐伴行/感想，缺省等进入城市详情再加载。
    bool changed = false;
    for (int i = startIndex; i < _items.length; i++) {
      final TravelCity city = _items[i];
      if (city.id == null) {
        continue;
      }
      if (city.companions.isNotEmpty ||
          (city.thought?.trim().isNotEmpty ?? false)) {
        continue;
      }
      for (final TravelCity cached in _locations.visited) {
        if (cached.id == city.id &&
            (cached.companions.isNotEmpty ||
                (cached.thought?.trim().isNotEmpty ?? false))) {
          _items[i] = city.copyWith(
            companions: cached.companions.isEmpty
                ? city.companions
                : cached.companions,
            thought: city.thought ?? cached.thought,
            photoItems: city.photoItems.isEmpty
                ? cached.photoItems
                : city.photoItems,
          );
          changed = true;
          break;
        }
      }
    }
    if (changed && mounted) {
      setState(() {});
    }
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
        // 使用列表摘要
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
    if (_auth.isLoggedIn) {
      try {
        await _locations.refresh();
      } catch (_) {}
      _reload(reset: true);
    }
  }

  List<_YearSection> _groupItemsByYear() {
    final Map<int, List<TravelCity>> grouped = <int, List<TravelCity>>{};
    for (final TravelCity city in _items) {
      final int year = city.visitStartDate?.year ?? DateTime.now().year;
      grouped.putIfAbsent(year, () => <TravelCity>[]).add(city);
    }
    final List<int> years = grouped.keys.toList()
      ..sort((int a, int b) => b.compareTo(a));
    return years
        .map(
          (int year) => _YearSection(
            year: year,
            cities: grouped[year]!,
          ),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final List<_YearSection> sections = _groupItemsByYear();

    return Scaffold(
      backgroundColor: _pageBg,
      body: SafeArea(
        bottom: !widget.embeddedInTab,
        child: RefreshIndicator(
          onRefresh: () => _reload(reset: true),
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          if (!widget.embeddedInTab)
                            IconButton(
                              tooltip: '返回主页',
                              icon: const Icon(Icons.home_outlined),
                              iconSize: 28,
                              color: const Color(0xFF1A1C1E),
                              onPressed: () => Navigator.of(context).maybePop(),
                            )
                          else
                            const Padding(
                              padding: EdgeInsets.only(left: 12, top: 10, bottom: 10),
                              child: Text(
                                '足迹',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1A1C1E),
                                ),
                              ),
                            ),
                          const Spacer(),
                          IconButton(
                            tooltip: '分享年度旅程',
                            icon: const Icon(Icons.share_outlined),
                            iconSize: 24,
                            color: const Color(0xFF1A1C1E),
                            onPressed: _openAnnualJourney,
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
                        child: TextField(
                          controller: _searchController,
                          focusNode: _searchFocus,
                          decoration: InputDecoration(
                            hintText: '搜索已点亮的城市',
                            hintStyle: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 14,
                            ),
                            prefixIcon: Icon(
                              Icons.search,
                              color: Colors.grey.shade500,
                              size: 22,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 12,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(999),
                              borderSide: const BorderSide(
                                color: _FootprintUi.border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(999),
                              borderSide: const BorderSide(
                                color: _primary,
                                width: 1.5,
                              ),
                            ),
                          ),
                          onSubmitted: _submitSearch,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_isGuestPreview)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: _GuestBanner(onLogin: _openLogin),
                  ),
                ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: _FootprintAchievementTitle(
                          progress: resolveCityAchievement(_achievementCityCount),
                          overview: _overview,
                        ),
                      ),
                    ),
                    if (_overview != null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: _FootprintOverviewCard(overview: _overview!),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: _FootprintYearFilterBar(
                          overview: _overview,
                          filterYear: _filterYear,
                          onYearSelected: _applyYearFilter,
                        ),
                      ),
                    ),
                    if (_loading && _items.isEmpty)
                      const SliverFillRemaining(
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null && _items.isEmpty)
                      SliverFillRemaining(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(_error!, textAlign: TextAlign.center),
                                const SizedBox(height: 12),
                                if (_error!.contains('登录'))
                                  FilledButton(
                                    onPressed: _openLogin,
                                    child: const Text('重新登录'),
                                  )
                                else
                                  FilledButton(
                                    onPressed: () => _reload(reset: true),
                                    child: const Text('重试'),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (_items.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Icon(Icons.map_outlined,
                                  size: 56, color: Colors.grey.shade300),
                              const SizedBox(height: 12),
                              Text(
                                '该时段暂无城市记录',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (BuildContext context, int index) {
                              int cursor = 0;
                              for (final _YearSection section in sections) {
                                if (index == cursor) {
                                  return Padding(
                                    padding: const EdgeInsets.only(
                                      top: 12,
                                      bottom: 12,
                                    ),
                                    child: Text(
                                      '${section.year}',
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFFB8C4CE),
                                        height: 1.1,
                                      ),
                                    ),
                                  );
                                }
                                cursor++;
                                for (int i = 0; i < section.cities.length; i++) {
                                  if (index == cursor) {
                                    final TravelCity city = section.cities[i];
                                    return Padding(
                                      padding: EdgeInsets.only(
                                        bottom: i == section.cities.length - 1
                                            ? 4
                                            : 0,
                                      ),
                                      child: _FootprintTimelineEntry(
                                        city: city,
                                        isFirst: i == 0,
                                        isLast: i == section.cities.length - 1,
                                        accessToken: _auth.accessToken,
                                        thumbColor: _thumbColors[
                                            (cursor + i) %
                                                _thumbColors.length],
                                        onTap: () => _openCityDetail(city),
                                      ),
                                    );
                                  }
                                  cursor++;
                                }
                              }
                              if (_loadingMore) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 16),
                                  child: Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              return null;
                            },
                            childCount: _listItemCount(sections) +
                                (_loadingMore ? 1 : 0),
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ),
              ),
        ),
    );
  }

  int _listItemCount(List<_YearSection> sections) {
    int count = 0;
    for (final _YearSection section in sections) {
      count += 1 + section.cities.length;
    }
    return count;
  }
}

class _YearSection {
  const _YearSection({required this.year, required this.cities});

  final int year;
  final List<TravelCity> cities;
}

String _formatTripDate(TravelCity city) {
  final DateTime? start = city.visitStartDate;
  if (start == null) {
    return city.days > 0 ? '停留 ${city.days} 天' : '已点亮';
  }
  String two(int n) => n.toString().padLeft(2, '0');
  final String startLabel =
      '${start.year}.${two(start.month)}.${two(start.day)}';
  final DateTime? end = city.visitEndDate;
  if (end == null ||
      (start.year == end.year &&
          start.month == end.month &&
          start.day == end.day)) {
    return startLabel;
  }
  return '$startLabel - ${two(end.month)}.${two(end.day)}';
}

int _tripDayCount(TravelCity city) {
  final DateTime? start = city.visitStartDate;
  final DateTime? end = city.visitEndDate;
  if (start != null && end != null) {
    return end.difference(start).inDays + 1;
  }
  return city.days > 0 ? city.days : 1;
}

class _FootprintYearFilterBar extends StatelessWidget {
  const _FootprintYearFilterBar({
    required this.overview,
    required this.filterYear,
    required this.onYearSelected,
  });

  final VisitedOverview? overview;
  final int? filterYear;
  final ValueChanged<int?> onYearSelected;

  @override
  Widget build(BuildContext context) {
    final List<int> years = overview?.byYear.map((e) => e.year).toList() ??
        <int>[DateTime.now().year];

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: <Widget>[
          _FootprintFilterChip(
            label: '全部',
            selected: filterYear == null,
            onTap: () => onYearSelected(null),
          ),
          for (final int year in years) ...<Widget>[
            const SizedBox(width: 8),
            _FootprintFilterChip(
              label: '$year',
              selected: filterYear == year,
              onTap: () => onYearSelected(year),
            ),
          ],
        ],
      ),
    );
  }
}

class _FootprintFilterChip extends StatelessWidget {
  const _FootprintFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.accent
                : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? AppTheme.accent
                  : _FootprintUi.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : const Color(0xFF41474E),
            ),
          ),
        ),
      ),
    );
  }
}

class _FootprintOverviewCard extends StatelessWidget {
  const _FootprintOverviewCard({required this.overview});

  final VisitedOverview overview;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _FootprintStatCard(
            value: '${overview.cityCount}',
            label: '足迹城市',
            valueColor: AppTheme.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _FootprintStatCard(
            value: '${overview.photoCount}',
            label: '旅行照片',
            valueColor: AppTheme.primary,
          ),
        ),
      ],
    );
  }
}

class _FootprintStatCard extends StatelessWidget {
  const _FootprintStatCard({
    required this.value,
    required this.label,
    required this.valueColor,
  });

  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              height: 1.1,
              letterSpacing: -0.4,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }
}

/// 足迹成就称号卡：左侧等级信息 + 右侧足迹趋势。
class _FootprintAchievementTitle extends StatelessWidget {
  const _FootprintAchievementTitle({
    required this.progress,
    this.overview,
  });

  final CityAchievementProgress progress;
  final VisitedOverview? overview;

  @override
  Widget build(BuildContext context) {
    final int level = progress.current.level;
    final int currentXp = progress.cityCount;
    final int nextXp = progress.next?.minCities ?? progress.cityCount;
    final String xpLabel = progress.isMaxLevel
        ? '$currentXp 城 · 已满级'
        : '$currentXp / $nextXp 城';
    final String nextHint = progress.isMaxLevel
        ? '已解锁全部足迹成就'
        : '距下一级还差 ${progress.citiesToNext} 城';
    final List<VisitedYearBreakdown> trendPoints =
        _footprintTrendSeries(overview);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  '旅行等级',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF9AA3AE),
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _showAchievementWall(context),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFE8EAED)),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x0F000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.emoji_events_outlined,
                          size: 15,
                          color: Color(0xFF6B7280),
                        ),
                        SizedBox(width: 4),
                        Text(
                          '成就墙',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF4B5563),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'LV.$level',
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                        height: 1.05,
                        letterSpacing: -0.6,
                        color: AppTheme.title,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: AppTheme.title,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            progress.shareTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.title,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => _showFootprintTrendDetail(
                    context,
                    points: trendPoints,
                    overview: overview,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 132,
                    height: 78,
                    child: Stack(
                      children: <Widget>[
                        if (trendPoints.isNotEmpty)
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _YearTrendPainter(
                                points: trendPoints,
                                compact: true,
                              ),
                            ),
                          ),
                        const Positioned(
                          right: 0,
                          bottom: 0,
                          child: Text(
                            '足迹趋势',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF9AA3AE),
                            ),
                          ),
                        ),
                        const Positioned(
                          right: 0,
                          top: 0,
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: Color(0xFFB0B8C0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 8,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  const ColoredBox(color: Color(0xFFEEF1F5)),
                  FractionallySizedBox(
                    // 与文案「当前城数 / 下一级门槛」对齐，例如 3/5 → 60%。
                    widthFactor: progress.isMaxLevel
                        ? 1.0
                        : (currentXp / nextXp).clamp(0.0, 1.0),
                    alignment: Alignment.centerLeft,
                    child: const ColoredBox(color: AppTheme.accent),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  xpLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.subtitle,
                  ),
                ),
              ),
              Text(
                nextHint,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAchievementWall(BuildContext context) {
    AchievementService.instance.refreshFromServer();
    final int unlockedLevel = progress.current.level;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '成就墙',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '已点亮 ${progress.cityCount} 座城市',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.55,
                  child: ListenableBuilder(
                    listenable: AchievementService.instance,
                    builder: (BuildContext context, Widget? child) {
                      final List<CityAchievement> items =
                          AchievementService.instance.items;
                      return ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (BuildContext context, int index) {
                          final CityAchievement item = items[index];
                          final bool unlocked = item.level <= unlockedLevel;
                          return Container(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                            decoration: BoxDecoration(
                              color: unlocked
                                  ? AppTheme.primarySoft
                                  : const Color(0xFFF7F8FA),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: unlocked
                                    ? AppTheme.accent
                                    : const Color(0xFFE8EAED),
                                width: unlocked ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 42,
                                  height: 42,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: unlocked
                                        ? AppTheme.primary.withValues(alpha: 0.08)
                                        : const Color(0xFFECEFF3),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'Lv.${item.level}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: unlocked
                                          ? AppTheme.primary
                                          : const Color(0xFF9AA3AE),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        item.title,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: unlocked
                                              ? AppTheme.primary
                                              : const Color(0xFF9AA3AE),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.description,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: unlocked
                                              ? const Color(0xFF6B7280)
                                              : const Color(0xFFB0B7C0),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${item.minCities}城',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: unlocked
                                        ? AppTheme.primary
                                        : const Color(0xFFB0B7C0),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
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

List<VisitedYearBreakdown> _footprintTrendSeries(VisitedOverview? overview) {
  if (overview == null || overview.byYear.isEmpty) {
    return const <VisitedYearBreakdown>[];
  }
  final List<VisitedYearBreakdown> sorted =
      List<VisitedYearBreakdown>.from(overview.byYear)
        ..sort(
          (VisitedYearBreakdown a, VisitedYearBreakdown b) =>
              a.year.compareTo(b.year),
        );
  final int minYear = sorted.first.year;
  final int maxYear = math.max(sorted.last.year, DateTime.now().year);
  final int start = math.min(minYear, maxYear - 2);
  final Map<int, int> countByYear = <int, int>{
    for (final VisitedYearBreakdown e in sorted) e.year: e.cityCount,
  };
  return <VisitedYearBreakdown>[
    for (int y = start; y <= maxYear; y++)
      VisitedYearBreakdown(
        year: y,
        cityCount: countByYear[y] ?? 0,
        photoCount: 0,
      ),
  ];
}

void _showFootprintTrendDetail(
  BuildContext context, {
  required List<VisitedYearBreakdown> points,
  VisitedOverview? overview,
}) {
  if (points.isEmpty) {
    AppDialogs.tip(context, '暂无足迹趋势数据，点亮城市后即可查看');
    return;
  }

  final int totalCities = overview?.cityCount ??
      points.fold<int>(0, (int s, VisitedYearBreakdown e) => s + e.cityCount);
  final VisitedYearBreakdown peak = points.reduce(
    (VisitedYearBreakdown a, VisitedYearBreakdown b) =>
        a.cityCount >= b.cityCount ? a : b,
  );
  final int activeYears =
      points.where((VisitedYearBreakdown e) => e.cityCount > 0).length;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (BuildContext context) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5E7EB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '足迹趋势',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.title,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '按年份统计你点亮的城市数量',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _TrendStatChip(
                      label: '累计城市',
                      value: '$totalCities',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TrendStatChip(
                      label: '活跃年份',
                      value: '$activeYears',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TrendStatChip(
                      label: '高峰年',
                      value: '${peak.year}',
                      subValue: '${peak.cityCount} 城',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                height: 200,
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F8FA),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: CustomPaint(
                  painter: _YearTrendPainter(points: points),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '年份明细',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.title,
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.28,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: points.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int index) {
                    final VisitedYearBreakdown item =
                        points[points.length - 1 - index];
                    final bool isPeak = item.year == peak.year &&
                        item.cityCount == peak.cityCount &&
                        item.cityCount > 0;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isPeak
                            ? AppTheme.accent.withValues(alpha: 0.12)
                            : const Color(0xFFF7F8FA),
                        borderRadius: BorderRadius.circular(12),
                        border: isPeak
                            ? Border.all(color: AppTheme.accent, width: 1.2)
                            : null,
                      ),
                      child: Row(
                        children: <Widget>[
                          Text(
                            '${item.year}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.title,
                            ),
                          ),
                          if (isPeak) ...<Widget>[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.accent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                '高峰',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            '${item.cityCount} 座城市',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: item.cityCount > 0
                                  ? AppTheme.title
                                  : const Color(0xFF9AA3AE),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _TrendStatChip extends StatelessWidget {
  const _TrendStatChip({
    required this.label,
    required this.value,
    this.subValue,
  });

  final String label;
  final String value;
  final String? subValue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF9AA3AE),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.title,
              height: 1.1,
            ),
          ),
          if (subValue != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              subValue!,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.subtitle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _YearTrendPainter extends CustomPainter {
  _YearTrendPainter({
    required this.points,
    this.compact = false,
  });

  final List<VisitedYearBreakdown> points;
  final bool compact;

  Color get _line => compact ? const Color(0xFF6B7280) : AppTheme.primary;
  Color get _fillTop =>
      compact ? const Color(0x336B7280) : const Color(0x66111111);
  static const Color _fillBottom = Color(0x00FFFFFF);
  static const Color _axis = Color(0xFF9AA3AD);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) {
      return;
    }

    final double leftPad = compact ? 2 : 8;
    final double rightPad = compact ? 2 : 8;
    final double topPad = compact ? 6 : 22;
    final double bottomPad = compact ? 18 : 28;
    final double chartW = size.width - leftPad - rightPad;
    final double chartH = size.height - topPad - bottomPad;
    if (chartW <= 0 || chartH <= 0) {
      return;
    }

    final int maxCount = points
        .map((VisitedYearBreakdown e) => e.cityCount)
        .fold<int>(0, math.max);
    final double maxY = math.max(maxCount, 1).toDouble();

    Offset pointAt(int index, int count) {
      final double x = points.length == 1
          ? leftPad + chartW / 2
          : leftPad + chartW * (index / (points.length - 1));
      final double y = topPad + chartH * (1 - (count / maxY));
      return Offset(x, y);
    }

    final List<Offset> offsets = <Offset>[
      for (int i = 0; i < points.length; i++)
        pointAt(i, points[i].cityCount),
    ];

    final Path areaFill = Path()
      ..moveTo(offsets.first.dx, topPad + chartH)
      ..lineTo(offsets.first.dx, offsets.first.dy);
    _appendSmoothCurve(areaFill, offsets);
    areaFill
      ..lineTo(offsets.last.dx, topPad + chartH)
      ..close();

    final Paint fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[_fillTop, _fillBottom],
      ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));
    canvas.drawPath(areaFill, fillPaint);

    final Path line = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    _appendSmoothCurve(line, offsets);
    canvas.drawPath(
      line,
      Paint()
        ..color = _line
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 2.0 : 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    if (compact) {
      return;
    }

    final TextPainter yearTp = TextPainter(textDirection: TextDirection.ltr);
    final TextPainter valueTp = TextPainter(textDirection: TextDirection.ltr);

    for (int i = 0; i < points.length; i++) {
      final Offset o = offsets[i];
      final int count = points[i].cityCount;

      canvas.drawCircle(o, 5.5, Paint()..color = Colors.white);
      canvas.drawCircle(o, 4.2, Paint()..color = _line);

      valueTp.text = TextSpan(
        text: '$count',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _line,
        ),
      );
      valueTp.layout();
      valueTp.paint(
        canvas,
        Offset(o.dx - valueTp.width / 2, o.dy - valueTp.height - 8),
      );

      yearTp.text = TextSpan(
        text: '${points[i].year}',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: _axis,
        ),
      );
      yearTp.layout();
      yearTp.paint(
        canvas,
        Offset(
          o.dx - yearTp.width / 2,
          topPad + chartH + 10,
        ),
      );
    }
  }

  /// 用三次贝塞尔把折线点连成平滑曲线（当前 path 已在首点）。
  static void _appendSmoothCurve(Path path, List<Offset> points) {
    if (points.length < 2) {
      return;
    }
    if (points.length == 2) {
      path.lineTo(points[1].dx, points[1].dy);
      return;
    }
    for (int i = 0; i < points.length - 1; i++) {
      final Offset p0 = i == 0 ? points[i] : points[i - 1];
      final Offset p1 = points[i];
      final Offset p2 = points[i + 1];
      final Offset p3 =
          i + 2 < points.length ? points[i + 2] : points[i + 1];
      final Offset c1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
      );
      final Offset c2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
      );
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
  }

  @override
  bool shouldRepaint(covariant _YearTrendPainter oldDelegate) {
    if (oldDelegate.compact != compact ||
        oldDelegate.points.length != points.length) {
      return true;
    }
    for (int i = 0; i < points.length; i++) {
      if (oldDelegate.points[i].year != points[i].year ||
          oldDelegate.points[i].cityCount != points[i].cityCount) {
        return true;
      }
    }
    return false;
  }
}

class _FootprintTimelineEntry extends StatelessWidget {
  const _FootprintTimelineEntry({
    required this.city,
    required this.isFirst,
    required this.isLast,
    required this.thumbColor,
    required this.accessToken,
    required this.onTap,
  });

  final TravelCity city;
  final bool isFirst;
  final bool isLast;
  final Color thumbColor;
  final String? accessToken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DateTime anchor =
        city.visitStartDate ?? city.visitEndDate ?? DateTime.now();

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _FootprintTimelineAxis(
            month: anchor.month,
            day: anchor.day,
            drawTopLine: !isFirst,
            drawBottomLine: !isLast,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _FootprintTimelineCard(
                city: city,
                dateLabel: _formatTripDate(city),
                dayCount: _tripDayCount(city),
                thumbColor: thumbColor,
                accessToken: accessToken,
                onTap: onTap,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FootprintTimelineAxis extends StatelessWidget {
  const _FootprintTimelineAxis({
    required this.month,
    required this.day,
    required this.drawTopLine,
    required this.drawBottomLine,
  });

  final int month;
  final int day;
  final bool drawTopLine;
  final bool drawBottomLine;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 36,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    '$month月',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _VisitedCitiesPageState._primary,
                      height: 1.2,
                    ),
                  ),
                  Text(
                    '$day',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: _FootprintUi.titleBlue,
                      height: 1.05,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: CustomPaint(
              painter: _TimelineAxisPainter(
                drawTopLine: drawTopLine,
                drawBottomLine: drawBottomLine,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineAxisPainter extends CustomPainter {
  const _TimelineAxisPainter({
    required this.drawTopLine,
    required this.drawBottomLine,
  });

  final bool drawTopLine;
  final bool drawBottomLine;

  static const double _dotY = 22;
  static const double _dotRadius = 5;
  static const double _lineX = 7;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint linePaint = Paint()
      ..color = _FootprintUi.timelineLine
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    if (drawTopLine) {
      canvas.drawLine(
        const Offset(_lineX, 0),
        Offset(_lineX, _dotY - _dotRadius),
        linePaint,
      );
    }
    if (drawBottomLine) {
      canvas.drawLine(
        Offset(_lineX, _dotY + _dotRadius),
        Offset(_lineX, size.height),
        linePaint,
      );
    }

    canvas.drawCircle(
      const Offset(_lineX, _dotY),
      _dotRadius,
      Paint()..color = _FootprintUi.timelineDot,
    );
    canvas.drawCircle(
      const Offset(_lineX, _dotY),
      _dotRadius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _TimelineAxisPainter oldDelegate) {
    return oldDelegate.drawTopLine != drawTopLine ||
        oldDelegate.drawBottomLine != drawBottomLine;
  }
}

class _FootprintTimelineCard extends StatelessWidget {
  const _FootprintTimelineCard({
    required this.city,
    required this.dateLabel,
    required this.dayCount,
    required this.thumbColor,
    required this.accessToken,
    required this.onTap,
  });

  final TravelCity city;
  final String dateLabel;
  final int dayCount;
  final Color thumbColor;
  final String? accessToken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String? thought = city.thought?.trim();
    final bool showThought = thought != null && thought.isNotEmpty;
    final bool showPhotos = city.photos > 0 || city.photoItems.isNotEmpty;
    final bool showCompanions = city.companions.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        city.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: _FootprintUi.titleBlue,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            dateLabel,
                            style: const TextStyle(
                              fontSize: 12,
                              color: _FootprintUi.metaGray,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          _FootprintMetaBadge(label: '${dayCount}天'),
                          if (city.photos > 0)
                            _FootprintMetaBadge(
                              label: '${city.photos}张照片',
                              icon: Icons.photo_outlined,
                            ),
                        ],
                      ),
                      if (showPhotos) ...<Widget>[
                        const SizedBox(height: 12),
                        _FootprintPhotoStrip(
                          city: city,
                          thumbColor: thumbColor,
                          accessToken: accessToken,
                        ),
                      ],
                      if (showThought) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          thought,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: Color(0xFF41474E),
                          ),
                        ),
                      ],
                      if (showCompanions) ...<Widget>[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: city.companions
                              .map(
                                (String name) =>
                                    _FootprintCompanionTag(name: name),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 22,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FootprintMetaBadge extends StatelessWidget {
  const _FootprintMetaBadge({
    required this.label,
    this.icon,
  });

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _FootprintUi.badgeBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 12, color: _VisitedCitiesPageState._primary),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _VisitedCitiesPageState._primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FootprintCompanionTag extends StatelessWidget {
  const _FootprintCompanionTag({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.primarySoftBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.person_outline,
            size: 12,
            color: _VisitedCitiesPageState._primary.withValues(alpha: 0.85),
          ),
          const SizedBox(width: 4),
          Text(
            name,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _VisitedCitiesPageState._primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FootprintPhotoStrip extends StatelessWidget {
  const _FootprintPhotoStrip({
    required this.city,
    required this.thumbColor,
    required this.accessToken,
  });

  final TravelCity city;
  final Color thumbColor;
  final String? accessToken;

  @override
  Widget build(BuildContext context) {
    const double size = 56;
    const double gap = 8;
    const int maxCount = 3;

    final List<LocationPhoto> networkPhotos =
        city.photoItems.take(maxCount).toList();
    if (networkPhotos.isNotEmpty) {
      return Row(
        children: <Widget>[
          for (int i = 0; i < networkPhotos.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: gap),
            _FootprintPhotoThumb(
              size: size,
              color: thumbColor,
              photo: networkPhotos[i],
              accessToken: accessToken,
            ),
          ],
        ],
      );
    }

    final String? assetPath = cityIconAssetPathForName(city.name);
    final int count = math.min(maxCount, math.max(1, city.photos));
    return Row(
      children: <Widget>[
        for (int i = 0; i < count; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: gap),
          _FootprintPhotoThumb(
            size: size,
            color: thumbColor,
            assetPath: assetPath,
          ),
        ],
      ],
    );
  }
}

class _FootprintPhotoThumb extends StatelessWidget {
  const _FootprintPhotoThumb({
    required this.size,
    required this.color,
    this.photo,
    this.assetPath,
    this.accessToken,
  });

  final double size;
  final Color color;
  final LocationPhoto? photo;
  final String? assetPath;
  final String? accessToken;

  @override
  Widget build(BuildContext context) {
    Widget image;
    if (photo != null) {
      image = Image.network(
        ApiConfig.uri(photo!.url).toString(),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        headers: <String, String>{
          if (accessToken != null && accessToken!.isNotEmpty)
            'Authorization': 'Bearer $accessToken',
        },
        frameBuilder: (
          BuildContext context,
          Widget child,
          int? frame,
          bool wasSynchronouslyLoaded,
        ) {
          if (wasSynchronouslyLoaded || frame != null) {
            return child;
          }
          return _placeholder();
        },
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    } else if (assetPath != null) {
      image = Image.asset(assetPath!, fit: BoxFit.cover);
    } else {
      image = _placeholder();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(width: size, height: size, child: image),
    );
  }

  Widget _placeholder() {
    return Container(
      color: color,
      alignment: Alignment.center,
      child: const Icon(
        Icons.landscape_rounded,
        color: Colors.white,
        size: 24,
      ),
    );
  }
}

class _GuestBanner extends StatelessWidget {
  const _GuestBanner({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _FootprintUi.border),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.visibility_outlined,
              size: 18, color: Color(0xFF8B6914)),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              '当前为演示数据，登录后可保存真实足迹',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6B563C),
              ),
            ),
          ),
          TextButton(onPressed: onLogin, child: const Text('登录')),
        ],
      ),
    );
  }
}
