package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.AchievementDefinition;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface AchievementDefinitionRepository extends JpaRepository<AchievementDefinition, Integer> {

    List<AchievementDefinition> findAllByOrderByLevelAsc();

    boolean existsByLevelAndMinCities(int level, int minCities);
}
