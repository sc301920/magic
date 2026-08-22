import '../models/voice_trip_draft.dart';

/// 本地规则解析旅行自然语言（MVP，不依赖服务端 AI）。
class VoiceTripParser {
  const VoiceTripParser();

  /// 是否为可信的地名（过滤节假日、时间词等误识别）。
  static bool isPlausiblePlaceName(String? name) {
    final String trimmed = name?.trim() ?? '';
    if (trimmed.length < 2) {
      return false;
    }
    if (RegExp(r'^\d+年?$').hasMatch(trimmed)) {
      return false;
    }
    if (RegExp(r'^年').hasMatch(trimmed)) {
      return false;
    }
    if (RegExp(
      r'(国庆|春节|过年|五一|劳动|中秋|元旦|清明|端午|周末|去年|今年|前年|春天|夏天|秋天|冬天|季节)$',
    ).hasMatch(trimmed)) {
      return false;
    }
    const Set<String> noise = <String>{
      '朋友',
      '家人',
      '我们',
      '他们',
      '一起',
      '玩了',
      '玩了天',
      '岛玩了天',
      '天',
      '三天',
      '两天',
    };
    if (noise.contains(trimmed)) {
      return false;
    }
    if (RegExp(r'^[去到在和跟与]$').hasMatch(trimmed)) {
      return false;
    }
    return true;
  }

  /// 从原文提取用户提到的目的地；仅作 AI 未识别时的兜底。
  static String? extractMentionedPlace(String raw) {
    final String text = raw.trim().replaceAll(RegExp(r'\s+'), '');
    if (text.isEmpty) {
      return null;
    }

    // 优先匹配「去了/到了 XX」，避免单字「去/在/到」误匹配时间词。
    final RegExp tripRe = RegExp(
      r'(?:去了|到了)'
      r'([\u4e00-\u9fa5]{2,10}?(?:'
      r'岛|群岛|景区|风景区|古镇|公园|博物馆|湾|滩|山|湖|寺|塔|城|镇|乡|村)?)'
      r'(?:玩|旅|游|玩了|，|,|。|！|!|和|跟|与|待|住|一|共|$)',
    );
    final Match? trip = tripRe.firstMatch(text);
    if (trip != null) {
      final String place = _cleanExtractedPlace(trip.group(1)!);
      if (isPlausiblePlaceName(place)) {
        return place;
      }
    }

    final RegExp looseRe = RegExp(
      r'(?:去|到|在)'
      r'([\u4e00-\u9fa5]{2,10}?(?:'
      r'岛|群岛|景区|风景区|古镇|公园|博物馆|湾|滩|山|湖|寺|塔|城|镇|乡|村)?)'
      r'(?:玩|旅|游|玩了|，|,|。|！|!|和|跟|与|待|住|一|共|$)',
    );
    final Match? loose = looseRe.firstMatch(text);
    if (loose != null) {
      final String place = _cleanExtractedPlace(loose.group(1)!);
      if (isPlausiblePlaceName(place)) {
        return place;
      }
    }

    final String? heuristic = const VoiceTripParser()._extractCityHeuristic(text);
    if (isPlausiblePlaceName(heuristic)) {
      return heuristic;
    }
    return null;
  }

  static String _cleanExtractedPlace(String raw) {
    return raw
        .replaceAll(RegExp(r'(玩了.*|一共.*|待了.*|住了.*)$'), '')
        .replaceAll(RegExp(r'^(去年|今年|前年|我和|跟朋友|和朋友)'), '')
        .trim();
  }

  VoiceTripDraft parse(
    String raw, {
    required List<String> cityCandidates,
  }) {
    final String text = raw.trim().replaceAll(RegExp(r'\s+'), '');
    final VoiceTripDraft draft = VoiceTripDraft(transcript: raw.trim());
    if (text.isEmpty) {
      return draft;
    }

    final String? city = _extractCity(text, cityCandidates) ??
        extractMentionedPlace(text);
    if (city != null) {
      draft.cityName = city;
    }

    final _DateParseResult date = _extractDate(text, DateTime.now());
    draft.startDate = date.start;
    draft.endDate = date.end;
    draft.fuzzyDateLabel = date.fuzzyLabel;
    draft.dateNeedsConfirm = date.needsConfirm;
    draft.durationDays = date.durationDays ?? _extractDurationDays(text);

    if (draft.startDate != null &&
        draft.endDate == null &&
        draft.durationDays != null &&
        draft.durationDays! > 1) {
      draft.endDate = draft.startDate!
          .add(Duration(days: draft.durationDays! - 1));
    }

    final _CompanionParseResult companions = _extractCompanions(
      text,
      cityName: city,
      cityCandidates: cityCandidates,
    );
    draft.companions = companions.names;
    draft.isSolo = companions.isSolo;

    draft.description = _extractDescription(text, city);

    return draft;
  }

