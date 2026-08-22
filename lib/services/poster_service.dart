import 'dart:async';
import 'dart:typed_data';

import 'api_client.dart';
import 'auth_service.dart';

class PosterQuota {
  const PosterQuota({
    required this.tier,
    required this.periodKey,
    required this.planLimit,
    required this.planUsed,
    required this.planRemaining,
    required this.creditBalance,
    required this.totalRemaining,
    required this.canGenerate,
  });

  final String tier;
  final String periodKey;
  final int planLimit;
  final int planUsed;
  final int planRemaining;
  final int creditBalance;
  final int totalRemaining;
  final bool canGenerate;

  factory PosterQuota.fromJson(Map<String, dynamic> json) {
    return PosterQuota(
      tier: json['tier']?.toString() ?? 'free',
      periodKey: json['periodKey']?.toString() ?? '',
      planLimit: (json['planLimit'] as num?)?.toInt() ?? 0,
      planUsed: (json['planUsed'] as num?)?.toInt() ?? 0,
      planRemaining: (json['planRemaining'] as num?)?.toInt() ?? 0,
      creditBalance: (json['creditBalance'] as num?)?.toInt() ?? 0,
      totalRemaining: (json['totalRemaining'] as num?)?.toInt() ?? 0,
      canGenerate: json['canGenerate'] == true,
    );
  }
}

class PosterJob {
  const PosterJob({
    required this.id,
    required this.status,
    required this.progress,
    this.resultUrl,
    this.titleEn,
    this.subtitleEn,
    this.sourcePhotoId,
    this.errorCode,
    this.errorMessage,
  });

  final String id;
  final String status;
  final int progress;
  final String? resultUrl;
  final String? titleEn;
  final String? subtitleEn;
  final String? sourcePhotoId;
  final String? errorCode;
  final String? errorMessage;

  bool get isCompleted => status == 'completed';
  bool get isFailed => status == 'failed';
  bool get isTerminal => isCompleted || isFailed || status == 'cancelled';

  factory PosterJob.fromJson(Map<String, dynamic> json) {
    return PosterJob(
      id: json['id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'queued',
      progress: (json['progress'] as num?)?.toInt() ?? 0,
      resultUrl: json['resultUrl']?.toString(),
      titleEn: json['titleEn']?.toString(),
      subtitleEn: json['subtitleEn']?.toString(),
      sourcePhotoId: json['sourcePhotoId']?.toString(),
      errorCode: json['errorCode']?.toString(),
      errorMessage: json['errorMessage']?.toString(),
    );
  }
}

/// AI 明信片海报 API。
class PosterService {
  PosterService._();

  static final PosterService instance = PosterService._();

  final ApiClient _api = ApiClient.instance;

  Future<PosterQuota> fetchQuota() {
    return AuthService.instance.withFreshToken((String? token) async {
      final Map<String, dynamic> json =
          await _api.get('/v1/poster/quota', accessToken: token);
      return PosterQuota.fromJson(json);
    });
  }

  Future<PosterQuota> purchaseCredits({int packCount = 1}) {
    return AuthService.instance.withFreshToken((String? token) async {
      await _api.post(
        '/v1/poster/credits/purchase',
        accessToken: token,
        body: <String, dynamic>{'packCount': packCount},
      );
      return fetchQuota();
    });
  }

  Future<String> uploadSource({
    required Uint8List bytes,
    required String filename,
    String? mimeType,
    void Function(double progress)? onSendProgress,
  }) {
    return AuthService.instance.withFreshToken((String? token) async {
      final Map<String, dynamic> json = await _api.postMultipart(
        '/v1/poster/uploads',
        fieldName: 'file',
        filename: filename,
        bytes: bytes,
        mimeType: mimeType ?? 'image/jpeg',
        accessToken: token,
        onSendProgress: onSendProgress,
      );
      final String? key = json['objectKey']?.toString();
      if (key == null || key.isEmpty) {
        throw ApiException('上传成功但未返回 objectKey');
      }
      return key;
    });
  }

  Future<PosterJob> createJob({
    required String sourceObjectKey,
    String? cityName,
    String? locationId,
    String? sourcePhotoId,
  }) {
    return AuthService.instance.withFreshToken((String? token) async {
      final Map<String, dynamic> json = await _api.post(
        '/v1/poster/jobs',
        accessToken: token,
        body: <String, dynamic>{
          'sourceObjectKey': sourceObjectKey,
          if (cityName != null && cityName.isNotEmpty) 'cityName': cityName,
          if (locationId != null && locationId.isNotEmpty)
            'locationId': locationId,
          if (sourcePhotoId != null && sourcePhotoId.isNotEmpty)
            'sourcePhotoId': sourcePhotoId,
        },
      );
      return PosterJob.fromJson(json);
    });
  }

  /// 同一游记照片最近一次成功成品；没有则返回 null。
  Future<PosterJob?> latestBySourcePhoto(String sourcePhotoId) {
    return AuthService.instance.withFreshToken((String? token) async {
      try {
        final Map<String, dynamic> json = await _api.get(
          '/v1/poster/jobs/latest?sourcePhotoId=$sourcePhotoId',
          accessToken: token,
        );
        final PosterJob job = PosterJob.fromJson(json);
        return job.isCompleted ? job : null;
      } on ApiException catch (e) {
        if (e.statusCode == 404) {
          return null;
        }
        rethrow;
      }
    });
  }

  Future<PosterJob> getJob(String jobId) {
    return AuthService.instance.withFreshToken((String? token) async {
      final Map<String, dynamic> json =
          await _api.get('/v1/poster/jobs/$jobId', accessToken: token);
      return PosterJob.fromJson(json);
    });
  }

  /// 轮询直到完成 / 失败；[onUpdate] 可刷新进度 UI。
  Future<PosterJob> waitUntilDone(
    String jobId, {
    Duration interval = const Duration(milliseconds: 800),
    Duration timeout = const Duration(minutes: 8),
    void Function(PosterJob job)? onUpdate,
  }) async {
    final DateTime deadline = DateTime.now().add(timeout);
    PosterJob latest = await getJob(jobId);
    onUpdate?.call(latest);
    while (!latest.isTerminal) {
      if (DateTime.now().isAfter(deadline)) {
        throw ApiException('生成超时，请稍后在任务列表重试');
      }
      await Future<void>.delayed(interval);
      latest = await getJob(jobId);
      onUpdate?.call(latest);
    }
    if (latest.isFailed) {
      throw ApiException(
        latest.errorMessage ?? '明信片生成失败',
        code: latest.errorCode,
      );
    }
    return latest;
  }

  Future<Uint8List> downloadResult(String jobId) {
    return AuthService.instance.withFreshToken((String? token) async {
      final List<int> bytes =
          await _api.getBytes('/v1/poster/jobs/$jobId/result', accessToken: token);
      return Uint8List.fromList(bytes);
    });
  }
}
