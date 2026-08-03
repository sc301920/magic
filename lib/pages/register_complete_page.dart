import 'package:flutter/material.dart';

import '../models/auth_user.dart';
import '../services/auth_service.dart';

/// 注册成功 · 完善资料（设置密码）。
class RegisterCompletePage extends StatefulWidget {
  const RegisterCompletePage({super.key, this.initialPassword});

  /// 从前置注册页带来的密码，可预填；有值时不可跳过。
  final String? initialPassword;

  @override
  State<RegisterCompletePage> createState() => _RegisterCompletePageState();
}

class _RegisterCompletePageState extends State<RegisterCompletePage> {
  static const Color _navy = Color(0xFF1B3A5C);

  late final TextEditingController _nicknameCtrl;
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _confirmPasswordCtrl = TextEditingController();
  bool _obscure = true;
  bool _obscureConfirm = true;
  bool _loading = false;

  bool get _passwordLocked {
    final String? initial = widget.initialPassword?.trim();
    return initial != null && initial.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    final AuthUser? user = AuthService.instance.user;
    _nicknameCtrl = TextEditingController(
      text: user?.displayName ?? AuthService.generateDefaultNickname(),
    );
    final String? initial = widget.initialPassword?.trim();
    if (initial != null && initial.isNotEmpty) {
      _passwordCtrl.text = initial;
      _confirmPasswordCtrl.text = initial;
    }
  }

  @override
  void dispose() {
    _nicknameCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _logoutAndExit() async {
    await AuthService.instance.logout();
    if (mounted) {
      Navigator.popUntil(context, (Route<dynamic> r) => r.isFirst);
    }
  }

  Future<void> _submit({bool skipPassword = false}) async {
    if (_passwordLocked && skipPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('你已在注册页设置密码，请完成确认后继续')),
      );
      return;
    }

    final String password = _passwordCtrl.text.trim();
    final String confirm = _confirmPasswordCtrl.text.trim();
    if (!skipPassword) {
      if (password.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _passwordLocked ? '请确认登录密码' : '请设置登录密码，或选择跳过',
            ),
          ),
        );
        return;
      }
      if (!AuthService.isValidPassword(password)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('密码至少 8 位，且同时包含字母和数字')),
        );
        return;
      }
      if (password != confirm) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('两次输入的密码不一致')),
        );
        return;
      }
    }

    setState(() => _loading = true);
    try {
      await AuthService.instance.completeRegistration(
        displayName: _nicknameCtrl.text,
        password: skipPassword ? null : password,
      );
      if (mounted) {
        Navigator.popUntil(context, (Route<dynamic> r) => r.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('注册成功，开始记录旅行吧 🎉')),
        );
      }
    } on AuthException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  InputDecoration _decoration({
    required String label,
    String? helperText,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      helperText: helperText,
      filled: true,
      fillColor: Colors.white,
      suffixIcon: suffix,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE8EAED)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _navy, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AuthUser? user = AuthService.instance.user;
    final String phoneDisplay = user == null
        ? ''
        : AuthService.formatPhoneDisplay(user.phoneE164);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFF2F3F5),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: const Color(0xFF1A1C1E),
          automaticallyImplyLeading: false,
          title: const Text('完善注册信息'),
          actions: <Widget>[
            TextButton(
              onPressed: _loading ? null : _logoutAndExit,
              child: const Text('退出登录'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE8EAED)),
              ),
              child: Column(
                children: <Widget>[
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEFF6FC),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.travel_explore_rounded,
                      size: 36,
                      color: _navy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _nicknameCtrl.text,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    phoneDisplay,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '已为你分配默认头像和昵称，可立即修改，也可稍后在「我的」中编辑',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _nicknameCtrl,
              onChanged: (_) => setState(() {}),
              decoration: _decoration(label: '昵称'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _passwordCtrl,
              obscureText: _obscure,
              decoration: _decoration(
                label: '设置密码',
                helperText: '至少 8 位，需同时包含字母和数字',
                suffix: IconButton(
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _confirmPasswordCtrl,
              obscureText: _obscureConfirm,
              decoration: _decoration(
                label: '确认密码',
                helperText: '请再次输入密码',
                suffix: IconButton(
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _passwordLocked
                  ? '你已在注册页设置密码，请确认后完成注册'
                  : '设置密码后可用「密码登录」；也可继续使用验证码登录',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _loading ? null : () => _submit(),
                style: FilledButton.styleFrom(
                  backgroundColor: _navy,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  _loading ? '保存中…' : '完成，开始记录旅行 →',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            if (!_passwordLocked)
              TextButton(
                onPressed: _loading ? null : () => _submit(skipPassword: true),
                child: const Text(
                  '跳过，暂不设置密码',
                  style: TextStyle(color: _navy, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
