INVENTORY MICROSERVICES — Architecture & Service Segmentation

Date: 2026-01-28

Purpose
-------
This document describes a recommended microservice segmentation for the inventory system (based on the schema and features in this repo). It maps domain responsibilities to services, lists the tables each service should own, example APIs, domain events, integration patterns (outbox, sagas), operational and testing guidance, and sample folder/DB ownership layouts.

Plan & Checklist
- [x] Define the domain-aligned services and responsibilities
- [x] Map table ownership and example endpoints for each service
- [x] Design event topics and sample payloads (outbox-ready)
- [x] Describe integration patterns: outbox, sagas, idempotency, read models
- [x] Provide recommended testing, monitoring and deployment notes

Quick summary
---------------
Split the system by business capabilities. Each service owns its own database (no cross-service writes), exposes a small, versioned API, and communicates via domain events. Use the outbox pattern for reliable event delivery and long-running sagas for multi-step flows (assembly, recall, cross‑DC transfers).

Recommended services (ownership, responsibilities & example APIs)
-----------------------------------------------------------------
1) Catalog Service
- Owns tables: `items`, `item_types`, `units`, `packagings`, `plucodes`.
- Responsibilities: product metadata, tracking flags (track_lot, track_serial, catch_weight), unit conversions, PLU management.
- Example APIs:
  - GET /items/{id}
  - PATCH /items/{id}
  - POST /plucodes/lookup
- Events published: ItemCreated, ItemUpdated, PluCreated

2) Inventory (Stock) Service
- Owns tables: `inventory`, `lots`, `serials`, `inventory_cost_layers`.
- Responsibilities: snapshot balances, FEFO logic, allocation hints, cost-layer management.
- Example APIs:
  - GET /inventory/{item}?location=
  - POST /lots/receive
  - POST /inventory/adjust
- Events published: InventoryChanged, LotReceived, LotReserved

3) Receiving & QC Service
- Owns: `item_suppliers`, `item_supplier_lots`, `inventory_quality_checks` and writes `inventory_transactions` for receipts.
- Responsibilities: supplier receipts, COA and temperature logs, creating supplier-lot mappings and QC workflows.
- API: POST /receive (receipt + QC metadata), POST /qc/{lot}
- Events: LotReceived, QCResult

4) Fulfillment (Picking & Shipping) Service
- Owns: `inventory_reservations`, pick orchestration, and writes `inventory_transactions` for picks/shipments.
- Responsibilities: create reservations, FEFO allocation for picks, generate pick lists and shipments.
- API: POST /reservations, POST /picks/confirm
- Events: ReservationCreated, PickCompleted, ShipmentCreated

5) Production / BOM Service
- Owns: `item_components`, `production_components` (recommended), and writes assembly `inventory_transactions`.
- Responsibilities: assembly/disassembly, consume components, create finished goods, roll up costs.
- API: POST /assemblies, GET /bom/{parent}
- Events: AssemblyStarted, AssemblyCompleted

6) Recall & Compliance Service
- Owns: `inventory_recalls` and recall workflows.
- Responsibilities: issue recalls, quarantine inventory, coordinate disposals and reporting.
- API: POST /recalls, POST /recalls/{id}/apply
- Events: RecallIssued, RecallApplied

7) Costing & Accounting Service
- Owns: a mirrored / derived `inventory_cost_layers` or its own cost store.
- Responsibilities: calculate COGS, produce cost reports, post to GL.
- API: GET /cogs, POST /cost-layers/consume
- Events: CostLayerConsumed, CogsRecognized

8) POS / Label Service
- Owns: label printing logic and optionally `labelled_weights` or uses `serials` for label records.
- Responsibilities: PLU lookups, weight-label generation, POS integrations.
- API: POST /plu/scan, POST /print/weight-label
- Events: PLUScanned, WeightLabelPrinted

9) Reporting / Read Models Service
- Owns: denormalized read stores constructed from events for fast queries and BI.
- Responsibilities: historical reports, reconciliation endpoints, audit queries.
- API: GET /reports/inventory-snapshot, GET /audit/transactions

Table ownership & DB boundaries
--------------------------------
- Each service has its own schema/db. Example ownership mapping:
  - Catalog DB: items, item_types, units, packagings, plucodes
  - Inventory DB: inventory, lots, serials, inventory_cost_layers
  - Receiving DB: item_suppliers, item_supplier_lots, inventory_quality_checks
  - Fulfillment DB: inventory_reservations
  - Production DB: item_components, production_components
  - Recall DB: inventory_recalls
  - Transactions: inventory_transactions can be written by Inventory, Fulfillment, Receiving, Production services; prefer that each service writes to a shared transactions table via an event-sourced or centralized transactions service OR each service maintains its own transactions table and the read-model merges them.

