import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../data/city_icon_assets.dart';
import '../models/travel_city.dart';
import '../services/location_service.dart';
import '../widgets/city_name_autocomplete_field.dart';

enum WishlistFilter { all, nearby, coastal, recent }

/// 「想去清单」底部弹层。
class WishlistSheet extends StatefulWidget {
  const WishlistSheet({
    super.key,
    required this.mapCenter,
    required this.cityNameOptions,
    required this.onFocusCity,
    required this.onRemoveCity,
    required this.onAddCity,
  });

  final LatLng mapCenter;
  final List<String> cityNameOptions;
  final ValueChanged<TravelCity> onFocusCity;
  final Future<void> Function(TravelCity city) onRemoveCity;
  final Future<void> Function(String cityName) onAddCity;

  static Future<void> show(
    BuildContext context, {
    required LatLng mapCenter,
    required List<String> cityNameOptions,
    required ValueChanged<TravelCity> onFocusCity,
    required Future<void> Function(TravelCity city) onRemoveCity,
    required Future<void> Function(String cityName) onAddCity,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.25),
      builder: (BuildContext ctx) {
        return WishlistSheet(
          mapCenter: mapCenter,
          cityNameOptions: cityNameOptions,
          onFocusCity: onFocusCity,
          onRemoveCity: onRemoveCity,
          onAddCity: onAddCity,
        );
      },
    );
  }

  @override
  State<WishlistSheet> createState() => _WishlistSheetState();
}

class _WishlistSheetState extends State<WishlistSheet> {
  static const Color _primary = Color(0xFF3E7FC2);
  static const Color _titleColor = Color(0xFF1A1C1E);
  static const Color _subtitleColor = Color(0xFF6C737A);
  static const List<Color> _thumbColors = <Color>[
    Color(0xFF9EC5E8),
    Color(0xFFFFD6B0),
    Color(0xFFC8E6C9),
    Color(0xFFD1C4E9),
    Color(0xFFB3E5FC),
    Color(0xFFFFCCBC),
  ];
  static const Set<String> _coastalProvincePrefixes = <String>{
    '12', '13', '21', '31', '32', '33', '35', '37', '44', '45', '46',
  };

  final LocationService _locations = LocationService.instance;
  WishlistFilter _filter = WishlistFilter.all;

  @override
  void initState() {
    super.initState();
    _locations.addListener(_onLocationsChanged);
  }

  @override
  void dispose() {
    _locations.removeListener(_onLocationsChanged);
    super.dispose();
  }

  void _onLocationsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  List<TravelCity> get _filteredCities {
    final List<TravelCity> source =
        List<TravelCity>.from(_locations.wishlist);
    switch (_filter) {
      case WishlistFilter.all:
        return source;
      case WishlistFilter.nearby:
        source.sort(
          (TravelCity a, TravelCity b) => _distanceKm(a, widget.mapCenter)
              .compareTo(_distanceKm(b, widget.mapCenter)),
        );
        return source;
      case WishlistFilter.coastal:
        return source
            .where((TravelCity city) => _isCoastalCity(city))
            .toList();
      case WishlistFilter.recent:
        return source.reversed.toList();
    }
  }

  double _distanceKm(TravelCity city, LatLng center) {
    const Distance distance = Distance();
    return distance.as(
      LengthUnit.Kilometer,
      center,
      city.coordinate,
    );
  }

  bool _isCoastalCity(TravelCity city) {
    final String? prefix = city.adcodePrefix;
    if (prefix == null || prefix.length < 2) {
      return false;
    }
    return _coastalProvincePrefixes.contains(prefix.substring(0, 2));
  }

  Future<void> _promptAddCity() async {
    final TextEditingController controller = TextEditingController();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('添加想去城市'),
          content: Form(
            key: formKey,
            child: CityNameAutocompleteField(
              controller: controller,
              cityNames: widget.cityNameOptions,
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return '请输入或选择城市名';
                }
                return null;
              },
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() == true) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('添加'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await widget.onAddCity(controller.text.trim());
  }

  void _viewCityOnMap(TravelCity city) {
    Navigator.pop(context);
    widget.onFocusCity(city);
  }

