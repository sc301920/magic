import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import '../data/city_icon_assets.dart';
import '../models/travel_city.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../utils/subscription_quota_dialogs.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/photo_viewer.dart';
import '../widgets/polaroid_photo_card.dart';
import 'travel_poster_page.dart';

/// 城市记忆详情页主题色。
class _DetailTheme {
  static const Color background = Color(0xFFF5F7FA);
  static const Color primary = Color(0xFF1A3A5C);
  static const Color primaryAccent = Color(0xFF21638D);
  static const Color onSurface = Color(0xFF191C1D);
  static const Color onSurfaceVariant = Color(0xFF41474E);
  static const Color outline = Color(0xFF71787F);
  static const Color sectionLabel = Color(0xFF9AA3AD);
  static const Color reflectionBg = Color(0xFFE8F4FC);
  static const Color companionBg = Color(0xFFDDEBF7);
  static const Color border = Color(0xFFD0D7DE);
}

const Map<String, String> _provinceNamesByPrefix = <String, String>{
  '11': '北京市', '12': '天津市', '13': '河北省', '14': '山西省', '15': '内蒙古',
  '21': '辽宁省', '22': '吉林省', '23': '黑龙江', '31': '上海市', '32': '江苏省',
  '33': '浙江省', '34': '安徽省', '35': '福建省', '36': '江西省', '37': '山东省',
  '41': '河南省', '42': '湖北省', '43': '湖南省', '44': '广东省', '45': '广西',
  '46': '海南省', '50': '重庆市', '51': '四川省', '52': '贵州省', '53': '云南省',
  '54': '西藏', '61': '陕西省', '62': '甘肃省', '63': '青海省', '64': '宁夏', '65': '新疆',
};

String _provinceLabel(String? adcodePrefix) {
  if (adcodePrefix == null || adcodePrefix.length < 2) {
    return '';
  }
  return _provinceNamesByPrefix[adcodePrefix.substring(0, 2)] ?? '';
}
DateTime _detailDateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String _detailMonthDay(DateTime d) =>
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

List<String> _parseCompanionInput(String raw) {
  return raw
      .split(RegExp(r'[、,，;；\s]+'))
      .map((String s) => s.trim())
      .where((String s) => s.isNotEmpty)
      .take(20)
      .toList();
}

class CityDetailPage extends StatefulWidget {
  const CityDetailPage({super.key, required this.city});

  final TravelCity city;

  @override
  State<CityDetailPage> createState() => _CityDetailPageState();
}

class _CityDetailPageState extends State<CityDetailPage> {
  late TravelCity _city;
  DateTime? _tripStart;
  DateTime? _tripEnd;
  late List<String> _companions;
  late String _thought;
  bool _saving = false;
  bool _uploadingPhoto = false;
  /// 从地图「添加游记」进入时尚未点亮；首次保存成功后标记，返回时交给首页弹成功窗。
  late final bool _startedAsDraft;
  bool _litDuringSession = false;

  final AuthService _auth = AuthService.instance;
  final LocationService _locations = LocationService.instance;
  final SubscriptionService _subscription = SubscriptionService.instance;
  final ImagePicker _imagePicker = ImagePicker();

  bool get _photoQuotaReached =>
      !_subscription.canAddPhoto(_city.photoItems.length);

