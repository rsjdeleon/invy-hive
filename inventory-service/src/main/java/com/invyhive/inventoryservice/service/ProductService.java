package com.invyhive.inventoryservice.service;

import com.invyhive.inventoryservice.entity.Product;
import com.invyhive.inventoryservice.repository.ProductRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
@Slf4j
public class ProductService {

    private final ProductRepository productRepository;

    @Transactional(readOnly = true)
    public Page<Product> getAllProducts(Long organizationId, Pageable pageable) {
        log.debug("Fetching products for organization: {}", organizationId);
        return productRepository.findByOrganizationIdAndIsActive(organizationId, true, pageable);
    }

    @Transactional(readOnly = true)
    public Product getProductById(Long organizationId, Long productId) {
        log.debug("Fetching product {} for organization: {}", productId, organizationId);
        return productRepository.findByProductIdAndOrganizationId(productId, organizationId)
            .orElseThrow(() -> new RuntimeException("Product not found"));
    }

    @Transactional(readOnly = true)
    public Page<Product> searchProducts(Long organizationId, String search, Pageable pageable) {
        log.debug("Searching products for organization: {} with term: {}", organizationId, search);
        return productRepository.searchProducts(organizationId, search, pageable);
    }

    @Transactional
    public Product createProduct(Product product) {
        log.debug("Creating product for organization: {}", product.getOrganizationId());
        
        // Check if product code already exists
        productRepository.findByOrganizationIdAndProductCode(product.getOrganizationId(), product.getProductCode())
            .ifPresent(p -> {
                throw new RuntimeException("Product code already exists: " + product.getProductCode());
            });
        
        return productRepository.save(product);
    }

    @Transactional
    public Product updateProduct(Long organizationId, Long productId, Product productDetails) {
        log.debug("Updating product {} for organization: {}", productId, organizationId);
        
        Product product = getProductById(organizationId, productId);
        
        product.setProductName(productDetails.getProductName());
        product.setDescription(productDetails.getDescription());
        product.setBrand(productDetails.getBrand());
        product.setManufacturer(productDetails.getManufacturer());
        product.setBarcode(productDetails.getBarcode());
        product.setSku(productDetails.getSku());
        product.setUnitOfMeasure(productDetails.getUnitOfMeasure());
        product.setReorderLevel(productDetails.getReorderLevel());
        product.setReorderQuantity(productDetails.getReorderQuantity());
        product.setCostPrice(productDetails.getCostPrice());
        product.setSellingPrice(productDetails.getSellingPrice());
        product.setTaxRate(productDetails.getTaxRate());
        product.setIsPerishable(productDetails.getIsPerishable());
        product.setIsSerialized(productDetails.getIsSerialized());
        product.setIsBatchTracked(productDetails.getIsBatchTracked());
        product.setRequiresPrescription(productDetails.getRequiresPrescription());
        product.setCategoryId(productDetails.getCategoryId());
        
        return productRepository.save(product);
    }

    @Transactional
    public void deleteProduct(Long organizationId, Long productId) {
        log.debug("Soft deleting product {} for organization: {}", productId, organizationId);
        
        Product product = getProductById(organizationId, productId);
        product.setIsActive(false);
        productRepository.save(product);
    }
}
