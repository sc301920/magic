package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.AiPostcardQuotaUsage;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface AiPostcardQuotaUsageRepository
        extends JpaRepository<AiPostcardQuotaUsage, AiPostcardQuotaUsage.Pk> {

    Optional<AiPostcardQuotaUsage> findByUserIdAndPeriodKey(UUID userId, String periodKey);
}
