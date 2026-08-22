import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../models/travel_city.dart';
import '../models/visited_records.dart';
import '../data/city_name_utils.dart';
import 'api_client.dart';
import 'auth_service.dart';

class LocationException implements Exception {
  LocationException(this.message, {this.code});

  final String message;
  final String? code;

  bool get isQuotaExceeded =>
      code == 'quota_exceeded' || message.contains('套餐上限');

  @override
  String toString() => message;
}

/// 用户地点（`/v1/locations`）同步。
class LocationService extends ChangeNotifier {
  LocationService._();

  static final LocationService instance = LocationService._();

  final ApiClient _api = ApiClient.instance;

  List<TravelCity> _visited = <TravelCity>[];
  List<TravelCity> _wishlist = <TravelCity>[];
  bool _loading = false;

  List<TravelCity> get visited => List<TravelCity>.unmodifiable(_visited);
  List<TravelCity> get wishlist => List<TravelCity>.unmodifiable(_wishlist);
  bool get loading => _loading;

  /// 心愿单展示列表：排除已在足迹中的城市。
  List<TravelCity> get displayWishlist => _wishlist
      .where((TravelCity city) => !isVisitedWishlistItem(city))
      .toList(growable: false);

  /// 当前展示用的「去过」列表：已登录用 API，未登录用本地演示数据。
  List<TravelCity> get displayVisited =>
      AuthService.instance.isLoggedIn ? _visited : List<TravelCity>.from(TravelCity.demoVisited);

  Set<String> get wishlistNames =>
      _wishlist.map((TravelCity c) => c.name).toSet();

  Set<String> get displayWishlistNames =>
      displayWishlist.map((TravelCity c) => c.name).toSet();

  String? _requireToken() {
    final String? token = AuthService.instance.accessToken;
    if (token == null || token.isEmpty) {
      throw LocationException('请先登录');
    }
    return token;
  }

