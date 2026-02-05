LOT / BATCH (BULK) ITEMS — Documentation

Purpose
-------
This document explains the lot/batch (bulk) inventory model and how to represent and operate on lot-tracked items in the MySQL schema (`inventory_schema_mysql.sql`). It lists the involved tables, important columns, recommended indexes, example SQL flows (MySQL 8+), edge cases, and suggested stored procedures for safe, atomic operations.

When to use lot / batch tracking
--------------------------------
- Perishable goods (food, pharmaceuticals) where expiry and traceability are important.
- Bulk materials (chemicals, raw ingredients) that are received and consumed in lots.
- Products requiring batch traceability for quality control or regulatory compliance.
- When you need to recall or quarantine specific supplier lots instead of whole SKUs.

Real-world examples & use cases
------------------------------
Below are concrete, real-world examples of products and industries that commonly use lot/batch tracking, with short notes on why lot-level data matters for each, example SKU/lot naming conventions, and small sample workflows.

- Food & Beverage
  - Dairy (milk, cheese, yogurt)
    - Why: strict expiry dates, cold-chain temperature logging, fast recalls if contamination occurs.
    - Example SKU: MILK-2L-PF; lot_number: MILK-20260101-B
    - Key fields to capture: expiry_date, received_temperature, storage_zone, supplier_lot.
  - Meat & seafood
    - Why: perishable, regulated use-by dates and supplier traceability for source and processing plant.
    - Example SKU: CHK-BREAST-1KG; lot_number: PLANT12-20260105-0001
  - Bakery & prepared foods
    - Why: production runs and oven batches determine shelf-life and product consistency; FEFO reduces waste.
    - Example SKU: BREAD-SANDWICH; lot_number: OVEN3-20260128-TR1
  - Bottled beverages & brewing
    - Why: production lot affects flavor profile and best-before; targeted recall ability (e.g., a single bottling line issue).
    - Example SKU: ALE-330ML; lot_number: BRW-202601-L4

- Pharmaceuticals & Nutraceuticals
  - Why: legal/regulatory requirement for batch traceability, stability studies, and strict recall processes.
  - Example SKU: AMOX-500MG; lot_number: MFG-202601-A1
  - Extra metadata: regulatory_document_refs, certificate_of_analysis (COA) links, cold-chain audit trail.

- Cosmetics & Personal Care
  - Why: ingredient batch changes (pigments, fragrances) can cause localized quality issues; recall at lot level.
  - Example SKU: LIPSTICK-RED-01; lot_number: FRAG-202601-070

- Agriculture & Seed
  - Why: germination testing, seed variety purity, and regulatory reporting require batch records.
  - Example SKU: CORN-HYB-XL; lot_number: SEED-2025-090

- Chemicals & Industrial Materials
  - Why: factor-in batch-to-batch variation (reactivity, viscosity), safety data sheet (SDS) linkage to lots.
  - Example SKU: EPOXY-RESIN-20L; lot_number: CHEM-PLT5-202601

- Manufacturing & Food Ingredients
  - Why: trace raw-material lots into finished goods to identify allergen/contaminant sources.
  - Example SKU: SPICE-BLEND-25KG; lot_number: MIX-20260115-01

- Medical Supplies & Devices (batch-level)
  - Why: sterilization batch records, expiry and recall grouping for disposables.
  - Example SKU: SYRINGE-5ML; lot_number: STER-202601-01

- Consumer Packaged Goods (CPG)
  - Why: production runs and distribution center tracking for best-before and promotions management.
  - Example SKU: KETCHUP-500ML; lot_number: FACT2-20260103-100

- Brewing / Roasting / Specialty Foods
  - Why: flavor profiling, targeted promotions by roast or ferment lot, traceability for recalls.
  - Example SKU: COFFEE-BEAN-250G; lot_number: ROAST-20260120-DARK

Trace-forward and trace-back SQL examples
----------------------------------------
- Trace-forward: find where a given lot was shipped (all outbound transactions for a lot)

-- Replace @lot_id with the lot's id
SELECT it.id AS txn_id, it.txn_type, it.reference, it.location_id, it.change_qty, it.created_at
FROM inventory_transactions it
WHERE it.lot_id = @lot_id
ORDER BY it.created_at;

- Trace-back: find which source lots fed a finished good (requires production/assembly transactions that reference component lot_ids)

-- Example assumes you record assembly transactions that include component lot references in `inventory_transactions` or a separate `production_components` table
SELECT pt.component_lot_id, pt.component_item_id, pt.qty_used, pt.production_lot_id
FROM production_components pt
WHERE pt.production_lot_id = @finished_lot_id;

