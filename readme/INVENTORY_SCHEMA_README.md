INVENTORY SCHEMA — README

Date: 2026-01-26

Overview
--------
This document describes a flexible, normalized PostgreSQL inventory schema that supports:
- Single unit items
- Serialized (one-to-one) items
- Lot/bulk-tracked items
- Kits / multi-ingredient items (BOM)
- Per-location stock and reservations
- Full audit trail of inventory movements

Use this README to understand each table's purpose, columns of note, relationships, and common usage patterns.

Contract / Goals
----------------
Inputs: items (catalog), locations, UoM, receipts/shipments/adjustments, BOMs, lots/serials.
Outputs: accurate on-hand and available quantities per item/location/lot, auditable transactions, BOM-based assembly/disassembly.
Success criteria: databases can represent serialized, bulk, kit, and single-unit patterns and maintain transactional audit history.

Table reference
---------------
Each table is listed with purpose, important columns, constraints, and notes.

- item_types
  - Purpose: classify items by behavior.
  - Important columns:
    - id (PK)
    - code: e.g. 'single', 'serialized', 'bulk', 'kit', 'service'
    - description
  - Notes: Use to drive UI and business logic (e.g., require serials when type = 'serialized').

- units
  - Purpose: store units of measure (UoM).
  - Important columns: id, code (ea, kg, l), name
  - Notes: Keep canonical UoMs here; pair with `unit_conversions` if items can be stocked in different UoMs.

- unit_conversions
  - Purpose: optional conversion factors between units.
  - Important columns: from_unit_id, to_unit_id, factor
  - Notes: factor > 0; multiply quantity in from_unit by factor to convert to to_unit.

- locations
  - Purpose: warehouses, stores, bins, or logical areas.
  - Important columns: id, code, name, description
  - Notes: Inventory is typically scoped to a `location_id`.

- items
  - Purpose: product/catalog master.
  - Important columns:
    - id (PK), sku (unique), name, description
    - item_type_id -> `item_types`
    - default_unit_id -> `units`
    - track_serial (boolean) — whether item is serialized
    - track_lot (boolean) — whether item uses lot tracking
    - is_active, reorder_point, created_at
  - Notes: Use `track_serial` / `track_lot` as quick checks in app logic. `item_type_id` gives the canonical classification.

- item_components
  - Purpose: Bill of Materials / kit components for parent items (recipes or bundles).
  - Important columns: parent_item_id, component_item_id, quantity, unit_id, sequence
  - Constraints: PK (parent_item_id, component_item_id)
  - Notes: quantity is component units per single parent; use in assembly/disassembly operations.

- lots
  - Purpose: lot/batch tracking for bulk items.
  - Important columns:
    - id (PK), item_id, lot_number (unique per item), quantity, quantity_reserved
    - manufacture_date, expiry_date, location_id, created_at
  - Notes: Keep lot-level attributes (expiry) here. For lot-tracked items, each receipt creates or updates a lot row.

- serials
  - Purpose: individual serial records for serialized items.
  - Important columns:
    - id, serial (unique), item_id, status, lot_id, location_id, created_at
  - Notes: One row per physical unit; status should reflect lifecycle (available, reserved, sold, repaired, scrapped).

- inventory
  - Purpose: denormalized / aggregated on-hand snapshot per item/location/lot.
  - Important columns:
    - item_id, location_id, lot_id (nullable)
    - quantity, quantity_reserved, unit_cost, updated_at
    - PK (item_id, location_id, lot_id)
  - Notes: Keep as an aggregated view of current balances for fast queries. Maintain by writing transactional updates alongside `inventory_transactions`.

- inventory_transactions
  - Purpose: immutable audit log of all inventory movements and adjustments.
  - Important columns:
    - id, item_id, location_id, lot_id, serial_id
    - change_qty (positive inbound, negative outbound)
    - txn_type (purchase, sale, adjustment, transfer, assembly)
    - reference, unit_cost, created_at, created_by
  - Notes: Use this as the source of truth for movement history. Keep operations idempotent where possible.

