import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/city_icon_assets.dart';
import '../models/travel_city.dart';
import '../services/location_service.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/city_name_autocomplete_field.dart';

/// 「想去清单」底部弹层。
class WishlistSheet extends StatefulWidget {
  const WishlistSheet({
    super.key,
    required this.cityNameOptions,
    required this.onFocusCity,
    required this.onRemoveCity,
    required this.onAddCity,
  });

  final List<String> cityNameOptions;
  final ValueChanged<TravelCity> onFocusCity;
  final Future<void> Function(TravelCity city) onRemoveCity;
  final Future<void> Function(String cityName) onAddCity;

  static Future<void> show(
    BuildContext context, {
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
  static const Color _primary = AppTheme.primary;
  static const Color _titleColor = AppTheme.title;
  static const Color _subtitleColor = Color(0xFF6C737A);
  static const List<Color> _thumbColors = <Color>[
    Color(0xFFBDBDBD),
    Color(0xFFFFD6B0),
    Color(0xFFC8E6C9),
    Color(0xFFD1C4E9),
    Color(0xFFE0E0E0),
    Color(0xFFFFCCBC),
  ];

  final LocationService _locations = LocationService.instance;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _locations.addListener(_onLocationsChanged);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _locations.removeListener(_onLocationsChanged);
    super.dispose();
  }

  void _onLocationsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onSearchChanged() {
    final String next = _searchController.text.trim();
    if (next == _searchQuery) {
      return;
    }
    setState(() => _searchQuery = next);
  }

  List<TravelCity> get _visibleCities {
    final List<TravelCity> source =
        List<TravelCity>.from(_locations.wishlist);
    if (_searchQuery.isEmpty) {
      return source;
    }
    return source
        .where(
          (TravelCity city) =>
              city.name.contains(_searchQuery) ||
              _provinceLabel(city.adcodePrefix).contains(_searchQuery),
        )
        .toList(growable: false);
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
          title: const Text('添加想去'),
          content: Form(
            key: formKey,
            child: CityNameAutocompleteField(
              controller: controller,
              cityNames: widget.cityNameOptions,
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return '请输入或选择城市或县名';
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

  Future<void> _confirmRemoveCity(TravelCity city) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('移出想去'),
          content: Text('确定将「${city.name}」移出想去清单吗？'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('移出'),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      await widget.onRemoveCity(city);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<TravelCity> cities = _visibleCities;
    final bool hasWishlist = _locations.wishlist.isNotEmpty;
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
                  padding: const EdgeInsets.fromLTRB(20, 4, 16, 0),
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
                          backgroundColor: AppTheme.primarySoft,
                          foregroundColor: AppTheme.primary,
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(
                      fontSize: 14,
                      color: _titleColor,
                    ),
                    decoration: InputDecoration(
                      hintText: '搜索想去的城市',
                      hintStyle: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF9AA3AB),
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 22,
                        color: Color(0xFF9AA3AB),
                      ),
                      suffixIcon: _searchQuery.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchController.clear();
                              },
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: Color(0xFF9AA3AB),
                              ),
                            ),
                      filled: true,
                      fillColor: const Color(0xFFFAFBFC),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: const BorderSide(color: Color(0xFFE8ECF0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: const BorderSide(color: Color(0xFFE8ECF0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: const BorderSide(
                          color: AppTheme.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: !hasWishlist
                      ? _WishlistEmptyState(onAddCity: _promptAddCity)
                      : cities.isEmpty
                          ? const Center(
                              child: Text(
                                '没有匹配的城市',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF8A939C),
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 12, 20, 24),
                              itemCount: cities.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (BuildContext context, int index) {
                                final TravelCity city = cities[index];
                                return _WishlistCityRow(
                                  city: city,
                                  thumbColor: _thumbColors[
                                      index % _thumbColors.length],
                                  subtitle: _citySubtitle(
                                      city, index, cities.length),
                                  onView: () => _viewCityOnMap(city),
                                  onRemove: () => _confirmRemoveCity(city),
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

class _WishlistEmptyState extends StatelessWidget {
  const _WishlistEmptyState({
    required this.onAddCity,
  });

  final VoidCallback onAddCity;

  @override
  Widget build(BuildContext context) {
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
              '还没有想去城市',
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

  static const Color _titleColor = AppTheme.title;
  static const Color _subtitleColor = Color(0xFF8A939C);
  static const Color _cardBg = Color(0xFFFFFFFF);
  static const Color _cardBorder = Color(0xFFEEF1F5);
  static const Color _btnBg = AppTheme.primarySoft;
  static const Color _btnFg = AppTheme.primary;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onView,
        onLongPress: onRemove,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _WishlistCityThumb(cityName: city.name, color: thumbColor),
                const SizedBox(width: 14),
                Expanded(
                  child: SizedBox(
                    height: 84,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                city.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: _titleColor,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: onRemove,
                              tooltip: '取消想去',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.star_rounded,
                                size: 22,
                                color: Color(0xFFFFC107),
                              ),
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
                            color: _subtitleColor,
                            height: 1.3,
                          ),
                        ),
                        const Spacer(),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Material(
                            color: _btnBg,
                            borderRadius: BorderRadius.circular(999),
                            child: InkWell(
                              onTap: onView,
                              borderRadius: BorderRadius.circular(999),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                child: Text(
                                  '查看位置',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _btnFg,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
        width: 84,
        height: 84,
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
        size: 32,
      ),
    );
  }
}
