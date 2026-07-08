import 'package:flutter/material.dart';

/// Android 运行时权限申请前的用途说明。
Future<bool> showPermissionRationale(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('继续'),
        ),
      ],
    ),
  );
  return ok ?? false;
}
