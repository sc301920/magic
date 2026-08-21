import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../utils/home_onboarding_prefs.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/map_loading_transition.dart';
import '../widgets/membership_badge.dart';
import '../widgets/profile_avatar.dart';
import 'help_feedback_page.dart';
import 'login_page.dart';
import 'profile_detail_page.dart';
import 'register_complete_page.dart';
import 'settings_center_page.dart';
import 'subscription_plans_page.dart';

class MyProfilePage extends StatefulWidget {
  const MyProfilePage({
    super.key,
    this.embeddedInTab = false,
  });

  /// 作为首页底部 Tab 嵌入时隐藏「返回主页」，并去掉底部 SafeArea。
  final bool embeddedInTab;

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

  void _openSettingsCenter() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const SettingsCenterPage()),
    );
  }

  /// Debug：全屏预览地图加载过渡，点任意处关闭。
  void _previewMapLoading() {
    Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: true,
        pageBuilder: (_, __, ___) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).pop(),
          child: const Scaffold(
            backgroundColor: Colors.white,
            body: MapLoadingTransition(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color pageBg = AppTheme.surfaceMuted;
    const Color titleColor = AppTheme.title;
    const Color subColor = AppTheme.subtitle;

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        bottom: !widget.embeddedInTab,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!widget.embeddedInTab)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: '返回主页',
                    icon: const Icon(Icons.home_outlined),
                    iconSize: 28,
                    color: titleColor,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  widget.embeddedInTab ? 12 : 0,
                  16,
                  24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (!_auth.isLoggedIn) ...<Widget>[
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: _openLogin,
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppTheme.accent.withValues(alpha: 0.16),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.person_rounded,
                                    size: 30,
                                    color: AppTheme.accent,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        '登录 / 注册',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: titleColor,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        '登录后记录你的旅行足迹',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: AppTheme.accent,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: Colors.grey.shade400,
                                  size: 24,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ] else ...<Widget>[
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x14000000),
                              blurRadius: 18,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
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
                      ),
                      const SizedBox(height: 14),
                      _SubscriptionStatusCard(
                        statusLabel: _subscription.statusLabel(),
                        isPaid: _subscription.isPaid,
                        onUpgrade: _openSubscriptionPlans,
                      ),
                    ],
                    const SizedBox(height: 18),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 16,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Column(
                          children: <Widget>[
                            _MenuRow(
                              icon: Icons.chat_bubble_outline_rounded,
                              iconColor: const Color(0xFFE8A838),
                              title: '帮助与反馈',
                              onTap: () {
                                Navigator.of(context).push<void>(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const HelpFeedbackPage(),
                                  ),
                                );
                              },
                            ),
                            const Divider(
                              height: 1,
                              thickness: 1,
                              indent: 52,
                              endIndent: 16,
                              color: Color(0xFFF0F2F5),
                            ),
                            _MenuRow(
                              icon: Icons.auto_awesome_outlined,
                              iconColor: const Color(0xFF5BA88A),
                              title: '新手指引',
                              onTap: () async {
                                await HomeOnboardingPrefs.requestReplay();
                                if (!mounted) {
                                  return;
                                }
                                // 嵌入底栏时由首页监听 replay 切到地图；
                                // 若从个人中心又压了子页，则退回根路由。
                                if (Navigator.of(context).canPop()) {
                                  Navigator.of(context).popUntil(
                                    (Route<dynamic> r) => r.isFirst,
                                  );
                                }
                              },
                            ),
                            if (kDebugMode) ...<Widget>[
                              const Divider(
                                height: 1,
                                thickness: 1,
                                indent: 52,
                                endIndent: 16,
                                color: Color(0xFFF0F2F5),
                              ),
                              _MenuRow(
                                icon: Icons.map_outlined,
                                iconColor: const Color(0xFF5B8FA8),
                                title: '预览地图加载',
                                onTap: _previewMapLoading,
                              ),
                            ],
                            const Divider(
                              height: 1,
                              thickness: 1,
                              indent: 52,
                              endIndent: 16,
                              color: Color(0xFFF0F2F5),
                            ),
                            _MenuRow(
                              icon: Icons.settings_outlined,
                              iconColor: const Color(0xFF8B7355),
                              title: '设置中心',
                              onTap: _openSettingsCenter,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.explore_outlined,
                          size: 14,
                          color: AppTheme.accent,
                        ),
                        SizedBox(width: 6),
                        Text(
                          '走过的地方，都是你的故事',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.muted,
                            letterSpacing: 0.2,
                            height: 1.4,
                          ),
                        ),
                      ],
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
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onUpgrade,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppTheme.primarySoft,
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
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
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
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final VoidCallback onTap;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 22, color: iconColor),
              const SizedBox(width: 14),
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
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    trailing!,
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
                  ),
                ),
              Icon(Icons.chevron_right, size: 20, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
