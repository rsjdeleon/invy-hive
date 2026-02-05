package com.invyhive.inventoryservice.repository;

import com.invyhive.inventoryservice.entity.StockMovement;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;

@Repository
public interface StockMovementRepository extends JpaRepository<StockMovement, Long> {
    Page<StockMovement> findByOrganizationIdOrderByMovementDateDesc(Long organizationId, Pageable pageable);
    List<StockMovement> findByOrganizationIdAndProductIdOrderByMovementDateDesc(Long organizationId, Long productId);
    List<StockMovement> findByOrganizationIdAndLocationIdOrderByMovementDateDesc(Long organizationId, Long locationId);
    List<StockMovement> findByOrganizationIdAndMovementDateBetweenOrderByMovementDateDesc(
        Long organizationId, LocalDateTime startDate, LocalDateTime endDate);
}
