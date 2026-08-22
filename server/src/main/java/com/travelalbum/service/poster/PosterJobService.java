package com.travelalbum.service.poster;

import com.travelalbum.api.dto.PosterDtos.*;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.domain.entity.PosterJob;
import com.travelalbum.domain.repository.PosterJobRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.InputStreamResource;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

@Service
public class PosterJobService {

    private static final Logger log = LoggerFactory.getLogger(PosterJobService.class);

    private static final List<String> TERMINAL_STATUSES = List.of("completed", "failed", "cancelled");

    private final PosterJobRepository jobRepository;
    private final PosterQuotaService quotaService;
    private final PosterStorageService storageService;
    private final boolean embeddedWorker;

    public PosterJobService(
            PosterJobRepository jobRepository,
            PosterQuotaService quotaService,
            PosterStorageService storageService,
            @Value("${app.poster.embedded-worker:true}") boolean embeddedWorker) {
        this.jobRepository = jobRepository;
        this.quotaService = quotaService;
        this.storageService = storageService;
        this.embeddedWorker = embeddedWorker;
    }

    @Transactional(readOnly = true)
    public PosterQuotaResponse quota(UUID userId) {
        return quotaService.getQuota(userId);
    }

    @Transactional
    public PurchaseCreditsResponse purchaseCredits(UUID userId, Integer packCount) {
        return quotaService.purchasePack(userId, packCount == null ? 1 : packCount);
    }

    public UploadCredentialResponse createUploadCredential(UUID userId) {
        String objectKey = storageService.newSourceObjectKey(userId, "image/jpeg");
        // 本地 / 无 STS 时：App 走服务端 multipart；OSS 生产可换成 STS 直传
        return new UploadCredentialResponse(
                storageService.isOss() ? "oss_sts_pending" : "server",
                "/v1/poster/uploads",
                objectKey,
                storageService.bucketOrLocal(),
                Instant.now().plus(30, ChronoUnit.MINUTES)
        );
    }

    @Transactional
    public UploadSourceResponse uploadSource(UUID userId, MultipartFile file) {
        PosterStorageService.Stored stored = storageService.storeSource(userId, file);
        return new UploadSourceResponse(
                stored.objectKey(),
                stored.bucket(),
                stored.mimeType(),
                stored.fileSizeBytes());
    }

    @Transactional
    public PosterJobResponse createJob(UUID userId, CreatePosterJobRequest req) {
        if (req.sourceObjectKey() == null || req.sourceObjectKey().isBlank()) {
            throw new ApiException("validation_error", "缺少源图 objectKey", HttpStatus.BAD_REQUEST);
        }
        if (!req.sourceObjectKey().contains(userId.toString())) {
            throw new ApiException("forbidden", "源图不属于当前用户", HttpStatus.FORBIDDEN);
        }

        PosterQuotaResponse q = quotaService.getQuota(userId);
        int inflight = countInflightJobs(userId);
        if (q.totalRemaining() <= inflight) {
            throw new ApiException(
                    "quota_exceeded",
                    "AI 明信片次数已用完，可升级会员或购买加购包",
                    HttpStatus.PAYMENT_REQUIRED);
        }

        PosterJob job = new PosterJob();
        job.setUserId(userId);
        job.setLocationId(req.locationId());
        job.setAlbumId(req.albumId());
        job.setSourcePhotoId(req.sourcePhotoId());
        job.setTemplateKey("ai_postcard");
        job.setStatus("queued");
        job.setSourceObjectKey(req.sourceObjectKey());
        job.setSourceBucket(storageService.bucketOrLocal());
        job.setProgress(5);
        jobRepository.save(job);

        if (embeddedWorker) {
            try {
                processEmbedded(job, req.cityName());
            } catch (Exception e) {
                log.warn("embedded postcard worker failed job={}", job.getId(), e);
                failJob(job, "compose_failed", e.getMessage() == null ? "合成失败" : e.getMessage());
            }
        }

        return toResponse(job);
    }