  @override
  void initState() {
    super.initState();
    _city = widget.city;
    _startedAsDraft = !widget.city.isPersisted;
    _applyCityFields(_city);
    _loadDetailIfNeeded();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureLoggedIn());
  }

  Future<void> _ensureLoggedIn() async {
    if (_auth.isLoggedIn || !mounted) {
      return;
    }
    final bool ok = await AuthGate.requireLogin(context);
    if (!ok && mounted) {
      Navigator.of(context).pop();
    }
  }

  void _applyCityFields(TravelCity city) {
    _tripStart = city.visitStartDate == null
        ? null
        : _detailDateOnly(city.visitStartDate!);
    _tripEnd =
        city.visitEndDate == null ? _tripStart : _detailDateOnly(city.visitEndDate!);
    _companions = List<String>.from(city.companions);
    _thought = city.thought?.trim() ?? '';
  }

  Future<void> _loadDetailIfNeeded() async {
    if (!_auth.isLoggedIn || !_city.isPersisted) {
      return;
    }
    try {
      final TravelCity detailed = await _locations.fetchDetail(_city.id!);
      if (!mounted) {
        return;
      }
      setState(() {
        _city = detailed;
        _applyCityFields(_city);
      });
    } on LocationException {
      // 保留列表摘要数据
    }
  }

  Future<bool> _persistMemory({bool showSnackBar = false}) async {
    if (!await AuthGate.requireLogin(context)) {
      return false;
    }
    setState(() {
      _saving = true;
    });
    try {
      if (_city.isPersisted) {
        _city = await _locations.update(
          _city.id!,
          visitStartDate: _tripStart,
          visitEndDate: _tripEnd,
          thought: _thought,
          companions: _companions,
        );
      } else {
        _city = await _locations.create(
          name: _city.name,
          coordinate: _city.coordinate,
          status: 'visited',
          adcodePrefix: _city.adcodePrefix,
          visitStartDate: _tripStart,
          visitEndDate: _tripEnd,
          thought: _thought,
          companions: _companions,
        );
        if (_startedAsDraft) {
          _litDuringSession = true;
        }
      }
      if (mounted) {
        if (showSnackBar) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _litDuringSession && _startedAsDraft
                    ? '已点亮「${_city.name}」并保存'
                    : '已保存到云端',
              ),
            ),
          );
        }
      }
      return true;
    } on LocationException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  void _leaveDetailPage() {
    Navigator.of(context).pop<Object?>(
      _litDuringSession ? _city : null,
    );
  }

  Future<bool> _ensureMemorySaved() => _persistMemory();

  String get _dateRangeLabel {
    if (_tripStart == null && _tripEnd == null) {
      return '未设置';
    }
    final DateTime start = _tripStart ?? _tripEnd!;
    final DateTime end = _tripEnd ?? start;
    String pad(int n) => n.toString().padLeft(2, '0');
    final String startLabel =
        '${start.year}.${pad(start.month)}.${pad(start.day)}';
    if (end.year == start.year &&
        end.month == start.month &&
        end.day == start.day) {
      return startLabel;
    }
    return '$startLabel - ${pad(end.month)}.${pad(end.day)}';
  }

  int get _tripDayCount {
    if (_tripStart != null && _tripEnd != null) {
      return _tripEnd!.difference(_tripStart!).inDays + 1;
    }
    return _city.days > 0 ? _city.days : 1;
  }

  String get _provinceSubtitle {
    final String province = _provinceLabel(_city.adcodePrefix);
    if (province.isEmpty) {
      return 'CHINA';
    }
    return '$province · CHINA';
  }

  LocationPhoto? get _coverPhoto {
    for (final LocationPhoto p in _city.photoItems) {
      if (p.isCover) {
        return p;
      }
    }
    return _city.photoItems.isNotEmpty ? _city.photoItems.first : null;
  }

  void _showMoreMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('删除记录', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmDelete();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showMapPreview() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Text(
                        '${_city.name} · 地图',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _DetailMapCard(city: _city),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
  /// 详情页日期范围：中文 + 白色日历弹层。
  Future<DateTimeRange?> _openDateRangePicker(
    BuildContext pickerContext, {
    required DateTime start,
    required DateTime end,
  }) {
    return showDateRangePicker(
      context: pickerContext,
      locale: const Locale('zh', 'CN'),
      helpText: '选择出行日期',
      cancelText: '取消',
      confirmText: '确定',
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: start, end: end),
      builder: (BuildContext context, Widget? child) {
        final ThemeData base = Theme.of(context);
        return Theme(
          data: base.copyWith(
            colorScheme: base.colorScheme.copyWith(
              surface: Colors.white,
              onSurface: _DetailTheme.onSurface,
              primary: _DetailTheme.primary,
              onPrimary: Colors.white,
            ),
            dialogTheme: const DialogThemeData(
              backgroundColor: Colors.white,
            ),
            datePickerTheme: DatePickerThemeData(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              rangeSelectionBackgroundColor:
                  _DetailTheme.primary.withOpacity(0.18),
              rangeSelectionOverlayColor: WidgetStateProperty.all<Color>(
                _DetailTheme.primary.withOpacity(0.08),
              ),
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }

  Future<void> _editCompanions() async {
    final List<String>? next = await showDialog<List<String>>(
      context: context,
      builder: (BuildContext ctx) {
        final List<String> draft =
            _companions.isEmpty ? <String>[''] : List<String>.from(_companions);
        return StatefulBuilder(
          builder:
              (BuildContext context, void Function(void Function()) setModal) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.dialogRadius),
              ),
              title: const Text('编辑同行人'),
              content: SizedBox(
                width: double.maxFinite,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (int i = 0; i < draft.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: TextFormField(
                                    initialValue: draft[i],
                                    decoration: InputDecoration(
                                      labelText: '同行人 ${i + 1}',
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onChanged: (String v) => draft[i] = v,
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    setModal(() {
                                      draft.removeAt(i);
                                      if (draft.isEmpty) {
                                        draft.add('');
                                      }
                                    });
                                  },
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: '删除',
                                ),
                              ],
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () {
                              setModal(() {
                                draft.add('');
                              });
                            },
                            icon: const Icon(Icons.add),
                            label: const Text('新增同行人'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: AppDialogs.cancelButtonStyle,
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () {
                    final List<String> cleaned = draft
                        .map((String s) => s.trim())
                        .where((String s) => s.isNotEmpty)
                        .toList();
                    Navigator.pop(ctx, cleaned);
                  },
                  style: AppDialogs.primaryButtonStyle,
                  child: const Text('确定'),
                ),
              ],
            );
          },
        );
      },
    );
    if (next != null && mounted) {
      setState(() {
        _companions = next;
      });
      await _persistMemory();
    }
  }

  Future<void> _editThought() async {
    final TextEditingController c = TextEditingController(text: _thought);
    final bool? ok = await AppDialogs.dialog<bool>(
      context,
      title: '编辑旅行随感',
      content: SizedBox(
        width: double.maxFinite,
        child: TextField(
          controller: c,
          maxLines: 6,
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          autofocus: true,
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          style: AppDialogs.cancelButtonStyle,
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: AppDialogs.primaryButtonStyle,
          child: const Text('确定'),
        ),
      ],
    );
    if (ok == true && mounted) {
      setState(() {
        _thought = c.text.trim();
      });
      await _persistMemory();
    }
    c.dispose();
  }

  void _openTripEditorSheet() {
    final TextEditingController companionsCtrl =
        TextEditingController(text: _companions.join('、'));
    final TextEditingController thoughtCtrl =
        TextEditingController(text: _thought);
    DateTime sheetEnd =
        _tripEnd ?? _tripStart ?? _detailDateOnly(DateTime.now());
    DateTime sheetStart = _tripStart ?? sheetEnd;

    AppDialogs.sheet<void>(
      context,
      title: '编辑行程',
      icon: Icons.edit_calendar_outlined,
      child: StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setModal) {
          Future<void> pick() async {
            final DateTimeRange? picked = await _openDateRangePicker(
              ctx,
              start: sheetStart,
              end: sheetEnd,
            );
            if (picked != null) {
              setModal(() {
                sheetStart = _detailDateOnly(picked.start);
                sheetEnd = _detailDateOnly(picked.end);
                if (sheetEnd.isBefore(sheetStart)) {
                  final DateTime t = sheetStart;
                  sheetStart = sheetEnd;
                  sheetEnd = t;
                }
              });
            }
          }

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('出行日期'),
                  subtitle: Text(
                    '${_detailMonthDay(sheetStart)}至${_detailMonthDay(sheetEnd)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.primary,
                    ),
                  ),
                  trailing: IconButton(
                    onPressed: pick,
                    tooltip: '修改日期',
                    style: IconButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.edit_calendar_outlined),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: companionsCtrl,
                  decoration: InputDecoration(
                    labelText: '同行人',
                    hintText: '顿号或逗号分隔，如：王、李、张',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: thoughtCtrl,
                  maxLines: 5,
                  decoration: InputDecoration(
                    labelText: '旅行随感',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      footer: FilledButton(
        onPressed: _saving
            ? null
            : () async {
                final List<String> next =
                    _parseCompanionInput(companionsCtrl.text);
                setState(() {
                  _tripStart = sheetStart;
                  _tripEnd = sheetEnd;
                  _companions = next;
                  _thought = thoughtCtrl.text.trim();
                });
                final bool saved =
                    await _persistMemory(showSnackBar: true);
                if (saved && context.mounted) {
                  Navigator.pop(context);
                }
              },
        style: AppDialogs.primaryButtonStyle.copyWith(
          minimumSize: const WidgetStatePropertyAll<Size>(
            Size.fromHeight(48),
          ),
        ),
        child: Text(_saving ? '保存中…' : '保存'),
      ),
    ).whenComplete(() {
      companionsCtrl.dispose();
      thoughtCtrl.dispose();
    });
  }

  Future<void> _confirmDelete() async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    final bool? ok = await AppDialogs.confirm(
      context,
      title: '删除此条记忆？',
      message: '将移除「${_city.name}」及相关旅行记录。',
      confirmLabel: '删除',
      destructive: true,
    );
    if (ok == true && mounted) {
      if (_city.isPersisted) {
        try {
          await _locations.delete(_city.id!);
        } on LocationException catch (e) {
          if (!mounted) {
            return;
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.message)),
          );
          return;
        }
      }
      if (!mounted) {
        return;
      }
      Navigator.pop(context, null);
    }
  }

  void _onGeneratePoster() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => TravelPosterPage(
          cityName: _city.name,
          cityCoordinate: _city.coordinate,
          dateRangeLabel: _dateRangeLabel,
          thought: _thought,
          photos: _city.photoItems,
          companions: _companions,
          visitDate: _city.visitStartDate,
          accessToken: _auth.accessToken,
        ),
      ),
    );
  }

  Future<void> _openPhotoViewer(LocationPhoto photo) async {
    await PhotoViewerPage.open(
      context,
      photo: photo,
      accessToken: _auth.accessToken,
      onDelete: () => _deletePhoto(photo),
    );
  }

  Future<void> _deletePhoto(LocationPhoto photo) async {
    if (_city.id == null) {
      return;
    }
    try {
      final TravelCity updated =
          await _locations.deletePhoto(_city.id!, photo.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _city = updated;
        _applyCityFields(_city);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('照片已删除')),
      );
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _pickAndUploadPhoto() async {
    if (_photoQuotaReached) {
      await SubscriptionQuotaDialogs.showPhotoLimitExceeded(context);
      return;
    }
    final XFile? picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
    );
    if (picked == null) {
      return;
    }
    final bool saved = await _ensureMemorySaved();
    if (!saved || _city.id == null || !mounted) {
      return;
    }
    setState(() {
      _uploadingPhoto = true;
    });
    try {
      final List<int> bytes = await picked.readAsBytes();
      final TravelCity updated = await _locations.uploadPhoto(
        _city.id!,
        filename: picked.name,
        bytes: bytes,
        mimeType: picked.mimeType ?? _guessImageMimeType(picked.name),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _city = updated;
        _applyCityFields(_city);
      });
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      if (e.isQuotaExceeded) {
        await SubscriptionQuotaDialogs.showPhotoLimitExceeded(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploadingPhoto = false;
        });
      }
    }
  }

  String _guessImageMimeType(String filename) {
    final String lower = filename.toLowerCase();
    if (lower.endsWith('.png')) {
      return 'image/png';
    }
    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }
    if (lower.endsWith('.heic')) {
      return 'image/heic';
    }
    return 'image/jpeg';
  }

  static const double _heroCardOverlap = 40;

  Widget _buildHeroSection({
    required LocationPhoto? cover,
    required String? token,
    required double heroHeight,
  }) {
    return SizedBox(
      height: heroHeight,
      width: double.infinity,
      child: _DetailHeroImage(
        cityName: _city.name,
        cover: cover,
        accessToken: token,
      ),
    );
  }

  Widget _buildDetailContent({
    required String? token,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(32),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _DetailSummaryHeader(
              cityName: _city.name,
              provinceLine: _provinceSubtitle,
              dateRange: _dateRangeLabel,
              dayCount: _tripDayCount,
            ),
            const SizedBox(height: 32),
            const _DetailSectionLabel(
              title: '同行人',
              subtitle: 'COMPANIONS',
            ),
            const SizedBox(height: 14),
            _DetailCompanionPills(
              names: _companions,
              onAdd: _editCompanions,
              onTap: _editCompanions,
            ),
            const SizedBox(height: 32),
            const _DetailSectionLabel(
              title: '旅行随感',
              subtitle: 'REFLECTIONS',
            ),
            const SizedBox(height: 14),
            _DetailReflectionBox(
              thought: _thought,
              onEdit: _editThought,
            ),
            const SizedBox(height: 32),
            _DetailSectionLabel(
              title: '精彩瞬间',
              subtitle: 'MOMENTS',
              trailing: '${_city.photoItems.length} PHOTOS',
            ),
            const SizedBox(height: 14),
            _DetailMomentsGrid(
              photos: _city.photoItems,
              accessToken: token,
              uploading: _uploadingPhoto,
              onAdd: _pickAndUploadPhoto,
              onPhotoTap: _openPhotoViewer,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final LocationPhoto? cover = _coverPhoto;
    final String? token = _auth.accessToken;
    final double heroHeight =
        (MediaQuery.sizeOf(context).width * 0.42).clamp(180.0, 220.0);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          return;
        }
        _leaveDetailPage();
      },
      child: Scaffold(
        backgroundColor: _DetailTheme.background,
        body: Column(
          children: <Widget>[
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 100),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: heroHeight,
                          child: _buildHeroSection(
                            cover: cover,
                            token: token,
                            heroHeight: heroHeight,
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            SizedBox(height: heroHeight - _heroCardOverlap),
                            _buildDetailContent(token: token),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: padding.top + 10,
                    left: 20,
                    right: 20,
                    child: _DetailOverlayAppBar(
                      title: '${_city.name}旅行记录',
                      onBack: _leaveDetailPage,
                      onMore: _showMoreMenu,
                    ),
                  ),
                  Positioned(
                    right: 20,
                    bottom: 12,
                    child: _DetailMapFab(onTap: _showMapPreview),
                  ),
                ],
              ),
            ),
            _DetailTripActionBar(
              onPoster: _onGeneratePoster,
              onEdit: _openTripEditorSheet,
            ),
          ],
        ),
      ),
    );
  }
}

