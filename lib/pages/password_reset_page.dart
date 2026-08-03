import 'package:flutter/material.dart';

import '../models/auth_user.dart';
import '../services/auth_service.dart';
import '../widgets/captcha_gate.dart';
import 'otp_verify_page.dart';

/// 忘记/设置密码：两步（验码 → 设新密码，设计稿 Screen 2–3）。
class PasswordResetPage extends StatefulWidget {
  const PasswordResetPage({super.key, this.initialPhone = ''});

  final String initialPhone;

  @override
  State<PasswordResetPage> createState() => _PasswordResetPageState();
}

class _PasswordResetPageState extends State<PasswordResetPage> {
  static const Color _navy = Color(0xFF1B3A5C);
  static const Color _title = Color(0xFF1A2B3C);
  static const Color _sub = Color(0xFF7A8794);
  static const Color _border = Color(0xFFE2E8F0);

  int _step = 0;
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  bool _obscure1 = true;
  bool _obscure2 = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _phoneCtrl.text = widget.initialPhone;
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final String? captchaToken = await CaptchaGate.verify(context);
    if (captchaToken == null || !mounted) {
      return;
    }
    try {
      setState(() => _loading = true);
      await AuthService.instance.sendOtp(
        _phoneCtrl.text,
        purpose: OtpPurpose.resetPassword,
        captchaToken: captchaToken,
      );
      if (!mounted) {
        return;
      }
      final bool? ok = await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => OtpVerifyPage(
            phone: _phoneCtrl.text,
            purpose: OtpPurpose.resetPassword,
          ),
        ),
      );
      if (ok == true && mounted) {
        setState(() => _step = 1);
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _confirmPassword() async {
    if (_passwordCtrl.text != _confirmCtrl.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('两次输入的密码不一致')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await AuthService.instance.confirmPasswordReset(_passwordCtrl.text);
      if (mounted) {
        Navigator.popUntil(context, (Route<dynamic> r) => r.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('密码已更新，其他设备已退出登录')),
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFD),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _title,
        title: const Text('设置新密码'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: <Widget>[
          _StepIndicator(current: _step, accent: _navy),
          const SizedBox(height: 24),
          if (_step == 0) _buildStep1() else _buildStep2(),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? prefixText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixText: prefixText,
      filled: true,
      fillColor: const Color(0xFFFBFCFD),
      suffixIcon: suffixIcon,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _navy, width: 1.4),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _border),
      ),
    );
  }

  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          '第一步：验证手机号',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _title,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '我们将向该号码发送验证码',
          style: TextStyle(color: _sub),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: _fieldDecoration(
            label: '手机号',
            prefixText: '+86 ',
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _loading ? null : _sendOtp,
          style: FilledButton.styleFrom(
            backgroundColor: _navy,
            foregroundColor: Colors.white,
            disabledBackgroundColor: _navy.withOpacity(0.45),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: const StadiumBorder(),
          ),
          child: Text(_loading ? '发送中…' : '验证通过，下一步 →'),
        ),
      ],
    );
  }

  Widget _buildStep2() {
    final String strength =
        AuthService.passwordStrengthLabel(_passwordCtrl.text);
    final bool match = _passwordCtrl.text.isNotEmpty &&
        _passwordCtrl.text == _confirmCtrl.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          '第二步：设置新密码',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _title,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Icon(Icons.check_circle, size: 18, color: Colors.green.shade600),
            const SizedBox(width: 6),
            Text('身份验证通过', style: TextStyle(color: Colors.green.shade700)),
          ],
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _passwordCtrl,
          obscureText: _obscure1,
          onChanged: (_) => setState(() {}),
          decoration: _fieldDecoration(
            label: '新密码',
            suffixIcon: IconButton(
              icon: Icon(_obscure1 ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _obscure1 = !_obscure1),
            ),
          ),
        ),
        if (strength.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: strength == '强' ? 1 : (strength == '中' ? 0.66 : 0.33),
            backgroundColor: Colors.grey.shade200,
            color: strength == '强'
                ? Colors.green
                : (strength == '中' ? Colors.orange : Colors.red),
          ),
          Text(
            '密码强度：$strength',
            style: const TextStyle(fontSize: 12, color: _sub),
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _confirmCtrl,
          obscureText: _obscure2,
          onChanged: (_) => setState(() {}),
          decoration: _fieldDecoration(
            label: '确认新密码',
            suffixIcon: Icon(
              match ? Icons.check_circle : Icons.radio_button_unchecked,
              color: match ? Colors.green : Colors.grey,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          '修改后当前设备保持登录，其他设备将自动退出',
          style: TextStyle(fontSize: 12, color: _sub),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _loading ? null : _confirmPassword,
          icon: const Icon(Icons.lock_outline, size: 18),
          label: Text(_loading ? '保存中…' : '确认修改密码'),
          style: FilledButton.styleFrom(
            backgroundColor: _navy,
            foregroundColor: Colors.white,
            disabledBackgroundColor: _navy.withOpacity(0.45),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: const StadiumBorder(),
          ),
        ),
      ],
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.current, required this.accent});

  final int current;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        _dot(active: current >= 0, label: '1'),
        Expanded(
          child: Container(
            height: 2,
            color: current >= 1 ? accent : Colors.grey.shade300,
          ),
        ),
        _dot(active: current >= 1, label: '2'),
      ],
    );
  }

  Widget _dot({required bool active, required String label}) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? accent : Colors.grey.shade300,
        shape: BoxShape.circle,
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
      ),
    );
  }
}
