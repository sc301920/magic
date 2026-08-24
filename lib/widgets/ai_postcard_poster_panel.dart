import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/travel_city.dart';
import '../pages/subscription_plans_page.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/poster_service.dart';
import '../utils/photo_upload_prepare.dart';
import '../utils/poster_export.dart';
import '../utils/subscription_quota_dialogs.dart';
import '../widgets/app_dialogs.dart';

class _CachedPostcard {
  const _CachedPostcard({
    required this.bytes,
    this.titleEn,
    this.jobId,
  });

  final Uint8List bytes;
  final String? titleEn;
  final String? jobId;
}

/// AI 明信片：默认第一张；左上角选图；结果按图缓存；可重新生成。
class AiPostcardPosterPanel extends StatefulWidget {
  const AiPostcardPosterPanel({
    super.key,
    required this.cityName,
    required this.photos,
    required this.imageHeaders,
    this.locationId,
    this.maxWidth = 420,
    this.onStateChanged,
  });

  final String cityName;
  final List<LocationPhoto> photos;
  final Map<String, String> imageHeaders;
  final String? locationId;
  final double maxWidth;
  final VoidCallback? onStateChanged;

  @override
  State<AiPostcardPosterPanel> createState() => AiPostcardPosterPanelState();
}

class AiPostcardPosterPanelState extends State<AiPostcardPosterPanel> {
  final Map<String, _CachedPostcard> _cache = <String, _CachedPostcard>{};

  PosterQuota? _quota;
  String? _selectedPhotoId;
  Uint8List? _pickedBytes;
  String? _pickedName;
  Uint8List? _resultBytes;
  String? _titleEn;
  String? _statusText;
  String? _errorText;
  String _phase = 'idle';
  double _progress = 0;
  bool _busy = false;
  String? _jobId;
  DateTime? _startedAt;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    if (widget.photos.isNotEmpty) {
      _selectedPhotoId = widget.photos.first.id;
      // 进页先拉服务端上次成品
      unawaited(_restoreFromServer(_selectedPhotoId!));
    }
    _loadQuota();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _loadQuota() async {
    try {
      final PosterQuota q = await PosterService.instance.fetchQuota();
      if (mounted) {
        setState(() => _quota = q);
      }
    } catch (_) {
      // ignore
    }
  }

  Future<void> regenerate() => _generate(force: true);

