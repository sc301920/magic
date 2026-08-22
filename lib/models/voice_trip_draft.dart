import 'package:latlong2/latlong.dart';

/// AI 语音整理后的旅行草稿（确认前可改）。
class VoiceTripDraft {
  VoiceTripDraft({
    this.transcript = '',
    this.cityName,
    this.cityCoordinate,
    this.adcodePrefix,
    this.startDate,
    this.endDate,
    this.fuzzyDateLabel,
    this.durationDays,
    this.companions = const <String>[],
    this.isSolo = false,
    this.description,
    this.dateNeedsConfirm = false,
    this.cityLocationHint,
  });

  String transcript;
  String? cityName;
  LatLng? cityCoordinate;
  String? adcodePrefix;
  /// POI 定位后的区域提示，如「北海 · 地点」。
  String? cityLocationHint;
  DateTime? startDate;
  DateTime? endDate;
  /// 模糊时间展示，如「2025年夏季」。
  String? fuzzyDateLabel;
  int? durationDays;
  List<String> companions;
  bool isSolo;
  String? description;
  bool dateNeedsConfirm;

  bool get hasCity => cityName != null && cityName!.trim().isNotEmpty;

  /// 仅识别到模糊时间（如「2026年3月」）或尚未填写日期，提交前需选具体到天。
  bool get needsExactDaySelection {
    final String? label = fuzzyDateLabel?.trim();
    if (label != null && label.isNotEmpty) {
      if (RegExp(r'\d{4}\s*年\s*\d{1,2}\s*月').hasMatch(label)) {
        return true;
      }
      if (RegExp(r'[春夏秋冬]').hasMatch(label) || label.contains('季')) {
        return true;
      }
      if (RegExp(r'国庆|春节|过年|五一|劳动|中秋|元旦|清明|端午|周末')
          .hasMatch(label)) {
        return true;
      }
    }
    if (dateNeedsConfirm) {
      return true;
    }
    return startDate == null;
  }

  String get dateDisplayLabel {
    // 模糊年月/季节优先展示标签，不展示推测出的「假」具体日
    if (needsExactDaySelection &&
        fuzzyDateLabel != null &&
        fuzzyDateLabel!.trim().isNotEmpty) {
      return fuzzyDateLabel!.trim();
    }
    if (startDate != null && endDate != null) {
      return '${_fmt(startDate!)} — ${_fmt(endDate!)}';
    }
    if (startDate != null) {
      return _fmt(startDate!);
    }
    if (fuzzyDateLabel != null && fuzzyDateLabel!.isNotEmpty) {
      return fuzzyDateLabel!;
    }
    return '暂未填写';
  }

  String get companionsDisplayLabel {
    if (isSolo) {
      return '独行';
    }
    if (companions.isEmpty) {
      return '暂未填写';
    }
    return companions.join('、');
  }

  VoiceTripDraft copyWith({
    String? transcript,
    String? cityName,
    LatLng? cityCoordinate,
    String? adcodePrefix,
    DateTime? startDate,
    DateTime? endDate,
    String? fuzzyDateLabel,
    int? durationDays,
    List<String>? companions,
    bool? isSolo,
    String? description,
    bool? dateNeedsConfirm,
    String? cityLocationHint,
    bool clearCityLocationHint = false,
    bool clearStartDate = false,
    bool clearEndDate = false,
    bool clearFuzzyDate = false,
  }) {
    return VoiceTripDraft(
      transcript: transcript ?? this.transcript,
      cityName: cityName ?? this.cityName,
      cityCoordinate: cityCoordinate ?? this.cityCoordinate,
      adcodePrefix: adcodePrefix ?? this.adcodePrefix,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      fuzzyDateLabel:
          clearFuzzyDate ? null : (fuzzyDateLabel ?? this.fuzzyDateLabel),
      durationDays: durationDays ?? this.durationDays,
      companions: companions ?? this.companions,
      isSolo: isSolo ?? this.isSolo,
      description: description ?? this.description,
      dateNeedsConfirm: dateNeedsConfirm ?? this.dateNeedsConfirm,
      cityLocationHint: clearCityLocationHint
          ? null
          : (cityLocationHint ?? this.cityLocationHint),
    );
  }

  static String _fmt(DateTime d) {
    final String m = d.month.toString().padLeft(2, '0');
    final String day = d.day.toString().padLeft(2, '0');
    return '${d.year}.$m.$day';
  }
}
