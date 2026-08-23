import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/feedback_inbox_service.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../utils/home_onboarding_prefs.dart';
import '../widgets/app_dialogs.dart';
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
  final FeedbackInboxService _feedbackInbox = FeedbackInboxService.instance;

  @override
  void initState() {
    super.initState();
    _subscription.addListener(_onSubscriptionChanged);
    _auth.addListener(_onAuthChanged);
    _feedbackInbox.addListener(_onFeedbackInboxChanged);
    if (_auth.isLoggedIn) {
      _feedbackInbox.refresh();
    }
  }

  @override
  void dispose() {
    _subscription.removeListener(_onSubscriptionChanged);
    _auth.removeListener(_onAuthChanged);
    _feedbackInbox.removeListener(_onFeedbackInboxChanged);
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
    if (_auth.isLoggedIn) {
      _feedbackInbox.refresh();
    }
  }

  void _onFeedbackInboxChanged() {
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
                      _ProfileCard(
                        onTap: _openLogin,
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
                    ] else ...<Widget>[
                      _ProfileCard(
                        onTap: _openProfileDetail,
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
                      const SizedBox(height: 14),
                      _SubscriptionStatusCard(
                        statusLabel: _subscription.statusLabel(),
                        isPaid: _subscription.isPaid,
                        onUpgrade: _openSubscriptionPlans,
                      ),
                    ],
                    const SizedBox(height: 20),
                    _ProfileCard(
                      child: Column(
                        children: <Widget>[
                          _MenuRow(
                            icon: Icons.chat_bubble_outline_rounded,
                            iconColor: const Color(0xFFE8A838),
                            title: '帮助与反馈',
                            trailing: _feedbackInbox.hasUnread ? '有新回复' : null,
                            trailingHighlight: _feedbackInbox.hasUnread,
                            showBadge: _feedbackInbox.hasUnread,
                            onTap: () async {
                              if (!await AuthGate.requireLogin(context)) {
                                return;
                              }
                              if (!mounted) {
                                return;
                              }
                              await Navigator.of(context).push<void>(
                                MaterialPageRoute<void>(
                                  builder: (_) => const HelpFeedbackPage(
                                    initialTabIndex: 1,
                                  ),
                                ),
                              );
                              if (!mounted) {
                                return;
                              }
                              // 仅从详情返回后刷新角标；进入列表本身不标已读
                              await _feedbackInbox.refresh();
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
                            trailing: '再看一遍',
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
                    color: isPaid ? Colors.transparent : AppTheme.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: isPaid
                      ? const Text(
                          'VIP',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            height: 1,
                            color: Color(0xFFB8860B),
                          ),
                        )
                      : const Icon(
                          Icons.workspace_premium_outlined,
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
    this.trailingHighlight = false,
    this.showBadge = false,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final VoidCallback onTap;
  final String? trailing;
  final bool trailingHighlight;
  final bool showBadge;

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
              if (showBadge)
                Container(
                  width: 8,
                  height: 8,
                  margin: EdgeInsets.only(right: trailing != null ? 6 : 8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFA5151),
                    shape: BoxShape.circle,
                  ),
                ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    trailing!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          trailingHighlight ? FontWeight.w600 : FontWeight.w400,
                      color: trailingHighlight
                          ? const Color(0xFFFA5151)
                          : Colors.grey.shade500,
                    ),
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

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.child,
    this.onTap,
  });

  final Widget child;
  final VoidCallback? onTap;

  static const List<BoxShadow> _shadows = <BoxShadow>[
    BoxShadow(
      color: Color(0x18000000),
      blurRadius: 24,
      offset: Offset(0, 10),
      spreadRadius: -2,
    ),
    BoxShadow(
      color: Color(0x0C000000),
      blurRadius: 8,
      offset: Offset(0, 3),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    const BorderRadius radius = BorderRadius.all(Radius.circular(16));
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        boxShadow: _shadows,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? child
            : InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: child,
              ),
      ),
    );
  }
}
