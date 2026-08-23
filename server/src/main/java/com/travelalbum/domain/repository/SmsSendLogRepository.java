package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.SmsSendLog;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.UUID;

public interface SmsSendLogRepository extends JpaRepository<SmsSendLog, UUID> {

    @Query("""
            SELECT l FROM SmsSendLog l
            WHERE (:phone IS NULL OR :phone = '' OR l.phoneE164 LIKE CONCAT('%', :phone, '%'))
              AND (:purpose IS NULL OR :purpose = '' OR LOWER(l.purpose) = LOWER(:purpose))
              AND (:success IS NULL OR l.success = :success)
            """)
    Page<SmsSendLog> search(
            @Param("phone") String phone,
            @Param("purpose") String purpose,
            @Param("success") Boolean success,
            Pageable pageable);
}
