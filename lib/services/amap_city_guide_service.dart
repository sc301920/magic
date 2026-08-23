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
  static const String _districtUrl = 'https://restapi.amap.com/v3/config/district';
  static final Map<String, CityGuide> _cache = <String, CityGuide>{};
  static const String _cacheVersion = 'v6';

  /// 城市/周边景点最多展示条数（高德单页 offset 建议不超过 25）。
  static const int _maxAttractions = 20;

  static String _cacheKey(String raw) => '$_cacheVersion:$raw';

  /// 高德「普通地名」类：应按城市介绍处理，而不是景点 POI。
  static bool _isAdminToponym(String? typeOrLabel) {
    final String t = typeOrLabel?.trim() ?? '';
    if (t.isEmpty) {
      return false;
    }
    return t.contains('市级地名') ||
        t.contains('县级地名') ||
        t.contains('省级地名') ||
        t.contains('区县级地名') ||
        t.contains('地级市') ||
        t.contains('直辖市');
  }

  /// 获取具体地点介绍 + 周边景点（POI 模式）。
  static Future<CityGuide> fetchPlaceGuide({
    required String placeName,
    required LatLng location,
  }) async {
    final String key = _cacheKey(
      'poi:${_normalizeCity(placeName)}@${location.latitude},${location.longitude}',
    );
    final CityGuide? cached = _cache[key];
    if (cached != null) {
      return cached;
    }

    final String apiKey = AmapConfig.webServiceKey;
    if (apiKey.isEmpty) {
      return CityGuide(
        cityName: placeName,
        intro: _composePoiIntro(
          placeName: placeName,
          detail: null,
          anchor: null,
          nearby: const <CityAttraction>[],
        ),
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

      // 市/区级行政地名 → 走城市介绍。
      if (_isAdminToponym(anchor?.typeLabel)) {
        final CityGuide cityGuide = await fetchGuide(
          cityName: placeName,
          location: location,
        );
        _cache[key] = cityGuide;
        return cityGuide;
      }

      Map<String, dynamic>? detail;
      if (anchor != null && anchor.id.isNotEmpty) {
        detail = await _fetchPoiDetail(apiKey: apiKey, id: anchor.id);
        if (_isAdminToponym(detail?['type']?.toString()) ||
            _isAdminToponym(detail?['keytag']?.toString())) {
          final CityGuide cityGuide = await fetchGuide(
            cityName: placeName,
            location: location,
          );
          _cache[key] = cityGuide;
          return cityGuide;
        }
      }

      final List<CityAttraction> nearby = await _searchNearbyScenic(
        apiKey: apiKey,
        location: anchor?.location ?? location,
      );

      final CityGuide guide = CityGuide(
        cityName: placeName,
        intro: _composePoiIntro(
          placeName: placeName,
          detail: detail,
          anchor: anchor,
          nearby: nearby,
        ),
        attractions: nearby,
      );
      _cache[key] = guide;
      return guide;
    } catch (_) {
      return CityGuide(
        cityName: placeName,
        intro: _composePoiIntro(
          placeName: placeName,
          detail: null,
          anchor: null,
          nearby: const <CityAttraction>[],
        ),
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
      'offset': '25',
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
      if (output.length >= _maxAttractions) {
        break;
      }
    }
    return output;
  }

  static String _composePoiIntro({
    required String placeName,
    required Map<String, dynamic>? detail,
    required AmapPlaceHit? anchor,
    required List<CityAttraction> nearby,
  }) {
    final String place = placeName.trim();
    final Map<String, dynamic> src = detail ?? <String, dynamic>{};

    final String? amapIntro = _extractAmapIntro(src);
    if (amapIntro != null) {
      return amapIntro;
    }

    final List<String> parts = <String>[];
    final String? typeLabel = _meaningfulTypeLabel(
      _stringOrNull(src['type']) ?? anchor?.typeLabel,
    );
    final String? address = _stringOrNull(src['address']) ?? anchor?.address;
    final String? district =
        _stringOrNull(src['adname']) ?? anchor?.district;
    final Map<String, dynamic>? biz = src['biz_ext'] is Map
        ? Map<String, dynamic>.from(src['biz_ext'] as Map)
        : null;
    final String? rating = _stringOrNull(biz?['rating']);
    final String? opentime =
        _stringOrNull(biz?['opentime'] ?? biz?['open_time'] ?? src['opentime2']);

    if (district != null && district.isNotEmpty) {
      parts.add('$place位于$district');
    } else if (address != null && address.isNotEmpty) {
      parts.add('$place位于$address');
    } else {
      parts.add(place);
    }
    if (typeLabel != null) {
      parts.add('属$typeLabel');
    }
    if (rating != null) {
      parts.add('评分 $rating');
    }
    if (opentime != null) {
      parts.add('开放时间 $opentime');
    }
    if (nearby.isNotEmpty) {
      final String highlights =
          nearby.take(3).map((CityAttraction e) => e.name).join('、');
      parts.add('周边还有$highlights等');
    }
    return '${parts.join('，')}。';
  }

  static String? _meaningfulTypeLabel(String? raw) {
    final String? short = _shortType(raw);
    if (short == null || short.isEmpty) {
      return null;
    }
    if (_isAdminToponym(short) || short.contains('地名')) {
      return null;
    }
    return short;
  }

  static String? _extractAmapIntro(Map<String, dynamic> item) {
    final Map<String, dynamic>? biz = item['biz_ext'] is Map
        ? Map<String, dynamic>.from(item['biz_ext'] as Map)
        : null;
    for (final String? candidate in <String?>[
      _stringOrNull(biz?['intro']),
      _stringOrNull(item['intro']),
      _stringOrNull(item['tag']),
    ]) {
      if (candidate == null) {
        continue;
      }
      final String text = candidate.trim();
      if (text.length < 12) {
        continue;
      }
      if (_isAdminToponym(text) || text == '地级市' || text == '县级市') {
        continue;
      }
      if (text.contains(',') && text.length < 24) {
        continue;
      }
      return text.endsWith('。') ? text : '$text。';
    }
    return null;
  }

  static Future<Map<String, dynamic>?> _fetchPoiDetail({
    required String apiKey,
    required String id,
  }) async {
    final Uri uri = Uri.parse('https://restapi.amap.com/v3/place/detail')
        .replace(queryParameters: <String, String>{
      'key': apiKey,
      'id': id,
      'output': 'JSON',
    });
    final http.Response response =
        await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      return null;
    }
    final dynamic decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> ||
        decoded['status']?.toString() != '1') {
      return null;
    }
    final dynamic pois = decoded['pois'];
    if (pois is! List || pois.isEmpty || pois.first is! Map) {
      return null;
    }
    return Map<String, dynamic>.from(pois.first as Map);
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
    final String key = _cacheKey(_normalizeCity(cityName));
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
        intro: _composeCityIntro(
          cityName: cityName,
          district: null,
          admin: null,
          spots: const <CityAttraction>[],
        ),
        attractions: const <CityAttraction>[],
      );
    }

    try {
      final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
        _searchAttractions(
          apiKey: apiKey,
          cityName: cityName,
          location: location,
        ),
        _fetchDistrictMeta(apiKey: apiKey, cityName: cityName),
        _fetchCityAdminMeta(apiKey: apiKey, cityName: cityName),
      ]);
      final List<CityAttraction> attractions =
          results[0] as List<CityAttraction>? ?? const <CityAttraction>[];
      final _DistrictMeta? district = results[1] as _DistrictMeta?;
      final _CityAdminMeta? admin = results[2] as _CityAdminMeta?;
      final CityGuide guide = CityGuide(
        cityName: cityName,
        intro: _composeCityIntro(
          cityName: cityName,
          district: district,
          admin: admin,
          spots: attractions,
        ),
        attractions: attractions,
      );
      _cache[key] = guide;
      return guide;
    } catch (_) {
      return CityGuide(
        cityName: cityName,
        intro: _composeCityIntro(
          cityName: cityName,
          district: null,
          admin: null,
          spots: const <CityAttraction>[],
        ),
        attractions: const <CityAttraction>[],
      );
    }
  }

  static Future<_CityAdminMeta?> _fetchCityAdminMeta({
    required String apiKey,
    required String cityName,
  }) async {
    final String keyword = cityName.trim().isEmpty
        ? cityName
        : (cityName.endsWith('市') ? cityName : '$cityName市');
    final Map<String, String> query = <String, String>{
      'key': apiKey,
      'keywords': keyword,
      'types': '190104|190105|190106|190102|190103',
      'city': cityName,
      'citylimit': 'false',
      'offset': '5',
      'page': '1',
      'extensions': 'all',
      'output': 'JSON',
    };
    final Uri uri = Uri.parse(_placeTextUrl).replace(queryParameters: query);
    final http.Response response =
        await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      return null;
    }
    final dynamic decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> ||
        decoded['status']?.toString() != '1') {
      return null;
    }
    final dynamic pois = decoded['pois'];
    if (pois is! List || pois.isEmpty) {
      return null;
    }

    Map<String, dynamic>? best;
    final String want = _normalizeCity(cityName);
    for (final dynamic raw in pois) {
      if (raw is! Map) {
        continue;
      }
      final Map<String, dynamic> item = Map<String, dynamic>.from(raw);
      final String name = _normalizeCity(item['name']?.toString() ?? '');
      if (name == want || name.contains(want) || want.contains(name)) {
        best = item;
        break;
      }
    }
    best ??= Map<String, dynamic>.from(pois.first as Map);

    Map<String, dynamic> detail = best;
    final String? id = _stringOrNull(best['id']);
    if (id != null) {
      final Map<String, dynamic>? full =
          await _fetchPoiDetail(apiKey: apiKey, id: id);
      if (full != null) {
        detail = full;
      }
    }

    return _CityAdminMeta(
      provinceName: _stringOrNull(detail['pname']),
      cityName: _stringOrNull(detail['cityname']),
      intro: _extractAmapIntro(detail),
      keytag: _stringOrNull(detail['keytag']),
    );
  }

  static Future<_DistrictMeta?> _fetchDistrictMeta({
    required String apiKey,
    required String cityName,
  }) async {
    final Map<String, String> query = <String, String>{
      'key': apiKey,
      'keywords': cityName,
      'subdistrict': '1',
      'extensions': 'base',
      'output': 'JSON',
    };
    final Uri uri = Uri.parse(_districtUrl).replace(queryParameters: query);
    final http.Response response =
        await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      return null;
    }
    final dynamic decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> ||
        decoded['status']?.toString() != '1') {
      return null;
    }
    final dynamic districts = decoded['districts'];
    if (districts is! List || districts.isEmpty) {
      return null;
    }
    final dynamic first = districts.first;
    if (first is! Map) {
      return null;
    }
    final Map<String, dynamic> root = Map<String, dynamic>.from(first);
    final String name = root['name']?.toString().trim() ?? '';
    final String level = root['level']?.toString().trim() ?? '';
    final List<String> children = <String>[];
    final dynamic childList = root['districts'];
    if (childList is List) {
      for (final dynamic child in childList) {
        if (child is! Map) {
          continue;
        }
        final String childName = child['name']?.toString().trim() ?? '';
        if (childName.isEmpty) {
          continue;
        }
        children.add(childName);
        if (children.length >= 6) {
          break;
        }
      }
    }
    if (name.isEmpty && children.isEmpty) {
      return null;
    }
    return _DistrictMeta(
      name: name.isEmpty ? cityName : name,
      level: level,
      children: children,
    );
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
      'offset': '25',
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
      if (output.length >= _maxAttractions) {
        break;
      }
    }
    return output;
  }

  static String _composeCityIntro({
    required String cityName,
    required _DistrictMeta? district,
    required _CityAdminMeta? admin,
    required List<CityAttraction> spots,
  }) {
    final String city = _normalizeCity(cityName);

    final String? amapIntro = admin?.intro;
    if (amapIntro != null && amapIntro.trim().isNotEmpty) {
      if (spots.isEmpty) {
        return amapIntro;
      }
      final String highlights =
          spots.take(3).map((CityAttraction e) => e.name).join('、');
      return '$amapIntro热门景点包括$highlights等。';
    }

    final List<String> sentences = <String>[];
    final String? province = admin?.provinceName;
    if (province != null && province.isNotEmpty) {
      sentences.add('$city位于$province。');
    } else if (district != null) {
      final String levelLabel = _districtLevelLabel(district.level);
      if (levelLabel.isNotEmpty) {
        sentences.add('$city是$levelLabel。');
      }
    }

    if (district != null && district.children.isNotEmpty) {
      final String childText = district.children.take(5).join('、');
      final String more = district.children.length > 5 ? '等' : '';
      sentences.add('下辖$childText$more。');
    }

    if (spots.isNotEmpty) {
      final String highlights =
          spots.take(3).map((CityAttraction e) => e.name).join('、');
      sentences.add('热门景点包括$highlights等。');
    } else if (sentences.isEmpty) {
      sentences.add('$city是一座值得慢慢探索的城市。');
    }

    return sentences.join();
  }

  static String _districtLevelLabel(String level) {
    switch (level) {
      case 'province':
        return '省级行政区';
      case 'city':
        return '地级市';
      case 'district':
        return '区县';
      default:
        return '';
    }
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

class _DistrictMeta {
  const _DistrictMeta({
    required this.name,
    required this.level,
    required this.children,
  });

  final String name;
  final String level;
  final List<String> children;
}

class _CityAdminMeta {
  const _CityAdminMeta({
    this.provinceName,
    this.cityName,
    this.intro,
    this.keytag,
  });

  final String? provinceName;
  final String? cityName;
  final String? intro;
  final String? keytag;
}
