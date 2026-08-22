package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.PosterJob;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface PosterJobRepository extends JpaRepository<PosterJob, UUID> {

    Optional<PosterJob> findByIdAndUserId(UUID id, UUID userId);

    List<PosterJob> findTop20ByUserIdOrderByCreatedAtDesc(UUID userId);

    Optional<PosterJob> findFirstByUserIdAndSourcePhotoIdAndStatusOrderByCreatedAtDesc(
            UUID userId,
            UUID sourcePhotoId,
            String status);

    @Query(value = """
            SELECT * FROM poster_jobs
            WHERE status = 'queued'
            ORDER BY created_at ASC
            LIMIT :limit
            FOR UPDATE SKIP LOCKED
            """, nativeQuery = true)
    List<PosterJob> claimQueued(@Param("limit") int limit);

    long countByUserIdAndStatusNotIn(UUID userId, List<String> statuses);
}
