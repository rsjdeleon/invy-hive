package com.invyhive.inventoryservice.repository;

import com.invyhive.inventoryservice.entity.StockLevel;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;

@Repository
public interface StockLevelRepository extends JpaRepository<StockLevel, Long> {
    List<StockLevel> findByOrganizationIdAndLocationId(Long organizationId, Long locationId);
    List<StockLevel> findByOrganizationIdAndProductId(Long organizationId, Long productId);
    
    Optional<StockLevel> findByOrganizationIdAndLocationIdAndProductIdAndVariantIdAndBatchNumberAndSerialNumber(
        Long organizationId, Long locationId, Long productId, Long variantId, String batchNumber, String serialNumber);
    
    @Query("SELECT s FROM StockLevel s WHERE s.organizationId = :orgId AND s.locationId = :locId " +
           "AND s.productId = :prodId AND s.quantityOnHand > 0")
    List<StockLevel> findAvailableStock(@Param("orgId") Long organizationId, 
                                       @Param("locId") Long locationId, 
                                       @Param("prodId") Long productId);
    
    @Query("SELECT s FROM StockLevel s WHERE s.organizationId = :orgId " +
           "AND s.quantityOnHand <= s.minStockLevel AND s.minStockLevel > 0")
    List<StockLevel> findLowStockItems(@Param("orgId") Long organizationId);
}
