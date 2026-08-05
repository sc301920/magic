package com.travelalbum.service.moderation;

import com.aliyun.green20220302.Client;
import com.aliyun.green20220302.models.ImageModerationRequest;
import com.aliyun.green20220302.models.ImageModerationResponse;
import com.aliyun.green20220302.models.ImageModerationResponseBody;
import com.aliyun.green20220302.models.TextModerationRequest;
import com.aliyun.green20220302.models.TextModerationResponse;
import com.aliyun.green20220302.models.TextModerationResponseBody;
import com.aliyun.teaopenapi.models.Config;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

import java.util.Base64;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

/**
 * 阿里云内容安全：图片审核增强版 + 文本审核。
 * <p>
 * 图片风险映射：none/low→PASS；medium→PENDING（人工）；high→BLOCK（可申请复审）；
 * 接口失败/超时→PENDING。
 */
@Service
@ConditionalOnProperty(name = "app.moderation.provider", havingValue = "aliyun")
public class AliyunGreenModerationService implements ContentModerationService {

    private static final Logger log = LoggerFactory.getLogger(AliyunGreenModerationService.class);

    private final String accessKeyId;
    private final String accessKeySecret;
    private final String region;
    private final String endpoint;
    private final String imageService;
    private final String textService;
    private final long timeoutMs;
    private final SensitiveWordFilter sensitiveWordFilter;
    private final ObjectMapper objectMapper;

    private volatile Client client;

    public AliyunGreenModerationService(
            @Value("${app.moderation.aliyun.access-key-id:}") String accessKeyId,
            @Value("${app.moderation.aliyun.access-key-secret:}") String accessKeySecret,
            @Value("${app.moderation.aliyun.region:cn-shanghai}") String region,
            @Value("${app.moderation.aliyun.endpoint:}") String endpoint,
            @Value("${app.moderation.aliyun.image-service:baselineCheck}") String imageService,
            @Value("${app.moderation.aliyun.text-service:comment_detection_pro}") String textService,
            @Value("${app.moderation.aliyun.timeout-ms:8000}") long timeoutMs,
            SensitiveWordFilter sensitiveWordFilter,
            ObjectMapper objectMapper) {
        this.accessKeyId = accessKeyId;
        this.accessKeySecret = accessKeySecret;
        this.region = region;
        this.endpoint = endpoint == null || endpoint.isBlank()
                ? "green-cip." + region + ".aliyuncs.com"
                : endpoint;
        this.imageService = imageService;
        this.textService = textService;
        this.timeoutMs = timeoutMs;
        this.sensitiveWordFilter = sensitiveWordFilter;
        this.objectMapper = objectMapper;
    }

    @Override
    public ModerationResult moderateImage(byte[] bytes) {
        if (bytes == null || bytes.length == 0) {
            return ModerationResult.pending("空图片", null);
        }
        if (!isConfigured()) {
            log.warn("Aliyun moderation not configured, image marked PENDING");
            return ModerationResult.pending("审核服务未配置");
        }
        try {
            ObjectNode params = objectMapper.createObjectNode();
            params.put("imageUrl", "data:image/jpeg;base64," + Base64.getEncoder().encodeToString(bytes));
            params.put("dataId", UUID.randomUUID().toString());
            return invokeImageModeration(params);
        } catch (Exception e) {
            log.warn("Aliyun image moderation failed: {}", e.getMessage());
            return ModerationResult.pending("审核服务暂时不可用，保持审核中");
        }
    }

    @Override
    public ModerationResult moderateImageOss(String bucket, String objectKey, String regionId) {
        if (!isConfigured()) {
            return ModerationResult.pending("审核服务未配置");
        }
        try {
            ObjectNode params = objectMapper.createObjectNode();
            params.put("ossBucketName", bucket);
            params.put("ossObjectName", objectKey);
            params.put("ossRegionId", regionId == null || regionId.isBlank() ? region : regionId);
            params.put("dataId", UUID.randomUUID().toString());
            return invokeImageModeration(params);
        } catch (Exception e) {
            log.warn("Aliyun OSS image moderation failed: {}", e.getMessage());
            return ModerationResult.pending("审核服务暂时不可用，保持审核中");
        }
    }

