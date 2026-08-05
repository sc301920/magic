import 'dart:async';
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
import '../utils/companion_history_prefs.dart';
import '../utils/subscription_quota_dialogs.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/companion_picker_sheet.dart';
import '../widgets/photo_viewer.dart';
import '../widgets/polaroid_photo_card.dart';
import '../widgets/trip_date_range_sheet.dart';
import 'travel_poster_page.dart';

/// 城市记忆详情页主题色（对齐设计稿）。
class _DetailTheme {
  static const Color background = Color(0xFFFFFFFF);
  static const Color primary = Color(0xFF1A3A5C);
  static const Color primaryAccent = Color(0xFF21638D);
  static const Color onSurface = Color(0xFF191C1D);
  static const Color onSurfaceVariant = Color(0xFF5A6570);
  static const Color outline = Color(0xFFE8ECF0);
  static const Color sectionLabel = Color(0xFF9AA3AD);
  static const Color reflectionBg = Color(0xFFF0F7FC);
  static const Color companionBg = Color(0xFFDDEBF7);
  static const Color border = Color(0xFFE6EAF0);
  static const Color pageBg = Color(0xFFF7F9FC);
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
  late final TextEditingController _thoughtController;
  final FocusNode _thoughtFocusNode = FocusNode();
  bool _saving = false;
  bool _uploadingPhoto = false;
  bool _momentsEditing = false;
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
    _thoughtController = TextEditingController();
    _thoughtFocusNode.addListener(_onThoughtFocusChanged);
    _subscription.addListener(_onSubscriptionChanged);
    _applyCityFields(_city);
    _loadDetailIfNeeded();
    unawaited(_subscription.refreshFromServer());
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureLoggedIn());
  }

  @override
  void dispose() {
    _subscription.removeListener(_onSubscriptionChanged);
    _thoughtFocusNode.removeListener(_onThoughtFocusChanged);
    _thoughtFocusNode.dispose();
    _thoughtController.dispose();
    super.dispose();
  }

  void _onSubscriptionChanged() {
    if (mounted) {
      setState(() {});
    }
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
    if (!_thoughtFocusNode.hasFocus && _thoughtController.text != _thought) {
      _thoughtController.text = _thought;
    }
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

  Future<bool> _persistMemory({bool showTip = false}) async {
    if (!await AuthGate.requireLogin(context)) {
      return false;
    }
    final String submittedThought = _thought;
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
        _applyCityFields(_city);
        final bool filtered = submittedThought.isNotEmpty &&
            _thought != submittedThought;
        if (filtered) {
          AppDialogs.tip(context, '随感中的敏感词已自动过滤');
        } else if (showTip) {
          AppDialogs.tip(
            context,
            _litDuringSession && _startedAsDraft
                ? '已点亮「${_city.name}」并保存'
                : '已保存到云端',
          );
        }
      }
      return true;
    } on LocationException catch (e) {
      if (mounted) {
        AppDialogs.tip(context, e.message);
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

  /// 「第 N 座点亮城市」序号。
  int get _litOrder {
    final List<TravelCity> visited = _locations.visited;
    if (_city.id != null) {
      final int byId =
          visited.indexWhere((TravelCity c) => c.id == _city.id);
      if (byId >= 0) {
        return byId + 1;
      }
    }
    final int byName =
        visited.indexWhere((TravelCity c) => c.name == _city.name);
    if (byName >= 0) {
      return byName + 1;
    }
    return visited.length + 1;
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
  /// 详情页日期范围：设计稿底部弹层。
  Future<DateTimeRange?> _openDateRangePicker(
    BuildContext pickerContext, {
    required DateTime start,
    required DateTime end,
  }) {
    return TripDateRangeSheet.show(
      pickerContext,
      start: start,
      end: end,
    );
  }

  Future<void> _editCompanions() async {
    final List<String>? next = await CompanionPickerSheet.show(
      context,
      initial: _companions,
    );
    if (next != null && mounted) {
      setState(() {
        _companions = next;
      });
      await _persistMemory();
    }
  }

  void _onThoughtFocusChanged() {
    if (!_thoughtFocusNode.hasFocus) {
      unawaited(_commitThought());
    }
  }

  Future<void> _commitThought() async {
    final String next = _thoughtController.text.trim();
    if (next == _thought) {
      return;
    }
    setState(() {
      _thought = next;
    });
    await _persistMemory();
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
                  _thoughtController.text = _thought;
                });
                if (next.isNotEmpty) {
                  await CompanionHistoryPrefs.remember(next);
                }
                final bool saved =
                    await _persistMemory(showTip: true);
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
          AppDialogs.tip(context, e.message);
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
      onDelete: _momentsEditing ? () => _deletePhoto(photo) : null,
    );
  }

  Future<void> _deletePhoto(LocationPhoto photo) async {
    if (_city.id == null) {
      return;
    }
    final bool? ok = await AppDialogs.confirm(
      context,
      title: '删除照片？',
      message: '删除后无法恢复。',
      confirmLabel: '删除',
      destructive: true,
    );
    if (ok != true || !mounted) {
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
      AppDialogs.tip(context, '照片已删除');
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, e.message);
    }
  }

  Future<void> _replacePhoto(LocationPhoto photo) async {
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
      final String mime =
          picked.mimeType ?? _guessImageMimeType(picked.name);
      // 先删后传，避免额度已满时无法替换
      await _locations.deletePhoto(_city.id!, photo.id);
      final TravelCity updated = await _locations.uploadPhoto(
        _city.id!,
        filename: picked.name,
        bytes: bytes,
        mimeType: mime,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _city = updated;
        _applyCityFields(_city);
      });
      AppDialogs.tip(context, '照片已更换');
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      if (e.isQuotaExceeded) {
        await SubscriptionQuotaDialogs.showPhotoLimitExceeded(context);
      } else {
        AppDialogs.tip(context, e.message);
      }
      // 删除成功但上传失败时刷新详情，避免本地与云端不一致
      try {
        if (_city.id != null) {
          final TravelCity refreshed = await _locations.fetchDetail(_city.id!);
          if (mounted) {
            setState(() {
              _city = refreshed;
              _applyCityFields(_city);
            });
          }
        }
      } catch (_) {}
    } finally {
      if (mounted) {
        setState(() {
          _uploadingPhoto = false;
        });
      }
    }
  }

  Future<void> _onMomentPhotoTap(LocationPhoto photo) async {
    if (photo.isBlocked) {
      await _appealBlockedPhoto(photo);
      return;
    }
    if (photo.isPending) {
      AppDialogs.tip(context, '照片审核中，通过后可查看');
      return;
    }
    if (!_momentsEditing) {
      await _openPhotoViewer(photo);
      return;
    }
    await _replacePhoto(photo);
  }

  Future<void> _appealBlockedPhoto(LocationPhoto photo) async {
    final bool? confirm = await AppDialogs.confirm(
      context,
      title: '提交人工复审',
      message: photo.moderationReason?.isNotEmpty == true
          ? '${photo.moderationReason}\n\n是否申请人工复审？'
          : '该照片未通过安全审核。是否申请人工复审？',
      confirmLabel: '提交复审',
    );
    if (confirm != true || _city.id == null || !mounted) {
      return;
    }
    try {
      final TravelCity updated = await _locations.appealPhoto(
        locationId: _city.id!,
        photoId: photo.id,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _city = updated;
        _applyCityFields(_city);
      });
      AppDialogs.tip(context, '已提交人工复审，请耐心等待');
    } on LocationException catch (e) {
      if (mounted) {
        AppDialogs.tip(context, e.message);
      }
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
      final LocationPhoto? latest = updated.photoItems.isEmpty
          ? null
          : (List<LocationPhoto>.from(updated.photoItems)
                ..sort((LocationPhoto a, LocationPhoto b) =>
                    b.sortOrder.compareTo(a.sortOrder)))
              .first;
      if (latest != null) {
        if (latest.isBlocked) {
          AppDialogs.tip(context, '照片未通过审核，点击可申请人工复审');
        } else if (latest.isPending) {
          AppDialogs.tip(context, '照片审核中，通过后将自动展示');
        }
      }
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      if (e.isQuotaExceeded) {
        await SubscriptionQuotaDialogs.showPhotoLimitExceeded(context);
      } else {
        AppDialogs.tip(context, e.message);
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
    required double heroHeight,
  }) {
    return SizedBox(
      height: heroHeight,
      width: double.infinity,
      child: _DetailHeroImage(cityName: _city.name),
    );
  }

  Widget _buildDetailContent({
    required String? token,
  }) {
    return Container(
      decoration: const BoxDecoration(
        color: _DetailTheme.background,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(28),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _DetailTitleHeader(
              cityName: _city.name,
              provinceLine: _provinceSubtitle,
              litOrder: _litOrder,
            ),
            const SizedBox(height: 22),
            const Divider(height: 1, thickness: 1, color: _DetailTheme.outline),
            const SizedBox(height: 22),
            _DetailDateBlock(
              dateLabel: _dateRangeLabel,
              dayCount: _tripDayCount,
              onTap: _pickTripDatesQuick,
            ),
            const SizedBox(height: 22),
            _DetailCompanionsBlock(
              names: _companions,
              onEdit: _editCompanions,
            ),
            const SizedBox(height: 28),
            const _DetailSectionLabel(
              title: '旅行随感',
              subtitle: 'REFLECTIONS',
            ),
            const SizedBox(height: 12),
            _DetailReflectionBox(
              controller: _thoughtController,
              focusNode: _thoughtFocusNode,
            ),
            const SizedBox(height: 28),
            _DetailSectionLabel(
              title: '精彩瞬间',
              subtitle: 'MOMENTS',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    _subscription.formatPhotoQuota(_city.photoItems.length),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: _DetailTheme.primaryAccent,
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _momentsEditing = !_momentsEditing;
                      });
                    },
                    tooltip: _momentsEditing ? '完成编辑' : '编辑照片',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: Icon(
                      _momentsEditing
                          ? Icons.check_rounded
                          : Icons.edit_outlined,
                      size: 18,
                      color: _momentsEditing
                          ? _DetailTheme.primary
                          : _DetailTheme.primaryAccent,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _DetailMomentsGrid(
              photos: _city.photoItems,
              accessToken: token,
              uploading: _uploadingPhoto,
              editing: _momentsEditing,
              quotaReached: _photoQuotaReached,
              photoLimit: _subscription.maxPhotosPerLocation,
              onAdd: _pickAndUploadPhoto,
              onQuotaReached: () {
                unawaited(
                  SubscriptionQuotaDialogs.showPhotoLimitExceeded(context),
                );
              },
              onPhotoTap: _onMomentPhotoTap,
              onDelete: _deletePhoto,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTripDatesQuick() async {
    final DateTime now = DateTime.now();
    final DateTime start = _tripStart ?? now;
    final DateTime end = _tripEnd ?? start;
    final DateTimeRange? range = await _openDateRangePicker(
      context,
      start: start,
      end: end,
    );
    if (range == null || !mounted) {
      return;
    }
    setState(() {
      _tripStart = _detailDateOnly(range.start);
      _tripEnd = _detailDateOnly(range.end);
    });
    await _persistMemory();
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets padding = MediaQuery.paddingOf(context);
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
        body: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 96),
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: heroHeight,
                    child: _buildHeroSection(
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
              left: 16,
              right: 16,
              child: _DetailOverlayAppBar(
                title: '${_city.name}旅行记录',
                onBack: _leaveDetailPage,
                onMore: _showMoreMenu,
              ),
            ),
            Positioned(
              right: 20,
              bottom: padding.bottom + 20,
              child: Material(
                color: _DetailTheme.primary,
                elevation: 6,
                shadowColor: Colors.black.withValues(alpha: 0.25),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _onGeneratePoster,
                  child: const SizedBox(
                    width: 56,
                    height: 56,
                    child: Icon(
                      Icons.ios_share_outlined,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 顶部城市主图：本地城市图标，无则占位。
class _DetailHeroImage extends StatelessWidget {
  const _DetailHeroImage({required this.cityName});

  final String cityName;

  @override
  Widget build(BuildContext context) {
    final String? assetPath = cityIconAssetPathForName(cityName);

    final Widget background = assetPath != null
        ? DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage(assetPath),
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
            ),
          )
        : const ColoredBox(
            color: Color(0xFF90CAF9),
            child: Center(
              child: Icon(
                Icons.landscape_outlined,
                size: 72,
                color: Color(0x661A3A5C),
              ),
            ),
          );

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
}

/// 浮在主图上的半透明导航条。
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

/// 顶部标题：城市名 + 点亮序号。
class _DetailTitleHeader extends StatelessWidget {
  const _DetailTitleHeader({
    required this.cityName,
    required this.provinceLine,
    required this.litOrder,
  });

  final String cityName;
  final String provinceLine;
  final int litOrder;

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
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: _DetailTheme.primary,
                  height: 1.05,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                provinceLine,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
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
              '第 $litOrder 座',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _DetailTheme.primaryAccent,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              '点亮城市',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: _DetailTheme.sectionLabel,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DetailDateBlock extends StatelessWidget {
  const _DetailDateBlock({
    required this.dateLabel,
    required this.dayCount,
    required this.onTap,
  });

  final String dateLabel;
  final int dayCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool unset = dateLabel == '未设置';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              '出行日期 / DATE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: _DetailTheme.sectionLabel,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              unset ? '点击设置' : dateLabel,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: unset ? _DetailTheme.sectionLabel : _DetailTheme.primary,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$dayCount DAYS TRIP',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: _DetailTheme.sectionLabel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailCompanionsBlock extends StatelessWidget {
  const _DetailCompanionsBlock({
    required this.names,
    required this.onEdit,
  });

  final List<String> names;
  final VoidCallback onEdit;

  static const List<Color> _avatarColors = <Color>[
    Color(0xFFE8F0E6),
    Color(0xFFE3F1FB),
    Color(0xFFF3EDF8),
    Color(0xFFFFF3E4),
  ];

  @override
  Widget build(BuildContext context) {
    final bool empty = names.isEmpty;
    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              '同行人 / COMPANIONS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: _DetailTheme.sectionLabel,
              ),
            ),
            const SizedBox(height: 10),
            if (empty)
              const Text(
                '独行',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _DetailTheme.primary,
                  height: 1.15,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < names.length; i++)
                    _CompanionAvatar(
                      name: names[i],
                      color: _avatarColors[i % _avatarColors.length],
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _CompanionAvatar extends StatelessWidget {
  const _CompanionAvatar({
    required this.name,
    required this.color,
  });

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Text(
        name,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: _DetailTheme.onSurface,
          height: 1.2,
        ),
      ),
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
  final Widget? trailing;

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
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _DetailReflectionBox extends StatelessWidget {
  const _DetailReflectionBox({
    required this.controller,
    required this.focusNode,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: _DetailTheme.reflectionBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        maxLines: null,
        minLines: 4,
        textInputAction: TextInputAction.newline,
        style: const TextStyle(
          fontSize: 15,
          height: 1.75,
          color: _DetailTheme.onSurfaceVariant,
        ),
        cursorColor: _DetailTheme.primaryAccent,
        decoration: const InputDecoration(
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          hintText: '写下你的旅行随感…',
          hintStyle: TextStyle(
            fontSize: 15,
            height: 1.7,
            color: _DetailTheme.sectionLabel,
          ),
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}

/// 两列等宽照片网格。
class _DetailMomentsGrid extends StatelessWidget {
  const _DetailMomentsGrid({
    required this.photos,
    required this.accessToken,
    required this.uploading,
    required this.editing,
    required this.quotaReached,
    required this.photoLimit,
    required this.onAdd,
    required this.onQuotaReached,
    required this.onPhotoTap,
    required this.onDelete,
  });

  final List<LocationPhoto> photos;
  final String? accessToken;
  final bool uploading;
  final bool editing;
  final bool quotaReached;
  final int? photoLimit;
  final VoidCallback onAdd;
  final VoidCallback onQuotaReached;
  final void Function(LocationPhoto photo) onPhotoTap;
  final void Function(LocationPhoto photo) onDelete;

  @override
  Widget build(BuildContext context) {
    const double gap = 8;
    const double radius = 16;

    if (photos.isEmpty && !editing) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 36),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F9FC),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: _DetailTheme.outline),
        ),
        alignment: Alignment.center,
        child: const Text(
          '暂无照片',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _DetailTheme.sectionLabel,
          ),
        ),
      );
    }

    if (photos.isEmpty && editing) {
      return AspectRatio(
        aspectRatio: 2,
        child: _PhotoAddTile(
          uploading: uploading,
          quotaReached: quotaReached,
          photoLimit: photoLimit,
          onTap: quotaReached ? onQuotaReached : onAdd,
          radius: radius,
        ),
      );
    }

    final int cellCount = photos.length + (editing ? 1 : 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (editing && quotaReached && photoLimit != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              '当前套餐每个城市最多 $photoLimit 张照片，已达上限',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _DetailTheme.sectionLabel,
              ),
            ),
          ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: gap,
            mainAxisSpacing: gap,
            childAspectRatio: 1,
          ),
          itemCount: cellCount,
          itemBuilder: (BuildContext context, int index) {
            if (index < photos.length) {
              final LocationPhoto photo = photos[index];
              return _PhotoTile(
                photo: photo,
                accessToken: accessToken,
                onTap: () => onPhotoTap(photo),
                onDelete: editing ? () => onDelete(photo) : null,
                radius: radius,
              );
            }
            return _PhotoAddTile(
              uploading: uploading,
              quotaReached: quotaReached,
              photoLimit: photoLimit,
              onTap: quotaReached ? onQuotaReached : onAdd,
              radius: radius,
            );
          },
        ),
      ],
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
    this.onDelete,
    this.radius = 10,
  });

  final LocationPhoto photo;
  final String? accessToken;
  final VoidCallback onTap;
  final VoidCallback? onDelete;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final bool showImage = photo.isPass;
    final String url = ApiConfig.uri(photo.url).toString();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (showImage)
                Image.network(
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
                )
              else
                ColoredBox(
                  color: const Color(0xFFE8EEF3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        photo.isBlocked
                            ? Icons.gpp_bad_outlined
                            : Icons.hourglass_top_rounded,
                        color: photo.isBlocked
                            ? const Color(0xFFBA1A1A)
                            : _DetailTheme.primary,
                        size: 28,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        photo.isBlocked ? '未通过审核' : '审核中',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: photo.isBlocked
                              ? const Color(0xFFBA1A1A)
                              : _DetailTheme.sectionLabel,
                        ),
                      ),
                      if (photo.isBlocked) ...<Widget>[
                        const SizedBox(height: 4),
                        const Text(
                          '点击申请复审',
                          style: TextStyle(
                            fontSize: 11,
                            color: _DetailTheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              if (onDelete != null)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.55),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onDelete,
                      child: const Padding(
                        padding: EdgeInsets.all(5),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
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

class _PhotoAddTile extends StatelessWidget {
  const _PhotoAddTile({
    required this.uploading,
    required this.onTap,
    this.quotaReached = false,
    this.photoLimit,
    this.radius = 10,
  });

  final bool uploading;
  final VoidCallback onTap;
  final bool quotaReached;
  final int? photoLimit;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final bool locked = quotaReached;
    final Color accent = _DetailTheme.primaryAccent;
    final Color fill = locked
        ? const Color(0xFFF3F5F7)
        : _DetailTheme.reflectionBg;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: uploading ? null : onTap,
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: _DashedRoundedRectPainter(
            color: accent.withValues(alpha: 0.55),
            radius: radius,
          ),
          child: Ink(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(radius),
            ),
            child: Center(
              child: uploading
                  ? SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: accent,
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          locked
                              ? Icons.lock_outline_rounded
                              : Icons.add_a_photo_outlined,
                          size: 32,
                          color: accent,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          locked ? '已达上限' : '添加照片',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: locked
                                ? _DetailTheme.sectionLabel
                                : _DetailTheme.primary,
                          ),
                        ),
                        if (locked && photoLimit != null) ...<Widget>[
                          const SizedBox(height: 4),
                          Text(
                            '升级可继续添加',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: _DetailTheme.sectionLabel
                                  .withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRoundedRectPainter extends CustomPainter {
  _DashedRoundedRectPainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    const double dash = 6;
    const double gap = 4;
    final RRect rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(1, 1, size.width - 2, size.height - 2),
      Radius.circular(radius),
    );
    final Path path = Path()..addRRect(rrect);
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
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
