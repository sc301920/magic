import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'config/amap_config.dart';
import 'pages/home_map_page.dart';
import 'pages/privacy_consent_dialog.dart';
import 'services/auth_service.dart';
import 'services/location_service.dart';
import 'services/push_service.dart';
import 'widgets/app_dialogs.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AmapConfig.loadLocal();
  await PushService.instance.initialize();
  runApp(const TravelMapApp());
  unawaited(_bootstrapSession());
}

Future<void> _bootstrapSession() async {
  try {
    await AuthService.instance.restoreSession();
  } catch (_) {
    // 本地 Token 无效或网络异常时不影响已打开的界面
  }
  if (AuthService.instance.isLoggedIn) {
    try {
      await LocationService.instance.refresh();
    } catch (_) {
      // 后端未启动时仍允许使用地图
    }
  }
}

class TravelMapApp extends StatelessWidget {
  const TravelMapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '旅游人生地图',
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const <Locale>[
        Locale('zh', 'CN'),
      ],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFB2CEFE),
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppTheme.primary,
          primary: AppTheme.primary,
        ),
        dialogTheme: AppDialogs.dialogTheme(),
        bottomSheetTheme: AppDialogs.bottomSheetTheme(),
      ),
      home: const _PrivacyGate(child: HomeMapPage()),
    );
  }
}

class _PrivacyGate extends StatefulWidget {
  const _PrivacyGate({required this.child});

  final Widget child;

  @override
  State<_PrivacyGate> createState() => _PrivacyGateState();
}

class _PrivacyGateState extends State<_PrivacyGate> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkConsent());
  }

  Future<void> _checkConsent() async {
    final bool ok = await ensurePrivacyConsent(context);
    if (!ok && mounted) {
      // 不同意则停留在空白页（移动端可手动杀进程）
      return;
    }
    if (mounted) {
      setState(() => _ready = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return widget.child;
  }
}
