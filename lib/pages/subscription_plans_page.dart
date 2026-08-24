import 'package:flutter/material.dart';

import '../models/subscription_plan.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/subscription_confirm_sheet.dart';
import 'subscription_compare_page.dart';

/// 升级方案页：三档套餐 + 按月/按年切换 + 底部固定操作栏。
class SubscriptionPlansPage extends StatefulWidget {
  const SubscriptionPlansPage({super.key});

  @override
  State<SubscriptionPlansPage> createState() => _SubscriptionPlansPageState();
}

class _SubscriptionPlansPageState extends State<SubscriptionPlansPage> {
  static const Color _pageBg = AppTheme.surfaceMuted;
  static const Color _titleColor = AppTheme.title;
  static const Color _subColor = AppTheme.subtitle;

  final SubscriptionService _service = SubscriptionService.instance;
  BillingCycle _cycle = BillingCycle.yearly;
  late SubscriptionTier _selectedTier;

  @override
  void initState() {
    super.initState();
    _cycle = _service.preferredCycle;
    _selectedTier = _service.currentTier == SubscriptionTier.free
        ? SubscriptionTier.pro
        : _service.currentTier;
    _service.addListener(_onServiceChanged);
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceChanged);
    super.dispose();
  }

  void _onServiceChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  SubscriptionPlan get _selectedPlan => SubscriptionPlan.forTier(_selectedTier);

  void _selectTier(SubscriptionTier tier) {
    setState(() {
      _selectedTier = tier;
    });
  }

  Future<void> _confirmPlan(SubscriptionPlan plan) async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    if (plan.tier == SubscriptionTier.free) {
      await _service.cancelSubscription();
      if (mounted) {
        AppDialogs.tip(context, '已切换至免费版');
      }
      return;
    }

    final bool? ok = await SubscriptionConfirmSheet.show(
      context,
      plan: plan,
      cycle: _cycle,
    );
    if (ok == true && mounted) {
      final String message = plan.supportsTrial
          ? '已开启 ${plan.trialDays} 天 ${plan.name} 免费试用'
          : '已订阅 ${plan.name}';
      AppDialogs.tip(context, message);
      Navigator.pop(context);
    }
  }

  Future<void> _openCompare() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SubscriptionComparePage(cycle: _cycle),
      ),
    );
  }

  Future<void> _subscribeNow() async {
    await _confirmPlan(_selectedPlan);
  }

  Future<void> _restorePurchases() async {
    final bool restored = await _service.restorePurchases();
    if (!mounted) {
      return;
    }
    AppDialogs.tip(
      context,
      restored ? '购买记录已恢复' : '未找到可恢复的购买记录',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
              child: Row(
                children: <Widget>[
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                    color: _titleColor,
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _restorePurchases,
                    child: const Text(
                      '恢复购买',
                      style: TextStyle(color: _subColor, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                children: <Widget>[
                  const Text(
                    '选择适合你的旅行记录方式',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: _titleColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '从简单记录，到用 AI 把每一段旅程变成有声音、有故事的作品。',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: _subColor,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _BillingToggle(
                    cycle: _cycle,
                    onChanged: (BillingCycle c) {
                      setState(() => _cycle = c);
                      _service.setPreferredCycle(c);
                    },
                  ),
                  const SizedBox(height: 16),
                  _PlanCard(
                    plan: SubscriptionPlan.free,
                    cycle: _cycle,
                    isCurrent: _service.currentTier == SubscriptionTier.free,
                    isSelected: _selectedTier == SubscriptionTier.free,
                    onTap: () => _selectTier(SubscriptionTier.free),
                  ),
                  const SizedBox(height: 14),
                  _PlanCard(
                    plan: SubscriptionPlan.pro,
                    cycle: _cycle,
                    isCurrent: _service.currentTier == SubscriptionTier.pro,
                    isSelected: _selectedTier == SubscriptionTier.pro,
                    onTap: () => _selectTier(SubscriptionTier.pro),
                  ),
                  const SizedBox(height: 14),
                  _PlanCard(
                    plan: SubscriptionPlan.max,
                    cycle: _cycle,
                    isCurrent: _service.currentTier == SubscriptionTier.max,
                    isSelected: _selectedTier == SubscriptionTier.max,
                    onTap: () => _selectTier(SubscriptionTier.max),
                  ),
                ],
              ),
            ),
            _PlansBottomBar(
              selectedPlan: _selectedPlan,
              cycle: _cycle,
              onCompare: _openCompare,
              onSubscribe: _subscribeNow,
            ),
          ],
        ),
      ),
    );
  }
}

class _PlansBottomBar extends StatelessWidget {
  const _PlansBottomBar({
    required this.selectedPlan,
    required this.cycle,
    required this.onCompare,
    required this.onSubscribe,
  });

  final SubscriptionPlan selectedPlan;
  final BillingCycle cycle;
  final VoidCallback onCompare;
  final VoidCallback onSubscribe;

  static const Color _titleColor = AppTheme.title;

