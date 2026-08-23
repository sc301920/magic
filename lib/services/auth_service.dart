import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../models/auth_user.dart';
import 'api_client.dart';
import 'location_service.dart';
import 'subscription_service.dart';
import 'token_storage.dart';

/// 登录态与认证（对接 Spring Boot `/v1/auth/*`）。
class AuthService extends ChangeNotifier {
  AuthService._();

  static final AuthService instance = AuthService._();

  final ApiClient _api = ApiClient.instance;

  AuthUser? _user;
  String? _accessToken;
  String? _refreshToken;
  String? _pendingPhoneE164;
  String? _pendingPhoneLocal;
  String? _pendingOtpPurpose;
  String? _passwordResetToken;
  bool lastLoginDeletionCancelled = false;
  bool _sessionReady = false;
  Uint8List? _avatarBytes;
  String? _avatarBytesKey;

  AuthUser? get user => _user;
  String? get accessToken => _accessToken;
  /// 已下载的自定义头像字节（有自定义头像时用于展示）。
  Uint8List? get avatarBytes => _avatarBytes;
  bool get isLoggedIn => _user != null && _accessToken != null;
  /// 本地会话恢复是否已结束（含无 Token / 恢复失败）。
  /// 已登录也视为 ready，避免热重载后 `_sessionReady` 被重置卡住。
  bool get sessionReady => _sessionReady || isLoggedIn;
  String? get pendingPhoneE164 => _pendingPhoneE164;
  String get apiBaseUrl => ApiConfig.baseUrl;

  /// 演示用发送审计（生产由服务端 `sms_send_logs` 持久化）。
  final List<SmsSendLogEntry> smsSendLogs = <SmsSendLogEntry>[];

