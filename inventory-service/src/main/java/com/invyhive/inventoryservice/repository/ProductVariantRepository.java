package com.invyhive.inventoryservice.repository;

import com.invyhive.inventoryservice.entity.ProductVariant;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface ProductVariantRepository extends JpaRepository<ProductVariant, Long> {
    List<ProductVariant> findByProductIdAndOrganizationIdAndIsActive(Long productId, Long organizationId, Boolean isActive);
    Optional<ProductVariant> findByOrganizationIdAndVariantCode(Long organizationId, String variantCode);
    Optional<ProductVariant> findByVariantIdAndOrganizationId(Long variantId, Long organizationId);
}
