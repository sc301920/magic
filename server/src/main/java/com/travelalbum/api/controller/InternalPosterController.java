package com.travelalbum.api.controller;

import com.travelalbum.api.dto.PosterDtos.PosterJobResponse;
import com.travelalbum.api.dto.PosterDtos.WorkerClaimResponse;
import com.travelalbum.api.dto.PosterDtos.WorkerProgressRequest;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.service.poster.PosterJobService;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/**
 * Node Worker 内部接口：用 X-Worker-Key 鉴权（不走用户 JWT）。
 */
@RestController
@RequestMapping("/v1/internal/poster")
public class InternalPosterController {

    private final PosterJobService posterJobService;
    private final String workerKey;

    public InternalPosterController(
            PosterJobService posterJobService,
            @Value("${app.poster.worker-key:dev-poster-worker-key}") String workerKey) {
        this.posterJobService = posterJobService;
        this.workerKey = workerKey == null ? "" : workerKey;
    }

    @GetMapping("/jobs/claim")
    public List<WorkerClaimResponse> claim(
            @RequestHeader(value = "X-Worker-Key", required = false) String key,
            @RequestParam(defaultValue = "1") int limit) {
        assertKey(key);
        return posterJobService.claimJobs(limit);
    }

    @PostMapping("/jobs/{id}/progress")
    public PosterJobResponse progress(
            @RequestHeader(value = "X-Worker-Key", required = false) String key,
            @PathVariable UUID id,
            @RequestBody WorkerProgressRequest body) {
        assertKey(key);
        return posterJobService.workerUpdate(id, body);
    }

    private void assertKey(String key) {
        if (workerKey.isBlank() || key == null || !workerKey.equals(key)) {
            throw new ApiException("unauthorized", "Worker Key 无效", HttpStatus.UNAUTHORIZED);
        }
    }
}