  static String toE164(String phone, {String countryCode = '+86'}) {
    final String digits = phone.replaceAll(RegExp(r'\D'), '');
    final String cc = countryCode.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith(cc)) {
      return '+$digits';
    }
    return '+$cc$digits';
  }

  static String toLocalPhone(String phone) {
    final String digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 13 && digits.startsWith('86')) {
      return digits.substring(2);
    }
    if (digits.length == 11) {
      return digits;
    }
    return digits;
  }

  static String generateDefaultNickname() {
    return '旅行者${DateTime.now().millisecondsSinceEpoch.toRadixString(16).substring(4).toUpperCase()}';
  }

  static String defaultNickname(String phoneE164) => generateDefaultNickname();

  static String formatPhoneDisplay(String phoneE164) {
    final String digits = phoneE164.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 13 && digits.startsWith('86')) {
      final String local = digits.substring(2);
      return '+86 ${local.substring(0, 3)} ${local.substring(3, 7)} ${local.substring(7)}';
    }
    return phoneE164;
  }

  static bool isValidPhone(String phone) {
    final String digits = phone.replaceAll(RegExp(r'\D'), '');
    return RegExp(r'^1\d{10}$').hasMatch(digits);
  }

  static bool isValidPassword(String password) {
    if (password.length < 8) {
      return false;
    }
    return RegExp(r'[A-Za-z]').hasMatch(password) &&
        RegExp(r'\d').hasMatch(password);
  }

  static String passwordStrengthLabel(String password) {
    if (password.isEmpty) {
      return '';
    }
    if (!isValidPassword(password)) {
      return '弱';
    }
    final bool hasUpper = RegExp(r'[A-Z]').hasMatch(password);
    final bool hasLower = RegExp(r'[a-z]').hasMatch(password);
    final bool hasSymbol = RegExp(r'[^A-Za-z0-9]').hasMatch(password);
    int score = 1;
    if (password.length >= 12) {
      score++;
    }
    if (hasUpper && hasLower) {
      score++;
    }
    if (hasSymbol) {
      score++;
    }
    if (score >= 3) {
      return '强';
    }
    if (score == 2) {
      return '中';
    }
    return '弱';
  }

  static const int otpTtlSeconds = 300;
  static const int cooldownSeconds = 60;
  static const int dailySendLimit = 10;

  /// 启动时恢复登录态（读取本地 Token 并拉取 `/v1/me`）。
  Future<void> restoreSession() async {
    try {
      final StoredSession? stored = await TokenStorage.load();
      if (stored == null) {
        return;
      }
      _accessToken = stored.accessToken;
      _refreshToken = stored.refreshToken;
      _pendingPhoneE164 = stored.phoneE164;
      try {
        await _fetchMe();
      } catch (_) {
        try {
          await _refreshTokens();
          await _fetchMe();
        } catch (_) {
          await _clearSession(silent: true);
        }
      }
    } finally {
      _sessionReady = true;
      notifyListeners();
    }
  }

  Future<int> sendOtp(
    String phone, {
    String countryCode = '+86',
    OtpPurpose purpose = OtpPurpose.login,
    required String captchaToken,
  }) async {
    if (captchaToken.isEmpty) {
      throw AuthException('请先完成安全验证');
    }
    if (!isValidPhone(phone)) {
      throw AuthException('请输入正确的手机号');
    }

    final String e164 = toE164(phone, countryCode: countryCode);
    final String local = toLocalPhone(phone);

    try {
      final Map<String, dynamic> res = await _api.post(
        '/v1/auth/sms/send',
        body: <String, dynamic>{
          'phone': local,
          'countryCode': countryCode,
          'purpose': _apiPurpose(purpose),
          'captchaToken': captchaToken,
        },
      );

      _pendingPhoneE164 = e164;
      _pendingPhoneLocal = local;
      _pendingOtpPurpose = purpose.name;

      final int retryAfter = res['retryAfter'] as int? ?? cooldownSeconds;
      if (kDebugMode) {
        debugPrint('[auth] OTP sent to $e164, cooldown=${retryAfter}s');
      }
      return retryAfter;
    } on ApiException catch (e) {
      throw AuthException(
        e.message,
        retryAfterSeconds: e.retryAfterSeconds,
      );
    } catch (e) {
      throw AuthException(_networkMessage(e));
    }
  }

  Future<AuthVerifyResult> verifyOtp(String code) async {
    if (_pendingPhoneLocal == null || _pendingPhoneE164 == null) {
      throw AuthException('请先获取验证码');
    }
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      throw AuthException('请输入 6 位验证码');
    }

    try {
      if (_pendingOtpPurpose == OtpPurpose.resetPassword.name) {
        final Map<String, dynamic> res = await _api.post(
          '/v1/auth/password/reset/verify',
          body: _verifyBody(code),
        );
        _passwordResetToken = res['resetToken'] as String?;
        return AuthVerifyResult(
          success: true,
          isNewUser: false,
          resetToken: _passwordResetToken,
        );
      }

      final Map<String, dynamic> res = await _api.post(
        '/v1/auth/sms/verify',
        body: _verifyBody(code),
      );
      final bool isNew = res['isNewUser'] == true;
      await _applyAuthResponse(res, _pendingPhoneE164!);
      return AuthVerifyResult(success: true, isNewUser: isNew);
    } on ApiException catch (e) {
      throw AuthException(e.message);
    } catch (e) {
      throw AuthException(_networkMessage(e));
    }
  }

  Future<void> loginWithPassword(String phone, String password) async {
    if (!isValidPhone(phone)) {
      throw AuthException('请输入正确的手机号');
    }
    final String e164 = toE164(phone);
    final String local = toLocalPhone(phone);

    try {
      final Map<String, dynamic> res = await _api.post(
        '/v1/auth/password/login',
        body: <String, dynamic>{
          'phone': local,
          'countryCode': '+86',
          'password': password.trim(),
          'platform': _platform,
        },
      );
      await _applyAuthResponse(res, e164);
    } on ApiException catch (e) {
      throw AuthException(e.message, noPassword: e.noPassword);
    } catch (e) {
      throw AuthException(_networkMessage(e));
    }
  }

  Future<void> completeRegistration({
    required String displayName,
    String? password,
  }) async {
    if (_accessToken == null) {
      throw AuthException('请先完成手机验证');
    }
    if (displayName.trim().isEmpty) {
      throw AuthException('请输入昵称');
    }
    if (password != null && password.isNotEmpty && !isValidPassword(password)) {
      throw AuthException('密码至少 8 位，且包含字母和数字');
    }

    try {
      final Map<String, dynamic> body = <String, dynamic>{
        'displayName': displayName.trim(),
      };
      if (password != null && password.isNotEmpty) {
        body['password'] = password;
      }

      await _api.post(
        '/v1/auth/register/complete',
        body: body,
        accessToken: _accessToken,
      );

      if (_user == null) {
        // 极端情况：完善资料成功但本地用户被并发清掉，用 /me 恢复
        try {
          await _fetchMe();
        } catch (_) {
          throw AuthException('登录态已失效，请返回重新验证手机号');
        }
      }
      if (_user == null) {
        throw AuthException('登录态已失效，请返回重新验证手机号');
      }
      _user = _user!.copyWith(
        displayName: displayName.trim(),
        hasPassword: password != null && password.isNotEmpty
            ? true
            : _user!.hasPassword,
        registrationCompleted: true,
      );
      try {
        await _persistTokens();
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[auth] TokenStorage.save failed: $e');
        }
        throw AuthException(
          '资料已保存，但本地登录态写入失败。请完全退出应用后重新运行（不要仅用热重载），再登录。',
        );
      }
      notifyListeners();
      await _refreshLocationsQuietly();
    } on ApiException catch (e) {
      throw AuthException(e.message);
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(_networkMessage(e));
    }
  }

  Future<void> confirmPasswordReset(String newPassword) async {
    if (_passwordResetToken == null) {
      throw AuthException('请先完成手机验证');
    }
    if (!isValidPassword(newPassword)) {
      throw AuthException('密码至少 8 位，且包含字母和数字');
    }

    try {
      final Map<String, dynamic> res = await _api.post(
        '/v1/auth/password/reset/confirm',
        body: <String, dynamic>{
          'resetToken': _passwordResetToken,
          'newPassword': newPassword,
          'keepCurrentSession': true,
          'platform': _platform,
        },
      );
      final String phoneE164 =
          _pendingPhoneE164 ?? toE164(_pendingPhoneLocal ?? '');
      await _applyAuthResponse(res, phoneE164);
      _passwordResetToken = null;
      await SubscriptionService.instance.refreshFromServer();
    } on ApiException catch (e) {
      throw AuthException(e.message);
    } catch (e) {
      throw AuthException(_networkMessage(e));
    }
  }

  /// 是否有自定义上传头像（非默认插画 / 旧 preset）。
  bool get hasCustomAvatar {
    final String? url = _user?.avatarUrl;
    if (url == null || url.trim().isEmpty) {
      return false;
    }
    if (url.startsWith('preset:')) {
      return false;
    }
    return true;
  }

  /// 资料修改暂未提供 PATCH API，仅更新本地展示。
  Future<void> updateProfile({
    required String displayName,
    String? avatarKey,
  }) async {
    if (_user == null) {
      throw AuthException('请先登录');
    }
    final String name = displayName.trim();
    if (name.isEmpty) {
      throw AuthException('昵称不能为空');
    }
    if (name.length > 20) {
      throw AuthException('昵称最多 20 字');
    }
    try {
      final Map<String, dynamic> res = await withFreshToken(
        (String? token) => _api.patch(
          '/v1/me',
          accessToken: token,
          body: <String, dynamic>{'displayName': name},
        ),
      );
      _user = _userFromJson(
        res,
        phoneE164: _user!.phoneE164,
      );
      notifyListeners();
    } on ApiException catch (e) {
      // 后端暂不可用时仍更新本地，避免阻断编辑
      if (e.statusCode == 404 || e.statusCode == 405) {
        _user = _user!.copyWith(displayName: name);
        notifyListeners();
        return;
      }
      throw AuthException(e.message);
    }
  }

  /// 从相册上传头像并立即生效。
  Future<void> uploadAvatar({
    required List<int> bytes,
    required String filename,
    String? mimeType,
  }) async {
    if (_user == null) {
      throw AuthException('请先登录');
    }
    if (bytes.isEmpty) {
      throw AuthException('请选择图片');
    }
    try {
      final Map<String, dynamic> res = await withFreshToken(
        (String? token) => _api.postMultipart(
          '/v1/me/avatar',
          fieldName: 'file',
          filename: filename,
          bytes: bytes,
          mimeType: mimeType ?? 'image/jpeg',
          accessToken: token,
        ),
      );
      _user = _userFromJson(
        res,
        phoneE164: _user!.phoneE164,
      );
      _avatarBytes = Uint8List.fromList(bytes);
      _avatarBytesKey = _user?.avatarUrl;
      notifyListeners();
    } on ApiException catch (e) {
      throw AuthException(e.message);
    }
  }

  /// 拉取自定义头像到内存（失败则保留默认插画）。
  Future<void> ensureAvatarBytesLoaded() async {
    if (!hasCustomAvatar) {
      _avatarBytes = null;
      _avatarBytesKey = null;
      return;
    }
    final String key = _user!.avatarUrl!;
    if (_avatarBytes != null && _avatarBytesKey == key) {
      return;
    }
    try {
      final List<int> bytes = await withFreshToken(
        (String? token) => _api.getBytes(
          '/v1/files/avatars/me',
          accessToken: token,
        ),
      );
      _avatarBytes = Uint8List.fromList(bytes);
      _avatarBytesKey = key;
      notifyListeners();
    } catch (_) {
      // 拉取失败时显示默认头像
      _avatarBytes = null;
      _avatarBytesKey = null;
    }
  }

  Future<void> setPassword({
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (_user == null) {
      throw AuthException('请先登录');
    }
    if (newPassword != confirmPassword) {
      throw AuthException('两次输入的密码不一致');
    }
    if (!isValidPassword(newPassword)) {
      throw AuthException('密码至少 8 位，且包含字母和数字');
    }
    try {
      final Map<String, dynamic> res = await withFreshToken(
        (String? token) => _api.post(
          '/v1/auth/password/set',
          accessToken: token,
          body: <String, dynamic>{'newPassword': newPassword},
        ),
      );
      _user = _userFromJson(res, phoneE164: _user!.phoneE164);
      notifyListeners();
      await SubscriptionService.instance.refreshFromServer();
    } on ApiException catch (e) {
      throw AuthException(e.message);
    }
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (_user == null) {
      throw AuthException('请先登录');
    }
    if (newPassword != confirmPassword) {
      throw AuthException('两次输入的密码不一致');
    }
    if (!isValidPassword(newPassword)) {
      throw AuthException('密码至少 8 位，且包含字母和数字');
    }
    if (oldPassword == newPassword) {
      throw AuthException('新密码不能与当前密码相同');
    }
    try {
      final Map<String, dynamic> res = await withFreshToken(
        (String? token) => _api.post(
          '/v1/auth/password/change',
          accessToken: token,
          body: <String, dynamic>{
            'oldPassword': oldPassword,
            'newPassword': newPassword,
            if (_refreshToken != null) 'refreshToken': _refreshToken,
            'platform': _platform,
          },
        ),
      );
      await _applyAuthResponse(res, _user!.phoneE164);
      await SubscriptionService.instance.refreshFromServer();
    } on ApiException catch (e) {
      throw AuthException(e.message);
    }
  }

  Future<void> logout() async {
    if (_accessToken != null) {
      try {
        await _api.postEmpty(
          '/v1/auth/logout',
          body: <String, dynamic>{
            if (_refreshToken != null) 'refreshToken': _refreshToken,
          },
          accessToken: _accessToken,
        );
      } catch (_) {
        // 本地仍清除会话
      }
    }
    LocationService.instance.clearOnLogout();
    await _clearSession();
  }

  /// 申请注销账号（15 天冷静期，立即吊销 refresh token）。
  Future<void> deleteAccount() async {
    if (_accessToken == null) {
      throw AuthException('请先登录');
    }
    try {
      await _api.delete('/v1/me', accessToken: _accessToken);
    } on ApiException catch (e) {
      throw AuthException(e.message);
    }
    LocationService.instance.clearOnLogout();
    await _clearSession();
  }

  Map<String, dynamic> _verifyBody(String code) => <String, dynamic>{
        'phone': _pendingPhoneLocal,
        'countryCode': '+86',
        'code': code,
        'platform': _platform,
      };

  /// 401/403 时自动刷新 Token 并重试一次。
  Future<T> withFreshToken<T>(
    Future<T> Function(String? accessToken) action,
  ) async {
    try {
      return await action(_accessToken);
    } on ApiException catch (e) {
      if (!e.isAuthFailure || _refreshToken == null) {
        rethrow;
      }
    }

    try {
      await _refreshTokens();
    } catch (_) {
      LocationService.instance.clearOnLogout();
      await _clearSession();
      throw AuthException('登录已过期，请重新登录');
    }

    try {
      return await action(_accessToken);
    } on ApiException catch (e) {
      if (e.isAuthFailure) {
        LocationService.instance.clearOnLogout();
        await _clearSession();
        throw AuthException('登录已过期，请重新登录');
      }
      rethrow;
    }
  }

  Future<void> _fetchMe() async {
    final Map<String, dynamic> profile = await withFreshToken(
      (String? token) => _api.get('/v1/me', accessToken: token),
    );
    final String phoneE164 =
        _pendingPhoneE164 ?? _user?.phoneE164 ?? '+86';
    _user = _userFromJson(profile, phoneE164: phoneE164);
    notifyListeners();
    unawaited(ensureAvatarBytesLoaded());
    await _refreshLocationsQuietly();
    unawaited(SubscriptionService.instance.refreshFromServer());
  }

  Future<void> _refreshTokens() async {
    if (_refreshToken == null) {
      throw AuthException('会话已失效，请重新登录');
    }
    final Map<String, dynamic> res = await _api.post(
      '/v1/auth/token/refresh',
      body: <String, dynamic>{'refreshToken': _refreshToken},
    );
    _accessToken = res['accessToken'] as String?;
    _refreshToken = res['refreshToken'] as String? ?? _refreshToken;
    await _persistTokens();
  }

  Future<void> _applyAuthResponse(
    Map<String, dynamic> json,
    String phoneE164,
  ) async {
    _accessToken = json['accessToken']?.toString();
    _refreshToken = json['refreshToken']?.toString();
    lastLoginDeletionCancelled = json['accountDeletionCancelled'] == true;
    final dynamic rawUser = json['user'];
    if (rawUser is Map) {
      _user = _userFromJson(
        Map<String, dynamic>.from(rawUser as Map),
        phoneE164: phoneE164,
      );
    }
    _pendingPhoneE164 = phoneE164;
    await _persistTokens();
    notifyListeners();
    // 未完善资料时业务 API 会 403；此时拉地点会误触发清会话
    if (_user?.registrationCompleted == true) {
      _refreshLocationsQuietly();
      unawaited(SubscriptionService.instance.refreshFromServer());
    }
  }

  Future<void> _refreshLocationsQuietly() async {
    try {
      await LocationService.instance.refresh();
    } catch (_) {
      // 登录成功但地点拉取失败时不阻断主流程
    }
  }

  AuthUser _userFromJson(
    Map<String, dynamic> json, {
    required String phoneE164,
  }) {
    final String? id = json['id']?.toString();
    if (id == null || id.isEmpty) {
      throw AuthException('服务器返回的用户资料不完整');
    }
    return AuthUser(
      id: id,
      phoneE164: phoneE164,
      displayName: json['displayName']?.toString() ?? generateDefaultNickname(),
      avatarUrl: json['avatarUrl']?.toString(),
      hasPassword: json['hasPassword'] == true,
      registrationCompleted: json['registrationCompleted'] == true,
    );
  }

  Future<void> _persistTokens() async {
    if (_accessToken == null || _refreshToken == null) {
      return;
    }
    await TokenStorage.save(
      accessToken: _accessToken!,
      refreshToken: _refreshToken!,
      phoneE164: _pendingPhoneE164 ?? _user?.phoneE164,
    );
  }

  Future<void> _clearSession({bool silent = false}) async {
    _user = null;
    _accessToken = null;
    _refreshToken = null;
    _pendingPhoneE164 = null;
    _pendingPhoneLocal = null;
    _avatarBytes = null;
    _avatarBytesKey = null;
    _pendingOtpPurpose = null;
    _passwordResetToken = null;
    await TokenStorage.clear();
    SubscriptionService.instance.resetLocal();
    if (!silent) {
      notifyListeners();
    } else {
      notifyListeners();
    }
  }

  static String _apiPurpose(OtpPurpose purpose) {
    switch (purpose) {
      case OtpPurpose.resetPassword:
        return 'reset_password';
      case OtpPurpose.login:
        return 'login';
    }
  }

  static String get _platform {
    if (kIsWeb) {
      return 'web';
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.windows:
        return 'windows';
      case TargetPlatform.macOS:
        return 'macos';
      case TargetPlatform.linux:
        return 'linux';
      default:
        return 'web';
    }
  }

  static String _networkMessage(Object e) {
    final String msg = e.toString();
    if (msg.contains('Connection refused') ||
        msg.contains('Failed host lookup') ||
        msg.contains('SocketException')) {
      return '无法连接服务器（${ApiConfig.baseUrl}），请确认 API 已启动';
    }
    if (msg.contains('MissingPluginException')) {
      return '本地存储插件未加载。请完全退出应用后重新运行（执行 flutter pub get 后不要只热重载）';
    }
    if (kDebugMode) {
      return '请求处理失败：$msg';
    }
    return '网络异常，请稍后重试';
  }
}

class AuthVerifyResult {
  const AuthVerifyResult({
    required this.success,
    required this.isNewUser,
    this.resetToken,
  });

  final bool success;
  final bool isNewUser;
  final String? resetToken;
}

class AuthException implements Exception {
  AuthException(this.message, {this.noPassword = false, this.retryAfterSeconds});

  final String message;
  final bool noPassword;
  final int? retryAfterSeconds;

  @override
  String toString() => message;
}

class SmsSendLogEntry {
  const SmsSendLogEntry({
    required this.phoneE164,
    required this.purpose,
    required this.success,
    required this.captchaPassed,
    required this.sentAt,
    this.failureReason,
  });

  final String phoneE164;
  final String purpose;
  final bool success;
  final bool captchaPassed;
  final DateTime sentAt;
  final String? failureReason;
}