Practical notes and conventions
--------------------------------
- Lot numbering: choose a predictable convention (e.g., {MFG|PLANT}-{YYYYMMDD}-{BATCH}) to ease manual searches and barcode printing.
- Supplier lot mapping: store supplier-provided lot numbers in `item_supplier_lots` with `item_supplier_id` linking to your `item_suppliers` table for cross-references.
- Capture QC and temperature logs: use `inventory_quality_checks` for discrete QC events and store continuous temperature/humidity logs in a time-series table referenced by `lot_id` for cold-chain validation.
- Labeling & barcodes: print lot number, expiry date, and supplier lot on case/box labels to speed receiving and FEFO picks.
- Notifications & near-expiry workflows: create alerts and markdown rules when lots approach expiry_date (e.g., 7 days before) to drive promotions and reduce waste.

Common lot-level workflows (practical examples)
- FEFO picking: warehouses pick earliest-expiring lots first to reduce waste and comply with food-safety practices.
- Supplier recall: identify and quarantine all inventory linked to a supplier lot number, then notify affected locations and remove stock from sale.
- QC sampling: record inspection results (temperature, microbial tests) against a lot and optionally quarantine or dispose of failing lots.
- Partial consumption & co-mingling: when lots are blended or partially used, record consumption and update remaining lot quantities accurately for traceability.
- Trace-forward / trace-back investigations: follow a lot from receipt → production → shipment to answer "where did this batch go?" or "which raw lots fed this finished lot?".

Tables involved and relationships
--------------------------------
- `items`
  - Purpose: product catalog. For lot-tracked items set `track_lot = 1` and `perishable = 1` (if applicable).
  - Important columns: `id`, `sku`, `name`, `track_lot`, `perishable`, `shelf_life_days`, `default_unit_id`.

- `lots`
  - Purpose: primary lot-level inventory record.
  - Important columns: `id`, `item_id`, `lot_number`, `quantity`, `quantity_reserved`, `manufacture_date`, `expiry_date`, `location_id`, `created_at`.
  - Notes: `UNIQUE(item_id, lot_number)` to enforce a single lot record per SKU/lot combo.

- `item_supplier_lots`
  - Purpose: link supplier-provided lot identifiers and metadata to `lots` for traceability and recalls.
  - Important columns: `id`, `item_supplier_id`, `supplier_lot`, `received_at`, `documents` (JSON).

- `inventory`
  - Purpose: aggregated snapshot per (item, location, lot). Use `lot_id` to reference `lots.id` for lot-tracked items.
  - Important columns: `item_id`, `location_id`, `lot_id`, `quantity`, `quantity_reserved`, `unit_cost`, `updated_at`.

- `inventory_transactions`
  - Purpose: immutable audit log of movements. For lots include `lot_id` and optionally `supplier_lot_id`.
  - Important columns: `id`, `item_id`, `location_id`, `lot_id`, `change_qty`, `txn_type`, `reference`, `unit_cost`, `created_at`.

- `inventory_reservations`
  - Purpose: hold reservations tied to orders; for lots store `lot_id` if reserving specific batches.

- `inventory_quality_checks`
  - Purpose: record QC checks (temperature checks, sampling results) tied to `lot_id`.

- `inventory_disposals`
  - Purpose: record scraps/waste/disposals taken from specific lots.

- `inventory_recalls`
  - Purpose: track recall events for specific `item_id` / `lot_id` / `serial_id`.

- `inventory_cost_layers`
  - Purpose: store costing layers for receipts by lot (useful for FIFO/LIFO consumption logic).

How lot data is modeled and used
-------------------------------
- A lot (batch) is created on receipt (or production) with a `lot_number` and initial `quantity` at a location.
- For perishable goods, `expiry_date` and `manufacture_date` are recorded on the lot for FEFO picking and auto-disposal.
- `inventory` rows reference `lot_id` (not only item) so you can see on-hand per lot per location; this supports FEFO, recalls, and quarantines.
- `inventory_transactions` always record `lot_id` for inbound/outbound actions to keep a traceable audit.

Recommended indexes
-------------------
- `lots(item_id, expiry_date)` — FEFO picks
- `lots(item_id, lot_number)` — look up lots by supplier lot number
- `inventory(item_id, location_id, lot_id)` — fast snapshot reads
- `item_supplier_lots(supplier_lot)` — recall queries
- `inventory_transactions(item_id, created_at)` — historical queries and rollups

Example SQL flows (MySQL 8+) — templates
----------------------------------------
Note: run these inside transactions and use `SELECT ... FOR UPDATE` to lock the rows you will modify.

