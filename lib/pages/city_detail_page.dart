import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import '../models/travel_city.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/subscription_service.dart';
import '../utils/auth_gate.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/photo_viewer.dart';
import '../widgets/polaroid_photo_card.dart';
import 'travel_poster_page.dart';

/// 与 `docs/预览/城市旅游详情页/code.html` 对齐的 Morning Blue 主题色。
class _DetailTheme {
  static const Color background = Color(0xFFF8F9FA);
  static const Color primary = Color(0xFF21638D);
  static const Color onSurface = Color(0xFF191C1D);
  static const Color onSurfaceVariant = Color(0xFF41474E);
  static const Color outline = Color(0xFF71787F);
  static const Color surfaceContainer = Color(0xFFEDEEEF);
  static const Color surfaceContainerLow = Color(0xFFF3F4F5);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFF90CAF9);
  static const Color onPrimaryContainer = Color(0xFF08557E);
  static List<BoxShadow> cardShadow = <BoxShadow>[
    BoxShadow(
      color: const Color(0xFF2D3436).withOpacity(0.04),
      blurRadius: 20,
      offset: const Offset(0, 4),
    ),
  ];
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
      }
      if (mounted) {
        if (showSnackBar) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('已保存到云端')),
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

  Future<bool> _ensureMemorySaved() => _persistMemory();

  String get _dateRangeLabel {
    if (_tripStart == null && _tripEnd == null) {
      return '未设置';
    }
    final DateTime start = _tripStart ?? _tripEnd!;
    final DateTime end = _tripEnd ?? start;
    return '${_detailMonthDay(start)}至${_detailMonthDay(end)}';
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
            dialogTheme: const DialogTheme(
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

  Future<void> _pickDateRange() async {
    final DateTime initialEnd =
        _tripEnd ?? _tripStart ?? _detailDateOnly(DateTime.now());
    final DateTime initialStart = _tripStart ?? initialEnd;
    final DateTimeRange? picked = await _openDateRangePicker(
      context,
      start: initialStart,
      end: initialEnd,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      DateTime nextStart = _detailDateOnly(picked.start);
      DateTime nextEnd = _detailDateOnly(picked.end);
      if (nextEnd.isBefore(nextStart)) {
        final DateTime t = nextStart;
        nextStart = nextEnd;
        nextEnd = t;
      }
      _tripStart = nextStart;
      _tripEnd = nextEnd;
    });
    await _persistMemory();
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
      Navigator.pop(context, true);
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('该地点照片已达套餐上限，升级后可继续添加（已有照片仍可查看）'),
        ),
      );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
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

  @override
  Widget build(BuildContext context) {
    final String tripLine = '${_city.name} 之旅';

    return Scaffold(
      backgroundColor: _DetailTheme.background,
      appBar: AppBar(
        backgroundColor: _DetailTheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          '旅行日记',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w500,
            color: _DetailTheme.primary,
          ),
        ),
        centerTitle: false,
        actions: <Widget>[
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.more_vert, color: _DetailTheme.primary),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _DetailLocationBlock(city: _city, tripLine: tripLine),
            const SizedBox(height: 24),
            _TripMetaCard(
              dateRangeLabel: _dateRangeLabel,
              onEditDates: _pickDateRange,
              companions: _companions,
              onEditCompanions: _editCompanions,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _DetailTheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: const Border(
                  left: BorderSide(color: _DetailTheme.primary, width: 4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Text(
                        '旅行随感',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: _DetailTheme.primary,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: _editThought,
                        tooltip: '编辑',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: _DetailTheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _thought.isEmpty ? '写下你的旅行随感…' : '"$_thought"',
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.6,
                      fontStyle: FontStyle.italic,
                      color: _DetailTheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Icon(
                  Icons.photo_library_outlined,
                  size: 28,
                  color: _DetailTheme.onSurface,
                ),
                TextButton(
                  onPressed: (_uploadingPhoto || _photoQuotaReached)
                      ? null
                      : _pickAndUploadPhoto,
                  child: const Text(
                    '上传图片',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: _DetailTheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _DetailPhotoMasonry(
              photos: _city.photoItems,
              accessToken: _auth.accessToken,
              uploading: _uploadingPhoto,
              onAdd: _pickAndUploadPhoto,
              onPhotoTap: _openPhotoViewer,
            ),
          ],
        ),
      ),
      bottomNavigationBar: _DetailTripActionBar(
        onPoster: _onGeneratePoster,
        onDelete: _confirmDelete,
      ),
    );
  }
}

/// 时间与同行人卡片，支持分区编辑。
class _TripMetaCard extends StatelessWidget {
  const _TripMetaCard({
    required this.dateRangeLabel,
    required this.onEditDates,
    required this.companions,
    required this.onEditCompanions,
  });

  final String dateRangeLabel;
  final VoidCallback onEditDates;
  final List<String> companions;
  final VoidCallback onEditCompanions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _DetailTheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        boxShadow: _DetailTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '时间',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.6,
                        color: _DetailTheme.outline,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      dateRangeLabel,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: _DetailTheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onEditDates,
                tooltip: '编辑日期',
                style: IconButton.styleFrom(
                  backgroundColor: _DetailTheme.primary,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.edit_calendar_outlined),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '同行人',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.6,
                        color: _DetailTheme.outline,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _CompanionAvatarRow(names: companions),
                  ],
                ),
              ),
              IconButton(
                onPressed: onEditCompanions,
                tooltip: '编辑同行人',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.group_outlined,
                  color: _DetailTheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 底部操作栏：透明底 + 胶囊按钮（浅色底上可读）。
class _DetailTripActionBar extends StatelessWidget {
  const _DetailTripActionBar({
    required this.onPoster,
    required this.onDelete,
  });

  final VoidCallback onPoster;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      elevation: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Tooltip(
                  message: '生成海报',
                  child: _FrostActionPill(
                    icon: Icons.auto_awesome_outlined,
                    label: '生成海报',
                    onTap: onPoster,
                    expand: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: '删除',
                child: _FrostActionPill(
                  icon: Icons.delete_outline,
                  onTap: onDelete,
                  circular: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FrostActionPill extends StatelessWidget {
  const _FrostActionPill({
    required this.onTap,
    this.icon,
    this.label,
    this.expand = false,
    this.circular = false,
  }) : assert(icon != null || label != null);

  final VoidCallback onTap;
  final IconData? icon;
  final String? label;
  final bool expand;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    final Widget inner = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (icon != null)
          Icon(icon, size: 20, color: _DetailTheme.primary),
        if (icon != null && label != null) const SizedBox(width: 6),
        if (label != null)
          Text(
            label!,
            style: const TextStyle(
              color: _DetailTheme.primary,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
      ],
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          height: 44,
          width: circular ? 44 : null,
          padding: EdgeInsets.symmetric(horizontal: circular ? 0 : 14),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.82),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: _DetailTheme.primary.withOpacity(0.45),
              width: 1.2,
            ),
          ),
          child: expand
              ? Center(child: inner)
              : Align(
                  alignment: Alignment.center,
                  child: inner,
                ),
        ),
      ),
    );
  }
}

