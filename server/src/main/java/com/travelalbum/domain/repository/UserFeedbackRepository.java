package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.UserFeedback;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserFeedbackRepository extends JpaRepository<UserFeedback, UUID> {

    List<UserFeedback> findByUser_IdOrderByCreatedAtDesc(UUID userId);

    Optional<UserFeedback> findByIdAndUser_Id(UUID id, UUID userId);

    List<UserFeedback> findByStatusIgnoreCaseAndReply(String status, String reply);

    long countByStatusIgnoreCase(String status);

    @Query("""
            SELECT COUNT(f) FROM UserFeedback f
            WHERE f.user.id = :userId
              AND UPPER(f.status) = 'REPLIED'
              AND f.repliedAt IS NOT NULL
              AND (f.userReadAt IS NULL OR f.userReadAt < f.repliedAt)
            """)
    long countUnreadStaffReplies(@Param("userId") UUID userId);

    @Query("""
            SELECT f FROM UserFeedback f
            WHERE (:status IS NULL OR :status = '' OR f.status = :status)
              AND (:keyword IS NULL OR :keyword = ''
                   OR LOWER(f.content) LIKE LOWER(CONCAT('%', :keyword, '%'))
                   OR LOWER(COALESCE(f.user.displayName, '')) LIKE LOWER(CONCAT('%', :keyword, '%'))
                   OR COALESCE(f.user.phoneE164, '') LIKE CONCAT('%', :keyword, '%'))
            """)
    Page<UserFeedback> search(
            @Param("status") String status,
            @Param("keyword") String keyword,
            Pageable pageable);
}