/// 顶部 Hero 封面图。
class _DetailHeroImage extends StatelessWidget {
  const _DetailHeroImage({
    required this.cityName,
    required this.cover,
    required this.accessToken,
  });

  final String cityName;
  final LocationPhoto? cover;
  final String? accessToken;

  @override
  Widget build(BuildContext context) {
    final String? assetPath = cityIconAssetPathForName(cityName);

    Widget background;
    if (cover != null) {
      background = Image.network(
        ApiConfig.uri(cover!.url).toString(),
        fit: BoxFit.cover,
        alignment: Alignment.center,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        headers: <String, String>{
          if (accessToken != null && accessToken!.isNotEmpty)
            'Authorization': 'Bearer $accessToken',
        },
        errorBuilder: (_, __, ___) => _assetHeroBackground(assetPath),
      );
    } else if (assetPath != null) {
      background = _assetHeroBackground(assetPath);
    } else {
      background = const ColoredBox(
        color: Color(0xFF90CAF9),
        child: Center(
          child: Icon(
            Icons.landscape_outlined,
            size: 72,
            color: Color(0x661A3A5C),
          ),
        ),
      );
    }

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(child: background),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Colors.black.withValues(alpha: 0.18),
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.06),
                ],
                stops: const <double>[0, 0.45, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _assetHeroBackground(String? assetPath) {
    if (assetPath == null) {
      return const ColoredBox(color: Color(0xFF90CAF9));
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(assetPath),
          fit: BoxFit.cover,
          alignment: Alignment.center,
        ),
      ),
    );
  }
}

