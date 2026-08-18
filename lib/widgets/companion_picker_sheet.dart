import 'package:flutter/material.dart';

import '../utils/companion_history_prefs.dart';
import 'app_dialogs.dart';

/// 添加同行人弹层：输入 + 快捷选择 + 最近同行。
abstract final class CompanionPickerSheet {
  static const Color primary = AppTheme.primary;
  static const Color accent = AppTheme.primary;
  static const Color label = Color(0xFF9AA3AD);
  static const Color chipBg = AppTheme.primarySoft;
  static const Color chipSelectedBg = Color(0xFFE5E7EB);
  static const Color border = Color(0xFFE6EAF0);

  static const List<String> quickPresets = <String>[
    '独自出行',
    '家人',
    '朋友',
    '同事',
  ];

  static Future<List<String>?> show(
    BuildContext context, {
    List<String> initial = const <String>[],
  }) {
    return showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return _CompanionPickerBody(initial: initial);
      },
    );
  }
}

List<String> _parseNames(String raw) {
  return raw
      .split(RegExp(r'[、,，;；\s]+'))
      .map((String s) => s.trim())
      .where((String s) => s.isNotEmpty)
      .toList();
}

class _CompanionPickerBody extends StatefulWidget {
  const _CompanionPickerBody({required this.initial});

  final List<String> initial;

  @override
  State<_CompanionPickerBody> createState() => _CompanionPickerBodyState();
}

class _CompanionPickerBodyState extends State<_CompanionPickerBody> {
  late final TextEditingController _inputCtrl;
  late List<String> _selected;
  List<String> _recent = const <String>[];
  bool _solo = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList();
    _solo = _selected.isEmpty && widget.initial.isEmpty;
    // 有已选同行时不算「独自」
    if (_selected.isNotEmpty) {
      _solo = false;
    }
    _inputCtrl = TextEditingController();
    _loadRecent();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    final List<String> recent = await CompanionHistoryPrefs.load();
    if (!mounted) {
      return;
    }
    setState(() {
      _recent = recent;
    });
  }

  void _commitInput() {
    final List<String> names = _parseNames(_inputCtrl.text);
    if (names.isEmpty) {
      return;
    }
    setState(() {
      _solo = false;
      for (final String name in names) {
        if (!_selected.contains(name)) {
          _selected.add(name);
        }
      }
      _inputCtrl.clear();
    });
  }

  void _removeSelected(String name) {
    setState(() {
      _selected.remove(name);
    });
  }

  void _toggleRecent(String name) {
    setState(() {
      _solo = false;
      if (_selected.contains(name)) {
        _selected.remove(name);
      } else {
        _selected.add(name);
      }
    });
  }

  void _onQuickTap(String preset) {
    if (preset == '独自出行') {
      setState(() {
        _solo = true;
        _selected = <String>[];
        _inputCtrl.clear();
      });
      return;
    }
    setState(() {
      _solo = false;
      if (_selected.contains(preset)) {
        _selected.remove(preset);
      } else {
        _selected.add(preset);
      }
    });
  }

  Future<void> _finish() async {
    _commitInput();
    final List<String> result = List<String>.from(_selected);
    if (result.isNotEmpty) {
      await CompanionHistoryPrefs.remember(result);
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets viewInsets = MediaQuery.viewInsetsOf(context);
    final List<String> recentVisible = _recent
        .where((String n) => n != '独自出行')
        .take(16)
        .toList(growable: false);

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppTheme.sheetRadius),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8DEE4),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        '添加同行人',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: CompanionPickerSheet.primary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: CompanionPickerSheet.label,
                      ),
                    ),
                  ],
                ),
                if (_selected.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String name in _selected)
                        _SelectedChip(
                          label: name,
                          onRemove: () => _removeSelected(name),
                        ),
                    ],
                  ),
                ] else if (_solo) ...<Widget>[
                  const SizedBox(height: 8),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: _SelectedChip(
                      label: '独自出行',
                      onRemove: null,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: _inputCtrl,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _commitInput(),
                  onChanged: (String value) {
                    if (value.contains(',') ||
                        value.contains('，') ||
                        value.contains('、')) {
                      // 输入分隔符时即时拆分加入
                      final bool endsWithSep =
                          RegExp(r'[、,，;；]\s*$').hasMatch(value);
                      if (endsWithSep) {
                        _commitInput();
                      }
                    }
                  },
                  style: const TextStyle(
                    fontSize: 15,
                    color: CompanionPickerSheet.primary,
                    fontWeight: FontWeight.w600,
                  ),
                  cursorColor: CompanionPickerSheet.accent,
                  decoration: InputDecoration(
                    hintText: '输入姓名，多个姓名用逗号分隔',
                    hintStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: CompanionPickerSheet.label,
                    ),
                    filled: true,
                    fillColor: CompanionPickerSheet.chipBg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: CompanionPickerSheet.accent,
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const _SectionLabel('快捷选择'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final String preset
                        in CompanionPickerSheet.quickPresets)
                      _ChoiceChip(
                        label: preset,
                        selected: preset == '独自出行'
                            ? _solo && _selected.isEmpty
                            : _selected.contains(preset),
                        onTap: () => _onQuickTap(preset),
                      ),
                  ],
                ),
                if (recentVisible.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 20),
                  const _SectionLabel('最近同行'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String name in recentVisible)
                        _ChoiceChip(
                          label: name,
                          selected: _selected.contains(name),
                          onTap: () => _toggleRecent(name),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _finish,
                    style: FilledButton.styleFrom(
                      backgroundColor: CompanionPickerSheet.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text(
                      '完成',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: CompanionPickerSheet.label,
      ),
    );
  }
}

class _SelectedChip extends StatelessWidget {
  const _SelectedChip({
    required this.label,
    required this.onRemove,
  });

  final String label;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(12, 6, onRemove == null ? 12 : 6, 6),
      decoration: BoxDecoration(
        color: CompanionPickerSheet.chipSelectedBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: CompanionPickerSheet.primary,
            ),
          ),
          if (onRemove != null) ...<Widget>[
            const SizedBox(width: 2),
            InkWell(
              onTap: onRemove,
              customBorder: const CircleBorder(),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: CompanionPickerSheet.accent,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? CompanionPickerSheet.chipSelectedBg
          : CompanionPickerSheet.chipBg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? CompanionPickerSheet.accent.withValues(alpha: 0.35)
                  : CompanionPickerSheet.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected
                  ? CompanionPickerSheet.primary
                  : CompanionPickerSheet.primary.withValues(alpha: 0.75),
            ),
          ),
        ),
      ),
    );
  }
}
