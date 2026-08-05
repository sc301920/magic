package com.travelalbum.service;

import com.travelalbum.api.exception.ApiException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Comparator;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Stream;

@Service
public class AvatarStorageService {

    private static final Set<String> ALLOWED_TYPES = Set.of(
            "image/jpeg", "image/jpg", "image/png", "image/webp");

    private final Path uploadRoot;

    public AvatarStorageService(
            @Value("${app.upload.avatars-dir:uploads/avatars}") String avatarsDir) {
        this.uploadRoot = Path.of(avatarsDir).toAbsolutePath().normalize();
    }

    public StoredFile store(UUID userId, MultipartFile file) {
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
            default -> ".jpg";
        };

        String filename = "avatar" + ext;
        String relativePath = userId + "/" + filename;

        try {
            Path userDir = uploadRoot.resolve(userId.toString());
            Files.createDirectories(userDir);
            // 清理旧头像文件
            try (Stream<Path> files = Files.list(userDir)) {
                files.filter(Files::isRegularFile)
                        .forEach(p -> {
                            try {
                                Files.deleteIfExists(p);
                            } catch (IOException ignored) {
                                // ignore
                            }
                        });
            }
            Path target = userDir.resolve(filename);
            file.transferTo(target);
            return new StoredFile(relativePath, contentType, (int) file.getSize());
        } catch (IOException e) {
            throw new ApiException("storage_error", "头像保存失败", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    public Path resolve(String storagePath) {
        Path resolved = uploadRoot.resolve(storagePath).normalize();
        if (!resolved.startsWith(uploadRoot)) {
            throw new ApiException("forbidden", "非法文件路径", HttpStatus.FORBIDDEN);
        }
        if (!Files.exists(resolved)) {
            throw new ApiException("not_found", "头像不存在", HttpStatus.NOT_FOUND);
        }
        return resolved;
    }

    public Path resolveUserAvatar(UUID userId) {
        Path userDir = uploadRoot.resolve(userId.toString());
        if (!Files.isDirectory(userDir)) {
            throw new ApiException("not_found", "头像不存在", HttpStatus.NOT_FOUND);
        }
        try (Stream<Path> files = Files.list(userDir)) {
            return files
                    .filter(Files::isRegularFile)
                    .max(Comparator.comparingLong(p -> p.toFile().lastModified()))
                    .orElseThrow(() -> new ApiException("not_found", "头像不存在", HttpStatus.NOT_FOUND));
        } catch (ApiException e) {
            throw e;
        } catch (IOException e) {
            throw new ApiException("not_found", "头像不存在", HttpStatus.NOT_FOUND);
        }
    }

    public record StoredFile(String storagePath, String mimeType, int fileSizeBytes) {}
}
