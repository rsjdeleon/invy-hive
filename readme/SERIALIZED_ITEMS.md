SERIALIZED (ONE-TO-ONE) ITEMS — Documentation

Purpose
-------
This document describes the serialized (one-to-one) inventory model: items tracked by unique serial number (one database row per physical unit). It explains which tables in the MySQL schema are involved, common operations, example SQL (MySQL 8+), edge cases, and recommended stored procedures and constraints.

When to use serialized items
----------------------------
- High-value or unique items where each unit must be individually identified (electronics, appliances, medical devices).
- Items that require lifecycle tracking (warranty, service history, ownership changes).
- Cases where traceability to a specific physical unit is required for recalls, returns, or compliance.

Tables involved (primary)
-------------------------
- `items`
  - Purpose: product catalog. For serialized items `track_serial` should be true.
  - Important columns: `id`, `sku`, `name`, `track_serial`, `default_unit_id`.

- `serials`
  - Purpose: one row per physical serial number.
  - Important columns (from `inventory_schema_mysql.sql`):
    - `id` BIGINT PRIMARY KEY
    - `serial` VARCHAR(200) UNIQUE NOT NULL — serial number / identifier
    - `item_id` INT NOT NULL — FK to `items(id)`
    - `status` VARCHAR(50) NOT NULL DEFAULT 'available' — lifecycle state (available, reserved, sold, in_repair, scrapped, quarantined)
    - `lot_id` BIGINT — optional link to a `lots` record if serialized units belong to a lot
    - `location_id` INT — current location
    - `created_at` DATETIME
  - Recommended optional columns:
    - `metadata` JSON — arbitrary key/value data (warranty info, dimensions, serial labels)
    - `owner` VARCHAR(255) — if ownership/asset tracking is needed

- `inventory`
  - Purpose: aggregated snapshot per (item, location, lot). For serialized items, you can either maintain per-serial inventory rows (lot_id = NULL) or use the aggregated `inventory` table to show counts while `serials` holds the unit details.
  - Important columns: `item_id`, `location_id`, `lot_id`, `quantity`, `quantity_reserved`.

- `inventory_transactions`
  - Purpose: immutable audit trail of inbound/outbound movements for items and serials.
  - Important columns: `id`, `item_id`, `location_id`, `lot_id`, `serial_id`, `change_qty`, `txn_type`, `reference`, `unit_cost`, `created_at`.

- `inventory_reservations` (optional)
  - Purpose: reserve specific serials for orders. For serialized items it is common to reserve a specific `serial_id` rather than a quantity.
  - Implementation note: add a `serial_id` column or use `reference` to map a reservation to a serial.

Key behaviors and constraints
----------------------------
- Uniqueness: `serials.serial` must be UNIQUE to avoid duplicate serial numbers.
- Status transitions: model allowed transitions (available -> reserved -> sold -> scrapped). Enforce via application logic or database triggers.
- Referential integrity: `serials.item_id` should reference `items(id)` and `serials.lot_id` may reference `lots(id)` where applicable.
- Inventory snapshot: when a serial is received, create a `serials` row and increment the `inventory.quantity` for that item/location (or insert a row if missing). When a serial is sold, change the `serials.status` and decrement `inventory.quantity`.
- Auditing: every change to `serials` or `inventory` must be accompanied by an `inventory_transactions` insert within the same transaction for traceability.

Example SQL flows (MySQL 8+)
---------------------------
1) Receive serialized items (create serials and update inventory)

-- receive two serialized units (item_id = 100, location_id = 1)
START TRANSACTION;

-- Create serial records (one per serial)
INSERT INTO serials (serial, item_id, status, location_id, created_at)
VALUES
  ('SN-100-0001', 100, 'available', 1, NOW()),
  ('SN-100-0002', 100, 'available', 1, NOW());

-- Update inventory snapshot: increase quantity by 2
INSERT INTO inventory (item_id, location_id, lot_id, quantity, updated_at)
VALUES (100, 1, NULL, 2, NOW())
ON DUPLICATE KEY UPDATE
  quantity = inventory.quantity + VALUES(quantity),
  updated_at = NOW();

-- Audit each received serial (optional: one txn per serial)
INSERT INTO inventory_transactions (item_id, location_id, serial_id, change_qty, txn_type, reference, created_at)
SELECT 100, 1, id, 1, 'purchase', 'PO-2026-100', NOW()
FROM serials
WHERE serial IN ('SN-100-0001','SN-100-0002') AND item_id = 100;

COMMIT;

Notes:
- We insert serials first to get `id` values; then insert audit rows referencing those ids.
- Alternatively, insert audits per serial in application code with returned serial ids.

2) Reserve a specific serial for a sales order (tie reservation to serial_id)

START TRANSACTION;
-- Lock the serial row to avoid races
SELECT id, status FROM serials WHERE serial = 'SN-100-0001' FOR UPDATE;

