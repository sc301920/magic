package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.Profile;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface ProfileRepository extends JpaRepository<Profile, UUID> {

    Optional<Profile> findByPhoneE164(String phoneE164);

    List<Profile> findByPendingDeletionAtBefore(Instant cutoff);

    @Query("""
            SELECT p FROM Profile p
            WHERE p.guest = false
              AND (:appOnly = false OR (UPPER(p.role) = 'USER' AND p.registrationCompleted = true))
              AND (:keyword IS NULL OR :keyword = ''
                   OR LOWER(COALESCE(p.displayName, '')) LIKE LOWER(CONCAT('%', :keyword, '%'))
                   OR COALESCE(p.phoneE164, '') LIKE CONCAT('%', :keyword, '%')
                   OR LOWER(COALESCE(p.email, '')) LIKE LOWER(CONCAT('%', :keyword, '%')))
              AND (:role IS NULL OR :role = '' OR UPPER(p.role) = UPPER(:role))
              AND (:platform IS NULL OR :platform = ''
                   OR UPPER(COALESCE(p.clientPlatform, 'UNKNOWN')) = UPPER(:platform))
            """)
    Page<Profile> search(
            @Param("keyword") String keyword,
            @Param("role") String role,
            @Param("appOnly") boolean appOnly,
            @Param("platform") String platform,
            Pageable pageable);

    @Query("""
            SELECT p FROM Profile p
            WHERE p.guest = false
              AND UPPER(p.role) = 'USER'
              AND p.registrationCompleted = true
              AND p.createdAt >= :start
              AND p.createdAt < :end
              AND (:platform IS NULL OR :platform = ''
                   OR UPPER(COALESCE(p.clientPlatform, 'UNKNOWN')) = UPPER(:platform))
            """)
    List<Profile> findRegisteredUsersCreatedBetween(
            @Param("start") Instant start,
            @Param("end") Instant end,
            @Param("platform") String platform);
}
