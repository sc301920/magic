import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/auth_service.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/profile_avatar.dart';

/// 个人信息详情：修改头像、昵称、密码。
class ProfileDetailPage extends StatefulWidget {
  const ProfileDetailPage({super.key});

  @override
  State<ProfileDetailPage> createState() => _ProfileDetailPageState();
}

class _ProfileDetailPageState extends State<ProfileDetailPage> {
  static const Color _title = AppTheme.title;
  static const Color _sub = AppTheme.subtitle;

  final AuthService _auth = AuthService.instance;
  final ImagePicker _imagePicker = ImagePicker();
  late final TextEditingController _nicknameCtrl;
  final TextEditingController _oldPasswordCtrl = TextEditingController();
  final TextEditingController _newPasswordCtrl = TextEditingController();
  final TextEditingController _confirmPasswordCtrl = TextEditingController();

  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _savingProfile = false;
  bool _savingPassword = false;
  bool _uploadingAvatar = false;
  bool _passwordExpanded = false;

  @override
  void initState() {
    super.initState();
    final user = _auth.user!;
    _nicknameCtrl = TextEditingController(text: user.displayName);
    _auth.addListener(_syncFromAuth);
    _auth.ensureAvatarBytesLoaded();
  }

  @override
  void dispose() {
    _auth.removeListener(_syncFromAuth);
    _nicknameCtrl.dispose();
    _oldPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _syncFromAuth() {
    if (_auth.user == null || !mounted) {
      return;
    }
    setState(() {});
  }

  Future<void> _pickAvatar() async {
    if (_uploadingAvatar) {
      return;
    }
    final XFile? file = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 88,
    );
    if (file == null || !mounted) {
      return;
    }
    setState(() => _uploadingAvatar = true);
    try {
      final List<int> bytes = await file.readAsBytes();
      final String name = file.name.trim().isEmpty ? 'avatar.jpg' : file.name;
      final String mime = file.mimeType ?? _guessMime(name);
      await _auth.uploadAvatar(
        bytes: bytes,
        filename: name,
        mimeType: mime,
      );
      if (mounted) {
        AppDialogs.tip(context, '头像已更新');
      }
    } on AuthException catch (e) {
      if (mounted) {
        AppDialogs.tip(context, e.message);
      }
    } catch (e) {
      if (mounted) {
        AppDialogs.tip(context, '头像上传失败：$e');
      }
    } finally {
      if (mounted) {
        setState(() => _uploadingAvatar = false);
      }
    }
  }