    @Override
    public ModerationResult moderateText(String text) {
        if (text == null || text.isBlank()) {
            return ModerationResult.pass();
        }

        SensitiveWordFilter.FilterOutcome local = sensitiveWordFilter.filter(text);
        String candidate = local.text() == null ? text : local.text();

        if (!isConfigured()) {
            if (local.changed()) {
                return ModerationResult.passFiltered(
                        candidate,
                        "已过滤敏感词：" + String.join("、", local.hits()));
            }
            log.warn("Aliyun moderation not configured, text marked PENDING");
            return ModerationResult.pending("审核服务未配置", null);
        }

        try {
            Client green = client();
            TextModerationRequest request = new TextModerationRequest();
            request.setService(textService);
            ObjectNode serviceParameters = objectMapper.createObjectNode();
            serviceParameters.put("content", candidate);
            request.setServiceParameters(objectMapper.writeValueAsString(serviceParameters));

            TextModerationResponse response = withTimeout(() -> green.textModeration(request));
            TextModerationResponseBody body = response.getBody();
            if (body == null || body.getCode() == null || body.getCode() != 200) {
                String msg = body != null ? body.getMessage() : "empty body";
                log.warn("Aliyun text moderation unexpected: {}", msg);
                return local.changed()
                        ? ModerationResult.passFiltered(candidate, "审核超时，已应用本地敏感词过滤")
                        : ModerationResult.pending("文本审核暂时不可用");
            }

            TextModerationResponseBody.TextModerationResponseBodyData data = body.getData();
            String labels = data == null ? null : data.getLabels();
            String reason = data == null ? null : data.getReason();
            if (labels != null && !labels.isBlank() && !"nonLabel".equalsIgnoreCase(labels)) {
                String filtered = filterByAliyunReason(candidate, reason);
                if (!filtered.equals(candidate) || local.changed()) {
                    return ModerationResult.passFiltered(filtered, "已过滤敏感内容");
                }
                return ModerationResult.block("内容包含不适宜信息，请修改后重试");
            }
            if (local.changed()) {
                return ModerationResult.passFiltered(
                        candidate,
                        "已过滤敏感词：" + String.join("、", local.hits()));
            }
            return ModerationResult.pass();
        } catch (Exception e) {
            log.warn("Aliyun text moderation failed: {}", e.getMessage());
            if (local.changed()) {
                return ModerationResult.passFiltered(candidate, "审核超时，已应用本地敏感词过滤");
            }
            return ModerationResult.pending("文本审核暂时不可用");
        }
    }

    private ModerationResult invokeImageModeration(ObjectNode serviceParameters) throws Exception {
        Client green = client();
        ImageModerationRequest request = new ImageModerationRequest();
        request.setService(imageService);
        request.setServiceParameters(objectMapper.writeValueAsString(serviceParameters));

        ImageModerationResponse response = withTimeout(() -> green.imageModeration(request));
        ImageModerationResponseBody body = response.getBody();
        if (body == null || body.getCode() == null || body.getCode() != 200) {
            String msg = body != null ? body.getMsg() : "empty body";
            log.warn("Aliyun image moderation unexpected: {}", msg);
            return ModerationResult.pending("审核服务返回异常，保持审核中");
        }
        ImageModerationResponseBody.ImageModerationResponseBodyData data = body.getData();
        if (data == null) {
            return ModerationResult.pending("审核无结果，保持审核中");
        }
        String riskLevel = data.getRiskLevel();
        String detail = summarizeImageLabels(data.getResult());
        return ModerationResult.fromImageRiskLevel(riskLevel, detail);
    }

    private String summarizeImageLabels(
            java.util.List<ImageModerationResponseBody.ImageModerationResponseBodyDataResult> results) {
        if (results == null || results.isEmpty()) {
            return null;
        }
        StringBuilder sb = new StringBuilder();
        for (ImageModerationResponseBody.ImageModerationResponseBodyDataResult item : results) {
            if (item.getLabel() == null || item.getLabel().isBlank()) {
                continue;
            }
            if (!sb.isEmpty()) {
                sb.append(',');
            }
            sb.append(item.getLabel());
        }
        return sb.isEmpty() ? null : sb.toString();
    }

    private String filterByAliyunReason(String text, String reasonJson) {
        if (reasonJson == null || reasonJson.isBlank()) {
            return text;
        }
        try {
            JsonNode root = objectMapper.readTree(reasonJson);
            JsonNode riskWords = root.get("riskWords");
            if (riskWords == null || !riskWords.isArray() || riskWords.isEmpty()) {
                return text;
            }
            String result = text;
            for (JsonNode node : riskWords) {
                String word = node.asText(null);
                if (word == null || word.isBlank()) {
                    continue;
                }
                result = result.replace(word, "*".repeat(word.length()));
            }
            return result;
        } catch (Exception e) {
            return text;
        }
    }

    private Client client() throws Exception {
        Client existing = this.client;
        if (existing != null) {
            return existing;
        }
        synchronized (this) {
            if (this.client == null) {
                Config config = new Config()
                        .setAccessKeyId(accessKeyId)
                        .setAccessKeySecret(accessKeySecret)
                        .setEndpoint(endpoint)
                        .setRegionId(region)
                        .setReadTimeout((int) timeoutMs)
                        .setConnectTimeout((int) Math.min(timeoutMs, 3000));
                this.client = new Client(config);
            }
            return this.client;
        }
    }

    private <T> T withTimeout(CallableWithException<T> callable) throws Exception {
        java.util.concurrent.ExecutorService executor =
                java.util.concurrent.Executors.newSingleThreadExecutor();
        try {
            return executor.submit(() -> {
                try {
                    return callable.call();
                } catch (Exception e) {
                    throw new RuntimeException(e);
                }
            }).get(timeoutMs, TimeUnit.MILLISECONDS);
        } catch (java.util.concurrent.TimeoutException e) {
            throw new Exception("moderation timeout", e);
        } catch (java.util.concurrent.ExecutionException e) {
            Throwable cause = e.getCause();
            if (cause instanceof RuntimeException re && re.getCause() instanceof Exception ex) {
                throw ex;
            }
            throw e;
        } finally {
            executor.shutdownNow();
        }
    }

    private boolean isConfigured() {
        return accessKeyId != null && !accessKeyId.isBlank()
                && accessKeySecret != null && !accessKeySecret.isBlank();
    }

    @FunctionalInterface
    private interface CallableWithException<T> {
        T call() throws Exception;
    }
}
