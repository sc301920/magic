package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.SubscriptionPlanEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface SubscriptionPlanRepository extends JpaRepository<SubscriptionPlanEntity, String> {

    List<SubscriptionPlanEntity> findByIsActiveTrueOrderByYearlyPriceCentsAsc();
}
