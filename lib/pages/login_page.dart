import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../analytics/analytics_events.dart';
import '../analytics/analytics_service.dart';
import '../services/auth_service.dart';
import '../widgets/captcha_gate.dart';
import 'home_map_page.dart';
import 'otp_verify_page.dart';
import 'password_reset_page.dart';

/// 登录页：验证码 / 密码双 Tab。
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  static const Color _bg = Color(0xFFF2F3F5);
  static const Color _title = Color(0xFF1A1C1E);
  static const Color _sub = Color(0xFF6C737A);
  static const Color _brown = Color(0xFF8B6914);

  late final TabController _tabs;
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _loading = false;
  bool _noPasswordHint = false;

  @override
  void initState() {
    super.initState();
    trackEvent(AnalyticsEvents.loginPageView);
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() {
      if (_tabs.indexIsChanging) {
        setState(() => _noPasswordHint = false);
      }
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtpAndNavigate() async {
    final String? captchaToken = await CaptchaGate.verify(context);
    if (captchaToken == null || !mounted) {
      return;
    }
    try {
      setState(() => _loading = true);
      await AuthService.instance.sendOtp(
        _phoneCtrl.text,
        captchaToken: captchaToken,
      );
      if (!mounted) {
        return;
      }
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OtpVerifyPage(phone: _phoneCtrl.text),
        ),
      );
    } on AuthException catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _submitOtpLogin() async {
    if (_otpCtrl.text.length != 6) {
      _showError('请输入 6 位验证码');
      return;
    }
    try {
      setState(() => _loading = true);
      final AuthVerifyResult result =
          await AuthService.instance.verifyOtp(_otpCtrl.text);
      if (!mounted) {
        return;
      }
      Navigator.pop(context, result.isNewUser);
    } on AuthException catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _submitPasswordLogin() async {
    try {
      setState(() {
        _loading = true;
        _noPasswordHint = false;
      });
      await AuthService.instance.loginWithPassword(
        _phoneCtrl.text,
        _passwordCtrl.text,
      );
      if (mounted) {
        Navigator.pop(context, false);
      }
    } on AuthException catch (e) {
      setState(() => _noPasswordHint = e.noPassword);
      _showError(e.message);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _goHome() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
      return;
    }
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(builder: (_) => const HomeMapPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: _goHome,
                icon: const Icon(Icons.home_rounded, size: 20),
                tooltip: '返回主页',
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Column(
                children: <Widget>[
                  Icon(Icons.public, size: 48, color: _brown),
                  SizedBox(height: 12),
                  Text(
                    '旅行相册',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: _title,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    '记录每一次出发',
                    style: TextStyle(fontSize: 15, color: _sub),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE8EAED)),
              ),
              child: Column(
                children: <Widget>[
                  TabBar(
                    controller: _tabs,
                    labelColor: _brown,
                    unselectedLabelColor: _sub,
                    indicatorColor: _brown,
                    indicatorWeight: 2.5,
                    tabs: const <Widget>[
                      Tab(text: '验证码登录'),
                      Tab(text: '密码登录'),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: AnimatedBuilder(
                      animation: _tabs,
                      builder: (BuildContext context, Widget? _) {
                        return _tabs.index == 0
                            ? _buildOtpForm()
                            : _buildPasswordForm();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneField() {
    return TextField(
      controller: _phoneCtrl,
      keyboardType: TextInputType.phone,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(11),
      ],
      decoration: InputDecoration(
        prefixIcon: SizedBox(
          width: 72,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text('+86', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade800)),
              Icon(Icons.arrow_drop_down, color: Colors.grey.shade600, size: 20),
            ],
          ),
        ),
        hintText: '手机号',
        filled: true,
        fillColor: const Color(0xFFF8F9FA),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildOtpForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildPhoneField(),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: InputDecoration(
                  hintText: '输入验证码',
                  filled: true,
                  fillColor: const Color(0xFFF8F9FA),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: _loading ? null : _sendOtpAndNavigate,
              style: OutlinedButton.styleFrom(
                foregroundColor: _brown,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('获取验证码'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _loading ? null : _submitOtpLogin,
          icon: const Icon(Icons.login_rounded, size: 20),
          label: const Text('登录 / 注册'),
          style: FilledButton.styleFrom(
            backgroundColor: _brown,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '首次使用该手机号将自动完成注册，无需额外操作',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600, height: 1.4),
        ),
      ],
    );
  }

  Widget _buildPasswordForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildPhoneField(),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordCtrl,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            hintText: '登录密码',
            filled: true,
            fillColor: const Color(0xFFF8F9FA),
            suffixIcon: IconButton(
              icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (_noPasswordHint) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E8),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFF2D8AA)),
            ),
            child: Row(
              children: <Widget>[
                const Icon(Icons.info_outline, size: 18, color: _brown),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '该账号未设置密码？',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                  ),
                ),
                TextButton(
                  onPressed: () => _tabs.animateTo(0),
                  child: const Text('切换验证码登录'),
                ),
              ],
            ),
          ),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () {
              Navigator.push<void>(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PasswordResetPage(initialPhone: _phoneCtrl.text),
                ),
              );
            },
            child: const Text('忘记密码？'),
          ),
        ),
        FilledButton(
          onPressed: _loading ? null : _submitPasswordLogin,
          style: FilledButton.styleFrom(
            backgroundColor: _brown,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: const Text('登录', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
      ],
    );
  }
}
