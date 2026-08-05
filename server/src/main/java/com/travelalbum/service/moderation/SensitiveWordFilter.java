package com.travelalbum.service.moderation;

import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.Resource;
import org.springframework.core.io.ResourceLoader;
import org.springframework.stereotype.Service;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * 本地敏感词过滤：命中后替换为等长「*」。
 * 词表来自 classpath 与配置项 {@code app.moderation.sensitive-words}。
 */
@Service
public class SensitiveWordFilter {

    private static final Logger log = LoggerFactory.getLogger(SensitiveWordFilter.class);

    private final ResourceLoader resourceLoader;
    private final List<String> extraWords;
    private List<String> words = List.of();

    public SensitiveWordFilter(
            ResourceLoader resourceLoader,
            @Value("${app.moderation.sensitive-words:}") String extraWordsCsv) {
        this.resourceLoader = resourceLoader;
        this.extraWords = parseCsv(extraWordsCsv);
    }

    @PostConstruct
    void load() {
        Set<String> loaded = new LinkedHashSet<>();
        loaded.addAll(extraWords);
        try {
            Resource resource = resourceLoader.getResource("classpath:moderation/sensitive-words.txt");
            if (resource.exists()) {
                try (BufferedReader reader = new BufferedReader(
                        new InputStreamReader(resource.getInputStream(), StandardCharsets.UTF_8))) {
                    String line;
                    while ((line = reader.readLine()) != null) {
                        String word = normalize(line);
                        if (!word.isEmpty() && !word.startsWith("#")) {
                            loaded.add(word);
                        }
                    }
                }
            }
        } catch (Exception e) {
            log.warn("Failed to load sensitive-words.txt: {}", e.getMessage());
        }
        words = loaded.stream()
                .sorted(Comparator.comparingInt(String::length).reversed())
                .toList();
        log.info("Sensitive word filter loaded {} terms", words.size());
    }

    public FilterOutcome filter(String text) {
        if (text == null || text.isBlank() || words.isEmpty()) {
            return new FilterOutcome(text, false, List.of());
        }
        String result = text;
        List<String> hit = new ArrayList<>();
        for (String word : words) {
            if (word.isEmpty()) {
                continue;
            }
            int idx = indexOfIgnoreCase(result, word);
            while (idx >= 0) {
                hit.add(word);
                String mask = "*".repeat(word.length());
                result = result.substring(0, idx) + mask + result.substring(idx + word.length());
                idx = indexOfIgnoreCase(result, word);
            }
        }
        boolean changed = !result.equals(text);
        return new FilterOutcome(result, changed, hit.stream().distinct().toList());
    }

    private static int indexOfIgnoreCase(String haystack, String needle) {
        return haystack.toLowerCase(Locale.ROOT)
                .indexOf(needle.toLowerCase(Locale.ROOT));
    }

    private static String normalize(String raw) {
        return raw == null ? "" : raw.trim();
    }

    private static List<String> parseCsv(String csv) {
        if (csv == null || csv.isBlank()) {
            return List.of();
        }
        List<String> out = new ArrayList<>();
        for (String part : csv.split("[,，]")) {
            String w = normalize(part);
            if (!w.isEmpty()) {
                out.add(w);
            }
        }
        return out;
    }

    public record FilterOutcome(String text, boolean changed, List<String> hits) {}
}
