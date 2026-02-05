KITS / MULTI-INGREDIENT ITEMS (BOM) — Documentation

Purpose
-------
This document explains how to model kits, bundles, recipes, and multi-ingredient items (Bill of Materials — BOM) in the MySQL inventory schema. It lists the tables involved, key columns, common assembly/disassembly flows, costing considerations, edge cases, and real-world examples.

High-level plan (what this doc covers)
--------------------------------------
- Tables involved and relationships
- BOM semantics and variants (static kit, recipe, phantom components)
- Example SQL flows (assemble, disassemble, check availability)
- Costing, conversions and component units
- Reservations and per-location assembly
- Real-world examples & use cases
- Suggested stored procedures and tests

Tables involved and roles
-------------------------
- `items`
  - Parent kit items and component items are both `items` rows. Use `item_type` or `is_kit` flag to identify kits.
  - Important columns: `id`, `sku`, `name`, `item_type_id`, `default_unit_id`, `track_lot`, `track_serial`.

- `item_components` (BOM)
  - Purpose: relationship that defines which components and quantities make up a parent (kit or finished good).
  - Important columns: `parent_item_id`, `component_item_id`, `quantity`, `unit_id`, `sequence`.
  - Notes: quantity is expressed in component units per 1 unit of parent. Unit conversions may be needed.

- `units`, `unit_conversions`, `packagings`
  - Purpose: manage unit conversions (e.g., case -> each) and packaging hierarchies for components and finished kits.

- `inventory`
  - Purpose: aggregated snapshot per `(item_id, location_id, lot_id)` — assembly will decrement component rows and increment the parent item row.

- `lots` and `serials` (optional)
  - If components or parent are lot-tracked or serialized, BOM operations must reference `lot_id` or `serial_id` when consuming/producing to preserve traceability.

- `inventory_transactions`
  - Purpose: append-only audit of component consumption and finished-good receipts. Use txn_type like 'assembly' / 'disassembly'. Store references to component lot_ids if applicable.

- `inventory_cost_layers`
  - Purpose: track cost layers for consumed components and created finished items (useful for FIFO/LIFO costing and cost rollup during assembly).

- `inventory_reservations`
  - Purpose: reserve components or parent items for assembly orders (work orders) to prevent double allocation.

BOM semantics and variants
--------------------------
- Static kit / bundle: components are packaged but not consumed in production (example: gift pack where components remain physically identifiable). Assembly may still create a parent SKU and optionally mark components as consumed.
- Recipe / production BOM: components are consumed and one or more finished units are created (e.g., salad kit assembled from ingredients).
- Phantom BOM: components are used at pick time but no physical assembly occurs; considered a logical bundling for order picking.
- Sub-assemblies: BOMs can be hierarchical (components themselves are parent items in deeper BOMs).

Key constraints and invariants
------------------------------
- BOM completeness: for a parent item, the BOM should define one or more components; enforce via app validations.
- Unit alignment: if component unit differs from parent's default unit, convert quantities using `unit_conversions` or packaging rules before arithmetic.
- Traceability: when `track_lot` or `track_serial` is set for components, record which `lot_id` / `serial_id` was consumed when assembling the parent (store in transactions or a production table).

Example SQL flows (MySQL 8+) — templates
---------------------------------------
Notes: wrap all steps in a single DB transaction. Use `SELECT ... FOR UPDATE` on inventory/lots/serials rows you will modify.

1) Check availability for an assembly (happy path)
-- Check component availability for N units of parent
SET @parent_id = 100; -- kit item
SET @qty_to_assemble = 10;

-- For each component, compute required qty = component.quantity * @qty_to_assemble (apply unit conversions as needed)
SELECT ic.component_item_id, ic.quantity AS per_parent_qty, u.code AS unit_code,
       (ic.quantity * @qty_to_assemble) AS required_qty
FROM item_components ic
JOIN units u ON ic.unit_id = u.id
WHERE ic.parent_item_id = @parent_id;

-- Join to inventory to get available per location/lot and evaluate (quantity - quantity_reserved)

2) Assemble kit: consume components and create finished goods
START TRANSACTION;
SET @parent_id = 100;
SET @qty_to_assemble = 5;
SET @location_id = 1;
SET @assembly_ref = 'WO-2026-1001';

-- Pseudocode flow (implement with application loop or stored proc):
-- 1) For each component row in item_components for parent_id:
--    a) determine required = component.quantity * @qty_to_assemble (convert units)
--    b) allocate across inventory rows (FEFO for lots) or use aggregated quantity for non-lot items
--    c) decrement inventory (quantity) and insert inventory_transactions with txn_type='assembly' and reference = @assembly_ref
--    d) consume cost layers (inventory_cost_layers) proportionally and record consumed cost

-- 2) Increase parent item inventory snapshot
INSERT INTO inventory (item_id, location_id, lot_id, quantity, updated_at)
VALUES (@parent_id, @location_id, NULL, @qty_to_assemble, NOW())
ON DUPLICATE KEY UPDATE quantity = inventory.quantity + VALUES(quantity), updated_at = NOW();

-- 3) Insert assembly transaction record for parent (receipt of finished goods)
INSERT INTO inventory_transactions (item_id, location_id, change_qty, txn_type, reference, created_at)
VALUES (@parent_id, @location_id, @qty_to_assemble, 'assembly', @assembly_ref, NOW());

