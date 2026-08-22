import 'package:flutter/material.dart';

/// 全局主题色：正文/图标用 primary，主按钮用 accent。
abstract final class AppTheme {
  static const Color primary = Color(0xFF111111);
  static const Color navy = Color(0xFF000000);
  static const Color accent = Color(0xFFE7C15A);
  static const Color title = Color(0xFF111111);
  static const Color subtitle = Color(0xFF6C737A);
  static const Color muted = Color(0xFF8A94A0);
  static const Color border = Color(0xFFE8EAED);
  static const Color surfaceMuted = Color(0xFFF5F7FA);
  static const Color primarySoft = Color(0xFFF2F2F2);
  static const Color primarySoftBorder = Color(0xFFE0E0E0);
  static const Color destructive = Color(0xFFBA1A1A);
  static const double dialogRadius = 18;
  static const double sheetRadius = 20;

  /// 卡片默认 / 悬浮阴影（个人信息等设置页）。
  static const List<BoxShadow> cardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x12000000),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
  ];
  static const List<BoxShadow> cardShadowHover = <BoxShadow>[
    BoxShadow(
      color: Color(0x18000000),
      blurRadius: 22,
      offset: Offset(0, 8),
    ),
    BoxShadow(
      color: Color(0x08000000),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];
}

/// 统一对话框与底部弹层。
abstract final class AppDialogs {
  static ButtonStyle get cancelButtonStyle => _secondaryButtonStyle;
  static ButtonStyle get primaryButtonStyle => _primaryButtonStyle;

  static ButtonStyle get _primaryButtonStyle => FilledButton.styleFrom(
        backgroundColor: AppTheme.accent,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFFBDBDBD),
        disabledForegroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      );

  static ButtonStyle get _secondaryButtonStyle => TextButton.styleFrom(
        foregroundColor: AppTheme.subtitle,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      );

  static ButtonStyle _destructiveButtonStyle() => FilledButton.styleFrom(
        backgroundColor: AppTheme.destructive,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      );

  static DialogThemeData dialogTheme() {
    return DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.dialogRadius),
      ),
      titleTextStyle: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppTheme.title,
      ),
      contentTextStyle: TextStyle(
        fontSize: 15,
        height: 1.55,
        color: Colors.grey.shade800,
      ),
    );
  }

  static BottomSheetThemeData bottomSheetTheme() => const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppTheme.sheetRadius),
          ),
        ),
      );

  /// 确认对话框；确认返回 `true`。
  static Future<bool?> confirm(
    BuildContext context, {
    required String title,
    String? message,
    Widget? content,
    String cancelLabel = '取消',
    String confirmLabel = '确定',
    bool destructive = false,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.dialogRadius),
          ),
          title: Text(title),
          content: content ??
              (message != null
                  ? Text(message)
                  : null),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: _secondaryButtonStyle,
              child: Text(cancelLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: destructive
                  ? _destructiveButtonStyle()
                  : _primaryButtonStyle,
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );
  }

  /// 单按钮提示框。
  static Future<void> alert(
    BuildContext context, {
    required String title,
    required String message,
    String actionLabel = '知道了',
  }) {
    return showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.dialogRadius),
          ),
          title: Text(title),
          content: SingleChildScrollView(
            child: Text(message),
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              style: _primaryButtonStyle,
              child: Text(actionLabel),
            ),
          ],
        );
      },
    );
  }

  /// 居中信息提示（盖过底部弹层，避免被遮挡）。
  ///
  /// 短文案默认约 1.6s 后自动关闭；也可点遮罩或按钮关闭。
  static Future<void> tip(
    BuildContext context,
    String message, {
    Duration duration = const Duration(milliseconds: 1600),
    bool autoDismiss = true,
  }) {
    return showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'dismiss',
      barrierColor: Colors.black.withValues(alpha: 0.28),
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (
        BuildContext ctx,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
      ) {
        return _AppTipDialog(
          message: message,
          duration: duration,
          autoDismiss: autoDismiss,
        );
      },
      transitionBuilder: (
        BuildContext ctx,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        Widget child,
      ) {
        final Animation<double> curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  /// 居中提示，带一个操作按钮（替代带 Action 的 SnackBar）。
  static Future<void> tipWithAction(
    BuildContext context, {
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
    String dismissLabel = '知道了',
  }) {
    return showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.dialogRadius),
          ),
          content: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(message),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              style: _secondaryButtonStyle,
              child: Text(dismissLabel),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                onAction();
              },
              style: _primaryButtonStyle,
              child: Text(actionLabel),
            ),
          ],
        );
      },
    );
  }

  /// 带标题栏的自定义内容对话框。
  static Future<T?> dialog<T>(
    BuildContext context, {
    required String title,
    required Widget content,
    List<Widget>? actions,
  }) {
    return showDialog<T>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.dialogRadius),
          ),
          title: Text(title),
          content: content,
          actions: actions,
        );
      },
    );
  }

  /// 标准底部弹层（拖动手柄 + 标题 + 内容）。
  static Future<T?> sheet<T>(
    BuildContext context, {
    required String title,
    IconData? icon,
    Color? iconColor,
    Color? iconBg,
    String? subtitle,
    required Widget child,
    Widget? footer,
    bool isScrollControlled = true,
    EdgeInsets? padding,
    /// 为 true 时贴合左右与底部，无外圈缝隙。
    bool edgeToEdge = false,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final EdgeInsets insets = padding ??
            EdgeInsets.fromLTRB(
              20,
              12,
              20,
              (edgeToEdge ? 12 : 20) + MediaQuery.viewInsetsOf(ctx).bottom,
            );
        return Container(
          margin: edgeToEdge
              ? EdgeInsets.zero
              : const EdgeInsets.fromLTRB(12, 0, 12, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: edgeToEdge
                ? const BorderRadius.vertical(
                    top: Radius.circular(AppTheme.sheetRadius),
                  )
                : BorderRadius.circular(AppTheme.sheetRadius),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x1A2D3436),
                blurRadius: 24,
                offset: Offset(0, -4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: insets,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD0D4DA),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (icon != null) ...<Widget>[
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: iconBg ?? AppTheme.primary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            icon,
                            color: iconColor ?? AppTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.title,
                              ),
                            ),
                            if (subtitle != null) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                subtitle,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.subtitle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(ctx).height * 0.55,
                      ),
                      child: child,
                    ),
                  ),
                  if (footer != null) ...<Widget>[
                    const SizedBox(height: 16),
                    footer,
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// 底部操作条（如地图城市快捷操作）。
  static Future<T?> actionBar<T>(
    BuildContext context, {
    required String title,
    required List<Widget> actions,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppTheme.sheetRadius),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x1A2D3436),
                blurRadius: 24,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.title,
                      ),
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AppTipDialog extends StatefulWidget {
  const _AppTipDialog({
    required this.message,
    required this.duration,
    required this.autoDismiss,
  });

  final String message;
  final Duration duration;
  final bool autoDismiss;

  @override
  State<_AppTipDialog> createState() => _AppTipDialogState();
}

class _AppTipDialogState extends State<_AppTipDialog> {
  @override
  void initState() {
    super.initState();
    if (widget.autoDismiss) {
      Future<void>.delayed(widget.duration, () {
        if (mounted) {
          Navigator.of(context).maybePop();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 36),
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppTheme.dialogRadius),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  widget.message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.title,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    style: AppDialogs.primaryButtonStyle,
                    child: const Text('知道了'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