1) Receive a lot (create or update lot, update inventory and audit)

START TRANSACTION;

-- Upsert / create the lot record
INSERT INTO lots (item_id, lot_number, quantity, manufacture_date, expiry_date, location_id, created_at)
VALUES (456, 'BATCH-2026-01-001', 500, '2026-01-01', '2026-06-30', 1, NOW())
ON DUPLICATE KEY UPDATE
  quantity = lots.quantity + VALUES(quantity),
  quantity_reserved = lots.quantity_reserved + 0,
  expiry_date = COALESCE(VALUES(expiry_date), lots.expiry_date);

-- Get lot_id (MySQL: LAST_INSERT_ID or select)
SELECT id INTO @lot_id FROM lots WHERE item_id = 456 AND lot_number = 'BATCH-2026-01-001' LIMIT 1;

-- Upsert inventory snapshot referencing the lot
INSERT INTO inventory (item_id, location_id, lot_id, quantity, updated_at)
VALUES (456, 1, @lot_id, 500, NOW())
ON DUPLICATE KEY UPDATE
  quantity = inventory.quantity + VALUES(quantity),
  updated_at = NOW();

-- Insert audit record
INSERT INTO inventory_transactions (item_id, location_id, lot_id, change_qty, txn_type, reference, unit_cost, created_at)
VALUES (456, 1, @lot_id, 500, 'purchase', 'PO-2026-100', 1.25, NOW());

-- Optionally link supplier lot metadata
INSERT INTO item_supplier_lots (item_supplier_id, supplier_lot, received_at)
VALUES (789, 'SUPPLIER-LOT-999', NOW());

COMMIT;

2) FEFO pick: allocate quantity from earliest-expiry lots

START TRANSACTION;
-- Find lots ordered by expiry (skip zero available)
SELECT id, (quantity - quantity_reserved) AS available_qty, expiry_date
FROM lots
WHERE item_id = 456 AND (quantity - quantity_reserved) > 0
ORDER BY expiry_date ASC NULLS LAST
FOR UPDATE;

-- Application logic: iterate through returned rows, allocate required qty (e.g., need_qty = 120)
-- For each lot with available_qty >= needed, deduct that amount; if not, deduct available_qty and continue to next lot.

-- Example update for a single lot allocation (deduct 100)
UPDATE lots SET quantity = quantity - 100 WHERE id = @lot_id;

-- Update inventory snapshot for the lot/location
UPDATE inventory SET quantity = quantity - 100, updated_at = NOW()
WHERE item_id = 456 AND lot_id = @lot_id AND location_id = 1;

-- Insert audit
INSERT INTO inventory_transactions (item_id, location_id, lot_id, change_qty, txn_type, reference, created_at)
VALUES (456, 1, @lot_id, -100, 'sale', 'SO-2026-555', NOW());

COMMIT;

3) Transfer a lot (move a lot between locations)

START TRANSACTION;
-- Lock lot row
SELECT id, quantity FROM lots WHERE id = @lot_id FOR UPDATE;

-- Decrement source inventory row
UPDATE inventory SET quantity = quantity - 200, updated_at = NOW()
WHERE item_id = 456 AND location_id = 1 AND lot_id = @lot_id;

-- Increment destination inventory row (upsert)
INSERT INTO inventory (item_id, location_id, lot_id, quantity, updated_at)
VALUES (456, 2, @lot_id, 200, NOW())
ON DUPLICATE KEY UPDATE quantity = inventory.quantity + VALUES(quantity), updated_at = NOW();

-- Optionally update lots.location_id if you want to track a primary location on the lot
UPDATE lots SET location_id = 2 WHERE id = @lot_id;

-- Audit
INSERT INTO inventory_transactions (item_id, location_id, lot_id, change_qty, txn_type, reference, created_at)
VALUES (456, 1, @lot_id, -200, 'transfer_out', 'TX-2026-200', NOW()),
       (456, 2, @lot_id, 200, 'transfer_in', 'TX-2026-200', NOW());

COMMIT;

4) Auto-dispose expired lots (nightly job)

-- Pseudocode: run nightly to mark/use/dispose expired lots with expiry_date < NOW()
START TRANSACTION;
SELECT id, item_id, location_id, (quantity - quantity_reserved) AS available
FROM lots
WHERE expiry_date IS NOT NULL AND expiry_date < CURDATE() AND (quantity - quantity_reserved) > 0
FOR UPDATE;

-- For each returned lot, insert disposal record and adjust inventory and lots
INSERT INTO inventory_disposals (item_id, lot_id, location_id, quantity, reason, disposed_by, created_at)
VALUES (@item_id, @lot_id, @location_id, @available, 'expired', 'system', NOW());

