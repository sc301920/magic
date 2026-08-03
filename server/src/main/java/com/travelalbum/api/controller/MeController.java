package com.travelalbum.api.controller;

import com.travelalbum.api.dto.AuthDtos.UserProfileResponse;
import com.travelalbum.api.dto.LocationDtos.TravelStatsResponse;
import com.travelalbum.security.CurrentUser;
import com.travelalbum.service.AccountDeletionService;
import com.travelalbum.service.AuthService;
import com.travelalbum.service.TravelStatsService;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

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