  Future<void> saveResult() async {
    if (_resultBytes == null) {
      return;
    }
    final String msg = await PosterExport.savePng(
      _resultBytes!,
      fileName:
          'ai_postcard_${widget.cityName}_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  bool get hasResult => _resultBytes != null;
  bool get isBusy => _busy;

  String get primaryLabel {
    if (_busy) {
      return '生成中 $_elapsedLabel';
    }
    if (hasResult) {
      return '保存到相册';
    }
    return '生成明信片';
  }

  String get _sourceKey {
    if (_pickedBytes != null) {
      return 'album_${_pickedName ?? 'local'}_${_pickedBytes!.length}';
    }
    return _selectedPhotoId ?? 'none';
  }

  int get _elapsedSec {
    if (_startedAt == null) {
      return 0;
    }
    return DateTime.now().difference(_startedAt!).inSeconds;
  }

  String get _elapsedLabel {
    final int s = _elapsedSec;
    if (s < 60) {
      return '${s}s';
    }
    return '${s ~/ 60}分${s % 60}秒';
  }

  void _startTick() {
    _startedAt = DateTime.now();
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_busy) {
        return;
      }
      setState(() {});
      if (_elapsedSec % 2 == 0) {
        _notify();
      }
    });
  }

  void _stopTick() {
    _tick?.cancel();
    _tick = null;
  }

  void _notify() => widget.onStateChanged?.call();

  void _applyCache(String key) {
    final _CachedPostcard? cached = _cache[key];
    _resultBytes = cached?.bytes;
    _titleEn = cached?.titleEn;
    _jobId = cached?.jobId;
    _errorText = null;
    _statusText = cached == null ? null : '已完成';
    _phase = cached == null ? 'idle' : 'completed';
    _progress = cached == null ? 0 : 1;
  }

  void _selectTripPhoto(String photoId) {
    if (_busy || (_selectedPhotoId == photoId && _pickedBytes == null)) {
      return;
    }
    setState(() {
      _selectedPhotoId = photoId;
      _pickedBytes = null;
      _pickedName = null;
      _applyCache(photoId);
    });
    _notify();
    if (!_cache.containsKey(photoId)) {
      unawaited(_restoreFromServer(photoId));
    }
  }

  Future<void> _restoreFromServer(String photoId) async {
    try {
      final PosterJob? job =
          await PosterService.instance.latestBySourcePhoto(photoId);
      if (job == null || !mounted) {
        return;
      }
      // 用户可能已切到别的图
      if (_selectedPhotoId != photoId || _pickedBytes != null) {
        // 仍写入内存缓存，切回来可直接用
        final Uint8List bytes =
            await PosterService.instance.downloadResult(job.id);
        _cache[photoId] = _CachedPostcard(
          bytes: bytes,
          titleEn: job.titleEn,
          jobId: job.id,
        );
        return;
      }
      final Uint8List bytes =
          await PosterService.instance.downloadResult(job.id);
      if (!mounted) {
        return;
      }
      final _CachedPostcard cached = _CachedPostcard(
        bytes: bytes,
        titleEn: job.titleEn,
        jobId: job.id,
      );
      _cache[photoId] = cached;
      setState(() {
        _resultBytes = bytes;
        _titleEn = job.titleEn;
        _jobId = job.id;
        _phase = 'completed';
        _statusText = '已完成';
        _progress = 1;
        _errorText = null;
      });
      _notify();
    } catch (_) {
      // 无历史或网络失败：保持空白，用户可重新生成
    }
  }

  Future<void> _openPhotoPicker() async {
    if (_busy) {
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8DDE3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  '选择照片',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2C2824),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '从当前游记照片中选择',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 14),
                if (widget.photos.isNotEmpty)
                  SizedBox(
                    height: 96,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: widget.photos.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (BuildContext context, int index) {
                        final LocationPhoto photo = widget.photos[index];
                        final bool selected =
                            _selectedPhotoId == photo.id && _pickedBytes == null;
                        final bool cached = _cache.containsKey(photo.id);
                        return GestureDetector(
                          onTap: () {
                            Navigator.of(context).pop();
                            _selectTripPhoto(photo.id);
                          },
                          child: Stack(
                            children: <Widget>[
                              Container(
                                width: 96,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: selected
                                        ? AppTheme.accent
                                        : const Color(0xFFE0E4E8),
                                    width: selected ? 2.5 : 1,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Image.network(
                                  ApiConfig.uri(photo.url).toString(),
                                  headers: widget.imageHeaders,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const ColoredBox(color: Color(0xFFE8EAED)),
                                ),
                              ),
                              if (cached)
                                const Positioned(
                                  right: 6,
                                  top: 6,
                                  child: Icon(
                                    Icons.check_circle,
                                    size: 18,
                                    color: AppTheme.accent,
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      '当前游记暂无照片',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _generate({bool force = false}) async {
    if (_busy) {
      return;
    }
    if (!force && hasResult) {
      return;
    }

    PosterQuota quota;
    try {
      quota = await PosterService.instance.fetchQuota();
      if (mounted) {
        setState(() => _quota = quota);
      }
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is ApiException ? e.message : '无法获取配额')),
      );
      return;
    }

    if (!quota.canGenerate) {
      if (!mounted) {
        return;
      }
      await SubscriptionQuotaDialogs.showAiPostcardQuotaExceeded(
        context,
        remaining: quota.totalRemaining,
      );
      return;
    }

    final String cacheKey = _sourceKey;
    setState(() {
      _busy = true;
      _progress = 0.05;
      _phase = 'prepare';
      _statusText = '正在压缩照片…';
      _errorText = null;
      _resultBytes = null;
    });
    _startTick();
    _notify();

    try {
      final ({Uint8List bytes, String filename, String mime}) prepared =
          await _prepareBytes();
      setState(() {
        _progress = 0.18;
        _phase = 'upload';
        _statusText = '正在上传原片…';
      });
      _notify();

      final String objectKey = await PosterService.instance.uploadSource(
        bytes: prepared.bytes,
        filename: prepared.filename,
        mimeType: prepared.mime,
        onSendProgress: (double p) {
          if (!mounted) {
            return;
          }
          setState(() {
            _progress = 0.18 + p * 0.14;
            _statusText = '正在上传原片 ${(p * 100).round()}%';
          });
        },
      );

      setState(() {
        _progress = 0.36;
        _phase = 'queued';
        _statusText = '已提交，等待 AI 处理…';
      });
      _notify();

      final PosterJob created = await PosterService.instance.createJob(
        sourceObjectKey: objectKey,
        cityName: widget.cityName,
        locationId: widget.locationId,
        sourcePhotoId: _pickedBytes == null ? _selectedPhotoId : null,
      );
      _jobId = created.id;

      final PosterJob done = await PosterService.instance.waitUntilDone(
        created.id,
        onUpdate: (PosterJob job) {
          if (!mounted) {
            return;
          }
          setState(() {
            _phase = job.status;
            _statusText = _statusLabel(job.status, job.progress);
            _titleEn = job.titleEn;
            final double mapped = 0.36 + (job.progress / 100.0) * 0.54;
            if (mapped > _progress) {
              _progress = mapped;
            }
          });
        },
      );

      setState(() {
        _phase = 'download';
        _statusText = '正在拉取成品…';
        _progress = 0.94;
      });
      final Uint8List result =
          await PosterService.instance.downloadResult(done.id);
      if (!mounted) {
        return;
      }
      final _CachedPostcard cached = _CachedPostcard(
        bytes: result,
        titleEn: done.titleEn,
        jobId: done.id,
      );
      _cache[cacheKey] = cached;
      _stopTick();
      setState(() {
        _resultBytes = result;
        _titleEn = done.titleEn;
        _jobId = done.id;
        _progress = 1;
        _phase = 'completed';
        _statusText = '已完成';
        _busy = false;
      });
      _notify();
      await _loadQuota();
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      _stopTick();
      setState(() {
        _busy = false;
        _phase = 'failed';
        _statusText = '生成失败';
        _errorText = _friendlyError(e.message);
      });
      _notify();
      await _loadQuota();
      if (e.code == 'quota_exceeded') {
        await SubscriptionQuotaDialogs.showAiPostcardQuotaExceeded(
          context,
          remaining: 0,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(e.message))),
        );
      }
    } catch (e) {
      if (!mounted) {
        return;
      }
      _stopTick();
      setState(() {
        _busy = false;
        _phase = 'failed';
        _statusText = '生成失败';
        _errorText = _friendlyError(e.toString());
      });
      _notify();
      await _loadQuota();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(e.toString()))),
      );
    }
  }

  Future<({Uint8List bytes, String filename, String mime})> _prepareBytes() async {
    if (_pickedBytes != null) {
      final PreparedPhotoUpload prepared = await PhotoUploadPrepare.prepare(
        sourceBytes: _pickedBytes!,
        filename: _pickedName ?? 'postcard.jpg',
        mimeType: 'image/jpeg',
        onProgress: (double p) {
          if (mounted) {
            setState(() => _progress = 0.05 + p * 0.15);
          }
        },
      );
      return (
        bytes: prepared.bytes,
        filename: prepared.filename,
        mime: prepared.mimeType,
      );
    }

    final String? photoId = _selectedPhotoId;
    if (photoId == null) {
      throw ApiException('请先选择一张照片');
    }
    final LocationPhoto photo =
        widget.photos.firstWhere((LocationPhoto p) => p.id == photoId);
    final String path = photo.url.startsWith('/') ? photo.url : '/${photo.url}';
    final List<int> raw = await AuthService.instance.withFreshToken(
      (String? token) => ApiClient.instance.getBytes(path, accessToken: token),
    );
    final PreparedPhotoUpload prepared = await PhotoUploadPrepare.prepare(
      sourceBytes: raw,
      filename: 'city_$photoId.jpg',
      mimeType: 'image/jpeg',
      onProgress: (double p) {
        if (mounted) {
          setState(() => _progress = 0.05 + p * 0.15);
        }
      },
    );
    return (
      bytes: prepared.bytes,
      filename: prepared.filename,
      mime: prepared.mimeType,
    );
  }

  static String _statusLabel(String status, int progress) {
    switch (status) {
      case 'understanding':
        return '正在分析照片构图…';
      case 'generating':
        return 'Seedream 正在绘制抽象面板 $progress%';
      case 'composing':
        return '正在把原片与面板拼成明信片…';
      case 'uploading_result':
        return '正在保存成品…';
      case 'completed':
        return '已完成';
      case 'failed':
        return '生成失败';
      default:
        return '排队等待处理…';
    }
  }

  static String _friendlyError(String message) {
    if (message.contains('ModelNotOpen') || message.contains('has not activated')) {
      return 'Seedream 模型尚未开通，请到火山方舟控制台开通后重试';
    }
    if (message.contains('超时') || message.toLowerCase().contains('timeout')) {
      return '生成超时，模型绘制较慢，请稍后重试';
    }
    if (message.contains('余额') || message.contains('InsufficientBalance')) {
      return '火山方舟余额不足，请充值后再试';
    }
    final RegExpMatch? match =
        RegExp(r'"message"\s*:\s*"([^"]+)"').firstMatch(message);
    if (match != null) {
      return match.group(1)!;
    }
    return message.replaceFirst('Exception: ', '');
  }

  Widget _buildSourcePreview() {
    final Widget photo;
    if (_pickedBytes != null) {
      photo = Image.memory(_pickedBytes!, fit: BoxFit.cover);
    } else if (_selectedPhotoId != null) {
      final LocationPhoto p = widget.photos.firstWhere(
        (LocationPhoto x) => x.id == _selectedPhotoId,
      );
      photo = Image.network(
        ApiConfig.uri(p.url).toString(),
        headers: widget.imageHeaders,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            const ColoredBox(color: Color(0xFFE8EAED)),
      );
    } else {
      photo = ColoredBox(
        color: const Color(0xFFEDE8DE),
        child: Center(
          child: Text(
            '点击左上角选择照片',
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ),
      );
    }

      return photo;
  }

  void _openExampleGallery() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => const _PostcardExampleSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PosterQuota? q = _quota;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            const Text(
              'AI 明信片',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2C2824),
                height: 1.1,
              ),
            ),
            const SizedBox(width: 6),
            TextButton(
              onPressed: _openExampleGallery,
              style: TextButton.styleFrom(
                backgroundColor: AppTheme.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: const Text(
                '示例',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            const Spacer(),
            Text(
              q == null ? '…' : '剩余 ${q.totalRemaining} 张',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5C5346),
              ),
            ),
            const SizedBox(width: 2),
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const SubscriptionPlansPage(),
                        ),
                      );
                      await _loadQuota();
                    },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('升级'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          '原片保留 + 抽象记忆面板',
          style: TextStyle(
            fontSize: 12,
            color: Color(0xFF71787F),
            height: 1.35,
          ),
        ),
        if (_errorText != null && !_busy) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF2F0),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFF5C6C0)),
            ),
            child: Text(
              _errorText!,
              style: const TextStyle(fontSize: 13, color: Color(0xFF8C2F24)),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              width: widget.maxWidth,
              constraints: const BoxConstraints(minHeight: 260),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: const Color(0xFFF3F0E8),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFF2D3436).withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: _resultBytes != null
                  ? Image.memory(
                      _resultBytes!,
                      width: widget.maxWidth,
                      fit: BoxFit.fitWidth,
                    )
                  : AspectRatio(
                      aspectRatio: 3 / 4,
                      child: _buildSourcePreview(),
                    ),
            ),
            Positioned(
              left: 12,
              top: 12,
              child: Material(
                color: Colors.black.withValues(alpha: 0.45),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _busy ? null : _openPhotoPicker,
                  customBorder: const CircleBorder(),
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.photo_library_outlined,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            if (_resultBytes != null && !_busy)
              Positioned(
                right: 12,
                top: 12,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _generate(force: true),
                    child: const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(Icons.refresh_rounded,
                              size: 16, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            '重新生成',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (_busy)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _PostcardStatusHint(
              phase: _phase,
              elapsedLabel: _elapsedLabel,
            ),
          ),
        if (!_busy && _resultBytes == null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              widget.photos.isEmpty && _pickedBytes == null
                  ? '点击左上角选择照片后生成'
                  : '点击「示例」查看效果，再点「生成明信片」创作',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
      ],
    );
  }
}