  @override
  Widget build(BuildContext context) {
    final String subscribeLabel;
    switch (selectedPlan.tier) {
      case SubscriptionTier.free:
        subscribeLabel = '免费使用';
      case SubscriptionTier.pro:
        subscribeLabel = cycle == BillingCycle.yearly
            ? '开通Pro · ¥168/年'
            : '开通Pro · ¥18/月';
      case SubscriptionTier.max:
        subscribeLabel = cycle == BillingCycle.yearly
            ? '开通Max · ¥368/年'
            : '开通Max · ¥38/月';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            OutlinedButton(
              onPressed: onCompare,
              style: OutlinedButton.styleFrom(
                foregroundColor: _titleColor,
                side: const BorderSide(color: Color(0xFFD0D4DA)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'VIP特权对比',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: onSubscribe,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                subscribeLabel,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillingToggle extends StatelessWidget {
  const _BillingToggle({
    required this.cycle,
    required this.onChanged,
  });

  final BillingCycle cycle;
  final ValueChanged<BillingCycle> onChanged;

  @override
  Widget build(BuildContext context) {
    final bool yearly = cycle == BillingCycle.yearly;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8EAED)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Row(
        children: <Widget>[
          Text(
            '按月付费',
            style: TextStyle(
              fontSize: 14,
              fontWeight: !yearly ? FontWeight.w700 : FontWeight.w500,
              color: !yearly ? const Color(0xFF1A1C1E) : const Color(0xFF6C737A),
            ),
          ),
          const SizedBox(width: 10),
          Switch.adaptive(
            value: yearly,
            activeTrackColor: AppTheme.primary,
            onChanged: (bool v) =>
                onChanged(v ? BillingCycle.yearly : BillingCycle.monthly),
          ),
          const SizedBox(width: 10),
          Text(
            '按年付费',
            style: TextStyle(
              fontSize: 14,
              fontWeight: yearly ? FontWeight.w700 : FontWeight.w500,
              color: yearly ? AppTheme.title : const Color(0xFF6C737A),
            ),
          ),
          const Spacer(),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 180),
            opacity: yearly ? 1 : 0.55,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.accent,
                borderRadius: BorderRadius.circular(8),
                boxShadow: yearly
                    ? const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x334FAF76),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: const Text(
                '年付省 40%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                  color: Color(0xFF1A1C1E),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.cycle,
    required this.isCurrent,
    required this.isSelected,
    required this.onTap,
  });

  final SubscriptionPlan plan;
  final BillingCycle cycle;
  final bool isCurrent;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const Color titleColor = AppTheme.title;
    const Color subColor = AppTheme.subtitle;
    const Color accent = AppTheme.primary;

    final bool isFree = plan.tier == SubscriptionTier.free;
    final bool isPaid = !isFree;

    Color borderColor = AppTheme.border;
    double borderWidth = 1;
    if (isSelected) {
      borderColor = accent;
      borderWidth = 2;
    } else if (plan.isMostPopular) {
      borderColor = accent.withValues(alpha: 0.35);
      borderWidth = 1.5;
    } else if (isCurrent) {
      borderColor = AppTheme.primarySoftBorder;
      borderWidth = 1.5;
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          splashColor: accent.withValues(alpha: 0.06),
          highlightColor: accent.withValues(alpha: 0.04),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _SelectionIndicator(selected: isSelected),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: <Widget>[
                              Text(
                                plan.name,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: isPaid ? accent : titleColor,
                                ),
                              ),
                              if (plan.badgeLabel != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primarySoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    plan.badgeLabel!,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ),
                              if (isCurrent)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F5E9),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    '当前',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF2E7D32),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            plan.tagline,
                            style: const TextStyle(fontSize: 13, color: subColor),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isPaid)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            plan.priceLabel(cycle),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                          if (plan.originalYearlyPriceYuan != null &&
                              cycle == BillingCycle.yearly)
                            Text(
                              '¥${plan.originalYearlyPriceYuan}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade500,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                        ],
                      )
                    else
                      const Text(
                        '免费',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: titleColor,
                        ),
                      ),
                  ],
                ),
                if (plan.highlightFeatures != null) ...<Widget>[
                  const SizedBox(height: 14),
                  ...plan.highlightFeatures!.map(
                    (String f) => Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: isPaid ? accent : const Color(0xFF2E7D32),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              f,
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                color: titleColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (plan.excludedFeatures != null &&
                    plan.excludedFeatures!.isNotEmpty) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 8),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: Colors.grey.shade200,
                    ),
                  ),
                  ...plan.excludedFeatures!.map(
                    (String f) => Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              f,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectionIndicator extends StatelessWidget {
  const _SelectionIndicator({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? AppTheme.primary : Colors.transparent,
          border: Border.all(
            color: selected ? AppTheme.primary : const Color(0xFFC9CDD3),
            width: 2,
          ),
        ),
        child: selected
            ? const Icon(Icons.check, size: 14, color: Colors.white)
            : null,
      ),
    );
  }
}
