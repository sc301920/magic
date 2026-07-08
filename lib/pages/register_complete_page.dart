import 'package:flutter/material.dart';

import '../models/auth_user.dart';
import '../services/auth_service.dart';

/// 注册成功 · 完善资料（可选密码，设计稿 Screen 1 注册完成）。
class RegisterCompletePage extends StatefulWidget {
  const RegisterCompletePage({super.key});

  @override
  State<RegisterCompletePage> createState() => _RegisterCompletePageState();
}

class _RegisterCompletePageState extends State<RegisterCompletePage> {
  static const Color _brown = Color(0xFF8B6914);

  late final TextEditingController _nicknameCtrl;
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  bool _ageConfirmed = false;

  @override
  void initState() {
    super.initState();
    final AuthUser? user = AuthService.instance.user;
    _nicknameCtrl = TextEditingController(
      text: user?.displayName ?? AuthService.generateDefaultNickname(),
    );
  }

  @override
  void dispose() {
    _nicknameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit({bool skipPassword = false}) async {
    if (!_ageConfirmed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请确认您已满 18 岁且不超过 35 岁')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await AuthService.instance.completeRegistration(
        displayName: _nicknameCtrl.text,
        password: skipPassword ? null : _passwordCtrl.text.trim(),
      );
      if (mounted) {
        Navigator.popUntil(context, (Route<dynamic> r) => r.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('注册成功，开始记录旅行吧 🎉')),
        );
      }
    } on AuthException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthUser? user = AuthService.instance.user;
    final String phoneDisplay = user == null
        ? ''
        : AuthService.formatPhoneDisplay(user.phoneE164);

    return Scaffold(
      backgroundColor: const Color(0xFFF2F3F5),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF1A1C1E),
        automaticallyImplyLeading: false,
        title: const Text('注册成功 🎉'),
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
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3F2FD),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.public, size: 36, color: Color(0xFF21638D)),
                ),
                const SizedBox(height: 12),
                Text(
                  _nicknameCtrl.text,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(phoneDisplay, style: TextStyle(color: Colors.grey.shade600)),
                const SizedBox(height: 12),
                Text(
                  '已为你分配默认头像和昵称，可立即修改，也可稍后在「我的」中编辑',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _nicknameCtrl,
            decoration: InputDecoration(
              labelText: '昵称',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _passwordCtrl,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: '设置密码（可选）',
              helperText: '也可每次使用验证码登录；至少 8 位，含字母和数字',
              filled: true,
              fillColor: Colors.white,
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            value: _ageConfirmed,
            onChanged: (bool? v) => setState(() => _ageConfirmed = v ?? false),
            title: const Text(
              '我确认已年满 18 岁且不超过 35 岁',
              style: TextStyle(fontSize: 14),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : () => _submit(),
            style: FilledButton.styleFrom(
              backgroundColor: _brown,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(
              _loading ? '保存中…' : '完成，开始记录旅行 →',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            onPressed: _loading ? null : () => _submit(skipPassword: true),
            child: const Text('跳过，暂不设置密码'),
          ),
        ],
      ),
    );
  }
}
