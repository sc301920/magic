import 'package:flutter/foundation.dart';

import '../models/subscription_plan.dart';
import 'api_client.dart';
import 'auth_service.dart';

/// 当前用户订阅状态（优先同步 `/v1/me/subscription`）。
class SubscriptionService extends ChangeNotifier {
  SubscriptionService._();

  static final SubscriptionService instance = SubscriptionService._();

  final ApiClient _api = ApiClient.instance;

  SubscriptionTier _currentTier = SubscriptionTier.free;
  BillingCycle _preferredCycle = BillingCycle.yearly;
  DateTime? _trialEndsAt;
  DateTime? _subscriptionExpiresAt;
  bool _isTrialing = false;
  /// 服务端下发的每城照片上限；`null` 表示沿用本地档位默认。
  int? _remoteMaxPhotosPerLocation;
  bool _remoteUnlimitedPhotos = false;

  SubscriptionTier get currentTier => _currentTier;
  BillingCycle get preferredCycle => _preferredCycle;
  bool get isTrialing => _isTrialing;
  DateTime? get trialEndsAt => _trialEndsAt;
  DateTime? get subscriptionExpiresAt => _subscriptionExpiresAt;

  PlanEntitlements get entitlements => PlanEntitlements.forTier(_currentTier);
  SubscriptionPlan get currentPlan => SubscriptionPlan.forTier(_currentTier);

  bool get isPaid =>
      _currentTier != SubscriptionTier.free || _isTrialing;

  /// 当前档位每个城市可上传照片上限；`null` = 无限。
  int? get maxPhotosPerLocation {
    if (_remoteUnlimitedPhotos) {
      return null;
    }
    return _remoteMaxPhotosPerLocation ?? entitlements.maxPhotosPerLocation;
  }

  void setPreferredCycle(BillingCycle cycle) {
    if (_preferredCycle == cycle) {
      return;
    }
    _preferredCycle = cycle;
    notifyListeners();
  }

  /// 从服务端刷新订阅与照片配额。
  Future<void> refreshFromServer() async {
    if (!AuthService.instance.isLoggedIn) {
      resetLocal();
      return;
    }
    try {
      final Map<String, dynamic> res = await AuthService.instance.withFreshToken(
        (String? token) => _api.get('/v1/me/subscription', accessToken: token),
      );
      _applyServerPayload(res);
      notifyListeners();
    } catch (_) {
      // 网络失败时保留本地态，仍用档位默认限额
    }
  }

  void resetLocal() {
    _currentTier = SubscriptionTier.free;
    _isTrialing = false;
    _trialEndsAt = null;
    _subscriptionExpiresAt = null;
    _remoteMaxPhotosPerLocation = null;
    _remoteUnlimitedPhotos = false;
    notifyListeners();
  }

  void _applyServerPayload(Map<String, dynamic> res) {
    _currentTier = _parseTier(res['tier']?.toString());
    final String? cycle = res['billingCycle']?.toString();
    if (cycle == 'monthly') {
      _preferredCycle = BillingCycle.monthly;
    } else if (cycle == 'yearly') {
      _preferredCycle = BillingCycle.yearly;
    }
    _isTrialing = res['isTrialing'] == true;
    _trialEndsAt = _parseInstant(res['trialEndsAt']);
    _subscriptionExpiresAt = _parseInstant(res['expiresAt']);

    final Object? entitlements = res['entitlements'];
    if (entitlements is Map<String, dynamic>) {
      if (!entitlements.containsKey('maxPhotosPerLocation') ||
          entitlements['maxPhotosPerLocation'] == null) {
        _remoteUnlimitedPhotos = true;
        _remoteMaxPhotosPerLocation = null;
      } else {
        _remoteUnlimitedPhotos = false;
        _remoteMaxPhotosPerLocation =
            (entitlements['maxPhotosPerLocation'] as num).toInt();
      }
    } else {
      _remoteUnlimitedPhotos = false;
      _remoteMaxPhotosPerLocation = null;
    }
  }

  static SubscriptionTier _parseTier(String? raw) {
    switch (raw) {
      case 'pro':
        return SubscriptionTier.pro;
      case 'max':
      case 'explorer': // 服务端历史主键
        return SubscriptionTier.max;
      case 'free':
      default:
        return SubscriptionTier.free;
    }
  }

