import 'package:flutter/material.dart';

import '../models/travel_city.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../data/city_icon_assets.dart';
import '../widgets/city_icon_thumbnail.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/profile_avatar.dart';
import 'account_deletion_page.dart';
import 'city_detail_page.dart';
import 'login_page.dart';
import 'profile_detail_page.dart';
import 'register_complete_page.dart';
import 'subscription_plans_page.dart';

class MyProfilePage extends StatefulWidget {
  const MyProfilePage({super.key, required this.visitedCities});

  final List<TravelCity> visitedCities;

  @override
  State<MyProfilePage> createState() => _MyProfilePageState();
}

class _MyProfilePageState extends State<MyProfilePage> {
  final SubscriptionService _subscription = SubscriptionService.instance;
  final AuthService _auth = AuthService.instance;
  final LocationService _locations = LocationService.instance;

  /// 登录后用服务端列表；未登录用进入页时传入的演示数据。
  List<TravelCity> get _visitedCities =>
      _auth.isLoggedIn ? _locations.visited : widget.visitedCities;

  @override
  void initState() {
    super.initState();
    _subscription.addListener(_onSubscriptionChanged);
    _auth.addListener(_onAuthChanged);
    _locations.addListener(_onLocationsChanged);
  }

  @override
  void dispose() {
    _subscription.removeListener(_onSubscriptionChanged);
    _auth.removeListener(_onAuthChanged);
    _locations.removeListener(_onLocationsChanged);
    super.dispose();
  }

