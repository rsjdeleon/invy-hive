package com.invyhive.inventoryservice.service;

import com.invyhive.inventoryservice.entity.Category;
import com.invyhive.inventoryservice.repository.CategoryRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
@Slf4j
public class CategoryService {

    private final CategoryRepository categoryRepository;

    @Transactional(readOnly = true)
    public List<Category> getAllCategories(Long organizationId) {
        log.debug("Fetching all categories for organization: {}", organizationId);
        return categoryRepository.findByOrganizationIdAndIsActive(organizationId, true);
    }

    @Transactional(readOnly = true)
    public Category getCategoryById(Long organizationId, Long categoryId) {
        log.debug("Fetching category {} for organization: {}", categoryId, organizationId);
        return categoryRepository.findByCategoryIdAndOrganizationId(categoryId, organizationId)
            .orElseThrow(() -> new RuntimeException("Category not found"));
    }

    @Transactional
    public Category createCategory(Category category) {
        log.debug("Creating category for organization: {}", category.getOrganizationId());
        
        // Build path
        if (category.getParentCategoryId() != null) {
            Category parent = getCategoryById(category.getOrganizationId(), category.getParentCategoryId());
            category.setPath(parent.getPath() + "/" + category.getCategoryCode());
            category.setLevel(parent.getLevel() + 1);
        } else {
            category.setPath("/" + category.getCategoryCode());
            category.setLevel(1);
        }
        
        return categoryRepository.save(category);
    }

    @Transactional
    public Category updateCategory(Long organizationId, Long categoryId, Category categoryDetails) {
        log.debug("Updating category {} for organization: {}", categoryId, organizationId);
        
        Category category = getCategoryById(organizationId, categoryId);
        category.setCategoryName(categoryDetails.getCategoryName());
        category.setDescription(categoryDetails.getDescription());
        
        return categoryRepository.save(category);
    }

    @Transactional
    public void deleteCategory(Long organizationId, Long categoryId) {
        log.debug("Soft deleting category {} for organization: {}", categoryId, organizationId);
        
        Category category = getCategoryById(organizationId, categoryId);
        category.setIsActive(false);
        categoryRepository.save(category);
    }
}
