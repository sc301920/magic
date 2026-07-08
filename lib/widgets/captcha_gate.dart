import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_dialogs.dart';

/// 人机验证门控（演示版滑块；生产对接阿里云验证码 2.0）。
class CaptchaGate {
  CaptchaGate._();

  /// 弹出验证；成功返回 captchaToken，取消返回 null。
  static Future<String?> verify(BuildContext context) {
    return AppDialogs.sheet<String>(
      context,
      title: '安全验证',
      subtitle: '拖动滑块完成验证，防止恶意刷短信',
      icon: Icons.verified_user_outlined,
      child: const _SliderCaptchaSheet(),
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
                        Navigator.pop(
                          context,
                          kDebugMode
                              ? 'dev-captcha-ok'
                              : 'captcha_demo_${DateTime.now().millisecondsSinceEpoch}',
                        );
                      }
                    },
                    child: Container(
                      width: 52,
                      height: 36,
                      decoration: BoxDecoration(
                        color: _passed
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFF8B6914),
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
              '生产环境将替换为阿里云人机验证组件',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ],
    );
  }
}
