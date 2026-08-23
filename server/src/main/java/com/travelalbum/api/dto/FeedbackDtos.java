package com.travelalbum.api.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.time.Instant;
import java.util.List;

public final class FeedbackDtos {

    private FeedbackDtos() {}

    public record CreateFeedbackRequest(
            @NotBlank @Size(max = 1000) String content
    ) {}

    public record ReplyFeedbackRequest(
            @NotBlank @Size(max = 2000) String reply
    ) {}

    public record AppendFeedbackRequest(
            @NotBlank @Size(max = 1000) String content
    ) {}

    public record FeedbackMessageResponse(
            String id,
            String sender,
            String content,
            Instant createdAt
    ) {}

    public record FeedbackResponse(
            String id,
            String content,
            String status,
            String reply,
            Instant repliedAt,
            Instant createdAt,
            Instant updatedAt,
            List<FeedbackMessageResponse> messages,
            boolean hasUnreadStaffReply
    ) {}

    public record FeedbackUnreadResponse(long count) {}
}
