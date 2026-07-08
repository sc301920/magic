import 'package:flutter/material.dart';

/// 全局弹窗 / 底栏主题色（地图蓝 + 暖色点缀）。
abstract final class AppTheme {
  static const Color primary = Color(0xFF21638D);
  static const Color accent = Color(0xFF8B6914);
  static const Color title = Color(0xFF1A1C1E);
  static const Color subtitle = Color(0xFF6C737A);
  static const Color border = Color(0xFFE8EAED);
  static const Color surfaceMuted = Color(0xFFF2F3F5);
  static const Color destructive = Color(0xFFBA1A1A);
  static const double dialogRadius = 18;
  static const double sheetRadius = 20;
}

/// 统一对话框与底部弹层。
abstract final class AppDialogs {
  static ButtonStyle get cancelButtonStyle => _secondaryButtonStyle;
  static ButtonStyle get primaryButtonStyle => _primaryButtonStyle;

  static ButtonStyle get _primaryButtonStyle => FilledButton.styleFrom(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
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

  static DialogTheme dialogTheme() => DialogTheme(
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
              20 + MediaQuery.viewInsetsOf(ctx).bottom,
            );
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
