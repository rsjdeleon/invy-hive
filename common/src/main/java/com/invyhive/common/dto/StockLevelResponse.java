package com.invyhive.common.dto;

import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;

@Data
@NoArgsConstructor
@AllArgsConstructor
public class StockLevelResponse {
    private Long stockLevelId;
    private Long organizationId;
    private Long locationId;
    private Long productId;
    private Long variantId;
    private BigDecimal quantityOnHand;
    private BigDecimal quantityReserved;
    private BigDecimal quantityAvailable;
    private BigDecimal quantityInTransit;
    private String batchNumber;
    private String serialNumber;
    private LocalDate expiryDate;
    private String zone;
    private String aisle;
    private String rack;
    private String bin;
    private BigDecimal minStockLevel;
    private BigDecimal maxStockLevel;
    private LocalDateTime lastCountedAt;
    private LocalDateTime lastMovementAt;
}
