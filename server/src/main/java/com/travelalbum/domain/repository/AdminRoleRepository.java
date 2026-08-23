package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.AdminRoleEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface AdminRoleRepository extends JpaRepository<AdminRoleEntity, UUID> {

    Optional<AdminRoleEntity> findByCode(String code);

    boolean existsByCode(String code);

    boolean existsByCodeAndIdNot(String code, UUID id);
}
