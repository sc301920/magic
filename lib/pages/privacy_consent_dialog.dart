import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String privacyConsentKey = 'privacy_consent_v1';

/// 首启隐私政策同意弹窗。
Future<bool> ensurePrivacyConsent(BuildContext context) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(privacyConsentKey) == true) {
    return true;
  }

  if (!context.mounted) {
    return false;
  }

  final bool? agreed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext ctx) {
      return AlertDialog(
        title: const Text('隐私政策与用户协议'),
        content: const SingleChildScrollView(
          child: Text(
            '欢迎使用旅游人生地图。我们将依据《用户协议》和《隐私政策》处理您的个人信息，'
            '包括账号、旅行记录与照片等，用于提供地图记录与同步服务。\n\n'
            '使用前请阅读并同意相关条款。不同意将无法使用本应用。',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('不同意并退出'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('同意并继续'),
          ),
        ],
      );
    },
  );

  if (agreed == true) {
    await prefs.setBool(privacyConsentKey, true);
    return true;
  }
  return false;
}
