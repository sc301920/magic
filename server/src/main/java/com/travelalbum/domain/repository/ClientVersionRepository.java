package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.ClientVersion;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface ClientVersionRepository extends JpaRepository<ClientVersion, UUID> {

    List<ClientVersion> findByPlatformOrderByVersionCodeDesc(String platform);

    List<ClientVersion> findAllByOrderByPlatformAscVersionCodeDesc();
}
