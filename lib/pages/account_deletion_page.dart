import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/app_dialogs.dart';
import 'login_page.dart';

/// 账号注销：二次确认后调用 DELETE /v1/me。
class AccountDeletionPage extends StatefulWidget {
  const AccountDeletionPage({super.key});

  @override
  State<AccountDeletionPage> createState() => _AccountDeletionPageState();
}

class _AccountDeletionPageState extends State<AccountDeletionPage> {
  final TextEditingController _confirmController = TextEditingController();
  bool _acknowledged = false;
  bool _submitting = false;

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_acknowledged || _confirmController.text.trim() != '确认注销') {
      AppDialogs.alert(context, title: '请完成确认', message: '请勾选说明并输入「确认注销」');
      return;
    }
    setState(() => _submitting = true);
    try {
      await AuthService.instance.deleteAccount();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginPage()),
        (_) => false,
      );
      await AppDialogs.alert(
        context,
        title: '注销申请已提交',
        message: '账号已进入 15 天冷静期。期间重新登录可取消注销。',
      );
    } on AuthException catch (e) {
      if (mounted) {
        await AppDialogs.alert(context, title: '操作失败', message: e.message);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('注销账号')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          const Text(
            '注销后将删除以下数据：',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          const Text('· 个人资料与登录凭证\n· 全部旅行记录与照片\n· 订阅与试用状态'),
          const SizedBox(height: 24),
          CheckboxListTile(
            value: _acknowledged,
            onChanged: (bool? v) => setState(() => _acknowledged = v ?? false),
            title: const Text('我已了解数据将被永久删除，且 15 天冷静期内可登录撤销'),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _confirmController,
            decoration: const InputDecoration(
              labelText: '请输入「确认注销」',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(_submitting ? '提交中…' : '确认注销账号'),
          ),
        ],
      ),
    );
  }
}