  void _onSubscriptionChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onLocationsChanged() {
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
    final dynamic result = await Navigator.of(context).push<dynamic>(
      MaterialPageRoute<dynamic>(builder: (_) => const LoginPage()),
    );
    if (!mounted) {
      return;
    }
    if (result == true) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const RegisterCompletePage()),
      );
    }
  }

  Future<void> _openCityDetail(TravelCity city) async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    TravelCity toShow = city;
    if (city.isPersisted) {
      try {
        toShow = await _locations.fetchDetail(city.id!);
      } on LocationException {
        // 使用列表摘要
      }
    }
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push<bool?>(
      MaterialPageRoute<bool?>(
        builder: (_) => CityDetailPage(city: toShow),
      ),
    );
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

  int get _cityCount => _visitedCities.length;

  int get _photoTotal =>
      _visitedCities.fold<int>(0, (int s, TravelCity c) => s + c.photos);

  static const List<Color> _cityThumbColors = <Color>[
    Color(0xFF9EC5E8),
    Color(0xFFFFD6B0),
    Color(0xFFC8E6C9),
    Color(0xFFD1C4E9),
  ];

  String _citySubtitle(TravelCity city) {
    final int h = city.name.hashCode.abs();
    final int m = 1 + (h % 12);
    final int d = 1 + (h % 28);
    return '中国 · 2026-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
  }

  void _showPrivacyPolicy() {
    AppDialogs.sheet<void>(
      context,
      title: '隐私政策',
      subtitle: '更新于 2026-01-01',
      icon: Icons.shield_outlined,
      iconColor: const Color(0xFF2E7D32),
      iconBg: const Color(0xFFE8F5E9),
      child: SingleChildScrollView(
        child: Text(
          '旅行数据与照片默认仅保存在本机（v1.0），不会上传至第三方服务器。'
          '若您开启云同步，将通过 HTTPS 加密传输；我们承诺不会将您的照片用于模型训练等用途。'
          '您可随时在设置中关闭同步或清除本地缓存。',
          style: TextStyle(
            fontSize: 15,
            height: 1.65,
            color: Colors.grey.shade800,
          ),
        ),
      ),
      footer: FilledButton(
        onPressed: () => Navigator.pop(context),
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text('我知道了'),
      ),
    );
  }

  void _showUserAgreement() {
    AppDialogs.alert(
      context,
      title: '用户协议',
      message: '欢迎使用旅行相册。请遵守当地法律法规，尊重他人肖像与版权；'
          '您对自己上传或记录的内容负责。本协议为示例文案，可替换为正式法务文本。',
    );
  }

  void _showAbout() {
    AppDialogs.alert(
      context,
      title: '关于旅行相册',
      message: '版本 1.0.0\n\n记录你去过的每一座城市与瞬间。',
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color pageBg = Color(0xFFF2F3F5);
    const Color titleColor = Color(0xFF1A1C1E);
    const Color subColor = Color(0xFF6C737A);
    const Color linkColor = Color(0xFFB86C2C);
    const Color goldAccent = Color(0xFF9A7B4F);
    const Color dividerColor = Color(0xFFE8EAED);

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
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('设置（示例）')),
                      );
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
                          foregroundColor: titleColor,
                          side: const BorderSide(color: Color(0xFFD0D4DA)),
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
                                ProfileAvatar(
                                  avatarUrl: _auth.user?.avatarUrl,
                                  displayName: _auth.user?.displayName ?? '旅',
                                  radius: 28,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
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
                                Icon(Icons.chevron_right, color: Colors.grey.shade400),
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
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _StatPill(
                              value: '$_cityCount',
                              label: '城市',
                              accent: goldAccent,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatPill(
                              value: '$_photoTotal',
                              label: '照片',
                              accent: goldAccent,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Divider(height: 1, color: dividerColor),
                    ),
                    Row(
                      children: <Widget>[
                        Icon(Icons.place_outlined, size: 18, color: Colors.grey.shade600),
                        const SizedBox(width: 6),
                        Text(
                          '去过的城市',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const Spacer(),
                        if (_auth.isLoggedIn && _cityCount > 0)
                          Text(
                            '全部 $_cityCount 个',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: goldAccent,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (!_auth.isLoggedIn || _cityCount == 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Column(
                          children: <Widget>[
                            Icon(
                              Icons.map_outlined,
                              size: 56,
                              color: Colors.grey.shade300,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '登录后，你走过的每个城市',
                              style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '都会在这里留下印记',
                              style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: dividerColor),
                        ),
                        child: Column(
                          children: <Widget>[
                            for (int i = 0; i < _visitedCities.length; i++) ...<Widget>[
                              if (i > 0) const Divider(height: 1, color: dividerColor),
                              _VisitedCityRow(
                                city: _visitedCities[i],
                                subtitle: _citySubtitle(_visitedCities[i]),
                                thumbColor: _cityThumbColors[i % _cityThumbColors.length],
                                onTap: () => _openCityDetail(_visitedCities[i]),
                              ),
                            ],
                          ],
                        ),
                      ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Divider(height: 1, color: dividerColor),
                    ),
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
                      title: '关于旅行相册',
                      trailing: 'v1.0.0',
                      onTap: _showAbout,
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
    const Color goldAccent = Color(0xFF9A7B4F);
    const Color brown = Color(0xFF8B6914);

    return Material(
      color: const Color(0xFFFFF8E8),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onUpgrade,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFF2D8AA)),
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
                  color: brown,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isPaid
                          ? '旅行相册 ${SubscriptionService.instance.currentPlan.name}'
                          : '升级 Pro',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1A1C1E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      statusLabel,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              Text(
                isPaid ? '管理' : '查看',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: goldAccent,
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

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.value,
    required this.label,
    required this.accent,
  });

  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F6F1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }
}

class _VisitedCityRow extends StatelessWidget {
  const _VisitedCityRow({
    required this.city,
    required this.subtitle,
    required this.thumbColor,
    required this.onTap,
  });

  final TravelCity city;
  final String subtitle;
  final Color thumbColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              if (cityIconAssetPathForName(city.name) != null) ...<Widget>[
                CityIconThumbnail(
                  cityName: city.name,
                  size: 48,
                  borderRadius: 10,
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      city.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1A1C1E),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.photo_outlined, size: 16, color: Colors.grey.shade500),
              const SizedBox(width: 4),
              Text(
                '${city.photos}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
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