  String? _extractCity(String text, List<String> candidates) {
    if (candidates.isEmpty) {
      return _extractCityHeuristic(text);
    }
    final List<String> sorted = List<String>.of(candidates)
      ..sort((String a, String b) => b.length.compareTo(a.length));

    String? best;
    int bestScore = -1;
    for (final String city in sorted) {
      final String key = city.trim();
      if (key.isEmpty || key.length < 2) {
        continue;
      }
      if (!text.contains(key)) {
        // 去掉「市/县」再试
        final String short = key
            .replaceAll(RegExp(r'(特别行政区|自治区|市|县|州|盟)$'), '');
        if (short.length < 2 || !text.contains(short)) {
          continue;
        }
      }
      int score = key.length * 10;
      if (RegExp('去了?$key|到了?$key|在$key|去$key').hasMatch(text) ||
          RegExp(
            '去了?${key.replaceAll(RegExp(r'(市|县)$'), '')}|'
            '到了?${key.replaceAll(RegExp(r'(市|县)$'), '')}',
          ).hasMatch(text)) {
        score += 50;
      }
      if (score > bestScore) {
        bestScore = score;
        best = key;
      }
    }
    return best ?? _extractCityHeuristic(text);
  }

  /// 无候选时的兜底：匹配「去了XX」中的地名片段。
  String? _extractCityHeuristic(String text) {
    final RegExp re = RegExp(
      r'(?:去了|到了|去|到|在)([\u4e00-\u9fa5]{2,6})(?:玩|旅|玩了|，|,|。|和|跟|$)',
    );
    final Match? m = re.firstMatch(text);
    if (m == null) {
      return null;
    }
    String name = m.group(1)!;
    name = name.replaceAll(RegExp(r'(玩了.*|一共.*|待了.*)$'), '');
    if (!isPlausiblePlaceName(name)) {
      return null;
    }
    return name;
  }

  int? _extractDurationDays(String text) {
    final Match? m = RegExp(r'(?:玩了|待了|住了|一共|共)?(\d{1,2})天').firstMatch(text);
    if (m == null) {
      return null;
    }
    return int.tryParse(m.group(1)!);
  }

  _DateParseResult _extractDate(String text, DateTime now) {
    // 精确：2025年5月1日 / 2025.5.1 / 2025-05-01
    final Match? exact = RegExp(
      r'(\d{4})\s*[年./-]\s*(\d{1,2})\s*[月./-]\s*(\d{1,2})\s*日?',
    ).firstMatch(text);
    if (exact != null) {
      final int y = int.parse(exact.group(1)!);
      final int mo = int.parse(exact.group(2)!);
      final int d = int.parse(exact.group(3)!);
      final DateTime start = DateTime(y, mo, d);
      final int? days = _extractDurationDays(text);
      return _DateParseResult(
        start: start,
        end: days != null && days > 1
            ? start.add(Duration(days: days - 1))
            : start,
        durationDays: days,
      );
    }

    // 年月：2025年5月 / 今年5月 / 去年10月（不推断具体日）
    final Match? yearMonth = RegExp(
      r'(今年|去年|前年)?(\d{4})?年?(\d{1,2})月(?!\s*\d{1,2}\s*日)',
    ).firstMatch(text);
    if (yearMonth != null && yearMonth.group(3) != null) {
      final int month = int.parse(yearMonth.group(3)!);
      if (month >= 1 && month <= 12) {
        int year = now.year;
        final String? rel = yearMonth.group(1);
        final String? yStr = yearMonth.group(2);
        if (yStr != null) {
          year = int.parse(yStr);
        } else if (rel == '去年') {
          year = now.year - 1;
        } else if (rel == '前年') {
          year = now.year - 2;
        }
        final int? days = _extractDurationDays(text);
        // 保留月初作日期弹层初始定位，但不视为已确认的具体日期
        final DateTime monthStart = DateTime(year, month, 1);
        return _DateParseResult(
          start: monthStart,
          end: days != null && days > 1
              ? monthStart.add(Duration(days: days - 1))
              : monthStart,
          durationDays: days,
          needsConfirm: true,
          fuzzyLabel: '$year年$month月',
        );
      }
    }

    // 去年国庆 / 今年春节 等
    final _Holiday? holiday = _matchHoliday(text, now);
    if (holiday != null) {
      final int days = _extractDurationDays(text) ?? holiday.defaultDays;
      return _DateParseResult(
        start: holiday.start,
        end: holiday.start.add(Duration(days: days - 1)),
        durationDays: days,
        needsConfirm: true,
        fuzzyLabel: holiday.label,
      );
    }

    // 季节：去年夏天
    final Match? season = RegExp(r'(今年|去年|前年)?(春|夏|秋|冬)(?:天|季)?').firstMatch(text);
    if (season != null) {
      int year = now.year;
      final String? rel = season.group(1);
      if (rel == '去年') {
        year = now.year - 1;
      } else if (rel == '前年') {
        year = now.year - 2;
      }
      final String s = season.group(2)!;
      final String label = '$year年${s}季';
      return _DateParseResult(
        fuzzyLabel: label,
        needsConfirm: true,
      );
    }

    // 上周末
    if (text.contains('上周末') || text.contains('上周')) {
      final DateTime lastSun =
          now.subtract(Duration(days: now.weekday % 7 + 7));
      final DateTime start = lastSun.subtract(const Duration(days: 1));
      return _DateParseResult(
        start: start,
        end: lastSun,
        durationDays: 2,
        needsConfirm: true,
        fuzzyLabel: '上周末',
      );
    }

    return const _DateParseResult();
  }

