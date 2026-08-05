package com.travelalbum.service.ai;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.travelalbum.api.dto.AiRecommendDtos.CityRecommendItemResponse;
import com.travelalbum.api.dto.AiRecommendDtos.CityRecommendRequest;
import com.travelalbum.api.dto.AiRecommendDtos.CityRecommendResponse;
import com.travelalbum.api.exception.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 基于 DeepSeek-V4-Flash 的城市推荐。
 */
@Service
public class AiCityRecommendService {

    private static final Pattern JSON_BLOCK = Pattern.compile(
            "\\{[\\s\\S]*\\}", Pattern.MULTILINE);

    private final DeepSeekClient deepSeekClient;
    private final ObjectMapper objectMapper;

    public AiCityRecommendService(DeepSeekClient deepSeekClient, ObjectMapper objectMapper) {
        this.deepSeekClient = deepSeekClient;
        this.objectMapper = objectMapper;
    }

    public CityRecommendResponse recommend(CityRecommendRequest req) {
        if (!deepSeekClient.isConfigured()) {
            throw new ApiException(
                    "ai_not_configured",
                    "DeepSeek 未配置，请设置 app.deepseek.api-key",
                    HttpStatus.SERVICE_UNAVAILABLE);
        }

        List<String> candidates = sanitizeNames(req.candidateNames());
        if (candidates.isEmpty()) {
            throw new ApiException("validation_error", "候选城市为空", HttpStatus.BAD_REQUEST);
        }

        Set<String> exclude = new LinkedHashSet<>(sanitizeNames(
                req.excludeNames() == null ? List.of() : req.excludeNames()));
        // 足迹城市一律排除
        exclude.addAll(sanitizeNames(req.visited() == null ? List.of() : req.visited()));
        List<String> available = candidates.stream()
                .filter(n -> !exclude.contains(n) && !isExcludedFuzzy(n, exclude))
                .toList();
        if (available.isEmpty()) {
            return new CityRecommendResponse(deepSeekClient.model(), true, List.of());
        }

        int month = req.month() == null ? LocalDate.now().getMonthValue() : req.month();
        boolean singleSlot = req.slot() != null && !req.slot().isBlank();
        String system = """
                你是「自游记」旅行 App 的城市推荐助手。
                只能从用户提供的候选城市中选择，禁止编造不在列表中的城市。
                严禁推荐「已去过」列表中的城市（足迹城市）。
                输出必须是严格 JSON，不要 Markdown，不要解释。
                JSON 结构：
                {"items":[{"slot":"bestNow|wishlistFirst|explore","cityName":"城市名","matchPercent":62到96的整数,"subtitle":"一句话副标题","bottomTag":"短标签","reason":"80到160字推荐理由","matchedThemes":["主题"]}]}
                """.stripIndent();

        StringBuilder user = new StringBuilder();
        user.append("当前月份：").append(month).append('\n');
        user.append("已去过（禁止推荐）：").append(joinOrNone(req.visited())).append('\n');
        user.append("想去清单：").append(joinOrNone(req.wishlist())).append('\n');
        user.append("排除：").append(joinOrNone(new ArrayList<>(exclude))).append('\n');
        user.append("候选城市：").append(String.join("、", available)).append('\n');
        if (singleSlot) {
            user.append("请只返回 1 条推荐，slot 固定为 ").append(req.slot().trim()).append("。\n");
        } else {
            user.append("请返回恰好 3 条推荐，slot 分别是 bestNow、wishlistFirst、explore，城市互不重复。\n");
            user.append("bestNow=现在最适合；wishlistFirst=优先想去清单；explore=探索小众或不同风格。\n");
        }
        user.append("若想去清单非空，wishlistFirst 尽量从想去清单中选，但仍不可选已去过的城市。\n");

        String raw = deepSeekClient.chatJson(system, user.toString());
        List<CityRecommendItemResponse> items = parseItems(raw, available, singleSlot ? 1 : 3);
        return new CityRecommendResponse(deepSeekClient.model(), true, items);
    }

