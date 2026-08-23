package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.ApiRequestLog;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.UUID;

public interface ApiRequestLogRepository extends JpaRepository<ApiRequestLog, UUID> {

    @Query("""
            SELECT l FROM ApiRequestLog l
            WHERE (:method IS NULL OR :method = '' OR UPPER(l.method) = UPPER(:method))
              AND (:path IS NULL OR :path = '' OR LOWER(l.path) LIKE LOWER(CONCAT('%', :path, '%')))
              AND (:statusCode IS NULL OR l.statusCode = :statusCode)
            """)
    Page<ApiRequestLog> search(
            @Param("method") String method,
            @Param("path") String path,
            @Param("statusCode") Integer statusCode,
            Pageable pageable);
}