/// 半透明浮动导航胶囊（毛玻璃白底）。
class _DetailOverlayAppBar extends StatelessWidget {
  const _DetailOverlayAppBar({
    required this.title,
    required this.onBack,
    required this.onMore,
  });

  final String title;
  final VoidCallback onBack;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Material(
          color: Colors.transparent,
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.9),
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                IconButton(
                  onPressed: onBack,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: _DetailTheme.primary,
                  ),
                ),
                Expanded(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _DetailTheme.primary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onMore,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.more_horiz,
                    color: _DetailTheme.primary,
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

class _DetailSummaryHeader extends StatelessWidget {
  const _DetailSummaryHeader({
    required this.cityName,
    required this.provinceLine,
    required this.dateRange,
    required this.dayCount,
  });

  final String cityName;
  final String provinceLine;
  final String dateRange;
  final int dayCount;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                cityName,
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  color: _DetailTheme.primary,
                  height: 1.05,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                provinceLine,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: _DetailTheme.sectionLabel,
                ),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              dateRange,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _DetailTheme.primaryAccent,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$dayCount DAYS TRIP',
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
                color: _DetailTheme.sectionLabel,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DetailSectionLabel extends StatelessWidget {
  const _DetailSectionLabel({
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Text(
          '$title / $subtitle',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: _DetailTheme.sectionLabel,
          ),
        ),
        const Spacer(),
        if (trailing != null)
          Text(
            trailing!,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: _DetailTheme.primaryAccent,
            ),
          ),
      ],
    );
  }
}

