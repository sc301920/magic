package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.UserAiPostcardCredits;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface UserAiPostcardCreditsRepository extends JpaRepository<UserAiPostcardCredits, UUID> {
}
