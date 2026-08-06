package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.Location;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface LocationRepository extends JpaRepository<Location, UUID> {

    @Query("""
            SELECT l FROM Location l
            WHERE l.user.id = :userId AND l.deletedAt IS NULL
              AND (:status IS NULL OR l.status = :status)
            ORDER BY l.sortOrder ASC, l.createdAt ASC
            """)
    List<Location> findByUserAndStatus(
            @Param("userId") UUID userId,
            @Param("status") String status);

    Optional<Location> findByIdAndUser_IdAndDeletedAtIsNull(UUID id, UUID userId);

    long countByUser_IdAndDeletedAtIsNullAndStatus(UUID userId, String status);

    long countByUser_IdAndDeletedAtIsNull(UUID userId);

    @Query("""
            SELECT l FROM Location l
            WHERE l.user.id = :userId AND l.deletedAt IS NULL
              AND l.status = :status
              AND (:rangeStart IS NULL OR l.visitStartDate >= :rangeStart)
              AND (:rangeEnd IS NULL OR l.visitStartDate < :rangeEnd)
              AND (:keyword IS NULL OR :keyword = '' OR LOWER(l.name) LIKE LOWER(CONCAT('%', :keyword, '%')))
            ORDER BY l.visitStartDate DESC NULLS LAST, l.createdAt DESC
            """)
    Page<Location> findPageByUserAndStatus(
            @Param("userId") UUID userId,
            @Param("status") String status,
            @Param("rangeStart") LocalDate rangeStart,
            @Param("rangeEnd") LocalDate rangeEnd,
            @Param("keyword") String keyword,
            Pageable pageable);

    @Query("""
            SELECT l FROM Location l
            WHERE l.user.id = :userId AND l.deletedAt IS NULL
              AND l.status = :status
            ORDER BY l.visitStartDate DESC NULLS LAST, l.createdAt DESC
            """)
    List<Location> findAllByUserAndStatus(
            @Param("userId") UUID userId,
            @Param("status") String status);

    @Query("""
            SELECT l FROM Location l
            WHERE l.deletedAt IS NULL
              AND (:userId IS NULL OR l.user.id = :userId)
              AND (:status IS NULL OR :status = '' OR l.status = :status)
              AND (:keyword IS NULL OR :keyword = ''
                   OR LOWER(l.name) LIKE LOWER(CONCAT('%', :keyword, '%'))
                   OR LOWER(COALESCE(l.user.displayName, '')) LIKE LOWER(CONCAT('%', :keyword, '%'))
                   OR COALESCE(l.user.phoneE164, '') LIKE CONCAT('%', :keyword, '%'))
            """)
    Page<Location> searchAdmin(
            @Param("userId") UUID userId,
            @Param("status") String status,
            @Param("keyword") String keyword,
            Pageable pageable);

    @Query("""
            SELECT l.user.id, COUNT(l.id)
            FROM Location l
            WHERE l.deletedAt IS NULL
              AND l.status = 'visited'
              AND l.user.id IN :userIds
            GROUP BY l.user.id
            """)
    List<Object[]> countVisitedGroupedByUserIds(@Param("userIds") Collection<UUID> userIds);
}
