import 'package:flutter/material.dart';

import '../pages/login_page.dart';
import '../pages/register_complete_page.dart';
import '../services/auth_service.dart';

/// 未登录或未完善注册资料时跳转登录/完善流程。
class AuthGate {
  AuthGate._();

  static final AuthService _auth = AuthService.instance;

  /// 已登录且资料完善返回 `true`；否则引导登录/完善，成功后返回 `true`。
  static Future<bool> requireLogin(BuildContext context) async {
    if (_auth.isLoggedIn && _isRegistrationComplete) {
      return true;
    }

    if (_auth.isLoggedIn && !_isRegistrationComplete) {
      await _openRegisterComplete(context);
      return _auth.isLoggedIn && _isRegistrationComplete;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
    );
    if (!context.mounted) {
      return _auth.isLoggedIn && _isRegistrationComplete;
    }

    if (_auth.isLoggedIn && !_isRegistrationComplete) {
      await _openRegisterComplete(context);
    }
    return _auth.isLoggedIn && _isRegistrationComplete;
  }

  static bool get _isRegistrationComplete =>
      _auth.user?.registrationCompleted == true;

  static Future<void> _openRegisterComplete(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const RegisterCompletePage()),
    );
  }
}
