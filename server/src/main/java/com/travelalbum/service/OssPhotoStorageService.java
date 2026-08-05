package com.travelalbum.service;

import com.aliyun.oss.OSS;
import com.aliyun.oss.OSSClientBuilder;
import com.aliyun.oss.model.OSSObject;
import com.aliyun.oss.model.ObjectMetadata;
import com.travelalbum.api.exception.ApiException;
import jakarta.annotation.PreDestroy;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
import java.util.Set;
import java.util.UUID;

/**
 * 私有 OSS 目录存储旅行照片。
 * 配置 {@code app.upload.provider=oss} 后启用。
 */
@Service
@ConditionalOnProperty(name = "app.upload.provider", havingValue = "oss")
public class OssPhotoStorageService implements PhotoStorageService {

    private static final Set<String> ALLOWED_TYPES = Set.of(
            "image/jpeg", "image/jpg", "image/png", "image/webp", "image/heic");

    private final OSS ossClient;
    private final String bucket;
    private final String dirPrefix;
    private final String endpoint;

    public OssPhotoStorageService(
            @Value("${app.upload.oss.endpoint}") String endpoint,
            @Value("${app.upload.oss.bucket}") String bucket,
            @Value("${app.upload.oss.access-key-id:${ALIYUN_ACCESS_KEY_ID:}}") String accessKeyId,
            @Value("${app.upload.oss.access-key-secret:${ALIYUN_ACCESS_KEY_SECRET:}}") String accessKeySecret,
            @Value("${app.upload.oss.dir-prefix:private/photos/}") String dirPrefix) {
        if (endpoint == null || endpoint.isBlank()
                || bucket == null || bucket.isBlank()
                || accessKeyId == null || accessKeyId.isBlank()
                || accessKeySecret == null || accessKeySecret.isBlank()) {
            throw new IllegalStateException(
                    "OSS upload enabled but endpoint/bucket/credentials are missing");
        }
        this.endpoint = endpoint;
        this.bucket = bucket;
        this.dirPrefix = normalizePrefix(dirPrefix);
        this.ossClient = new OSSClientBuilder().build(endpoint, accessKeyId, accessKeySecret);
    }

    @PreDestroy
    void shutdown() {
        if (ossClient != null) {
            ossClient.shutdown();
        }
    }

    @Override
    public StoredFile store(UUID userId, UUID locationId, MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new ApiException("validation_error", "请选择要上传的图片", HttpStatus.BAD_REQUEST);
        }
        String contentType = file.getContentType();
        if (contentType == null || !ALLOWED_TYPES.contains(contentType.toLowerCase())) {
            throw new ApiException("validation_error", "仅支持 JPEG/PNG/WebP 图片", HttpStatus.BAD_REQUEST);
        }
        contentType = contentType.toLowerCase();
        String ext = switch (contentType) {
            case "image/png" -> ".png";
            case "image/webp" -> ".webp";
            case "image/heic" -> ".heic";
            default -> ".jpg";
        };
        String objectKey = dirPrefix + userId + "/" + locationId + "/" + UUID.randomUUID() + ext;
        try (InputStream in = file.getInputStream()) {
            ObjectMetadata meta = new ObjectMetadata();
            meta.setContentType(contentType);
            meta.setContentLength(file.getSize());
            // 私有读写，不设公共读 ACL
            ossClient.putObject(bucket, objectKey, in, meta);
            return new StoredFile(objectKey, contentType, (int) file.getSize(), bucket, true);
        } catch (IOException e) {
            throw new ApiException("storage_error", "图片上传 OSS 失败", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    @Override
    public InputStream open(String storagePath) {
        try {
            OSSObject object = ossClient.getObject(bucket, storagePath);
            return object.getObjectContent();
        } catch (Exception e) {
            throw new ApiException("not_found", "文件不存在", HttpStatus.NOT_FOUND);
        }
    }

    @Override
    public String contentType(String storagePath, String fallbackMime) {
        try {
            ObjectMetadata meta = ossClient.getObjectMetadata(bucket, storagePath);
            if (meta.getContentType() != null && !meta.getContentType().isBlank()) {
                return meta.getContentType();
            }
        } catch (Exception ignored) {
            // fall through
        }
        return fallbackMime != null ? fallbackMime : "application/octet-stream";
    }

    @Override
    public long contentLength(String storagePath) {
        try {
            return ossClient.getObjectMetadata(bucket, storagePath).getContentLength();
        } catch (Exception e) {
            return -1;
        }
    }

    public String bucket() {
        return bucket;
    }

    public String endpoint() {
        return endpoint;
    }

    private static String normalizePrefix(String prefix) {
        if (prefix == null || prefix.isBlank()) {
            return "private/photos/";
        }
        String p = prefix.trim();
        if (p.startsWith("/")) {
            p = p.substring(1);
        }
        if (!p.endsWith("/")) {
            p = p + "/";
        }
        return p;
    }
}
