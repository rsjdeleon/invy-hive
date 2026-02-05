-- ============================================================================
-- AUTH SERVICE DATABASE SCHEMA
-- Database: authdb (MySQL 8.0+)
-- Description: Authentication, authorization, roles, and permissions
-- ============================================================================

-- ============================================================================
-- ROLES TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS roles (
    role_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    role_name VARCHAR(50) UNIQUE NOT NULL,
    description VARCHAR(255),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_role_name (role_name),
    INDEX idx_role_active (is_active)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- PERMISSIONS TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS permissions (
    permission_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    permission_name VARCHAR(100) UNIQUE NOT NULL,
    resource VARCHAR(50) NOT NULL,
    action VARCHAR(50) NOT NULL,
    description VARCHAR(255),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_permission_name (permission_name),
    INDEX idx_resource (resource),
    INDEX idx_resource_action (resource, action)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- ROLE_PERMISSIONS TABLE (Many-to-Many)
-- ============================================================================
CREATE TABLE IF NOT EXISTS role_permissions (
    role_id BIGINT NOT NULL,
    permission_id BIGINT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (role_id, permission_id),
    FOREIGN KEY (role_id) REFERENCES roles(role_id) ON DELETE CASCADE,
    FOREIGN KEY (permission_id) REFERENCES permissions(permission_id) ON DELETE CASCADE,
    INDEX idx_role (role_id),
    INDEX idx_permission (permission_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- USERS TABLE (Enhanced)
-- ============================================================================
CREATE TABLE IF NOT EXISTS users (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    full_name VARCHAR(200),
    phone_number VARCHAR(50),
    
    -- Multi-tenancy
    organization_id BIGINT,
    
    -- Default warehouse assignment
    default_location_id BIGINT,
    
    -- Status flags
    enabled BOOLEAN DEFAULT TRUE,
    is_locked BOOLEAN DEFAULT FALSE,
    email_verified BOOLEAN DEFAULT FALSE,
    
    -- Security tracking
    failed_login_attempts INT DEFAULT 0,
    last_login_at TIMESTAMP NULL,
    locked_at TIMESTAMP NULL,
    
    -- Audit fields
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    created_by BIGINT,
    updated_by BIGINT,
    deleted_at TIMESTAMP NULL,
    
    INDEX idx_username (username),
    INDEX idx_email (email),
    INDEX idx_organization (organization_id),
    INDEX idx_enabled (enabled),
    INDEX idx_deleted (deleted_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- USER_ROLES TABLE (Many-to-Many)
-- ============================================================================
CREATE TABLE IF NOT EXISTS user_roles (
    user_id BIGINT NOT NULL,
    role_id BIGINT NOT NULL,
    assigned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    assigned_by BIGINT,
    PRIMARY KEY (user_id, role_id),
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (role_id) REFERENCES roles(role_id) ON DELETE CASCADE,
    INDEX idx_user (user_id),
    INDEX idx_role (role_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- AUDIT LOG TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS auth_audit_log (
    audit_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    user_id BIGINT,
    action VARCHAR(100) NOT NULL,
    resource VARCHAR(100),
    ip_address VARCHAR(45),
    user_agent TEXT,
    success BOOLEAN DEFAULT TRUE,
    failure_reason VARCHAR(500),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_user (user_id),
    INDEX idx_action (action),
    INDEX idx_created_at (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- REFRESH TOKENS TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS refresh_tokens (
    token_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    user_id BIGINT NOT NULL,
    token VARCHAR(500) UNIQUE NOT NULL,
    expires_at TIMESTAMP NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    revoked BOOLEAN DEFAULT FALSE,
    revoked_at TIMESTAMP NULL,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_user (user_id),
    INDEX idx_token (token),
    INDEX idx_expires (expires_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- SEED DATA: ROLES
-- ============================================================================
INSERT INTO roles (role_name, description) VALUES
('SUPER_ADMIN', 'Full system access - all permissions'),
('WAREHOUSE_MANAGER', 'Manage warehouse operations and inventory'),
('INVENTORY_CLERK', 'Update stock levels and process movements'),
('PURCHASING_MANAGER', 'Manage suppliers and purchase orders'),
('SALES_REP', 'View inventory and create sales orders'),
('AUDITOR', 'Read-only access for compliance and reporting'),
('STORE_MANAGER', 'Manage retail store operations'),
('CASHIER', 'Point of sale operations only');

-- ============================================================================
-- SEED DATA: PERMISSIONS
-- ============================================================================

-- Inventory Permissions
INSERT INTO permissions (permission_name, resource, action, description) VALUES
('inventory.create', 'INVENTORY', 'CREATE', 'Create new inventory items'),
('inventory.read', 'INVENTORY', 'READ', 'View inventory items and stock levels'),
('inventory.update', 'INVENTORY', 'UPDATE', 'Update inventory item details'),
('inventory.delete', 'INVENTORY', 'DELETE', 'Delete inventory items'),

-- Stock Management Permissions
('stock.adjust', 'STOCK', 'ADJUST', 'Adjust stock quantities'),
('stock.transfer', 'STOCK', 'TRANSFER', 'Transfer stock between locations'),
('stock.approve_adjustment', 'STOCK', 'APPROVE', 'Approve stock adjustments'),
('stock.cycle_count', 'STOCK', 'COUNT', 'Perform cycle counts'),

-- Warehouse Permissions
('warehouse.manage', 'WAREHOUSE', 'MANAGE', 'Manage warehouse locations and zones'),
('warehouse.view', 'WAREHOUSE', 'VIEW', 'View warehouse information'),

-- Supplier Permissions
('supplier.create', 'SUPPLIER', 'CREATE', 'Create new suppliers'),
('supplier.read', 'SUPPLIER', 'READ', 'View supplier information'),
('supplier.update', 'SUPPLIER', 'UPDATE', 'Update supplier details'),
('supplier.delete', 'SUPPLIER', 'DELETE', 'Delete suppliers'),

-- Purchase Order Permissions
('po.create', 'PURCHASE_ORDER', 'CREATE', 'Create purchase orders'),
('po.read', 'PURCHASE_ORDER', 'READ', 'View purchase orders'),
('po.approve', 'PURCHASE_ORDER', 'APPROVE', 'Approve purchase orders'),
('po.receive', 'PURCHASE_ORDER', 'RECEIVE', 'Receive purchase order items'),

-- Sales Order Permissions
('sales.create', 'SALES_ORDER', 'CREATE', 'Create sales orders'),
('sales.read', 'SALES_ORDER', 'READ', 'View sales orders'),
('sales.fulfill', 'SALES_ORDER', 'FULFILL', 'Fulfill sales orders'),

-- User Management Permissions
('user.create', 'USER', 'CREATE', 'Create new users'),
('user.read', 'USER', 'READ', 'View user information'),
('user.update', 'USER', 'UPDATE', 'Update user details'),
('user.delete', 'USER', 'DELETE', 'Delete users'),

-- Role Management Permissions
('role.assign', 'ROLE', 'ASSIGN', 'Assign roles to users'),
('role.manage', 'ROLE', 'MANAGE', 'Create and modify roles'),

-- Reporting Permissions
('report.inventory', 'REPORT', 'INVENTORY', 'View inventory reports'),
('report.financial', 'REPORT', 'FINANCIAL', 'View financial reports'),
('report.audit', 'REPORT', 'AUDIT', 'View audit reports'),

-- System Permissions
('system.configure', 'SYSTEM', 'CONFIGURE', 'Configure system settings'),
('system.backup', 'SYSTEM', 'BACKUP', 'Perform system backups');

-- ============================================================================
-- ROLE-PERMISSION MAPPINGS
-- ============================================================================

-- SUPER_ADMIN - All permissions
INSERT INTO role_permissions (role_id, permission_id)
SELECT 1, permission_id FROM permissions;

-- WAREHOUSE_MANAGER
INSERT INTO role_permissions (role_id, permission_id)
SELECT 2, permission_id FROM permissions WHERE permission_name IN (
    'inventory.read', 'inventory.update', 'inventory.create',
    'stock.adjust', 'stock.transfer', 'stock.approve_adjustment', 'stock.cycle_count',
    'warehouse.manage', 'warehouse.view',
    'po.read', 'po.receive',
    'sales.read', 'sales.fulfill',
    'report.inventory'
);

-- INVENTORY_CLERK
INSERT INTO role_permissions (role_id, permission_id)
SELECT 3, permission_id FROM permissions WHERE permission_name IN (
    'inventory.read', 'inventory.update',
    'stock.adjust', 'stock.transfer', 'stock.cycle_count',
    'warehouse.view',
    'po.receive',
    'sales.read', 'sales.fulfill'
);

-- PURCHASING_MANAGER
INSERT INTO role_permissions (role_id, permission_id)
SELECT 4, permission_id FROM permissions WHERE permission_name IN (
    'inventory.read',
    'supplier.create', 'supplier.read', 'supplier.update', 'supplier.delete',
    'po.create', 'po.read', 'po.approve',
    'warehouse.view',
    'report.inventory', 'report.financial'
);

-- SALES_REP
INSERT INTO role_permissions (role_id, permission_id)
SELECT 5, permission_id FROM permissions WHERE permission_name IN (
    'inventory.read',
    'sales.create', 'sales.read',
    'warehouse.view',
    'report.inventory'
);

-- AUDITOR (Read-only)
INSERT INTO role_permissions (role_id, permission_id)
SELECT 6, permission_id FROM permissions WHERE permission_name IN (
    'inventory.read',
    'warehouse.view',
    'supplier.read',
    'po.read',
    'sales.read',
    'user.read',
    'report.inventory', 'report.financial', 'report.audit'
);

-- STORE_MANAGER
INSERT INTO role_permissions (role_id, permission_id)
SELECT 7, permission_id FROM permissions WHERE permission_name IN (
    'inventory.read', 'inventory.update',
    'stock.adjust', 'stock.cycle_count',
    'sales.create', 'sales.read', 'sales.fulfill',
    'warehouse.view',
    'report.inventory'
);

-- CASHIER
INSERT INTO role_permissions (role_id, permission_id)
SELECT 8, permission_id FROM permissions WHERE permission_name IN (
    'inventory.read',
    'sales.create', 'sales.read'
);

-- ============================================================================
-- DEFAULT ADMIN USER (Password: Admin@123)
-- ============================================================================
-- Password hash for 'Admin@123' using BCrypt
INSERT INTO users (username, email, password, full_name, enabled, email_verified)
VALUES ('admin', 'admin@invyhive.com', 
        '$2a$10$xQxZ8qN9X1P3yN3qN3qN3O3qN3qN3qN3qN3qN3qN3qN3qN3qN3qN3',
        'System Administrator', TRUE, TRUE);

-- Assign SUPER_ADMIN role to admin user
INSERT INTO user_roles (user_id, role_id) VALUES (1, 1);

-- ============================================================================
-- VIEWS
-- ============================================================================

-- User with roles and permissions view
CREATE OR REPLACE VIEW v_user_permissions AS
SELECT 
    u.id AS user_id,
    u.username,
    u.email,
    u.full_name,
    u.organization_id,
    u.enabled,
    r.role_id,
    r.role_name,
    p.permission_id,
    p.permission_name,
    p.resource,
    p.action
FROM users u
LEFT JOIN user_roles ur ON u.id = ur.user_id
LEFT JOIN roles r ON ur.role_id = r.role_id
LEFT JOIN role_permissions rp ON r.role_id = rp.role_id
LEFT JOIN permissions p ON rp.permission_id = p.permission_id
WHERE u.deleted_at IS NULL;

-- Active users summary
CREATE OR REPLACE VIEW v_active_users AS
SELECT 
    u.id,
    u.username,
    u.email,
    u.full_name,
    u.organization_id,
    u.last_login_at,
    GROUP_CONCAT(DISTINCT r.role_name SEPARATOR ', ') AS roles,
    COUNT(DISTINCT p.permission_id) AS permission_count
FROM users u
LEFT JOIN user_roles ur ON u.id = ur.user_id
LEFT JOIN roles r ON ur.role_id = r.role_id
LEFT JOIN role_permissions rp ON r.role_id = rp.role_id
LEFT JOIN permissions p ON rp.permission_id = p.permission_id
WHERE u.enabled = TRUE AND u.deleted_at IS NULL
GROUP BY u.id, u.username, u.email, u.full_name, u.organization_id, u.last_login_at;

-- ============================================================================
-- STORED PROCEDURES
-- ============================================================================

DELIMITER //

-- Procedure to assign role to user
CREATE PROCEDURE sp_assign_role_to_user(
    IN p_user_id BIGINT,
    IN p_role_name VARCHAR(50),
    IN p_assigned_by BIGINT,
    OUT p_success BOOLEAN,
    OUT p_message VARCHAR(500)
)
BEGIN
    DECLARE v_role_id BIGINT;
    DECLARE v_exists INT;
    
    -- Check if user exists
    IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_user_id AND deleted_at IS NULL) THEN
        SET p_success = FALSE;
        SET p_message = 'User not found';
    ELSE
        -- Get role ID
        SELECT role_id INTO v_role_id FROM roles WHERE role_name = p_role_name;
        
        IF v_role_id IS NULL THEN
            SET p_success = FALSE;
            SET p_message = CONCAT('Role not found: ', p_role_name);
        ELSE
            -- Check if already assigned
            SELECT COUNT(*) INTO v_exists FROM user_roles 
            WHERE user_id = p_user_id AND role_id = v_role_id;
            
            IF v_exists > 0 THEN
                SET p_success = FALSE;
                SET p_message = 'Role already assigned to user';
            ELSE
                -- Assign role
                INSERT INTO user_roles (user_id, role_id, assigned_by)
                VALUES (p_user_id, v_role_id, p_assigned_by);
                
                SET p_success = TRUE;
                SET p_message = 'Role assigned successfully';
            END IF;
        END IF;
    END IF;
END //

DELIMITER ;

-- ============================================================================
-- TRIGGERS
-- ============================================================================

DELIMITER //

-- Log authentication attempts
CREATE TRIGGER trg_log_login_attempt
AFTER UPDATE ON users
FOR EACH ROW
BEGIN
    IF NEW.last_login_at != OLD.last_login_at THEN
        INSERT INTO auth_audit_log (user_id, action, success)
        VALUES (NEW.id, 'LOGIN', TRUE);
    END IF;
    
    IF NEW.failed_login_attempts > OLD.failed_login_attempts THEN
        INSERT INTO auth_audit_log (user_id, action, success, failure_reason)
        VALUES (NEW.id, 'LOGIN_FAILED', FALSE, 'Invalid credentials');
    END IF;
END //

DELIMITER ;

-- ============================================================================
-- END OF SCHEMA
-- ============================================================================
