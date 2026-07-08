import 'package:flutter/material.dart';

import '../models/subscription_plan.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../widgets/subscription_confirm_sheet.dart';
import 'subscription_compare_page.dart';

/// 升级方案页：三档套餐 + 按月/按年切换 + 底部固定操作栏。
class SubscriptionPlansPage extends StatefulWidget {
  const SubscriptionPlansPage({super.key});

  @override
  State<SubscriptionPlansPage> createState() => _SubscriptionPlansPageState();
}

class _SubscriptionPlansPageState extends State<SubscriptionPlansPage> {
  static const Color _pageBg = Color(0xFFF2F3F5);
  static const Color _titleColor = Color(0xFF1A1C1E);
  static const Color _subColor = Color(0xFF6C737A);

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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已切换至免费版')),
        );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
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

  Future<void> _startTrial() async {
    await _confirmPlan(SubscriptionPlan.pro);
  }

  Future<void> _subscribeNow() async {
    await _confirmPlan(_selectedPlan);
  }

  Future<void> _restorePurchases() async {
    final bool restored = await _service.restorePurchases();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(restored ? '购买记录已恢复' : '未找到可恢复的购买记录'),
      ),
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
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                children: <Widget>[
                  const Text(
                    '升级方案',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: _titleColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '解锁旅行相册全部能力：云端备份 · 无限照片 · 海报生成\n让回忆永久保存',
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
                  const SizedBox(height: 20),
                  _PlanCard(
                    plan: SubscriptionPlan.free,
                    cycle: _cycle,
                    isCurrent: _service.currentTier == SubscriptionTier.free,
                    isSelected: _selectedTier == SubscriptionTier.free,
                    onTap: () => _selectTier(SubscriptionTier.free),
                  ),
                  const SizedBox(height: 12),
                  _PlanCard(
                    plan: SubscriptionPlan.pro,
                    cycle: _cycle,
                    isCurrent: _service.currentTier == SubscriptionTier.pro,
                    isSelected: _selectedTier == SubscriptionTier.pro,
                    onTap: () => _selectTier(SubscriptionTier.pro),
                  ),
                  const SizedBox(height: 12),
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
              onCompare: _openCompare,
              onTrial: _startTrial,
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
    required this.onCompare,
    required this.onTrial,
    required this.onSubscribe,
  });

  final SubscriptionPlan selectedPlan;
  final VoidCallback onCompare;
  final VoidCallback onTrial;
  final VoidCallback onSubscribe;

  static const Color _brown = Color(0xFF8B6914);
  static const Color _titleColor = Color(0xFF1A1C1E);

  @override
  Widget build(BuildContext context) {
    final bool isFree = selectedPlan.tier == SubscriptionTier.free;
    final String subscribeLabel =
        isFree ? '使用免费版' : '立即开通 · ${selectedPlan.name}';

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
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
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
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onTrial,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _brown,
                      side: const BorderSide(color: Color(0xFFE8D4A8)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      '7 天免费试用',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: onSubscribe,
              style: FilledButton.styleFrom(
                backgroundColor: _brown,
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
            activeTrackColor: const Color(0xFF8B6914),
            onChanged: (bool v) =>
                onChanged(v ? BillingCycle.yearly : BillingCycle.monthly),
          ),
          const SizedBox(width: 10),
          const Text(
            '按年付费',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1A1C1E),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              '省 40%',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFFE65100),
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
    const Color titleColor = Color(0xFF1A1C1E);
    const Color subColor = Color(0xFF6C737A);
    const Color brown = Color(0xFF8B6914);
    const Color goldBadge = Color(0xFF9A7B4F);

    final bool isFree = plan.tier == SubscriptionTier.free;
    final bool isPaid = !isFree;

    Color borderColor = const Color(0xFFE8EAED);
    double borderWidth = 1;
    if (isSelected) {
      borderColor = brown;
      borderWidth = 2;
    } else if (plan.isMostPopular) {
      borderColor = brown.withOpacity(0.45);
      borderWidth = 1.5;
    } else if (isCurrent) {
      borderColor = goldBadge;
      borderWidth = 1.5;
    }

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: isSelected ? const Color(0xFFFFFBF3) : Colors.white,
            border: Border.all(color: borderColor, width: borderWidth),
          ),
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
                        Row(
                          children: <Widget>[
                            Text(
                              plan.name,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: isPaid ? brown : titleColor,
                              ),
                            ),
                            if (plan.isMostPopular) ...<Widget>[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF8E8),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  '最受欢迎',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: goldBadge,
                                  ),
                                ),
                              ),
                            ],
                            if (isCurrent) ...<Widget>[
                              const SizedBox(width: 8),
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
                  if (isPaid)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          plan.priceLabel(cycle),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: brown,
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
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.check,
                          size: 16,
                          color: isPaid ? brown : const Color(0xFF2E7D32),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            f,
                            style: const TextStyle(fontSize: 13, color: titleColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (plan.excludedFeatures != null) ...<Widget>[
                const SizedBox(height: 4),
                ...plan.excludedFeatures!.map(
                  (String f) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(Icons.close, size: 16, color: Colors.grey.shade400),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            f,
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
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
          color: selected ? const Color(0xFF8B6914) : Colors.transparent,
          border: Border.all(
            color: selected ? const Color(0xFF8B6914) : const Color(0xFFC9CDD3),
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
