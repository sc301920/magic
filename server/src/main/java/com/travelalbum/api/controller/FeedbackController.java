package com.travelalbum.api.controller;

import com.travelalbum.api.dto.FeedbackDtos.AppendFeedbackRequest;
import com.travelalbum.api.dto.FeedbackDtos.CreateFeedbackRequest;
import com.travelalbum.api.dto.FeedbackDtos.FeedbackResponse;
import com.travelalbum.api.dto.FeedbackDtos.FeedbackUnreadResponse;
import com.travelalbum.api.dto.FeedbackDtos.ReplyFeedbackRequest;
import com.travelalbum.security.CurrentUser;
import com.travelalbum.service.FeedbackService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/v1/feedback")
public class FeedbackController {

    private final FeedbackService feedbackService;

    public FeedbackController(FeedbackService feedbackService) {
        this.feedbackService = feedbackService;
    }

    @GetMapping
    public List<FeedbackResponse> listMine() {
        return feedbackService.listMine(CurrentUser.requireUserId());
    }

    @GetMapping("/unread-count")
    public FeedbackUnreadResponse unreadCount() {
        return new FeedbackUnreadResponse(
                feedbackService.unreadStaffReplyCount(CurrentUser.requireUserId()));
    }

    @PostMapping("/read-all")
    public FeedbackUnreadResponse markAllRead() {
        feedbackService.markAllStaffRepliesRead(CurrentUser.requireUserId());
        return new FeedbackUnreadResponse(0);
    }

    @GetMapping("/{id}")
    public FeedbackResponse getMine(@PathVariable UUID id) {
        return feedbackService.getMine(CurrentUser.requireUserId(), id);
    }

    @PostMapping("/{id}/read")
    public FeedbackResponse markRead(@PathVariable UUID id) {
        return feedbackService.markRead(CurrentUser.requireUserId(), id);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public FeedbackResponse create(@Valid @RequestBody CreateFeedbackRequest body) {
        return feedbackService.create(CurrentUser.requireUserId(), body);
    }

    /** 用户继续追问 */
    @PostMapping("/{id}/messages")
    public FeedbackResponse append(
            @PathVariable UUID id,
            @Valid @RequestBody AppendFeedbackRequest body) {
        return feedbackService.appendMine(CurrentUser.requireUserId(), id, body);
    }

    @PostMapping("/{id}/reply")
    public FeedbackResponse reply(
            @PathVariable UUID id,
            @Valid @RequestBody ReplyFeedbackRequest body) {
        return feedbackService.reply(CurrentUser.requireUserId(), id, body);
    }
}
