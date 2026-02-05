SINGLE-UNIT ITEM — Documentation

Purpose
-------
This document explains the "single-unit" inventory model (items tracked per-each, not by lot or serial), the database tables involved in the schema, and common SQL operations. It's written for the MySQL schema in `inventory_schema_mysql.sql` but the concepts apply to other RDBMS.

When to use single-unit items
----------------------------
- Items that are identical and counted by piece (each), e.g., canned goods, packaged snacks, household items.
- No per-unit serial tracking is needed (track_serial = 0).
- No lot/batch tracking is needed (track_lot = 0).
- Often use unit-of-measure 'ea' (each) or equivalent packing UoM.

Tables involved
---------------
Primary tables and how they are used for single-unit items:

- `items`
  - Purpose: product/catalog master. For single-unit items `track_serial` and `track_lot` are false. Important columns:
    - `id`, `sku`, `name`, `item_type_id`, `default_unit_id`, `catch_weight` (should be 0 for single-unit), `reorder_point`.

- `units`
  - Purpose: units of measure. Single-unit items typically reference a UoM such as 'ea'.

- `inventory`
  - Purpose: aggregated on-hand snapshot per `(item_id, location_id, lot_id)` — for single-unit items `lot_id` will be NULL. Important columns:
    - `quantity`, `quantity_reserved`, `unit_cost`, `updated_at`.
  - Primary key: `(item_id, location_id, lot_id)` (lot_id = NULL for non-lot tracked items in MySQL — note: MySQL treats NULLs in composite PK differently; the schema uses `lot_id` nullable as part of the PK by design.

- `inventory_transactions`
  - Purpose: append-only audit trail for every inventory movement. For single-unit items use `change_qty` to record +/− counts with `txn_type` such as 'purchase', 'sale', 'adjustment', 'transfer'.

- `inventory_reservations`
  - Purpose: hold reservations for sales or allocations. When reserving, increment `inventory.quantity_reserved` accordingly.

- `item_suppliers`, `plucodes`, `packagings` (optional)
  - Purpose: supplier metadata, POS PLU codes and packaging conversions that affect how single-unit items are sold or received.

Important indexes and constraints
--------------------------------
- `items.sku` should be unique and indexed for fast lookup.
- `inventory` has index on `(item_id, location_id)` to do quick balance lookups.
- `plucodes.code` indexed for POS lookups.

Examples — MySQL SQL snippets
----------------------------
Note: Always run these inside a transaction when concurrent operations are possible. Use `SELECT ... FOR UPDATE` to lock rows you will change.

1) Insert a single-unit item (catalog record)

```sql
INSERT INTO items (sku, name, item_type_id, default_unit_id, track_serial, track_lot, catch_weight)
VALUES ('SKU-1001', 'Acme Canned Beans 400g', 1, 1, 0, 0, 0);
```

2) Receive 100 pieces into location 1 (non-lot tracked)

```sql
START TRANSACTION;
-- Upsert inventory row (lot_id = NULL)
INSERT INTO inventory (item_id, location_id, lot_id, quantity, updated_at)
VALUES (123, 1, NULL, 100, NOW())
ON DUPLICATE KEY UPDATE
  quantity = quantity + VALUES(quantity),
  updated_at = NOW();

-- Add audit record
INSERT INTO inventory_transactions (item_id, location_id, change_qty, txn_type, reference, unit_cost, created_at)
VALUES (123, 1, 100, 'purchase', 'PO-2026-001', 2.50, NOW());
COMMIT;
```

3) Reserve 5 units for a sales order (atomic)

```sql
START TRANSACTION;
-- Lock inventory row
SELECT quantity, quantity_reserved
FROM inventory
WHERE item_id = 123 AND location_id = 1 AND lot_id IS NULL
FOR UPDATE;

-- Check available
-- (application logic) ensure (quantity - quantity_reserved) >= 5

-- Insert reservation
INSERT INTO inventory_reservations (item_id, location_id, lot_id, quantity, reference, expires_at, created_at)
VALUES (123, 1, NULL, 5, 'SO-2026-001', DATE_ADD(NOW(), INTERVAL 2 HOUR), NOW());

-- Update snapshot reserved
UPDATE inventory
SET quantity_reserved = quantity_reserved + 5, updated_at = NOW()
WHERE item_id = 123 AND location_id = 1 AND lot_id IS NULL;
COMMIT;
```

4) Sell/ship 5 units (finalize reservation and decrement on-hand)

```sql
START TRANSACTION;
-- Reduce inventory and reserved together
UPDATE inventory
SET quantity = quantity - 5,
    quantity_reserved = quantity_reserved - 5,
    updated_at = NOW()
WHERE item_id = 123 AND location_id = 1 AND lot_id IS NULL
-- Optionally check rows_affected and ensure quantity >= 0
;

-- Audit record
INSERT INTO inventory_transactions (item_id, location_id, change_qty, txn_type, reference, created_at)
VALUES (123, 1, -5, 'sale', 'SO-2026-001', NOW());

-- Remove reservation (or mark fulfilled)
DELETE FROM inventory_reservations
WHERE item_id = 123 AND reference = 'SO-2026-001';
COMMIT;
```

5) Transfer 10 units from location 1 to location 2

