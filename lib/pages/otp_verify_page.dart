import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/auth_user.dart';
import '../services/auth_service.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/captcha_gate.dart';
import 'register_complete_page.dart';

/// 6 位验证码输入页（设计稿 Screen 3）。
class OtpVerifyPage extends StatefulWidget {
  const OtpVerifyPage({
    super.key,
    required this.phone,
    this.purpose = OtpPurpose.login,
    this.onVerified,
    this.initialPassword,
  });

  final String phone;
  final OtpPurpose purpose;
  final VoidCallback? onVerified;

  /// 新用户注册时预填的密码（来自注册页）。
  final String? initialPassword;

  @override
  State<OtpVerifyPage> createState() => _OtpVerifyPageState();
}

class _OtpVerifyPageState extends State<OtpVerifyPage> {
  static const Color _navy = AppTheme.primary;

  final List<TextEditingController> _digits =
      List<TextEditingController>.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes =
      List<FocusNode>.generate(6, (_) => FocusNode());

  Timer? _timer;
  int _secondsLeft = 60;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final TextEditingController c in _digits) {
      c.dispose();
    }
    for (final FocusNode f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  String get _code => _digits.map((TextEditingController c) => c.text).join();

  Future<void> _resend() async {
    if (_secondsLeft > 0) {
      return;
    }
    final String? captchaToken = await CaptchaGate.verify(context);
    if (captchaToken == null || !mounted) {
      return;
    }
    try {
      await AuthService.instance.sendOtp(
        widget.phone,
        purpose: widget.purpose,
        captchaToken: captchaToken,
      );
      _startTimer();
      if (mounted) {
        AppDialogs.tip(context, '验证码已重新发送');
      }
    } on AuthException catch (e) {
      if (mounted) {
        AppDialogs.tip(context, e.message);
      }
    }
  }

  Future<void> _verify() async {
    if (_loading) {
      return;
    }
    if (_code.length != 6) {
      AppDialogs.tip(context, '请输入完整验证码');
      return;
    }
    setState(() => _loading = true);
    try {
      final AuthVerifyResult result = await AuthService.instance.verifyOtp(_code);
      if (!mounted) {
        return;
      }
      if (widget.purpose == OtpPurpose.resetPassword) {
        widget.onVerified?.call();
        Navigator.pop(context, true);
        return;
      }
      final bool needsComplete = result.isNewUser ||
          AuthService.instance.user?.registrationCompleted != true;
      if (needsComplete) {
        await Navigator.pushReplacement<void, void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => RegisterCompletePage(
              initialPassword: widget.initialPassword,
            ),
          ),
        );
      } else {
        Navigator.popUntil(context, (Route<dynamic> r) => r.isFirst);
      }
    } on AuthException catch (e) {
      AppDialogs.tip(context, e.message);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _onDigitChanged(int index, String value) {
    if (value.length > 1) {
      _digits[index].text = value.substring(value.length - 1);
    }
    if (value.isNotEmpty && index < 5) {
      _focusNodes[index + 1].requestFocus();
    }
    if (_code.length == 6) {
      _verify();
    }
  }

  @override
  Widget build(BuildContext context) {
    final String e164 = AuthService.toE164(widget.phone);
    final String display = AuthService.formatPhoneDisplay(e164);

    return Scaffold(
      backgroundColor: AppTheme.surfaceMuted,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: AppTheme.title,
        title: const Text('输入验证码'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              '已发送 6 位验证码至\n$display',
              style: TextStyle(fontSize: 15, height: 1.5, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List<Widget>.generate(6, (int i) {
                return SizedBox(
                  width: 46,
                  child: TextField(
                    controller: _digits[i],
                    focusNode: _focusNodes[i],
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    maxLength: 1,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: InputDecoration(
                      counterText: '',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppTheme.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onChanged: (String v) => _onDigitChanged(i, v),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),
            Center(
              child: TextButton(
                onPressed: _secondsLeft > 0 ? null : _resend,
                style: TextButton.styleFrom(foregroundColor: _navy),
                child: Text(
                  _secondsLeft > 0
                      ? '未收到？${_secondsLeft}s 后重新发送'
                      : '重新发送验证码',
                ),
              ),
            ),
            const Spacer(),
            FilledButton(
              onPressed: _loading ? null : _verify,
              style: FilledButton.styleFrom(
                backgroundColor: _navy,
                foregroundColor: Colors.white,
                disabledBackgroundColor: _navy.withOpacity(0.45),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: const StadiumBorder(),
              ),
              child: Text(_loading ? '验证中…' : '验证'),
            ),
            const SizedBox(height: 12),
            if (widget.purpose == OtpPurpose.login)
              Text(
                '新用户验证成功后需完善资料；老用户验证后直接登录',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
          ],
        ),
      ),
    );
  }
}
