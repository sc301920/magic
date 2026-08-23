package com.travelalbum.service;

import com.travelalbum.achievement.AchievementCatalog;
import com.travelalbum.domain.entity.AchievementDefinition;
import com.travelalbum.domain.repository.AchievementDefinitionRepository;
import jakarta.annotation.PostConstruct;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Comparator;
import java.util.List;

@Service
public class AchievementService {

    private final AchievementDefinitionRepository repository;
    private volatile List<AchievementDefinition> cache = List.of();

    public AchievementService(AchievementDefinitionRepository repository) {
        this.repository = repository;
    }

    @PostConstruct
    public void init() {
        refreshCache();
    }

    @Transactional(readOnly = true)
    public List<AchievementDefinition> listAll() {
        return repository.findAllByOrderByLevelAsc();
    }

    @Transactional
    public AchievementDefinition upsert(AchievementDefinition def) {
        AchievementDefinition saved = repository.save(def);
        refreshCache();
        return saved;
    }

    @Transactional
    public void delete(int level) {
        repository.deleteById(level);
        refreshCache();
    }

    @Transactional
    public void syncAppCatalog() {
        for (AchievementCatalog.Entry entry : AchievementCatalog.APP) {
            AchievementDefinition def = repository.findById(entry.level())
                    .orElseGet(AchievementDefinition::new);
            applyEntry(def, entry);
            repository.save(def);
        }
        refreshCache();
    }

    public void refreshCache() {
        List<AchievementDefinition> loaded = repository.findAllByOrderByLevelAsc();
        cache = loaded.isEmpty()
                ? AchievementCatalog.APP.stream().map(AchievementService::fromEntry).toList()
                : List.copyOf(loaded);
    }

    public int levelOf(int cityCount) {
        int safe = Math.max(0, cityCount);
        int level = 0;
        for (AchievementDefinition def : cache) {
            if (safe >= def.getMinCities()) {
                level = def.getLevel();
            }
        }
        return level;
    }

    public String titleOf(int cityCount) {
        int level = levelOf(cityCount);
        return cache.stream()
                .filter(d -> d.getLevel() == level)
                .map(AchievementDefinition::getTitle)
                .findFirst()
                .orElse(AchievementCatalog.APP.get(0).title());
    }

    public static AchievementDefinition fromEntry(AchievementCatalog.Entry entry) {
        AchievementDefinition def = new AchievementDefinition();
        applyEntry(def, entry);
        return def;
    }

    private static void applyEntry(AchievementDefinition def, AchievementCatalog.Entry entry) {
        def.setLevel(entry.level());
        def.setMinCities(entry.minCities());
        def.setTitle(entry.title());
        def.setDescription(entry.description());
        def.setIconKey(entry.iconKey());
        def.setMilestone(entry.milestone());
    }
}
