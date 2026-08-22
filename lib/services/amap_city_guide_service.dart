import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../config/amap_config.dart';
import 'amap_place_search_service.dart';

/// 城市景点条目。
class CityAttraction {
  const CityAttraction({
    required this.id,
    required this.name,
    this.address,
    this.districtName,
    this.type,
    this.rating,
    this.opentime,
    this.cost,
    this.location,
    this.tag,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String? address;

  /// 所属区/县（高德 `adname`），县域景点挂在父级市下时用于标注。
  final String? districtName;
  final String? type;
  final String? rating;
  final String? opentime;
  final String? cost;
  final LatLng? location;
  final String? tag;
  final String? photoUrl;
}

/// 城市介绍 + 主要景点。
class CityGuide {
  const CityGuide({
    required this.cityName,
    required this.intro,
    required this.attractions,
    this.fromCache = false,
  });

  final String cityName;
  final String intro;
  final List<CityAttraction> attractions;
  final bool fromCache;
}

/// 通过高德 Web 服务 API 获取城市景点与简介。
abstract final class AmapCityGuideService {
  static const String _placeTextUrl = 'https://restapi.amap.com/v3/place/text';
  static final Map<String, CityGuide> _cache = <String, CityGuide>{};

  /// 获取具体地点介绍 + 周边景点（POI 模式）。
  static Future<CityGuide> fetchPlaceGuide({
    required String placeName,
    required LatLng location,
  }) async {
    final String key = 'poi:${_normalizeCity(placeName)}@${location.latitude},${location.longitude}';
    final CityGuide? cached = _cache[key];
    if (cached != null) {
      return cached;
    }

    final String apiKey = AmapConfig.webServiceKey;
    if (apiKey.isEmpty) {
      return CityGuide(
        cityName: placeName,
        intro: _placeIntro(placeName, null, const <CityAttraction>[]),
        attractions: const <CityAttraction>[],
      );
    }

    try {
      final List<AmapPlaceHit> hits = await AmapPlaceSearchService.searchPlaces(
        placeName,
        limit: 3,
        near: location,
      );
      AmapPlaceHit? anchor;
      for (final AmapPlaceHit hit in hits) {
        if (hit.name.trim() == placeName.trim()) {
          anchor = hit;
          break;
        }
      }
      anchor ??= hits.isNotEmpty ? hits.first : null;

      final List<CityAttraction> nearby = await _searchNearbyScenic(
        apiKey: apiKey,
        location: anchor?.location ?? location,
      );

      final CityGuide guide = CityGuide(
        cityName: placeName,
        intro: _placeIntro(placeName, anchor, nearby),
        attractions: nearby,
      );
      _cache[key] = guide;
      return guide;
    } catch (_) {
      return CityGuide(
        cityName: placeName,
        intro: _placeIntro(placeName, null, const <CityAttraction>[]),
        attractions: const <CityAttraction>[],
      );
    }
  }

  static Future<List<CityAttraction>> _searchNearbyScenic({
    required String apiKey,
    required LatLng location,
  }) async {
    final Map<String, String> query = <String, String>{
      'key': apiKey,
      'keywords': '景点',
      'types': _scenicTypes,
      'location':
          '${location.longitude.toStringAsFixed(6)},${location.latitude.toStringAsFixed(6)}',
      'radius': '25000',
      'offset': '8',
      'page': '1',
      'extensions': 'all',
      'output': 'JSON',
    };
    final Uri uri = Uri.parse(_placeTextUrl).replace(queryParameters: query);
    final http.Response response =
        await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      return const <CityAttraction>[];
    }
    final dynamic decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> ||
        decoded['status']?.toString() != '1') {
      return const <CityAttraction>[];
    }
    final dynamic pois = decoded['pois'];
    if (pois is! List) {
      return const <CityAttraction>[];
    }
    final List<CityAttraction> output = <CityAttraction>[];
    for (final dynamic item in pois) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final String name = item['name']?.toString().trim() ?? '';
      if (name.isEmpty) {
        continue;
      }
      final Map<String, dynamic>? biz = item['biz_ext'] is Map<String, dynamic>
          ? item['biz_ext'] as Map<String, dynamic>
          : null;
      output.add(
        CityAttraction(
          id: item['id']?.toString() ?? name,
          name: name,
          address: _stringOrNull(item['address']),
          districtName: _stringOrNull(item['adname']),
          type: _shortType(item['type']?.toString()),
          rating: _stringOrNull(biz?['rating']),
          opentime: _stringOrNull(biz?['opentime'] ?? item['opentime2']),
          cost: _stringOrNull(biz?['cost']),
          location: _parseLocation(item['location']?.toString()),
          tag: _stringOrNull(item['tag']),
          photoUrl: _photoUrl(item['photos']),
        ),
      );
      if (output.length >= 6) {
        break;
      }
    }
    return output;
  }

  static String _placeIntro(
    String placeName,
    AmapPlaceHit? anchor,
    List<CityAttraction> nearby,
  ) {
    final String place = placeName.trim();
    if (anchor?.address != null && anchor!.address!.trim().isNotEmpty) {
      return '$place位于${anchor.address!.trim()}。点亮后可添加旅行记忆，记录你在这里的足迹与故事。';
    }
    if (anchor?.district != null && anchor!.district!.trim().isNotEmpty) {
      return '$place位于${anchor.district!.trim()}。点亮后可添加旅行记忆，记录你在这里的足迹与故事。';
    }
    if (nearby.isEmpty) {
      return '$place是一处值得探索的目的地。点亮后可添加旅行记忆，记录你在这里的足迹与故事。';
    }
    final String highlights =
        nearby.take(3).map((CityAttraction e) => e.name).join('、');
    return '$place周边有$highlights等去处，适合安排一次深度旅行。';
  }

  /// 获取城市主图 URL（优先景点封面图），供地图标记等场景使用。
  static Future<String?> fetchCityCoverUrl({
    required String cityName,
    LatLng? location,
  }) async {
    final String key = _normalizeCity(cityName);
    if (_coverCache.containsKey(key)) {
      return _coverCache[key];
    }

    final CityGuide guide = await fetchGuide(
      cityName: cityName,
      location: location,
    );
    for (final CityAttraction attraction in guide.attractions) {
      final String? url = attraction.photoUrl;
      if (url != null && url.isNotEmpty) {
        _coverCache[key] = url;
        return url;
      }
    }

    // 景点无图时，再用城市名搜一次地标。
    final String apiKey = AmapConfig.webServiceKey;
    if (apiKey.isEmpty) {
      _coverCache[key] = null;
      return null;
    }
    try {
      final List<CityAttraction> landmarks = await _searchByKeyword(
        apiKey: apiKey,
        cityName: cityName,
        keywords: cityName,
        location: location,
      );
      for (final CityAttraction item in landmarks) {
        final String? url = item.photoUrl;
        if (url != null && url.isNotEmpty) {
          _coverCache[key] = url;
          return url;
        }
      }
    } catch (_) {
      // ignore
    }
    _coverCache[key] = null;
    return null;
  }

  static final Map<String, String?> _coverCache = <String, String?>{};

  /// 清除内存缓存（例如切换 Key 后）。
  static void clearCache() {
    _cache.clear();
    _coverCache.clear();
  }

  static Future<List<CityAttraction>> _searchByKeyword({
    required String apiKey,
    required String cityName,
    required String keywords,
    LatLng? location,
  }) async {
    final Map<String, String> query = <String, String>{
      'key': apiKey,
      'keywords': keywords,
      'city': cityName,
      'citylimit': 'true',
      'offset': '5',
      'page': '1',
      'extensions': 'all',
      'output': 'JSON',
    };
    if (location != null) {
      query['location'] =
          '${location.longitude.toStringAsFixed(6)},${location.latitude.toStringAsFixed(6)}';
    }
    final Uri uri = Uri.parse(_placeTextUrl).replace(queryParameters: query);
    final http.Response response =
        await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      return const <CityAttraction>[];
    }
    final dynamic decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> ||
        decoded['status']?.toString() != '1') {
      return const <CityAttraction>[];
    }
    final dynamic pois = decoded['pois'];
    if (pois is! List) {
      return const <CityAttraction>[];
    }
    final List<CityAttraction> output = <CityAttraction>[];
    for (final dynamic raw in pois) {
      if (raw is! Map) {
        continue;
      }
      final Map<String, dynamic> item = Map<String, dynamic>.from(raw);
      final String name = item['name']?.toString().trim() ?? '';
      if (name.isEmpty) {
        continue;
      }
      final Map<String, dynamic>? biz = item['biz_ext'] is Map
          ? Map<String, dynamic>.from(item['biz_ext'] as Map)
          : null;
      output.add(
        CityAttraction(
          id: item['id']?.toString() ?? name,
          name: name,
          address: _stringOrNull(item['address']),
          districtName: _stringOrNull(item['adname']),
          type: _shortType(item['type']?.toString()),
          rating: _stringOrNull(biz?['rating']),
          opentime: _stringOrNull(biz?['opentime'] ?? item['opentime2']),
          cost: _stringOrNull(biz?['cost']),
          location: _parseLocation(item['location']?.toString()),
          tag: _stringOrNull(item['tag']),
          photoUrl: _photoUrl(item['photos']),
        ),
      );
    }
    return output;
  }

  /// 风景名胜及相关园区类型。
  static const String _scenicTypes = '110000|110100|110200';

  static Future<CityGuide> fetchGuide({
    required String cityName,
    LatLng? location,
  }) async {
    final String key = _normalizeCity(cityName);
    final CityGuide? cached = _cache[key];
    if (cached != null &&
        (cached.attractions.isEmpty ||
            cached.attractions.any((CityAttraction e) => e.photoUrl != null))) {
      return cached;
    }

    final String apiKey = AmapConfig.webServiceKey;
    if (apiKey.isEmpty) {
      return CityGuide(
        cityName: cityName,
        intro: _fallbackIntro(cityName, const <CityAttraction>[]),
        attractions: const <CityAttraction>[],
      );
    }

    try {
      final List<CityAttraction> attractions = await _searchAttractions(
        apiKey: apiKey,
        cityName: cityName,
        location: location,
      );
      final CityGuide guide = CityGuide(
        cityName: cityName,
        intro: _fallbackIntro(cityName, attractions),
        attractions: attractions,
      );
      _cache[key] = guide;
      return guide;
    } catch (_) {
      return CityGuide(
        cityName: cityName,
        intro: _fallbackIntro(cityName, const <CityAttraction>[]),
        attractions: const <CityAttraction>[],
      );
    }
  }

  static Future<List<CityAttraction>> _searchAttractions({
    required String apiKey,
    required String cityName,
    LatLng? location,
  }) async {
    final Map<String, String> query = <String, String>{
      'key': apiKey,
      'keywords': '景点',
      'types': _scenicTypes,
      'city': cityName,
      'citylimit': 'true',
      'offset': '8',
      'page': '1',
      'extensions': 'all',
      'output': 'JSON',
    };
    if (location != null) {
      query['location'] =
          '${location.longitude.toStringAsFixed(6)},${location.latitude.toStringAsFixed(6)}';
    }

    final Uri uri = Uri.parse(_placeTextUrl).replace(queryParameters: query);
    final http.Response response = await http
        .get(uri)
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      return const <CityAttraction>[];
    }

    final dynamic decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      return const <CityAttraction>[];
    }
    if (decoded['status']?.toString() != '1') {
      return const <CityAttraction>[];
    }

    final dynamic pois = decoded['pois'];
    if (pois is! List) {
      return const <CityAttraction>[];
    }

    final List<CityAttraction> output = <CityAttraction>[];
    for (final dynamic item in pois) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final String name = item['name']?.toString().trim() ?? '';
      if (name.isEmpty) {
        continue;
      }
      final String id = item['id']?.toString() ?? name;
      final Map<String, dynamic>? biz = item['biz_ext'] is Map<String, dynamic>
          ? item['biz_ext'] as Map<String, dynamic>
          : null;
      output.add(
        CityAttraction(
          id: id,
          name: name,
          address: _stringOrNull(item['address']),
          districtName: _stringOrNull(item['adname']),
          type: _shortType(item['type']?.toString()),
          rating: _stringOrNull(biz?['rating']),
          opentime: _stringOrNull(biz?['opentime'] ?? item['opentime2']),
          cost: _stringOrNull(biz?['cost']),
          location: _parseLocation(item['location']?.toString()),
          tag: _stringOrNull(item['tag']),
          photoUrl: _photoUrl(item['photos']),
        ),
      );
      if (output.length >= 6) {
        break;
      }
    }
    return output;
  }

  static String _fallbackIntro(String cityName, List<CityAttraction> spots) {
    final String city = _normalizeCity(cityName);
    if (spots.isEmpty) {
      return '$city是一座值得慢慢探索的城市。点亮后可添加旅行记忆，记录你在这里的足迹与故事。';
    }
    final String highlights =
        spots.take(3).map((CityAttraction e) => e.name).join('、');
    return '$city汇集了丰富的人文与自然景观。热门去处包括$highlights等，适合安排一次深度旅行。';
  }

  static String _normalizeCity(String name) {
    return name
        .trim()
        .replaceAll(RegExp(r'(市|地区|盟|特别行政区)$'), '');
  }

  static String? _stringOrNull(Object? value) {
    final String text = value?.toString().trim() ?? '';
    if (text.isEmpty || text == '[]') {
      return null;
    }
    return text;
  }

  static String? _shortType(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final List<String> parts =
        raw.split(';').where((String e) => e.trim().isNotEmpty).toList();
    if (parts.isEmpty) {
      return null;
    }
    return parts.last.trim();
  }

  static String? _photoUrl(Object? photos) {
    if (photos is! List || photos.isEmpty) {
      return null;
    }
    final Object? first = photos.first;
    if (first is! Map) {
      return null;
    }
    final String? url = _stringOrNull(first['url']);
    if (url == null) {
      return null;
    }
    if (url.startsWith('http://')) {
      return 'https://${url.substring('http://'.length)}';
    }
    return url;
  }

  static LatLng? _parseLocation(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final List<String> parts = raw.split(',');
    if (parts.length < 2) {
      return null;
    }
    final double? lng = double.tryParse(parts[0]);
    final double? lat = double.tryParse(parts[1]);
    if (lat == null || lng == null) {
      return null;
    }
    return LatLng(lat, lng);
  }
}
