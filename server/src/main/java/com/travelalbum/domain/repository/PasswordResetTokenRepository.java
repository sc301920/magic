package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.PasswordResetToken;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

public interface PasswordResetTokenRepository extends JpaRepository<PasswordResetToken, UUID> {

    Optional<PasswordResetToken> findByTokenHashAndConsumedAtIsNullAndExpiresAtAfter(
            String tokenHash, Instant now);
}
