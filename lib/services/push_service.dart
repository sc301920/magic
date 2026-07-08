import 'package:flutter/foundation.dart';

/// 推送通知占位：dev 本地注册 token，生产可替换为个推/极光/FCM。
class PushService {
  PushService._();

  static final PushService instance = PushService._();

  String? _deviceToken;

  String? get deviceToken => _deviceToken;

  Future<void> initialize() async {
    _deviceToken = 'dev-local-${DateTime.now().millisecondsSinceEpoch}';
    if (kDebugMode) {
      debugPrint('[push] registered token: $_deviceToken');
    }
    // TODO: 上报 token 至 POST /v1/me/push-token
  }

  /// 回忆提醒（长期未记录）
  Future<void> scheduleMemoryReminderDemo() async {
    if (kDebugMode) {
      debugPrint('[push] demo memory reminder scheduled');
    }
  }
}
