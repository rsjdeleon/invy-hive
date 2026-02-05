-- inventory_schema_mysql.sql
-- Comprehensive MySQL DDL for inventory system (2026-01-28)
-- Engine: InnoDB

SET @@foreign_key_checks = 0;

CREATE TABLE IF NOT EXISTS item_types (
  id INT AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(50) NOT NULL UNIQUE,
  description TEXT,
  INDEX (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS units (
  id INT AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(20) NOT NULL UNIQUE,
  name VARCHAR(100) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS unit_conversions (
  id INT AUTO_INCREMENT PRIMARY KEY,
  from_unit_id INT NOT NULL,
  to_unit_id INT NOT NULL,
  factor DECIMAL(30,12) NOT NULL,
  UNIQUE KEY (from_unit_id, to_unit_id),
  FOREIGN KEY (from_unit_id) REFERENCES units(id) ON DELETE CASCADE,
  FOREIGN KEY (to_unit_id) REFERENCES units(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS locations (
  id INT AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(100) NOT NULL UNIQUE,
  name VARCHAR(255) NOT NULL,
  type VARCHAR(50),
  description TEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS suppliers (
  id INT AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(100) NOT NULL UNIQUE,
  name VARCHAR(255) NOT NULL,
  contact JSON,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS items (
  id INT AUTO_INCREMENT PRIMARY KEY,
  sku VARCHAR(100) NOT NULL UNIQUE,
  name VARCHAR(255) NOT NULL,
  description TEXT,
  item_type_id INT NOT NULL,
  default_unit_id INT,
  catch_weight TINYINT(1) DEFAULT 0,
  is_active TINYINT(1) DEFAULT 1,
  track_serial TINYINT(1) DEFAULT 0,
  track_lot TINYINT(1) DEFAULT 0,
  perishable TINYINT(1) DEFAULT 0,
  shelf_life_days INT,
  reorder_point DECIMAL(30,12) DEFAULT 0,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (item_type_id) REFERENCES item_types(id),
  FOREIGN KEY (default_unit_id) REFERENCES units(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS plucodes (
  id INT AUTO_INCREMENT PRIMARY KEY,
  item_id INT NOT NULL,
  code VARCHAR(100) NOT NULL,
  type VARCHAR(50) DEFAULT 'plu',
  UNIQUE KEY (item_id, code),
  FOREIGN KEY (item_id) REFERENCES items(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS packagings (
  id INT AUTO_INCREMENT PRIMARY KEY,
  item_id INT NOT NULL,
  pack_type VARCHAR(50),
  qty_per_pack DECIMAL(30,12),
  net_weight DECIMAL(30,6),
  uom_id INT,
  FOREIGN KEY (item_id) REFERENCES items(id) ON DELETE CASCADE,
  FOREIGN KEY (uom_id) REFERENCES units(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS item_suppliers (
  id INT AUTO_INCREMENT PRIMARY KEY,
  item_id INT NOT NULL,
  supplier_id INT NOT NULL,
  supplier_sku VARCHAR(200),
  lead_time_days INT,
  purchase_uom_id INT,
  last_cost DECIMAL(30,12),
  UNIQUE KEY (item_id, supplier_id),
  FOREIGN KEY (item_id) REFERENCES items(id) ON DELETE CASCADE,
  FOREIGN KEY (supplier_id) REFERENCES suppliers(id),
  FOREIGN KEY (purchase_uom_id) REFERENCES units(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS item_supplier_lots (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  item_supplier_id INT NOT NULL,
  supplier_lot VARCHAR(255),
  received_at DATETIME,
  documents JSON,
  UNIQUE KEY (item_supplier_id, supplier_lot),
  FOREIGN KEY (item_supplier_id) REFERENCES item_suppliers(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS item_components (
  parent_item_id INT NOT NULL,
  component_item_id INT NOT NULL,
  quantity DECIMAL(30,12) NOT NULL,
  unit_id INT,
  sequence SMALLINT DEFAULT 0,
  PRIMARY KEY (parent_item_id, component_item_id),
  FOREIGN KEY (parent_item_id) REFERENCES items(id) ON DELETE CASCADE,
  FOREIGN KEY (component_item_id) REFERENCES items(id),
  FOREIGN KEY (unit_id) REFERENCES units(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS lots (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  item_id INT NOT NULL,
  lot_number VARCHAR(200) NOT NULL,
  quantity DECIMAL(30,12) NOT NULL DEFAULT 0,
  quantity_reserved DECIMAL(30,12) NOT NULL DEFAULT 0,
  manufacture_date DATE,
  expiry_date DATE,
  location_id INT,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY (item_id, lot_number),
  FOREIGN KEY (item_id) REFERENCES items(id) ON DELETE CASCADE,
  FOREIGN KEY (location_id) REFERENCES locations(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE INDEX idx_lots_item ON lots(item_id);
CREATE INDEX idx_lots_item_expiry ON lots(item_id, expiry_date);

CREATE TABLE IF NOT EXISTS serials (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  serial VARCHAR(200) NOT NULL UNIQUE,
  item_id INT NOT NULL,
  status VARCHAR(50) NOT NULL DEFAULT 'available',
  lot_id BIGINT,
  location_id INT,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (item_id) REFERENCES items(id) ON DELETE CASCADE,
  FOREIGN KEY (lot_id) REFERENCES lots(id),
  FOREIGN KEY (location_id) REFERENCES locations(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE INDEX idx_serials_item ON serials(item_id);

CREATE TABLE IF NOT EXISTS inventory (
  item_id INT NOT NULL,
  location_id INT NOT NULL,
  lot_id BIGINT,
  quantity DECIMAL(30,12) NOT NULL DEFAULT 0,
  quantity_reserved DECIMAL(30,12) NOT NULL DEFAULT 0,
  unit_cost DECIMAL(30,12),
  updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (item_id, location_id, lot_id),
  FOREIGN KEY (item_id) REFERENCES items(id),
  FOREIGN KEY (location_id) REFERENCES locations(id),
  FOREIGN KEY (lot_id) REFERENCES lots(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE INDEX idx_inventory_item_location ON inventory(item_id, location_id);

CREATE TABLE IF NOT EXISTS inventory_transactions (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  item_id INT NOT NULL,
  location_id INT,
  lot_id BIGINT,
  serial_id BIGINT,
  change_qty DECIMAL(30,12) NOT NULL,
  txn_type VARCHAR(100) NOT NULL,
  reference VARCHAR(255),
  reference_type VARCHAR(50),
  supplier_lot_id BIGINT,
  unit_cost DECIMAL(30,12),
  created_by VARCHAR(100),
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (item_id) REFERENCES items(id),
  FOREIGN KEY (location_id) REFERENCES locations(id),
  FOREIGN KEY (lot_id) REFERENCES lots(id),
  FOREIGN KEY (serial_id) REFERENCES serials(id),
  FOREIGN KEY (supplier_lot_id) REFERENCES item_supplier_lots(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE INDEX idx_txn_item_time ON inventory_transactions(item_id, created_at);

CREATE TABLE IF NOT EXISTS inventory_reservations (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  item_id INT NOT NULL,
  location_id INT,
  lot_id BIGINT,
  quantity DECIMAL(30,12) NOT NULL,
  reference VARCHAR(255),
  expires_at DATETIME,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  created_by VARCHAR(100),
  FOREIGN KEY (item_id) REFERENCES items(id),
  FOREIGN KEY (location_id) REFERENCES locations(id),
  FOREIGN KEY (lot_id) REFERENCES lots(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE INDEX idx_reservations_item ON inventory_reservations(item_id);

CREATE TABLE IF NOT EXISTS inventory_cost_layers (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  item_id INT NOT NULL,
  location_id INT,
  lot_id BIGINT,
  quantity DECIMAL(30,12) NOT NULL,
  unit_cost DECIMAL(30,12) NOT NULL,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  source_txn_id BIGINT,
  FOREIGN KEY (item_id) REFERENCES items(id),
  FOREIGN KEY (location_id) REFERENCES locations(id),
  FOREIGN KEY (lot_id) REFERENCES lots(id),
  FOREIGN KEY (source_txn_id) REFERENCES inventory_transactions(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE INDEX idx_cost_layers_item ON inventory_cost_layers(item_id);

CREATE TABLE IF NOT EXISTS inventory_quality_checks (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  lot_id BIGINT NOT NULL,
  checked_by VARCHAR(100),
  check_date DATETIME DEFAULT CURRENT_TIMESTAMP,
  result VARCHAR(50),
  notes TEXT,
  FOREIGN KEY (lot_id) REFERENCES lots(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS inventory_disposals (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  item_id INT NOT NULL,
  lot_id BIGINT,
  location_id INT,
  quantity DECIMAL(30,12) NOT NULL,
  reason VARCHAR(255),
  disposed_by VARCHAR(100),
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (item_id) REFERENCES items(id),
  FOREIGN KEY (lot_id) REFERENCES lots(id),
  FOREIGN KEY (location_id) REFERENCES locations(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS inventory_recalls (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  item_id INT,
  lot_id BIGINT,
  serial_id BIGINT,
  recall_reason TEXT,
  recall_date DATETIME DEFAULT CURRENT_TIMESTAMP,
  status VARCHAR(50) DEFAULT 'open',
  FOREIGN KEY (item_id) REFERENCES items(id),
  FOREIGN KEY (lot_id) REFERENCES lots(id),
  FOREIGN KEY (serial_id) REFERENCES serials(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE INDEX IF NOT EXISTS idx_items_sku ON items(sku);
CREATE INDEX IF NOT EXISTS idx_plucodes_code ON plucodes(code);
CREATE INDEX IF NOT EXISTS idx_inventory_recalls_item ON inventory_recalls(item_id);

SET @@foreign_key_checks = 1;

-- Views (MySQL may require DEFINER privileges; create manually if needed)
DROP VIEW IF EXISTS view_current_stock;
CREATE VIEW view_current_stock AS
SELECT
  inv.item_id,
  it.sku,
  it.name,
  SUM(inv.quantity) AS total_onhand,
  SUM(inv.quantity_reserved) AS total_reserved
FROM inventory inv
JOIN items it ON inv.item_id = it.id
GROUP BY inv.item_id, it.sku, it.name;

DROP VIEW IF EXISTS view_available_stock;
CREATE VIEW view_available_stock AS
SELECT
  inv.item_id,
  inv.location_id,
  inv.lot_id,
  inv.quantity,
  inv.quantity_reserved,
  (inv.quantity - inv.quantity_reserved) AS available_qty
FROM inventory inv;

DROP VIEW IF EXISTS view_fefo_pick;
CREATE VIEW view_fefo_pick AS
SELECT
  l.item_id,
  l.id AS lot_id,
  l.lot_number,
  l.expiry_date,
  (l.quantity - l.quantity_reserved) AS available_qty,
  l.location_id
FROM lots l
WHERE (l.quantity - l.quantity_reserved) > 0
ORDER BY l.item_id, l.expiry_date IS NULL, l.expiry_date;

-- End of DDL
INVENTORY SCHEMA — MySQL README

Date: 2026-01-28

Purpose
-------
This document explains every table in the comprehensive inventory schema and provides MySQL-specific notes and operational guidance. It pairs with `inventory_schema_mysql.sql` (DDL) included in the project root.

High-level plan
- Map each table to a short description and the important columns.
- Note MySQL-specific differences from PostgreSQL (types, auto-increment, JSON, timestamps).
- Provide operational rules for groceries (FEFO, recalls, disposals, catch-weight) adapted to MySQL.

Checklist
- [x] Document each table and column intent
- [x] Explain relationships and important constraints for MySQL
- [x] Provide FEFO/recall example queries adapted for MySQL
- [x] Provide guidance on index and transactional usage for MySQL

Mapping of core tables (explanations)
------------------------------------
Note: refer to `inventory_schema_mysql.sql` for the actual DDL. Below each table is described with purpose and important columns.

- `item_types`
  - Purpose: classify items by behavior (single, serialized, bulk, kit, service).
  - Important columns: `id` (PK, INT AUTO_INCREMENT), `code` (unique), `description`.
  - MySQL notes: simple lookup table; keep `code` indexed and unique.

- `units`
  - Purpose: units of measure (ea, kg, lb, l).
  - Important columns: `id`, `code`, `name`.
  - MySQL notes: small reference table; use DECIMAL for quantities when needed.

- `unit_conversions`
  - Purpose: conversion factors between units.
  - Important columns: `from_unit_id`, `to_unit_id`, `factor` (DECIMAL).
  - MySQL notes: enforce uniqueness on (from_unit_id, to_unit_id).

- `locations`
  - Purpose: warehouses, stores, bins. Important for per-location inventory.
  - Important columns: `id`, `code`, `name`, `type`, `description`.
  - MySQL notes: use InnoDB and FK constraints to enforce referential integrity.

- `suppliers`
  - Purpose: vendor/supplier master used for traceability and purchases.
  - Important columns: `id`, `code`, `name`, `contact` (JSON), `created_at` (DATETIME).
  - MySQL notes: use `JSON` type for `contact` (MySQL 5.7+ / 8.0).

- `items`
  - Purpose: core product catalogue.
  - Important columns:
    - `id`, `sku` (unique), `name`, `description`
    - `item_type_id` → `item_types`
    - `default_unit_id` → `units`
    - `catch_weight` (boolean), `track_serial`, `track_lot`, `perishable`, `shelf_life_days`
    - `reorder_point`, `created_at`
  - MySQL notes: store boolean flags as TINYINT(1). Use DECIMAL for numeric fields.

- `plucodes`
  - Purpose: PLU/barcode mapping for POS integration.
  - Important columns: `id`, `item_id`, `code`, `type`.
  - MySQL notes: `code` can be VARCHAR; index for fast lookup at POS.

- `packagings`
  - Purpose: packaging hierarchy (each, case, tray), convert between shipping vs retail UoMs.
  - Important columns: `id`, `item_id`, `pack_type`, `qty_per_pack`, `net_weight`, `uom_id`.

- `item_suppliers`
  - Purpose: supplier-specific SKU, lead times, purchase UOMs and cost.
  - Important columns: `id`, `item_id`, `supplier_id`, `supplier_sku`, `lead_time_days`, `purchase_uom_id`, `last_cost`.

- `item_supplier_lots`
  - Purpose: map supplier lots to our `lots` for traceability.
  - Important columns: `id`, `item_supplier_id`, `supplier_lot`, `received_at`.
  - MySQL notes: useful in recalls and FEFO decisions.

- `item_components`
  - Purpose: BOM / recipe for kits, bundles and multi-ingredient finished goods.
  - Important columns: `parent_item_id`, `component_item_id`, `quantity`, `unit_id`.
  - MySQL notes: composite primary key on (parent_item_id, component_item_id).

- `lots`
  - Purpose: lot/batch tracking for perishable or bulk items.
  - Important columns: `id` (BIGINT AUTO_INCREMENT), `item_id`, `lot_number` (unique per item), `quantity`, `quantity_reserved`, `manufacture_date`, `expiry_date`, `location_id`, `created_at`.
  - MySQL notes: index on (`item_id`, `expiry_date`) for FEFO selection.

- `serials`
  - Purpose: one row per serialized unit (unique serial number).
  - Important columns: `id` (BIGINT), `serial` (unique), `item_id`, `status`, `lot_id`, `location_id`, `created_at`.

- `inventory`
  - Purpose: aggregated snapshot per (item, location, lot). Fast reads for balances.
  - Important columns: `item_id`, `location_id`, `lot_id`, `quantity`, `quantity_reserved`, `unit_cost`, `updated_at`.
  - MySQL notes: keep in sync with `inventory_transactions` by transactional updates.

- `inventory_transactions`
  - Purpose: immutable audit trail of all inventory mutations.
  - Important columns: `id`, `item_id`, `location_id`, `lot_id`, `serial_id`, `change_qty`, `txn_type`, `reference`, `supplier_lot_id`, `unit_cost`, `created_by`, `created_at`.
  - MySQL notes: partitioning/archiving recommended in high-volume systems.

- `inventory_reservations`
  - Purpose: reserve stock for orders until fulfillment or expiry.
  - Important columns: `id`, `item_id`, `location_id`, `lot_id`, `quantity`, `reference`, `expires_at`, `created_at`.

- `inventory_cost_layers`
  - Purpose: cost layers to implement FIFO/LIFO/Weighted average costing.
  - Important columns: `id`, `item_id`, `location_id`, `lot_id`, `quantity`, `unit_cost`, `created_at`, `source_txn_id`.

- `inventory_quality_checks`
  - Purpose: QC records for lots (visual, temperature log, sampling results).
  - Important columns: `id`, `lot_id`, `checked_by`, `check_date`, `result`, `notes`.

- `inventory_disposals`
  - Purpose: record spoilage/destruction events and reasons.
  - Important columns: `id`, `item_id`, `lot_id`, `location_id`, `quantity`, `reason`, `disposed_by`, `created_at`.

- `inventory_recalls`
  - Purpose: tag and track recall events across items, lots or serials.
  - Important columns: `id`, `item_id`, `lot_id`, `serial_id`, `recall_reason`, `recall_date`, `status`.

Views and helper queries
------------------------
- `view_current_stock` (view): aggregates `inventory` across locations and lots.
- `view_available_stock` (view): computes `quantity - quantity_reserved` per row.
- `view_fefo_pick` (view): lists available lots ordered by expiry for FEFO picks.

MySQL operational notes and best practices
----------------------------------------
- Use InnoDB engine for all tables to support transactions and foreign keys.
- Use `DECIMAL(30,12)` for quantities and costs to avoid floating point inaccuracies.
- Use `JSON` type for flexible fields (`suppliers.contact`, `item_supplier_lots.documents`) on MySQL 5.7+.
- Use `DATETIME` (or `TIMESTAMP`) with `DEFAULT CURRENT_TIMESTAMP` for created_at, but remember `TIMESTAMP` has timezone caveats in MySQL.
- Use explicit transactions and `SELECT ... FOR UPDATE` when altering `inventory`, `lots`, `serials` to avoid race conditions.
- Consider partitioning `inventory_transactions`, `lots`, `serials` by date or item for scale.
- Regularly archive or compress `inventory_transactions` for old periods.

FEFO selection example (MySQL)
-- Find available lots for item 123 ordered by earliest expiry then earliest received
-- SELECT l.id, l.lot_number, (l.quantity - l.quantity_reserved) AS available_qty, l.expiry_date, isl.received_at
-- FROM lots l
-- LEFT JOIN item_supplier_lots isl ON isl.id = l.item_supplier_lot_id
-- WHERE l.item_id = 123 AND (l.quantity - l.quantity_reserved) > 0
-- ORDER BY IFNULL(l.expiry_date, '9999-12-31') ASC, isl.received_at ASC;

Recall example (MySQL)
-- Mark affected inventory as quarantined or zero out quantities for a supplier lot number
-- UPDATE inventory inv
-- JOIN lots l ON inv.lot_id = l.id
-- JOIN item_supplier_lots isl ON isl.id = l.item_supplier_lot_id
-- SET inv.quantity = 0
-- WHERE isl.supplier_lot = 'SUPPLIER1234';

Next steps
----------
I created `inventory_schema_mysql.sql` with full CREATE TABLE statements for MySQL and this README. You can review or request:
- Stored procedures for atomic operations (FEFO pick, receive, assemble, recall)
- Sample data and unit tests that exercise grocery flows
- Triggers to enforce business rules (prevent negative stock, require serials when item.track_serial is true)

Files created
- `INVENTORY_SCHEMA_MYSQL_README.md` — this documentation
- `inventory_schema_mysql.sql` — MySQL DDL (in project root)

If you'd like, I can now run a quick validation of the SQL file (basic syntax checks) or generate sample data. Tell me which you'd like next.