/// 示例成品图：原片 + 抽象记忆面板。
class _PostcardExampleSheet extends StatefulWidget {
  const _PostcardExampleSheet();

  static const List<String> _assets = <String>[
    'assets/poster_examples/case_pagoda.png',
    'assets/poster_examples/case_night.png',
    'assets/poster_examples/case_azalea.png',
  ];

  @override
  State<_PostcardExampleSheet> createState() => _PostcardExampleSheetState();
}

class _PostcardExampleSheetState extends State<_PostcardExampleSheet> {
  final PageController _pageController = PageController();
  int _index = 0;

  int get _count => _PostcardExampleSheet._assets.length;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int i) {
    if (i < 0 || i >= _count) {
      return;
    }
    _pageController.animateToPage(
      i,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double height = MediaQuery.sizeOf(context).height * 0.86;
    return Container(
      height: height,
      decoration: const BoxDecoration(
        color: Color(0xFFF7F5F1),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD0CBC3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                children: <Widget>[
                  const SizedBox(width: 40),
                  Expanded(
                    child: Text(
                      '示例效果 ${_index + 1}/$_count',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2C2824),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: const Color(0xFF5C5346),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                '左右滑动或点两侧箭头切换',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF71787F)),
              ),
            ),
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  PageView.builder(
                    controller: _pageController,
                    itemCount: _count,
                    onPageChanged: (int i) => setState(() => _index = i),
                    itemBuilder: (BuildContext context, int i) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 48),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: const Color(0xFF2D3436)
                                    .withValues(alpha: 0.08),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.asset(
                              _PostcardExampleSheet._assets[i],
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Positioned(
                    left: 4,
                    child: IconButton.filledTonal(
                      onPressed: _index <= 0 ? null : () => _goTo(_index - 1),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.92),
                        foregroundColor: const Color(0xFF5C5346),
                        disabledBackgroundColor:
                            Colors.white.withValues(alpha: 0.4),
                      ),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                  ),
                  Positioned(
                    right: 4,
                    child: IconButton.filledTonal(
                      onPressed:
                          _index >= _count - 1 ? null : () => _goTo(_index + 1),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.92),
                        foregroundColor: const Color(0xFF5C5346),
                        disabledBackgroundColor:
                            Colors.white.withValues(alpha: 0.4),
                      ),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List<Widget>.generate(
                _count,
                (int i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () => _goTo(i),
                    behavior: HitTestBehavior.opaque,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: i == _index ? 16 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == _index
                            ? const Color(0xFF8B7355)
                            : const Color(0xFFD0CBC3),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

/// 图片上方简洁状态：仅准备 / 排队 / 绘制。
class _PostcardStatusHint extends StatelessWidget {
  const _PostcardStatusHint({
    required this.phase,
    required this.elapsedLabel,
  });

  final String phase;
  final String elapsedLabel;

  static const List<String> _labels = <String>['准备', '排队', '绘制'];

  int get _activeIndex {
    switch (phase) {
      case 'prepare':
      case 'upload':
        return 0;
      case 'queued':
      case 'understanding':
        return 1;
      case 'generating':
      case 'composing':
      case 'uploading_result':
      case 'download':
        return 2;
      default:
        return 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final int active = _activeIndex;
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int step = 0; step < _labels.length; step++) ...<Widget>[
            if (step > 0)
              Container(
                width: 18,
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: const Color(0xFFE6E0D4),
              ),
            Builder(
              builder: (BuildContext context) {
                final bool done = step < active;
                final bool current = step == active;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done || current
                            ? AppTheme.accent
                            : const Color(0xFFE8E4DC),
                      ),
                      child: done
                          ? const Icon(Icons.check,
                              size: 10, color: Colors.white)
                          : current
                              ? const SizedBox(
                                  width: 9,
                                  height: 9,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  '${step + 1}',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _labels[step],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            current ? FontWeight.w700 : FontWeight.w500,
                        color: current
                            ? AppTheme.accent
                            : Colors.grey.shade600,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
          const SizedBox(width: 10),
          Text(
            elapsedLabel,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}
