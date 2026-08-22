import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../data/city_name_utils.dart';
import '../models/travel_city.dart';
import '../models/voice_trip_draft.dart';
import '../services/ai_voice_trip_api.dart';
import '../services/amap_place_search_service.dart';
import '../services/location_service.dart';
import '../services/voice_trip_parser.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/city_name_autocomplete_field.dart';
import '../widgets/companion_picker_sheet.dart';
import '../widgets/trip_date_range_sheet.dart';
import 'city_detail_page.dart';

/// 解析地名 → 坐标 / adcode（行政区优先，失败时高德 POI 兜底）。
typedef VoiceCityResolver = Future<
    ({
      String displayName,
      LatLng center,
      String? adcodePrefix,
      String? locationHint,
    })?> Function(
  String name, {
  String? contextText,
});

enum _VoiceStage { listening, organizing, confirm }

/// AI 语音点亮城市：聆听 → 整理 → 确认。
class AiVoiceAddCityPage extends StatefulWidget {
  const AiVoiceAddCityPage({
    super.key,
    required this.cityNameOptions,
    required this.resolveCity,
    this.textOnly = false,
  });

  final List<String> cityNameOptions;
  final VoiceCityResolver resolveCity;
  final bool textOnly;

  static const Color navy = AppTheme.primary;
  static const Color primary = AppTheme.primary;
  static const Color muted = Color(0xFF8A94A0);
  static const Color pageBg = Color(0xFFF5F7FA);
  static const Color fieldBg = AppTheme.primarySoft;

  @override
  State<AiVoiceAddCityPage> createState() => _AiVoiceAddCityPageState();
}

