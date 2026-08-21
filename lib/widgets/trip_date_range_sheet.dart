import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_dialogs.dart';

/// 出行日期范围选择（设计稿底部弹层）。
abstract final class TripDateRangeSheet {
  static const Color primary = AppTheme.primary;
  static const Color accent = AppTheme.primary;
  static const Color label = Color(0xFF9AA3AD);
  static const Color inputBg = AppTheme.primarySoft;
  static const Color onSurface = AppTheme.title;
  static const Color mutedDay = Color(0xFFC5CCD3);

  static Future<DateTimeRange?> show(
    BuildContext context, {
    required DateTime start,
    required DateTime end,
  }) {
    return showModalBottomSheet<DateTimeRange>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return _TripDateRangeSheetBody(
          initialStart: _dateOnly(start),
          initialEnd: _dateOnly(end),
        );
      },
    );
  }
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _today() => _dateOnly(DateTime.now());

/// 出行日期不得晚于今天。
DateTime _clampToToday(DateTime d) {
  final DateTime today = _today();
  return d.isAfter(today) ? today : d;
}

DateTimeRange _clampRangeToToday(DateTimeRange range) {
  DateTime start = _clampToToday(_dateOnly(range.start));
  DateTime end = _clampToToday(_dateOnly(range.end));
  if (end.isBefore(start)) {
    end = start;
  }
  return DateTimeRange(start: start, end: end);
}

String _pad2(int n) => n.toString().padLeft(2, '0');

String _formatRange(DateTime start, DateTime end) {
  final String left =
      '${start.year}.${_pad2(start.month)}.${_pad2(start.day)}';
  if (start.year == end.year &&
      start.month == end.month &&
      start.day == end.day) {
    return left;
  }
  if (start.year == end.year) {
    return '$left - ${_pad2(end.month)}.${_pad2(end.day)}';
  }
  return '$left - ${end.year}.${_pad2(end.month)}.${_pad2(end.day)}';
}

/// 解析 `YYYY.MM.DD` 或 `YYYY.MM.DD - MM.DD` / `YYYY.MM.DD - YYYY.MM.DD`。
DateTimeRange? _parseRangeInput(String raw, {required int defaultYear}) {
  final String text = raw.trim().replaceAll('－', '-').replaceAll('—', '-');
  if (text.isEmpty) {
    return null;
  }
  final List<String> parts = text.split(RegExp(r'\s*-\s*'));
  final DateTime? start = _parseOneDate(parts[0], defaultYear: defaultYear);
  if (start == null) {
    return null;
  }
  if (parts.length == 1) {
    return DateTimeRange(start: start, end: start);
  }
  final DateTime? end = _parseOneDate(
    parts[1],
    defaultYear: start.year,
    defaultMonth: start.month,
  );
  if (end == null) {
    return null;
  }
  if (end.isBefore(start)) {
    return DateTimeRange(start: end, end: start);
  }
  return DateTimeRange(start: start, end: end);
}

DateTime? _parseOneDate(
  String raw, {
  required int defaultYear,
  int? defaultMonth,
}) {
  final String s = raw.trim();
  final RegExpMatch? m =
      RegExp(r'^(\d{4})[./-](\d{1,2})[./-](\d{1,2})$').firstMatch(s);
  if (m != null) {
    return _safeDate(
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
      int.parse(m.group(3)!),
    );
  }
  final RegExpMatch? m2 =
      RegExp(r'^(\d{1,2})[./-](\d{1,2})$').firstMatch(s);
  if (m2 != null) {
    return _safeDate(
      defaultYear,
      int.parse(m2.group(1)!),
      int.parse(m2.group(2)!),
    );
  }
  final RegExpMatch? m3 = RegExp(r'^(\d{1,2})$').firstMatch(s);
  if (m3 != null && defaultMonth != null) {
    return _safeDate(defaultYear, defaultMonth, int.parse(m3.group(1)!));
  }
  return null;
}

DateTime? _safeDate(int y, int m, int d) {
  if (m < 1 || m > 12 || d < 1 || d > 31) {
    return null;
  }
  final DateTime dt = DateTime(y, m, d);
  if (dt.year != y || dt.month != m || dt.day != d) {
    return null;
  }
  return dt;
}

class _TripDateRangeSheetBody extends StatefulWidget {
  const _TripDateRangeSheetBody({
    required this.initialStart,
    required this.initialEnd,
  });

  final DateTime initialStart;
  final DateTime initialEnd;

  @override
  State<_TripDateRangeSheetBody> createState() =>
      _TripDateRangeSheetBodyState();
}

