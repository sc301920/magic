package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.PhoneOtpRequest;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

public interface PhoneOtpRequestRepository extends JpaRepository<PhoneOtpRequest, UUID> {

    Optional<PhoneOtpRequest> findFirstByPhoneE164AndPurposeAndConsumedAtIsNullAndExpiresAtAfterOrderByCreatedAtDesc(
            String phoneE164, String purpose, Instant now);

    @Query("SELECT MAX(r.createdAt) FROM PhoneOtpRequest r WHERE r.phoneE164 = :phone")
    Optional<Instant> findLastSentAt(@Param("phone") String phoneE164);

    @Query("""
            SELECT COUNT(r) FROM PhoneOtpRequest r
            WHERE r.phoneE164 = :phone
              AND r.createdAt >= :dayStart
            """)
    long countSentSince(@Param("phone") String phoneE164, @Param("dayStart") Instant dayStart);

    @Modifying
    @Query("DELETE FROM PhoneOtpRequest r WHERE r.phoneE164 = :phone")
    void deleteByPhoneE164(@Param("phone") String phoneE164);

    @Query("""
            SELECT r FROM PhoneOtpRequest r
            WHERE (:phone IS NULL OR :phone = '' OR r.phoneE164 LIKE CONCAT('%', :phone, '%'))
              AND (:purpose IS NULL OR :purpose = '' OR LOWER(r.purpose) = LOWER(:purpose))
            """)
    Page<PhoneOtpRequest> search(
            @Param("phone") String phone,
            @Param("purpose") String purpose,
            Pageable pageable);
}
