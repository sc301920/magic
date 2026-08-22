import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../config/amap_config.dart';
import '../data/city_name_utils.dart';
import '../models/travel_city.dart';

/// 高德 POI 搜索结果（景点、岛屿、景区等具体地点）。
class AmapPlaceHit {
  const AmapPlaceHit({
    required this.id,
    required this.name,
    required this.location,
    this.address,
    this.district,
    this.adcode,
    this.typeLabel,
  });

  final String id;
  final String name;
  final LatLng location;
  final String? address;
  final String? district;
  final String? adcode;
  final String? typeLabel;

  String? get subtitle {
    final String? label = AmapPlaceSearchService.formatPlaceRegionLabel(
      name: name,
      district: district,
      address: address,
    );
    if (label == null || label.isEmpty) {
      return '地点';
    }
    return '$label · 地点';
  }

  /// 按用户关键词与原文，选取更合适的展示名（避免子景点名覆盖主地名）。
  String displayNameFor(String query, {String? contextText}) {
    return AmapPlaceSearchService.preferredDisplayName(
      poiName: name,
      query: query,
      contextText: contextText,
    );
  }

  bool get isInChina => isLatLngInChina(location);

  TravelCity toTravelCity() {
    return TravelCity(
      name: name,
      coordinate: location,
      days: 0,
      photos: 0,
    );
  }
}

/// 地图搜索：高德 InputTips + Place Text（POI 兜底）。
abstract final class AmapPlaceSearchService {
  static const String _inputTipsUrl =
      'https://restapi.amap.com/v3/assistant/inputtips';
  static const String _placeTextUrl = 'https://restapi.amap.com/v3/place/text';

  static const Set<String> _blockedNameSuffixes = <String>{
    '停车场',
    '加油站',
    '卫生间',
    '厕所',
    '充电桩',
    '公交站',
    '地铁站',
  };

  static const List<String> _transportNoiseTokens = <String>[
    '航站楼',
    'T1',
    'T2',
    'T3',
    '国内出发',
    '国内到达',
    '出发层',
    '到达层',
    '登机口',
    '候机',
    '值机',
    '收费站',
    '服务区',
    '出入口',
  ];

  static const List<String> _facilitySubPoiTokens = <String>[
    '检票',
    '入口',
    '出口',
    '售票',
    '闸机',
    '大门',
    '游客中心',
    '服务中心',
    '咨询处',
    '咨询中心',
    '寄存',
    '医务',
    '母婴',
    '换乘',
    '落客',
    '上客',
  ];

  /// 输入联想：优先 POI；InputTips 无结果时用 Place Text 补全。
  static Future<List<AmapPlaceHit>> suggestPlaces(
    String keywords, {
    LatLng? near,
    int limit = 8,
    String? cityLimit,
    String? contextText,
  }) async {
    final String query = keywords.trim();
    if (query.length < 2) {
      return const <AmapPlaceHit>[];
    }

    final int fetchLimit = math.max(limit * 3, 18);
    List<AmapPlaceHit> hits = _filterAndRankHits(
      await _suggestFromInputTips(
        query,
        near: near,
        limit: fetchLimit,
        cityLimit: cityLimit,
      ),
      query,
      near: near,
      contextText: contextText,
      limit: limit,
    );

    if (hits.isEmpty && cityLimit != null) {
      hits = _filterAndRankHits(
        await _suggestFromInputTips(
          query,
          near: near,
          limit: fetchLimit,
        ),
        query,
        near: near,
        contextText: contextText,
        limit: limit,
      );
    }

    if (hits.isEmpty) {
      hits = _filterAndRankHits(
        await searchPlaces(
          query,
          near: near,
          limit: fetchLimit,
          cityLimit: cityLimit,
        ),
        query,
        near: near,
        contextText: contextText,
        limit: limit,
      );
    }

    return hits;
  }

