package com.travelalbum.service;

import com.travelalbum.api.exception.ApiException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Set;
import java.util.UUID;

@Service
@ConditionalOnProperty(name = "app.upload.provider", havingValue = "local", matchIfMissing = true)
public class LocalPhotoStorageService implements PhotoStorageService {

    private static final Set<String> ALLOWED_TYPES = Set.of(
            "image/jpeg", "image/jpg", "image/png", "image/webp", "image/heic");

    private final Path uploadRoot;

    public LocalPhotoStorageService(@Value("${app.upload.photos-dir:uploads/photos}") String photosDir) {
        this.uploadRoot = Path.of(photosDir).toAbsolutePath().normalize();
    }

    @Override
    public StoredFile store(UUID userId, UUID locationId, MultipartFile file) {
        validate(file);
        String contentType = file.getContentType().toLowerCase();
        String ext = extension(contentType);
        String filename = UUID.randomUUID() + ext;
        String relativePath = userId + "/" + locationId + "/" + filename;

        try {
            Path targetDir = uploadRoot.resolve(userId.toString()).resolve(locationId.toString());
            Files.createDirectories(targetDir);
            Path target = targetDir.resolve(filename);
            file.transferTo(target);
            return new StoredFile(relativePath, contentType, (int) file.getSize(), "photos", false);
        } catch (IOException e) {
            throw new ApiException("storage_error", "图片保存失败", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    @Override
    public InputStream open(String storagePath) {
        try {
            return Files.newInputStream(resolve(storagePath));
        } catch (IOException e) {
            throw new ApiException("not_found", "文件不存在", HttpStatus.NOT_FOUND);
        }
    }

    @Override
    public String contentType(String storagePath, String fallbackMime) {
        return fallbackMime != null ? fallbackMime : "application/octet-stream";
    }

    @Override
    public long contentLength(String storagePath) {
        try {
            return Files.size(resolve(storagePath));
        } catch (IOException e) {
            return -1;
        }
    }

    private Path resolve(String storagePath) {
        Path resolved = uploadRoot.resolve(storagePath).normalize();
        if (!resolved.startsWith(uploadRoot)) {
            throw new ApiException("forbidden", "非法文件路径", HttpStatus.FORBIDDEN);
        }
        if (!Files.exists(resolved)) {
            throw new ApiException("not_found", "文件不存在", HttpStatus.NOT_FOUND);
        }
        return resolved;
    }

    private static void validate(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new ApiException("validation_error", "请选择要上传的图片", HttpStatus.BAD_REQUEST);
        }
        String contentType = file.getContentType();
        if (contentType == null || !ALLOWED_TYPES.contains(contentType.toLowerCase())) {
            throw new ApiException("validation_error", "仅支持 JPEG/PNG/WebP 图片", HttpStatus.BAD_REQUEST);
        }
    }

    private static String extension(String contentType) {
        return switch (contentType) {
            case "image/png" -> ".png";
            case "image/webp" -> ".webp";
            case "image/heic" -> ".heic";
            default -> ".jpg";
        };
    }
}
