package com.travelalbum.api.dto;

import jakarta.validation.constraints.NotBlank;

import java.util.List;

public final class AiVoiceTripDtos {

    private AiVoiceTripDtos() {}

    public record VoiceTripParseRequest(
            @NotBlank String transcript,
            List<String> candidateNames,
            String today
    ) {}

    public record VoiceTripParseResponse(
            String model,
            boolean fromAi,
            String cityName,
            String startDate,
            String endDate,
            String fuzzyDateLabel,
            Integer durationDays,
            List<String> companions,
            boolean isSolo,
            String description,
            boolean dateNeedsConfirm
    ) {}
}