    private List<CityRecommendItemResponse> parseItems(
            String raw, List<String> available, int limit) {
        String json = extractJson(raw);
        try {
            JsonNode root = objectMapper.readTree(json);
            JsonNode arr = root.path("items");
            if (!arr.isArray()) {
                throw new ApiException("ai_bad_response", "AI 返回格式不正确", HttpStatus.BAD_GATEWAY);
            }
            Set<String> availableSet = new LinkedHashSet<>(available);
            Set<String> used = new LinkedHashSet<>();
            List<CityRecommendItemResponse> out = new ArrayList<>();
            for (JsonNode node : arr) {
                if (out.size() >= limit) {
                    break;
                }
                String cityName = text(node, "cityName");
                if (cityName.isBlank() || !availableSet.contains(cityName) || used.contains(cityName)) {
                    // 尝试模糊匹配候选
                    cityName = fuzzyMatch(cityName, available);
                    if (cityName == null || used.contains(cityName)) {
                        continue;
                    }
                }
                used.add(cityName);
                String slot = normalizeSlot(text(node, "slot"), out.size());
                int match = node.path("matchPercent").asInt(78);
                match = Math.max(62, Math.min(96, match));
                String subtitle = defaultIfBlank(text(node, "subtitle"), "结合你的足迹，值得一去");
                String bottomTag = defaultIfBlank(text(node, "bottomTag"), "AI 推荐");
                String reason = defaultIfBlank(text(node, "reason"),
                        cityName + " 与你的旅行偏好较为匹配，适合近期安排。");
                List<String> themes = new ArrayList<>();
                JsonNode themesNode = node.path("matchedThemes");
                if (themesNode.isArray()) {
                    for (JsonNode t : themesNode) {
                        String v = t.asText("").trim();
                        if (!v.isEmpty()) {
                            themes.add(v);
                        }
                    }
                }
                out.add(new CityRecommendItemResponse(
                        slot, cityName, match, subtitle, bottomTag, reason, themes));
            }
            return out;
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            throw new ApiException(
                    "ai_bad_response",
                    "解析 AI 推荐失败",
                    HttpStatus.BAD_GATEWAY);
        }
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

    private static String fuzzyMatch(String name, List<String> available) {
        if (name == null || name.isBlank()) {
            return null;
        }
        String key = name.trim();
        for (String c : available) {
            if (c.equals(key) || c.contains(key) || key.contains(c)) {
                return c;
            }
        }
        return null;
    }

    private static String normalizeSlot(String raw, int index) {
        String s = raw == null ? "" : raw.trim();
        if ("bestNow".equals(s) || "wishlistFirst".equals(s) || "explore".equals(s)) {
            return s;
        }
        return switch (index) {
            case 0 -> "bestNow";
            case 1 -> "wishlistFirst";
            default -> "explore";
        };
    }

    private static List<String> sanitizeNames(List<String> names) {
        LinkedHashSet<String> set = new LinkedHashSet<>();
        if (names == null) {
            return List.of();
        }
        for (String n : names) {
            if (n == null) {
                continue;
            }
            String t = n.trim();
            if (t.isEmpty()) {
                continue;
            }
            set.add(t);
            String shortName = stripAdminSuffix(t);
            if (!shortName.isEmpty()) {
                set.add(shortName);
            }
        }
        return new ArrayList<>(set);
    }

    /** 候选名是否命中排除集（含「杭州/杭州市」这类前后缀差异）。 */
    private static boolean isExcludedFuzzy(String candidate, Set<String> exclude) {
        if (exclude.contains(candidate)) {
            return true;
        }
        String shortCand = stripAdminSuffix(candidate);
        if (shortCand.isEmpty()) {
            return false;
        }
        if (exclude.contains(shortCand)) {
            return true;
        }
        for (String e : exclude) {
            if (shortCand.equals(stripAdminSuffix(e))) {
                return true;
            }
        }
        return false;
    }

    private static String stripAdminSuffix(String name) {
        if (name == null || name.isBlank()) {
            return "";
        }
        return name.trim()
                .replaceAll("(特别行政区|地区|盟|市|县|林区)$", "");
    }

    private static String joinOrNone(List<String> names) {
        List<String> clean = sanitizeNames(names);
        return clean.isEmpty() ? "无" : String.join("、", clean);
    }

    private static String text(JsonNode node, String field) {
        JsonNode v = node.path(field);
        return v.isMissingNode() || v.isNull() ? "" : v.asText("").trim();
    }

    private static String defaultIfBlank(String v, String fallback) {
        return v == null || v.isBlank() ? fallback : v;
    }
}
