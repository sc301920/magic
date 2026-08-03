package com.travelalbum.service;

import com.travelalbum.api.exception.ApiException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Set;
import java.util.UUID;

@Service
public class PhotoStorageService {

    private static final Set<String> ALLOWED_TYPES = Set.of(
            "image/jpeg", "image/jpg", "image/png", "image/webp", "image/heic");

    private final Path uploadRoot;

    public PhotoStorageService(@Value("${app.upload.photos-dir:uploads/photos}") String photosDir) {
        this.uploadRoot = Path.of(photosDir).toAbsolutePath().normalize();
    }

    public StoredFile store(UUID userId, UUID locationId, MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new ApiException("validation_error", "请选择要上传的图片", HttpStatus.BAD_REQUEST);
        }
        String contentType = file.getContentType();
        if (contentType == null || !ALLOWED_TYPES.contains(contentType.toLowerCase())) {
            throw new ApiException("validation_error", "仅支持 JPEG/PNG/WebP 图片", HttpStatus.BAD_REQUEST);
        }

        String ext = switch (contentType.toLowerCase()) {
            case "image/png" -> ".png";
            case "image/webp" -> ".webp";
            case "image/heic" -> ".heic";
            default -> ".jpg";
        };

        String filename = UUID.randomUUID() + ext;
        String relativePath = userId + "/" + locationId + "/" + filename;

        try {
            Path targetDir = uploadRoot.resolve(userId.toString()).resolve(locationId.toString());
            Files.createDirectories(targetDir);
            Path target = targetDir.resolve(filename);
            file.transferTo(target);
            return new StoredFile(relativePath, contentType, (int) file.getSize());
        } catch (IOException e) {
            throw new ApiException("storage_error", "图片保存失败", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    public Path resolve(String storagePath) {
        Path resolved = uploadRoot.resolve(storagePath).normalize();
        if (!resolved.startsWith(uploadRoot)) {
            throw new ApiException("forbidden", "非法文件路径", HttpStatus.FORBIDDEN);
        }
        if (!Files.exists(resolved)) {
            throw new ApiException("not_found", "文件不存在", HttpStatus.NOT_FOUND);
        }
        return resolved;
    }

    public record StoredFile(String storagePath, String mimeType, int fileSizeBytes) {}
}
