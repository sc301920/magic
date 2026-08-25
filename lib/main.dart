import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'config/amap_config.dart';
import 'pages/home_map_page.dart';
import 'pages/privacy_consent_dialog.dart';
import 'pages/welcome_page.dart';
import 'services/achievement_service.dart';
import 'services/auth_service.dart';
import 'services/feedback_inbox_service.dart';
import 'services/location_service.dart';
import 'services/push_service.dart';
import 'utils/welcome_prefs.dart';
import 'widgets/app_dialogs.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await AmapConfig.loadLocal();
  } catch (_) {
    // Key 加载失败不阻断启动；地图页会提示配置。
  }
  try {
    await PushService.instance.initialize();
  } catch (_) {}
  runApp(const TravelMapApp());
  unawaited(_bootstrapSession());
}

Future<void> _bootstrapSession() async {
  await AchievementService.instance.loadCached();
  await AchievementService.instance.refreshFromServer();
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
    unawaited(FeedbackInboxService.instance.refresh());
  }
}

class TravelMapApp extends StatelessWidget {
  const TravelMapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '自游记',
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
        colorScheme: const ColorScheme.light(
          primary: AppTheme.primary,
          onPrimary: Colors.white,
          secondary: AppTheme.primary,
          onSecondary: Colors.white,
          surface: Colors.white,
          onSurface: AppTheme.title,
          error: AppTheme.destructive,
          onError: Colors.white,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.accent,
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFBDBDBD),
            disabledForegroundColor: Colors.white,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.accent,
            foregroundColor: Colors.white,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.accent,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.accent,
            side: const BorderSide(color: AppTheme.accent),
          ),
        ),
        dialogTheme: AppDialogs.dialogTheme(),
        bottomSheetTheme: AppDialogs.bottomSheetTheme(),
      ),
      home: const _AppLaunchGate(),
    );
  }
}

class _AppLaunchGate extends StatefulWidget {
  const _AppLaunchGate();

  @override
  State<_AppLaunchGate> createState() => _AppLaunchGateState();
}

class _AppLaunchGateState extends State<_AppLaunchGate> {
  bool _privacyReady = false;
  bool _welcomeReady = false;
  bool _checkingWelcome = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    final bool ok = await ensurePrivacyConsent(context);
    if (!ok || !mounted) {
      return;
    }
    final bool seenWelcome = await WelcomePrefs.hasSeen();
    if (!mounted) {
      return;
    }
    setState(() {
      _privacyReady = true;
      _welcomeReady = seenWelcome;
      _checkingWelcome = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_privacyReady || _checkingWelcome) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!_welcomeReady) {
      return WelcomePage(
        onFinished: () {
          if (mounted) {
            setState(() => _welcomeReady = true);
          }
        },
      );
    }
    // 隐私 / 欢迎完成后再创建首页，避免启动瞬间解析大资源或初始化 WebView。
    return const HomeMapPage();
  }
}
