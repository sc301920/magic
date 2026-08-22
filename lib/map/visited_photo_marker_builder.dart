import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../data/city_icon_assets.dart';
import '../models/travel_city.dart';
import '../services/amap_city_guide_service.dart';
import '../services/auth_service.dart';

/// 构建 WebView 高德原生照片 Marker 的 payload。
abstract final class VisitedPhotoMarkerBuilder {
  static final Map<String, String> _assetDataUriCache = <String, String>{};
  static final Map<String, String> _networkDataUriCache = <String, String>{};

  static String cityKey(TravelCity city) => city.id ?? city.name;

  static Future<List<Map<String, dynamic>>> build({
    required List<TravelCity> cities,
    TravelCity? selectedCity,
  }) async {
    final String? selectedKey =
        selectedCity == null ? null : cityKey(selectedCity);
    final List<TravelCity> markerCities = List<TravelCity>.from(cities);
    if (selectedCity != null &&
        !markerCities.any((TravelCity c) => cityKey(c) == selectedKey)) {
      markerCities.add(selectedCity);
    }
    final List<String?> imageUrls = await Future.wait(
      markerCities.map(resolveImageUrl),
    );
    final List<Map<String, dynamic>> items = <Map<String, dynamic>>[];
    for (int i = 0; i < markerCities.length; i++) {
      final TravelCity city = markerCities[i];
      final bool selected =
          selectedKey != null && cityKey(city) == selectedKey;
      final bool hasTravelogue = city.hasTravelogue;
      items.add(<String, dynamic>{
        'id': cityKey(city),
        'position': <double>[
          city.coordinate.longitude,
          city.coordinate.latitude,
        ],
        'title': city.name,
        'imageUrl': imageUrls[i],
        'selected': selected,
        'name': city.name,
        'hasTravelogue': hasTravelogue,
        'actionLabel': hasTravelogue ? '查看游记' : '查看详情',
        'dateText': hasTravelogue
            ? formatTripDate(city.visitStartDate, city.visitEndDate)
            : '',
        'companionsText': hasTravelogue
            ? (city.companions.isEmpty
                ? '暂无同行人'
                : city.companions.join('、'))
            : '',
      });
    }
    // 选中项放最后，提高 zIndex 覆盖概率
    items.sort((Map<String, dynamic> a, Map<String, dynamic> b) {
      final bool as = a['selected'] == true;
      final bool bs = b['selected'] == true;
      if (as == bs) {
        return 0;
      }
      return as ? 1 : -1;
    });
    return items;
  }

  /// 优先级：用户打卡封面 → 本地城市主图 → 高德城市封面。
  static Future<String?> resolveImageUrl(TravelCity city) async {
    for (final LocationPhoto photo in city.photoItems) {
      if (photo.isCover && photo.url.isNotEmpty) {
        final String? dataUri = await networkImageToDataUri(
          ApiConfig.uri(photo.url),
          withAuth: true,
        );
        if (dataUri != null) {
          return dataUri;
        }
      }
    }
    for (final LocationPhoto photo in city.photoItems) {
      if (photo.url.isNotEmpty) {
        final String? dataUri = await networkImageToDataUri(
          ApiConfig.uri(photo.url),
          withAuth: true,
        );
        if (dataUri != null) {
          return dataUri;
        }
      }
    }

    final String? assetPath = cityIconAssetPathForName(city.name);
    if (assetPath != null) {
      final String? assetUri = await assetDataUri(assetPath);
      if (assetUri != null) {
        return assetUri;
      }
    }

    return AmapCityGuideService.fetchCityCoverUrl(
      cityName: city.name,
      location: city.coordinate,
    );
  }

  static Future<String?> networkImageToDataUri(
    Uri uri, {
    bool withAuth = false,
  }) async {
    final String cacheKey = uri.toString();
    final String? cached = _networkDataUriCache[cacheKey];
    if (cached != null) {
      return cached;
    }
    try {
      final Map<String, String> headers = <String, String>{};
      if (withAuth) {
        final String? token = AuthService.instance.accessToken;
        if (token != null && token.isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        }
      }
      final http.Response response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      if (response.bodyBytes.isEmpty) {
        return null;
      }
      final String mime = _mimeFromResponse(response, uri);
      final String dataUri =
          'data:$mime;base64,${base64Encode(response.bodyBytes)}';
      _networkDataUriCache[cacheKey] = dataUri;
      return dataUri;
    } catch (_) {
      return null;
    }
  }

  static String _mimeFromResponse(http.Response response, Uri uri) {
    final String? contentType = response.headers['content-type'];
    if (contentType != null && contentType.isNotEmpty) {
      final String mime = contentType.split(';').first.trim();
      if (mime.startsWith('image/')) {
        return mime;
      }
    }
    final String path = uri.path.toLowerCase();
    if (path.endsWith('.png')) {
      return 'image/png';
    }
    if (path.endsWith('.webp')) {
      return 'image/webp';
    }
    if (path.endsWith('.gif')) {
      return 'image/gif';
    }
    return 'image/jpeg';
  }

  static Future<String?> assetDataUri(String assetPath) async {
    final String? cached = _assetDataUriCache[assetPath];
    if (cached != null) {
      return cached;
    }
    try {
      final ByteData data = await rootBundle.load(assetPath);
      final String b64 = base64Encode(data.buffer.asUint8List());
      final String mime = assetPath.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';
      final String uri = 'data:$mime;base64,$b64';
      _assetDataUriCache[assetPath] = uri;
      return uri;
    } catch (_) {
      return null;
    }
  }

  static String formatTripDate(DateTime? start, DateTime? end) {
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
