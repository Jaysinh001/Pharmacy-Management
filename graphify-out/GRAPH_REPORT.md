# Graph Report - Pharmacy-Management  (2027-01-01)

## Corpus Check
- 22 files · ~10,845 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 116 nodes · 215 edges · 13 communities
- Extraction: 93% EXTRACTED · 7% INFERRED · 0% AMBIGUOUS · INFERRED: 15 edges (avg confidence: 0.9)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `80d37161`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- Pharmacy Website Platform Project Rules
- IndexedDB Public Snapshot Cache
- Architecture & Data Model
- Boundaries, Security & Compliance Matrix
- Project Specification (v1.0)
- firestore.rules (Least-Privilege RBAC)
- render.js
- cache.js
- package.json
- main.js
- seed_sample.mjs
- Graphify Knowledge Graph Rule

## God Nodes (most connected - your core abstractions)
1. `syncCatalogData()` - 10 edges
2. `Architecture & Data Model` - 9 edges
3. `Project Specification (v1.0)` - 9 edges
4. `firestore.rules (Least-Privilege RBAC)` - 8 edges
5. `hydrateView()` - 7 edges
6. `renderStoreConfig()` - 7 edges
7. `openMedicineDialog()` - 7 edges
8. `Pharmacy Website Platform Project Rules` - 7 edges
9. `applyFiltersAndRender()` - 6 edges
10. `loadData()` - 6 edges

## Surprising Connections (you probably didn't know these)
- `audit_logs/{logId} Collection` --implements--> `Immutable Audit Trail`  [INFERRED]
  docs/ARCHITECTURE_AND_DATA_MODEL.md → .agents/rules/project-rules.md
- `batches/{batchId} Collection` --implements--> `Product vs. Batch Separation`  [INFERRED]
  docs/ARCHITECTURE_AND_DATA_MODEL.md → .agents/rules/project-rules.md
- `Explicit Platform Non-Goals` --conceptually_related_to--> `Per-Pharmacy Isolation & White-Label Base Model`  [INFERRED]
  docs/BOUNDARIES_AND_COMPLIANCE.md → .agents/rules/project-rules.md
- `Firebase Spark Plan` --conceptually_related_to--> `Firebase Spark Zero-Cost Constraint`  [INFERRED]
  docs/PROJECT_SPEC.md → .agents/rules/project-rules.md
- `Pharmacy Website Platform Project Rules` --references--> `Project Specification (v1.0)`  [EXTRACTED]
  .agents/rules/project-rules.md → docs/PROJECT_SPEC.md

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Atomic Inventory & Audit Trail Flow** — docs_architecture_and_data_model_products, docs_architecture_and_data_model_batches, docs_architecture_and_data_model_sales, docs_architecture_and_data_model_returns, docs_architecture_and_data_model_audit_logs [EXTRACTED 1.00]
- **UP Circular FSDA/OC/2026-27/3208 Compliance Flow** — docs_project_spec_up_circular_fsda_oc_2026_27_3208, docs_architecture_and_data_model_store_config, docs_project_spec_counter_qr_signage, docs_architecture_and_data_model_public_stock_meta, docs_boundaries_and_compliance_doc [EXTRACTED 1.00]
- **Zero-Cost Firebase Spark Architecture** — docs_project_spec_firebase_spark, docs_architecture_and_data_model_indexeddb_snapshot_cache, docs_architecture_and_data_model_public_stock_meta, docs_architecture_and_data_model_public_stock_chunks, docs_deployment_and_handover_json_csv_backup [INFERRED 0.85]

## Communities (13 total, 0 thin omitted)

### Community 0 - "Pharmacy Website Platform Project Rules"
Cohesion: 0.29
Nodes (7): Immutable Audit Trail, Pharmacy Website Platform Project Rules, Product vs. Batch Separation, Per-Pharmacy Isolation & White-Label Base Model, Deployment & Client Handover Checklist, Support & Owner Handover Model, Pharmacy Website Platform README

### Community 1 - "IndexedDB Public Snapshot Cache"
Cohesion: 0.38
Nodes (7): Firebase Spark Zero-Cost Constraint, Client-Side Multi-Field Search, IndexedDB Public Snapshot Cache, public_stock_chunks/{chunkId} Collection, public_stock_meta/current Document, Admin Panel JSON/CSV Data Export Backup, Customer Website (web/)