  _Holiday? _matchHoliday(String text, DateTime now) {
    int year = now.year;
    final Match? explicitYear = RegExp(r'(\d{4})\s*年').firstMatch(text);
    if (explicitYear != null) {
      year = int.parse(explicitYear.group(1)!);
    } else if (text.contains('去年')) {
      year = now.year - 1;
    } else if (text.contains('前年')) {
      year = now.year - 2;
    }
    if (text.contains('国庆')) {
      return _Holiday(
        start: DateTime(year, 10, 1),
        defaultDays: 4,
        label: '$year年国庆',
      );
    }
    if (text.contains('春节') || text.contains('过年')) {
      // 近似：不查农历，仅作待确认草案
      return _Holiday(
        start: DateTime(year, 1, 28),
        defaultDays: 5,
        label: '$year年春节',
      );
    }
    if (text.contains('五一') || text.contains('劳动节')) {
      return _Holiday(
        start: DateTime(year, 5, 1),
        defaultDays: 3,
        label: '$year年五一',
      );
    }
    if (text.contains('中秋')) {
      return _Holiday(
        start: DateTime(year, 9, 15),
        defaultDays: 3,
        label: '$year年中秋',
      );
    }
    return null;
  }

  _CompanionParseResult _extractCompanions(
    String text, {
    String? cityName,
    required List<String> cityCandidates,
  }) {
    if (RegExp(r'一个人|独自(?:一人|出行)?|自己一个人|独自去').hasMatch(text)) {
      return const _CompanionParseResult(isSolo: true);
    }

    final Set<String> cityBlocklist = <String>{};
    void addBlocked(String? raw) {
      if (raw == null || raw.trim().isEmpty) {
        return;
      }
      final String key = raw.trim();
      cityBlocklist.add(key);
      final String short = key.replaceAll(
        RegExp(r'(特别行政区|自治区|市|县|州|盟)$'),
        '',
      );
      if (short.length >= 2) {
        cityBlocklist.add(short);
      }
    }

    addBlocked(cityName);
    for (final String c in cityCandidates) {
      addBlocked(c);
    }

    final List<String> names = <String>[];

    void addName(String raw) {
      for (final String part in raw.split(RegExp(r'[、，,和与及]+'))) {
        String name = part.trim();
        if (name.isEmpty) {
          continue;
        }
        name = name
            .replaceAll(RegExp(r'^(?:我的|我)'), '')
            .replaceAll(RegExp(r'(?:一起|那边|这边)$'), '')
            .trim();
        if (!_isValidCompanion(name, cityBlocklist)) {
          continue;
        }
        if (!names.contains(name)) {
          names.add(name);
        }
      }
    }

    // 1) 常见称谓优先（妈妈/朋友/家人…）
    for (final String rel in _relationLexicon) {
      if (text.contains(rel) &&
          RegExp('(?:和|跟|与|带(?:着)?|同)$rel|$rel(?:一起|去了|去|到)')
              .hasMatch(text)) {
        addName(rel);
      }
    }

    // 2) 「我和X去了 / 跟X一起 / 和X、Y一起」
    // 非贪婪截取，避免吃进「去了杭州」
    final List<RegExp> patterns = <RegExp>[
      RegExp(
        r'(?:我)?(?:和|跟|与)([\u4e00-\u9fa5、]{1,16}?)'
        r'(?:一起(?:去了|去|到了|到)?|去了|到了|去玩|去|到|来|玩了|玩)',
      ),
      RegExp(r'带(?:着)?([\u4e00-\u9fa5、]{1,12}?)(?:一起|去了|到了|去|到)'),
      RegExp(r'(?:同行|一起的是|同行人是)([\u4e00-\u9fa5、]{1,16})'),
    ];
    for (final RegExp re in patterns) {
      for (final Match m in re.allMatches(text)) {
        addName(m.group(1)!);
      }
    }

    if (names.isEmpty) {
      return const _CompanionParseResult();
    }
    return _CompanionParseResult(names: names);
  }

