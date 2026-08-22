import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../data/city_icon_assets.dart';
import '../map/home_map_camera.dart';
import '../map/map_projection.dart';
import '../models/travel_city.dart';
import '../services/amap_city_guide_service.dart';
import '../services/auth_service.dart';
import 'app_dialogs.dart';

/// 首页已点亮城市：地点上方圆角照片标记 + 选中气泡。
class VisitedCityPhotoMarkersLayer extends StatelessWidget {
  const VisitedCityPhotoMarkersLayer({
    super.key,
    required this.cities,
    required this.camera,
    required this.selectedCity,
    required this.onCityTap,
    required this.onViewTravelogue,
    this.onDismissSelected,
  });

  final List<TravelCity> cities;
  final HomeMapCameraController camera;
  final TravelCity? selectedCity;
  final ValueChanged<TravelCity> onCityTap;
  final ValueChanged<TravelCity> onViewTravelogue;
  final VoidCallback? onDismissSelected;

  static const double _normalSize = 52;
  static const double _selectedSize = 76;

  String _cityKey(TravelCity city) => city.id ?? city.name;

  @override
  Widget build(BuildContext context) {
    if (cities.isEmpty && selectedCity == null) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size mapSize = constraints.biggest;
        if (!mapSize.isFinite || mapSize.isEmpty) {
          return const SizedBox.shrink();
        }

        final String? selectedKey =
            selectedCity == null ? null : _cityKey(selectedCity!);

        // 未选中先画，选中最后画，保证气泡在最上层。
        final List<TravelCity> ordered = <TravelCity>[
          ...cities.where((TravelCity c) => _cityKey(c) != selectedKey),
          if (selectedCity != null) selectedCity!,
        ];

        return Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            for (final TravelCity city in ordered)
              _buildMarker(
                city: city,
                mapSize: mapSize,
                selected: selectedKey != null && _cityKey(city) == selectedKey,
              ),
          ],
        );
      },
    );
  }

  Widget _buildMarker({
    required TravelCity city,
    required Size mapSize,
    required bool selected,
  }) {
    final Offset screen = MapProjection.latLngToScreen(
      point: city.coordinate,
      mapCenter: camera.center,
      zoom: camera.zoom,
      mapSize: mapSize,
    );

    final double size = selected ? _selectedSize : _normalSize;
    final double contentWidth = selected ? 200 : size;
    // 标记锚点在照片底部中心（贴近地点）。
    final double left = screen.dx - contentWidth / 2;
    final double top = screen.dy - size;

    if (left < -size * 2 ||
        top < -size * 2 ||
        left > mapSize.width + size ||
        top > mapSize.height + size) {
      return const SizedBox.shrink();
    }

    return Positioned(
      left: left,
      top: top,
      width: contentWidth,
      child: VisitedCityPhotoMarkerTile(
        city: city,
        size: size,
        selected: selected,
        onTap: () => onCityTap(city),
        onViewTravelogue: () => onViewTravelogue(city),
        onDismiss: onDismissSelected,
      ),
    );
  }
}

/// 单城照片标记（含选中气泡），供 flutter_map Marker / 投影叠层复用。
class VisitedCityPhotoMarkerTile extends StatelessWidget {
  const VisitedCityPhotoMarkerTile({
    super.key,
    required this.city,
    required this.size,
    required this.selected,
    required this.onTap,
    required this.onViewTravelogue,
    this.onDismiss,
  });

  final TravelCity city;
  final double size;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onViewTravelogue;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(selected ? 16 : 14),
              border: Border.all(color: Colors.white, width: selected ? 3.5 : 3),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: selected ? 0.22 : 0.14),
                  blurRadius: selected ? 18 : 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: _CityCoverImage(city: city),
          ),
        ),
        if (selected) ...<Widget>[
          const SizedBox(height: 8),
          _SelectedCityCard(
            city: city,
            onViewTravelogue: onViewTravelogue,
            onDismiss: onDismiss,
          ),
        ],
      ],
    );
  }
}

class _SelectedCityCard extends StatelessWidget {
  const _SelectedCityCard({
    required this.city,
    required this.onViewTravelogue,
    this.onDismiss,
  });

  final TravelCity city;
  final VoidCallback onViewTravelogue;
  final VoidCallback? onDismiss;

  static const Color _actionColor = AppTheme.accent;

  @override
  Widget build(BuildContext context) {
    final bool hasTravelogue = city.hasTravelogue;
    final String dateText = hasTravelogue
        ? _formatTripDate(city.visitStartDate, city.visitEndDate)
        : '';
    final String companionsText = hasTravelogue
        ? (city.companions.isEmpty
            ? '暂无同行人'
            : city.companions.join('、'))
        : '';
    final String actionLabel = hasTravelogue ? '查看游记' : '查看详情';

    return Material(
      color: Colors.transparent,
      elevation: 0,
      child: Container(
        width: 200,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    city.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                ),
                if (onDismiss != null)
                  Material(
                    color: const Color(0xFFF2F2F2),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onDismiss,
                      child: const SizedBox(
                        width: 24,
                        height: 24,
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: Color(0xFF6C737A),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (hasTravelogue) ...<Widget>[
              if (dateText.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Icon(Icons.schedule_rounded,
                        size: 14, color: Colors.grey.shade600),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        dateText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Icon(Icons.people_outline_rounded,
                      size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      companionsText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 36,
              child: FilledButton(
                onPressed: onViewTravelogue,
                style: FilledButton.styleFrom(
                  backgroundColor: _actionColor,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatTripDate(DateTime? start, DateTime? end) {
    if (start == null) {
      return '';
    }
    String label(DateTime d) =>
        '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
    if (end == null ||
        (start.year == end.year &&
            start.month == end.month &&
            start.day == end.day)) {
      return label(start);
    }
    return '${label(start)} - ${label(end)}';
  }
}

class _CityCoverImage extends StatelessWidget {
  const _CityCoverImage({required this.city});

  final TravelCity city;

  LocationPhoto? get _cover {
    for (final LocationPhoto photo in city.photoItems) {
      if (photo.isCover && photo.url.isNotEmpty) {
        return photo;
      }
    }
    for (final LocationPhoto photo in city.photoItems) {
      if (photo.url.isNotEmpty) {
        return photo;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final LocationPhoto? cover = _cover;
    final String? token = AuthService.instance.accessToken;

    // 优先用户上传图，其次城市主图，最后高德封面。
    if (cover != null) {
      return Image.network(
        ApiConfig.uri(cover.url).toString(),
        fit: BoxFit.cover,
        headers: <String, String>{
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
        errorBuilder: (_, __, ___) => _assetOrAmap(),
      );
    }
    return _assetOrAmap();
  }

  Widget _assetOrAmap() {
    final String? assetPath = cityIconAssetPathForName(city.name);
    if (assetPath != null) {
      return Image.asset(
        assetPath,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _amapCover(),
      );
    }
    return _amapCover();
  }

  Widget _amapCover() {
    return FutureBuilder<String?>(
      future: AmapCityGuideService.fetchCityCoverUrl(
        cityName: city.name,
        location: city.coordinate,
      ),
      builder: (BuildContext context, AsyncSnapshot<String?> snapshot) {
        final String? url = snapshot.data;
        if (url == null || url.isEmpty) {
          return _placeholder();
        }
        return Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(),
        );
      },
    );
  }

  Widget _placeholder() {
    return ColoredBox(
      color: const Color(0xFFE8EEF3),
      child: Icon(
        Icons.photo_outlined,
        color: Colors.grey.shade400,
        size: 22,
      ),
    );
  }
}