  String _guessMime(String filename) {
    final String lower = filename.toLowerCase();
    if (lower.endsWith('.png')) {
      return 'image/png';
    }
    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  Future<void> _saveProfile() async {
    setState(() => _savingProfile = true);
    try {
      await _auth.updateProfile(
        displayName: _nicknameCtrl.text,
      );
      if (mounted) {
        AppDialogs.tip(context, '昵称已保存');
      }
    } on AuthException catch (e) {
      if (mounted) {
        AppDialogs.tip(context, e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _savingProfile = false);
      }
    }
  }

  Future<void> _savePassword() async {
    setState(() => _savingPassword = true);
    try {
      if (_auth.user!.hasPassword) {
        await _auth.changePassword(
          oldPassword: _oldPasswordCtrl.text,
          newPassword: _newPasswordCtrl.text,
          confirmPassword: _confirmPasswordCtrl.text,
        );
      } else {
        await _auth.setPassword(
          newPassword: _newPasswordCtrl.text,
          confirmPassword: _confirmPasswordCtrl.text,
        );
      }
      if (mounted) {
        _oldPasswordCtrl.clear();
        _newPasswordCtrl.clear();
        _confirmPasswordCtrl.clear();
        setState(() => _passwordExpanded = false);
        AppDialogs.tip(
          context,
          _auth.user!.hasPassword
              ? '密码已更新，其他设备已退出登录'
              : '密码已设置',
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        AppDialogs.tip(context, e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _savingPassword = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.user!;
    final String strength =
        AuthService.passwordStrengthLabel(_newPasswordCtrl.text);
    final bool passwordsMatch = _newPasswordCtrl.text.isNotEmpty &&
        _newPasswordCtrl.text == _confirmPasswordCtrl.text;

    return Scaffold(
      backgroundColor: AppTheme.surfaceMuted,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _title,
        title: const Text('个人信息'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          _ProfileSectionCard(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: <Widget>[
                InkWell(
                  onTap: _uploadingAvatar ? null : _pickAvatar,
                  customBorder: const CircleBorder(),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4, bottom: 4),
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.bottomRight,
                      children: <Widget>[
                        ProfileAvatar(
                          avatarUrl: user.avatarUrl,
                          displayName: _nicknameCtrl.text,
                          radius: 40,
                          imageBytes: _auth.avatarBytes,
                        ),
                        Material(
                          color: AppTheme.primary,
                          shape: const CircleBorder(),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: _uploadingAvatar
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.edit,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _uploadingAvatar ? '正在上传头像…' : '点击头像从相册更换',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 8),
                Text(
                  user.maskedPhone,
                  style: const TextStyle(fontSize: 14, color: _sub),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _ProfileSectionCard(
            title: '昵称',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextField(
                  controller: _nicknameCtrl,
                  maxLength: 20,
                  decoration: InputDecoration(
                    hintText: '请输入昵称',
                    filled: true,
                    fillColor: const Color(0xFFF8F9FA),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _savingProfile ? null : _saveProfile,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(_savingProfile ? '保存中…' : '保存昵称'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _ProfileSectionCard(
            title: user.hasPassword ? '登录密码' : '设置密码（可选）',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  user.hasPassword
                      ? '修改密码后，其他设备将自动退出登录'
                      : '设置后可使用密码 Tab 登录；也可继续使用验证码',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.4),
                ),
                const SizedBox(height: 12),
                if (!_passwordExpanded)
                  OutlinedButton(
                    onPressed: () => setState(() => _passwordExpanded = true),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _title,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(user.hasPassword ? '修改密码' : '设置密码'),
                  )
                else ...<Widget>[
                  if (user.hasPassword)
                    _PasswordField(
                      controller: _oldPasswordCtrl,
                      label: '当前密码',
                      obscure: _obscureOld,
                      onToggle: () => setState(() => _obscureOld = !_obscureOld),
                    ),
                  if (user.hasPassword) const SizedBox(height: 12),
                  _PasswordField(
                    controller: _newPasswordCtrl,
                    label: '新密码',
                    obscure: _obscureNew,
                    onToggle: () => setState(() => _obscureNew = !_obscureNew),
                    onChanged: (_) => setState(() {}),
                  ),
                  if (strength.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: strength == '强' ? 1 : (strength == '中' ? 0.66 : 0.33),
                      backgroundColor: Colors.grey.shade200,
                      color: strength == '强'
                          ? Colors.green
                          : (strength == '中' ? Colors.orange : Colors.red),
                    ),
                    Text(
                      '密码强度：$strength · 至少 8 位，含字母和数字',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _PasswordField(
                    controller: _confirmPasswordCtrl,
                    label: '确认新密码',
                    obscure: _obscureConfirm,
                    onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                    onChanged: (_) => setState(() {}),
                    trailing: Icon(
                      passwordsMatch ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: passwordsMatch ? Colors.green : Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _savingPassword
                              ? null
                              : () => setState(() => _passwordExpanded = false),
                          child: const Text('取消'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: _savingPassword ? null : _savePassword,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.accent,
                            foregroundColor: Colors.white,
                          ),
                          child: Text(_savingPassword ? '保存中…' : '确认'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileSectionCard extends StatefulWidget {
  const _ProfileSectionCard({
    this.title,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final String? title;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  State<_ProfileSectionCard> createState() => _ProfileSectionCardState();
}

class _ProfileSectionCardState extends State<_ProfileSectionCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? const Color(0xFFDCE1E6)
                : AppTheme.border,
          ),
          boxShadow: _hovered ? AppTheme.cardShadowHover : AppTheme.cardShadow,
        ),
        child: widget.title == null
            ? widget.child
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    widget.title!,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A1C1E),
                    ),
                  ),
                  const SizedBox(height: 14),
                  widget.child,
                ],
              ),
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.controller,
    required this.label,
    required this.obscure,
    required this.onToggle,
    this.onChanged,
    this.trailing,
  });

  final TextEditingController controller;
  final String label;
  final bool obscure;
  final VoidCallback onToggle;
  final ValueChanged<String>? onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: const Color(0xFFF8F9FA),
        suffixIcon: trailing ??
            IconButton(
              icon: Icon(obscure ? Icons.visibility_off : Icons.visibility),
              onPressed: onToggle,
            ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
