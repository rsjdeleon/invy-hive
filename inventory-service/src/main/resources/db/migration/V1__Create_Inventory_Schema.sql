-- Inventory Service Database Schema
-- Based on Enhanced Universal Inventory Schema

-- =====================================================
-- 1. ORGANIZATIONS & LOCATIONS
-- =====================================================

CREATE TABLE organizations (
    organization_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    organization_name VARCHAR(200) NOT NULL,
    organization_code VARCHAR(50) UNIQUE NOT NULL,
    business_type ENUM('RETAIL', 'WHOLESALE', 'MANUFACTURING', 'ECOMMERCE', 'PHARMACY', 'FOOD_SERVICE', 'AUTOMOTIVE', 'HEALTHCARE', 'OTHER') NOT NULL,
    contact_email VARCHAR(100),
    contact_phone VARCHAR(20),
    address TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_org_code (organization_code),
    INDEX idx_org_active (is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE locations (
    location_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    organization_id BIGINT NOT NULL,
    location_name VARCHAR(200) NOT NULL,
    location_code VARCHAR(50) NOT NULL,
    location_type ENUM('WAREHOUSE', 'STORE', 'DISTRIBUTION_CENTER', 'MANUFACTURING_PLANT', 'PHARMACY', 'KITCHEN', 'SERVICE_CENTER', 'OTHER') NOT NULL,
    address TEXT,
    city VARCHAR(100),
    state VARCHAR(100),
    postal_code VARCHAR(20),
    country VARCHAR(100),
    contact_person VARCHAR(100),
    contact_phone VARCHAR(20),
    contact_email VARCHAR(100),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (organization_id) REFERENCES organizations(organization_id) ON DELETE CASCADE,
    UNIQUE KEY uk_org_location_code (organization_id, location_code),
    INDEX idx_location_org (organization_id),
    INDEX idx_location_active (is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- 2. CATEGORIES
-- =====================================================

CREATE TABLE categories (
    category_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    organization_id BIGINT NOT NULL,
    parent_category_id BIGINT NULL,
    category_name VARCHAR(200) NOT NULL,
    category_code VARCHAR(50) NOT NULL,
    description TEXT,
    level INT DEFAULT 1,
    path VARCHAR(500),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (organization_id) REFERENCES organizations(organization_id) ON DELETE CASCADE,
    FOREIGN KEY (parent_category_id) REFERENCES categories(category_id) ON DELETE SET NULL,
    UNIQUE KEY uk_org_category_code (organization_id, category_code),
    INDEX idx_category_org (organization_id),
    INDEX idx_category_parent (parent_category_id),
    INDEX idx_category_active (is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- 3. PRODUCTS
-- =====================================================

CREATE TABLE products (
    product_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    organization_id BIGINT NOT NULL,
    category_id BIGINT NULL,
    product_name VARCHAR(300) NOT NULL,
    product_code VARCHAR(100) NOT NULL,
    description TEXT,
    brand VARCHAR(100),
    manufacturer VARCHAR(100),
    barcode VARCHAR(100),
    sku VARCHAR(100),
    
    -- Universal Attributes
    unit_of_measure ENUM('PIECE', 'BOX', 'CASE', 'PALLET', 'KG', 'GRAM', 'LITER', 'ML', 'METER', 'SQMETER', 'DOSE', 'BOTTLE', 'PACK', 'SET', 'PAIR', 'OTHER') DEFAULT 'PIECE',
    reorder_level DECIMAL(15,3) DEFAULT 0,
    reorder_quantity DECIMAL(15,3) DEFAULT 0,
    
    -- Pricing
    cost_price DECIMAL(15,2) DEFAULT 0,
    selling_price DECIMAL(15,2) DEFAULT 0,
    tax_rate DECIMAL(5,2) DEFAULT 0,
    
    -- Product Type Specific
    is_perishable BOOLEAN DEFAULT FALSE,
    is_serialized BOOLEAN DEFAULT FALSE,
    is_batch_tracked BOOLEAN DEFAULT FALSE,
    requires_prescription BOOLEAN DEFAULT FALSE,
    
    -- Status
    is_active BOOLEAN DEFAULT TRUE,
    created_by BIGINT,
    updated_by BIGINT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    FOREIGN KEY (organization_id) REFERENCES organizations(organization_id) ON DELETE CASCADE,
    FOREIGN KEY (category_id) REFERENCES categories(category_id) ON DELETE SET NULL,
    UNIQUE KEY uk_org_product_code (organization_id, product_code),
    INDEX idx_product_org (organization_id),
    INDEX idx_product_category (category_id),
    INDEX idx_product_barcode (barcode),
    INDEX idx_product_sku (sku),
    INDEX idx_product_active (is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- 4. PRODUCT VARIANTS
-- =====================================================

CREATE TABLE product_variants (
    variant_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    product_id BIGINT NOT NULL,
    organization_id BIGINT NOT NULL,
    variant_name VARCHAR(200) NOT NULL,
    variant_code VARCHAR(100) NOT NULL,
    sku VARCHAR(100),
    barcode VARCHAR(100),
    
    -- Variant Attributes (size, color, strength, etc.)
    attribute_1_name VARCHAR(50),
    attribute_1_value VARCHAR(100),
    attribute_2_name VARCHAR(50),
    attribute_2_value VARCHAR(100),
    attribute_3_name VARCHAR(50),
    attribute_3_value VARCHAR(100),
    
    -- Pricing
    cost_price DECIMAL(15,2) DEFAULT 0,
    selling_price DECIMAL(15,2) DEFAULT 0,
    
    -- Status
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE,
    FOREIGN KEY (organization_id) REFERENCES organizations(organization_id) ON DELETE CASCADE,
    UNIQUE KEY uk_org_variant_code (organization_id, variant_code),
    INDEX idx_variant_product (product_id),
    INDEX idx_variant_org (organization_id),
    INDEX idx_variant_barcode (barcode)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- 5. STOCK LEVELS
-- =====================================================

CREATE TABLE stock_levels (
    stock_level_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    organization_id BIGINT NOT NULL,
    location_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    variant_id BIGINT NULL,
    
    -- Quantities
    quantity_on_hand DECIMAL(15,3) DEFAULT 0,
    quantity_reserved DECIMAL(15,3) DEFAULT 0,
    quantity_available DECIMAL(15,3) GENERATED ALWAYS AS (quantity_on_hand - quantity_reserved) STORED,
    quantity_in_transit DECIMAL(15,3) DEFAULT 0,
    
    -- Batch/Serial Tracking
    batch_number VARCHAR(100),
    serial_number VARCHAR(100),
    expiry_date DATE,
    manufacturing_date DATE,
    
    -- Location Details (bin, aisle, shelf)
    zone VARCHAR(50),
    aisle VARCHAR(50),
    rack VARCHAR(50),
    bin VARCHAR(50),
    
    -- Thresholds
    min_stock_level DECIMAL(15,3) DEFAULT 0,
    max_stock_level DECIMAL(15,3) DEFAULT 0,
    
    -- Timestamps
    last_counted_at TIMESTAMP NULL,
    last_movement_at TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    FOREIGN KEY (organization_id) REFERENCES organizations(organization_id) ON DELETE CASCADE,
    FOREIGN KEY (location_id) REFERENCES locations(location_id) ON DELETE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE,
    FOREIGN KEY (variant_id) REFERENCES product_variants(variant_id) ON DELETE CASCADE,
    UNIQUE KEY uk_stock_location_product_variant_batch (organization_id, location_id, product_id, variant_id, batch_number, serial_number),
    INDEX idx_stock_org (organization_id),
    INDEX idx_stock_location (location_id),
    INDEX idx_stock_product (product_id),
    INDEX idx_stock_variant (variant_id),
    INDEX idx_stock_batch (batch_number),
    INDEX idx_stock_expiry (expiry_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- 6. STOCK MOVEMENTS
-- =====================================================

CREATE TABLE stock_movements (
    movement_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    organization_id BIGINT NOT NULL,
    location_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    variant_id BIGINT NULL,
    
    -- Movement Details
    movement_type ENUM('IN', 'OUT', 'TRANSFER', 'ADJUSTMENT', 'RETURN', 'DAMAGE', 'EXPIRY', 'PRODUCTION', 'SALE', 'PURCHASE') NOT NULL,
    quantity DECIMAL(15,3) NOT NULL,
    unit_cost DECIMAL(15,2),
    total_cost DECIMAL(15,2),
    
    -- Batch/Serial
    batch_number VARCHAR(100),
    serial_number VARCHAR(100),
    
    -- Reference
    reference_type VARCHAR(50),
    reference_id BIGINT,
    reference_number VARCHAR(100),
    
    -- Transfer Details
    from_location_id BIGINT NULL,
    to_location_id BIGINT NULL,
    
    -- Audit
    movement_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    notes TEXT,
    created_by BIGINT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (organization_id) REFERENCES organizations(organization_id) ON DELETE CASCADE,
    FOREIGN KEY (location_id) REFERENCES locations(location_id) ON DELETE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE,
    FOREIGN KEY (variant_id) REFERENCES product_variants(variant_id) ON DELETE CASCADE,
    FOREIGN KEY (from_location_id) REFERENCES locations(location_id) ON DELETE SET NULL,
    FOREIGN KEY (to_location_id) REFERENCES locations(location_id) ON DELETE SET NULL,
    INDEX idx_movement_org (organization_id),
    INDEX idx_movement_location (location_id),
    INDEX idx_movement_product (product_id),
    INDEX idx_movement_type (movement_type),
    INDEX idx_movement_date (movement_date),
    INDEX idx_movement_reference (reference_type, reference_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- 7. INVENTORY ADJUSTMENTS
-- =====================================================

CREATE TABLE inventory_adjustments (
    adjustment_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    organization_id BIGINT NOT NULL,
    location_id BIGINT NOT NULL,
    adjustment_number VARCHAR(100) NOT NULL,
    adjustment_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    adjustment_type ENUM('PHYSICAL_COUNT', 'DAMAGE', 'EXPIRY', 'LOSS', 'FOUND', 'CORRECTION', 'OTHER') NOT NULL,
    status ENUM('DRAFT', 'PENDING', 'APPROVED', 'REJECTED') DEFAULT 'DRAFT',
    
    -- Approval
    approved_by BIGINT NULL,
    approved_at TIMESTAMP NULL,
    
    -- Audit
    reason TEXT,
    notes TEXT,
    created_by BIGINT,
    updated_by BIGINT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    FOREIGN KEY (organization_id) REFERENCES organizations(organization_id) ON DELETE CASCADE,
    FOREIGN KEY (location_id) REFERENCES locations(location_id) ON DELETE CASCADE,
    UNIQUE KEY uk_org_adjustment_number (organization_id, adjustment_number),
    INDEX idx_adjustment_org (organization_id),
    INDEX idx_adjustment_location (location_id),
    INDEX idx_adjustment_status (status),
    INDEX idx_adjustment_date (adjustment_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE inventory_adjustment_items (
    adjustment_item_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    adjustment_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    variant_id BIGINT NULL,
    
    -- Quantities
    expected_quantity DECIMAL(15,3) DEFAULT 0,
    actual_quantity DECIMAL(15,3) DEFAULT 0,
    variance_quantity DECIMAL(15,3) GENERATED ALWAYS AS (actual_quantity - expected_quantity) STORED,
    
    -- Batch/Serial
    batch_number VARCHAR(100),
    serial_number VARCHAR(100),
    
    -- Notes
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (adjustment_id) REFERENCES inventory_adjustments(adjustment_id) ON DELETE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE,
    FOREIGN KEY (variant_id) REFERENCES product_variants(variant_id) ON DELETE CASCADE,
    INDEX idx_adjustment_item_adjustment (adjustment_id),
    INDEX idx_adjustment_item_product (product_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =====================================================
-- 8. SEED DATA
-- =====================================================

-- Insert default organization
INSERT INTO organizations (organization_name, organization_code, business_type, contact_email, is_active) 
VALUES ('InvyHive Demo', 'DEMO001', 'RETAIL', 'admin@invyhive.com', TRUE);

-- Insert default location
INSERT INTO locations (organization_id, location_name, location_code, location_type, city, country, is_active)
VALUES (1, 'Main Warehouse', 'WH001', 'WAREHOUSE', 'New York', 'USA', TRUE);

-- Insert sample categories
INSERT INTO categories (organization_id, category_name, category_code, level, path, is_active)
VALUES 
(1, 'Electronics', 'ELEC', 1, '/ELEC', TRUE),
(1, 'Clothing', 'CLOTH', 1, '/CLOTH', TRUE),
(1, 'Food & Beverage', 'FOOD', 1, '/FOOD', TRUE);

-- =====================================================
-- 9. VIEWS FOR REPORTING
-- =====================================================

CREATE OR REPLACE VIEW v_inventory_summary AS
SELECT 
    sl.organization_id,
    o.organization_name,
    sl.location_id,
    l.location_name,
    sl.product_id,
    p.product_name,
    p.product_code,
    sl.variant_id,
    pv.variant_name,
    sl.quantity_on_hand,
    sl.quantity_reserved,
    sl.quantity_available,
    sl.quantity_in_transit,
    sl.batch_number,
    sl.expiry_date,
    p.unit_of_measure,
    p.cost_price,
    p.selling_price,
    (sl.quantity_on_hand * p.cost_price) AS total_cost_value,
    (sl.quantity_available * p.selling_price) AS total_selling_value
FROM stock_levels sl
JOIN organizations o ON sl.organization_id = o.organization_id
JOIN locations l ON sl.location_id = l.location_id
JOIN products p ON sl.product_id = p.product_id
LEFT JOIN product_variants pv ON sl.variant_id = pv.variant_id
WHERE sl.quantity_on_hand > 0;

-- =====================================================
-- 10. TRIGGERS
-- =====================================================

DELIMITER //

-- Trigger to update stock levels on stock movement
CREATE TRIGGER trg_update_stock_on_movement
AFTER INSERT ON stock_movements
FOR EACH ROW
BEGIN
    DECLARE v_stock_level_id BIGINT;
    
    -- Find or create stock level record
    SELECT stock_level_id INTO v_stock_level_id
    FROM stock_levels
    WHERE organization_id = NEW.organization_id
      AND location_id = NEW.location_id
      AND product_id = NEW.product_id
      AND (variant_id = NEW.variant_id OR (variant_id IS NULL AND NEW.variant_id IS NULL))
      AND (batch_number = NEW.batch_number OR (batch_number IS NULL AND NEW.batch_number IS NULL))
      AND (serial_number = NEW.serial_number OR (serial_number IS NULL AND NEW.serial_number IS NULL))
    LIMIT 1;
    
    -- If stock level doesn't exist, create it
    IF v_stock_level_id IS NULL THEN
        INSERT INTO stock_levels (organization_id, location_id, product_id, variant_id, batch_number, serial_number, quantity_on_hand, last_movement_at)
        VALUES (NEW.organization_id, NEW.location_id, NEW.product_id, NEW.variant_id, NEW.batch_number, NEW.serial_number, 0, NEW.movement_date);
        
        SET v_stock_level_id = LAST_INSERT_ID();
    END IF;
    
    -- Update quantity based on movement type
    IF NEW.movement_type IN ('IN', 'PURCHASE', 'RETURN', 'PRODUCTION') THEN
        UPDATE stock_levels 
        SET quantity_on_hand = quantity_on_hand + NEW.quantity,
            last_movement_at = NEW.movement_date
        WHERE stock_level_id = v_stock_level_id;
    ELSEIF NEW.movement_type IN ('OUT', 'SALE', 'DAMAGE', 'EXPIRY') THEN
        UPDATE stock_levels 
        SET quantity_on_hand = quantity_on_hand - NEW.quantity,
            last_movement_at = NEW.movement_date
        WHERE stock_level_id = v_stock_level_id;
    ELSEIF NEW.movement_type = 'TRANSFER' THEN
        -- Handle transfers separately if needed
        NULL;
    END IF;
END//

DELIMITER ;
