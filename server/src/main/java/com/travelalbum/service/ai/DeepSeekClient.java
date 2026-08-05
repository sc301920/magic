package com.travelalbum.service.ai;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.travelalbum.api.exception.ApiException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * DeepSeek OpenAI-compatible Chat Completions 客户端（默认 deepseek-v4-flash）。
 */
@Component
public class DeepSeekClient {

    private static final Logger log = LoggerFactory.getLogger(DeepSeekClient.class);

    private final ObjectMapper objectMapper;
    private final HttpClient httpClient;
    private final String apiKey;
    private final String baseUrl;
    private final String model;
    private final boolean enabled;

    public DeepSeekClient(
            ObjectMapper objectMapper,
            @Value("${app.deepseek.api-key:}") String apiKey,
            @Value("${app.deepseek.base-url:https://api.deepseek.com}") String baseUrl,
            @Value("${app.deepseek.model:deepseek-v4-flash}") String model,
            @Value("${app.deepseek.enabled:true}") boolean enabled) {
        this.objectMapper = objectMapper;
        this.apiKey = apiKey == null ? "" : apiKey.trim();
        this.baseUrl = trimTrailingSlash(baseUrl == null || baseUrl.isBlank()
                ? "https://api.deepseek.com"
                : baseUrl.trim());
        this.model = model == null || model.isBlank() ? "deepseek-v4-flash" : model.trim();
        this.enabled = enabled;
        this.httpClient = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(15))
                .build();
    }

    public boolean isConfigured() {
        return enabled && !apiKey.isBlank();
    }

    public String model() {
        return model;
    }

    public String chatJson(String systemPrompt, String userPrompt) {
        return chatJson(systemPrompt, userPrompt, 0.7, 1200);
    }

    public String chatJson(
            String systemPrompt,
            String userPrompt,
            double temperature,
            int maxTokens) {
        if (!isConfigured()) {
            throw new ApiException(
                    "ai_not_configured",
                    "DeepSeek API Key 未配置",
                    HttpStatus.SERVICE_UNAVAILABLE);
        }
        try {
            Map<String, Object> body = new LinkedHashMap<>();
            body.put("model", model);
            body.put("temperature", temperature);
            body.put("max_tokens", maxTokens);
            body.put("messages", List.of(
                    Map.of("role", "system", "content", systemPrompt),
                    Map.of("role", "user", "content", userPrompt)
            ));
            // V4 默认开启 thinking，结构化场景关闭以降低延迟
            body.put("thinking", Map.of("type", "disabled"));

            String json = objectMapper.writeValueAsString(body);
            HttpRequest request = HttpRequest.newBuilder()
                    .uri(URI.create(baseUrl + "/chat/completions"))
                    .timeout(Duration.ofSeconds(45))
                    .header("Authorization", "Bearer " + apiKey)
                    .header("Content-Type", MediaType.APPLICATION_JSON_VALUE)
                    .POST(HttpRequest.BodyPublishers.ofString(json, StandardCharsets.UTF_8))
                    .build();

            HttpResponse<String> response = httpClient.send(
                    request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                log.warn("DeepSeek API error status={} body={}",
                        response.statusCode(), truncate(response.body()));
                throw new ApiException(
                        "ai_upstream_error",
                        "DeepSeek 调用失败（" + response.statusCode() + "）",
                        HttpStatus.BAD_GATEWAY);
            }

            JsonNode root = objectMapper.readTree(response.body());
            JsonNode content = root.path("choices").path(0).path("message").path("content");
            if (content.isMissingNode() || content.asText().isBlank()) {
                throw new ApiException(
                        "ai_empty_response",
                        "DeepSeek 返回空内容",
                        HttpStatus.BAD_GATEWAY);
            }
            return content.asText();
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            log.warn("DeepSeek request failed: {}", e.toString());
            throw new ApiException(
                    "ai_upstream_error",
                    "DeepSeek 调用异常：" + e.getMessage(),
                    HttpStatus.BAD_GATEWAY);
        }
    }

    private static String trimTrailingSlash(String url) {
        if (url.endsWith("/")) {
            return url.substring(0, url.length() - 1);
        }
        return url;
    }

    private static String truncate(String s) {
        if (s == null) {
            return "";
        }
        return s.length() <= 300 ? s : s.substring(0, 300) + "...";
    }
}
