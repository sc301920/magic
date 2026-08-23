import 'dart:async';

import 'package:flutter/foundation.dart';

import 'auth_service.dart';
import 'feedback_api.dart';

/// 客服回复未读数，供「我的」页 / 底部 Tab 红点提醒。
class FeedbackInboxService extends ChangeNotifier {
  FeedbackInboxService._() {
    AuthService.instance.addListener(_onAuthChanged);
    if (AuthService.instance.isLoggedIn) {
      _startPolling();
    }
  }

  static final FeedbackInboxService instance = FeedbackInboxService._();

  static const Duration pollInterval = Duration(seconds: 20);

  int _unreadCount = 0;
  int _refreshSeq = 0;
  Timer? _pollTimer;
  bool _pollingPaused = false;

  int get unreadCount => _unreadCount;
  bool get hasUnread => _unreadCount > 0;

  void _onAuthChanged() {
    if (!AuthService.instance.isLoggedIn) {
      _stopPolling();
      if (_unreadCount != 0) {
        _unreadCount = 0;
        notifyListeners();
      }
      return;
    }
    _startPolling();
    unawaited(refresh());
  }

  /// 本地立刻清掉角标（进入反馈页时调用），再异步与服务端对齐。
  void clearLocal() {
    if (_unreadCount == 0) {
      return;
    }
    _unreadCount = 0;
    notifyListeners();
  }

  Future<void> refresh() async {
    if (!AuthService.instance.isLoggedIn) {
      return;
    }
    final int seq = ++_refreshSeq;
    try {
      final int next = await FeedbackApi.instance.unreadCount();
      if (seq != _refreshSeq) {
        return;
      }
      if (_unreadCount != next) {
        _unreadCount = next;
        notifyListeners();
      }
    } catch (_) {
      // 忽略网络错误，保留上次角标
    }
  }

  /// 手动全部已读（不在进入列表时调用；红点仅在打开详情后清除）。
  Future<void> markAllReadAndRefresh() async {
    if (!AuthService.instance.isLoggedIn) {
      return;
    }
    clearLocal();
    try {
      await FeedbackApi.instance.markAllRead();
      if (_unreadCount != 0) {
        _unreadCount = 0;
        notifyListeners();
      }
    } catch (_) {
      await refresh();
      return;
    }
    await refresh();
  }

  /// App 回到前台时恢复轮询并立刻拉一次。
  void onAppResumed() {
    _pollingPaused = false;
    if (!AuthService.instance.isLoggedIn) {
      return;
    }
    _startPolling();
    unawaited(refresh());
  }

  /// App 进入后台时暂停轮询，省电。
  void onAppPaused() {
    _pollingPaused = true;
    _stopPolling();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    if (_pollingPaused || !AuthService.instance.isLoggedIn) {
      return;
    }
    _pollTimer = Timer.periodic(pollInterval, (_) {
      unawaited(refresh());
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }
}
