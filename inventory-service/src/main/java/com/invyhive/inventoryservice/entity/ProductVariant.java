package com.invyhive.inventoryservice.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;
import org.springframework.data.annotation.CreatedDate;
import org.springframework.data.annotation.LastModifiedDate;
import org.springframework.data.jpa.domain.support.AuditingEntityListener;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Entity
@Table(name = "product_variants", uniqueConstraints = {
    @UniqueConstraint(name = "uk_org_variant_code", columnNames = {"organization_id", "variant_code"})
})
@Data
@NoArgsConstructor
@AllArgsConstructor
@EntityListeners(AuditingEntityListener.class)
public class ProductVariant {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "variant_id")
    private Long variantId;

    @Column(name = "product_id", nullable = false)
    private Long productId;

    @Column(name = "organization_id", nullable = false)
    private Long organizationId;

    @Column(name = "variant_name", nullable = false, length = 200)
    private String variantName;

    @Column(name = "variant_code", nullable = false, length = 100)
    private String variantCode;

    @Column(name = "sku", length = 100)
    private String sku;

    @Column(name = "barcode", length = 100)
    private String barcode;

    @Column(name = "attribute_1_name", length = 50)
    private String attribute1Name;

    @Column(name = "attribute_1_value", length = 100)
    private String attribute1Value;

    @Column(name = "attribute_2_name", length = 50)
    private String attribute2Name;

    @Column(name = "attribute_2_value", length = 100)
    private String attribute2Value;

    @Column(name = "attribute_3_name", length = 50)
    private String attribute3Name;

    @Column(name = "attribute_3_value", length = 100)
    private String attribute3Value;

    @Column(name = "cost_price", precision = 15, scale = 2)
    private BigDecimal costPrice = BigDecimal.ZERO;

    @Column(name = "selling_price", precision = 15, scale = 2)
    private BigDecimal sellingPrice = BigDecimal.ZERO;

    @Column(name = "is_active")
    private Boolean isActive = true;

    @CreatedDate
    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime createdAt;

    @LastModifiedDate
    @Column(name = "updated_at")
    private LocalDateTime updatedAt;
}
