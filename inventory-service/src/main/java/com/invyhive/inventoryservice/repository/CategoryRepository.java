package com.invyhive.inventoryservice.repository;

import com.invyhive.inventoryservice.entity.Category;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface CategoryRepository extends JpaRepository<Category, Long> {
    List<Category> findByOrganizationIdAndIsActive(Long organizationId, Boolean isActive);
    List<Category> findByOrganizationIdAndParentCategoryId(Long organizationId, Long parentCategoryId);
    Optional<Category> findByOrganizationIdAndCategoryCode(Long organizationId, String categoryCode);
    Optional<Category> findByCategoryIdAndOrganizationId(Long categoryId, Long organizationId);
}
