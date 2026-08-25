package com.travelalbum.service;

import com.travelalbum.api.exception.ApiException;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.multipart.MultipartFile;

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

    private final OssObjectStore oss;
    private final String dirPrefix;

    public OssPhotoStorageService(
            OssObjectStore oss,
            @Value("${app.upload.oss.dir-prefix:private/photos/}") String dirPrefix) {
        this.oss = oss;
        this.dirPrefix = normalizePrefix(dirPrefix);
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
            oss.put(objectKey, in, file.getSize(), contentType);
            return new StoredFile(objectKey, contentType, (int) file.getSize(), oss.bucket(), true);
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            throw new ApiException("storage_error", "图片上传 OSS 失败", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    @Override
    public InputStream open(String storagePath) {
        return oss.open(storagePath);
    }

    @Override
    public String contentType(String storagePath, String fallbackMime) {
        return oss.contentType(storagePath, fallbackMime);
    }

    @Override
    public long contentLength(String storagePath) {
        return oss.contentLength(storagePath);
    }

    public OssObjectStore store() {
        return oss;
    }

    public String bucket() {
        return oss.bucket();
    }

    public String endpoint() {
        return oss.endpoint();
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
