package com.travelalbum.api.controller;

import com.travelalbum.api.exception.ApiException;
import com.travelalbum.domain.entity.LocationPhoto;
import com.travelalbum.domain.repository.LocationPhotoRepository;
import com.travelalbum.security.CurrentUser;
import com.travelalbum.service.PhotoStorageService;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpStatus;
import org.springframework.core.io.UrlResource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.nio.file.Path;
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
    public ResponseEntity<Resource> getPhoto(@PathVariable UUID photoId) throws Exception {
        UUID userId = CurrentUser.requireUserId();
        LocationPhoto photo = photoRepository.findByIdAndUser_IdAndDeletedAtIsNull(photoId, userId)
                .orElseThrow(() -> new ApiException("not_found", "照片不存在", HttpStatus.NOT_FOUND));

        if (!"PASS".equals(photo.getModerationStatus())) {
            throw new ApiException(
                    "moderation_pending",
                    "审核中或未通过",
                    HttpStatus.FORBIDDEN);
        }

        Path file = photoStorageService.resolve(photo.getStoragePath());
        Resource resource = new UrlResource(file.toUri());
        MediaType mediaType = photo.getMimeType() != null
                ? MediaType.parseMediaType(photo.getMimeType())
                : MediaType.APPLICATION_OCTET_STREAM;

        return ResponseEntity.ok()
                .contentType(mediaType)
                .header(HttpHeaders.CACHE_CONTROL, "private, max-age=3600")
                .body(resource);
    }
}