-- Application check: status must be 'available'
-- Insert a reservation row (inventory_reservations should include serial_id or use application mapping)
INSERT INTO inventory_reservations (item_id, location_id, lot_id, quantity, reference, created_at)
VALUES (100, 1, NULL, 1, 'SO-2026-001', NOW());

-- Mark the serial as reserved
UPDATE serials SET status = 'reserved' WHERE serial = 'SN-100-0001' AND item_id = 100;

-- Update inventory reserved count
UPDATE inventory SET quantity_reserved = quantity_reserved + 1, updated_at = NOW()
WHERE item_id = 100 AND location_id = 1 AND lot_id IS NULL;

COMMIT;

3) Ship/sell a reserved serial

START TRANSACTION;
-- Find reservation and serial and lock serial
SELECT r.id AS rid, s.id AS sid FROM inventory_reservations r
JOIN serials s ON s.item_id = r.item_id AND s.location_id = r.location_id AND s.status = 'reserved'
WHERE r.reference = 'SO-2026-001' FOR UPDATE;

-- Set serial status to sold and adjust inventory
UPDATE serials SET status = 'sold', location_id = NULL WHERE serial = 'SN-100-0001' AND item_id = 100;

UPDATE inventory SET quantity = quantity - 1, quantity_reserved = quantity_reserved - 1, updated_at = NOW()
WHERE item_id = 100 AND location_id = 1 AND lot_id IS NULL;

-- Audit
INSERT INTO inventory_transactions (item_id, location_id, serial_id, change_qty, txn_type, reference, created_at)
VALUES (100, 1, (SELECT id FROM serials WHERE serial = 'SN-100-0001'), -1, 'sale', 'SO-2026-001', NOW());

-- Remove reservation
DELETE FROM inventory_reservations WHERE reference = 'SO-2026-001';

COMMIT;

4) Transfer a serial to another location

START TRANSACTION;
-- Lock serial
SELECT id, location_id FROM serials WHERE serial = 'SN-100-0002' FOR UPDATE;

-- Update serial location and optionally status
UPDATE serials SET location_id = 2 WHERE serial = 'SN-100-0002' AND status = 'available';

-- Update inventory counts: decrement source, increment dest
UPDATE inventory SET quantity = quantity - 1, updated_at = NOW() WHERE item_id = 100 AND location_id = 1 AND lot_id IS NULL;
INSERT INTO inventory (item_id, location_id, lot_id, quantity, updated_at)
VALUES (100, 2, NULL, 1, NOW())
ON DUPLICATE KEY UPDATE quantity = inventory.quantity + VALUES(quantity), updated_at = NOW();

-- Audit
INSERT INTO inventory_transactions (item_id, location_id, serial_id, change_qty, txn_type, reference, created_at)
VALUES (100, 1, (SELECT id FROM serials WHERE serial = 'SN-100-0002'), -1, 'transfer_out', 'TX-2026-200', NOW());

INSERT INTO inventory_transactions (item_id, location_id, serial_id, change_qty, txn_type, reference, created_at)
VALUES (100, 2, (SELECT id FROM serials WHERE serial = 'SN-100-0002'), 1, 'transfer_in', 'TX-2026-200', NOW());

COMMIT;

5) Return / repair workflow

- Change `serials.status` to 'in_repair' and set `location_id` to repair center.
- Insert `inventory_transactions` with txn_type = 'repair_in' / 'repair_out' accordingly.
- On repair completion set status back to 'available' and move serial to retail location.

Real-world examples & use cases
------------------------------
Below are concrete, real-world examples of products and industries that commonly use serialized (one-to-one) inventory tracking, and short notes on why serialization matters for each.

- Consumer electronics (smartphones, laptops, tablets, cameras)
  - Why: track IMEI/serial for warranty, repairs, returns, and anti-theft. Serialization enables associating service records and firmware history with a single unit.

- Home appliances (TVs, refrigerators, washing machines, HVAC units)
  - Why: assign/track serials for installation records, service history, spare part matching, and recalls.

- Automotive and vehicle components (cars, engines, transmissions, ECUs)
  - Why: VIN and component serials are required for registration, warranties, recalls, and provenance of parts.

- Medical devices and implants (diagnostic machines, surgical tools, implants)
  - Why: regulatory traceability, patient-safety recalls, calibration and maintenance logs, and device lifecycle management.

- Industrial equipment and machinery (motors, compressors, pumps)
  - Why: maintenance schedules, repair history, parts compatibility and compliance tracking depend on serial-level records.

- Networking & telecom hardware (routers, switches, base stations)
  - Why: firmware/service history, support entitlement and asset management require unit-level tracking.

- Batteries and energy storage modules (EV battery modules, UPS batteries)
  - Why: track cycle counts, warranty, capacity/failure history and manage safety recalls by serial.

- High-value items & luxury goods (watches, jewelry, limited-edition collectibles)
  - Why: provenance, ownership transfer, insurance and anti-counterfeiting rely on unique serial IDs.

