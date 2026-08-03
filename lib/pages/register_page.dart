import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../widgets/captcha_gate.dart';
import 'home_map_page.dart';
import 'privacy_consent_dialog.dart';

/// 注册页：手机号 + 验证码 + 设置密码，单页完成注册。
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, this.initialPhone});

  final String? initialPhone;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  static const Color _bgTop = Color(0xFFE8F2FB);
  static const Color _bgBottom = Color(0xFFF7FAFD);
  static const Color _navy = Color(0xFF1B3A5C);
  static const Color _title = Color(0xFF1A2B3C);
  static const Color _sub = Color(0xFF7A8794);
  static const Color _border = Color(0xFFE2E8F0);
  static const Color _fieldFill = Color(0xFFFBFCFD);

  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _confirmPasswordCtrl = TextEditingController();

  Timer? _cooldownTimer;
  int _secondsLeft = 0;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _loading = false;
  bool _sendingOtp = false;
  bool _agreedToTerms = false;

  @override
  void initState() {
    super.initState();
    final String? phone = widget.initialPhone?.trim();
    if (phone != null && phone.isNotEmpty) {
      _phoneCtrl.text = phone;
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _startCooldown([int seconds = AuthService.cooldownSeconds]) {
    _cooldownTimer?.cancel();
    setState(() => _secondsLeft = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (_secondsLeft <= 1) {
        t.cancel();
        if (mounted) {
          setState(() => _secondsLeft = 0);
        }
      } else if (mounted) {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _sendOtp() async {
    if (_secondsLeft > 0 || _sendingOtp) {
      return;
    }
    if (!AuthService.isValidPhone(_phoneCtrl.text.trim())) {
      _showError('请输入正确的手机号');
      return;
    }
    final String? captchaToken = await CaptchaGate.verify(context);
    if (captchaToken == null || !mounted) {
      return;
    }
    try {
      setState(() => _sendingOtp = true);
      final int cooldown = await AuthService.instance.sendOtp(
        _phoneCtrl.text.trim(),
        captchaToken: captchaToken,
      );
      if (!mounted) {
        return;
      }
      _startCooldown(cooldown);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('验证码已发送')),
      );
    } on AuthException catch (e) {
      _showError(e.message);
      if (e.retryAfterSeconds != null && e.retryAfterSeconds! > 0) {
        _startCooldown(e.retryAfterSeconds!);
      }
    } finally {
      if (mounted) {
        setState(() => _sendingOtp = false);
      }
    }
  }

  Future<void> _submitRegister() async {
    if (_loading) {
      return;
    }
    if (!_agreedToTerms) {
      _showError('请先阅读并勾选同意用户协议和隐私政策');
      return;
    }
    if (!AuthService.isValidPhone(_phoneCtrl.text.trim())) {
      _showError('请输入正确的手机号');
      return;
    }
    final String otp = _otpCtrl.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      _showError('请输入 6 位验证码');
      return;
    }
    final String password = _passwordCtrl.text.trim();
    final String confirm = _confirmPasswordCtrl.text.trim();
    if (password.isEmpty) {
      _showError('请设置登录密码');
      return;
    }
    if (!AuthService.isValidPassword(password)) {
      _showError('密码至少 8 位，且同时包含字母和数字');
      return;
    }
    if (password != confirm) {
      _showError('两次输入的密码不一致');
      return;
    }

    setState(() => _loading = true);
    try {
      final AuthVerifyResult result =
          await AuthService.instance.verifyOtp(otp);
      if (!mounted) {
        return;
      }

      final bool alreadyRegistered = !result.isNewUser &&
          AuthService.instance.user?.registrationCompleted == true;
      if (alreadyRegistered) {
        await AuthService.instance.logout();
        if (!mounted) {
          return;
        }
        _showError('该手机号已注册，请直接登录');
        return;
      }

      await AuthService.instance.completeRegistration(
        displayName: AuthService.instance.user?.displayName ??
            AuthService.generateDefaultNickname(),
        password: password,
      );

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(privacyConsentKey, true);

      if (!mounted) {
        return;
      }
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      // 注册完成即已登录：清空登录/注册栈，进入首页
      Navigator.of(context).pushAndRemoveUntil<void>(
        MaterialPageRoute<void>(builder: (_) => const HomeMapPage()),
        (Route<dynamic> route) => false,
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('注册成功，已自动登录')),
      );
      return;
    } on AuthException catch (e) {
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

  void _showPrivacyPolicy() {
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('隐私政策'),
          content: const SingleChildScrollView(
            child: Text(
              '旅行数据与照片默认仅保存在本机（v1.0），不会上传至第三方服务器。'
              '若您开启云同步，将通过 HTTPS 加密传输；我们承诺不会将您的照片用于模型训练等用途。'
              '您可随时在设置中关闭同步或清除本地缓存。',
              style: TextStyle(fontSize: 15, height: 1.65),
            ),
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('我知道了'),
            ),
          ],
        );
      },
    );
  }

  void _showUserAgreement() {
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('用户协议'),
          content: const Text(
            '欢迎使用自游记。请遵守当地法律法规，尊重他人肖像与版权；'
            '您对自己上传或记录的内容负责。本协议为示例文案，可替换为正式法务文本。',
            style: TextStyle(fontSize: 15, height: 1.65),
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('我知道了'),
            ),
          ],
        );
      },
    );
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData prefixIcon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFA0AAB4), fontSize: 14),
      prefixIcon: Icon(prefixIcon, size: 20, color: const Color(0xFF8A97A5)),
      suffixIcon: suffix,
      filled: true,
      fillColor: _fieldFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: _sub,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.55),
            radius: 1.15,
            colors: <Color>[_bgTop, _bgBottom, Colors.white],
            stops: <double>[0.0, 0.55, 1.0],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: <Widget>[
              ListView(
                padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
                children: <Widget>[
                  const SizedBox(height: 12),
                  _buildHero(),
                  const SizedBox(height: 28),
                  _buildCard(),
                  const SizedBox(height: 22),
                  _buildFooterLinks(),
                ],
              ),
              Positioned(
                left: 8,
                top: 4,
                child: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                  color: _sub,
                  tooltip: '返回',
                ),
              ),
              if (_loading)
                const Positioned.fill(
                  child: ColoredBox(
                    color: Color(0x22FFFFFF),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Column(
      children: <Widget>[
        Container(
          width: 78,
          height: 78,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: const Color(0xFF7EB6E8).withOpacity(0.45),
                blurRadius: 22,
                spreadRadius: 2,
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(color: const Color(0xFFD6E8F7), width: 3),
          ),
          child: const CircleAvatar(
            backgroundColor: Color(0xFFEFF6FC),
            child: Icon(Icons.travel_explore_rounded, size: 34, color: _navy),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          '开启你的旅途',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: _title,
            height: 1.25,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '填写手机号与密码，验证后即可开始记录',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            color: _sub,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildCard() {
    final bool canSend = _secondsLeft <= 0 && !_sendingOtp;

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF1B3A5C).withOpacity(0.08),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _fieldLabel('手机号'),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(11),
            ],
            decoration: _fieldDecoration(
              hint: '请输入手机号',
              prefixIcon: Icons.phone_iphone_rounded,
            ),
          ),
          const SizedBox(height: 16),
          _fieldLabel('验证码'),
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
                  decoration: _fieldDecoration(
                    hint: '请输入 6 位验证码',
                    prefixIcon: Icons.sms_outlined,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: canSend ? _sendOtp : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _navy,
                  side: const BorderSide(color: _border),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  _sendingOtp
                      ? '发送中'
                      : (_secondsLeft > 0 ? '${_secondsLeft}s' : '获取验证码'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _fieldLabel('设置密码'),
          TextField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            decoration: _fieldDecoration(
              hint: '至少 8 位，含字母和数字',
              prefixIcon: Icons.lock_outline_rounded,
              suffix: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: const Color(0xFF8A97A5),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _fieldLabel('确认密码'),
          TextField(
            controller: _confirmPasswordCtrl,
            obscureText: _obscureConfirm,
            decoration: _fieldDecoration(
              hint: '请再次输入密码',
              prefixIcon: Icons.lock_outline_rounded,
              suffix: IconButton(
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: const Color(0xFF8A97A5),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildAgreementRow(),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _loading ? null : _submitRegister,
              style: FilledButton.styleFrom(
                backgroundColor: _navy,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _navy.withOpacity(0.45),
                elevation: 2,
                shadowColor: _navy.withOpacity(0.35),
                shape: const StadiumBorder(),
              ),
              child: Text(
                _loading ? '注册中…' : '注册',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgreementRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: 22,
          width: 22,
          child: Checkbox(
            value: _agreedToTerms,
            activeColor: _navy,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            side: const BorderSide(color: Color(0xFFC5CED8)),
            onChanged: (bool? value) {
              setState(() => _agreedToTerms = value ?? false);
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                const Text(
                  '我已阅读并同意',
                  style: TextStyle(fontSize: 12.5, color: _sub, height: 1.4),
                ),
                GestureDetector(
                  onTap: _showUserAgreement,
                  child: const Text(
                    '《用户协议》',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _navy,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                ),
                const Text(
                  '和',
                  style: TextStyle(fontSize: 12.5, color: _sub, height: 1.4),
                ),
                GestureDetector(
                  onTap: _showPrivacyPolicy,
                  child: const Text(
                    '《隐私政策》',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _navy,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFooterLinks() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        const Text(
          '已有账号？',
          style: TextStyle(fontSize: 13.5, color: _sub),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: _navy,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            '立即登录',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}
