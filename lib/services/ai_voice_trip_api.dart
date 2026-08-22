import '../models/voice_trip_draft.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'voice_trip_parser.dart';

/// 用后端 DeepSeek 优化语音旅程信息；失败回退本地规则。
class AiVoiceTripApi {
  AiVoiceTripApi._();

  static final AiVoiceTripApi instance = AiVoiceTripApi._();

  final ApiClient _api = ApiClient.instance;
  final VoiceTripParser _local = const VoiceTripParser();

  Future<VoiceTripDraft> parse(
    String transcript, {
    required List<String> cityCandidates,
  }) async {
    final String text = transcript.trim();
    if (text.isEmpty) {
      return VoiceTripDraft(transcript: text);
    }

    try {
      final DateTime now = DateTime.now();
      final String today =
          '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final List<String> candidates = _preferMentioned(
        cityCandidates,
        text,
        limit: 400,
      );

      final Map<String, dynamic> res =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.post(
          '/v1/ai/voice-trip-parse',
          accessToken: token,
          body: <String, dynamic>{
            'transcript': text,
            'candidateNames': candidates,
            'today': today,
          },
        ),
      );

      if (res['fromAi'] == true) {
        return _fromAiResponse(text, res);
      }
    } catch (_) {
      // 回退本地
    }

    return _local.parse(text, cityCandidates: cityCandidates);
  }

  VoiceTripDraft _fromAiResponse(String transcript, Map<String, dynamic> res) {
    final VoiceTripDraft draft = VoiceTripDraft(transcript: transcript);
    final String? city = _str(res['cityName']);
    if (city != null && VoiceTripParser.isPlausiblePlaceName(city)) {
      draft.cityName = city;
    }
    draft.startDate = _date(res['startDate']);
    draft.endDate = _date(res['endDate']);
    draft.fuzzyDateLabel = _str(res['fuzzyDateLabel']);
    draft.durationDays = _int(res['durationDays']);
    draft.companions = _stringList(res['companions']);
    draft.isSolo = res['isSolo'] == true;
    if (draft.isSolo) {
      draft.companions = const <String>[];
    }
    draft.description = _str(res['description']);
    draft.dateNeedsConfirm = res['dateNeedsConfirm'] == true;

    // AI 若对「仅年月」仍填了月初日期，按模糊时间处理，避免当成已确认具体日
    if (draft.dateNeedsConfirm &&
        draft.fuzzyDateLabel != null &&
        RegExp(r'\d{4}\s*年\s*\d{1,2}\s*月').hasMatch(draft.fuzzyDateLabel!)) {
      // 保留日期作弹层定位；展示与提交以 needsExactDaySelection 为准
    } else if (draft.dateNeedsConfirm &&
        draft.fuzzyDateLabel != null &&
        RegExp(r'[春夏秋冬]|季').hasMatch(draft.fuzzyDateLabel!)) {
      draft.startDate = null;
      draft.endDate = null;
    }

    if (draft.startDate != null &&
        draft.endDate == null &&
        draft.durationDays != null &&
        draft.durationDays! > 1) {
      draft.endDate =
          draft.startDate!.add(Duration(days: draft.durationDays! - 1));
    }
    return draft;
  }

  static String? _str(Object? v) {
    if (v == null) {
      return null;
    }
    final String s = v.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') {
      return null;
    }
    return s;
  }

  static int? _int(Object? v) {
    if (v is int) {
      return v;
    }
    if (v is num) {
      return v.toInt();
    }
    return int.tryParse(v?.toString() ?? '');
  }

  static DateTime? _date(Object? v) {
    final String? s = _str(v);
    if (s == null) {
      return null;
    }
    return DateTime.tryParse(s);
  }

  static List<String> _stringList(Object? v) {
    if (v is! List) {
      return const <String>[];
    }
    return v
        .map((Object? e) => e.toString().trim())
        .where((String s) => s.isNotEmpty)
        .toList();
  }

  /// 优先保留原文里提到的城市，再按名称长度截断。
  static List<String> _preferMentioned(
    List<String> all,
    String transcript, {
    required int limit,
  }) {
    if (all.isEmpty) {
      return const <String>[];
    }
    final String text = transcript.replaceAll(RegExp(r'\s+'), '');
    final List<String> mentioned = <String>[];
    final List<String> rest = <String>[];
    final List<String> sorted = List<String>.of(all)
      ..sort((String a, String b) => b.length.compareTo(a.length));
    for (final String name in sorted) {
      final String key = name.trim();
      if (key.length < 2) {
        continue;
      }
      final String short =
          key.replaceAll(RegExp(r'(特别行政区|自治区|市|县|州|盟)$'), '');
      final bool hit = text.contains(key) ||
          (short.length >= 2 && text.contains(short));
      if (hit) {
        mentioned.add(key);
      } else {
        rest.add(key);
      }
    }
    return <String>[...mentioned, ...rest].take(limit).toList(growable: false);
  }
}
