import 'package:flutter/material.dart';

import '../legal/legal_documents.dart';
import '../services/auth_service.dart';
import '../utils/auth_gate.dart';
import '../widgets/app_dialogs.dart';
import 'account_deletion_page.dart';

/// 设置中心：协议、关于、账号相关操作。
class SettingsCenterPage extends StatefulWidget {
  const SettingsCenterPage({super.key});

  @override
  State<SettingsCenterPage> createState() => _SettingsCenterPageState();
}

class _SettingsCenterPageState extends State<SettingsCenterPage> {
  final AuthService _auth = AuthService.instance;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (mounted) {
      setState(() {});
    }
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
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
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

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: pageBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          color: titleColor,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          '设置中心',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: titleColor,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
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
                  _SettingsMenuRow(
                    icon: Icons.article_outlined,
                    iconColor: const Color(0xFFE8A838),
                    title: '用户协议',
                    onTap: _showUserAgreement,
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    indent: 52,
                    endIndent: 16,
                    color: Color(0xFFF0F2F5),
                  ),
                  _SettingsMenuRow(
                    icon: Icons.shield_outlined,
                    iconColor: const Color(0xFF5BA88A),
                    title: '隐私政策',
                    onTap: _showPrivacyPolicy,
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    indent: 52,
                    endIndent: 16,
                    color: Color(0xFFF0F2F5),
                  ),
                  _SettingsMenuRow(
                    icon: Icons.info_outline,
                    iconColor: const Color(0xFF6B8EAE),
                    title: '关于自游记',
                    trailing: 'v1.0.0',
                    onTap: _showAbout,
                  ),
                  if (_auth.isLoggedIn) ...<Widget>[
                    const Divider(
                      height: 1,
                      thickness: 1,
                      indent: 52,
                      endIndent: 16,
                      color: Color(0xFFF0F2F5),
                    ),
                    _SettingsMenuRow(
                      icon: Icons.person_off_outlined,
                      iconColor: const Color(0xFFC75B5B),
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
                  ],
                ],
              ),
            ),
          ),
          if (_auth.isLoggedIn) ...<Widget>[
            const SizedBox(height: 24),
            TextButton(
              onPressed: _confirmLogout,
              child: const Text('退出登录'),
            ),
          ],
        ],
      ),
    );
  }
}

class _SettingsMenuRow extends StatelessWidget {
  const _SettingsMenuRow({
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
