import 'package:flutter/foundation.dart';

import '../models/subscription_plan.dart';

/// 当前用户订阅状态（演示版：内存态，后续可接 StoreKit / Play Billing / 后端）。
class SubscriptionService extends ChangeNotifier {
  SubscriptionService._();

  static final SubscriptionService instance = SubscriptionService._();

  SubscriptionTier _currentTier = SubscriptionTier.free;
  BillingCycle _preferredCycle = BillingCycle.yearly;
  DateTime? _trialEndsAt;
  DateTime? _subscriptionExpiresAt;
  bool _isTrialing = false;

  SubscriptionTier get currentTier => _currentTier;
  BillingCycle get preferredCycle => _preferredCycle;
  bool get isTrialing => _isTrialing;
  DateTime? get trialEndsAt => _trialEndsAt;
  DateTime? get subscriptionExpiresAt => _subscriptionExpiresAt;

  PlanEntitlements get entitlements => PlanEntitlements.forTier(_currentTier);
  SubscriptionPlan get currentPlan => SubscriptionPlan.forTier(_currentTier);

  bool get isPaid =>
      _currentTier != SubscriptionTier.free || _isTrialing;

  void setPreferredCycle(BillingCycle cycle) {
    if (_preferredCycle == cycle) {
      return;
    }
    _preferredCycle = cycle;
    notifyListeners();
  }

  /// 开始 Pro 7 天免费试用（演示）。
  Future<void> startProTrial() async {
    _currentTier = SubscriptionTier.pro;
    _isTrialing = true;
    _trialEndsAt = DateTime.now().add(const Duration(days: 7));
    _subscriptionExpiresAt = _trialEndsAt!.add(const Duration(days: 365));
    notifyListeners();
  }

  /// 订阅指定档位（演示：跳过支付网关）。
  Future<void> subscribe(SubscriptionTier tier, BillingCycle cycle) async {
    if (tier == SubscriptionTier.free) {
      await cancelSubscription();
      return;
    }

    _preferredCycle = cycle;
    _currentTier = tier;
    _isTrialing = false;
    _trialEndsAt = null;
    final int days = cycle == BillingCycle.yearly ? 365 : 30;
    _subscriptionExpiresAt = DateTime.now().add(Duration(days: days));
    notifyListeners();
  }

  Future<void> cancelSubscription() async {
    _currentTier = SubscriptionTier.free;
    _isTrialing = false;
    _trialEndsAt = null;
    _subscriptionExpiresAt = null;
    notifyListeners();
  }

  /// 恢复购买（演示）。
  Future<bool> restorePurchases() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return false;
  }

  bool canAddAlbum(int currentCount) {
    final int? max = entitlements.maxAlbums;
    return max == null || currentCount < max;
  }

  bool canAddPhoto(int currentCount) {
    final int? max = entitlements.maxPhotosPerLocation;
    return max == null || currentCount < max;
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
