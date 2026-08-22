import 'package:flutter/material.dart';

import '../models/subscription_plan.dart';
import '../pages/subscription_plans_page.dart';
import '../services/subscription_service.dart';
import '../widgets/app_dialogs.dart';

/// 套餐配额超限提示（城市记忆照片等）。
abstract final class SubscriptionQuotaDialogs {
  /// 每个城市照片数已达上限。
  static Future<void> showPhotoLimitExceeded(BuildContext context) async {
    final SubscriptionService sub = SubscriptionService.instance;
    final SubscriptionPlan plan = sub.currentPlan;
    final int? limit = sub.maxPhotosPerLocation;
    final String limitText = limit == null ? '无限' : '$limit';

    final bool? upgrade = await AppDialogs.confirm(
      context,
      title: '已超过套餐上限',
      message: '当前套餐「${plan.name}」每个城市最多保存 $limitText 张照片。'
          '升级后可继续添加，已有照片仍可查看。',
      cancelLabel: '知道了',
      confirmLabel: '去升级',
    );
    if (upgrade == true && context.mounted) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const SubscriptionPlansPage(),
        ),
      );
    }
  }

  /// 是否为照片配额相关错误（服务端或本地文案）。
  static bool isPhotoQuotaError(String message, {String? code}) {
    if (code == 'quota_exceeded') {
      return true;
    }
    return message.contains('套餐上限') || message.contains('quota');
  }

  /// AI 明信片次数不足。
  static Future<void> showAiPostcardQuotaExceeded(
    BuildContext context, {
    required int remaining,
  }) async {
    final bool? upgrade = await AppDialogs.confirm(
      context,
      title: '明信片次数不足',
      message: remaining <= 0
          ? '当前套餐的 AI 明信片次数已用完。可升级会员，或购买加购包（10 张）。'
          : '剩余 $remaining 张可用。升级会员可获得更高月额度。',
      cancelLabel: '知道了',
      confirmLabel: '去升级',
    );
    if (upgrade == true && context.mounted) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const SubscriptionPlansPage(),
        ),
      );
    }
  }
}
