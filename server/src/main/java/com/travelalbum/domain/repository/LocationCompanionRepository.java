package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.LocationCompanion;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface LocationCompanionRepository extends JpaRepository<LocationCompanion, UUID> {

    List<LocationCompanion> findByLocation_IdOrderBySortOrderAsc(UUID locationId);

    List<LocationCompanion> findByLocation_IdInOrderBySortOrderAsc(Collection<UUID> locationIds);

    @Modifying
    @Query("DELETE FROM LocationCompanion c WHERE c.location.id = :locationId")
    void deleteByLocationId(@Param("locationId") UUID locationId);
}
