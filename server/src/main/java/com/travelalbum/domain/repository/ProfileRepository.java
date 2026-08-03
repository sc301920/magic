package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.Profile;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface ProfileRepository extends JpaRepository<Profile, UUID> {

    Optional<Profile> findByPhoneE164(String phoneE164);

    List<Profile> findByPendingDeletionAtBefore(Instant cutoff);
}
