import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../legal/legal_documents.dart';
import '../widgets/app_dialogs.dart';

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
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                '欢迎使用自游记。我们将依据《用户协议》和《隐私政策》处理您的个人信息，'
                '包括账号、旅行记录与照片等，用于提供地图记录与同步服务。',
                style: TextStyle(fontSize: 15, height: 1.65),
              ),
              const SizedBox(height: 12),
              const Text(
                '请阅读并同意相关条款。不同意将无法使用本应用。',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: Color(0xFF5A6570),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                children: <Widget>[
                  TextButton(
                    onPressed: () => openLegalDocument(
                      ctx,
                      LegalDocumentKind.userAgreement,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('《用户协议》'),
                  ),
                  TextButton(
                    onPressed: () => openLegalDocument(
                      ctx,
                      LegalDocumentKind.privacyPolicy,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('《隐私政策》'),
                  ),
                ],
              ),
            ],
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
