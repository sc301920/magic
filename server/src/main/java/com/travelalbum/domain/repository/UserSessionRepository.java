package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.UserSession;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserSessionRepository extends JpaRepository<UserSession, UUID> {

    Optional<UserSession> findByRefreshTokenHashAndRevokedAtIsNull(String refreshTokenHash);

    List<UserSession> findByUser_IdAndRevokedAtIsNull(UUID userId);

    @Modifying
    @Query("""
            UPDATE UserSession s SET s.revokedAt = :now
            WHERE s.user.id = :userId AND s.revokedAt IS NULL
              AND (:exceptSessionId IS NULL OR s.id <> :exceptSessionId)
              AND s.keepOnPasswordChange = false
            """)
    int revokeAllExcept(
            @Param("userId") UUID userId,
            @Param("exceptSessionId") UUID exceptSessionId,
            @Param("now") Instant now);

    @Modifying
    @Query("""
            UPDATE UserSession s SET s.revokedAt = :now
            WHERE s.user.id = :userId AND s.revokedAt IS NULL
            """)
    int revokeAllForUser(@Param("userId") UUID userId, @Param("now") Instant now);
}
