package com.invyhive.common.dto;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@NoArgsConstructor
@AllArgsConstructor
public class ProductResponse {
    private Long productId;
    private Long organizationId;
    private Long categoryId;
    private String productName;
    private String productCode;
    private String description;
    private String brand;
    private String manufacturer;
    private String barcode;
    private String sku;
    private String unitOfMeasure;
    private BigDecimal reorderLevel;
    private BigDecimal reorderQuantity;
    private BigDecimal costPrice;
    private BigDecimal sellingPrice;
    private BigDecimal taxRate;
    private Boolean isPerishable;
    private Boolean isSerialized;
    private Boolean isBatchTracked;
    private Boolean requiresPrescription;
    private Boolean isActive;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
