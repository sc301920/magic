import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/app_dialogs.dart';
import 'login_page.dart';

/// 账号注销：二次确认后调用 DELETE /v1/me。
class AccountDeletionPage extends StatefulWidget {
  const AccountDeletionPage({super.key});

  @override
  State<AccountDeletionPage> createState() => _AccountDeletionPageState();
}

class _AccountDeletionPageState extends State<AccountDeletionPage> {
  final TextEditingController _confirmController = TextEditingController();
  bool _acknowledged = false;
  bool _submitting = false;

  static const String _confirmPhrase = '确认注销';

  bool get _canSubmit =>
      _acknowledged &&
      _confirmController.text.trim() == _confirmPhrase &&
      !_submitting;

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_acknowledged || _confirmController.text.trim() != _confirmPhrase) {
      AppDialogs.alert(
        context,
        title: '请完成确认',
        message: '请勾选说明并输入「$_confirmPhrase」',
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      await AuthService.instance.deleteAccount();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginPage()),
        (_) => false,
      );
      await AppDialogs.alert(
        context,
        title: '注销申请已提交',
        message: '账号已进入 15 天冷静期。期间重新登录可取消注销。',
      );
    } on AuthException catch (e) {
      if (mounted) {
        await AppDialogs.alert(context, title: '操作失败', message: e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets padding = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          '注销账号',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppTheme.title,
          ),
        ),
        iconTheme: const IconThemeData(color: AppTheme.title),
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: <Widget>[
                const _DeletionHeroCard(),
                const SizedBox(height: 16),
                const _DeletionSectionCard(
                  title: '将永久删除',
                  children: <Widget>[
                    _DeletionBullet(
                      icon: Icons.person_outline_rounded,
                      text: '个人资料与登录凭证',
                    ),
                    _DeletionBullet(
                      icon: Icons.map_outlined,
                      text: '全部旅行记录、足迹与照片',
                    ),
                    _DeletionBullet(
                      icon: Icons.workspace_premium_outlined,
                      text: '订阅与试用状态',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const _CoolingPeriodCard(),
                const SizedBox(height: 16),
                _ConfirmCard(
                  acknowledged: _acknowledged,
                  controller: _confirmController,
                  confirmPhrase: _confirmPhrase,
                  onAcknowledgedChanged: (bool value) {
                    setState(() => _acknowledged = value);
                  },
                  onConfirmChanged: (_) => setState(() {}),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + padding.bottom),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: AppTheme.border),
              ),
            ),
            child: FilledButton(
              onPressed: _canSubmit ? _submit : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.destructive,
                disabledBackgroundColor: const Color(0xFFE5E7EB),
                disabledForegroundColor: const Color(0xFF9CA3AF),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(_submitting ? '提交中…' : '确认注销账号'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeletionHeroCard extends StatelessWidget {
  const _DeletionHeroCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5F5),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF3D0D0)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xFFFFE4E4),
              shape: BoxShape.circle,
            ),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                Icons.warning_amber_rounded,
                color: AppTheme.destructive,
                size: 24,
              ),
            ),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '此操作不可轻易撤销',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.title,
                    height: 1.3,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  '提交后账号将进入冷静期。冷静期结束后，相关数据将按规则清除，请谨慎操作。',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeletionSectionCard extends StatelessWidget {
  const _DeletionSectionCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppTheme.title,
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _DeletionBullet extends StatelessWidget {
  const _DeletionBullet({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppTheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                height: 1.35,
                color: Color(0xFF374151),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoolingPeriodCard extends StatelessWidget {
  const _CoolingPeriodCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.cardShadow,
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.timer_outlined, size: 20, color: AppTheme.primary),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '15 天冷静期',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.title,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '冷静期内重新登录，即可取消注销申请。过期后账号与数据将不可恢复。',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmCard extends StatelessWidget {
  const _ConfirmCard({
    required this.acknowledged,
    required this.controller,
    required this.confirmPhrase,
    required this.onAcknowledgedChanged,
    required this.onConfirmChanged,
  });

  final bool acknowledged;
  final TextEditingController controller;
  final String confirmPhrase;
  final ValueChanged<bool> onAcknowledgedChanged;
  final ValueChanged<String> onConfirmChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CheckboxListTile(
            value: acknowledged,
            onChanged: (bool? value) {
              onAcknowledgedChanged(value ?? false);
            },
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            activeColor: AppTheme.primary,
            title: const Text(
              '我已了解数据将被永久删除，且 15 天冷静期内可登录撤销',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: Color(0xFF374151),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '请输入「$confirmPhrase」以继续',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            onChanged: onConfirmChanged,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppTheme.title,
            ),
            decoration: InputDecoration(
              hintText: confirmPhrase,
              hintStyle: const TextStyle(
                color: Color(0xFFB0B7C0),
                fontWeight: FontWeight.w500,
              ),
              filled: true,
              fillColor: const Color(0xFFF7F8FA),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppTheme.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
