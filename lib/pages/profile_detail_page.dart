import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/profile_avatar.dart';

/// 个人信息详情：修改头像、昵称、密码。
class ProfileDetailPage extends StatefulWidget {
  const ProfileDetailPage({super.key});

  @override
  State<ProfileDetailPage> createState() => _ProfileDetailPageState();
}

class _ProfileDetailPageState extends State<ProfileDetailPage> {
  static const Color _brown = Color(0xFF8B6914);
  static const Color _title = Color(0xFF1A1C1E);
  static const Color _sub = Color(0xFF6C737A);

  final AuthService _auth = AuthService.instance;
  late final TextEditingController _nicknameCtrl;
  final TextEditingController _oldPasswordCtrl = TextEditingController();
  final TextEditingController _newPasswordCtrl = TextEditingController();
  final TextEditingController _confirmPasswordCtrl = TextEditingController();

  String? _avatarKey;
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _savingProfile = false;
  bool _savingPassword = false;
  bool _passwordExpanded = false;

  @override
  void initState() {
    super.initState();
    final user = _auth.user!;
    _nicknameCtrl = TextEditingController(text: user.displayName);
    _avatarKey = avatarKeyFromUrl(user.avatarUrl) ?? AvatarPresets.defaultKey;
    _auth.addListener(_syncFromAuth);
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
    final user = _auth.user;
    if (user == null || !mounted) {
      return;
    }
    _nicknameCtrl.text = user.displayName;
    _avatarKey = avatarKeyFromUrl(user.avatarUrl) ?? _avatarKey;
    setState(() {});
  }

  Future<void> _pickAvatar() async {
    final String? key = await showAvatarPickerSheet(
      context,
      currentKey: _avatarKey,
    );
    if (key != null) {
      setState(() => _avatarKey = key);
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _savingProfile = true);
    try {
      await _auth.updateProfile(
        displayName: _nicknameCtrl.text,
        avatarKey: _avatarKey,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('资料已保存')),
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_auth.user!.hasPassword ? '密码已更新' : '密码已设置'),
          ),
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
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
      backgroundColor: const Color(0xFFF2F3F5),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _title,
        title: const Text('个人信息'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE8EAED)),
            ),
            child: Column(
              children: <Widget>[
                InkWell(
                  onTap: _pickAvatar,
                  customBorder: const CircleBorder(),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4, bottom: 4),
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.bottomRight,
                      children: <Widget>[
                        ProfileAvatar(
                          avatarUrl: _avatarKey == null ? null : 'preset:$_avatarKey',
                          displayName: _nicknameCtrl.text,
                          radius: 40,
                        ),
                        Material(
                          color: _brown,
                          shape: const CircleBorder(),
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(Icons.edit, size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '点击头像更换',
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
          _SectionCard(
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
                    backgroundColor: _brown,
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
          _SectionCard(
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
                            backgroundColor: _brown,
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8EAED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1A1C1E),
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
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
