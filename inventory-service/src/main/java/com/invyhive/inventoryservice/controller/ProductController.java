package com.invyhive.inventoryservice.controller;

import com.invyhive.common.dto.ProductRequest;
import com.invyhive.common.dto.ProductResponse;
import com.invyhive.inventoryservice.entity.Product;
import com.invyhive.inventoryservice.service.ProductService;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/inventory/products")
@RequiredArgsConstructor
public class ProductController {

    private final ProductService productService;

    @GetMapping
    public ResponseEntity<Page<ProductResponse>> getAllProducts(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(required = false) String search,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        Pageable pageable = PageRequest.of(page, size);
        
        Page<Product> products;
        if (search != null && !search.isEmpty()) {
            products = productService.searchProducts(organizationId, search, pageable);
        } else {
            products = productService.getAllProducts(organizationId, pageable);
        }
        
        Page<ProductResponse> response = products.map(this::toResponse);
        return ResponseEntity.ok(response);
    }

    @GetMapping("/{productId}")
    public ResponseEntity<ProductResponse> getProductById(
            @PathVariable Long productId,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        Product product = productService.getProductById(organizationId, productId);
        return ResponseEntity.ok(toResponse(product));
    }

    @PostMapping
    public ResponseEntity<ProductResponse> createProduct(
            @RequestBody ProductRequest productRequest,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        Product product = toEntity(productRequest, organizationId);
        Product created = productService.createProduct(product);
        return ResponseEntity.status(HttpStatus.CREATED).body(toResponse(created));
    }

    @PutMapping("/{productId}")
    public ResponseEntity<ProductResponse> updateProduct(
            @PathVariable Long productId,
            @RequestBody ProductRequest productRequest,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        Product product = toEntity(productRequest, organizationId);
        Product updated = productService.updateProduct(organizationId, productId, product);
        return ResponseEntity.ok(toResponse(updated));
    }

    @DeleteMapping("/{productId}")
    public ResponseEntity<Void> deleteProduct(
            @PathVariable Long productId,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        productService.deleteProduct(organizationId, productId);
        return ResponseEntity.noContent().build();
    }

    private Long getOrganizationId(HttpServletRequest request) {
        String orgHeader = request.getHeader("organizationId");
        if (orgHeader == null || orgHeader.isEmpty()) {
            throw new RuntimeException("Organization ID not found in request");
        }
        return Long.parseLong(orgHeader);
    }

    private Product toEntity(ProductRequest request, Long organizationId) {
        Product product = new Product();
        product.setOrganizationId(organizationId);
        product.setProductName(request.getProductName());
        product.setProductCode(request.getProductCode());
        product.setDescription(request.getDescription());
        product.setBrand(request.getBrand());
        product.setManufacturer(request.getManufacturer());
        product.setBarcode(request.getBarcode());
        product.setSku(request.getSku());
        product.setCategoryId(request.getCategoryId());
        product.setUnitOfMeasure(request.getUnitOfMeasure() != null ? 
            Product.UnitOfMeasure.valueOf(request.getUnitOfMeasure()) : Product.UnitOfMeasure.PIECE);
        product.setReorderLevel(request.getReorderLevel());
        product.setReorderQuantity(request.getReorderQuantity());
        product.setCostPrice(request.getCostPrice());
        product.setSellingPrice(request.getSellingPrice());
        product.setTaxRate(request.getTaxRate());
        product.setIsPerishable(request.getIsPerishable() != null ? request.getIsPerishable() : false);
        product.setIsSerialized(request.getIsSerialized() != null ? request.getIsSerialized() : false);
        product.setIsBatchTracked(request.getIsBatchTracked() != null ? request.getIsBatchTracked() : false);
        product.setRequiresPrescription(request.getRequiresPrescription() != null ? request.getRequiresPrescription() : false);
        product.setIsActive(true);
        return product;
    }

    private ProductResponse toResponse(Product product) {
        ProductResponse response = new ProductResponse();
        response.setProductId(product.getProductId());
        response.setOrganizationId(product.getOrganizationId());
        response.setCategoryId(product.getCategoryId());
        response.setProductName(product.getProductName());
        response.setProductCode(product.getProductCode());
        response.setDescription(product.getDescription());
        response.setBrand(product.getBrand());
        response.setManufacturer(product.getManufacturer());
        response.setBarcode(product.getBarcode());
        response.setSku(product.getSku());
        response.setUnitOfMeasure(product.getUnitOfMeasure().name());
        response.setReorderLevel(product.getReorderLevel());
        response.setReorderQuantity(product.getReorderQuantity());
        response.setCostPrice(product.getCostPrice());
        response.setSellingPrice(product.getSellingPrice());
        response.setTaxRate(product.getTaxRate());
        response.setIsPerishable(product.getIsPerishable());
        response.setIsSerialized(product.getIsSerialized());
        response.setIsBatchTracked(product.getIsBatchTracked());
        response.setRequiresPrescription(product.getRequiresPrescription());
        response.setIsActive(product.getIsActive());
        response.setCreatedAt(product.getCreatedAt());
        response.setUpdatedAt(product.getUpdatedAt());
        return response;
    }
}
