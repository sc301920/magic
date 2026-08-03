package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.SmsSendLog;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface SmsSendLogRepository extends JpaRepository<SmsSendLog, UUID> {}
