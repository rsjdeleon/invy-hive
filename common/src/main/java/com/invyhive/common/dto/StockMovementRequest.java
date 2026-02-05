package com.invyhive.common.dto;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;

@Data
@NoArgsConstructor
@AllArgsConstructor
public class StockMovementRequest {
    private Long locationId;
    private Long productId;
    private Long variantId;
    private String movementType;
    private BigDecimal quantity;
    private BigDecimal unitCost;
    private String batchNumber;
    private String serialNumber;
    private String referenceType;
    private Long referenceId;
    private String referenceNumber;
    private Long fromLocationId;
    private Long toLocationId;
    private String notes;
}