- inventory_reservations
  - Purpose: hold reservations for orders (sales/allocations) separate from `inventory_transactions`.
  - Important columns: id, item_id, location_id, lot_id, quantity, reference, expires_at, created_at
  - Notes: Reserving should update `inventory.quantity_reserved` (or `lots.quantity_reserved`) within the same transaction to avoid double allocation.

Indexes and views
-----------------
- Indexes: create indexes on fk columns and frequent search keys (item_id, location_id, created_at) for performance.
- sample view `view_available_stock`: calculates available = quantity - quantity_reserved.
- sample view `view_current_stock`: aggregates `inventory` across locations.

Common usage patterns and examples
---------------------------------
All examples assume you use transactions to keep snapshot tables (`inventory`, `lots`, `serials`) in sync with `inventory_transactions`.

1) Receive non-lot-tracked items (insert/update `inventory`, add an `inventory_transactions` row)

- Steps:
  - upsert an `inventory` row for (item_id, location_id, NULL).
  - insert an `inventory_transactions` row with change_qty = +N and txn_type = 'purchase'.

2) Receive lot-tracked items
- Steps:
  - insert OR update a `lots` row for (item_id, lot_number) and increment `lots.quantity`.
  - upsert `inventory` row referencing the `lot_id` and increment `inventory.quantity`.
  - insert corresponding `inventory_transactions` rows.

3) Receive serialized items
- Steps:
  - create one or more rows in `serials` (one per serial number); set status = 'available'.
  - upsert `inventory` row for the (item_id, location_id, NULL or special per-serial row) with quantity++.
  - insert `inventory_transactions` referencing the `serial_id` for traceability.

4) Reserve stock for a sales order
- Steps:
  - check available quantity (inventory.quantity - inventory.quantity_reserved).
  - create `inventory_reservations` record and increase `inventory.quantity_reserved` accordingly.
  - on fulfillment, reduce `inventory.quantity` and `inventory.quantity_reserved`, and insert `inventory_transactions` rows.

5) Assemble a kit / finished good
- Steps:
  - validate BOM in `item_components` and check component availability (account for reservations).
  - in a single transaction, decrement component `inventory` / lots / serials (and create `inventory_transactions` for each component) and increment the parent item's `inventory` quantity (plus `inventory_transactions` with txn_type = 'assembly').

Rules and consistency (transactional guidance)
--------------------------------------------
- Always perform read-checks and updates within a DB transaction. Use SELECT ... FOR UPDATE on `inventory` / `lots` rows you will modify to avoid races.
- Record every physical change in `inventory_transactions` inside the same transaction that updates `inventory` and `lots` / `serials`.
- Keep `inventory` as a fast read model: consider rebuilding it from `inventory_transactions` if suspected out-of-sync.
- Optionally: create triggers or stored procedures to centralize updates (reserve_stock, release_reservation, receive_purchase, transfer_stock, assemble_kit).

Edge cases and behaviour notes
-----------------------------
- Negative stock: Decide whether to allow transient `inventory.quantity` (e.g., backorders). Enforce via triggers or app logic if not allowed.
- Unit conversions: If shipments/recipes use different UoMs, apply `unit_conversions` consistently before updating quantity columns.
- Serial vs lot: Some items may use both; ensure business rules are consistent (e.g., a serialized item can be associated with a lot).
- Reservations expiry: expirations should be processed by background jobs to release held stock.

Auditing and compliance
-----------------------
- `inventory_transactions` is the full audit trail. Include `created_by` and external `reference` fields to tie records to POs, SOs, or work orders.
- Keep transactions append-only: prefer insert-only patterns and store corrections as new adjustment rows.

Costing and inventory valuation (next steps)
-------------------------------------------
- The schema stores `unit_cost` on `inventory` and `inventory_transactions` to enable average or layer-based costing.
- For FIFO/LIFO costing, add an `inventory_cost_layers` table to record receipts in cost layers and consume them on outbound moves.

Operations and automation suggestions
------------------------------------
- Implement PL/pgSQL functions for atomic operations (reserve/release/receive/transfer/assemble). This reduces duplication and race conditions.
- Consider triggers that validate required fields (e.g., `serials` are created when `items.track_serial = TRUE`).
- Partition `inventory_transactions`, `serials`, and `lots` by time or item for very large datasets.

