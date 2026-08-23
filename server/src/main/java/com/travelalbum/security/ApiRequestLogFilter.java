package com.travelalbum.security;

import com.travelalbum.domain.entity.ApiRequestLog;
import com.travelalbum.domain.repository.ApiRequestLogRepository;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.UUID;

@Component
public class ApiRequestLogFilter extends OncePerRequestFilter {

    private final ApiRequestLogRepository logRepository;

    public ApiRequestLogFilter(ApiRequestLogRepository logRepository) {
        this.logRepository = logRepository;
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        String path = request.getRequestURI();
        if ("OPTIONS".equalsIgnoreCase(request.getMethod())) {
            return true;
        }
        return path.startsWith("/h2-console")
                || path.startsWith("/swagger-ui")
                || path.startsWith("/v3/api-docs")
                || path.startsWith("/admin");
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain) throws ServletException, IOException {
        long start = System.currentTimeMillis();
        try {
            filterChain.doFilter(request, response);
        } finally {
            if (request.getRequestURI().startsWith("/v1/")) {
                saveLog(request, response, System.currentTimeMillis() - start);
            }
        }
    }

    private void saveLog(HttpServletRequest request, HttpServletResponse response, long durationMs) {
        try {
            ApiRequestLog log = new ApiRequestLog();
            log.setMethod(request.getMethod());
            log.setPath(truncate(request.getRequestURI(), 512));
            String qs = request.getQueryString();
            if (qs != null && !qs.isBlank()) {
                log.setQueryString(truncate(qs, 1024));
            }
            log.setStatusCode(response.getStatus());
            log.setDurationMs(durationMs);
            log.setUserId(resolveUserId());
            log.setClientIp(resolveClientIp(request));
            String ua = request.getHeader("User-Agent");
            if (ua != null) {
                log.setUserAgent(truncate(ua, 512));
            }
            logRepository.save(log);
        } catch (Exception ignored) {
            // 日志写入失败不影响业务
        }
    }

    private static UUID resolveUserId() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || auth.getPrincipal() == null) {
            return null;
        }
        Object principal = auth.getPrincipal();
        if (principal instanceof UUID uuid) {
            return uuid;
        }
        try {
            return UUID.fromString(principal.toString());
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private static String resolveClientIp(HttpServletRequest request) {
        String forwarded = request.getHeader("X-Forwarded-For");
        if (forwarded != null && !forwarded.isBlank()) {
            return forwarded.split(",")[0].trim();
        }
        return request.getRemoteAddr();
    }

    private static String truncate(String value, int max) {
        if (value == null) {
            return null;
        }
        return value.length() <= max ? value : value.substring(0, max);
    }
}