class _AiVoiceAddCityPageState extends State<AiVoiceAddCityPage>
    with TickerProviderStateMixin {
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _transcriptCtrl = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  _VoiceStage _stage = _VoiceStage.listening;
  bool _speechReady = false;
  bool _listening = false;
  bool _speechUnavailable = false;
  String _statusHint = '说说你去了哪里、什么时候去、和谁一起...';
  VoiceTripDraft _draft = VoiceTripDraft();
  int _organizeStep = 0;
  bool _saving = false;
  XFile? _pendingPhoto;

  late final AnimationController _waveCtrl;
  late final AnimationController _orbitCtrl;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    if (widget.textOnly) {
      _speechUnavailable = true;
      _statusHint = '用一句话描述你的旅行，然后点「整理」';
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_initSpeechAndListen());
      });
    }
  }

  @override
  void dispose() {
    unawaited(_speech.stop());
    _transcriptCtrl.dispose();
    _waveCtrl.dispose();
    _orbitCtrl.dispose();
    super.dispose();
  }

  Future<void> _initSpeechAndListen() async {
    try {
      final bool ok = await _speech.initialize(
        onError: (dynamic e) {
          if (!mounted) {
            return;
          }
          setState(() {
            _speechUnavailable = true;
            _listening = false;
            _statusHint = '语音暂不可用，可以直接编辑识别内容';
          });
        },
        onStatus: (String status) {
          if (!mounted) {
            return;
          }
          if (status == 'notListening' || status == 'done') {
            setState(() => _listening = false);
          }
        },
      );
      if (!mounted) {
        return;
      }
      if (!ok) {
        setState(() {
          _speechUnavailable = true;
          _statusHint = '麦克风不可用，请直接输入旅行描述';
        });
        return;
      }
      setState(() => _speechReady = true);
      await _startListening();
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _speechUnavailable = true;
        _statusHint = '语音暂不可用，请直接输入旅行描述';
      });
    }
  }

  Future<void> _startListening() async {
    if (!_speechReady || _speechUnavailable) {
      return;
    }
    setState(() {
      _listening = true;
      _stage = _VoiceStage.listening;
    });
    await _speech.listen(
      onResult: _onSpeechResult,
      localeId: 'zh_CN',
      listenMode: ListenMode.dictation,
      partialResults: true,
      cancelOnError: true,
      listenFor: const Duration(seconds: 60),
      pauseFor: const Duration(seconds: 2),
    );
  }

  void _onSpeechResult(SpeechRecognitionResult result) {
    if (!mounted) {
      return;
    }
    setState(() {
      _transcriptCtrl.text = result.recognizedWords;
      _transcriptCtrl.selection = TextSelection.collapsed(
        offset: _transcriptCtrl.text.length,
      );
    });
    if (result.finalResult) {
      unawaited(_finishListening());
    }
  }

  Future<void> _finishListening() async {
    if (_stage != _VoiceStage.listening) {
      return;
    }
    await _speech.stop();
    if (!mounted) {
      return;
    }
    final String text = _transcriptCtrl.text.trim();
    if (text.isEmpty) {
      AppDialogs.tip(
        context,
        '还没有识别到内容，可以说「今年5月我和妈妈去了杭州」或直接输入文字',
      );
      if (!_speechUnavailable) {
        await _startListening();
      }
      return;
    }
    setState(() {
      _listening = false;
      _stage = _VoiceStage.organizing;
      _organizeStep = 0;
    });
    await _runOrganizeAnimation(text);
  }

  Future<void> _runOrganizeAnimation(String text) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted || _stage != _VoiceStage.organizing) {
      return;
    }
    setState(() => _organizeStep = 1);

    // DeepSeek 结构化整理；失败自动回退本地规则
    final VoiceTripDraft parsed = await AiVoiceTripApi.instance.parse(
      text,
      cityCandidates: widget.cityNameOptions,
    );
    _mergeLocalParseFallback(parsed, text);
    if (!mounted || _stage != _VoiceStage.organizing) {
      return;
    }

    await _resolveDraftPlace(parsed);

    setState(() => _organizeStep = 2);

    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted || _stage != _VoiceStage.organizing) {
      return;
    }

    final TravelCity? existing = _findExistingVisited(parsed);
    if (existing != null) {
      await _promptEditExistingRecord(existing);
      return;
    }

    setState(() {
      _draft = parsed;
      _organizeStep = 3;
      _stage = _VoiceStage.confirm;
    });
  }

  TravelCity? _findExistingVisited(VoiceTripDraft draft) {
    if (!draft.hasCity) {
      return null;
    }
    return LocationService.instance.findVisitedMatch(
      name: draft.cityName!.trim(),
      adcodePrefix: draft.adcodePrefix,
    );
  }

  String _existingRecordMessage(TravelCity city) {
    final DateTime? visitDate = city.visitStartDate;
    if (visitDate != null) {
      return '「${normalizeCityDisplayName(city.name)}」已在 ${visitDate.year} 年足迹中。'
          '如需补充随感、日期或照片，请前往原有记录修改。';
    }
    return '「${normalizeCityDisplayName(city.name)}」已在足迹中。'
        '如需补充随感、日期或照片，请前往原有记录修改。';
  }

  Future<void> _promptEditExistingRecord(TravelCity existing) async {
    final bool? goEdit = await AppDialogs.confirm(
      context,
      title: '已经去过了',
      message: _existingRecordMessage(existing),
      cancelLabel: '重新描述',
      confirmLabel: '去编辑记录',
    );
    if (!mounted) {
      return;
    }
    if (goEdit == true) {
      await _openExistingRecordEditor(existing);
      return;
    }
    setState(() {
      _stage = _VoiceStage.listening;
      _organizeStep = 0;
      _draft = VoiceTripDraft(transcript: _transcriptCtrl.text.trim());
    });
  }

  Future<void> _openExistingRecordEditor(TravelCity existing) async {
    TravelCity toShow = existing;
    if (existing.id != null) {
      try {
        toShow = await LocationService.instance.fetchDetail(existing.id!);
      } catch (_) {
        // 使用列表摘要
      }
    }
    if (!mounted) {
      return;
    }
    await Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => CityDetailPage(city: toShow),
      ),
    );
  }

  void _mergeLocalParseFallback(VoiceTripDraft parsed, String text) {
    final VoiceTripDraft local = const VoiceTripParser().parse(
      text,
      cityCandidates: widget.cityNameOptions,
    );
    // 城市以 AI 为准；本地仅在 AI 完全未识别且可信时才补
    if (!parsed.hasCity &&
        VoiceTripParser.isPlausiblePlaceName(local.cityName)) {
      parsed.cityName = local.cityName;
    }
    if ((parsed.fuzzyDateLabel == null || parsed.fuzzyDateLabel!.trim().isEmpty) &&
        local.fuzzyDateLabel != null &&
        local.fuzzyDateLabel!.trim().isNotEmpty) {
      parsed.fuzzyDateLabel = local.fuzzyDateLabel;
      parsed.dateNeedsConfirm = local.dateNeedsConfirm || parsed.dateNeedsConfirm;
      parsed.startDate ??= local.startDate;
      parsed.endDate ??= local.endDate;
      parsed.durationDays ??= local.durationDays;
    }
    if ((parsed.description == null || parsed.description!.trim().isEmpty) &&
        _isReasonableDescription(local.description)) {
      parsed.description = local.description!.trim();
    }
    if (parsed.companions.isEmpty && !parsed.isSolo && local.companions.isNotEmpty) {
      parsed.companions = local.companions;
      parsed.isSolo = local.isSolo;
    }
  }

  bool _isReasonableDescription(String? raw) {
    final String text = raw?.trim() ?? '';
    if (text.length < 4) {
      return false;
    }
    if (RegExp(r'^(玩了|去了|到了|岛|天|玩了天|岛玩了天)').hasMatch(text)) {
      return false;
    }
    return true;
  }

  Future<void> _resolveDraftPlace(VoiceTripDraft parsed) async {
    final String context = parsed.transcript.trim();

    // AI 城市优先；无效时再用本地从原文提取
    String? cityToResolve = parsed.cityName?.trim();
    if (!VoiceTripParser.isPlausiblePlaceName(cityToResolve)) {
      cityToResolve = VoiceTripParser.extractMentionedPlace(context);
      if (VoiceTripParser.isPlausiblePlaceName(cityToResolve)) {
        parsed.cityName = cityToResolve;
      } else {
        parsed.cityName = null;
        parsed.cityCoordinate = null;
        parsed.adcodePrefix = null;
        parsed.cityLocationHint = null;
        return;
      }
    }
    cityToResolve = AmapPlaceSearchService.normalizePlaceQuery(
      cityToResolve!,
      contextText: context,
    );
    parsed.cityName = cityToResolve;

    final resolved = await widget.resolveCity(
      cityToResolve,
      contextText: context,
    );
    if (resolved != null) {
      parsed.cityName = resolved.displayName;
      parsed.cityCoordinate = resolved.center;
      parsed.adcodePrefix = resolved.adcodePrefix;
      parsed.cityLocationHint = resolved.locationHint;
    }
  }

  Future<void> _confirmAndLight() async {
    if (_saving) {
      return;
    }
    if (!_draft.hasCity) {
      AppDialogs.tip(context, '请先填写城市');
      return;
    }
    if (_draft.needsExactDaySelection) {
      final String hint = (_draft.fuzzyDateLabel != null &&
              _draft.fuzzyDateLabel!.trim().isNotEmpty)
          ? '当前仅识别到「${_draft.fuzzyDateLabel!.trim()}」，请选择具体到天的出行时间段'
          : '请选择具体到天的出行时间段';
      AppDialogs.tip(context, hint);
      await _editDate();
      if (!mounted || _draft.needsExactDaySelection) {
        return;
      }
    }
    LatLng? coordinate = _draft.cityCoordinate;
    String? adcode = _draft.adcodePrefix;
    String cityName = _draft.cityName!.trim();
    if (coordinate == null) {
      final resolved = await widget.resolveCity(
        cityName,
        contextText: _draft.transcript,
      );
      if (resolved == null) {
        AppDialogs.tip(
          context,
          '未找到「$cityName」。请尝试具体地名（如涠洲岛、平潭），或在地图顶部搜索',
        );
        return;
      }
      cityName = resolved.displayName;
      coordinate = resolved.center;
      adcode = resolved.adcodePrefix;
      _draft.cityLocationHint = resolved.locationHint;
    }

    final TravelCity? existing = LocationService.instance.findVisitedMatch(
      name: cityName,
      adcodePrefix: adcode,
    );
    if (existing != null) {
      await _promptEditExistingRecord(existing);
      return;
    }

    setState(() => _saving = true);
    try {
      TravelCity city = await LocationService.instance.lightVisitedWithDetails(
        name: cityName,
        coordinate: coordinate,
        adcodePrefix: adcode,
        visitStartDate: _draft.startDate,
        visitEndDate: _draft.endDate,
        thought: _draft.description,
        companions: _draft.isSolo
            ? const <String>[]
            : _draft.companions,
      );
      if (_pendingPhoto != null && city.id != null) {
        try {
          final List<int> bytes = await _pendingPhoto!.readAsBytes();
          final String mime =
              _pendingPhoto!.mimeType ?? 'image/jpeg';
          city = await LocationService.instance.uploadPhoto(
            city.id!,
            filename: _pendingPhoto!.name,
            bytes: bytes,
            mimeType: mime,
          );
        } catch (_) {
          // 点亮已成功，照片失败不阻断
        }
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(city);
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, e.message);
    } catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, '点亮失败：$e');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _editCity() async {
    final TextEditingController c =
        TextEditingController(text: _draft.cityName ?? '');
    final String? result = await AppDialogs.dialog<String>(
      context,
      title: '修改城市',
      content: CityNameAutocompleteField(
        controller: c,
        cityNames: widget.cityNameOptions,
        searchNear: _draft.cityCoordinate,
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: AppDialogs.cancelButtonStyle,
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, c.text.trim()),
          style: AppDialogs.primaryButtonStyle,
          child: const Text('确定'),
        ),
      ],
    );
    if (result == null || result.isEmpty || !mounted) {
      return;
    }
    final resolved = await widget.resolveCity(
      result,
      contextText: _draft.transcript,
    );
    setState(() {
      _draft = VoiceTripDraft(
        transcript: _draft.transcript,
        cityName: resolved?.displayName ?? result,
        cityCoordinate: resolved?.center,
        adcodePrefix: resolved?.adcodePrefix,
        cityLocationHint: resolved?.locationHint,
        startDate: _draft.startDate,
        endDate: _draft.endDate,
        fuzzyDateLabel: _draft.fuzzyDateLabel,
        durationDays: _draft.durationDays,
        companions: _draft.companions,
        isSolo: _draft.isSolo,
        description: _draft.description,
        dateNeedsConfirm: _draft.dateNeedsConfirm,
      );
    });
    final TravelCity? existing = _findExistingVisited(_draft);
    if (existing != null) {
      await _promptEditExistingRecord(existing);
    }
  }

  Future<void> _editDate() async {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime start = _draft.startDate != null
        ? DateTime(
            _draft.startDate!.year,
            _draft.startDate!.month,
            _draft.startDate!.day,
          )
        : today;
    final DateTime end = _draft.endDate != null
        ? DateTime(
            _draft.endDate!.year,
            _draft.endDate!.month,
            _draft.endDate!.day,
          )
        : start;
    final DateTimeRange? range = await TripDateRangeSheet.show(
      context,
      start: start,
      end: end.isBefore(start) ? start : end,
    );
    if (range == null || !mounted) {
      return;
    }
    final DateTime pickedStart =
        DateTime(range.start.year, range.start.month, range.start.day);
    final DateTime pickedEnd =
        DateTime(range.end.year, range.end.month, range.end.day);
    setState(() {
      _draft = _draft.copyWith(
        startDate: pickedStart,
        endDate: pickedEnd,
        clearFuzzyDate: true,
        dateNeedsConfirm: false,
        durationDays: pickedEnd.difference(pickedStart).inDays + 1,
      );
    });
  }

  Future<void> _editCompanions() async {
    final List<String>? next = await CompanionPickerSheet.show(
      context,
      initial: _draft.isSolo ? const <String>[] : _draft.companions,
    );
    if (next == null || !mounted) {
      return;
    }
    setState(() {
      _draft = _draft.copyWith(
        companions: next,
        isSolo: next.isEmpty,
      );
    });
  }

  Future<void> _editDescription() async {
    final TextEditingController c =
        TextEditingController(text: _draft.description ?? '');
    final String? result = await AppDialogs.dialog<String>(
      context,
      title: '旅行印象',
      content: TextField(
        controller: c,
        autofocus: true,
        maxLines: 4,
        decoration: const InputDecoration(
          hintText: '写下这段旅程的印象…',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: AppDialogs.cancelButtonStyle,
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, c.text.trim()),
          style: AppDialogs.primaryButtonStyle,
          child: const Text('确定'),
        ),
      ],
    );
    if (result == null || !mounted) {
      return;
    }
    setState(() {
      _draft = _draft.copyWith(description: result);
    });
  }

  Future<void> _pickPhoto() async {
    final XFile? file = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file == null || !mounted) {
      return;
    }
    setState(() => _pendingPhoto = file);
  }

  void _removeCompanion(String name) {
    final List<String> next = List<String>.of(_draft.companions)..remove(name);
    setState(() {
      _draft = _draft.copyWith(companions: next, isSolo: next.isEmpty);
    });
  }

  Future<void> _restartListening() async {
    setState(() {
      _stage = _VoiceStage.listening;
      _organizeStep = 0;
      _transcriptCtrl.clear();
      _draft = VoiceTripDraft();
      _pendingPhoto = null;
    });
    if (!_speechUnavailable) {
      await _startListening();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AiVoiceAddCityPage.pageBg,
      body: SafeArea(
        child: switch (_stage) {
          _VoiceStage.listening => _ListeningView(
              waveCtrl: _waveCtrl,
              transcriptCtrl: _transcriptCtrl,
              statusHint: _statusHint,
              listening: _listening,
              speechUnavailable: _speechUnavailable || widget.textOnly,
              onClose: () => Navigator.of(context).maybePop(),
              onFinish: _finishListening,
            ),
          _VoiceStage.organizing => _OrganizingView(
              orbitCtrl: _orbitCtrl,
              step: _organizeStep,
            ),
          _VoiceStage.confirm => _ConfirmView(
              draft: _draft,
              saving: _saving,
              pendingPhotoName: _pendingPhoto?.name,
              onBackToVoice: _restartListening,
              onEditCity: _editCity,
              onEditDate: _editDate,
              onEditCompanions: _editCompanions,
              onEditDescription: _editDescription,
              onAddCompanion: _editCompanions,
              onRemoveCompanion: _removeCompanion,
              onPickPhoto: _pickPhoto,
              onConfirm: _confirmAndLight,
            ),
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Listening
// ---------------------------------------------------------------------------

class _ListeningView extends StatelessWidget {
  const _ListeningView({
    required this.waveCtrl,
    required this.transcriptCtrl,
    required this.statusHint,
    required this.listening,
    required this.speechUnavailable,
    required this.onClose,
    required this.onFinish,
  });

  final AnimationController waveCtrl;
  final TextEditingController transcriptCtrl;
  final String statusHint;
  final bool listening;
  final bool speechUnavailable;
  final VoidCallback onClose;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Row(
            children: <Widget>[
              _CloseButton(onTap: onClose),
              const Expanded(
                child: Text(
                  'AI 旅行助手',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AiVoiceAddCityPage.navy,
                  ),
                ),
              ),
              const SizedBox(width: 40),
            ],
          ),
        ),
        const SizedBox(height: 36),
        Text(
          speechUnavailable ? '用文字描述' : '正在聆听...',
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: AiVoiceAddCityPage.navy,
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            statusHint,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AiVoiceAddCityPage.muted,
            ),
          ),
        ),
        const SizedBox(height: 36),
        AnimatedBuilder(
          animation: waveCtrl,
          builder: (BuildContext context, _) {
            return _VoiceWave(t: waveCtrl.value, active: listening || speechUnavailable);
          },
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 120),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E6EB)),
            ),
            child: Stack(
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '识别内容',
                      style: TextStyle(
                        fontSize: 12,
                        color: AiVoiceAddCityPage.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: transcriptCtrl,
                      maxLines: 4,
                      minLines: 2,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.45,
                        color: AiVoiceAddCityPage.navy,
                        fontWeight: FontWeight.w600,
                      ),
                      cursorColor: AiVoiceAddCityPage.primary,
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        hintText: speechUnavailable
                            ? '例如：今年5月我和妈妈去了杭州，玩了3天，最喜欢西湖的日落'
                            : '等待你说话…',
                        hintStyle: TextStyle(
                          color: AiVoiceAddCityPage.muted.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w400,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Icon(
                    Icons.format_quote_rounded,
                    size: 48,
                    color: const Color(0xFFE8ECF0).withValues(alpha: 0.95),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              onPressed: onFinish,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: AppTheme.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    speechUnavailable ? 'AI 帮我整理' : '结束录音',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _VoiceWave extends StatelessWidget {
  const _VoiceWave({required this.t, required this.active});

  final double t;
  final bool active;

  @override
  Widget build(BuildContext context) {
    const List<double> bases = <double>[0.35, 0.55, 0.8, 1.0, 0.75, 0.5, 0.4];
    return SizedBox(
      height: 72,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          for (int i = 0; i < bases.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            _WaveBar(
              height: 24 +
                  bases[i] *
                      40 *
                      (active ? (0.55 + 0.45 * math.sin((t + i * 0.18) * math.pi)) : 0.35),
              color: i.isEven
                  ? AiVoiceAddCityPage.navy
                  : AiVoiceAddCityPage.primary,
            ),
          ],
        ],
      ),
    );
  }
}

class _WaveBar extends StatelessWidget {
  const _WaveBar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 8,
      height: height.clamp(16, 72),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E6EB)),
          ),
          child: const Icon(Icons.close_rounded, color: Color(0xFF7A8794)),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Organizing
