import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:webview_flutter/webview_flutter.dart';

import '../config/api_config.dart';
import 'app_dialogs.dart';

class _CaptchaRemoteConfig {
  const _CaptchaRemoteConfig({
    required this.provider,
    this.prefix,
    this.sceneId,
    this.region,
  });

  final String provider;
  final String? prefix;
  final String? sceneId;
  final String? region;

  bool get useAliyun =>
      provider == 'aliyun' &&
      (prefix?.isNotEmpty ?? false) &&
      (sceneId?.isNotEmpty ?? false);

  static Future<_CaptchaRemoteConfig> fetch() async {
    try {
      final http.Response res = await http
          .get(ApiConfig.uri('/v1/auth/captcha/config'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final Map<String, dynamic> json =
            jsonDecode(res.body) as Map<String, dynamic>;
        return _CaptchaRemoteConfig(
          provider: (json['provider'] as String?) ?? 'demo',
          prefix: json['prefix'] as String?,
          sceneId: json['sceneId'] as String?,
          region: json['region'] as String?,
        );
      }
    } catch (_) {
      // 回退演示滑块（仅本地旁路可用）
    }
    return const _CaptchaRemoteConfig(provider: 'demo');
  }
}

/// 人机验证门控：生产走阿里云验证码 2.0（WebView）；本地 demo 用滑块旁路。
class CaptchaGate {
  CaptchaGate._();

  static Future<String?> verify(BuildContext context) async {
    final _CaptchaRemoteConfig cfg = await _CaptchaRemoteConfig.fetch();
    if (!context.mounted) {
      return null;
    }

    final bool mobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);
    if (cfg.useAliyun && mobile) {
      return AppDialogs.sheet<String>(
        context,
        title: '安全验证',
        subtitle: '完成验证后继续发送短信',
        icon: Icons.verified_user_outlined,
        child: _AliyunCaptchaSheet(config: cfg),
      );
    }

    return AppDialogs.sheet<String>(
      context,
      title: '安全验证',
      subtitle: cfg.useAliyun
          ? '当前平台暂不支持阿里云组件，请使用手机 App'
          : '拖动滑块完成验证，防止恶意刷短信',
      icon: Icons.verified_user_outlined,
      child: cfg.useAliyun
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                '请在 Android / iOS 上完成安全验证后再获取验证码。',
                textAlign: TextAlign.center,
              ),
            )
          : const _SliderCaptchaSheet(),
    );
  }
}

class _AliyunCaptchaSheet extends StatefulWidget {
  const _AliyunCaptchaSheet({required this.config});

  final _CaptchaRemoteConfig config;

  @override
  State<_AliyunCaptchaSheet> createState() => _AliyunCaptchaSheetState();
}

class _AliyunCaptchaSheetState extends State<_AliyunCaptchaSheet> {
  WebViewController? _controller;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      String html =
          await rootBundle.loadString('assets/captcha/aliyun_captcha.html');
      html = html
          .replaceAll('__PREFIX__', widget.config.prefix ?? '')
          .replaceAll('__SCENE_ID__', widget.config.sceneId ?? '')
          .replaceAll('__REGION__', widget.config.region ?? 'cn');

      final WebViewController controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..addJavaScriptChannel(
          'AliyunCaptchaBridge',
          onMessageReceived: (JavaScriptMessage message) {
            if (!mounted) {
              return;
            }
            final String token = message.message.trim();
            if (token.isNotEmpty) {
              Navigator.pop(context, token);
            }
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              if (mounted) {
                setState(() => _loading = false);
              }
            },
            onWebResourceError: (WebResourceError err) {
              if (mounted) {
                setState(() {
                  _loading = false;
                  _error = '验证码加载失败，请检查网络后重试';
                });
              }
            },
          ),
        )
        ..loadHtmlString(html, baseUrl: 'https://www.aliyundun.com/');

      if (mounted) {
        setState(() => _controller = controller);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '无法打开安全验证：$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(_error!, textAlign: TextAlign.center),
      );
    }
    if (_controller == null) {
      return const SizedBox(
        height: 180,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return SizedBox(
      height: 280,
      child: Stack(
        children: <Widget>[
          WebViewWidget(controller: _controller!),
          if (_loading)
            const ColoredBox(
              color: Colors.white,
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

class _SliderCaptchaSheet extends StatefulWidget {
  const _SliderCaptchaSheet();

  @override
  State<_SliderCaptchaSheet> createState() => _SliderCaptchaSheetState();
}

class _SliderCaptchaSheetState extends State<_SliderCaptchaSheet> {
  double _progress = 0;
  bool _passed = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Stack(
          alignment: Alignment.centerLeft,
          children: <Widget>[
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFF2F3F5),
                borderRadius: BorderRadius.circular(22),
              ),
            ),
            FractionallySizedBox(
              widthFactor: _progress.clamp(0.08, 1.0),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: _passed
                      ? const Color(0xFFE8F5E9)
                      : const Color(0xFFFFF8E8),
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: GestureDetector(
                onHorizontalDragUpdate: _passed
                    ? null
                    : (DragUpdateDetails d) {
                        setState(() {
                          _progress += d.delta.dx / 280;
                          if (_progress >= 1) {
                            _progress = 1;
                            _passed = true;
                          }
                        });
                      },
                onHorizontalDragEnd: (_) {
                  if (!_passed) {
                    setState(() => _progress = 0);
                  } else {
                    Navigator.pop(context, 'dev-captcha-ok');
                  }
                },
                child: Container(
                  width: 52,
                  height: 36,
                  decoration: BoxDecoration(
                    color:
                        _passed ? const Color(0xFF2E7D32) : AppTheme.primary,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    _passed ? Icons.check : Icons.chevron_right,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Center(
              child: Text(
                _passed ? '验证通过' : '向右拖动滑块',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '本地演示滑块；生产环境将使用阿里云人机验证',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
        ),
      ],
    );
  }
}
