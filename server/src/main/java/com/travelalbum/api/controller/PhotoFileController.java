package com.travelalbum.api.controller;

import com.travelalbum.api.exception.ApiException;
import com.travelalbum.domain.entity.LocationPhoto;
import com.travelalbum.domain.repository.LocationPhotoRepository;
import com.travelalbum.security.CurrentUser;
import com.travelalbum.service.PhotoStorageService;
import org.springframework.core.io.InputStreamResource;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.io.InputStream;
import java.util.UUID;

@RestController
@RequestMapping("/v1/files/photos")
public class PhotoFileController {

    private final LocationPhotoRepository photoRepository;
    private final PhotoStorageService photoStorageService;

    public PhotoFileController(
            LocationPhotoRepository photoRepository,
            PhotoStorageService photoStorageService) {
        this.photoRepository = photoRepository;
        this.photoStorageService = photoStorageService;
    }

    @GetMapping("/{photoId}")
    public ResponseEntity<Resource> getPhoto(@PathVariable UUID photoId) {
        UUID userId = CurrentUser.requireUserId();
        LocationPhoto photo = photoRepository.findByIdAndUser_IdAndDeletedAtIsNull(photoId, userId)
                .orElseThrow(() -> new ApiException("not_found", "照片不存在", HttpStatus.NOT_FOUND));

        // 本人可查看审核中照片；未通过仍不开放文件流（前端展示占位并引导复审）。
        if ("BLOCK".equals(photo.getModerationStatus())) {
            throw new ApiException(
                    "moderation_blocked",
                    "照片未通过审核",
                    HttpStatus.FORBIDDEN);
        }

        InputStream stream = photoStorageService.open(photo.getStoragePath());
        String media = photoStorageService.contentType(photo.getStoragePath(), photo.getMimeType());
        long length = photoStorageService.contentLength(photo.getStoragePath());

        InputStreamResource resource = new InputStreamResource(stream);
        ResponseEntity.BodyBuilder builder = ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(media))
                .header(HttpHeaders.CACHE_CONTROL, "private, max-age=3600");
        if (length >= 0) {
            builder.contentLength(length);
        }
        return builder.body(resource);
    }
}