// ---------------------------------------------------------------------------

class _OrganizingView extends StatelessWidget {
  const _OrganizingView({
    required this.orbitCtrl,
    required this.step,
  });

  final AnimationController orbitCtrl;
  final int step;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: CustomPaint(painter: _MapDotsPainter()),
        ),
        Column(
          children: <Widget>[
            const SizedBox(height: 48),
            const Text(
              '正在整理旅程',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AiVoiceAddCityPage.navy,
              ),
            ),
            const Spacer(flex: 2),
            AnimatedBuilder(
              animation: orbitCtrl,
              builder: (BuildContext context, _) {
                return SizedBox(
                  width: 220,
                  height: 220,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFD6E8F5).withValues(alpha: 0.55),
                          border: Border.all(
                            color: const Color(0xFF9FC4DE),
                            width: 1.2,
                          ),
                        ),
                      ),
                      Transform.rotate(
                        angle: orbitCtrl.value * math.pi * 2,
                        child: SizedBox(
                          width: 200,
                          height: 200,
                          child: Stack(
                            children: const <Widget>[
                              Positioned(
                                top: 8,
                                left: 96,
                                child: _OrbitDot(color: Color(0xFFE86A4A)),
                              ),
                              Positioned(
                                bottom: 24,
                                right: 28,
                                child: _OrbitDot(color: AiVoiceAddCityPage.navy),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        width: 150,
                        height: 150,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFE8F3FB),
                        ),
                      ),
                      Container(
                        width: 108,
                        height: 108,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: Color(0x14000000),
                              blurRadius: 16,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.route_rounded,
                          size: 42,
                          color: AiVoiceAddCityPage.navy,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x0F000000),
                      blurRadius: 18,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '正在为您整理这段旅程...',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1A1C1E),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '提取地点、时间和旅行感悟',
                      style: TextStyle(
                        fontSize: 13,
                        color: AiVoiceAddCityPage.muted,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _OrganizeStep(
                      done: step >= 1,
                      active: step == 0,
                      icon: Icons.check_circle_rounded,
                      activeIcon: Icons.sync_rounded,
                      label: '语音识别完成',
                    ),
                    const SizedBox(height: 14),
                    _OrganizeStep(
                      done: step >= 2,
                      active: step == 1,
                      icon: Icons.check_circle_rounded,
                      activeIcon: Icons.sync_rounded,
                      label: step == 1 ? '生成地理坐标...' : '生成地理坐标',
                    ),
                    const SizedBox(height: 14),
                    _OrganizeStep(
                      done: step >= 3,
                      active: step == 2,
                      icon: Icons.menu_book_outlined,
                      activeIcon: Icons.menu_book_outlined,
                      label: '构建游记排版',
                      pending: step < 2,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OrbitDot extends StatelessWidget {
  const _OrbitDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _OrganizeStep extends StatelessWidget {
  const _OrganizeStep({
    required this.done,
    required this.active,
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.pending = false,
  });

  final bool done;
  final bool active;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final Color color = done
        ? const Color(0xFF1A1C1E)
        : active
            ? AiVoiceAddCityPage.primary
            : const Color(0xFFB0B8C0);
    return Row(
      children: <Widget>[
        if (active && !done)
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AiVoiceAddCityPage.primary,
            ),
          )
        else
          Icon(
            done ? Icons.check_circle_rounded : icon,
            size: 22,
            color: color,
          ),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: active || done ? FontWeight.w600 : FontWeight.w400,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _MapDotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..color = const Color(0xFFB7C9D8).withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (double y = 40; y < size.height; y += 48) {
      final ui.Path path = ui.Path();
      path.moveTo(0, y);
      for (double x = 0; x < size.width; x += 28) {
        path.lineTo(x + 14, y + math.sin(x / 40) * 6);
        path.lineTo(x + 28, y);
      }
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Confirm
// ---------------------------------------------------------------------------

class _ConfirmView extends StatelessWidget {
  const _ConfirmView({
    required this.draft,
    required this.saving,
    required this.pendingPhotoName,
    required this.onBackToVoice,
    required this.onEditCity,
    required this.onEditDate,
    required this.onEditCompanions,
    required this.onEditDescription,
    required this.onAddCompanion,
    required this.onRemoveCompanion,
    required this.onPickPhoto,
    required this.onConfirm,
  });

  final VoiceTripDraft draft;
  final bool saving;
  final String? pendingPhotoName;
  final VoidCallback onBackToVoice;
  final VoidCallback onEditCity;
  final VoidCallback onEditDate;
  final VoidCallback onEditCompanions;
  final VoidCallback onEditDescription;
  final VoidCallback onAddCompanion;
  final ValueChanged<String> onRemoveCompanion;
  final VoidCallback onPickPhoto;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final String cityLabel = draft.cityName?.trim().isNotEmpty == true
        ? draft.cityName!.trim()
        : '暂未识别';

    return Column(
      children: <Widget>[
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: onBackToVoice,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            color: AiVoiceAddCityPage.navy,
          ),
        ),
        Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(
            color: AiVoiceAddCityPage.fieldBg,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.mic_rounded,
            color: AiVoiceAddCityPage.primary,
            size: 28,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          '确认旅程信息',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AiVoiceAddCityPage.navy,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          '基于您的语音记录，我们整理了以下内容',
          style: TextStyle(
            fontSize: 13,
            color: AiVoiceAddCityPage.muted,
          ),
        ),
        const SizedBox(height: 18),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 14,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: <Widget>[
                  _ConfirmField(
                    label: '城市',
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                cityLabel,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1A1C1E),
                                ),
                              ),
                              if (draft.cityLocationHint != null &&
                                  draft.cityLocationHint!.trim().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    draft.cityLocationHint!.trim(),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AiVoiceAddCityPage.muted,
                                    ),
                                  ),
                                )
                              else if (draft.cityCoordinate == null &&
                                  draft.hasCity)
                                const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Text(
                                    '尚未定位，提交时将自动匹配',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFB8860B),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _ModifyButton(onTap: onEditCity),
                      ],
                    ),
                  ),
                  _ConfirmField(
                    label: '出行日期',
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                draft.dateDisplayLabel,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1A1C1E),
                                ),
                              ),
                              if (draft.needsExactDaySelection)
                                const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Text(
                                    '请选择具体到天的出行时间段后再提交',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFB8860B),
                                    ),
                                  ),
                                )
                              else if (draft.dateNeedsConfirm)
                                const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Text(
                                    '根据描述推测，请确认是否正确',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFB8860B),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _ModifyButton(onTap: onEditDate),
                      ],
                    ),
                  ),
                  _ConfirmField(
                    label: '同行人',
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        if (draft.isSolo && draft.companions.isEmpty)
                          const Text(
                            '独自出行',
                            style: TextStyle(
                              fontSize: 14,
                              color: AiVoiceAddCityPage.muted,
                            ),
                          )
                        else if (draft.companions.isEmpty)
                          const Text(
                            '暂未填写',
                            style: TextStyle(
                              fontSize: 14,
                              color: AiVoiceAddCityPage.muted,
                            ),
                          ),
                        for (final String name in draft.companions)
                          Chip(
                            label: Text(name),
                            deleteIcon: const Icon(Icons.close, size: 16),
                            onDeleted: () => onRemoveCompanion(name),
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: Color(0xFFD5DEE8)),
                            visualDensity: VisualDensity.compact,
                          ),
                        InkWell(
                          onTap: onAddCompanion,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AiVoiceAddCityPage.primary,
                                style: BorderStyle.solid,
                                width: 1.2,
                              ),
                            ),
                            child: const Icon(
                              Icons.add,
                              size: 18,
                              color: AiVoiceAddCityPage.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _ConfirmField(
                    label: '旅行印象',
                    child: InkWell(
                      onTap: onEditDescription,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          (draft.description == null ||
                                  draft.description!.trim().isEmpty)
                              ? '暂未填写，点击添加'
                              : draft.description!,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.45,
                            color: (draft.description == null ||
                                    draft.description!.trim().isEmpty)
                                ? AiVoiceAddCityPage.muted
                                : const Color(0xFF1A1C1E),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _ConfirmField(
                    label: '照片',
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            pendingPhotoName == null
                                ? '暂未添加'
                                : pendingPhotoName!,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AiVoiceAddCityPage.muted,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: onPickPhoto,
                          icon: const Icon(Icons.photo_camera_outlined, size: 18),
                          label: const Text('去添加'),
                          style: TextButton.styleFrom(
                            foregroundColor: AiVoiceAddCityPage.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              onPressed: saving ? null : onConfirm,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              child: saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        const Icon(Icons.location_on_rounded, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          draft.hasCity
                              ? '确认点亮$cityLabel'
                              : '请先填写城市',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfirmField extends StatelessWidget {
  const _ConfirmField({
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: AiVoiceAddCityPage.muted,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            decoration: BoxDecoration(
              color: AiVoiceAddCityPage.fieldBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _ModifyButton extends StatelessWidget {
  const _ModifyButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.edit_outlined, size: 16),
      label: const Text('修改'),
      style: TextButton.styleFrom(
        foregroundColor: AiVoiceAddCityPage.primary,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    );
  }
}