class _DetailLocationBlock extends StatelessWidget {
  const _DetailLocationBlock({
    required this.city,
    required this.tripLine,
  });

  final TravelCity city;
  final String tripLine;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          city.name,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w600,
            height: 1.2,
            letterSpacing: -0.02 * 16,
            color: _DetailTheme.onSurface,
          ),
        ),
        // const SizedBox(height: 8),
        // const Text(
        //   '把坐标留在地图上，把故事写进日记里。用一张图、一段话，收藏这段旅程的温度。',
        //   style: TextStyle(
        //     fontSize: 18,
        //     height: 1.6,
        //     color: _DetailTheme.onSurfaceVariant,
        //   ),
        // ),
        // const SizedBox(height: 16),
        // _DetailMapCard(city: city),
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
      height: 192,
      decoration: BoxDecoration(
        color: _DetailTheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        boxShadow: _DetailTheme.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Container(color: const Color(0x66E3F2FD)),
          Center(
            child: Icon(
              Icons.map_outlined,
              size: 120,
              color: _DetailTheme.primary.withOpacity(0.12),
            ),
          ),
          // Positioned(
          //   left: 0,
          //   right: 0,
          //   top: 0,
          //   bottom: 0,
          //   child: CustomPaint(
          //     painter: _MapPinPainter(
          //       primary: _DetailTheme.primary,
          //       label: city.name,
          //     ),
          //   ),
          // ),
        ],
      ),
    );
  }
}

class _MapPinPainter extends CustomPainter {
  _MapPinPainter({required this.primary, required this.label});