class _DetailCompanionPills extends StatelessWidget {
  const _DetailCompanionPills({
    required this.names,
    required this.onAdd,
    required this.onTap,
  });

  final List<String> names;
  final VoidCallback onAdd;
  final VoidCallback onTap;

  static const List<Color> _avatarColors = <Color>[
    Color(0xFFB6CDAF),
    Color(0xFF93CDFC),
    Color(0xFFEADDFF),
    Color(0xFFFFE0B2),
  ];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: <Widget>[
        for (int i = 0; i < names.length; i++)
          _CompanionPill(
            name: names[i],
            color: _avatarColors[i % _avatarColors.length],
            onTap: onTap,
          ),
        _AddCompanionButton(onTap: onAdd),
      ],
    );
  }
}

class _CompanionPill extends StatelessWidget {
  const _CompanionPill({
    required this.name,
    required this.color,
    required this.onTap,
  });

  final String name;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.fromLTRB(5, 5, 16, 5),
          decoration: BoxDecoration(
            color: _DetailTheme.companionBg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  _initial(name),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _DetailTheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _DetailTheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _initial(String name) {
    if (name.isEmpty) {
      return '?';
    }
    final Iterator<int> it = name.runes.iterator;
    if (!it.moveNext()) {
      return '?';
    }
    return String.fromCharCode(it.current);
  }
}

class _AddCompanionButton extends StatelessWidget {
  const _AddCompanionButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: CustomPaint(
          painter: _DashedCirclePainter(
            color: _DetailTheme.sectionLabel.withValues(alpha: 0.65),
          ),
          child: const SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              Icons.add,
              size: 20,
              color: _DetailTheme.sectionLabel,
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  _DashedCirclePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const double dash = 4;
    const double gap = 3;
    final Path path = Path()
      ..addOval(Rect.fromLTWH(1, 1, size.width - 2, size.height - 2));
    for (final ui.PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double next = distance + dash;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0, metric.length)),
          paint,
        );
        distance = next + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _DetailReflectionBox extends StatelessWidget {
  const _DetailReflectionBox({
    required this.thought,
    required this.onEdit,
  });

  final String thought;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final bool empty = thought.isEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
          decoration: BoxDecoration(
            color: _DetailTheme.reflectionBg,
            borderRadius: BorderRadius.circular(18),
          ),
          child: empty
              ? Text(
                  '写下你的旅行随感…',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.7,
                    color: _DetailTheme.sectionLabel,
                  ),
                )
              : Stack(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        thought,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.75,
                          fontStyle: FontStyle.italic,
                          color: _DetailTheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 0,
                      top: -6,
                      child: Text(
                        '\u201C',
                        style: TextStyle(
                          fontSize: 40,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF90CAF9),
                        ),
                      ),
                    ),
                    const Positioned(
                      right: 0,
                      bottom: -14,
                      child: Text(
                        '\u201D',
                        style: TextStyle(
                          fontSize: 40,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF90CAF9),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// 不对称照片网格：左高右两格 + 底部宽图。
class _DetailMomentsGrid extends StatelessWidget {
  const _DetailMomentsGrid({
    required this.photos,
    required this.accessToken,
    required this.uploading,
    required this.onAdd,
    required this.onPhotoTap,
  });

  final List<LocationPhoto> photos;
  final String? accessToken;
  final bool uploading;
  final VoidCallback onAdd;
  final void Function(LocationPhoto photo) onPhotoTap;

  @override
  Widget build(BuildContext context) {
    const double gap = 8;
    const double radius = 16;

    if (photos.isEmpty) {
      return AspectRatio(
        aspectRatio: 1.35,
        child: _PhotoAddTile(
          uploading: uploading,
          onTap: onAdd,
          radius: radius,
        ),
      );
    }

    final List<LocationPhoto> shown = photos.take(4).toList();
    final LocationPhoto? left = shown.isNotEmpty ? shown[0] : null;
    final LocationPhoto? topRight = shown.length > 1 ? shown[1] : null;
    final LocationPhoto? bottomRight = shown.length > 2 ? shown[2] : null;
    final LocationPhoto? bottomWide = shown.length > 3 ? shown[3] : null;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double totalW = constraints.maxWidth;
        final double leftW = totalW * 11 / 21;
        final double rightW = totalW - gap - leftW;
        final double leftH = leftW / 0.68;
        final double rightCellH = (leftH - gap) / 2;

        Widget photoBox(
          LocationPhoto? photo, {
          required double width,
          required double height,
        }) {
          if (photo == null) {
            return SizedBox(
              width: width,
              height: height,
              child: _PhotoAddTile(
                uploading: uploading,
                onTap: onAdd,
                radius: radius,
              ),
            );
          }
          return SizedBox(
            width: width,
            height: height,
            child: _PhotoTile(
              photo: photo,
              accessToken: accessToken,
              onTap: () => onPhotoTap(photo),
              radius: radius,
            ),
          );
        }

        return Column(
          children: <Widget>[
            SizedBox(
              height: leftH,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  photoBox(left, width: leftW, height: leftH),
                  const SizedBox(width: gap),
                  Column(
                    children: <Widget>[
                      photoBox(
                        topRight,
                        width: rightW,
                        height: rightCellH,
                      ),
                      const SizedBox(height: gap),
                      photoBox(
                        bottomRight,
                        width: rightW,
                        height: rightCellH,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (bottomWide != null || photos.length <= 3) ...<Widget>[
              const SizedBox(height: gap),
              SizedBox(
                width: totalW,
                height: totalW / 2.15,
                child: bottomWide != null
                    ? _PhotoTile(
                        photo: bottomWide,
                        accessToken: accessToken,
                        onTap: () => onPhotoTap(bottomWide),
                        radius: radius,
                      )
                    : _PhotoAddTile(
                        uploading: uploading,
                        onTap: onAdd,
                        radius: radius,
                      ),
              ),
            ],
            if (photos.length > 4)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  '还有 ${photos.length - 4} 张照片',
                  style: const TextStyle(
                    fontSize: 13,
                    color: _DetailTheme.sectionLabel,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DetailMapFab extends StatelessWidget {
  const _DetailMapFab({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: const SizedBox(
          width: 56,
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                Icons.map_outlined,
                size: 20,
                color: _DetailTheme.primaryAccent,
              ),
              SizedBox(height: 2),
              Text(
                'MAP',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: _DetailTheme.primaryAccent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 底部操作栏：生成海报 + 编辑记录。
class _DetailTripActionBar extends StatelessWidget {
  const _DetailTripActionBar({
    required this.onPoster,
    required this.onEdit,
  });

  final VoidCallback onPoster;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _DetailTheme.background,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.icon(
                  onPressed: onPoster,
                  style: FilledButton.styleFrom(
                    backgroundColor: _DetailTheme.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(54),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.ios_share_outlined, size: 20),
                  label: const Text(
                    '生成海报',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEdit,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _DetailTheme.primaryAccent,
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: _DetailTheme.primaryAccent.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  label: const Text(
                    '编辑记录',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailMapCard extends StatelessWidget {
  const _DetailMapCard({required this.city});

  final TravelCity city;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _DetailTheme.reflectionBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _DetailTheme.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Center(
            child: Icon(
              Icons.map_outlined,
              size: 96,
              color: _DetailTheme.primary.withOpacity(0.15),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.location_on, color: _DetailTheme.primary, size: 32),
                const SizedBox(height: 4),
                Text(
                  city.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _DetailTheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.photo,
    required this.accessToken,
    required this.onTap,
    this.radius = 10,
  });

  final LocationPhoto photo;
  final String? accessToken;
  final VoidCallback onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final String url = ApiConfig.uri(photo.url).toString();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Image.network(
            url,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            headers: <String, String>{
              if (accessToken != null && accessToken!.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
            errorBuilder: (_, __, ___) => const PolaroidPhotoCard(
              color: Color(0xFF7A9EB5),
              iconSize: 28,
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoAddTile extends StatelessWidget {
  const _PhotoAddTile({
    required this.uploading,
    required this.onTap,
    this.radius = 10,
  });

  final bool uploading;
  final VoidCallback onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: uploading ? null : onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Ink(
          decoration: BoxDecoration(
            color: const Color(0xFFF3F5F7),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: _DetailTheme.border),
          ),
          child: Center(
            child: uploading
                ? const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 28,
                        color: _DetailTheme.outline.withOpacity(0.75),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '添加照片',
                        style: TextStyle(
                          fontSize: 13,
                          color: _DetailTheme.outline.withOpacity(0.85),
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