COMMIT;

3) Disassemble kit (reverse)
START TRANSACTION;
SET @parent_id = 100; -- kit
SET @qty_to_disassemble = 2;
SET @location_id = 1;
SET @disassembly_ref = 'WO-2026-1001-R';

-- 1) Decrement parent inventory
UPDATE inventory SET quantity = quantity - @qty_to_disassemble, updated_at = NOW()
WHERE item_id = @parent_id AND location_id = @location_id AND lot_id IS NULL;

-- 2) Increase component inventory accordingly (reverse of assembly), and insert inventory_transactions with txn_type='disassembly'
-- For each component: INSERT ... or UPDATE inventory to increment by component.quantity * @qty_to_disassemble

COMMIT;

Costing and cost roll-up
------------------------
- Option A — simple average: compute average cost for parent as sum(component_qty * component_unit_cost) / parent_qty and set parent unit_cost on receipt.
- Option B — cost layers (recommended for accuracy): consume component `inventory_cost_layers` and create a cost layer for the finished good with aggregated unit_cost.
- Track source_txn_id on cost layers to reference where cost came from.

Reservations and work orders
----------------------------
- Reserve components before assembly by creating `inventory_reservations` rows (store `reference` as work order id).
- Optionally reserve parent items after assembly to fulfill orders.
- Use `SELECT ... FOR UPDATE` to lock and decrement component inventory safely in concurrent environments.

Real-world examples & use cases
------------------------------
- Meal-kits & Ready-to-eat trays (grocery)
  - Assemble multiple ingredients (protein, veggies, sauce, packaging) into a finished meal kit SKU. Need to track perishable ingredients by lot.
  - Example: assemble 100 meal kits for store fulfillment; consume ingredients and create 100 parent SKUs in `inventory`.

- Electronics / PC assembly
  - Build computers from motherboards, CPUs, RAM, SSDs, power supplies and cases. Track serialized components (e.g., motherboard serials) where required; record serial associations with assembled unit for warranty.

- Furniture flat-packs
  - Kits containing parts (screws, panels, instructions) sold as a single SKU; components are inexpensive and not serialized but must be present for completeness.

- Cosmetic gift sets / promotional bundles
  - Multiple packaged cosmetics grouped into a single SKU for promotions; easier to assemble and track as a kit.

- Manufacturing (sub-assemblies)
  - Production lines create sub-assemblies consumed by final assemblies; BOMs are hierarchical and costing must roll-up through levels.

- Pharmacy / Hospital pharmacy kits
  - Kits assembled from medications and consumables for surgical packs or emergency kits; items may be lot-tracked and require expiry handling.

- Food service & commissary kitchens
  - Recipes that consume ingredient lots to produce finished goods (e.g., sauces, prepared meals) where traceability and yield tracking matter.

Edge cases and recommendations
------------------------------
- Yield and scrap: assemblies may produce variable yield (e.g., trimming, evaporation). Record actual yield and scrap quantities with `inventory_transactions` and `inventory_disposals`.
- Phantom components & pre-pick: for kits that are never physically assembled (picked as components), implement logic to reserve and pick components at order fulfillment time.
- Component substitution: allow approved substitutions (e.g., alternate supplier) with policy and audit trail.
- Lot/serial mapping: if components are lot/serial tracked, store consumed lot/serial IDs in an assembly detail table (e.g., `production_components`) for full traceability.
- Validation: reject assembly if insufficient available components (consider backorder vs partial assemble policies).

Suggested stored procedures and tests
------------------------------------
- `sp_check_bom_availability(parent_item_id, qty, location_id)` — returns whether the required components are available and an allocation suggestion per lot.
- `sp_assemble_kit(parent_item_id, qty, location_id, work_order_ref, created_by)` — atomic assembly: reserve/consume components, create parent inventory, create transactions, and cost layer.
- `sp_disassemble_kit(parent_item_id, qty, location_id, work_order_ref, created_by)` — reverse operation.
- Create unit tests to cover: single-level BOM assembly, multi-level BOM assembly, partial allocations across lots, serialized component consumption, cost roll-up correctness, and high-concurrency assembly.

Quick tips for implementation
-----------------------------
- Always use transactions and lock necessary rows (inventory, lots, cost_layers).
- Centralize assembly logic in stored procedures or application services to reduce duplicate logic and race conditions.
- Log detailed assembly records (production_components) to enable trace-forward and trace-back investigations.
- When costing, be explicit whether cost is based on current on-hand cost or consumed layer cost; document your costing policy.

Next steps I can implement for you
---------------------------------
- Implement `sp_assemble_kit` and `sp_check_bom_availability` as MySQL stored procedures, with tests and sample data.
- Create `production_components` table and migration SQL to store consumed lot/serial IDs per assembly for traceability.
- Provide sample data and a test harness to simulate assemble/disassemble flows under concurrency.

File to be created
------------------
- `/Users/raymonddeleon/development/invy/KITS_BOM_ITEMS.md`

If you'd like, I'll create the file now (done) and run a quick validation. Let me know if you'd like the stored procedures or production tracking table implemented next.
