package com.travelalbum.api.controller;

import com.travelalbum.api.dto.PosterDtos.*;
import com.travelalbum.security.CurrentUser;
import com.travelalbum.service.poster.PosterJobService;
import jakarta.validation.Valid;
import org.springframework.core.io.Resource;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/v1/poster")
public class PosterController {

    private final PosterJobService posterJobService;

    public PosterController(PosterJobService posterJobService) {
        this.posterJobService = posterJobService;
    }

    @GetMapping("/quota")
    public PosterQuotaResponse quota() {
        return posterJobService.quota(CurrentUser.requireUserId());
    }

    @PostMapping("/credits/purchase")
    public PurchaseCreditsResponse purchaseCredits(@RequestBody(required = false) PurchaseCreditsRequest body) {
        Integer packCount = body == null ? 1 : body.packCount();
        return posterJobService.purchaseCredits(CurrentUser.requireUserId(), packCount);
    }

    @PostMapping("/upload-credential")
    public UploadCredentialResponse uploadCredential() {
        return posterJobService.createUploadCredential(CurrentUser.requireUserId());
    }

    @PostMapping(value = "/uploads", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public UploadSourceResponse upload(@RequestPart("file") MultipartFile file) {
        return posterJobService.uploadSource(CurrentUser.requireUserId(), file);
    }

    @PostMapping("/jobs")
    public PosterJobResponse createJob(@Valid @RequestBody CreatePosterJobRequest body) {
        return posterJobService.createJob(CurrentUser.requireUserId(), body);
    }

    @GetMapping("/jobs")
    public List<PosterJobResponse> listJobs() {
        return posterJobService.listMine(CurrentUser.requireUserId());
    }

    @GetMapping("/jobs/latest")
    public PosterJobResponse latestByPhoto(@RequestParam UUID sourcePhotoId) {
        return posterJobService.latestBySourcePhoto(CurrentUser.requireUserId(), sourcePhotoId);
    }

    @GetMapping("/jobs/{id}")
    public PosterJobResponse getJob(@PathVariable UUID id) {
        return posterJobService.getJob(CurrentUser.requireUserId(), id);
    }

    @GetMapping("/jobs/{id}/result")
    public ResponseEntity<Resource> result(@PathVariable UUID id) {
        return posterJobService.resultFile(CurrentUser.requireUserId(), id);
    }
}
