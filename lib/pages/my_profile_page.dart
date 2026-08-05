import 'package:flutter/material.dart';

import '../legal/legal_documents.dart';
import '../models/subscription_plan.dart';
import '../services/auth_service.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../utils/home_onboarding_prefs.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/membership_badge.dart';
import '../widgets/profile_avatar.dart';
import 'account_deletion_page.dart';
import 'help_feedback_page.dart';
import 'login_page.dart';
import 'profile_detail_page.dart';
import 'register_complete_page.dart';
import 'subscription_plans_page.dart';

class MyProfilePage extends StatefulWidget {
  const MyProfilePage({super.key});

  @override
  State<MyProfilePage> createState() => _MyProfilePageState();
}

class _MyProfilePageState extends State<MyProfilePage> {
  final SubscriptionService _subscription = SubscriptionService.instance;
  final AuthService _auth = AuthService.instance;

  @override
  void initState() {
    super.initState();
    _subscription.addListener(_onSubscriptionChanged);
    _auth.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    _subscription.removeListener(_onSubscriptionChanged);
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onSubscriptionChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onAuthChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openProfileDetail() async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const ProfileDetailPage()),
    );
  }

  Future<void> _openLogin() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
    );
    if (!mounted) {
      return;
    }
    if (AuthService.instance.isLoggedIn &&
        AuthService.instance.user?.registrationCompleted != true) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const RegisterCompletePage()),
      );
    }
  }

  Future<void> _openSubscriptionPlans() async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const SubscriptionPlansPage(),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final bool? confirmed = await AppDialogs.confirm(
      context,
      title: '确认退出登录',
      message: '退出后需要重新登录才能同步和管理个人旅行记录。',
      confirmLabel: '退出登录',
    );
    if (confirmed == true) {
      await _auth.logout();
    }
  }

  void _showPrivacyPolicy() {
    openLegalDocument(context, LegalDocumentKind.privacyPolicy);
  }

  void _showUserAgreement() {
    openLegalDocument(context, LegalDocumentKind.userAgreement);
  }

  void _showAbout() {
    AppDialogs.alert(
      context,
      title: '关于自游记',
      message: '版本 1.0.0\n\n记录你去过的每一座城市与瞬间。',
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color pageBg = AppTheme.surfaceMuted;
    const Color titleColor = AppTheme.title;
    const Color subColor = AppTheme.subtitle;
    const Color linkColor = AppTheme.primary;
    const Color dividerColor = AppTheme.border;

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 12),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: '返回主页',
                    icon: const Icon(Icons.home_outlined),
                    iconSize: 28,
                    color: titleColor,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () {
                      AppDialogs.tip(context, '设置（示例）');
                    },
                    icon: Icon(Icons.settings_outlined, color: Colors.grey.shade800),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (!_auth.isLoggedIn) ...<Widget>[
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE8EAED)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFC9CDD3),
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                Icons.person_outline,
                                size: 32,
                                color: Colors.grey.shade400,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '登录后查看旅行记录',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: titleColor,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    '同步数据·生成海报·多端使用',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: subColor,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: _openLogin,
                        icon: const Icon(Icons.login_rounded),
                        label: const Text(
                          '立即登录 / 注册',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primary,
                          side: const BorderSide(color: AppTheme.primarySoftBorder),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 0,
                        children: <Widget>[
                          Text(
                            '登录即代表同意 ',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          ),
                          GestureDetector(
                            onTap: _showUserAgreement,
                            child: const Text(
                              '用户协议',
                              style: TextStyle(
                                fontSize: 12,
                                color: linkColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            ' 和 ',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          ),
                          GestureDetector(
                            onTap: _showPrivacyPolicy,
                            child: const Text(
                              '隐私政策',
                              style: TextStyle(
                                fontSize: 12,
                                color: linkColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ] else ...<Widget>[
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: _openProfileDetail,
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: <Widget>[
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: <Widget>[
                                    ProfileAvatar(
                                      avatarUrl: _auth.user?.avatarUrl,
                                      displayName:
                                          _auth.user?.displayName ?? '旅',
                                      radius: 28,
                                    ),
                                    if (MembershipBadge.shouldShow(
                                      _subscription.currentTier,
                                    ))
                                      Positioned(
                                        bottom: -4,
                                        right: -8,
                                        child: MembershipBadge(
                                          tier: _subscription.currentTier,
                                          size: MembershipBadgeSize.small,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        _auth.user?.displayName ?? '旅行者',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: titleColor,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _auth.user?.shortMaskedPhone ?? '',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: subColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(Icons.chevron_right,
                                    color: Colors.grey.shade400),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _SubscriptionStatusCard(
                        statusLabel: _subscription.statusLabel(),
                        isPaid: _subscription.isPaid,
                        onUpgrade: _openSubscriptionPlans,
                      ),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Divider(height: 1, color: dividerColor),
                    ),
                    _MenuRow(
                      icon: Icons.help_outline_rounded,
                      iconBg: AppTheme.primarySoft,
                      iconColor: AppTheme.primary,
                      title: '帮助与反馈',
                      onTap: () {
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const HelpFeedbackPage(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    _MenuRow(
                      icon: Icons.article_outlined,
                      iconBg: const Color(0xFFFFF3E6),
                      iconColor: const Color(0xFFE65100),
                      title: '用户协议',
                      onTap: _showUserAgreement,
                    ),
                    const SizedBox(height: 8),
                    _MenuRow(
                      icon: Icons.shield_outlined,
                      iconBg: const Color(0xFFE8F5E9),
                      iconColor: const Color(0xFF2E7D32),
                      title: '隐私政策',
                      onTap: _showPrivacyPolicy,
                    ),
                    const SizedBox(height: 8),
                    _MenuRow(
                      icon: Icons.info_outline,
                      iconBg: const Color(0xFFF0F0F0),
                      iconColor: const Color(0xFF616161),
                      title: '关于自游记',
                      trailing: 'v1.0.0',
                      onTap: _showAbout,
                    ),
                    const SizedBox(height: 8),
                    _MenuRow(
                      icon: Icons.lightbulb_outline,
                      iconBg: const Color(0xFFE3F2FD),
                      iconColor: const Color(0xFF1565C0),
                      title: '新手指引',
                      onTap: () async {
                        await HomeOnboardingPrefs.requestReplay();
                        if (!mounted) {
                          return;
                        }
                        Navigator.of(context).popUntil(
                          (Route<dynamic> r) => r.isFirst,
                        );
                      },
                    ),
                    if (_auth.isLoggedIn) ...<Widget>[
                      const SizedBox(height: 8),
                      _MenuRow(
                        icon: Icons.person_off_outlined,
                        iconBg: const Color(0xFFFFEBEE),
                        iconColor: const Color(0xFFC62828),
                        title: '注销账号',
                        onTap: () async {
                          if (!await AuthGate.requireLogin(context)) {
                            return;
                          }
                          if (!mounted) {
                            return;
                          }
                          await Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => const AccountDeletionPage(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      TextButton(
                        onPressed: _confirmLogout,
                        child: const Text('退出登录'),
                      ),
                    ],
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

class _SubscriptionStatusCard extends StatelessWidget {
  const _SubscriptionStatusCard({
    required this.statusLabel,
    required this.isPaid,
    required this.onUpgrade,
  });

  final String statusLabel;
  final bool isPaid;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.primarySoft,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onUpgrade,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.primarySoftBorder),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isPaid
                      ? Icons.verified_outlined
                      : Icons.workspace_premium_outlined,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isPaid
                          ? '自游记 ${SubscriptionService.instance.currentPlan.name}'
                          : '升级 Pro',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.title,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      statusLabel,
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              Text(
                isPaid ? '管理' : '查看',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final VoidCallback onTap;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 22, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1C1E),
                  ),
                ),
              ),
              if (trailing != null)
                Text(
                  trailing!,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
                ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
