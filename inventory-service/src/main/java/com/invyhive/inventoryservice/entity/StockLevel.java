package com.invyhive.inventoryservice.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;
import org.springframework.data.annotation.CreatedDate;
import org.springframework.data.annotation.LastModifiedDate;
import org.springframework.data.jpa.domain.support.AuditingEntityListener;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;

@Entity
@Table(name = "stock_levels", uniqueConstraints = {
    @UniqueConstraint(name = "uk_stock_location_product_variant_batch", 
        columnNames = {"organization_id", "location_id", "product_id", "variant_id", "batch_number", "serial_number"})
})
@Data
@NoArgsConstructor
@AllArgsConstructor
@EntityListeners(AuditingEntityListener.class)
public class StockLevel {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "stock_level_id")
    private Long stockLevelId;

    @Column(name = "organization_id", nullable = false)
    private Long organizationId;

    @Column(name = "location_id", nullable = false)
    private Long locationId;

    @Column(name = "product_id", nullable = false)
    private Long productId;

    @Column(name = "variant_id")
    private Long variantId;

    @Column(name = "quantity_on_hand", precision = 15, scale = 3)
    private BigDecimal quantityOnHand = BigDecimal.ZERO;

    @Column(name = "quantity_reserved", precision = 15, scale = 3)
    private BigDecimal quantityReserved = BigDecimal.ZERO;

    @Column(name = "quantity_available", precision = 15, scale = 3, insertable = false, updatable = false)
    private BigDecimal quantityAvailable;

    @Column(name = "quantity_in_transit", precision = 15, scale = 3)
    private BigDecimal quantityInTransit = BigDecimal.ZERO;

    @Column(name = "batch_number", length = 100)
    private String batchNumber;

    @Column(name = "serial_number", length = 100)
    private String serialNumber;

    @Column(name = "expiry_date")
    private LocalDate expiryDate;

    @Column(name = "manufacturing_date")
    private LocalDate manufacturingDate;

    @Column(name = "zone", length = 50)
    private String zone;

    @Column(name = "aisle", length = 50)
    private String aisle;

    @Column(name = "rack", length = 50)
    private String rack;

    @Column(name = "bin", length = 50)
    private String bin;

    @Column(name = "min_stock_level", precision = 15, scale = 3)
    private BigDecimal minStockLevel = BigDecimal.ZERO;

    @Column(name = "max_stock_level", precision = 15, scale = 3)
    private BigDecimal maxStockLevel = BigDecimal.ZERO;

    @Column(name = "last_counted_at")
    private LocalDateTime lastCountedAt;

    @Column(name = "last_movement_at")
    private LocalDateTime lastMovementAt;

    @CreatedDate
    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime createdAt;

    @LastModifiedDate
    @Column(name = "updated_at")
    private LocalDateTime updatedAt;
}
