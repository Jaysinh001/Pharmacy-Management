# Graph Report - Pharmacy-Management  (2027-01-01)

## Corpus Check
- Corpus is ~4,506 words - fits in a single context window. You may not need a graph.

## Summary
- 42 nodes · 72 edges · 9 communities (8 shown, 1 thin omitted)
- Extraction: 79% EXTRACTED · 21% INFERRED · 0% AMBIGUOUS · INFERRED: 15 edges (avg confidence: 0.9)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Project Rules & Graphify
- Zero-Cost Public Caching
- Inventory & Audit Collections
- UP Compliance & Boundaries
- Deployment & Owner Handover
- RBAC & Firestore Rules
- Admin Panel & Operations
- Barcode Sales & FEFO
- Store Config & Public Qty

## God Nodes (most connected - your core abstractions)
1. `Project Specification (v1.0)` - 9 edges
2. `Architecture & Data Model` - 9 edges
3. `firestore.rules (Least-Privilege RBAC)` - 8 edges
4. `Pharmacy Website Platform Project Rules` - 7 edges
5. `Admin Panel (admin/)` - 6 edges
6. `batches/{batchId} Collection` - 6 edges
7. `Boundaries, Security & Compliance Matrix` - 6 edges
8. `Pharmacy Website Platform README` - 5 edges
9. `IndexedDB Public Snapshot Cache` - 5 edges
10. `products/{productId} Collection` - 5 edges

## Surprising Connections (you probably didn't know these)
- `batches/{batchId} Collection` --implements--> `Product vs. Batch Separation`  [INFERRED]
  docs/ARCHITECTURE_AND_DATA_MODEL.md → .agents/rules/project-rules.md
- `audit_logs/{logId} Collection` --implements--> `Immutable Audit Trail`  [INFERRED]
  docs/ARCHITECTURE_AND_DATA_MODEL.md → .agents/rules/project-rules.md
- `Explicit Platform Non-Goals` --conceptually_related_to--> `Per-Pharmacy Isolation & White-Label Base Model`  [INFERRED]
  docs/BOUNDARIES_AND_COMPLIANCE.md → .agents/rules/project-rules.md
- `Firebase Spark Plan` --conceptually_related_to--> `Firebase Spark Zero-Cost Constraint`  [INFERRED]
  docs/PROJECT_SPEC.md → .agents/rules/project-rules.md
- `Pharmacy Website Platform Project Rules` --references--> `Project Specification (v1.0)`  [EXTRACTED]
  .agents/rules/project-rules.md → docs/PROJECT_SPEC.md

## Hyperedges (group relationships)
- **Zero-Cost Firebase Spark Architecture** — docs_project_spec_firebase_spark, docs_architecture_and_data_model_indexeddb_snapshot_cache, docs_architecture_and_data_model_public_stock_meta, docs_architecture_and_data_model_public_stock_chunks, docs_deployment_and_handover_json_csv_backup [INFERRED 0.85]
- **UP Circular FSDA/OC/2026-27/3208 Compliance Flow** — docs_project_spec_up_circular_fsda_oc_2026_27_3208, docs_architecture_and_data_model_store_config, docs_project_spec_counter_qr_signage, docs_architecture_and_data_model_public_stock_meta, docs_boundaries_and_compliance_doc [EXTRACTED 1.00]
- **Atomic Inventory & Audit Trail Flow** — docs_architecture_and_data_model_products, docs_architecture_and_data_model_batches, docs_architecture_and_data_model_sales, docs_architecture_and_data_model_returns, docs_architecture_and_data_model_audit_logs [EXTRACTED 1.00]

## Communities (9 total, 1 thin omitted)

### Community 0 - "Project Rules & Graphify"
Cohesion: 0.29
Nodes (7): graphify-out Knowledge Graph Artifacts, Graphify Knowledge Graph Rule, Immutable Audit Trail, Pharmacy Website Platform Project Rules, Product vs. Batch Separation, Per-Pharmacy Isolation & White-Label Base Model, Graphify Pipeline Workflow

### Community 1 - "Zero-Cost Public Caching"
Cohesion: 0.38
Nodes (7): Firebase Spark Zero-Cost Constraint, Client-Side Multi-Field Search, IndexedDB Public Snapshot Cache, public_stock_chunks/{chunkId} Collection, public_stock_meta/current Document, Admin Panel JSON/CSV Data Export Backup, Customer Website (web/)

### Community 2 - "Inventory & Audit Collections"
Cohesion: 0.80
Nodes (6): audit_logs/{logId} Collection, batches/{batchId} Collection, Architecture & Data Model, products/{productId} Collection, returns/{returnId} Collection, sales/{saleId} Collection

### Community 3 - "UP Compliance & Boundaries"
Cohesion: 0.33
Nodes (6): Boundaries, Security & Compliance Matrix, Expired Batch Exclusion & Alerts, Explicit Platform Non-Goals, Rx / Prescription Counter Notice Boundary, Printable Counter QR Signage, UP Circular FSDA/OC/2026-27/3208

### Community 4 - "Deployment & Owner Handover"
Cohesion: 0.40
Nodes (5): Deployment & Client Handover Checklist, Per-Pharmacy Onboarding Checklist, Support & Owner Handover Model, Firebase Spark Plan, Pharmacy Website Platform README

### Community 5 - "RBAC & Firestore Rules"
Cohesion: 0.67
Nodes (3): users/{uid} Collection, firestore.rules (Least-Privilege RBAC), Admin Role

### Community 6 - "Admin Panel & Operations"
Cohesion: 0.67
Nodes (3): Admin Panel (admin/), Validated POS CSV/Excel Import, Staff Role

### Community 7 - "Barcode Sales & FEFO"
Cohesion: 0.67
Nodes (3): Barcode Sales Recording, Open Decision: FEFO Batch Deduction, Project Specification (v1.0)

## Knowledge Gaps
- **6 isolated node(s):** `graphify-out Knowledge Graph Artifacts`, `Graphify Pipeline Workflow`, `Validated POS CSV/Excel Import`, `public_stock_meta/current Document`, `Rx / Prescription Counter Notice Boundary` (+1 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **1 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Project Specification (v1.0)` connect `Barcode Sales & FEFO` to `Project Rules & Graphify`, `Zero-Cost Public Caching`, `Inventory & Audit Collections`, `UP Compliance & Boundaries`, `Deployment & Owner Handover`, `Admin Panel & Operations`, `Store Config & Public Qty`?**
  _High betweenness centrality (0.385) - this node is a cross-community bridge._
- **Why does `Pharmacy Website Platform Project Rules` connect `Project Rules & Graphify` to `Zero-Cost Public Caching`, `Deployment & Owner Handover`, `Barcode Sales & FEFO`?**
  _High betweenness centrality (0.266) - this node is a cross-community bridge._
- **Why does `Architecture & Data Model` connect `Inventory & Audit Collections` to `Store Config & Public Qty`, `Deployment & Owner Handover`, `RBAC & Firestore Rules`, `Barcode Sales & FEFO`?**
  _High betweenness centrality (0.170) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `firestore.rules (Least-Privilege RBAC)` (e.g. with `Admin Role` and `Staff Role`) actually correct?**
  _`firestore.rules (Least-Privilege RBAC)` has 3 INFERRED edges - model-reasoned connections that need verification._
- **What connects `graphify-out Knowledge Graph Artifacts`, `Graphify Pipeline Workflow`, `Validated POS CSV/Excel Import` to the rest of the system?**
  _6 weakly-connected nodes found - possible documentation gaps or missing edges._