import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/travel_city.dart';
import '../models/visited_records.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../utils/auth_gate.dart';
import '../data/city_icon_assets.dart';
import '../widgets/city_icon_thumbnail.dart';
import 'city_detail_page.dart';
import 'login_page.dart';

/// 去过的城市记录：总览 + 年月筛选 + 滚动分页。
class VisitedCitiesPage extends StatefulWidget {
  const VisitedCitiesPage({super.key});

  @override
  State<VisitedCitiesPage> createState() => _VisitedCitiesPageState();
}

class _VisitedCitiesPageState extends State<VisitedCitiesPage> {
  static const Color _pageBg = Color(0xFFF2F3F5);
  static const Color _titleColor = Color(0xFF1A1C1E);
  static const int _pageSize = 15;

  final AuthService _auth = AuthService.instance;
  final LocationService _locations = LocationService.instance;
  final ScrollController _scrollController = ScrollController();

  VisitedOverview? _overview;
  final List<TravelCity> _items = <TravelCity>[];
  int? _filterYear;
  int? _filterMonth;
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  String _keyword = '';
  final TextEditingController _searchController = TextEditingController();

  static const List<Color> _thumbColors = <Color>[
    Color(0xFF9EC5E8),
    Color(0xFFFFD6B0),
    Color(0xFFC8E6C9),
    Color(0xFFD1C4E9),
    Color(0xFFB3E5FC),
    Color(0xFFFFCCBC),
  ];

  bool get _isGuestPreview => !_auth.isLoggedIn;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _auth.addListener(_onAuthChanged);
    _reload(reset: true);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (mounted) {
      _reload(reset: true);
    }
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

