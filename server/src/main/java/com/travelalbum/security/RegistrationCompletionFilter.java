package com.travelalbum.security;

import com.travelalbum.domain.entity.Profile;
import com.travelalbum.domain.repository.ProfileRepository;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.MediaType;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Set;
import java.util.UUID;

/**
 * 未完成注册资料的账号，禁止访问业务 API（可完善资料、拉当前用户、登出、刷新 Token）。
 */
@Component
public class RegistrationCompletionFilter extends OncePerRequestFilter {

    private static final Set<String> ALLOWED_PREFIXES = Set.of(
            "/v1/auth/register/complete",
            "/v1/auth/logout",
            "/v1/auth/token/refresh",
            "/v1/me"
    );

    private final ProfileRepository profileRepository;

    public RegistrationCompletionFilter(ProfileRepository profileRepository) {
        this.profileRepository = profileRepository;
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain) throws ServletException, IOException {
        String path = request.getRequestURI();
        if (!path.startsWith("/v1/")) {
            filterChain.doFilter(request, response);
            return;
        }
        if (path.startsWith("/v1/admin")) {
            filterChain.doFilter(request, response);
            return;
        }
        if (path.startsWith("/v1/internal")) {
            filterChain.doFilter(request, response);
            return;
        }
        if (path.startsWith("/v1/help")) {
            filterChain.doFilter(request, response);
            return;
        }
        if (path.startsWith("/v1/achievements")) {
            filterChain.doFilter(request, response);
            return;
        }
        if (path.startsWith("/v1/subscription/plans")) {
            filterChain.doFilter(request, response);
            return;
        }
        for (String allowed : ALLOWED_PREFIXES) {
            if (path.equals(allowed) || path.startsWith(allowed + "/")) {
                filterChain.doFilter(request, response);
                return;
            }
        }

        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !(auth.getPrincipal() instanceof UUID userId)) {
            filterChain.doFilter(request, response);
            return;
        }

        Profile profile = profileRepository.findById(userId).orElse(null);
        if (profile != null && !profile.isRegistrationCompleted()) {
            response.setStatus(HttpServletResponse.SC_FORBIDDEN);
            response.setCharacterEncoding(StandardCharsets.UTF_8.name());
            response.setContentType(MediaType.APPLICATION_JSON_VALUE);
            response.getWriter().write(
                    "{\"code\":\"registration_incomplete\",\"message\":\"请先完善注册资料\"}");
            return;
        }

        filterChain.doFilter(request, response);
    }
}
