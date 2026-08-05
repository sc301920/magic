import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/subscription_plan.dart';
import '../services/subscription_service.dart';
import 'app_dialogs.dart';

/// 订阅确认弹窗（平台支付说明 + 确认开通）。
class SubscriptionConfirmSheet extends StatelessWidget {
  const SubscriptionConfirmSheet({
    super.key,
    required this.plan,
    required this.cycle,
    this.embedded = false,
  });

  final SubscriptionPlan plan;
  final BillingCycle cycle;
  final bool embedded;

  static String paymentChannelHint() {
    if (kIsWeb) {
      return '请在手机 App 内完成订阅支付';
    }
    if (Platform.isIOS) {
      return '将通过 App Store 完成订阅与扣款，可在系统「订阅」中管理';
    }
    if (Platform.isAndroid) {
      return '将通过微信支付完成订阅与扣款';
    }
    return '请在 iOS / Android 客户端完成订阅支付';
  }

  static Future<bool?> show(
    BuildContext context, {
    required SubscriptionPlan plan,
    required BillingCycle cycle,
  }) {
    return AppDialogs.sheet<bool>(
      context,
      title: '订阅确认',
      icon: Icons.workspace_premium_outlined,
      iconColor: AppTheme.primary,
      iconBg: AppTheme.primarySoft,
      child: SubscriptionConfirmSheet(
        plan: plan,
        cycle: cycle,
        embedded: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color accent = AppTheme.primary;
    const Color titleColor = AppTheme.title;
    const Color subColor = AppTheme.subtitle;

    final DateTime today = DateTime.now();
    final DateTime trialEnd = today.add(Duration(days: plan.trialDays));
    String fmt(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final String priceText = cycle == BillingCycle.yearly
        ? '¥${plan.yearlyPriceYuan}/年'
        : '¥${plan.monthlyPriceYuan}/月';

    final List<String> highlights =
        plan.highlightFeatures ?? <String>[];

    final Widget body = Padding(
      padding: embedded
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (!embedded) ...<Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD0D4DA),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.workspace_premium_outlined,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    '订阅确认',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.auto_awesome, color: accent, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '自游记 ${plan.name}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        plan.supportsTrial
                            ? '${plan.trialDays} 天免费试用 · 到期后 $priceText'
                            : priceText,
                        style: const TextStyle(fontSize: 13, color: subColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (plan.supportsTrial) ...<Widget>[
            const SizedBox(height: 16),
            _TimelineRow(
              icon: Icons.play_circle_outline,
              iconColor: const Color(0xFF2E7D32),
              title: '今天起 ${plan.trialDays} 天免费试用',
              subtitle: fmt(today),
              isFirst: true,
            ),
            const _TimelineConnector(),
            _TimelineRow(
              icon: Icons.payment_outlined,
              iconColor: accent,
              title: '试用结束，扣费 $priceText',
              subtitle: fmt(trialEnd),
              isFirst: false,
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE8EAED)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  !kIsWeb && Platform.isIOS
                      ? Icons.apple
                      : Icons.phone_android_outlined,
                  size: 22,
                  color: titleColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    paymentChannelHint(),
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: Colors.grey.shade800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (highlights.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            ...highlights.take(4).map(
                  (String f) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.check_circle,
                          size: 18,
                          color: Color(0xFF2E7D32),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            f,
                            style: const TextStyle(fontSize: 14, color: titleColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () async {
              if (plan.supportsTrial) {
                await SubscriptionService.instance.startProTrial();
              } else {
                await SubscriptionService.instance.subscribe(plan.tier, cycle);
              }
              if (context.mounted) {
                Navigator.pop(context, true);
              }
            },
            icon: const Icon(Icons.lock_outline, size: 18),
            label: Text(
              plan.supportsTrial
                  ? '免费开始 · ${plan.trialDays} 天后 $priceText'
                  : '确认开通 · $priceText',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            plan.supportsTrial ? '随时可取消 · 试用期内无扣费' : '订阅可随时在设置中取消',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
    );

    if (embedded) {
      return body;
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.sheetRadius),
      ),
      child: SafeArea(top: false, child: body),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.isFirst,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Column(
          children: <Widget>[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 16, color: iconColor),
            ),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A1C1E),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TimelineConnector extends StatelessWidget {
  const _TimelineConnector();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 13, top: 2, bottom: 2),
      child: Container(
        width: 2,
        height: 20,
        color: const Color(0xFFE8EAED),
      ),
    );
  }
}
