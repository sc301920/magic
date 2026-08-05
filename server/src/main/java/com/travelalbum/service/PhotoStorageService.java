package com.travelalbum.service;

import org.springframework.web.multipart.MultipartFile;

import java.io.InputStream;
import java.util.UUID;

/** 旅行照片存储（本地磁盘或私有 OSS）。 */
public interface PhotoStorageService {

    StoredFile store(UUID userId, UUID locationId, MultipartFile file);

    /** 读取文件流（本地路径或从 OSS 拉取）。 */
    InputStream open(String storagePath);

    String contentType(String storagePath, String fallbackMime);

    long contentLength(String storagePath);

    record StoredFile(
            String storagePath,
            String mimeType,
            int fileSizeBytes,
            String storageBucket,
            boolean oss
    ) {}
}