  static Future<List<AmapPlaceHit>> _suggestFromInputTips(
    String keywords, {
    LatLng? near,
    int limit = 8,
    String? cityLimit,
  }) async {
    final String query = keywords.trim();
    if (query.length < 2) {
      return const <AmapPlaceHit>[];
    }
    final String apiKey = AmapConfig.webServiceKey;
    if (apiKey.isEmpty) {
      return const <AmapPlaceHit>[];
    }

    final Map<String, String> params = <String, String>{
      'key': apiKey,
      'keywords': query,
      'datatype': 'poi',
      'output': 'JSON',
    };
    if (near != null) {
      params['location'] =
          '${near.longitude.toStringAsFixed(6)},${near.latitude.toStringAsFixed(6)}';
    }
    if (cityLimit != null && cityLimit.trim().isNotEmpty) {
      params['city'] = cityLimit.trim();
      params['citylimit'] = 'true';
    }

    try {
      final Uri uri = Uri.parse(_inputTipsUrl).replace(queryParameters: params);
      final http.Response response =
          await http.get(uri).timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) {
        return const <AmapPlaceHit>[];
      }
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> ||
          decoded['status']?.toString() != '1') {
        return const <AmapPlaceHit>[];
      }
      final dynamic tips = decoded['tips'];
      if (tips is! List) {
        return const <AmapPlaceHit>[];
      }

