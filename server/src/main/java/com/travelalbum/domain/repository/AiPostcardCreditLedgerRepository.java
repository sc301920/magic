package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.AiPostcardCreditLedger;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface AiPostcardCreditLedgerRepository extends JpaRepository<AiPostcardCreditLedger, UUID> {
}
