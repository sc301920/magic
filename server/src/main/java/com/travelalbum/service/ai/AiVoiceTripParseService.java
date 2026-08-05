package com.travelalbum.service.ai;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.travelalbum.api.dto.AiVoiceTripDtos.VoiceTripParseRequest;
import com.travelalbum.api.dto.AiVoiceTripDtos.VoiceTripParseResponse;
import com.travelalbum.api.exception.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 用 DeepSeek 把语音转写文本整理成结构化旅程字段。
 */
@Service
public class AiVoiceTripParseService {

    private static final Pattern JSON_BLOCK = Pattern.compile("\\{[\\s\\S]*\\}");

    private final DeepSeekClient deepSeekClient;
    private final ObjectMapper objectMapper;

    public AiVoiceTripParseService(DeepSeekClient deepSeekClient, ObjectMapper objectMapper) {
        this.deepSeekClient = deepSeekClient;
        this.objectMapper = objectMapper;
    }

    public VoiceTripParseResponse parse(VoiceTripParseRequest req) {
        if (!deepSeekClient.isConfigured()) {
            throw new ApiException(
                    "ai_not_configured",
                    "DeepSeek 未配置",
                    HttpStatus.SERVICE_UNAVAILABLE);
        }
        String transcript = req.transcript() == null ? "" : req.transcript().trim();
        if (transcript.isEmpty()) {
            throw new ApiException("validation_error", "转写文本为空", HttpStatus.BAD_REQUEST);
        }

        LocalDate today = LocalDate.now();
        if (req.today() != null && !req.today().isBlank()) {
            try {
                today = LocalDate.parse(req.today().trim());
            } catch (Exception ignored) {
                // keep today
            }
        }

        List<String> candidates = sanitize(req.candidateNames());
        if (candidates.size() > 400) {
            candidates = candidates.subList(0, 400);
        }

        String system = """
                你是「自游记」App 的旅程信息整理助手。
                用户会给出一段语音识别后的中文旅行描述，请提取结构化字段。
                只输出严格 JSON，不要 Markdown，不要解释。
                JSON 字段：
                {
                  "cityName": "城市或县名，尽量用地名简称如杭州、婺源；没有则为 null",
                  "startDate": "YYYY-MM-DD 或 null",
                  "endDate": "YYYY-MM-DD 或 null",
                  "fuzzyDateLabel": "模糊时间如 2025年夏天/去年国庆，精确日期时可为 null",
                  "durationDays": "整数天数或 null",
                  "companions": ["同行人姓名或称谓"],
                  "isSolo": true/false,
                  "description": "旅行感受短句，没有则为 null",
                  "dateNeedsConfirm": true/false
                }
                规则：
                1. 今天是 %s，相对时间（去年/今年/上周末/国庆）请换算成具体日期；无法准确到「日」时（如仅说今年3月、夏天），startDate/endDate 填 null，fuzzyDateLabel 填「2026年3月」这类年月或季节文案，并 dateNeedsConfirm=true。
                2. 若有候选城市列表，cityName 必须优先匹配列表中的名称（可去市/县后缀）。
                3. companions 不要把城市名、时间词当成同行人；独自出行时 isSolo=true 且 companions=[]。
                4. description 提取「最喜欢…」「感觉…」等感受，不要重复整段原文。
                5. 只有用户明确说到具体日（如 3月5日、五一当天）时，才填写 startDate/endDate。
                """.formatted(today);

        StringBuilder user = new StringBuilder();
        user.append("用户原话：").append(transcript).append('\n');
        if (!candidates.isEmpty()) {
            user.append("候选城市（优先从中选择）：")
                    .append(String.join("、", candidates))
                    .append('\n');
        }

        String raw = deepSeekClient.chatJson(system, user.toString(), 0.2, 800);
        return parseResponse(raw, candidates);
    }