class _TripDateRangeSheetBodyState extends State<_TripDateRangeSheetBody> {
  late DateTime _visibleMonth;
  late DateTime _start;
  late DateTime _end;
  /// 已选起点、等待终点。
  bool _pickingEnd = false;
  late final TextEditingController _inputCtrl;
  final FocusNode _inputFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final DateTimeRange clamped = _clampRangeToToday(
      DateTimeRange(
        start: widget.initialStart,
        end: widget.initialEnd.isBefore(widget.initialStart)
            ? widget.initialStart
            : widget.initialEnd,
      ),
    );
    _start = clamped.start;
    _end = clamped.end;
    _visibleMonth = DateTime(_end.year, _end.month);
    _inputCtrl = TextEditingController(text: _formatRange(_start, _end));
    _inputFocus.addListener(_onInputFocusChanged);
  }

  @override
  void dispose() {
    _inputFocus.removeListener(_onInputFocusChanged);
    _inputFocus.dispose();
    _inputCtrl.dispose();
    super.dispose();
  }

  void _syncInput() {
    final String next = _formatRange(_start, _end);
    if (_inputCtrl.text != next) {
      _inputCtrl.text = next;
    }
  }

  void _onInputFocusChanged() {
    if (!_inputFocus.hasFocus) {
      _applyManualInput();
    }
  }

  void _applyManualInput() {
    final DateTimeRange? parsed = _parseRangeInput(
      _inputCtrl.text,
      defaultYear: _visibleMonth.year,
    );
    if (parsed == null) {
      _syncInput();
      return;
    }
    final DateTimeRange clamped = _clampRangeToToday(parsed);
    final bool truncated =
        parsed.start.isAfter(_today()) || parsed.end.isAfter(_today());
    setState(() {
      _start = clamped.start;
      _end = clamped.end;
      _pickingEnd = false;
      _visibleMonth = DateTime(_end.year, _end.month);
      _syncInput();
    });
    if (truncated && mounted) {
      AppDialogs.tip(context, '出行日期不能晚于今天');
    }
  }

  void _onDayTap(DateTime day) {
    final DateTime d = _dateOnly(day);
    if (d.isAfter(_today())) {
      return;
    }
    setState(() {
      if (!_pickingEnd) {
        _start = d;
        _end = d;
        _pickingEnd = true;
      } else {
        if (d.isBefore(_start)) {
          _end = _start;
          _start = d;
        } else {
          _end = d;
        }
        _pickingEnd = false;
      }
      _visibleMonth = DateTime(d.year, d.month);
      _syncInput();
    });
  }

  void _shiftMonth(int delta) {
    final DateTime next =
        DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    final DateTime today = _today();
    if (delta > 0 &&
        (next.year > today.year ||
            (next.year == today.year && next.month > today.month))) {
      return;
    }
    setState(() {
      _visibleMonth = next;
    });
  }

  void _confirm() {
    _applyManualInput();
    final DateTimeRange clamped =
        _clampRangeToToday(DateTimeRange(start: _start, end: _end));
    Navigator.of(context).pop(clamped);
  }

  bool get _canGoNextMonth {
    final DateTime today = _today();
    return _visibleMonth.year < today.year ||
        (_visibleMonth.year == today.year &&
            _visibleMonth.month < today.month);
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        '选择日期',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: TripDateRangeSheet.primary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: TripDateRangeSheet.accent,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: const Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    FilledButton(
                      onPressed: _confirm,
                      style: FilledButton.styleFrom(
                        backgroundColor: TripDateRangeSheet.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: const Text(
                        '确定',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  '手动输入 (YYYY.MM.DD)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: TripDateRangeSheet.label,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: TripDateRangeSheet.inputBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.edit_calendar_outlined,
                        size: 22,
                        color: TripDateRangeSheet.accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _inputCtrl,
                          focusNode: _inputFocus,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: TripDateRangeSheet.primary,
                            letterSpacing: 0.2,
                          ),
                          cursorColor: TripDateRangeSheet.accent,
                          keyboardType: TextInputType.datetime,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.\-\s]'),
                            ),
                          ],
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 14),
                            hintText: 'YYYY.MM.DD - MM.DD',
                            hintStyle: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: TripDateRangeSheet.label,
                            ),
                          ),
                          onSubmitted: (_) => _applyManualInput(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _MonthHeader(
                  month: _visibleMonth,
                  onPrev: () => _shiftMonth(-1),
                  onNext: _canGoNextMonth ? () => _shiftMonth(1) : null,
                ),
                const SizedBox(height: 12),
                const _WeekdayHeader(),
                const SizedBox(height: 6),
                _MonthGrid(
                  month: _visibleMonth,
                  rangeStart: _start,
                  rangeEnd: _end,
                  maxDate: _today(),
                  onDayTap: _onDayTap,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.onPrev,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            '${month.year}年 ${month.month}月',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: TripDateRangeSheet.onSurface,
            ),
          ),
        ),
        IconButton(
          onPressed: onPrev,
          visualDensity: VisualDensity.compact,
          icon: const Icon(
            Icons.chevron_left_rounded,
            color: TripDateRangeSheet.onSurface,
          ),
        ),
        IconButton(
          onPressed: onNext,
          visualDensity: VisualDensity.compact,
          icon: Icon(
            Icons.chevron_right_rounded,
            color: onNext == null
                ? TripDateRangeSheet.mutedDay
                : TripDateRangeSheet.onSurface,
          ),
        ),
      ],
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader();

  static const List<String> _labels = <String>[
    '日',
    '一',
    '二',
    '三',
    '四',
    '五',
    '六',
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final String label in _labels)
          Expanded(
            child: Center(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: TripDateRangeSheet.label,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

enum _DayRole { none, start, middle, end, single }

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.rangeStart,
    required this.rangeEnd,
    required this.maxDate,
    required this.onDayTap,
  });

  final DateTime month;
  final DateTime rangeStart;
  final DateTime rangeEnd;
  final DateTime maxDate;
  final ValueChanged<DateTime> onDayTap;

  @override
  Widget build(BuildContext context) {
    final DateTime first = DateTime(month.year, month.month, 1);
    final int leading = first.weekday % 7; // Sunday=0
    final DateTime gridStart = first.subtract(Duration(days: leading));
    final List<DateTime> days = List<DateTime>.generate(
      42,
      (int i) => DateTime(gridStart.year, gridStart.month, gridStart.day + i),
    );

    return Column(
      children: <Widget>[
        for (int week = 0; week < 6; week++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: <Widget>[
                for (int dow = 0; dow < 7; dow++)
                  Expanded(
                    child: _DayCell(
                      day: days[week * 7 + dow],
                      inMonth: days[week * 7 + dow].month == month.month,
                      enabled: !_dateOnly(days[week * 7 + dow])
                          .isAfter(maxDate),
                      role: _roleFor(days[week * 7 + dow]),
                      onTap: onDayTap,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  _DayRole _roleFor(DateTime day) {
    final DateTime d = _dateOnly(day);
    if (d.isAfter(maxDate)) {
      return _DayRole.none;
    }
    final DateTime s = _dateOnly(rangeStart);
    final DateTime e = _dateOnly(rangeEnd);
    if (d.isBefore(s) || d.isAfter(e)) {
      return _DayRole.none;
    }
    if (s.year == e.year && s.month == e.month && s.day == e.day) {
      return _DayRole.single;
    }
    if (d.year == s.year && d.month == s.month && d.day == s.day) {
      return _DayRole.start;
    }
    if (d.year == e.year && d.month == e.month && d.day == e.day) {
      return _DayRole.end;
    }
    return _DayRole.middle;
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.enabled,
    required this.role,
    required this.onTap,
  });

  final DateTime day;
  final bool inMonth;
  final bool enabled;
  final _DayRole role;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final bool selected = role != _DayRole.none;
    final BorderRadius radius = switch (role) {
      _DayRole.single => BorderRadius.circular(999),
      _DayRole.start => const BorderRadius.horizontal(
          left: Radius.circular(999),
          right: Radius.circular(4),
        ),
      _DayRole.end => const BorderRadius.horizontal(
          left: Radius.circular(4),
          right: Radius.circular(999),
        ),
      _DayRole.middle => BorderRadius.circular(4),
      _DayRole.none => BorderRadius.zero,
    };

    return AspectRatio(
      aspectRatio: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? () => onTap(_dateOnly(day)) : null,
            customBorder: const CircleBorder(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: selected ? TripDateRangeSheet.primary : null,
                borderRadius: selected ? radius : null,
              ),
              child: Center(
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight:
                        selected ? FontWeight.w700 : FontWeight.w500,
                    color: !enabled
                        ? TripDateRangeSheet.mutedDay.withValues(alpha: 0.55)
                        : selected
                            ? Colors.white
                            : (inMonth
                                ? TripDateRangeSheet.onSurface
                                : TripDateRangeSheet.mutedDay),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