Sample SQL snippets
-------------------
-- Upsert inventory snapshot (non-lot example)
-- (example only — adapt to your schema naming/constraint conventions)

-- Receive 100 units (item_id = 123) into location_id = 1
-- BEGIN;
-- INSERT INTO inventory (item_id, location_id, lot_id, quantity, updated_at)
-- VALUES (123, 1, NULL, 100, now())
-- ON CONFLICT (item_id, location_id, lot_id)
-- DO UPDATE SET quantity = inventory.quantity + EXCLUDED.quantity, updated_at = now();
-- INSERT INTO inventory_transactions (item_id, location_id, change_qty, txn_type, reference, unit_cost)
-- VALUES (123, 1, 100, 'purchase', 'PO-2026-001', 12.50);
-- COMMIT;

Next steps and recommendations
------------------------------
- Add stored procedures for common atomic flows (reserve_stock, receive_purchase, assemble_kit, transfer_stock).
- Add trigger-based constraints or application checks to ensure lot/serial rules are enforced by item configuration.
- Add example data and test scripts if you want runnable sample SQL to validate flows.

Contact / edits
----------------
If you'd like this converted into a SQL migration file, a sample data script, or PL/pgSQL helper functions, tell me which you'd prefer and I'll add them.

Grocery-specific adjustments
----------------------------
This section extends the core schema and usage notes to handle grocery/food retail specifics: perishability, catch weight (sold by weight), PLU codes, packaging hierarchies, supplier lots, FEFO picking, recalls, and quality checks.

Design goals for groceries
- Support perishable goods with shelf-life, expiry types (best-before vs use-by), and FEFO/expiry-based picking.
- Support variable-weight (catch-weight) items sold by scale (e.g., deli, produce).
- Track PLU codes and GS1/Barcodes for retail scanning and POS integration.
- Support packaging hierarchy (each, inner pack, carton) and unit conversions for retail vs supply chain units.
- Support supplier-lot metadata for recalls and traceability.
- Support quality inspections, markdowns/auto-disposals for expired/spoiled stock.

New or extended tables (recommendations)
- suppliers
  - Purpose: supplier master.
  - Useful columns: id, name, code, contact_info, country, created_at

- item_supplier_lots
  - Purpose: link supplier lot metadata to a `lots` row for traceability.
  - Columns: id, lot_id (FK -> lots), supplier_id (FK -> suppliers), supplier_lot_number, received_date, vendor_certificates
  - Notes: useful for recalls and supplier QA.

- plucodes (or product_labels)
  - Purpose: store PLU codes and retail label info for items sold by PLU or weighed at POS.
  - Columns: id, item_id, plu_code (numeric/string), description, recommended_price, packaging_uom

- packaging (pack_hierarchy)
  - Purpose: model packaging tiers: sold_unit (ea), inner_pack, case/carton
  - Columns: id, item_id, pack_uom_id, quantity_per_pack, barcode, gtin
  - Notes: use this to convert between supply chain UoMs and retail UoMs.

- catch_weight_profiles
  - Purpose: for items sold by weight that have variable per-unit weight.
  - Columns: id, item_id, avg_weight, min_weight, max_weight, label_description, tolerance_pct
  - Notes: used in POS and during receiving to record actual weight per serialized label.

- inventory_quality_checks
  - Purpose: record inspections and QC results for lot or location.
  - Columns: id, lot_id, item_id, location_id, check_type, result, checked_by, notes, checked_at

- inventory_disposals
  - Purpose: record spoilage/disposal events (reduces inventory, ties to adjustments and cost write-offs).
  - Columns: id, item_id, location_id, lot_id, quantity, reason, disposed_at, created_by

Small DDL snippets (example)

-- suppliers table
-- CREATE TABLE suppliers (
--   id SERIAL PRIMARY KEY,
--   name TEXT NOT NULL,
--   code VARCHAR(100),
--   contact_info JSONB,
--   country VARCHAR(100),
--   created_at TIMESTAMPTZ DEFAULT now()
-- );

