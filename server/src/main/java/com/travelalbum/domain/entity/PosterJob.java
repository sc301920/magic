package com.travelalbum.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "poster_jobs")
public class PosterJob {

    @Id
    private UUID id = UUID.randomUUID();

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "location_id")
    private UUID locationId;

    @Column(name = "album_id")
    private UUID albumId;

    /** 游记照片 ID：下次进入同图可回显最新 completed 成品。 */
    @Column(name = "source_photo_id")
    private UUID sourcePhotoId;

    @Column(name = "template_key", nullable = false, length = 50)
    private String templateKey = "ai_postcard";

    @Column(nullable = false, length = 20)
    private String status = "queued";

    @Column(name = "source_object_key", nullable = false)
    private String sourceObjectKey;

    @Column(name = "source_bucket", length = 100)
    private String sourceBucket;

    @Column(name = "result_object_key")
    private String resultObjectKey;

    @Column(name = "result_bucket", length = 100)
    private String resultBucket;

    @Column(name = "result_url")
    private String resultUrl;

    @Column(name = "title_en", length = 120)
    private String titleEn;

    @Column(name = "subtitle_en", length = 200)
    private String subtitleEn;

    @Column(name = "abstract_prompt", columnDefinition = "TEXT")
    private String abstractPrompt;

    @Column(name = "error_code", length = 50)
    private String errorCode;

    @Column(name = "error_message")
    private String errorMessage;

    @Column(name = "quota_source", length = 20)
    private String quotaSource;

    @Column(nullable = false)
    private int progress = 0;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @Column(name = "started_at")
    private Instant startedAt;

    @Column(name = "completed_at")
    private Instant completedAt;

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public UUID getUserId() { return userId; }
    public void setUserId(UUID userId) { this.userId = userId; }
    public UUID getLocationId() { return locationId; }
    public void setLocationId(UUID locationId) { this.locationId = locationId; }
    public UUID getAlbumId() { return albumId; }
    public void setAlbumId(UUID albumId) { this.albumId = albumId; }
    public UUID getSourcePhotoId() { return sourcePhotoId; }
    public void setSourcePhotoId(UUID sourcePhotoId) { this.sourcePhotoId = sourcePhotoId; }
    public String getTemplateKey() { return templateKey; }
    public void setTemplateKey(String templateKey) { this.templateKey = templateKey; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public String getSourceObjectKey() { return sourceObjectKey; }
    public void setSourceObjectKey(String sourceObjectKey) { this.sourceObjectKey = sourceObjectKey; }
    public String getSourceBucket() { return sourceBucket; }
    public void setSourceBucket(String sourceBucket) { this.sourceBucket = sourceBucket; }
    public String getResultObjectKey() { return resultObjectKey; }
    public void setResultObjectKey(String resultObjectKey) { this.resultObjectKey = resultObjectKey; }
    public String getResultBucket() { return resultBucket; }
    public void setResultBucket(String resultBucket) { this.resultBucket = resultBucket; }
    public String getResultUrl() { return resultUrl; }
    public void setResultUrl(String resultUrl) { this.resultUrl = resultUrl; }
    public String getTitleEn() { return titleEn; }
    public void setTitleEn(String titleEn) { this.titleEn = titleEn; }
    public String getSubtitleEn() { return subtitleEn; }
    public void setSubtitleEn(String subtitleEn) { this.subtitleEn = subtitleEn; }
    public String getAbstractPrompt() { return abstractPrompt; }
    public void setAbstractPrompt(String abstractPrompt) { this.abstractPrompt = abstractPrompt; }
    public String getErrorCode() { return errorCode; }
    public void setErrorCode(String errorCode) { this.errorCode = errorCode; }
    public String getErrorMessage() { return errorMessage; }
    public void setErrorMessage(String errorMessage) { this.errorMessage = errorMessage; }
    public String getQuotaSource() { return quotaSource; }
    public void setQuotaSource(String quotaSource) { this.quotaSource = quotaSource; }
    public int getProgress() { return progress; }
    public void setProgress(int progress) { this.progress = progress; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public Instant getStartedAt() { return startedAt; }
    public void setStartedAt(Instant startedAt) { this.startedAt = startedAt; }
    public Instant getCompletedAt() { return completedAt; }
    public void setCompletedAt(Instant completedAt) { this.completedAt = completedAt; }
}