    private VoiceTripParseResponse parseResponse(String raw, List<String> candidates) {
        String json = extractJson(raw);
        try {
            JsonNode root = objectMapper.readTree(json);
            String cityName = textOrNull(root, "cityName");
            cityName = matchCandidate(cityName, candidates);

            String startDate = normalizeDate(textOrNull(root, "startDate"));
            String endDate = normalizeDate(textOrNull(root, "endDate"));
            String fuzzy = textOrNull(root, "fuzzyDateLabel");
            Integer days = root.path("durationDays").isNull() || root.path("durationDays").isMissingNode()
                    ? null
                    : root.path("durationDays").asInt(0);
            if (days != null && days <= 0) {
                days = null;
            }

            List<String> companions = new ArrayList<>();
            JsonNode arr = root.path("companions");
            if (arr.isArray()) {
                for (JsonNode n : arr) {
                    String name = n.asText("").trim();
                    if (!name.isEmpty() && !companions.contains(name)) {
                        companions.add(name);
                    }
                }
            }
            boolean isSolo = root.path("isSolo").asBoolean(false);
            if (isSolo) {
                companions = List.of();
            }
            String description = textOrNull(root, "description");
            boolean needsConfirm = root.path("dateNeedsConfirm").asBoolean(
                    startDate == null && fuzzy != null);

            return new VoiceTripParseResponse(
                    deepSeekClient.model(),
                    true,
                    cityName,
                    startDate,
                    endDate,
                    fuzzy,
                    days,
                    companions,
                    isSolo,
                    description,
                    needsConfirm
            );
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            throw new ApiException(
                    "ai_bad_response",
                    "解析 AI 旅程信息失败",
                    HttpStatus.BAD_GATEWAY);
        }
    }

    private static String matchCandidate(String cityName, List<String> candidates) {
        if (cityName == null || cityName.isBlank()) {
            return null;
        }
        String key = cityName.trim();
        if (candidates.isEmpty()) {
            return key;
        }
        for (String c : candidates) {
            if (c.equals(key)) {
                return c;
            }
        }
        String shortKey = key.replaceAll("(特别行政区|自治区|市|县|州|盟)$", "");
        for (String c : candidates) {
            String shortC = c.replaceAll("(特别行政区|自治区|市|县|州|盟)$", "");
            if (c.contains(key) || key.contains(c) || shortC.equals(shortKey)) {
                return c;
            }
        }
        return key;
    }

    private static String normalizeDate(String raw) {
        if (raw == null || raw.isBlank() || "null".equalsIgnoreCase(raw)) {
            return null;
        }
        String s = raw.trim();
        if (s.matches("\\d{4}-\\d{2}-\\d{2}")) {
            return s;
        }
        Matcher m = Pattern.compile("(\\d{4})[./年-](\\d{1,2})[./月-](\\d{1,2})").matcher(s);
        if (m.find()) {
            return String.format(
                    "%s-%02d-%02d",
                    m.group(1),
                    Integer.parseInt(m.group(2)),
                    Integer.parseInt(m.group(3)));
        }
        return null;
    }

    private static String extractJson(String raw) {
        String trimmed = raw == null ? "" : raw.trim();
        if (trimmed.startsWith("```")) {
            int start = trimmed.indexOf('{');
            int end = trimmed.lastIndexOf('}');
            if (start >= 0 && end > start) {
                return trimmed.substring(start, end + 1);
            }
        }
        Matcher m = JSON_BLOCK.matcher(trimmed);
        if (m.find()) {
            return m.group();
        }
        return trimmed;
    }

    private static List<String> sanitize(List<String> names) {
        LinkedHashSet<String> set = new LinkedHashSet<>();
        if (names == null) {
            return List.of();
        }
        for (String n : names) {
            if (n == null) {
                continue;
            }
            String t = n.trim();
            if (!t.isEmpty()) {
                set.add(t);
            }
        }
        return new ArrayList<>(set);
    }

    private static String textOrNull(JsonNode node, String field) {
        JsonNode v = node.path(field);
        if (v.isMissingNode() || v.isNull()) {
            return null;
        }
        String t = v.asText("").trim();
        if (t.isEmpty() || "null".equalsIgnoreCase(t)) {
            return null;
        }
        return t;
    }
}