  static const List<String> _relationLexicon = <String>[
    '男朋友',
    '女朋友',
    '爸妈',
    '父母',
    '妈妈',
    '母亲',
    '老妈',
    '妈咪',
    '爸爸',
    '父亲',
    '老爸',
    '爹地',
    '老公',
    '老婆',
    '丈夫',
    '妻子',
    '媳妇',
    '对象',
    '男友',
    '女友',
    '儿子',
    '女儿',
    '孩子',
    '宝宝',
    '小孩',
    '爷爷',
    '奶奶',
    '外公',
    '外婆',
    '姥姥',
    '姥爷',
    '哥哥',
    '姐姐',
    '弟弟',
    '妹妹',
    '家人',
    '朋友',
    '同事',
    '同学',
    '室友',
    '闺蜜',
    '兄弟',
    '姐妹',
  ];

  bool _isValidCompanion(String name, Set<String> cityBlocklist) {
    if (name.length < 1 || name.length > 8) {
      return false;
    }
    if (cityBlocklist.contains(name)) {
      return false;
    }
    for (final String city in cityBlocklist) {
      if (city.length >= 2 && name.contains(city)) {
        return false;
      }
    }
    const Set<String> noise = <String>{
      '他们',
      '她们',
      '大家',
      '别人',
      '谁',
      '人',
      '我们',
      '你们',
      '这边',
      '那边',
      '那里',
      '这里',
      '地方',
      '城市',
      '景点',
    };
    if (noise.contains(name)) {
      return false;
    }
    if (RegExp(r'^[去到在来玩待住]$').hasMatch(name)) {
      return false;
    }
    if (name.startsWith('去') ||
        name.startsWith('到') ||
        name.startsWith('玩') ||
        name.endsWith('市') ||
        name.endsWith('县')) {
      return false;
    }
    // 纯时间词
    if (RegExp(r'^(今|去|前)?年|^(春|夏|秋|冬)|^\d+$').hasMatch(name)) {
      return false;
    }
    return true;
  }

  String? _extractDescription(String text, String? city) {
    final Match? like = RegExp(r'最喜欢(.+)$').firstMatch(text);
    if (like != null) {
      String desc = like.group(1)!.trim();
      desc = desc.replaceAll(RegExp(r'[。！!]+$'), '');
      if (desc.isNotEmpty) {
        return '最喜欢$desc';
      }
    }
    final Match? impress = RegExp(r'(?:印象最深的是|感觉)(.+)$').firstMatch(text);
    if (impress != null) {
      return impress.group(1)!.trim().replaceAll(RegExp(r'[。！!]+$'), '');
    }
    // 去掉结构化前缀后的剩余短句
    String rest = text;
    if (city != null) {
      rest = rest.replaceAll(city, '');
    }
    rest = rest
        .replaceAll(RegExp(r'(今年|去年|前年)?\d{0,4}年?\d{0,2}月?\d{0,2}日?'), '')
        .replaceAll(RegExp(r'(国庆|春节|五一|中秋|上周末)'), '')
        .replaceAll(RegExp(r'(玩了|待了|住了)?\d{1,2}天'), '')
        .replaceAll(RegExp(r'(和|跟|与)[\u4e00-\u9fa5]{1,6}(一起)?'), '')
        .replaceAll(RegExp(r'(我|一个人|独自|去了|到了|去|到|在|，|,|。|！|!)'), '')
        .trim();
    if (rest.length >= 4 && rest.length <= 40) {
      return rest;
    }
    return null;
  }
}

class _DateParseResult {
  const _DateParseResult({
    this.start,
    this.end,
    this.fuzzyLabel,
    this.durationDays,
    this.needsConfirm = false,
  });

  final DateTime? start;
  final DateTime? end;
  final String? fuzzyLabel;
  final int? durationDays;
  final bool needsConfirm;
}

class _Holiday {
  const _Holiday({
    required this.start,
    required this.defaultDays,
    required this.label,
  });

  final DateTime start;
  final int defaultDays;
  final String label;
}

class _CompanionParseResult {
  const _CompanionParseResult({
    this.names = const <String>[],
    this.isSolo = false,
  });

  final List<String> names;
  final bool isSolo;
}
