package com.invyhive.inventoryservice.controller;

import com.invyhive.common.dto.CategoryRequest;
import com.invyhive.common.dto.CategoryResponse;
import com.invyhive.inventoryservice.entity.Category;
import com.invyhive.inventoryservice.service.CategoryService;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.stream.Collectors;

@RestController
@RequestMapping("/api/inventory/categories")
@RequiredArgsConstructor
public class CategoryController {

    private final CategoryService categoryService;

    @GetMapping
    public ResponseEntity<List<CategoryResponse>> getAllCategories(HttpServletRequest request) {
        Long organizationId = getOrganizationId(request);
        List<Category> categories = categoryService.getAllCategories(organizationId);
        List<CategoryResponse> response = categories.stream()
            .map(this::toResponse)
            .collect(Collectors.toList());
        return ResponseEntity.ok(response);
    }

    @GetMapping("/{categoryId}")
    public ResponseEntity<CategoryResponse> getCategoryById(
            @PathVariable Long categoryId,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        Category category = categoryService.getCategoryById(organizationId, categoryId);
        return ResponseEntity.ok(toResponse(category));
    }

    @PostMapping
    public ResponseEntity<CategoryResponse> createCategory(
            @RequestBody CategoryRequest categoryRequest,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        Category category = toEntity(categoryRequest, organizationId);
        Category created = categoryService.createCategory(category);
        return ResponseEntity.status(HttpStatus.CREATED).body(toResponse(created));
    }

    @PutMapping("/{categoryId}")
    public ResponseEntity<CategoryResponse> updateCategory(
            @PathVariable Long categoryId,
            @RequestBody CategoryRequest categoryRequest,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        Category category = toEntity(categoryRequest, organizationId);
        Category updated = categoryService.updateCategory(organizationId, categoryId, category);
        return ResponseEntity.ok(toResponse(updated));
    }

    @DeleteMapping("/{categoryId}")
    public ResponseEntity<Void> deleteCategory(
            @PathVariable Long categoryId,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        categoryService.deleteCategory(organizationId, categoryId);
        return ResponseEntity.noContent().build();
    }

    private Long getOrganizationId(HttpServletRequest request) {
        String orgHeader = request.getHeader("organizationId");
        if (orgHeader == null || orgHeader.isEmpty()) {
            throw new RuntimeException("Organization ID not found in request");
        }
        return Long.parseLong(orgHeader);
    }

    private Category toEntity(CategoryRequest request, Long organizationId) {
        Category category = new Category();
        category.setOrganizationId(organizationId);
        category.setCategoryName(request.getCategoryName());
        category.setCategoryCode(request.getCategoryCode());
        category.setDescription(request.getDescription());
        category.setParentCategoryId(request.getParentCategoryId());
        category.setIsActive(true);
        return category;
    }

    private CategoryResponse toResponse(Category category) {
        CategoryResponse response = new CategoryResponse();
        response.setCategoryId(category.getCategoryId());
        response.setOrganizationId(category.getOrganizationId());
        response.setParentCategoryId(category.getParentCategoryId());
        response.setCategoryName(category.getCategoryName());
        response.setCategoryCode(category.getCategoryCode());
        response.setDescription(category.getDescription());
        response.setLevel(category.getLevel());
        response.setPath(category.getPath());
        response.setIsActive(category.getIsActive());
        response.setCreatedAt(category.getCreatedAt());
        response.setUpdatedAt(category.getUpdatedAt());
        return response;
    }
}