  Future<void> refresh() async {
    if (!AuthService.instance.isLoggedIn) {
      _wishlist = <TravelCity>[];
      notifyListeners();
      return;
    }

    _loading = true;
    notifyListeners();
    try {
      _requireToken();
      final List<Map<String, dynamic>> visitedJson =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.getList(
          '/v1/locations?status=visited',
          accessToken: token,
        ),
      );
      final List<Map<String, dynamic>> wishlistJson =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.getList(
          '/v1/locations?status=wishlist',
          accessToken: token,
        ),
      );
      _visited = visitedJson.map((Map<String, dynamic> json) {
        final TravelCity incoming = TravelCity.fromSummary(json);
        if (incoming.id == null) {
          return incoming;
        }
        final TravelCity? prev = _findById(incoming.id!);
        if (prev == null) {
          return incoming;
        }
        return incoming.copyWith(
          thought: incoming.thought ?? prev.thought,
          companions: incoming.companions.isEmpty
              ? prev.companions
              : incoming.companions,
          photoItems:
              incoming.photoItems.isEmpty ? prev.photoItems : incoming.photoItems,
        );
      }).toList();
      _wishlist = wishlistJson.map(TravelCity.fromSummary).toList();
      await _pruneVisitedFromWishlist();
    } on ApiException catch (e) {
      throw LocationException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw LocationException(e.message);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void clearOnLogout() {
    _visited = <TravelCity>[];
    _wishlist = <TravelCity>[];
    _loading = false;
    notifyListeners();
  }

  TravelCity? findByName(String name, {required String status}) {
    final List<TravelCity> list = status == 'wishlist' ? _wishlist : _visited;
    final String needle = normalizeCityDisplayName(name);
    for (final TravelCity city in list) {
      if (city.name == name ||
          normalizeCityDisplayName(city.name) == needle) {
        return city;
      }
    }
    return null;
  }

  TravelCity? findVisitedMatch({
    required String name,
    String? adcodePrefix,
  }) {
    for (final TravelCity city in _visited) {
      if (_locationMatches(city, name: name, adcodePrefix: adcodePrefix)) {
        return city;
      }
    }
    return null;
  }

  TravelCity? findWishlistMatch({
    required String name,
    String? adcodePrefix,
  }) {
    for (final TravelCity city in _wishlist) {
      if (_locationMatches(city, name: name, adcodePrefix: adcodePrefix)) {
        return city;
      }
    }
    return null;
  }

  bool isVisitedWishlistItem(TravelCity wish) {
    return findVisitedMatch(
          name: wish.name,
          adcodePrefix: wish.adcodePrefix,
        ) !=
        null;
  }

  static bool _locationMatches(
    TravelCity city, {
    required String name,
    String? adcodePrefix,
  }) {
    final String needle = normalizeCityDisplayName(name);
    final String? adcodeKey = _adcodeCityKey(adcodePrefix);
    final String? cityAdcode = _adcodeCityKey(city.adcodePrefix);
    if (adcodeKey != null && cityAdcode != null && adcodeKey == cityAdcode) {
      return true;
    }
    return city.name == name ||
        normalizeCityDisplayName(city.name) == needle;
  }

  static String? _adcodeCityKey(String? adcodePrefix) {
    if (adcodePrefix == null || adcodePrefix.trim().isEmpty) {
      return null;
    }
    final String p = adcodePrefix.trim();
    return p.length >= 4 ? p.substring(0, 4) : p;
  }

  Future<TravelCity> fetchDetail(String id) async {
    try {
      final Map<String, dynamic> json =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.get(
          '/v1/locations/$id',
          accessToken: token,
        ),
      );
      final TravelCity detail = TravelCity.fromDetail(json);
      _cacheDetailLocally(detail);
      return detail;
    } on ApiException catch (e) {
      throw LocationException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw LocationException(e.message);
    }
  }

  /// 将详情中的照片/同行人等写回列表缓存，供地图封面标记使用。
  void _cacheDetailLocally(TravelCity detail) {
    if (detail.id == null) {
      return;
    }
    final int index = _visited.indexWhere((TravelCity c) => c.id == detail.id);
    if (index < 0) {
      return;
    }
    _visited[index] = _visited[index].copyWith(
      thought: detail.thought ?? _visited[index].thought,
      companions: detail.companions.isNotEmpty
          ? detail.companions
          : _visited[index].companions,
      photoItems: detail.photoItems.isNotEmpty
          ? detail.photoItems
          : _visited[index].photoItems,
      visitStartDate: detail.visitStartDate ?? _visited[index].visitStartDate,
      visitEndDate: detail.visitEndDate ?? _visited[index].visitEndDate,
      days: detail.days > 0 ? detail.days : _visited[index].days,
      photos: detail.photos > 0 ? detail.photos : _visited[index].photos,
    );
    notifyListeners();
  }

  Future<VisitedOverview> fetchVisitedOverview() async {
    try {
      _requireToken();
      final Map<String, dynamic> json =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.get(
          '/v1/locations/overview?status=visited',
          accessToken: token,
        ),
      );
      return VisitedOverview.fromJson(json);
    } on ApiException catch (e) {
      throw LocationException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw LocationException(e.message);
    }
  }

  Future<PagedLocations> fetchVisitedPage({
    required int page,
    int size = 20,
    int? year,
    int? month,
    String? keyword,
  }) async {
    try {
      _requireToken();
      final StringBuffer path = StringBuffer(
        '/v1/locations/page?status=visited&page=$page&size=$size',
      );
      if (year != null) {
        path.write('&year=$year');
      }
      if (month != null) {
        path.write('&month=$month');
      }
      if (keyword != null && keyword.trim().isNotEmpty) {
        path.write('&keyword=${Uri.encodeComponent(keyword.trim())}');
      }
      final String requestPath = path.toString();
      final Map<String, dynamic> json =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.get(requestPath, accessToken: token),
      );
      return PagedLocations.fromJson(json);
    } on ApiException catch (e) {
      throw LocationException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw LocationException(e.message);
    }
  }

  Future<TravelCity> create({
    required String name,
    required LatLng coordinate,
    required String status,
    String? adcodePrefix,
    DateTime? visitStartDate,
    DateTime? visitEndDate,
    String? thought,
    List<String>? companions,
  }) async {
    final TravelCity draft = TravelCity(
      name: name,
      coordinate: coordinate,
      days: 0,
      photos: 0,
      status: status,
      adcodePrefix: adcodePrefix,
      visitStartDate: visitStartDate,
      visitEndDate: visitEndDate,
      thought: thought,
      companions: companions ?? const <String>[],
    );
    try {
      final Map<String, dynamic> json =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.post(
          '/v1/locations',
          body: draft.toCreateBody(status: status),
          accessToken: token,
        ),
      );
      final TravelCity saved = TravelCity.fromDetail(json);
      _upsertLocal(saved);
      if (saved.isVisited) {
        await removeWishlistIfVisited(
          name: saved.name,
          adcodePrefix: saved.adcodePrefix,
        );
      }
      notifyListeners();
      return saved;
    } on ApiException catch (e) {
      throw LocationException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw LocationException(e.message);
    }
  }

  Future<TravelCity> update(
    String id, {
    DateTime? visitStartDate,
    DateTime? visitEndDate,
    String? thought,
    List<String>? companions,
    String? status,
  }) async {
    final TravelCity seed = _findById(id) ??
        TravelCity(
          id: id,
          name: '',
          coordinate: const LatLng(0, 0),
          days: 0,
          photos: 0,
        );
    try {
      final Map<String, dynamic> json =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.patch(
          '/v1/locations/$id',
          body: seed.toUpdateBody(
            visitStartDate: visitStartDate,
            visitEndDate: visitEndDate,
            thought: thought,
            companions: companions,
            status: status,
          ),
          accessToken: token,
        ),
      );
      final TravelCity saved = TravelCity.fromDetail(json);
      _upsertLocal(saved);
      notifyListeners();
      return saved;
    } on ApiException catch (e) {
      throw LocationException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw LocationException(e.message);
    }
  }

  Future<TravelCity> deletePhoto(String locationId, String photoId) async {
    try {
      await AuthService.instance.withFreshToken(
        (String? token) => _api.delete(
          '/v1/locations/$locationId/photos/$photoId',
          accessToken: token,
        ),
      );
      final TravelCity saved = await fetchDetail(locationId);
      _upsertLocal(saved);
      notifyListeners();
      return saved;
    } on ApiException catch (e) {
      throw LocationException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw LocationException(e.message);
    }
  }

  Future<TravelCity> uploadPhoto(
    String id, {
    required String filename,
    required List<int> bytes,
    required String mimeType,
    void Function(double progress)? onSendProgress,
  }) async {
    try {
      await AuthService.instance.withFreshToken(
        (String? token) => _api.postMultipart(
          '/v1/locations/$id/photos',
          fieldName: 'file',
          filename: filename,
          bytes: bytes,
          mimeType: mimeType,
          accessToken: token,
          onSendProgress: onSendProgress,
        ),
      );
      final TravelCity saved = await fetchDetail(id);
      _upsertLocal(saved);
      notifyListeners();
      return saved;
    } on ApiException catch (e) {
      throw LocationException(_mapUploadError(e), code: e.code);
    } on AuthException catch (e) {
      throw LocationException(e.message);
    } on TimeoutException {
      throw LocationException('上传超时，请检查网络后重试');
    } on SocketException {
      throw LocationException('网络异常，请检查网络后重试');
    } on HttpException {
      throw LocationException('网络连接中断，请重试');
    }
  }

  String _mapUploadError(ApiException e) {
    if (e.statusCode == 413) {
      return '图片过大，请换一张更小的照片或稍后再试';
    }
    if (e.statusCode == 408 || e.statusCode == 504) {
      return '上传超时，请检查网络后重试';
    }
    if (e.statusCode != null && e.statusCode! >= 500) {
      return '服务器繁忙，上传失败，请稍后重试';
    }
    if (e.message.trim().isEmpty) {
      return '上传失败，请重试';
    }
    return e.message;
  }

  /// 高风险拒绝后申请人工复审。
  Future<TravelCity> appealPhoto({
    required String locationId,
    required String photoId,
  }) async {
    try {
      await AuthService.instance.withFreshToken(
        (String? token) => _api.post(
          '/v1/locations/photos/$photoId/appeal',
          accessToken: token,
        ),
      );
      final TravelCity saved = await fetchDetail(locationId);
      _upsertLocal(saved);
      notifyListeners();
      return saved;
    } on ApiException catch (e) {
      throw LocationException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw LocationException(e.message);
    }
  }

  Future<void> delete(String id) async {
    try {
      await AuthService.instance.withFreshToken(
        (String? token) => _api.delete(
          '/v1/locations/$id',
          accessToken: token,
        ),
      );
      _visited.removeWhere((TravelCity c) => c.id == id);
      _wishlist.removeWhere((TravelCity c) => c.id == id);
      notifyListeners();
    } on ApiException catch (e) {
      throw LocationException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw LocationException(e.message);
    }
  }

  Future<void> removeWishlistIfVisited({
    required String name,
    String? adcodePrefix,
  }) async {
    final TravelCity? wish =
        findWishlistMatch(name: name, adcodePrefix: adcodePrefix);
    if (wish?.id == null) {
      return;
    }
    await delete(wish!.id!);
  }

  Future<void> _pruneVisitedFromWishlist() async {
    final List<String> staleIds = _wishlist
        .where(isVisitedWishlistItem)
        .map((TravelCity city) => city.id)
        .whereType<String>()
        .toList(growable: false);
    for (final String id in staleIds) {
      try {
        await AuthService.instance.withFreshToken(
          (String? token) => _api.delete(
            '/v1/locations/$id',
            accessToken: token,
          ),
        );
        _wishlist.removeWhere((TravelCity city) => city.id == id);
      } catch (_) {
        // 展示层仍会过滤，清理失败不阻断
      }
    }
    if (staleIds.isNotEmpty) {
      notifyListeners();
    }
  }

  Future<TravelCity> ensureVisited(TravelCity city) async {
    if (!AuthService.instance.isLoggedIn) {
      return city;
    }
    final TravelCity? existing = findVisitedMatch(
      name: city.name,
      adcodePrefix: city.adcodePrefix,
    );
    if (existing != null) {
      await removeWishlistIfVisited(
        name: existing.name,
        adcodePrefix: existing.adcodePrefix,
      );
      return existing;
    }
    final TravelCity saved = await create(
      name: city.name,
      coordinate: city.coordinate,
      status: 'visited',
      adcodePrefix: city.adcodePrefix,
    );
    return saved;
  }

  /// 语音/AI 确认后点亮：新建或补全已有记录的日记字段。
  Future<TravelCity> lightVisitedWithDetails({
    required String name,
    required LatLng coordinate,
    String? adcodePrefix,
    DateTime? visitStartDate,
    DateTime? visitEndDate,
    String? thought,
    List<String>? companions,
  }) async {
    if (!AuthService.instance.isLoggedIn) {
      throw LocationException('请先登录');
    }
    // 先刷新，避免本地缓存落后导致重复创建
    try {
      await refresh();
    } catch (_) {}
    final TravelCity? existing = findVisitedMatch(
      name: name,
      adcodePrefix: adcodePrefix,
    );
    if (existing?.id != null) {
      final TravelCity saved = await update(
        existing!.id!,
        visitStartDate: visitStartDate,
        visitEndDate: visitEndDate,
        thought: thought,
        companions: companions,
      );
      await removeWishlistIfVisited(
        name: saved.name,
        adcodePrefix: saved.adcodePrefix,
      );
      return saved;
    }
    return create(
      name: name,
      coordinate: coordinate,
      status: 'visited',
      adcodePrefix: adcodePrefix,
      visitStartDate: visitStartDate,
      visitEndDate: visitEndDate,
      thought: thought,
      companions: companions,
    );
  }

  Future<void> toggleWishlist(TravelCity city) async {
    if (!AuthService.instance.isLoggedIn) {
      throw LocationException('请先登录后使用「想去」');
    }
    final TravelCity? existing = findByName(city.name, status: 'wishlist');
    if (existing?.id != null) {
      await delete(existing!.id!);
      return;
    }
    if (findVisitedMatch(
          name: city.name,
          adcodePrefix: city.adcodePrefix,
        ) !=
        null) {
      throw LocationException('已经去过了，可在足迹中查看');
    }
    await create(
      name: city.name,
      coordinate: city.coordinate,
      status: 'wishlist',
      adcodePrefix: city.adcodePrefix,
    );
  }

  void _upsertLocal(TravelCity city) {
    if (city.isWishlist) {
      _wishlist.removeWhere((TravelCity c) => c.id == city.id || c.name == city.name);
      _wishlist.add(city);
      return;
    }
    _visited.removeWhere((TravelCity c) => c.id == city.id || c.name == city.name);
    _visited.add(city);
    _wishlist.removeWhere(
      (TravelCity c) =>
          _locationMatches(c, name: city.name, adcodePrefix: city.adcodePrefix),
    );
  }

  TravelCity? _findById(String id) {
    for (final TravelCity c in _visited) {
      if (c.id == id) {
        return c;
      }
    }
    for (final TravelCity c in _wishlist) {
      if (c.id == id) {
        return c;
      }
    }
    return null;
  }
}
