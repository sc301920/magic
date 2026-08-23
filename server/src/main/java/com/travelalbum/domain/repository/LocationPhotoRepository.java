package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.LocationPhoto;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface LocationPhotoRepository extends JpaRepository<LocationPhoto, UUID> {

    @Query("""
            SELECT p FROM LocationPhoto p
            WHERE p.location.id = :locationId AND p.deletedAt IS NULL
            ORDER BY p.sortOrder ASC, p.createdAt ASC
            """)
    List<LocationPhoto> findActiveByLocationId(@Param("locationId") UUID locationId);

    long countByUser_IdAndDeletedAtIsNull(UUID userId);

    long countByLocation_IdAndDeletedAtIsNull(UUID locationId);

    long countByDeletedAtIsNullAndModerationStatus(String moderationStatus);

    @Query("""
            SELECT p.location.id, COUNT(p.id)
            FROM LocationPhoto p
            WHERE p.deletedAt IS NULL AND p.location.id IN :locationIds
            GROUP BY p.location.id
            """)
    List<Object[]> countGroupedByLocationIds(@Param("locationIds") Collection<UUID> locationIds);

    @Query("""
            SELECT p FROM LocationPhoto p
            WHERE p.deletedAt IS NULL
              AND p.location.id IN :locationIds
              AND (p.moderationStatus IS NULL OR p.moderationStatus = 'PASS' OR p.moderationStatus = 'PENDING')
            ORDER BY p.location.id ASC, p.cover DESC, p.sortOrder ASC, p.createdAt ASC
            """)
    List<LocationPhoto> findActiveByLocationIds(@Param("locationIds") Collection<UUID> locationIds);

    Optional<LocationPhoto> findByIdAndUser_IdAndDeletedAtIsNull(UUID id, UUID userId);

    @Query("""
            SELECT p FROM LocationPhoto p
            WHERE p.deletedAt IS NULL
              AND (:userId IS NULL OR p.user.id = :userId)
              AND (:status IS NULL OR :status = '' OR p.moderationStatus = :status)
              AND (:keyword IS NULL OR :keyword = ''
                   OR LOWER(COALESCE(p.user.displayName, '')) LIKE LOWER(CONCAT('%', :keyword, '%'))
                   OR LOWER(COALESCE(p.location.name, '')) LIKE LOWER(CONCAT('%', :keyword, '%')))
            """)
    Page<LocationPhoto> searchForModeration(
            @Param("userId") UUID userId,
            @Param("status") String status,
            @Param("keyword") String keyword,
            Pageable pageable);
}