```sql
START TRANSACTION;
-- Decrement from source
UPDATE inventory
SET quantity = quantity - 10, updated_at = NOW()
WHERE item_id = 123 AND location_id = 1 AND lot_id IS NULL;

-- Increment destination (upsert)
INSERT INTO inventory (item_id, location_id, lot_id, quantity, updated_at)
VALUES (123, 2, NULL, 10, NOW())
ON DUPLICATE KEY UPDATE quantity = quantity + VALUES(quantity), updated_at = NOW();

-- Two audit records
INSERT INTO inventory_transactions (item_id, location_id, change_qty, txn_type, reference, created_at)
VALUES (123, 1, -10, 'transfer_out', 'TX-2026-100', NOW());

INSERT INTO inventory_transactions (item_id, location_id, change_qty, txn_type, reference, created_at)
VALUES (123, 2, +10, 'transfer_in', 'TX-2026-100', NOW());
COMMIT;
```

Common queries
--------------
- Current on-hand for item 123 across all locations

```sql
SELECT SUM(quantity) AS onhand FROM inventory WHERE item_id = 123;
```

- Available quantity at a location (onhand - reserved)

```sql
SELECT (quantity - quantity_reserved) AS available FROM inventory WHERE item_id = 123 AND location_id = 1;
```

Edge cases and validation rules
-------------------------------
- Prevent negative stock: enforce in application or via triggers. Use SELECT ... FOR UPDATE + checks to avoid races.
- Backorders: decide if negative `quantity` is permitted; prefer explicit `backorder` workflows instead.
- Concurrency: use transactions and locking for high-concurrency pick/sell flows.
- Unit conversions: if shipments arrive in different UoM, convert to the item's `default_unit_id` before updating `inventory`.

Real-world examples & use cases
------------------------------
Single-unit items (counted "each") are common across many industries; below are concrete examples and why the single-unit model fits each case.

- Grocery & supermarket packaged goods (canned food, boxed cereals, bottled beverages)
  - Why: high-volume SKUs tracked by piece with no per-unit identity; POS scans an SKU/PLU and decrements aggregated inventory.

- Convenience stores / retail (snacks, cigarettes, soft drinks)
  - Why: fast-moving, low-cost items counted by each and frequently sold at POS with PLU/barcode lookups.

- Household consumables (cleaning supplies, toiletries, light bulbs)
  - Why: standard packaged SKUs, replenished by case but sold by piece.

- Clothing & soft goods (basic apparel, socks, hats) when not serialized
  - Why: tracked by SKU and size/color level; individual units interchangeable no serial required.

- Office supplies and non-serialized hardware (pens, staples, screws, fittings)
  - Why: inexpensive, fungible items counted by each and stored in simple bins.

- Fast-moving spare parts (filters, belts, standard bearings)
  - Why: many identical parts; easier to manage as counts rather than serials or lots.

- Packaged consumer electronics accessories (chargers, cables, cases) when no per-unit tracking
  - Why: identical units, warranty handled by SKU-level policies rather than serial-level records.

Common single-unit workflows (practical examples)
- Retail sale at POS: cashier scans PLU/barcode, system decrements `inventory` (quantity) and inserts a `inventory_transactions` sale record; if item was reserved, remove reservation.
- Receive by case, sell by each: receiving updates `inventory` by the case (convert using `packagings.qty_per_pack`) and POS sells by each after conversion.
- Promotional markdowns: apply a temporary price; adjust reporting and optionally mark down inventory by creating an `inventory_transactions` adjustment if items are removed from sale.
- Returns (simple): customer returns an item; increase `inventory.quantity` and insert an `inventory_transactions` adjustment (txn_type='return').
- Transfer between stores: atomically decrement source and increment destination `inventory` rows with corresponding `inventory_transactions` rows.
- Physical count / cycle count: staff count pieces in a bin and run a count adjustment transaction to reconcile `inventory`.

Practical tips for single-unit systems
- Use PLU/barcode tables (`plucodes`) for fast POS lookups and consistent scanning.
- Record receiving UoM and convert to `default_unit_id` consistently using `unit_conversions` or `packagings`.
- Keep reservations short-lived to avoid locking too much stock; use expiration timestamps and background jobs to release expired reservations.
- For promotions and markdowns prefer pricing flags rather than removing stock; only create inventory disposal transactions when physically removing products.
- Add regular cycle-count processes for high-variance SKUs to detect shrinkage early.

Suggested stored procedures / helpers
------------------------------------
- `sp_receive_single_item(item_id, location_id, qty, unit_cost, reference)` — atomic receive with inventory update and transaction insert.
- `sp_reserve_item(item_id, location_id, qty, reference, expires_at)` — create reservation and update `quantity_reserved` if available.
- `sp_ship_reserved_item(reference)` — finalize reservations tied to a reference, decrement on-hand and insert transaction rows.

Next steps
----------
- I can implement the stored procedures listed above in MySQL for you.
- I can add triggers to prevent negative `inventory.quantity` or to enforce that `track_serial=1` items must have `serials` created on receipt.
- I can produce a small sample data script that inserts a few single-unit items and runs receive/reserve/sell flows.

File created
------------
`/Users/raymonddeleon/development/invy/SINGLE_UNIT_ITEM.md`

If you'd like the stored procedures or sample data next, tell me which one to generate and I'll add them now.