UPDATE lots SET quantity = quantity - @available WHERE id = @lot_id;
UPDATE inventory SET quantity = quantity - @available WHERE lot_id = @lot_id AND item_id = @item_id AND location_id = @location_id;
INSERT INTO inventory_transactions (item_id, location_id, lot_id, change_qty, txn_type, reference, created_at)
VALUES (@item_id, @location_id, @lot_id, -@available, 'dispose_expired', 'AUTO', NOW());

COMMIT;

5) Recall handling: quarantine affected lots by supplier lot number

START TRANSACTION;
-- Find matching supplier lot -> get linked lots
SELECT l.id FROM lots l
JOIN item_supplier_lots isl ON isl.item_supplier_id = ? AND isl.supplier_lot = 'SUPPLIER1234'
WHERE l.id = isl.item_supplier_lot_id OR l.item_id = (SELECT item_id FROM item_suppliers WHERE id = isl.item_supplier_id)
FOR UPDATE;

-- Move inventory to quarantine location or zero-out
UPDATE inventory inv
SET inv.quantity = 0
WHERE inv.lot_id IN (SELECT l.id FROM lots l JOIN item_supplier_lots isl ON isl.item_supplier_id = ? AND isl.supplier_lot = 'SUPPLIER1234')
AND inv.item_id = ?;

-- Insert recall audit and update inventory_recalls
INSERT INTO inventory_recalls (item_id, lot_id, recall_reason, recall_date, status)
VALUES (?, @lot_id, 'Supplier recall: contamination', NOW(), 'open');

COMMIT;

Important operational and design notes
-------------------------------------
- FEFO (First-Expired, First-Out): pick by expiry_date, then by received date when expiry is equal or null. Always prefer lots with earliest expiry_date for consumption.
- Reservations: store `lot_id` on the reservation row when a customer requires a specific batch (e.g., certified product). Otherwise reserve across lots with application-level allocation rules.
- Costing: if you need FIFO/LIFO costing, maintain `inventory_cost_layers` per lot receipt and consume cost from layers when lots are consumed.
- Quarantine: when quality checks fail, move lot to a quarantine location (separate `locations` row) instead of deleting data. Record QC reasons in `inventory_quality_checks` and `inventory_disposals`.
- Partial consumption: lots are frequently partially consumed; keep `lots.quantity` and `inventory.quantity` in sync with `inventory_transactions`.
- Unit conversions: incoming shipments may specify UoM different from `items.default_unit_id`. Convert using `unit_conversions` or `packagings.qty_per_pack` before updating `lots.quantity`.

Edge cases and validation
-------------------------
- Duplicate lot numbers from different suppliers: use `item_id` in the unique constraint to scope lot numbers per SKU, and link supplier lot metadata in `item_supplier_lots`.
- Expiry without quantity: some lots may have expiry_date but zero quantity — skip them in FEFO picks using `(quantity - quantity_reserved) > 0`.
- Concurrency: always lock lot/inventory rows you modify with `SELECT ... FOR UPDATE`.
- Negative quantities: decide whether to allow temporary negatives for backorders; prefer explicit backorder flags instead.

Suggested stored procedures
--------------------------
- `sp_receive_lot(item_id, lot_number, quantity, expiry_date, location_id, supplier_lot, reference)` — create/update lot, update inventory and cost layers, insert transactions and item_supplier_lots link.
- `sp_pick_fefo(item_id, qty, location_id)` — allocate required quantity across FEFO-ordered lots and return an allocation set of (lot_id, qty_taken) and create necessary transactions.
- `sp_dispose_expired()` — nightly routine to find expired lots and create disposals + transactions.
- `sp_recall_by_supplier_lot(supplier_id, supplier_lot, quarantine_location_id)` — find affected lots and move/zero inventory and record recall entries.

Testing and reconciliation
-------------------------
- Rebuild inventory snapshot from `inventory_transactions` regularly to verify `inventory`/`lots` consistency.
- Create unit tests for `sp_pick_fefo` covering allocations across multiple lots, partial consumption, and reserved quantities.
- Simulate high-concurrency receives and picks to validate locking and prevent double allocation.

Next steps
----------
I can implement the suggested stored procedures (`sp_receive_lot`, `sp_pick_fefo`, `sp_dispose_expired`, `sp_recall_by_supplier_lot`) in MySQL and provide a small test script that runs through receive -> pick -> ship -> dispose flows. Tell me which stored procedure(s) to implement first, or if you'd like the full set.
