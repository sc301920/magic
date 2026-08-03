package com.travelalbum.api.controller;

import com.travelalbum.api.dto.SubscriptionDtos;
import com.travelalbum.api.dto.SubscriptionDtos.*;
import com.travelalbum.security.CurrentUser;
import com.travelalbum.service.SubscriptionService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/v1")
public class SubscriptionController {

    private final SubscriptionService subscriptionService;

    public SubscriptionController(SubscriptionService subscriptionService) {
        this.subscriptionService = subscriptionService;
    }

    @GetMapping("/subscription/plans")
    public List<SubscriptionPlanResponse> listPlans() {
        return subscriptionService.listPlans();
    }

    @GetMapping("/me/subscription")
    public UserSubscriptionResponse getMySubscription() {
        return subscriptionService.getMySubscription(CurrentUser.requireUserId());
    }

    @PostMapping("/subscription/subscribe")
    public UserSubscriptionResponse subscribe(@Valid @RequestBody SubscribeRequest body) {
        return subscriptionService.subscribe(CurrentUser.requireUserId(), body);
    }

    @PostMapping("/subscription/restore")
    public UserSubscriptionResponse restore() {
        return subscriptionService.restorePurchases(CurrentUser.requireUserId());
    }
}
