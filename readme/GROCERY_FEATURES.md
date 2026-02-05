GROCERY-SPECIFIC FEATURES — PLU, Catch-weight, Perishables (FEFO), Recalls, Disposals

Date: 2026-01-28

Purpose
-------
This document describes grocery-specific inventory features and how they map to the MySQL schema in `inventory_schema_mysql.sql`. It covers:
- PLU / POS barcodes
- Catch-weight (variable weight items sold by weight)
- Perishables & FEFO picking
- Recalls and supplier-lot traceability
- Disposals / spoilage handling

Checklist (what I'll include)
- [x] Overview of each feature and why it matters for grocery
- [x] Tables involved and the key columns to use
- [x] Real-world examples and SKU/PLU conventions
- [x] Common SQL flows (receive, PLU sale, catch-weight receipt, FEFO pick, recall quarantine, auto-dispose)
- [x] Suggested stored procedures and operational best-practices
- [x] Index and hardware integration notes

1. PLU / POS barcodes
---------------------
What
- PLU (price look-up) codes are numeric or short alphanumeric codes used at POS for fresh/loose items (produce), and barcodes/GTINs for packaged goods.
- POS needs a fast lookup (PLU -> item, price, catch-weight flag, label template).

Why it matters
- Fast checkout, price accuracy, label printing, scale integration.

Tables & fields
- `plucodes` (item_id, code, type) — primary lookup table for POS.
- `items` (sku, name, default_unit_id, catch_weight) — metadata and flags.
- `packagings` — case/case-to-each conversions if needed for receiving vs selling.
- `inventory` / `inventory_transactions` — to decrement stock and record sales.

Real-world examples
- PLU 4011 -> "Banana, Cavendish" (catch-weight)
- Barcoded SKU 012345678905 -> packaged cereal (scan barcode at POS)

Common SQL flow (POS sale by PLU)
- Lookup item by PLU code, determine if catch_weight is true. If catch_weight, POS supplies weight; else qty = 1.
- Decrement `inventory` (location-specific) and insert `inventory_transactions` with txn_type='sale' and reference to POS receipt.

2. Catch-weight (variable-weight items)
--------------------------------------
What
- Items sold by weight (kg, lb) where the per-unit weight varies (produce, deli, meat, cheese).
- Receiving often records gross weights / net weights on labels; POS uses label weight to calculate price.

Why it matters
- Accurate pricing, label printing, and inventory measured in weight units rather than piece counts.

Tables & fields
- `items.catch_weight` (flag)
- `units` and `unit_conversions` (ensure weight UoM handled)
- `plucodes` (for PLU-coded produced items)
- `serials` or `labelled_weights` (optional) — when you need to print/record a unique label per weighed package; could reuse `serials` to store label id + weight metadata.
- `inventory` stores `quantity` as a DECIMAL weight (e.g., kg)
- `inventory_transactions` store change_qty in weight units

Real-world examples
- Deli ham sold in 0.437 kg portions (POS records weight per sale)
- Bulk rice sold by weight: receive 1000 kg, sell 1.25 kg to customer

Common SQL flows (receive & POS)
- Receive: insert lot or inventory quantity in weight units (kg) and possibly print labels with actual net weight.
- POS sale (catch-weight): POS sends sold_weight to backend; backend subtracts sold_weight from `inventory` and inserts `inventory_transactions` with change_qty = -sold_weight.

3. Perishables & FEFO (First-Expired, First-Out)
-----------------------------------------------
What
- Perishable items tracked by lot with expiry_date. Pick rules should prioritize earliest expiry.

Why it matters
- Food safety, reduced waste, regulatory compliance, promotions for near-expiry stock.

Tables & fields
- `items.perishable` and `shelf_life_days`
- `lots` (item_id, lot_number, expiry_date, quantity, quantity_reserved, location_id)
- `item_supplier_lots` (link supplier lot metadata)
- `inventory` referencing `lot_id`
- `inventory_quality_checks`, `inventory_disposals` for QC and write-offs

Real-world examples
- Yogurt lot expiring 2026-02-10 must be sold before later lots
- Bakery runs with same day expiry should be consumed same day (FEFO)

FEFO pick algorithm (high level)
- Query lots for item with available_qty > 0 ordered by expiry_date ASC (treat NULL expiry as last)
- Allocate requested quantity across lots in that order, respecting quantity_reserved
- Lock selected lot rows with SELECT ... FOR UPDATE and decrement quantities atomically

Example SQL snippet (select lots for FEFO)
-- SELECT id, lot_number, (quantity - quantity_reserved) AS available, expiry_date
-- FROM lots
-- WHERE item_id = ? AND (quantity - quantity_reserved) > 0
-- ORDER BY expiry_date IS NULL, expiry_date ASC
-- FOR UPDATE;

4. Recalls and supplier-lot traceability
---------------------------------------
What
- Ability to identify, quarantine, and report all items that originate from a suspect supplier lot.

Why it matters
- Food safety, regulatory compliance, targeted recalls reduce waste and liability.

Tables & fields
- `item_supplier_lots` (maps supplier lot to an item_supplier)
- `item_suppliers` and `suppliers` for vendor metadata
- `lots` and `inventory` to find affected stock
- `inventory_recalls` to record recall events and status

Real-world examples
- Supplier reports contamination in supplier_lot SUP-2026-001 affecting multiple SKU lots; you need to quarantine stock across DCs and stores

Recall flow (high level)
- Find `item_supplier_lots` rows matching supplier_lot -> get linked `lots` (or filter by item_id + supplier_lot)
- Move affected inventory rows to a quarantine `location_id` (preferred), or set quantity to 0 and record disposal transactions
- Log `inventory_recalls` with reason, scope, and status

Example SQL (quarantine)
-- UPDATE inventory inv
-- JOIN lots l ON inv.lot_id = l.id
-- JOIN item_supplier_lots isl ON isl.item_supplier_id = ? AND isl.supplier_lot = 'SUP-2026-001'
-- SET inv.location_id = <quarantine_location_id>
-- WHERE inv.lot_id = l.id;

5. Disposals / spoilage / write-offs
------------------------------------
What
- Remove expired or spoiled stock, record disposal events and adjust inventory and cost accounting.

Why it matters
- Accurate on-hand, regulatory disposal handling, and proper cost accounting (write-offs) for shrinkage.

Tables & fields
- `inventory_disposals` (item_id, lot_id, location_id, quantity, reason, disposed_by, created_at)
- `inventory_transactions` (txn_type = 'dispose' or 'writeoff')
- `inventory` and `lots` quantities updated accordingly

Auto-dispose example (nightly job)
- Query lots with expiry_date < CURDATE() and positive available quantity
- Insert into `inventory_disposals` and `inventory_transactions` with negative change_qty
- Subtract quantity from `lots` and `inventory`

6. Suggested stored procedures (to implement)
---------------------------------------------
- `sp_receive_grocery_lot(item_id, lot_number, qty, expiry_date, location_id, supplier_lot, unit_cost, reference)`
  - Creates/updates `lots`, updates `inventory`, optionally creates `item_supplier_lots` and `inventory_cost_layers`, and logs `inventory_transactions`.

- `sp_pick_fefo(item_id, qty_needed, location_id, reference)`
  - Allocates qty across FEFO lots, updates `lots` and `inventory`, creates `inventory_transactions`, returns allocation set.

- `sp_auto_dispose_expired()`
  - Nightly routine to find expired lots, create `inventory_disposals`, update `lots` and `inventory`, and log transactions.

- `sp_recall_by_supplier_lot(supplier_id, supplier_lot, quarantine_location_id, created_by)`
  - Finds linked lots and moves inventory to quarantine location, records `inventory_recalls`, and notifies downstream systems.

- `sp_pos_sale_by_plu(plu_code, location_id, qty_or_weight, pos_ref, cashier)`
  - POS-facing routine: resolve PLU, check catch_weight flag, decrement inventory across lots (or weight), insert `inventory_transactions` and handle reservations if applicable.

7. Indexing, performance & scale notes
--------------------------------------
- Index `lots(item_id, expiry_date)` for FEFO selection.
- Index `plucodes(code)` for POS lookups.
- Index `item_supplier_lots(supplier_lot)` for fast recall joins.
- Partition `inventory_transactions` by date for large volumes; archive older data.
- Use SELECT ... FOR UPDATE when allocating/consuming to avoid double-allocation.

8. Hardware & integration considerations
--------------------------------------
- Scales: integrate with electronic scales that print PLU labels (weight + PLU + price + sell-by date). Store printed label weight/serial in `serials` or a `labelled_weights` table if you need to track by-label.
- Label printers: print case/case labels at receiving with lot, expiry, and supplier lot.
- POS: ensure quick lookup endpoint for PLU -> item; for catch-weight PLUs allow weight input and return price and inventory update.
- EDI / GS1: store GTINs and supplier documents in `plucodes` / `item_supplier_lots.documents` for EDI workflows.

9. UI / UX & operational recommendations
----------------------------------------
- Receiving screen: require supplier lot, expiry_date (when perishable), and actual net weight for catch-weight items.
- Picking screen: highlight FEFO lots with available_qty and expiry_date, allow allocation across lots, and show near-expiry warnings.
- POS: show catch-weight units and weight entry; block sales beyond available weight and gracefully notify for low stock.
- Quarantine workflows: provide one-click quarantine for affected lots and an audit trail and notification system.

10. Example data snippets (reference)
-------------------------------------
-- PLU insert example
-- INSERT INTO plucodes (item_id, code, type) VALUES (123, '4011', 'plu');

-- Catch-weight receive example (receive 50.75 kg into location 1)
-- START TRANSACTION;
-- INSERT INTO lots (item_id, lot_number, quantity, expiry_date, location_id) VALUES (200, 'BATCH-200-01', 50.75, '2026-02-10', 1)
-- ON DUPLICATE KEY UPDATE quantity = lots.quantity + VALUES(quantity);
-- INSERT INTO inventory (item_id, location_id, lot_id, quantity) VALUES (200, 1, LAST_INSERT_ID(), 50.75)
-- ON DUPLICATE KEY UPDATE quantity = inventory.quantity + VALUES(quantity);
-- INSERT INTO inventory_transactions (item_id, location_id, lot_id, change_qty, txn_type, reference, created_at) VALUES (200,1,LAST_INSERT_ID(),50.75,'purchase','PO-2026-101',NOW());
-- COMMIT;

11. Next steps & priorities
---------------------------
- Implement `sp_receive_grocery_lot` and `sp_pick_fefo` as stored procedures and provide unit tests + sample data.
- Add `labelled_weights` or reuse `serials` to store printed weight labels for traceable catch-weight units.
- Create a small POS test harness that exercises `sp_pos_sale_by_plu` with catch-weight and normal SKUs.

Contact / follow-up
-------------------
I created `GROCERY_FEATURES.md` in the project root summarizing Grocery-specific features and how to implement them with the current MySQL schema. Tell me which stored procedure or test harness you'd like me to implement next and I'll add it.
