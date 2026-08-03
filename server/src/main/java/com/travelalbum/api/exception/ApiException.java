package com.travelalbum.api.exception;

import org.springframework.http.HttpStatus;

public class ApiException extends RuntimeException {

    private final String code;
    private final HttpStatus status;
    private final Integer retryAfter;

    public ApiException(String code, String message, HttpStatus status) {
        this(code, message, status, null);
    }

    public ApiException(String code, String message, HttpStatus status, Integer retryAfter) {
        super(message);
        this.code = code;
        this.status = status;
        this.retryAfter = retryAfter;
    }

    public String getCode() { return code; }
    public HttpStatus getStatus() { return status; }
    public Integer getRetryAfter() { return retryAfter; }
}