      final List<AmapPlaceHit> output = <AmapPlaceHit>[];
      final Set<String> seen = <String>{};
      for (final dynamic raw in tips) {
        if (raw is! Map) {
          continue;
        }
        final AmapPlaceHit? hit = _parseTip(Map<String, dynamic>.from(raw));
        if (hit == null || !hit.isInChina || !_isUsefulPlace(hit.name)) {
          continue;
        }
        final String dedupeKey =
            '${_normalizeForDedupe(hit.name)}@${hit.location.latitude.toStringAsFixed(3)},${hit.location.longitude.toStringAsFixed(3)}';
        if (!seen.add(dedupeKey)) {
          continue;
        }
        output.add(hit);
        if (output.length >= limit) {
          break;
        }
      }
      return output;
    } catch (_) {
      return const <AmapPlaceHit>[];
    }
  }

  /// 提交搜索：取与关键词最匹配的一条 POI。
  static Future<AmapPlaceHit?> resolveBestMatch(
    String keywords, {
    String? contextText,
    LatLng? near,
    String? cityLimit,
  }) async {
    final String query = normalizePlaceQuery(keywords, contextText: contextText);
    if (query.isEmpty) {
      return null;
    }
    final List<AmapPlaceHit> hits = await suggestPlaces(
      query,
      near: near,
      limit: 10,
      cityLimit: cityLimit,
      contextText: contextText,
    );
    if (hits.isEmpty) {
      return null;
    }
    return hits.first;
  }

  /// 去掉 AI/高德返回的子景点后缀（如 涠洲岛-滴水丹屏 → 涠洲岛）。
  static String normalizePlaceQuery(
    String raw, {
    String? contextText,
  }) {
    final String name = raw.trim();
    if (name.isEmpty) {
      return name;
    }
    if (!name.contains('-') && !name.contains('·')) {
      return name;
    }
    final String primary = name.split(RegExp(r'[-·]')).first.trim();
    if (primary.length < 2) {
      return name;
    }
    final String context = contextText?.replaceAll(RegExp(r'\s+'), '') ?? '';
    if (context.isEmpty) {
      return primary;
    }
    if (context.contains(name)) {
      return name;
    }
    if (context.contains(primary)) {
      return primary;
    }
    return name;
  }

  static String preferredDisplayName({
    required String poiName,
    required String query,
    String? contextText,
  }) {
    final String q = normalizePlaceQuery(query, contextText: contextText);
    final String poi = poiName.trim();
    if (poi == q || poi.startsWith('$q-') || poi.startsWith('$q·')) {
      return q;
    }
    final String context = contextText?.replaceAll(RegExp(r'\s+'), '') ?? '';
    if (context.contains(q) && !context.contains(poi)) {
      if (poi.startsWith(q)) {
        return q;
      }
      if (poi.contains('-')) {
        final String primary = poi.split('-').first.trim();
        if (primary == q || context.contains(primary)) {
          return primary;
        }
      }
    }
    return poi;
  }

  /// 格式化行政区展示（避免 POI 元数据误标为 mainland 区划）。
  static String? formatPlaceRegionLabel({
    required String name,
    String? district,
    String? address,
  }) {
    final String blob = '${district ?? ''}${address ?? ''}'.trim();
    if (blob.isEmpty) {
      return null;
    }

    // 海岛类：优先从地址/名称提取真实归属（如涠洲岛属北海，非海城区 mainland）
    if (name.contains('涠洲') || blob.contains('涠洲')) {
      return '北海 · 涠洲岛';
    }
    if (name.contains('东山岛') || blob.contains('东山岛')) {
      return '漳州 · 东山岛';
    }
    if (name.contains('南澳') || blob.contains('南澳岛')) {
      return '汕头 · 南澳岛';
    }

    final RegExp cityRe = RegExp(r'([\u4e00-\u9fff]{2,9}市)');
    final Iterable<RegExpMatch> cities = cityRe.allMatches(blob);
    if (cities.isNotEmpty) {
      final String city = cities.last.group(1)!;
      final String shortCity = city.replaceAll('市', '');
      if (name.contains('岛') && !name.startsWith(shortCity)) {
        final String island = name.split(RegExp(r'[-·]')).first.trim();
        if (island.endsWith('岛')) {
          return '$shortCity · $island';
        }
      }
      final RegExp countyRe = RegExp(r'([\u4e00-\u9fff]{2,9}[县区])');
      final List<RegExpMatch> counties = countyRe.allMatches(blob).toList();
      if (counties.isNotEmpty) {
        final String countyName = counties.last.group(1)!;
        if (!countyName.contains(shortCity)) {
          return '$shortCity · $countyName';
        }
      }
      return city;
    }

    if (district != null && district.length <= 16) {
      return district;
    }
    return blob.length > 20 ? blob.substring(blob.length - 12) : blob;
  }

  /// 关键词全国 POI 检索。
  static Future<List<AmapPlaceHit>> searchPlaces(
    String keywords, {
    int limit = 10,
    LatLng? near,
    String? cityLimit,
  }) async {
    final String query = keywords.trim();
    if (query.isEmpty) {
      return const <AmapPlaceHit>[];
    }
    final String apiKey = AmapConfig.webServiceKey;
    if (apiKey.isEmpty) {
      return const <AmapPlaceHit>[];
    }

    final Map<String, String> params = <String, String>{
      'key': apiKey,
      'keywords': query,
      'offset': limit.toString(),
      'page': '1',
      'extensions': 'all',
      'output': 'JSON',
    };
    if (near != null) {
      params['location'] =
          '${near.longitude.toStringAsFixed(6)},${near.latitude.toStringAsFixed(6)}';
    }
    if (cityLimit != null && cityLimit.trim().isNotEmpty) {
      params['city'] = cityLimit.trim();
      params['citylimit'] = 'true';
    }

    try {
      final Uri uri = Uri.parse(_placeTextUrl).replace(queryParameters: params);
      final http.Response response =
          await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        return const <AmapPlaceHit>[];
      }
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> ||
          decoded['status']?.toString() != '1') {
        return const <AmapPlaceHit>[];
      }
      final dynamic pois = decoded['pois'];
      if (pois is! List) {
        return const <AmapPlaceHit>[];
      }

      final List<AmapPlaceHit> output = <AmapPlaceHit>[];
      for (final dynamic raw in pois) {
        if (raw is! Map) {
          continue;
        }
        final AmapPlaceHit? hit = _parsePoi(Map<String, dynamic>.from(raw));
        if (hit == null || !hit.isInChina || !_isUsefulPlace(hit.name)) {
          continue;
        }
        output.add(hit);
        if (output.length >= limit) {
          break;
        }
      }
      return output;
    } catch (_) {
      return const <AmapPlaceHit>[];
    }
  }

  static List<AmapPlaceHit> _filterAndRankHits(
    List<AmapPlaceHit> hits,
    String query, {
    LatLng? near,
    String? contextText,
    required int limit,
  }) {
    if (hits.isEmpty) {
      return const <AmapPlaceHit>[];
    }

    final List<_ScoredHit> scored = <_ScoredHit>[];
    final String q = normalizePlaceQuery(query, contextText: contextText);
    for (final AmapPlaceHit hit in hits) {
      if (_isTransportNoise(hit.name, query)) {
        continue;
      }
      if (_isEmbeddedPlaceName(hit.name, query)) {
        continue;
      }
      if (_isRedundantSubPoi(hit.name, q, rawQuery: query)) {
        continue;
      }
      final int score = _relevanceScore(
        hit,
        query,
        near: near,
        contextText: contextText,
      );
      if (score < 15) {
        continue;
      }
      scored.add(_ScoredHit(hit: hit, score: score));
    }

    scored.sort(
      (_ScoredHit a, _ScoredHit b) => b.score.compareTo(a.score),
    );

    final List<AmapPlaceHit> output = <AmapPlaceHit>[];
    final Set<String> seen = <String>{};
    final bool hasExactMainPoi = scored.any(
      (_ScoredHit item) => item.hit.name == q,
    );
    for (final _ScoredHit item in scored) {
      if (hasExactMainPoi && _isCompoundSubPoi(item.hit.name, q)) {
        continue;
      }
      final String key = _normalizeForDedupe(item.hit.name);
      if (!seen.add(key)) {
        continue;
      }
      output.add(item.hit);
      if (output.length >= limit) {
        break;
      }
    }
    return output;
  }

  /// 主 POI 下的子设施/项目（如 长隆海洋王国-检票处、-超级激流）。
  static bool _isRedundantSubPoi(
    String name,
    String normalizedQuery, {
    required String rawQuery,
  }) {
    final String poi = name.trim();
    final String q = normalizedQuery.trim();
    if (poi.isEmpty || q.isEmpty || poi == q) {
      return false;
    }
    if (!_isCompoundSubPoi(poi, q)) {
      return false;
    }
    final String suffix = _compoundSuffix(poi, q);
    if (suffix.isEmpty) {
      return false;
    }
    if (_isFacilitySuffix(suffix)) {
      return true;
    }
    // 用户搜的是完整主名（未带子项关键词）→ 联想里隐藏子 POI。
    if (!_rawQueryMentionsSuffix(rawQuery, suffix)) {
      return true;
    }
    return false;
  }

  static bool _isCompoundSubPoi(String name, String query) {
    return name.startsWith('$query-') ||
        name.startsWith('$query·') ||
        (name.contains('-') && name.split('-').first.trim() == query);
  }

  static String _compoundSuffix(String name, String query) {
    if (name.startsWith('$query-')) {
      return name.substring(query.length + 1).trim();
    }
    if (name.startsWith('$query·')) {
      return name.substring(query.length + 1).trim();
    }
    if (name.contains('-')) {
      return name.split('-').skip(1).join('-').trim();
    }
    return '';
  }

  static bool _isFacilitySuffix(String suffix) {
    final String core = suffix
        .replaceAll(RegExp(r'[\(（].*?[\)）]'), '')
        .trim();
    for (final String token in _facilitySubPoiTokens) {
      if (core.contains(token)) {
        return true;
      }
    }
    return false;
  }

  static bool _rawQueryMentionsSuffix(String rawQuery, String suffix) {
    final String q = rawQuery.replaceAll(RegExp(r'\s+'), '');
    final String core = suffix
        .replaceAll(RegExp(r'[\(（].*?[\)）]'), '')
        .trim();
    if (core.length < 2) {
      return false;
    }
    if (q.contains(core)) {
      return true;
    }
    if (core.length >= 3 && q.contains(core.substring(0, 3))) {
      return true;
    }
    return false;
  }

  static int _relevanceScore(
    AmapPlaceHit hit,
    String query, {
    LatLng? near,
    String? contextText,
  }) {
    final String q = normalizePlaceQuery(query, contextText: contextText);
    int score = _matchScore(hit.name, q);

    if (hit.name == q) {
      score += 55;
    } else if (hit.name.startsWith('$q-') || hit.name.startsWith('$q·')) {
      score -= 35;
    } else if (hit.name.contains('-') &&
        !q.contains('-') &&
        hit.name.split('-').first.trim() == q) {
      score -= 25;
    }

    final String regionText =
        '${hit.district ?? ''}${hit.address ?? ''}${hit.adcode ?? ''}';
    if (regionText.contains(q)) {
      score += 45;
    }

    if (hit.name.startsWith(q)) {
      score += 25;
    }

    final String? type = hit.typeLabel;
    if (type != null &&
        (type.contains('风景') ||
            type.contains('旅游') ||
            type.contains('岛屿') ||
            type.contains('自然'))) {
      score += 15;
    }
    if (type != null &&
        (type.contains('风景名胜') || type.contains('岛屿'))) {
      score += 10;
    }

    if (near != null) {
      const Distance distance = Distance();
      final double km =
          distance.as(LengthUnit.Kilometer, near, hit.location);
      if (km <= 80) {
        score += 30;
      } else if (km <= 250) {
        score += 12;
      } else if (km >= 700) {
        score -= 35;
      }
    }

    final String context = contextText?.replaceAll(RegExp(r'\s+'), '') ?? '';
    if (context.isNotEmpty) {
      if (context.contains(hit.name)) {
        score += 40;
      } else if (context.contains(q) && !hit.name.contains('-')) {
        score += 20;
      } else if (hit.name.contains(q) && context.contains(q)) {
        score += 15;
      }
      final String? district = hit.district;
      if (district != null &&
          district.isNotEmpty &&
          context.contains(district.replaceAll(RegExp(r'[市县区]$'), ''))) {
        score += 12;
      }
    }

    return score;
  }

  /// 关键词嵌在其他地名中（如搜「平潭」却出现「惠州平潭机场」）。
  static bool _isEmbeddedPlaceName(String name, String query) {
    if (!name.contains(query)) {
      return false;
    }
    if (name.startsWith(query) || name.startsWith('$query岛')) {
      return false;
    }
    final int idx = name.indexOf(query);
    if (idx <= 0) {
      return false;
    }
    final String before = name.substring(0, idx);
    return RegExp(r'[\u4e00-\u9fff]{2,4}$').hasMatch(before);
  }

  static bool _isTransportNoise(String name, String query) {
    if (query.contains('机场') ||
        query.contains('航站楼') ||
        query.contains('车站') ||
        query.contains('高铁')) {
      return false;
    }
    for (final String token in _transportNoiseTokens) {
      if (name.contains(token)) {
        return true;
      }
    }
    if (name.contains('机场') && _isEmbeddedPlaceName(name, query)) {
      return true;
    }
    return false;
  }

  static String _normalizeForDedupe(String name) {
    return name
        .replaceAll(RegExp(r'\(.+\)$'), '')
        .replaceAll(RegExp(r'（.+）$'), '')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();
  }

  static AmapPlaceHit? _parseTip(Map<String, dynamic> item) {
    final String name = item['name']?.toString().trim() ?? '';
    if (name.isEmpty) {
      return null;
    }
    final LatLng? location = _parseLocation(item['location']?.toString());
    if (location == null) {
      return null;
    }
    return AmapPlaceHit(
      id: item['id']?.toString() ?? name,
      name: name,
      location: location,
      address: _stringOrNull(item['address']),
      district: _stringOrNull(item['district']),
      adcode: _stringOrNull(item['adcode']),
    );
  }

  static AmapPlaceHit? _parsePoi(Map<String, dynamic> item) {
    final String name = item['name']?.toString().trim() ?? '';
    if (name.isEmpty) {
      return null;
    }
    final LatLng? location = _parseLocation(item['location']?.toString());
    if (location == null) {
      return null;
    }
    return AmapPlaceHit(
      id: item['id']?.toString() ?? name,
      name: name,
      location: location,
      address: _stringOrNull(item['address']),
      district: _stringOrNull(item['adname'] ?? item['cityname']),
      adcode: _stringOrNull(item['adcode']),
      typeLabel: _shortType(item['type']?.toString()),
    );
  }

  static bool _isUsefulPlace(String name) {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    for (final String suffix in _blockedNameSuffixes) {
      if (trimmed.endsWith(suffix)) {
        return false;
      }
    }
    return true;
  }

  static int _matchScore(String name, String query) {
    final String n = name.trim();
    final String q = query.trim();
    if (n == q) {
      return 100;
    }
    if (n.contains(q) || q.contains(n)) {
      return 80;
    }
    final String n0 = n.replaceAll(RegExp(r'\s+'), '');
    final String q0 = q.replaceAll(RegExp(r'\s+'), '');
    if (n0 == q0) {
      return 90;
    }
    if (n0.contains(q0) || q0.contains(n0)) {
      return 70;
    }
    return 10;
  }

  static String? _stringOrNull(Object? value) {
    final String text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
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

  static LatLng? _parseLocation(String? raw) {
    if (raw == null || raw.isEmpty || raw == '[]') {
      return null;
    }
    final List<String> parts = raw.split(',');
    if (parts.length < 2) {
      return null;
    }
    final double? lng = double.tryParse(parts[0].trim());
    final double? lat = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) {
      return null;
    }
    return LatLng(lat, lng);
  }
}

class _ScoredHit {
  const _ScoredHit({required this.hit, required this.score});

  final AmapPlaceHit hit;
  final int score;
}
