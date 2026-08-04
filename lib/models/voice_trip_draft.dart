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
  });

  String transcript;
  String? cityName;
  LatLng? cityCoordinate;
  String? adcodePrefix;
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

  String get dateDisplayLabel {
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
    );
  }

  static String _fmt(DateTime d) {
    final String m = d.month.toString().padLeft(2, '0');
    final String day = d.day.toString().padLeft(2, '0');
    return '${d.year}.$m.$day';
  }
}