Important: Prefer a single authoritative writer for a given table or logical domain; avoid multiple services directly writing the same rowset.

Events, topics & sample payloads
--------------------------------
- Use small, versioned event schemas and include correlation_id, causation_id and an idempotency key.

Example: inventory.lot_received
{
  "event_id": "uuid",
  "causation_id": "po-123",
  "correlation_id": "workflow-456",
  "item_id": 456,
  "lot_id": 789,
  "location_id": 1,
  "quantity": 500.0,
  "expiry_date": "2026-06-30",
  "supplier_lot": "SUP-2026-001",
  "received_at": "2026-01-28T12:34:56Z"
}

Example: inventory.reservation_created
{
  "event_id":"uuid",
  "reservation_id": 10101,
  "item_id": 123,
  "location_id": 1,
  "lot_allocations": [{"lot_id": 90, "qty": 5}],
  "created_at":"2026-01-28T12:40:00Z"
}

Integration patterns & consistency
----------------------------------
1) Outbox Pattern
- Every command that mutates DB writes the change and an outbox record in same DB transaction.
- A separate outbox publisher reads outbox rows and publishes events to the broker (Kafka, RabbitMQ, etc.) and marks outbox rows as published.

2) Sagas (long-running flows)
- Use orchestrated sagas or choreography to coordinate multi-step flows (assembly, recall, transfer):
  - Orchestrator approach: central saga service invokes each service's APIs and tracks progress.
  - Choreography: services react to events and publish subsequent events; handle compensating actions on failure.

3) Idempotency & retries
- All APIs that process external commands must be idempotent (accept idempotency_key/correlation_id). Retry publishers for eventual delivery.

4) Read models & denormalization
- Build denormalized read stores by subscribing to domain events. Keep query load off core transactional DBs.

5) Audit & immutable transactions
- Keep `inventory_transactions` append-only. If multiple services need to write transactions, either centralize writes through Inventory Service or have each service write local transactions and publish events so the read-model can aggregate them.

Saga examples (short)
- Assembly saga (orchestrator):
  1) Production requests assembly from Production Service.
  2) Production Service requests reservations from Fulfillment (reserve components).
  3) Fulfillment reserves components, emits ReservationCreated.
  4) Production consumes reservations and writes inventory_transactions (consumption) and emits ComponentsConsumed.
  5) Production emits AssemblyCompleted and Inventory increments parent SKU.
  Compensations: if reservation fails, abort assembly; if consumption fails, release reservations.

- Recall saga (choreography):
  - Recall Service issues RecallIssued event.
  - Inventory Service quarantines lots and emits InventoryChanged.
  - Fulfillment halts shipments for affected SKUs and emits ReservationCancelled for affected orders.

Operational recommendations
---------------------------
- Version APIs and event schemas.
- Add correlation_id and idempotency_key to all commands/events.
- Monitor event lag and outbox backlog.
- Implement health, metrics and tracing (OpenTelemetry) across services.
- Backfill and reconciliation: provide admin endpoints to rebuild read models from `inventory_transactions` for reconciliation.

Testing & CI recommendations
----------------------------
- Unit tests per service; integration tests using testcontainers or docker-compose to simulate dependent services.
- Contract testing for events (Pact or similar) to ensure producer/consumer compatibility.
- End-to-end test harness that runs sample flows: receive → reserve → assemble → ship → recall.
- Chaos testing for sagas: simulate failures and validate compensations and idempotency.

Suggested repo/service layout
----------------------------
Root repo may contain infra and docs; each service is a separate repo or top-level package:

/services/catalog
  /src
  /migrations
  /tests/unit
  /tests/integration
  Dockerfile
  README.md
  openapi.yaml

/services/inventory
/services/receiving
/services/fulfillment
/services/production
/services/recall
/services/pos
/services/reporting

Each service repo contains its own DB migrations and an outbox table migration.

Security and data governance
----------------------------
- Restrict DB access so only owning service can write to its DB tables.
- Encrypt sensitive fields (supplier docs, contact) at rest.
- Audit access to recall and disposal operations.

Try it locally (quick dev setup)
-------------------------------
- Run services with docker-compose; use Kafka or RabbitMQ for events. Use test migrations to initialize DBs.
- For development you can mount a single Postgres but keep separate schemas to approximate per‑service boundaries.

Next steps I can implement for you
---------------------------------
- Create starter project skeletons (service template) for 2–3 services (Inventory + Fulfillment + Production) with migrations and example endpoints.
- Implement an outbox + publisher utility (Node.js or Python example) and sample saga orchestrator.
- Create event contract files (JSON schema) and a small test harness that runs through an assembly saga.

If you want a runnable starting point, tell me which two services to scaffold first and which language/runtime you prefer (Node/TypeScript, Python, or Go).