-- item_supplier_lots (link supplier lot metadata to lots)
-- CREATE TABLE item_supplier_lots (
--   id BIGSERIAL PRIMARY KEY,
--   lot_id BIGINT NOT NULL REFERENCES lots(id) ON DELETE CASCADE,
--   supplier_id INT NOT NULL REFERENCES suppliers(id),
--   supplier_lot_number VARCHAR(255),
--   received_date TIMESTAMPTZ,
--   documents JSONB
-- );

-- plucodes
-- CREATE TABLE plucodes (
--   id BIGSERIAL PRIMARY KEY,
--   item_id INT NOT NULL REFERENCES items(id),
--   plu_code VARCHAR(50) NOT NULL,
--   description TEXT,
--   recommended_price NUMERIC(18,6)
-- );

Operational behaviors and rules for groceries
- FEFO picking: pick the earliest-expiring (expiry_date) lot first. If expiry_date is NULL, prefer earliest receipt date.
- Best-before vs Use-by: best-before can still be sold after date (may be discounted); use-by must not be sold after date.
- Recall handling: query and mark all inventory rows referencing a supplier lot (via item_supplier_lots -> lots) and quarantine them.
- Auto-disposal: nightly job that finds lots past use-by and creates `inventory_disposals` + `inventory_transactions` adjustments.
- Weight-based selling: when receiving variable-weight items, record actual weight per label/serial; POS should pull the weight to calculate price.
- Markdown and dynamic pricing: store recommended/reduced price per lot or per location to support promotions on near-expiry stock.

FEFO selection example (query)
-- Find available lots for item 123 ordered by earliest expiry then earliest received
-- SELECT l.id, l.lot_number, l.quantity - l.quantity_reserved AS available_qty, l.expiry_date, isl.received_date
-- FROM lots l
-- LEFT JOIN item_supplier_lots isl ON isl.lot_id = l.id
-- WHERE l.item_id = 123 AND (l.quantity - l.quantity_reserved) > 0
-- ORDER BY (CASE WHEN l.expiry_date IS NULL THEN '9999-12-31'::date ELSE l.expiry_date END) ASC, isl.received_date ASC;

Recall example (mark affected inventory)
-- UPDATE inventory
-- SET quantity = 0 -- or move to quarantine location
-- FROM lots l
-- JOIN item_supplier_lots isl ON isl.lot_id = l.id
-- WHERE inventory.lot_id = l.id AND isl.supplier_lot_number = 'SUPPLIER1234';

Quality check sample
-- INSERT INTO inventory_quality_checks (lot_id, item_id, location_id, check_type, result, checked_by, notes)
-- VALUES (789, 456, 2, 'visual', 'fail', 'qa_user', 'Mold observed on packaging');

Indexes and performance
- Index lots on expiry_date and item_id for fast FEFO picks.
- Index item_supplier_lots on supplier_lot_number and lot_id for recalls.
- Consider partial indexes for near-expiry lots (expiry_date BETWEEN now() and now() + interval '7 days').

Integration and hardware considerations
- Scales/Label printers: support printing labels with weight, PLU, sell-by date, and barcode/GTIN. Store label templates or JSON label payloads.
- POS integration: PLU table and catch_weight profiles are required for PLU-based tendering.
- GS1 / EDI: record GTINs and supplier documents in item and item_supplier_lots for EDI workflows.

Sample operational flows to implement as stored procedures
- receive_grocery_lot(item_id, supplier_id, supplier_lot_number, lot_number, qty, expiry_date, received_weight_json)
- pick_fefo(item_id, qty_needed, location_id) -> returns lot allocations and reduces inventory atomically
- auto_dispose_expired() -> finds expired use-by lots and creates disposals + transactions
- recall_by_supplier_lot(supplier_lot_number, quarantine_location_id) -> moves or zeros affected stock and logs events

Next steps specific to groceries
- Implement FEFO pick stored procedure and scheduled auto-disposal job.
- Add UI flags and alerts for near-expiry stock and markdown workflows.
- Add test data for perishables and run integration tests with simulated POS/scale labels.