  List<TravelCity> _sortedDemoCities() {
    final List<TravelCity> all =
        List<TravelCity>.from(TravelCity.demoVisited);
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

  List<TravelCity> _filterDemoCities(List<TravelCity> source) {
    return source.where((TravelCity city) {
      final DateTime? d = city.visitStartDate;
      if (_filterYear != null && (d == null || d.year != _filterYear)) {
        return false;
      }
      if (_filterMonth != null && (d == null || d.month != _filterMonth)) {
        return false;
      }
      if (_keyword.isNotEmpty &&
          !city.name.toLowerCase().contains(_keyword.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _reload({required bool reset}) async {
    if (_loading) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _page = 0;
        _items.clear();
        _hasMore = true;
        _overview = null;
      }
    });

    try {
      if (_isGuestPreview) {
        final List<TravelCity> demo = _filterDemoCities(_sortedDemoCities());
        final VisitedOverview overview = VisitedOverview.fromCities(demo);
        final int end = math.min(_pageSize, demo.length);
        if (!mounted) {
          return;
        }
        setState(() {
          _overview = overview;
          _items.addAll(demo.take(end));
          _hasMore = end < demo.length;
          _page = 0;
        });
        return;
      }

      final VisitedOverview overview = await _locations.fetchVisitedOverview();
      final PagedLocations page = await _locations.fetchVisitedPage(
        page: 0,
        size: _pageSize,
        year: _filterYear,
        month: _filterMonth,
        keyword: _keyword,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _overview = overview;
        _items.addAll(page.items);
        _hasMore = page.hasMore;
        _page = 0;
      });
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = e.message;
      });
    } finally {
      if (mounted) {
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
        final List<TravelCity> demo = _filterDemoCities(_sortedDemoCities());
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
        month: _filterMonth,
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
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loadingMore = false;
        });
      }
    }
  }

  void _applyFilter({int? year, int? month}) {
    setState(() {
      _filterYear = year;
      _filterMonth = month;
    });
    _reload(reset: true);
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

  String _citySubtitle(TravelCity city) {
    if (city.visitStartDate != null) {
      final DateTime d = city.visitStartDate!;
      final String start =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      if (city.visitEndDate != null &&
          !_sameDay(city.visitStartDate!, city.visitEndDate!)) {
        final DateTime e = city.visitEndDate!;
        final String end =
            '${e.month.toString().padLeft(2, '0')}-${e.day.toString().padLeft(2, '0')}';
        return '$start 至 $end';
      }
      return start;
    }
    if (city.days > 0) {
      return '停留 ${city.days} 天 · ${city.photos} 张照片';
    }
    if (city.photos > 0) {
      return '${city.photos} 张照片';
    }
    return '已点亮';
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: _pageBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          '城市记录',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: _titleColor,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => _reload(reset: true),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            if (_isGuestPreview)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: _GuestBanner(onLogin: _openLogin),
                ),
              ),
            if (_overview != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: _OverviewCard(overview: _overview!),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: '搜索城市名',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (String value) {
                    setState(() => _keyword = value.trim());
                    _reload(reset: true);
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _YearMonthFilterBar(
                  overview: _overview,
                  filterYear: _filterYear,
                  filterMonth: _filterMonth,
                  onFilterChanged: _applyFilter,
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
                            fontSize: 15, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (BuildContext context, int index) {
                      if (index >= _items.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      }
                      final TravelCity city = _items[index];
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: index == _items.length - 1 ? 0 : 10,
                        ),
                        child: _CityRecordRow(
                          city: city,
                          subtitle: _citySubtitle(city),
                          thumbColor: _thumbColors[index % _thumbColors.length],
                          onTap: () => _openCityDetail(city),
                        ),
                      );
                    },
                    childCount: _items.length + (_loadingMore ? 1 : 0),
                  ),
                ),
              ),
          ],
        ),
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
        border: Border.all(color: const Color(0xFFF2D8AA)),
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

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.overview});

  final VisitedOverview overview;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8EAED)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '总览',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1A1C1E),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _OverviewStat(
                  icon: Icons.location_on_rounded,
                  iconColor: const Color(0xFFEB8A4A),
                  value: '${overview.cityCount}',
                  label: '城市',
                ),
              ),
              Expanded(
                child: _OverviewStat(
                  icon: Icons.photo_library_outlined,
                  value: '${overview.photoCount}',
                  label: '照片',
                ),
              ),
              Expanded(
                child: _OverviewStat(
                  icon: Icons.calendar_today_outlined,
                  value: '${overview.totalVisitDays}',
                  label: '旅行天',
                ),
              ),
            ],
          ),
          if (overview.byYear.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Text(
              '年度分布',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: overview.byYear
                  .map(
                    (VisitedYearBreakdown y) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F6F1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${y.year} · ${y.cityCount} 城 · ${y.photoCount} 图',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6C5638),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _OverviewStat extends StatelessWidget {
  const _OverviewStat({
    required this.icon,
    required this.value,
    required this.label,
    this.iconColor = const Color(0xFF5F7FA0),
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Icon(icon, size: 20, color: iconColor),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Color(0xFF9A7B4F),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}

class _YearMonthFilterBar extends StatelessWidget {
  const _YearMonthFilterBar({
    required this.overview,
    required this.filterYear,
    required this.filterMonth,
    required this.onFilterChanged,
  });

  final VisitedOverview? overview;
  final int? filterYear;
  final int? filterMonth;
  final void Function({int? year, int? month}) onFilterChanged;

  static const List<String> _monthLabels = <String>[
    '1月',
    '2月',
    '3月',
    '4月',
    '5月',
    '6月',
    '7月',
    '8月',
    '9月',
    '10月',
    '11月',
    '12月',
  ];

  @override
  Widget build(BuildContext context) {
    final List<int> years = overview?.byYear.map((e) => e.year).toList() ??
        <int>[DateTime.now().year];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '筛选',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              _FilterChip(
                label: '全部',
                selected: filterYear == null,
                onTap: () => onFilterChanged(year: null, month: null),
              ),
              for (final int year in years) ...<Widget>[
                const SizedBox(width: 8),
                _FilterChip(
                  label: '$year年',
                  selected: filterYear == year && filterMonth == null,
                  onTap: () => onFilterChanged(year: year, month: null),
                ),
              ],
            ],
          ),
        ),
        if (filterYear != null) ...<Widget>[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                _FilterChip(
                  label: '全年',
                  selected: filterMonth == null,
                  onTap: () => onFilterChanged(year: filterYear, month: null),
                ),
                for (int m = 1; m <= 12; m++) ...<Widget>[
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: _monthLabels[m - 1],
                    selected: filterMonth == m,
                    onTap: () =>
                        onFilterChanged(year: filterYear, month: m),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: const Color(0xFFEFF6FF),
      checkmarkColor: const Color(0xFF21638D),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: selected ? const Color(0xFF21638D) : const Color(0xFF41474E),
      ),
      side: BorderSide(
        color: selected ? const Color(0xFF90CAF9) : const Color(0xFFE8EAED),
      ),
    );
  }
}

class _CityRecordRow extends StatelessWidget {
  const _CityRecordRow({
    required this.city,
    required this.subtitle,
    required this.thumbColor,
    required this.onTap,
  });

  final TravelCity city;
  final String subtitle;
  final Color thumbColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              if (cityIconAssetPathForName(city.name) != null) ...<Widget>[
                CityIconThumbnail(
                  cityName: city.name,
                  size: 48,
                  borderRadius: 10,
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      city.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1A1C1E),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              if (city.photos > 0) ...<Widget>[
                Icon(Icons.photo_outlined,
                    size: 16, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text(
                  '${city.photos}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