### Community 2 - "Architecture & Data Model"
Cohesion: 0.80
Nodes (6): audit_logs/{logId} Collection, batches/{batchId} Collection, Architecture & Data Model, products/{productId} Collection, returns/{returnId} Collection, sales/{saleId} Collection

### Community 3 - "Boundaries, Security & Compliance Matrix"
Cohesion: 0.33
Nodes (6): Boundaries, Security & Compliance Matrix, Expired Batch Exclusion & Alerts, Explicit Platform Non-Goals, Rx / Prescription Counter Notice Boundary, Barcode Sales Recording, Open Decision: FEFO Batch Deduction

### Community 4 - "Project Specification (v1.0)"
Cohesion: 0.33
Nodes (7): store_config/public Collection, Per-Pharmacy Onboarding Checklist, Printable Counter QR Signage, Firebase Spark Plan, Open Decision: Public Stock Quantity Visibility, Project Specification (v1.0), UP Circular FSDA/OC/2026-27/3208

### Community 5 - "firestore.rules (Least-Privilege RBAC)"
Cohesion: 0.40
Nodes (6): users/{uid} Collection, firestore.rules (Least-Privilege RBAC), Admin Panel (admin/), Admin Role, Validated POS CSV/Excel Import, Staff Role

### Community 6 - "render.js"
Cohesion: 0.19
Nodes (18): currencyFormatter, dateTimeFormatter, formatInr(), formatTimestamp(), sanitizeCssColor(), sanitizeImageUrl(), buildMedicineCard(), createEl() (+10 more)

### Community 7 - "cache.js"
Cohesion: 0.29
Nodes (14): clampCacheHours(), idbGet(), idbSet(), isFresh(), memoryFallback, openCacheDb(), readCachedState(), syncCatalogData() (+6 more)

### Community 8 - "package.json"
Cohesion: 0.13
Nodes (14): firebase, vite, dependencies, firebase, devDependencies, vite, name, private (+6 more)

### Community 9 - "main.js"
Cohesion: 0.32
Nodes (11): applyFiltersAndRender(), bindEvents(), hydrateView(), loadData(), state, renderCategoryOptions(), showNetworkAlert(), extractCategories() (+3 more)

### Community 10 - "seed_sample.mjs"
Cohesion: 0.39
Nodes (6): __dirname, main(), patchDoc(), resolveAccessToken(), toFirestoreDocument(), toFirestoreValue()

### Community 11 - "Graphify Knowledge Graph Rule"
Cohesion: 0.67
Nodes (3): graphify-out Knowledge Graph Artifacts, Graphify Knowledge Graph Rule, Graphify Pipeline Workflow

## Knowledge Gaps
- **25 isolated node(s):** `__dirname`, `name`, `version`, `private`, `type` (+20 more)
  These have ≤1 connection - possible missing edges or undocumented components.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Project Specification (v1.0)` connect `Project Specification (v1.0)` to `Pharmacy Website Platform Project Rules`, `IndexedDB Public Snapshot Cache`, `Architecture & Data Model`, `Boundaries, Security & Compliance Matrix`, `firestore.rules (Least-Privilege RBAC)`?**
  _High betweenness centrality (0.048) - this node is a cross-community bridge._
- **Why does `Pharmacy Website Platform Project Rules` connect `Pharmacy Website Platform Project Rules` to `IndexedDB Public Snapshot Cache`, `Graphify Knowledge Graph Rule`, `Project Specification (v1.0)`?**
  _High betweenness centrality (0.033) - this node is a cross-community bridge._
- **Why does `syncCatalogData()` connect `cache.js` to `main.js`?**
  _High betweenness centrality (0.023) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `firestore.rules (Least-Privilege RBAC)` (e.g. with `Admin Role` and `Staff Role`) actually correct?**
  _`firestore.rules (Least-Privilege RBAC)` has 3 INFERRED edges - model-reasoned connections that need verification._
- **What connects `__dirname`, `name`, `version` to the rest of the system?**
  _25 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `package.json` be split into smaller, more focused modules?**
  _Cohesion score 0.13333333333333333 - nodes in this community are weakly interconnected._