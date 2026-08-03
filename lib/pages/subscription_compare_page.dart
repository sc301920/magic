import 'package:flutter/material.dart';

import '../models/subscription_plan.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../widgets/subscription_confirm_sheet.dart';

/// 三档 VIP 特权对比表。
class SubscriptionComparePage extends StatelessWidget {
  const SubscriptionComparePage({
    super.key,
    required this.cycle,
  });

  final BillingCycle cycle;

  Future<void> _subscribePro(BuildContext context) async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    final bool? ok = await SubscriptionConfirmSheet.show(
      context,
      plan: SubscriptionPlan.pro,
      cycle: cycle,
    );
    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已订阅 Pro')),
      );
      Navigator.pop(context);
    }
  }

  Future<void> _subscribeMax(BuildContext context) async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    final bool? ok = await SubscriptionConfirmSheet.show(
      context,
      plan: SubscriptionPlan.max,
      cycle: cycle,
    );
    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已订阅 Max')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color pageBg = Color(0xFFF2F3F5);
    const Color titleColor = Color(0xFF1A1C1E);
    const Color subColor = Color(0xFF6C737A);
    const Color brown = Color(0xFF8B6914);

    return Scaffold(
      backgroundColor: pageBg,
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
                    color: titleColor,
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Text(
                      'VIP特权对比',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: <Widget>[
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE8EAED)),
                    ),
                    child: Column(
                      children: <Widget>[
                        const Padding(
                          padding: EdgeInsets.fromLTRB(14, 14, 14, 10),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                flex: 2,
                                child: SizedBox.shrink(),
                              ),
                              Expanded(
                                child: Text(
                                  '免费',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: subColor,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  'Pro',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: brown,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  'Max',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: titleColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1, color: Color(0xFFE8EAED)),
                        for (int i = 0; i < FeatureComparisonRow.rows.length; i++) ...<Widget>[
                          if (i == 0 ||
                              FeatureComparisonRow.rows[i].category !=
                                  FeatureComparisonRow.rows[i - 1].category)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  FeatureComparisonRow.rows[i].category,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: titleColor,
                                  ),
                                ),
                              ),
                            ),
                          _CompareRow(row: FeatureComparisonRow.rows[i]),
                          if (i < FeatureComparisonRow.rows.length - 1)
                            const Divider(height: 1, color: Color(0xFFF0F1F3)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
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
                    ListenableBuilder(
                      listenable: SubscriptionService.instance,
                      builder: (BuildContext context, Widget? _) {
                        final String proLabel = cycle == BillingCycle.yearly
                            ? '开通Pro · ¥168/年'
                            : '开通Pro · ¥18/月';
                        return OutlinedButton(
                          onPressed: () => _subscribePro(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: brown,
                            side: const BorderSide(color: Color(0xFFE8D4A8)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            proLabel,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => _subscribeMax(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: brown,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        cycle == BillingCycle.yearly
                            ? '开通Max · ¥368/年'
                            : '开通Max · ¥38/月',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({required this.row});

  final FeatureComparisonRow row;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(
              row.feature,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF1A1C1E),
              ),
            ),
          ),
          Expanded(child: _Cell(enabled: row.freeEnabled, text: row.freeValue)),
          Expanded(child: _Cell(enabled: row.proEnabled, text: row.proValue)),
          Expanded(
            child: _Cell(
              enabled: row.maxEnabled,
              text: row.maxValue,
              highlight: row.maxHighlight,
            ),
          ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.enabled,
    required this.text,
    this.highlight = false,
  });

  final bool enabled;
  final String text;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    if (text.isNotEmpty) {
      return Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
          color: highlight ? const Color(0xFF8B6914) : const Color(0xFF1A1C1E),
        ),
      );
    }
    return Center(
      child: Icon(
        enabled
            ? (highlight ? Icons.star_rounded : Icons.check_circle)
            : Icons.close,
        size: 18,
        color: enabled
            ? (highlight ? const Color(0xFF8B6914) : const Color(0xFF2E7D32))
            : Colors.grey.shade300,
      ),
    );
  }
}
