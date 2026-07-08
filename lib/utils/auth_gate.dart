import 'package:flutter/material.dart';

import '../pages/login_page.dart';
import '../pages/register_complete_page.dart';
import '../services/auth_service.dart';

/// 未登录时跳转登录/注册流程。
class AuthGate {
  AuthGate._();

  static final AuthService _auth = AuthService.instance;

  /// 已登录返回 `true`；否则打开登录页，成功登录（含新用户完善资料）后返回 `true`。
  static Future<bool> requireLogin(BuildContext context) async {
    if (_auth.isLoggedIn) {
      return true;
    }
    final dynamic result = await Navigator.of(context).push<dynamic>(
      MaterialPageRoute<dynamic>(builder: (_) => const LoginPage()),
    );
    if (!context.mounted) {
      return _auth.isLoggedIn;
    }
    if (result == true) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const RegisterCompletePage()),
      );
    }
    return _auth.isLoggedIn;
  }
}
