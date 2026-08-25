package com.travelalbum.config;

import com.travelalbum.security.ApiRequestLogFilter;
import com.travelalbum.security.JwtAuthenticationFilter;
import com.travelalbum.security.RegistrationCompletionFilter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import java.util.List;

@Configuration
@EnableWebSecurity
public class SecurityConfig {

    private final JwtAuthenticationFilter jwtFilter;
    private final RegistrationCompletionFilter registrationCompletionFilter;
    private final ApiRequestLogFilter apiRequestLogFilter;

    public SecurityConfig(
            JwtAuthenticationFilter jwtFilter,
            RegistrationCompletionFilter registrationCompletionFilter,
            ApiRequestLogFilter apiRequestLogFilter) {
        this.jwtFilter = jwtFilter;
        this.registrationCompletionFilter = registrationCompletionFilter;
        this.apiRequestLogFilter = apiRequestLogFilter;
    }

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        http
                .csrf(AbstractHttpConfigurer::disable)
                .headers(h -> h.frameOptions(f -> f.sameOrigin()))
                .cors(c -> c.configurationSource(corsConfigurationSource()))
                .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers(
                                "/v3/api-docs/**",
                                "/swagger-ui/**",
                                "/swagger-ui.html",
                                "/h2-console/**"
                        ).permitAll()
                        .requestMatchers(
                                "/v1/auth/sms/**",
                                "/v1/auth/captcha/**",
                                "/v1/auth/password/login",
                                "/v1/auth/password/reset/**",
                                "/v1/auth/oauth/**",
                                "/v1/auth/token/refresh"
                        ).permitAll()
                        .requestMatchers(HttpMethod.GET, "/v1/subscription/plans").permitAll()
                        .requestMatchers(HttpMethod.GET, "/v1/help/**").permitAll()
                        .requestMatchers(HttpMethod.GET, "/v1/achievements").permitAll()
                        .requestMatchers("/v1/admin/auth/login").permitAll()
                        .requestMatchers("/admin", "/admin/", "/admin/**").permitAll()
                        .requestMatchers("/v1/internal/poster/**").permitAll()
                        .requestMatchers("/v1/admin/**").hasRole("ADMIN")
                        .requestMatchers("/v1/**").authenticated()
                        .anyRequest().permitAll())
                .addFilterBefore(jwtFilter, UsernamePasswordAuthenticationFilter.class)
                .addFilterAfter(registrationCompletionFilter, JwtAuthenticationFilter.class)
                .addFilterAfter(apiRequestLogFilter, RegistrationCompletionFilter.class);

        return http.build();
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration config = new CorsConfiguration();
        config.setAllowedOriginPatterns(List.of("*"));
        config.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        config.setAllowedHeaders(List.of("*"));
        config.setAllowCredentials(true);
        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", config);
        return source;
    }
}
