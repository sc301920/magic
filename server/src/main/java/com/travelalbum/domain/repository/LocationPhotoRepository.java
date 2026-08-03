package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.LocationPhoto;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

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

    Optional<LocationPhoto> findByIdAndUser_IdAndDeletedAtIsNull(UUID id, UUID userId);
}
