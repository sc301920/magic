package com.travelalbum.api.controller;

import com.travelalbum.api.dto.AdminDtos.*;
import com.travelalbum.domain.entity.LocationPhoto;
import com.travelalbum.service.AdminService;
import com.travelalbum.service.PhotoStorageService;
import jakarta.validation.Valid;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.InputStreamResource;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/v1/admin")
public class AdminController {

    private final AdminService adminService;
    private final PhotoStorageService photoStorageService;

    public AdminController(AdminService adminService, PhotoStorageService photoStorageService) {
        this.adminService = adminService;
        this.photoStorageService = photoStorageService;
    }

    @PostMapping("/auth/login")
    public AdminLoginResponse login(@Valid @RequestBody AdminLoginRequest req) {
        return adminService.login(req);
    }

    @GetMapping("/users")
    public PageResponse<AdminUserItem> users(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String role,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return adminService.listUsers(keyword, role, page, size);
    }

    @PutMapping("/users/{id}")
    public AdminUserItem updateUser(@PathVariable UUID id, @RequestBody UpdateUserRequest req) {
        return adminService.updateUser(id, req);
    }

    @GetMapping("/users/{id}/avatar")
    public ResponseEntity<Resource> userAvatar(@PathVariable UUID id) throws Exception {
        Path file = adminService.resolveUserAvatar(id);
        Resource resource = new FileSystemResource(file);
        String contentType = Files.probeContentType(file);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(
                        contentType != null ? contentType : MediaType.IMAGE_JPEG_VALUE))
                .header(HttpHeaders.CACHE_CONTROL, "private, max-age=300")
                .body(resource);
    }

    @GetMapping("/orders")
    public PageResponse<AdminOrderItem> orders(
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return adminService.listOrders(status, keyword, page, size);
    }

    @GetMapping("/help")
    public List<HelpArticleItem> help() {
        return adminService.listHelpArticles(false);
    }

    @PostMapping("/help")
    public HelpArticleItem createHelp(@Valid @RequestBody UpsertHelpArticleRequest req) {
        return adminService.createHelp(req);
    }

    @PutMapping("/help/{id}")
    public HelpArticleItem updateHelp(@PathVariable UUID id, @Valid @RequestBody UpsertHelpArticleRequest req) {
        return adminService.updateHelp(id, req);
    }

    @DeleteMapping("/help/{id}")
    public ResponseEntity<Void> deleteHelp(@PathVariable UUID id) {
        adminService.deleteHelp(id);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/feedbacks")
    public PageResponse<AdminFeedbackItem> feedbacks(
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return adminService.listFeedbacks(status, keyword, page, size);
    }

    @PostMapping("/feedbacks/{id}/reply")
    public AdminFeedbackItem replyFeedback(
            @PathVariable UUID id,
            @Valid @RequestBody ReplyFeedbackRequest req) {
        return adminService.replyFeedback(id, req);
    }

    @GetMapping("/plans")
    public List<AdminPlanItem> plans() {
        return adminService.listPlans();
    }

    @PutMapping("/plans/{tier}")
    public AdminPlanItem updatePlan(@PathVariable String tier, @RequestBody UpsertPlanRequest req) {
        return adminService.updatePlan(tier, req);
    }

    @GetMapping("/photos")
    public PageResponse<AdminPhotoItem> photos(
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return adminService.listPhotos(status, keyword, page, size);
    }

    @PostMapping("/photos/{id}/moderate")
    public AdminPhotoItem moderatePhoto(
            @PathVariable UUID id,
            @Valid @RequestBody ModeratePhotoRequest req) {
        return adminService.moderatePhoto(id, req);
    }

    @GetMapping("/photos/{id}/file")
    public ResponseEntity<Resource> photoFile(@PathVariable UUID id) {
        LocationPhoto photo = adminService.requirePhoto(id);
        InputStream stream = photoStorageService.open(photo.getStoragePath());
        String media = photoStorageService.contentType(photo.getStoragePath(), photo.getMimeType());
        long length = photoStorageService.contentLength(photo.getStoragePath());
        ResponseEntity.BodyBuilder builder = ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(media))
                .header(HttpHeaders.CACHE_CONTROL, "private, max-age=60");
        if (length >= 0) {
            builder.contentLength(length);
        }
        return builder.body(new InputStreamResource(stream));
    }

    @GetMapping("/travels")
    public PageResponse<AdminTravelItem> travels(
            @RequestParam(required = false) UUID userId,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return adminService.listTravels(userId, status, keyword, page, size);
    }
}
