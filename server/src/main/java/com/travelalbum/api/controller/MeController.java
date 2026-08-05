package com.travelalbum.api.controller;

import com.travelalbum.api.dto.AuthDtos.UpdateProfileRequest;
import com.travelalbum.api.dto.AuthDtos.UserProfileResponse;
import com.travelalbum.api.dto.LocationDtos.TravelStatsResponse;
import com.travelalbum.security.CurrentUser;
import com.travelalbum.service.AccountDeletionService;
import com.travelalbum.service.AuthService;
import com.travelalbum.service.TravelStatsService;
import jakarta.validation.Valid;
import org.springframework.core.io.Resource;
import org.springframework.core.io.UrlResource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;

@RestController
@RequestMapping("/v1")
public class MeController {

    private final AuthService authService;
    private final TravelStatsService travelStatsService;
    private final AccountDeletionService accountDeletionService;

    public MeController(
            AuthService authService,
            TravelStatsService travelStatsService,
            AccountDeletionService accountDeletionService) {
        this.authService = authService;
        this.travelStatsService = travelStatsService;
        this.accountDeletionService = accountDeletionService;
    }

    @GetMapping("/me")
    public UserProfileResponse getMe() {
        return authService.getCurrentUser(CurrentUser.requireUserId());
    }

    @PatchMapping("/me")
    public UserProfileResponse updateMe(@Valid @RequestBody UpdateProfileRequest body) {
        return authService.updateDisplayName(CurrentUser.requireUserId(), body);
    }

    @PostMapping(value = "/me/avatar", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public UserProfileResponse uploadAvatar(@RequestPart("file") MultipartFile file) {
        return authService.uploadAvatar(CurrentUser.requireUserId(), file);
    }

    @GetMapping("/files/avatars/me")
    public ResponseEntity<Resource> getMyAvatar() throws Exception {
        UUID userId = CurrentUser.requireUserId();
        Path file = authService.resolveAvatarFile(userId);
        Resource resource = new UrlResource(file.toUri());
        String probe = Files.probeContentType(file);
        MediaType mediaType = probe != null
                ? MediaType.parseMediaType(probe)
                : MediaType.IMAGE_JPEG;
        return ResponseEntity.ok()
                .contentType(mediaType)
                .header(HttpHeaders.CACHE_CONTROL, "private, max-age=60")
                .body(resource);
    }

    @GetMapping("/me/stats")
    public TravelStatsResponse getMyStats() {
        return travelStatsService.getMyStats(CurrentUser.requireUserId());
    }

    @DeleteMapping("/me")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteAccount() {
        accountDeletionService.requestDeletion(CurrentUser.requireUserId());
    }
}
