package com.invyhive.inventoryservice.repository;

import com.invyhive.inventoryservice.entity.Location;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface LocationRepository extends JpaRepository<Location, Long> {
    List<Location> findByOrganizationIdAndIsActive(Long organizationId, Boolean isActive);
    Optional<Location> findByOrganizationIdAndLocationCode(Long organizationId, String locationCode);
    Optional<Location> findByLocationIdAndOrganizationId(Long locationId, Long organizationId);
}
