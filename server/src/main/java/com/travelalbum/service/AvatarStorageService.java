package com.travelalbum.service;

import com.travelalbum.api.exception.ApiException;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.InputStreamResource;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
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
    private final boolean useOss;
    private final String avatarPrefix;
    private final ObjectProvider<OssObjectStore> ossProvider;

    public AvatarStorageService(
            @Value("${app.upload.avatars-dir:uploads/avatars}") String avatarsDir,
            @Value("${app.upload.provider:local}") String provider,
            @Value("${app.upload.oss.avatar-prefix:private/avatars/}") String avatarPrefix,
            ObjectProvider<OssObjectStore> ossProvider) {
        this.uploadRoot = Path.of(avatarsDir).toAbsolutePath().normalize();
        this.useOss = "oss".equalsIgnoreCase(provider);
        this.avatarPrefix = normalizePrefix(avatarPrefix);
        this.ossProvider = ossProvider;
    }

    public StoredFile store(UUID userId, MultipartFile file) {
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
            default -> ".jpg";
        };

        if (useOss) {
            OssObjectStore oss = requireOss();
            String prefix = avatarPrefix + userId + "/";
            oss.deleteByPrefix(prefix);
            String objectKey = prefix + "avatar" + ext;
            try (InputStream in = file.getInputStream()) {
                oss.put(objectKey, in, file.getSize(), contentType);
            } catch (IOException e) {
                throw new ApiException("storage_error", "头像保存失败", HttpStatus.INTERNAL_SERVER_ERROR);
            }
            return new StoredFile(objectKey, contentType, (int) file.getSize(), true);
        }

        String filename = "avatar" + ext;
        String relativePath = userId + "/" + filename;
        try {
            Path userDir = uploadRoot.resolve(userId.toString());
            Files.createDirectories(userDir);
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
            return new StoredFile(relativePath, contentType, (int) file.getSize(), false);
        } catch (IOException e) {
            throw new ApiException("storage_error", "头像保存失败", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    public AvatarContent openUserAvatar(UUID userId) {
        if (useOss) {
            OssObjectStore oss = requireOss();
            String prefix = avatarPrefix + userId + "/";
            // 约定单文件 avatar.*；用 list 取最新不划算，直接尝试常见扩展
            for (String ext : new String[]{".jpg", ".jpeg", ".png", ".webp"}) {
                String key = prefix + "avatar" + ext;
                long len = oss.contentLength(key);
                if (len >= 0) {
                    return new AvatarContent(
                            oss.open(key),
                            oss.contentType(key, mimeForExt(ext)),
                            len);
                }
            }
            throw new ApiException("not_found", "头像不存在", HttpStatus.NOT_FOUND);
        }
        Path file = resolveUserAvatar(userId);
        try {
            String probe = Files.probeContentType(file);
            return new AvatarContent(
                    Files.newInputStream(file),
                    probe != null ? probe : "image/jpeg",
                    Files.size(file));
        } catch (IOException e) {
            throw new ApiException("not_found", "头像不存在", HttpStatus.NOT_FOUND);
        }
    }

    /** 本地模式兼容：管理端旧逻辑。OSS 模式下请用 {@link #openUserAvatar}。 */
    public Path resolveUserAvatar(UUID userId) {
        if (useOss) {
            throw new ApiException("storage_error", "OSS 模式下请使用流式读取头像", HttpStatus.INTERNAL_SERVER_ERROR);
        }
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

    public Resource toResource(AvatarContent content) {
        return new InputStreamResource(content.stream());
    }

    private OssObjectStore requireOss() {
        OssObjectStore oss = ossProvider.getIfAvailable();
        if (oss == null) {
            throw new ApiException("storage_error", "OSS 未启用", HttpStatus.INTERNAL_SERVER_ERROR);
        }
        return oss;
    }

    private static String mimeForExt(String ext) {
        return switch (ext) {
            case ".png" -> "image/png";
            case ".webp" -> "image/webp";
            default -> "image/jpeg";
        };
    }

    private static String normalizePrefix(String prefix) {
        if (prefix == null || prefix.isBlank()) {
            return "private/avatars/";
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

    public record StoredFile(String storagePath, String mimeType, int fileSizeBytes, boolean oss) {}

    public record AvatarContent(InputStream stream, String contentType, long contentLength) {}
}
