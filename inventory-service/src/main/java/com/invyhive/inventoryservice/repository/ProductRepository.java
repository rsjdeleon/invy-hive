package com.invyhive.inventoryservice.repository;

import com.invyhive.inventoryservice.entity.Product;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface ProductRepository extends JpaRepository<Product, Long> {
    Page<Product> findByOrganizationIdAndIsActive(Long organizationId, Boolean isActive, Pageable pageable);
    List<Product> findByOrganizationIdAndCategoryId(Long organizationId, Long categoryId);
    Optional<Product> findByOrganizationIdAndProductCode(Long organizationId, String productCode);
    Optional<Product> findByProductIdAndOrganizationId(Long productId, Long organizationId);
    
    @Query("SELECT p FROM Product p WHERE p.organizationId = :orgId AND p.isActive = true " +
           "AND (LOWER(p.productName) LIKE LOWER(CONCAT('%', :search, '%')) " +
           "OR LOWER(p.productCode) LIKE LOWER(CONCAT('%', :search, '%')) " +
           "OR LOWER(p.barcode) LIKE LOWER(CONCAT('%', :search, '%')) " +
           "OR LOWER(p.sku) LIKE LOWER(CONCAT('%', :search, '%')))")
    Page<Product> searchProducts(@Param("orgId") Long organizationId, @Param("search") String search, Pageable pageable);
}
