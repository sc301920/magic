package com.travelalbum.api.dto;

public record ApiErrorResponse(
        String code,
        String message,
        Integer retryAfter
) {}