- Rental, lease, and fleet assets (construction tools, camera gear, rental cars)
  - Why: track current renter, condition, service events and charge damages to a specific unit.

- Security tokens & access devices (smartcards, hardware tokens)
  - Why: revoke/replace compromised tokens and maintain strict ownership/assignment records.

- Specialized pharmaceuticals / regulated packaging (certain medical implants or serialized vials)
  - Why: in some highly-regulated scenarios individual unit traceability is required alongside lot tracking.

Common serialized workflows (examples)
- Warranty & returns: match a returned unit to its purchase/sale transaction, validate warranty period, and either authorize repair or replacement.
- Repair lifecycle: move serial to 'in_repair', record fault/repair actions, then return to 'available' or 'refurbished'. Use `inventory_transactions` for audit.
- Recall & remediation: target only affected serial numbers (or serials within a bad batch/lot) rather than whole lots — quarantine and record recall events in `inventory_recalls`.
- Reconditioning / resale: track a unit from 'sold' -> 'returned' -> 'refurbished' -> 'resold', preserving full history for customers and regulators.
- Ownership transfer: for leased or sold assets, record owner changes and tie them to a serial for asset tracking.
- Service entitlements: connect a serial to service contracts (warranty, extended support) and automatically gate service actions based on serial metadata.

Practical note: When designing your serial flows, make explicit decisions about where a serial is created (manufacturer, supplier, receipt-time, or at first sale) and enforce normalization (trim/uppercase) and uniqueness checks to avoid duplicate identifiers.

Edge cases and recommendations
------------------------------
- Duplicate serials: enforce UNIQUE on `serials.serial`. If collisions occur (supplier duplicates), store supplier prefix in `metadata` or `supplier_serial` to differentiate.
- Serial format normalization: trim and uppercase serials on insert to reduce duplicates (implement in application or via trigger).
- Partial receipts: serialized receipts must record every serial; if the PO expected 10 units but only 8 serials received, mark remaining as backordered and avoid increasing inventory incorrectly.
- Inventory reconciliation: build a nightly job to scan physical count vs `serials` + `inventory` and log differences as `inventory_transactions` with txn_type = 'count_adjustment'.
- Serial-lo t relationship: where serialized items are produced from batches, store `lot_id` to keep batch-level expiry or recall grouping.
- Performance: `serials` can be very large; index on `item_id`, `serial`, and `location_id`. Consider partitioning by date or item for very large installations.
- Reservation model: prefer reserving a specific `serial_id` for serialized items (rather than quantity) so you don't need to guess which unit will be shipped.

Suggested stored procedures (atomic operations)
----------------------------------------------
- `sp_receive_serials(item_id, location_id, serial_list JSON, reference VARCHAR)`
  - Inserts serial rows, updates `inventory`, writes `inventory_transactions`, returns inserted serial ids. Use JSON array of serial strings.

- `sp_reserve_serial(serial VARCHAR, reference VARCHAR, expires_at DATETIME)`
  - Locks serial, verifies status='available', marks reserved, creates reservation entry, increments `inventory.quantity_reserved`.

- `sp_ship_serial(serial VARCHAR, reference VARCHAR, created_by VARCHAR)`
  - Finalizes sale: locks serial, ensures reserved (or available depending on policy), sets status='sold', decrements `inventory.quantity` and `quantity_reserved` if reserved, inserts transaction.

- `sp_transfer_serial(serial VARCHAR, from_location INT, to_location INT, reference VARCHAR)`
  - Atomically moves serials between locations, updates `inventory` rows for source and destination, and inserts two transactions.

- `sp_reconcile_serials(counts JSON)`
  - Accepts physical count input (e.g., [{serial:'SN-..', location_id:1}, ...]), computes diffs and inserts necessary `inventory_transactions` and updates `serials`/`inventory`.

MySQL implementation notes
-------------------------
- Use `SELECT ... FOR UPDATE` to lock serial rows before changing status to avoid double-reserving/selling.
- Use stored procedures with proper error handling and rollback on failure.
- Consider adding triggers to normalize serial values on insert (UPPER/TRIM) and to prevent status regressions.
- Keep `inventory_transactions` append-only; do not delete rows — write reversal adjustment rows when needed.

Monitoring and reconciliation
----------------------------
- Build scheduled tasks to verify that `inventory.quantity` == COUNT(serials WHERE status IN ('available','reserved')) per (item, location) for serialized items.
- Implement alerts when mismatches exceed a threshold.

Next steps I can implement for you
---------------------------------
- Implement the stored procedures above in MySQL (I recommend starting with `sp_receive_serials` and `sp_reserve_serial`).
- Add triggers to normalize serial values and prevent invalid transitions.
- Create sample data and automated tests (SQL scripts) for receive → reserve → ship flows.

File to be created
------------------
- `/Users/raymonddeleon/development/invy/SERIALIZED_ITEMS.md`

If you want, I'll now create the file and run a quick validation. Let me know to proceed.
