package com.travelalbum.api.dto;

import java.time.Instant;
import java.util.List;

public final class HelpDtos {

    private HelpDtos() {}

    public record HelpFaqItem(
            String id,
            String section,
            String question,
            String answer,
            int sortOrder
    ) {}

    public record HelpFaqSection(
            String title,
            List<HelpFaqItem> items
    ) {}

    public record HelpFaqResponse(
            List<HelpFaqSection> sections,
            Instant updatedAt
    ) {}
}
