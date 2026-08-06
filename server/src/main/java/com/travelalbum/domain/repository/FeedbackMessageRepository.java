package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.FeedbackMessage;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface FeedbackMessageRepository extends JpaRepository<FeedbackMessage, UUID> {

    List<FeedbackMessage> findByFeedback_IdOrderByCreatedAtAsc(UUID feedbackId);

    long countByFeedback_Id(UUID feedbackId);
}
