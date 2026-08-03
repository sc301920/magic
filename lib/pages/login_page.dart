import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analytics/analytics_events.dart';
import '../analytics/analytics_service.dart';
import '../services/auth_service.dart';
import '../widgets/captcha_gate.dart';
import 'home_map_page.dart';
import 'otp_verify_page.dart';
import 'password_reset_page.dart';
import 'privacy_consent_dialog.dart';
import 'register_complete_page.dart';
import 'register_page.dart';

/// 登录页：支持「密码登录」与「验证码登录」Tab 切换。
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static const Color _bgTop = Color(0xFFE8F2FB);
  static const Color _bgBottom = Color(0xFFF7FAFD);
  static const Color _navy = Color(0xFF1B3A5C);
  static const Color _title = Color(0xFF1A2B3C);
  static const Color _sub = Color(0xFF7A8794);
  static const Color _border = Color(0xFFE2E8F0);
  static const Color _fieldFill = Color(0xFFFBFCFD);
  static const String _rememberKey = 'login_remember_me';
  static const String _rememberPhoneKey = 'login_remember_phone';

  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();

  /// 0 = 密码登录，1 = 验证码登录
  int _tabIndex = 0;
  bool _obscurePassword = true;
  bool _loading = false;
  bool _noPasswordHint = false;
  bool _rememberMe = true;
  bool _agreedToTerms = false;

  bool get _isOtpTab => _tabIndex == 1;

  @override
  void initState() {
    super.initState();
    trackEvent(AnalyticsEvents.loginPageView);
    _restoreRemembered();
  }

  Future<void> _restoreRemembered() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final bool remember = prefs.getBool(_rememberKey) ?? true;
    final String? phone = prefs.getString(_rememberPhoneKey);
    if (!mounted) {
      return;
    }
    setState(() {
      _rememberMe = remember;
      if (remember && phone != null && phone.isNotEmpty) {
        _phoneCtrl.text = phone;
      }
    });
  }

  Future<void> _persistRemember() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberKey, _rememberMe);
    if (_rememberMe) {
      await prefs.setString(_rememberPhoneKey, _phoneCtrl.text.trim());
    } else {
      await prefs.remove(_rememberPhoneKey);
    }
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _switchTab(int index) {
    if (_tabIndex == index) {
      return;
    }
    setState(() {
      _tabIndex = index;
      _noPasswordHint = false;
    });
  }

  Future<void> _sendOtpAndNavigate() async {
    if (!_ensureAgreed()) {
      return;
    }
    final String? captchaToken = await CaptchaGate.verify(context);
    if (captchaToken == null || !mounted) {
      return;
    }
    try {
      setState(() => _loading = true);
      await AuthService.instance.sendOtp(
        _phoneCtrl.text.trim(),
        captchaToken: captchaToken,
      );
      if (!mounted) {
        return;
      }
      await _persistRemember();
      await _persistTermsConsent();
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OtpVerifyPage(phone: _phoneCtrl.text.trim()),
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

  Future<void> _submitPasswordLogin() async {
    if (!_ensureAgreed()) {
      return;
    }
    try {
      setState(() {
        _loading = true;
        _noPasswordHint = false;
      });
      await AuthService.instance.loginWithPassword(
        _phoneCtrl.text.trim(),
        _passwordCtrl.text.trim(),
      );
      await _persistRemember();
      await _persistTermsConsent();
      if (!mounted) {
        return;
      }
      final bool incomplete =
          AuthService.instance.user?.registrationCompleted != true;
      if (incomplete) {
        await Navigator.pushReplacement<void, void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const RegisterCompletePage(),
          ),
        );
        return;
      }
      Navigator.pop(context);
    } on AuthException catch (e) {
      setState(() => _noPasswordHint = e.noPassword);
      _showError(e.message);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  bool _ensureAgreed() {
    if (_agreedToTerms) {
      return true;
    }
    _showError('请先阅读并勾选同意用户协议和隐私政策');
    return false;
  }

  Future<void> _persistTermsConsent() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(privacyConsentKey, true);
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

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _goHome() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(builder: (_) => const HomeMapPage()),
    );
  }

  void _openResetPassword() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PasswordResetPage(initialPhone: _phoneCtrl.text),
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
                  onPressed: _goHome,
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
          '欢迎回到旅途',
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
          '登录以继续记录您的个人地理叙事',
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
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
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
          _buildLoginTabs(),
          const SizedBox(height: 20),
          if (_isOtpTab) _buildOtpForm() else _buildPasswordForm(),
        ],
      ),
    );
  }

  Widget _buildLoginTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F5F8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _LoginTabChip(
              label: '密码登录',
              selected: !_isOtpTab,
              onTap: () => _switchTab(0),
            ),
          ),
          Expanded(
            child: _LoginTabChip(
              label: '验证码登录',
              selected: _isOtpTab,
              onTap: () => _switchTab(1),
            ),
          ),
        ],
      ),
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

  Widget _buildAccountField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
      ],
    );
  }

  Widget _buildPasswordForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildAccountField(),
        const SizedBox(height: 16),
        _fieldLabel('密码'),
        TextField(
          controller: _passwordCtrl,
          obscureText: _obscurePassword,
          decoration: _fieldDecoration(
            hint: '请输入您的密码',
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
        if (_noPasswordHint) ...<Widget>[
          const SizedBox(height: 12),
          _NoPasswordHint(onSwitchOtp: () => _switchTab(1)),
        ],
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            SizedBox(
              height: 24,
              width: 24,
              child: Checkbox(
                value: _rememberMe,
                activeColor: _navy,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                side: const BorderSide(color: Color(0xFFC5CED8)),
                onChanged: (bool? value) {
                  setState(() => _rememberMe = value ?? false);
                },
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              '记住我',
              style: TextStyle(fontSize: 13, color: _sub),
            ),
            const Spacer(),
            TextButton(
              onPressed: _openResetPassword,
              style: TextButton.styleFrom(
                foregroundColor: _navy,
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                '找回密码',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildAgreementRow(),
        const SizedBox(height: 16),
        _PrimaryButton(
          label: '登录  →',
          onPressed: _loading ? null : _submitPasswordLogin,
        ),
      ],
    );
  }

  Widget _buildOtpForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildAccountField(),
        const SizedBox(height: 10),
        const Text(
          '验证码将发送至该手机号；新用户验证后可完善资料',
          style: TextStyle(fontSize: 12, color: _sub, height: 1.35),
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            SizedBox(
              height: 24,
              width: 24,
              child: Checkbox(
                value: _rememberMe,
                activeColor: _navy,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                side: const BorderSide(color: Color(0xFFC5CED8)),
                onChanged: (bool? value) {
                  setState(() => _rememberMe = value ?? false);
                },
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              '记住我',
              style: TextStyle(fontSize: 13, color: _sub),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildAgreementRow(),
        const SizedBox(height: 16),
        _PrimaryButton(
          label: '获取验证码  →',
          onPressed: _loading ? null : _sendOtpAndNavigate,
        ),
      ],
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
          '还没有账号？',
          style: TextStyle(fontSize: 13.5, color: _sub),
        ),
        TextButton(
          onPressed: () {
            Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) => RegisterPage(
                  initialPhone: _phoneCtrl.text.trim(),
                ),
              ),
            );
          },
          style: TextButton.styleFrom(
            foregroundColor: _navy,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            '立即加入探索',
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

class _LoginTabChip extends StatelessWidget {
  const _LoginTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      elevation: selected ? 1 : 0,
      shadowColor: const Color(0x331B3A5C),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? const Color(0xFF1B3A5C)
                  : const Color(0xFF7A8794),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF1B3A5C),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF1B3A5C).withOpacity(0.45),
          elevation: 2,
          shadowColor: const Color(0xFF1B3A5C).withOpacity(0.35),
          shape: const StadiumBorder(),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}

class _NoPasswordHint extends StatelessWidget {
  const _NoPasswordHint({required this.onSwitchOtp});

  final VoidCallback onSwitchOtp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F8FC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6E6F4)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.info_outline, size: 18, color: Color(0xFF1B3A5C)),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              '该账号未设置密码',
              style: TextStyle(fontSize: 13, color: Color(0xFF4A5A6A)),
            ),
          ),
          TextButton(
            onPressed: onSwitchOtp,
            child: const Text('验证码登录'),
          ),
        ],
      ),
    );
  }
}