  @override
  Widget build(BuildContext context) {
    final List<TravelCity> cities = _filteredCities;
    final double sheetHeight = MediaQuery.sizeOf(context).height * 0.75;

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            behavior: HitTestBehavior.opaque,
            child: Container(color: Colors.transparent),
          ),
        ),
        GestureDetector(
          onTap: () {},
          child: Container(
            height: sheetHeight,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Color(0x26000000),
                  blurRadius: 24,
                  offset: Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD0D4DA),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Text(
                              '想去清单',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: _titleColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${_locations.wishlist.length}座',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          '下一站，想去哪里？',
                          style: TextStyle(
                            fontSize: 13,
                            color: _subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _promptAddCity,
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFF2F3F5),
                      foregroundColor: _titleColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text(
                      '添加城市',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: <Widget>[
                  _WishlistFilterChip(
                    label: '全部',
                    selected: _filter == WishlistFilter.all,
                    onTap: () => setState(() => _filter = WishlistFilter.all),
                  ),
                  const SizedBox(width: 8),
                  _WishlistFilterChip(
                    label: '就近',
                    selected: _filter == WishlistFilter.nearby,
                    onTap: () => setState(() => _filter = WishlistFilter.nearby),
                  ),
                  const SizedBox(width: 8),
                  _WishlistFilterChip(
                    label: '沿海',
                    selected: _filter == WishlistFilter.coastal,
                    onTap: () => setState(() => _filter = WishlistFilter.coastal),
                  ),
                  const SizedBox(width: 8),
                  _WishlistFilterChip(
                    label: '最近添加',
                    selected: _filter == WishlistFilter.recent,
                    onTap: () => setState(() => _filter = WishlistFilter.recent),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: cities.isEmpty
                  ? _WishlistEmptyState(
                      filter: _filter,
                      onAddCity: _promptAddCity,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 8, 12, 24),
                      itemCount: cities.length,
                      separatorBuilder: (_, __) => const Divider(
                        height: 1,
                        color: Color(0xFFF0F1F3),
                      ),
                      itemBuilder: (BuildContext context, int index) {
                        final TravelCity city = cities[index];
                        return _WishlistCityRow(
                          city: city,
                          thumbColor: _thumbColors[index % _thumbColors.length],
                          subtitle: _citySubtitle(city, index, cities.length),
                          onView: () => _viewCityOnMap(city),
                          onRemove: () => widget.onRemoveCity(city),
                        );
                      },
                    ),
            ),
          ],
            ),
          ),
        ),
      ],
    );
  }

  String _citySubtitle(TravelCity city, int index, int total) {
    final String province = _provinceLabel(city.adcodePrefix);
    final int daysAgo = math.max(1, (total - index) * 3);
    final String agoLabel = daysAgo < 7
        ? '$daysAgo天前添加'
        : daysAgo < 30
            ? '${(daysAgo / 7).ceil()}周前添加'
            : '1个月前添加';
    if (province.isEmpty) {
      return agoLabel;
    }
    return '$province · $agoLabel';
  }

  static String _provinceLabel(String? adcodePrefix) {
    if (adcodePrefix == null || adcodePrefix.length < 2) {
      return '';
    }
    const Map<String, String> names = <String, String>{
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
    };
    return names[adcodePrefix.substring(0, 2)] ?? '';
  }
}

class _WishlistFilterChip extends StatelessWidget {
  const _WishlistFilterChip({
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF3E7FC2) : const Color(0xFFF2F3F5),
            borderRadius: BorderRadius.circular(999),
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

class _WishlistEmptyState extends StatelessWidget {
  const _WishlistEmptyState({
    required this.filter,
    required this.onAddCity,
  });

  final WishlistFilter filter;
  final VoidCallback onAddCity;

  @override
  Widget build(BuildContext context) {
    final String message = switch (filter) {
      WishlistFilter.coastal => '暂无沿海城市',
      WishlistFilter.nearby => '暂无就近城市',
      WishlistFilter.recent => '还没有最近添加的城市',
      WishlistFilter.all => '还没有想去城市',
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.favorite_border_rounded,
                size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              message,
              style: TextStyle(fontSize: 15, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAddCity,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('添加城市'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WishlistCityRow extends StatelessWidget {
  const _WishlistCityRow({
    required this.city,
    required this.thumbColor,
    required this.subtitle,
    required this.onView,
    required this.onRemove,
  });

  final TravelCity city;
  final Color thumbColor;
  final String subtitle;
  final VoidCallback onView;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          _WishlistCityThumb(cityName: city.name, color: thumbColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      city.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1A1C1E),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: Color(0xFFFFB300),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6C737A),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onView,
            tooltip: '查看',
            icon: const Icon(
              Icons.map_outlined,
              size: 22,
              color: Color(0xFF3E7FC2),
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: '移除',
            icon: Icon(
              Icons.delete_outline,
              size: 22,
              color: Colors.red.shade400,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _WishlistCityThumb extends StatelessWidget {
  const _WishlistCityThumb({
    required this.cityName,
    required this.color,
  });

  final String cityName;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final String? assetPath = cityIconAssetPathForName(cityName);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 56,
        height: 56,
        child: assetPath != null
            ? Image.asset(
                assetPath,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _placeholder(),
              )
            : _placeholder(),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      color: color,
      alignment: Alignment.center,
      child: const Icon(
        Icons.landscape_rounded,
        color: Colors.white,
        size: 28,
      ),
    );
  }
}
