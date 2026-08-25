package com.travelalbum.service.poster;

import com.travelalbum.api.exception.ApiException;
import com.travelalbum.service.OssObjectStore;
import com.travelalbum.service.OssPhotoStorageService;
import com.travelalbum.service.PhotoStorageService;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Set;
import java.util.UUID;

/**
 * 明信片源图 / 成品存储。本地与 OSS 共用同一套路径约定：
 * posters/{userId}/source/{uuid}.jpg 、 posters/{userId}/result/{jobId}.jpg
 */
@Service
public class PosterStorageService {

    private static final Set<String> ALLOWED = Set.of(
            "image/jpeg", "image/jpg", "image/png", "image/webp");

    private final PhotoStorageService photoStorageService;
    private final ObjectProvider<OssPhotoStorageService> ossProvider;
    private final ObjectProvider<OssObjectStore> ossStoreProvider;
    private final Path localRoot;
    private final String provider;
    private final String ossBucket;
    private final String ossPrefix;

    public PosterStorageService(
            PhotoStorageService photoStorageService,
            ObjectProvider<OssPhotoStorageService> ossProvider,
            ObjectProvider<OssObjectStore> ossStoreProvider,
            @Value("${app.upload.provider:local}") String provider,
            @Value("${app.upload.photos-dir:uploads/photos}") String photosDir,
            @Value("${app.upload.oss.bucket:}") String ossBucket,
            @Value("${app.upload.oss.poster-prefix:private/posters/}") String ossPrefix) {
        this.photoStorageService = photoStorageService;
        this.ossProvider = ossProvider;
        this.ossStoreProvider = ossStoreProvider;
        this.provider = provider == null ? "local" : provider;
        this.localRoot = Path.of(photosDir).toAbsolutePath().normalize();
        this.ossBucket = ossBucket;
        this.ossPrefix = normalizePrefix(ossPrefix);
    }

    public boolean isOss() {
        return "oss".equalsIgnoreCase(provider);
    }

    public String bucketOrLocal() {
        if (isOss()) {
            return ossBucket == null || ossBucket.isBlank() ? "oss" : ossBucket;
        }
        return "posters";
    }

    public String newSourceObjectKey(UUID userId, String contentType) {
        String ext = extension(contentType);
        if (isOss()) {
            return ossPrefix + userId + "/source/" + UUID.randomUUID() + ext;
        }
        return "posters/" + userId + "/source/" + UUID.randomUUID() + ext;
    }

    public String newResultObjectKey(UUID userId, UUID jobId) {
        if (isOss()) {
            return ossPrefix + userId + "/result/" + jobId + ".jpg";
        }
        return "posters/" + userId + "/result/" + jobId + ".jpg";
    }

    public Stored storeSource(UUID userId, MultipartFile file) {
        validate(file);
        String contentType = file.getContentType().toLowerCase();
        String objectKey = newSourceObjectKey(userId, contentType);
        writeBytes(objectKey, file);
        return new Stored(objectKey, bucketOrLocal(), contentType, (int) file.getSize());
    }

    public void storeResultBytes(String objectKey, byte[] bytes, String contentType) {
        try {
            if (isOss()) {
                OssObjectStore oss = ossStoreProvider.getIfAvailable();
                if (oss == null) {
                    throw new ApiException("storage_error", "OSS 未启用", HttpStatus.INTERNAL_SERVER_ERROR);
                }
                oss.putBytes(objectKey, bytes, contentType != null ? contentType : "image/jpeg");
                return;
            }
            Path target = resolveLocal(objectKey);
            Files.createDirectories(target.getParent());
            Files.write(target, bytes);
        } catch (IOException e) {
            throw new ApiException("storage_error", "成品保存失败", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    public InputStream open(String objectKey) {
        if (isOss()) {
            try {
                return photoStorageService.open(objectKey);
            } catch (ApiException ex) {
                // fall through to local mirror
            }
        }
        try {
            return Files.newInputStream(resolveLocal(objectKey));
        } catch (IOException e) {
            throw new ApiException("not_found", "文件不存在", HttpStatus.NOT_FOUND);
        }
    }

    public long contentLength(String objectKey) {
        try {
            return Files.size(resolveLocal(objectKey));
        } catch (Exception e) {
            try {
                return photoStorageService.contentLength(objectKey);
            } catch (Exception ignored) {
                return -1;
            }
        }
    }

    public String contentType(String objectKey, String fallback) {
        if (objectKey.endsWith(".png")) {
            return "image/png";
        }
        if (objectKey.endsWith(".webp")) {
            return "image/webp";
        }
        return fallback != null ? fallback : "image/jpeg";
    }

    public Path resolveLocalPath(String objectKey) {
        return resolveLocal(objectKey);
    }

    private void writeBytes(String objectKey, MultipartFile file) {
        try {
            if (isOss()) {
                OssObjectStore oss = ossStoreProvider.getIfAvailable();
                if (oss == null) {
                    throw new ApiException("storage_error", "OSS 未启用", HttpStatus.INTERNAL_SERVER_ERROR);
                }
                try (InputStream in = file.getInputStream()) {
                    oss.put(objectKey, in, file.getSize(), file.getContentType());
                }
                return;
            }
            Path target = resolveLocal(objectKey);
            Files.createDirectories(target.getParent());
            file.transferTo(target);
        } catch (IOException e) {
            throw new ApiException("storage_error", "源图保存失败", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    private Path resolveLocal(String objectKey) {
        String key = objectKey;
        if (key.startsWith(ossPrefix)) {
            key = "posters/" + key.substring(ossPrefix.length());
        }
        Path resolved = localRoot.resolve(key).normalize();
        if (!resolved.startsWith(localRoot)) {
            throw new ApiException("forbidden", "非法文件路径", HttpStatus.FORBIDDEN);
        }
        return resolved;
    }

    private void validate(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new ApiException("validation_error", "请选择要上传的图片", HttpStatus.BAD_REQUEST);
        }
        String contentType = file.getContentType();
        if (contentType == null || !ALLOWED.contains(contentType.toLowerCase())) {
            throw new ApiException("validation_error", "仅支持 JPEG/PNG/WebP 图片", HttpStatus.BAD_REQUEST);
        }
    }

    private static String extension(String contentType) {
        return switch (contentType.toLowerCase()) {
            case "image/png" -> ".png";
            case "image/webp" -> ".webp";
            default -> ".jpg";
        };
    }

    private static String normalizePrefix(String prefix) {
        if (prefix == null || prefix.isBlank()) {
            return "private/posters/";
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

    public record Stored(String objectKey, String bucket, String mimeType, int fileSizeBytes) {}
}
