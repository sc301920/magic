/// 当前登录用户（演示 / 后续对接 API）。
class AuthUser {
  const AuthUser({
    required this.id,
    required this.phoneE164,
    required this.displayName,
    this.avatarUrl,
    this.hasPassword = false,
    this.registrationCompleted = false,
  });

  final String id;
  final String phoneE164;
  final String displayName;
  final String? avatarUrl;
  final bool hasPassword;
  final bool registrationCompleted;

  String get maskedPhone {
    if (phoneE164.length < 8) {
      return phoneE164;
    }
    final String digits = phoneE164.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7) {
      return phoneE164;
    }
    return '+${digits.substring(0, 2)} ${digits.substring(2, 5)} ****${digits.substring(digits.length - 4)}';
  }

  String get shortMaskedPhone {
    final String digits = phoneE164.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7) {
      return phoneE164;
    }
    final String local =
        digits.startsWith('86') ? digits.substring(2) : digits;
    if (local.length < 7) {
      return phoneE164;
    }
    return '+86 ${local.substring(0, 3)} ****${local.substring(local.length - 4)}';
  }

  AuthUser copyWith({
    String? displayName,
    String? avatarUrl,
    bool? hasPassword,
    bool? registrationCompleted,
  }) {
    return AuthUser(
      id: id,
      phoneE164: phoneE164,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      hasPassword: hasPassword ?? this.hasPassword,
      registrationCompleted: registrationCompleted ?? this.registrationCompleted,
    );
  }
}

enum LoginMode {
  otp,
  password,
}

enum OtpPurpose {
  login,
  resetPassword,
}
