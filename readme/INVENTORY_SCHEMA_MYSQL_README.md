INVENTORY SCHEMA — MySQL README

Date: 2026-01-28

Purpose
-------
This README documents the MySQL implementation of a comprehensive inventory schema that supports:
- Single unit items
- Serialized (one-to-one) items
- Lot / batch (bulk) items
- Kits / multi-ingredient items (BOM)
- Grocery-specific features: PLU, catch-weight, perishable FEFO picking, recalls, disposals
- Per-location stock, reservations, cost layers and a complete audit trail

Files in this folder
- `inventory_schema_mysql.sql` — runnable MySQL DDL (InnoDB) to create the schema.
- `INVENTORY_SCHEMA_MYSQL_README.md` — this file.

How to use
----------
- Run `inventory_schema_mysql.sql` against a MySQL 8.0 (or compatible) server to create tables and views.
- Use InnoDB and enable foreign key checks. Use transactions and SELECT ... FOR UPDATE when mutating inventory-related rows.
- Quantities and costs use DECIMAL to avoid floating-point rounding issues.

High-level checklist (what I will document)
- [x] Explain each table and important columns
- [x] Note MySQL-specific types and constraints
- [x] Provide FEFO and recall example queries adapted for MySQL
- [x] Provide operational guidance and next steps

Table reference (purpose, key columns, notes)
--------------------------------------------
Note: INT = 32-bit, BIGINT for large tables. Use DECIMAL(30,12) for quantities/costs.

item_types
- Purpose: Classification of items (single, serialized, bulk, kit, service).
- Key: id (PK), code (unique), description.
- Notes: Lightweight lookup used by UI and validation.

units
- Purpose: Units of measure (ea, kg, g, l).
- Key: id, code, name.
- Notes: Use unit_conversions to map between units when necessary.

unit_conversions
- Purpose: Conversion factors between units.
- Key: from_unit_id, to_unit_id, factor (DECIMAL).
- Notes: UNIQUE(from_unit_id, to_unit_id).

locations
- Purpose: Physical or logical storage locations (warehouses, stores, bins).
- Key: id, code (unique), name, type.
- Notes: Inventory aggregates are scoped to `location_id`.

suppliers
- Purpose: Vendor/supplier master for traceability and procurement.
- Key: id, code, name, contact (JSON), created_at.
- Notes: Use JSON for flexible contact data (MySQL 5.7+ / 8.0).

items
- Purpose: Product catalog.
- Key: id, sku (unique), name, item_type_id, default_unit_id.
- Flags: catch_weight (variable weight), track_serial, track_lot, perishable.
- Perishable support: shelf_life_days and perishable boolean.

plucodes
- Purpose: PLU/barcode mapping used by POS and label printers.
- Key: id, item_id (FK), code, type (plu/barcode).
- Notes: Index `code` for fast POS lookup.

packagings
- Purpose: Packaging hierarchy and conversion (each, case, tray).
- Key: id, item_id, pack_type, qty_per_pack, net_weight, uom_id.

item_suppliers
- Purpose: Supplier-specific data (supplier SKU, lead time, cost).
- Key: item_id, supplier_id, supplier_sku, purchase_uom_id, last_cost.

item_supplier_lots
- Purpose: Map supplier lot metadata to inventory `lots` (traceability, recalls).
- Key: item_supplier_id, supplier_lot, received_at, documents (JSON).

item_components
- Purpose: Bill of Materials (BOM) for kits, recipes, or assemblies.
- Key: parent_item_id, component_item_id, quantity, unit_id.
- Notes: Composite PK (parent_item_id, component_item_id).

lots
- Purpose: Lot/batch records for lot-tracked items and perishables.
- Key: id, item_id, lot_number (unique per item), quantity, quantity_reserved, expiry_date, location_id.
- Notes: Index (item_id, expiry_date) for FEFO picking.

serials
- Purpose: One row per serialized physical unit.
- Key: id, serial (unique), item_id, status, lot_id, location_id.
- Notes: Use when track_serial = 1; status enumerates lifecycle states.

inventory
- Purpose: Denormalized snapshot per (item, location, lot) for fast reads.
- Key: item_id, location_id, lot_id (nullable), quantity, quantity_reserved, unit_cost.
- Notes: Maintain atomically with inventory_transactions.

inventory_transactions
- Purpose: Immutable audit trail of every inventory movement.
- Key: id, item_id, location_id, lot_id, serial_id, change_qty, txn_type, supplier_lot_id, unit_cost, created_at.
- Notes: Append-only; use as the true history for reconciliation.

inventory_reservations
- Purpose: Reserve stock for orders until fulfillment or expiry.
- Key: id, item_id, location_id, lot_id, quantity, reference, expires_at.

inventory_cost_layers
- Purpose: Track receipt layers for FIFO/LIFO/average costing.
- Key: id, item_id, location_id, lot_id, quantity (remaining), unit_cost, source_txn_id.

inventory_quality_checks
- Purpose: QC inspections for lots (temperature, visual checks, sampling).
- Key: id, lot_id, checked_by, check_date, result, notes.

inventory_disposals
- Purpose: Record spoilage/waste/destruction events and reasons.
- Key: id, item_id, lot_id, location_id, quantity, reason, disposed_by, created_at.

inventory_recalls
- Purpose: Track recall events and status across items, lots, or serials.
- Key: id, item_id, lot_id, serial_id, recall_reason, recall_date, status.

Views / Queries (examples)
--------------------------
FEFO selection example (MySQL)
-- Find available lots for item 123 ordered by earliest expiry then received date
-- SELECT l.id, l.lot_number, (l.quantity - l.quantity_reserved) AS available_qty, l.expiry_date, isl.received_at
-- FROM lots l
-- LEFT JOIN item_supplier_lots isl ON isl.item_supplier_id = ??? -- join via your linking column
-- WHERE l.item_id = 123 AND (l.quantity - l.quantity_reserved) > 0
-- ORDER BY IFNULL(l.expiry_date, '9999-12-31') ASC, isl.received_at ASC;

Recall handling example
-- Move or zero affected inventory for a supplier lot
-- UPDATE inventory inv
-- JOIN lots l ON inv.lot_id = l.id
-- JOIN item_supplier_lots isl ON isl.item_supplier_id = ? AND isl.supplier_lot = 'SUPPLIER1234'
-- SET inv.quantity = 0
-- WHERE inv.lot_id = l.id;

Operational guidance and best practices
--------------------------------------
- Always update `inventory` and insert `inventory_transactions` inside the same DB transaction.
- Use SELECT ... FOR UPDATE when checking and modifying `inventory`, `lots` or `serials` to avoid race conditions.
- Consider stored procedures for common atomic flows: receive_lot, reserve_stock, pick_fefo, assemble_kit, recall_lot, auto_dispose_expired.
- Partition/Archive `inventory_transactions` and `serials` by date for scale when volume is high.
- Add triggers (optional) to enforce invariants (e.g., prevent negative quantity, require serial creation when track_serial=1).

Index and performance notes
- Index lots on (item_id, expiry_date) and (item_id, lot_number).
- Index plucodes.code for POS lookups.
- Index inventory(item_id, location_id) for balance reads.
- Use EXPLAIN on critical queries and add composite indexes as needed.

Next steps
----------
- If you want, I can generate stored procedures for: `receive_grocery_lot`, `pick_fefo`, `reserve_stock`, `auto_dispose_expired`, and `recall_by_supplier_lot`.
- I can also create sample data and a small test harness (SQL scripts) to validate flows.

Contact
-------
Tell me which next step you'd like: stored procedures, sample data, triggers, or run validation against a MySQL instance.

