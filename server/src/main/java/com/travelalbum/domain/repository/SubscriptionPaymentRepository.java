package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.SubscriptionPayment;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.UUID;

public interface SubscriptionPaymentRepository extends JpaRepository<SubscriptionPayment, UUID> {

    @Query("""
            SELECT p FROM SubscriptionPayment p
            WHERE (:status IS NULL OR :status = '' OR p.status = :status)
              AND (:keyword IS NULL OR :keyword = ''
                   OR LOWER(COALESCE(p.user.displayName, '')) LIKE LOWER(CONCAT('%', :keyword, '%'))
                   OR COALESCE(p.user.phoneE164, '') LIKE CONCAT('%', :keyword, '%'))
            """)
    Page<SubscriptionPayment> search(
            @Param("status") String status,
            @Param("keyword") String keyword,
            Pageable pageable);
}