  final Color primary;
  final String label;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.42, size.height * 0.42);
    _drawPin(canvas, center, label);

    final Offset center2 = Offset(size.width * 0.62, size.height * 0.58);
    _drawPin(canvas, center2, '途经');
  }

  void _drawPin(Canvas canvas, Offset c, String text) {
    final Paint fill = Paint()..color = primary;
    canvas.drawCircle(c, 8, fill);
    final Paint ring = Paint()
      ..color = Colors.white.withOpacity(0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawCircle(c, 8, ring);

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: _DetailTheme.onSurface,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 160);

    final RRect bubble = RRect.fromRectAndRadius(
      Rect.fromLTWH(c.dx - tp.width / 2 - 8, c.dy - 36, tp.width + 16, 26),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      bubble,
      Paint()
        ..color = const Color(0x0A2D3436)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawRRect(
      bubble,
      Paint()..color = _DetailTheme.surfaceContainerLowest,
    );
    tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy - 32));
  }

  @override
  bool shouldRepaint(covariant _MapPinPainter oldDelegate) =>
      oldDelegate.label != label || oldDelegate.primary != primary;
}

class _CompanionAvatarRow extends StatelessWidget {
  const _CompanionAvatarRow({required this.names});

  final List<String> names;

  static const List<Color> _colors = <Color>[
    Color(0xFFB6CDAF),
    Color(0xFF93CDFC),
    Color(0xFFEADDFF),
    Color(0xFFFFE0B2),
    Color(0xFFE1BEE7),
  ];

  @override
  Widget build(BuildContext context) {
    if (names.isEmpty) {
      return const Text(
        '未添加',
        style: TextStyle(
          fontSize: 16,
          color: _DetailTheme.onSurfaceVariant,
        ),
      );
    }
    const int maxFaces = 3;
    final int faceCount = names.length > maxFaces ? maxFaces : names.length;
    final int more = names.length > maxFaces ? names.length - maxFaces : 0;

    return Row(
      children: <Widget>[
        for (int i = 0; i < faceCount; i++)
          Transform.translate(
            offset: Offset(-4.0 * i, 0),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _colors[i % _colors.length],
                border: Border.all(
                  color: _DetailTheme.surfaceContainerLowest,
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                _initial(names[i]),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: _DetailTheme.onSurface,
                ),
              ),
            ),
          ),
        if (more > 0)
          Transform.translate(
            offset: Offset(-4.0 * (faceCount > 0 ? faceCount - 1 : 0), 0),
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _DetailTheme.primaryContainer,
                border: Border.all(
                  color: _DetailTheme.surfaceContainerLowest,
                  width: 2,
                ),
              ),
              child: Text(
                '+$more',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: _DetailTheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
      ],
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

/// 与 HTML 移动端 masonry 一致：上整行、中两格、下整行。
class _DetailPhotoMasonry extends StatelessWidget {
  const _DetailPhotoMasonry({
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
    const double gap = 12;
    final List<LocationPhoto> visiblePhotos = photos.take(6).toList();
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double w = c.maxWidth;
        final double colW = (w - gap) / 2;
        final List<Widget> tiles = <Widget>[
          for (final LocationPhoto photo in visiblePhotos)
            AspectRatio(
              aspectRatio: 0.82,
              child: _PhotoTile(
                photo: photo,
                accessToken: accessToken,
                onTap: () => onPhotoTap(photo),
              ),
            ),
          AspectRatio(
            aspectRatio: 0.82,
            child: _PhotoAddTile(
              uploading: uploading,
              onTap: onAdd,
            ),
          ),
        ];
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: colW,
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < tiles.length; i += 2) ...<Widget>[
                    tiles[i],
                    if (i + 2 < tiles.length) const SizedBox(height: gap),
                  ],
                ],
              ),
            ),
            const SizedBox(width: gap),
            SizedBox(
              width: colW,
              child: Column(
                children: <Widget>[
                  for (int i = 1; i < tiles.length; i += 2) ...<Widget>[
                    tiles[i],
                    if (i + 2 < tiles.length) const SizedBox(height: gap),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.photo,
    required this.accessToken,
    required this.onTap,
  });

  final LocationPhoto photo;
  final String? accessToken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String url = ApiConfig.uri(photo.url).toString();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            url,
            fit: BoxFit.cover,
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
  });

  final bool uploading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: uploading ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Ink(
          decoration: BoxDecoration(
            color: const Color(0xFFF0F0F0),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFFC9C9C9),
              style: BorderStyle.solid,
            ),
          ),
          child: Center(
            child: uploading
                ? const CircularProgressIndicator()
                : const Text(
                    '+\n添加',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF666666),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