    @Transactional(readOnly = true)
    public PosterJobResponse getJob(UUID userId, UUID jobId) {
        PosterJob job = jobRepository.findByIdAndUserId(jobId, userId)
                .orElseThrow(() -> new ApiException("not_found", "任务不存在", HttpStatus.NOT_FOUND));
        return toResponse(job);
    }

    @Transactional(readOnly = true)
    public List<PosterJobResponse> listMine(UUID userId) {
        return jobRepository.findTop20ByUserIdOrderByCreatedAtDesc(userId).stream()
                .map(this::toResponse)
                .toList();
    }

    /** 同一游记照片最近一次成功成品（跨会话回显）。 */
    @Transactional(readOnly = true)
    public PosterJobResponse latestBySourcePhoto(UUID userId, UUID sourcePhotoId) {
        return jobRepository
                .findFirstByUserIdAndSourcePhotoIdAndStatusOrderByCreatedAtDesc(
                        userId, sourcePhotoId, "completed")
                .map(this::toResponse)
                .orElseThrow(() -> new ApiException("not_found", "暂无已生成的明信片", HttpStatus.NOT_FOUND));
    }

    public ResponseEntity<Resource> resultFile(UUID userId, UUID jobId) {
        PosterJob job = jobRepository.findByIdAndUserId(jobId, userId)
                .orElseThrow(() -> new ApiException("not_found", "任务不存在", HttpStatus.NOT_FOUND));
        if (!"completed".equals(job.getStatus()) || job.getResultObjectKey() == null) {
            throw new ApiException("not_ready", "成品尚未生成", HttpStatus.CONFLICT);
        }
        InputStream stream = storageService.open(job.getResultObjectKey());
        String media = storageService.contentType(job.getResultObjectKey(), "image/jpeg");
        long length = storageService.contentLength(job.getResultObjectKey());
        InputStreamResource resource = new InputStreamResource(stream);
        ResponseEntity.BodyBuilder builder = ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(media))
                .header(HttpHeaders.CACHE_CONTROL, "private, max-age=3600");
        if (length >= 0) {
            builder.contentLength(length);
        }
        return builder.body(resource);
    }

    /** Worker 认领队列任务。 */
    @Transactional
    public List<WorkerClaimResponse> claimJobs(int limit) {
        int n = Math.max(1, Math.min(10, limit));
        List<PosterJob> jobs = jobRepository.claimQueued(n);
        Instant now = Instant.now();
        return jobs.stream().map(job -> {
            job.setStatus("understanding");
            job.setProgress(15);
            job.setStartedAt(now);
            jobRepository.save(job);
            return new WorkerClaimResponse(
                    job.getId(),
                    job.getUserId(),
                    job.getSourceObjectKey(),
                    job.getSourceBucket(),
                    job.getTemplateKey());
        }).toList();
    }

    @Transactional
    public PosterJobResponse workerUpdate(UUID jobId, WorkerProgressRequest req) {
        PosterJob job = jobRepository.findById(jobId)
                .orElseThrow(() -> new ApiException("not_found", "任务不存在", HttpStatus.NOT_FOUND));
        if (req.status() != null && !req.status().isBlank()) {
            job.setStatus(req.status());
        }
        if (req.progress() != null) {
            job.setProgress(Math.max(0, Math.min(100, req.progress())));
        }
        if (req.titleEn() != null) {
            job.setTitleEn(req.titleEn());
        }
        if (req.subtitleEn() != null) {
            job.setSubtitleEn(req.subtitleEn());
        }
        if (req.abstractPrompt() != null) {
            job.setAbstractPrompt(req.abstractPrompt());
        }
        if (req.resultObjectKey() != null) {
            job.setResultObjectKey(req.resultObjectKey());
        }
        if (req.resultBucket() != null) {
            job.setResultBucket(req.resultBucket());
        }
        if (req.resultUrl() != null) {
            job.setResultUrl(req.resultUrl());
        }
        if ("completed".equals(job.getStatus())) {
            job.setProgress(100);
            job.setCompletedAt(Instant.now());
            if (job.getResultUrl() == null || job.getResultUrl().isBlank()) {
                job.setResultUrl("/v1/poster/jobs/" + job.getId() + "/result");
            }
            chargeQuotaIfNeeded(job);
        }
        if ("failed".equals(job.getStatus())) {
            job.setErrorCode(req.errorCode() != null ? req.errorCode() : "worker_failed");
            job.setErrorMessage(req.errorMessage());
            job.setCompletedAt(Instant.now());
            refundLegacyQuota(job);
        }
        jobRepository.save(job);
        return toResponse(job);
    }

    private void processEmbedded(PosterJob job, String cityName) throws Exception {
        job.setStatus("composing");
        job.setProgress(40);
        job.setStartedAt(Instant.now());
        jobRepository.save(job);

        Path source = storageService.resolveLocalPath(job.getSourceObjectKey());
        if (!Files.exists(source)) {
            throw new ApiException("not_found", "源图不存在", HttpStatus.NOT_FOUND);
        }

        String title = EditorialMockComposer.titleFromCity(cityName);
        EditorialMockComposer.Result result = EditorialMockComposer.compose(source, title);

        String resultKey = storageService.newResultObjectKey(job.getUserId(), job.getId());
        storageService.storeResultBytes(resultKey, result.jpegBytes(), "image/jpeg");

        job.setTitleEn(result.titleEn());
        job.setSubtitleEn(result.subtitleEn());
        job.setResultObjectKey(resultKey);
        job.setResultBucket(storageService.bucketOrLocal());
        job.setResultUrl("/v1/poster/jobs/" + job.getId() + "/result");
        job.setStatus("completed");
        job.setProgress(100);
        job.setCompletedAt(Instant.now());
        chargeQuotaIfNeeded(job);
        jobRepository.save(job);
    }

    private int countInflightJobs(UUID userId) {
        return (int) jobRepository.countByUserIdAndStatusNotIn(userId, TERMINAL_STATUSES);
    }

    /** 仅成功时扣次；失败不消耗配额。 */
    private void chargeQuotaIfNeeded(PosterJob job) {
        if (job.getQuotaSource() != null && !job.getQuotaSource().isBlank()) {
            return;
        }
        PosterQuotaResponse q = quotaService.getQuota(job.getUserId());
        if (!q.canGenerate()) {
            throw new ApiException(
                    "quota_exceeded",
                    "AI 明信片次数已用完，可升级会员或购买加购包",
                    HttpStatus.PAYMENT_REQUIRED);
        }
        job.setQuotaSource(quotaService.consumeOne(job.getUserId()));
    }

    /** 兼容旧任务：创建时已预扣，失败需退回。 */
    private void refundLegacyQuota(PosterJob job) {
        if (job.getQuotaSource() == null || job.getQuotaSource().isBlank()) {
            return;
        }
        quotaService.refundOne(job.getUserId(), job.getQuotaSource());
        job.setQuotaSource(null);
    }

    private void failJob(PosterJob job, String code, String message) {
        job.setStatus("failed");
        job.setErrorCode(code);
        job.setErrorMessage(message);
        job.setCompletedAt(Instant.now());
        refundLegacyQuota(job);
        jobRepository.save(job);
    }

    private PosterJobResponse toResponse(PosterJob job) {
        return new PosterJobResponse(
                job.getId(),
                job.getStatus(),
                job.getProgress(),
                job.getTemplateKey(),
                job.getResultUrl(),
                job.getTitleEn(),
                job.getSubtitleEn(),
                job.getSourcePhotoId(),
                job.getErrorCode(),
                job.getErrorMessage(),
                job.getCreatedAt(),
                job.getCompletedAt()
        );
    }
}
