package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.UserSubscriptionEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserSubscriptionRepository extends JpaRepository<UserSubscriptionEntity, UUID> {

    Optional<UserSubscriptionEntity> findByUser_Id(UUID userId);

    List<UserSubscriptionEntity> findByUser_IdIn(Collection<UUID> userIds);

    @Query("""
            SELECT s FROM UserSubscriptionEntity s
            WHERE s.status IN :statuses
              AND s.currentPeriodEnd IS NOT NULL
              AND s.currentPeriodEnd < :cutoff
              AND s.tier <> 'free'
            """)
    List<UserSubscriptionEntity> findByStatusInAndCurrentPeriodEndBefore(
            @Param("statuses") List<String> statuses,
            @Param("cutoff") Instant cutoff);
}