  static DateTime? _parseInstant(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw)?.toLocal();
  }

  /// 开始 Pro 7 天免费试用（演示，同时尽量同步服务端）。
  Future<void> startProTrial() async {
    try {
      final Map<String, dynamic> res = await AuthService.instance.withFreshToken(
        (String? token) =>
            _api.post('/v1/subscription/subscribe', accessToken: token, body: <String, dynamic>{
              'tier': 'pro',
              'billingCycle': 'yearly',
              'paymentChannel': 'trial',
            }),
      );
      // 若无独立 trial 接口，本地先标记试用，再拉一次权益
      _applyServerPayload(res);
      _isTrialing = true;
      _trialEndsAt ??= DateTime.now().add(const Duration(days: 7));
      notifyListeners();
      await refreshFromServer();
      return;
    } catch (_) {
      // 回退本地演示
    }
    _currentTier = SubscriptionTier.pro;
    _isTrialing = true;
    _trialEndsAt = DateTime.now().add(const Duration(days: 7));
    _subscriptionExpiresAt = _trialEndsAt!.add(const Duration(days: 365));
    _remoteMaxPhotosPerLocation = PlanEntitlements.pro.maxPhotosPerLocation;
    _remoteUnlimitedPhotos = false;
    notifyListeners();
  }

  /// 订阅指定档位（演示：跳过支付网关，尽量写服务端）。
  Future<void> subscribe(SubscriptionTier tier, BillingCycle cycle) async {
    if (tier == SubscriptionTier.free) {
      await cancelSubscription();
      return;
    }

    final String apiTier = tier == SubscriptionTier.max ? 'explorer' : tier.name;
    try {
      final Map<String, dynamic> res = await AuthService.instance.withFreshToken(
        (String? token) => _api.post(
          '/v1/subscription/subscribe',
          accessToken: token,
          body: <String, dynamic>{
            'tier': apiTier,
            'billingCycle':
                cycle == BillingCycle.yearly ? 'yearly' : 'monthly',
            'paymentChannel': 'manual',
          },
        ),
      );
      _applyServerPayload(res);
      notifyListeners();
      return;
    } catch (_) {
      // 回退本地
    }

    _preferredCycle = cycle;
    _currentTier = tier;
    _isTrialing = false;
    _trialEndsAt = null;
    final int days = cycle == BillingCycle.yearly ? 365 : 30;
    _subscriptionExpiresAt = DateTime.now().add(Duration(days: days));
    _remoteMaxPhotosPerLocation = entitlements.maxPhotosPerLocation;
    _remoteUnlimitedPhotos = entitlements.maxPhotosPerLocation == null;
    notifyListeners();
  }

  Future<void> cancelSubscription() async {
    try {
      await AuthService.instance.withFreshToken(
        (String? token) => _api.post(
          '/v1/subscription/subscribe',
          accessToken: token,
          body: <String, dynamic>{
            'tier': 'free',
            'billingCycle': 'yearly',
            'paymentChannel': 'manual',
          },
        ),
      );
    } catch (_) {}
    resetLocal();
  }

  /// 恢复购买（演示）。
  Future<bool> restorePurchases() async {
    await refreshFromServer();
    return isPaid;
  }

  bool canAddAlbum(int currentCount) {
    final int? max = entitlements.maxAlbums;
    return max == null || currentCount < max;
  }

  bool canAddPhoto(int currentCount) {
    final int? max = maxPhotosPerLocation;
    return max == null || currentCount < max;
  }

  String formatPhotoQuota(int currentCount) {
    final int? max = maxPhotosPerLocation;
    if (max == null) {
      return '$currentCount PHOTOS';
    }
    return '$currentCount/$max PHOTOS';
  }

  bool get canUseCloudSync => entitlements.cloudBackup;

  bool get canGeneratePoster => entitlements.posterTemplates != 0;

  bool get canUseAiSummary => entitlements.aiTravelSummary;

  bool get canUseAiVoice => entitlements.aiVoiceMonthlyLimit > 0;

  bool get canRemoveWatermark => entitlements.removeWatermark;

  bool get canUseCollabMap => entitlements.collaborationMapMembers != null;

  String tierDisplayName(SubscriptionTier tier) {
    switch (tier) {
      case SubscriptionTier.free:
        return '免费版';
      case SubscriptionTier.pro:
        return 'Pro';
      case SubscriptionTier.max:
        return 'Max';
    }
  }

  String statusLabel() {
    if (_isTrialing && _trialEndsAt != null) {
      final String date =
          '${_trialEndsAt!.year}-${_trialEndsAt!.month.toString().padLeft(2, '0')}-${_trialEndsAt!.day.toString().padLeft(2, '0')}';
      return 'Pro 试用中 · 至 $date';
    }
    if (_currentTier == SubscriptionTier.free) {
      return '当前：免费版';
    }
    if (_subscriptionExpiresAt != null) {
      final String date =
          '${_subscriptionExpiresAt!.year}-${_subscriptionExpiresAt!.month.toString().padLeft(2, '0')}-${_subscriptionExpiresAt!.day.toString().padLeft(2, '0')}';
      return '${tierDisplayName(_currentTier)} · 至 $date';
    }
    return tierDisplayName(_currentTier);
  }
}
