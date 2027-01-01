# Graph Report - Pharmacy-Management  (2027-01-01)

## Corpus Check
- 81 files · ~42,521 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 913 nodes · 1245 edges · 56 communities (50 shown, 6 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 16 edges (avg confidence: 0.89)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `e889e00b`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- inventory_screen.dart
- csv_import_models.dart
- snapshot_qr_screen.dart
- session_controller.dart
- Architecture & Data Model
- audit_log_entry.dart
- main.js
- cache.js
- web/package.json
- store_config.dart
- seed_sample.mjs
- seed/package.json
- Sample Firestore & Auth Seeding
- app_user.dart
- store_settings_screen.dart
- pharmacy_logic_test.dart
- reports_audit_screen.dart
- barcode_sale_screen.dart
- returns_screen.dart
- product.dart
- sale_record.dart
- admin_shell.dart
- csv_import_screen.dart
- inventory_batch.dart
- tests/package.json
- import_service.dart
- reports_service.dart
- snapshot_service.dart
- .application
- main.dart
- inventory_service.dart
- firestore.rules.test.mjs
- sales_service.dart
- login_screen.dart
- firebase_config.dart
- State
- formatters.dart
- manifest.json
- package:cloud_firestore/cloud_firestore.dart
- ../models/inventory_batch.dart
- auth_service.dart
- ../models/store_config.dart
- batches_expiry_screen.dart
- MainActivity.kt
- LaunchImage.imageset/README.md
- file_downloader.dart
- admin/README.md
- ../models/app_user.dart
- router.js
- package:flutter/material.dart

## God Nodes (most connected - your core abstractions)
1. `AppUser` - 10 edges
2. `syncCatalogData()` - 10 edges
3. `applyFiltersAndRender()` - 9 edges
4. `openMedicineDialog()` - 9 edges
5. `Architecture & Data Model` - 9 edges
6. `Project Specification (v1.0)` - 9 edges
7. `StoreConfig` - 8 edges
8. `firestore.rules (Least-Privilege RBAC)` - 8 edges
9. `hydrateView()` - 7 edges
10. `loadData()` - 7 edges

## Surprising Connections (you probably didn't know these)
- `audit_logs/{logId} Collection` --implements--> `Immutable Audit Trail`  [INFERRED]
  docs/ARCHITECTURE_AND_DATA_MODEL.md → .agents/rules/project-rules.md
- `batches/{batchId} Collection` --implements--> `Product vs. Batch Separation`  [INFERRED]
  docs/ARCHITECTURE_AND_DATA_MODEL.md → .agents/rules/project-rules.md
- `Explicit Platform Non-Goals` --conceptually_related_to--> `Per-Pharmacy Isolation & White-Label Base Model`  [INFERRED]
  docs/BOUNDARIES_AND_COMPLIANCE.md → .agents/rules/project-rules.md
- `Firebase Spark Plan` --conceptually_related_to--> `Firebase Spark Zero-Cost Constraint`  [INFERRED]
  docs/PROJECT_SPEC.md → .agents/rules/project-rules.md
- `IndexedDB Public Snapshot Cache` --rationale_for--> `Firebase Spark Zero-Cost Constraint`  [INFERRED]
  docs/ARCHITECTURE_AND_DATA_MODEL.md → .agents/rules/project-rules.md

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Atomic Inventory & Audit Trail Flow** — docs_architecture_and_data_model_products, docs_architecture_and_data_model_batches, docs_architecture_and_data_model_sales, docs_architecture_and_data_model_returns, docs_architecture_and_data_model_audit_logs [EXTRACTED 1.00]
- **UP Circular FSDA/OC/2026-27/3208 Compliance Flow** — docs_project_spec_up_circular_fsda_oc_2026_27_3208, docs_architecture_and_data_model_store_config, docs_project_spec_counter_qr_signage, docs_architecture_and_data_model_public_stock_meta, docs_boundaries_and_compliance_doc [EXTRACTED 1.00]
- **Zero-Cost Firebase Spark Architecture** — docs_project_spec_firebase_spark, docs_architecture_and_data_model_indexeddb_snapshot_cache, docs_architecture_and_data_model_public_stock_meta, docs_architecture_and_data_model_public_stock_chunks, docs_deployment_and_handover_json_csv_backup [INFERRED 0.85]

## Communities (56 total, 6 thin omitted)

### Community 0 - "inventory_screen.dart"
Cohesion: 0.05
Nodes (41): actor, _addBatch, _barcodeCtrl, _batchNoCtrl, _brandCtrl, build, _catCtrl, _compCtrl (+33 more)

### Community 1 - "csv_import_models.dart"
Cohesion: 0.05
Nodes (39): barcode, barcodeCol, batchNumber, batchNumberCol, brandCol, brandName, category, categoryCol (+31 more)

### Community 2 - "snapshot_qr_screen.dart"
Cohesion: 0.06
Nodes (33): StoreConfig, build, DashboardScreen, highlight, icon, _KpiCard, onTap, storeConfig (+25 more)

### Community 3 - "session_controller.dart"
Cohesion: 0.09
Nodes (22): _authService, _authSub, busy, _configService, _configSub, currentUser, dispose, errorMessage (+14 more)

### Community 4 - "Architecture & Data Model"
Cohesion: 0.08
Nodes (42): graphify-out Knowledge Graph Artifacts, Graphify Knowledge Graph Rule, Immutable Audit Trail, Pharmacy Website Platform Project Rules, Product vs. Batch Separation, Firebase Spark Zero-Cost Constraint, Per-Pharmacy Isolation & White-Label Base Model, Graphify Pipeline Workflow (+34 more)

### Community 5 - "audit_log_entry.dart"
Cohesion: 0.06
Nodes (33): actionType, actorName, actorRole, actorUid, afterQty, AuditLogEntry, batchId, beforeQty (+25 more)

### Community 6 - "main.js"
Cohesion: 0.09
Nodes (48): currencyFormatter, dateTimeFormatter, formatInr(), formatTimestamp(), sanitizeCssColor(), sanitizeImageUrl(), applyFiltersAndRender(), bindEvents() (+40 more)

### Community 7 - "cache.js"
Cohesion: 0.29
Nodes (14): clampCacheHours(), idbGet(), idbSet(), isFresh(), memoryFallback, openCacheDb(), readCachedState(), syncCatalogData() (+6 more)

### Community 8 - "web/package.json"
Cohesion: 0.13
Nodes (14): vite, dependencies, firebase, devDependencies, vite, firebase, name, private (+6 more)

### Community 9 - "store_config.dart"
Cohesion: 0.06
Nodes (33): accentColor, address, bannerText, email, empty, expiryWarningDays, fontPreset, form20Number (+25 more)

### Community 10 - "seed_sample.mjs"
Cohesion: 0.39
Nodes (8): __dirname, ensureAuthUser(), formatMonthKey(), main(), patchDoc(), resolveAccessToken(), toFirestoreDocument(), toFirestoreValue()

### Community 11 - "seed/package.json"
Cohesion: 0.25
Nodes (7): dependencies, google-auth-library, google-auth-library, name, private, type, version

### Community 14 - "app_user.dart"
Cohesion: 0.08
Nodes (25): active, AppUser, copyWith, createdAt, displayName, email, fromFirestore, isAdmin (+17 more)

### Community 15 - "store_settings_screen.dart"
Cohesion: 0.06
Nodes (32): _accentColorCtrl, _addressCtrl, _bannerCtrl, build, _cacheHoursCtrl, _configService, createState, dispose (+24 more)

### Community 16 - "pharmacy_logic_test.dart"
Cohesion: 0.07
Nodes (27): downloadTextFile, false, mimeType, anchor, blob, bytes, downloadTextFile, mimeType (+19 more)

### Community 17 - "reports_audit_screen.dart"
Cohesion: 0.07
Nodes (27): _auditFilter, build, createState, dispose, _error, _exportingBackup, _exportJsonBackup, _exportSalesCsv (+19 more)

### Community 18 - "barcode_sale_screen.dart"
Cohesion: 0.08
Nodes (26): _addByBarcode, _addProductToCart, _barcodeCtrl, _barcodeFocus, BarcodeSaleScreen, _BarcodeSaleScreenState, build, _cart (+18 more)

### Community 19 - "returns_screen.dart"
Cohesion: 0.11
Nodes (19): _amountCtrl, build, createState, dispose, _formKey, _inventoryService, _qtyCtrl, _reasonCtrl (+11 more)

### Community 20 - "product.dart"
Cohesion: 0.08
Nodes (24): barcodes, brandName, buildSearchKeywords, category, composition, createdAt, defaultPtc, defaultPtr (+16 more)

### Community 21 - "sale_record.dart"
Cohesion: 0.08
Nodes (24): batchId, batchNumber, createdAt, fromFirestore, fromMap, id, items, lineTotal (+16 more)

### Community 22 - "admin_shell.dart"
Cohesion: 0.08
Nodes (24): adminOnly, AdminShell, _AdminShellState, _allItems, build, _buildBody, createState, icon (+16 more)

### Community 23 - "csv_import_screen.dart"
Cohesion: 0.09
Nodes (23): ImportColumnMapping, ImportMode, ParsedSpreadsheet, build, _colDropdown, _committing, _commitValid, createState (+15 more)

### Community 24 - "inventory_batch.dart"
Cohesion: 0.09
Nodes (22): batch, BatchAllocation, batchNumber, createdAt, ExpiryBucket, expiryBucketAt, expiryDate, fromFirestore (+14 more)

### Community 25 - "tests/package.json"
Cohesion: 0.17
Nodes (11): @firebase/rules-unit-testing, devDependencies, firebase, @firebase/rules-unit-testing, firebase, name, private, scripts (+3 more)

### Community 26 - "import_service.dart"
Cohesion: 0.11
Nodes (18): autoDetectMapping, _cellToString, commitValidRows, _db, ImportService, _inventoryService, parseBoolHint, _parseCsv (+10 more)

### Community 27 - "reports_service.dart"
Cohesion: 0.12
Nodes (15): barcodeBills, billCount, buildFullJsonBackup, buildSalesCsv, _db, fetchAuditLogs, fetchSalesByMonth, monthKey (+7 more)

### Community 28 - "snapshot_service.dart"
Cohesion: 0.13
Nodes (14): chunkCount, _db, fromFirestore, maxItemsPerChunk, PublicSnapshotMeta, publishedByName, publishPublicSnapshot, SnapshotService (+6 more)

### Community 29 - ".application"
Cohesion: 0.15
Nodes (10): AppDelegate, RunnerTests, Any, Bool, Flutter, FlutterAppDelegate, UIApplication, UIKit (+2 more)

### Community 30 - "main.dart"
Cohesion: 0.13
Nodes (14): build, createState, dispose, initError, initState, main, _session, SessionController (+6 more)

### Community 31 - "inventory_service.dart"
Cohesion: 0.14
Nodes (13): addBatch, adjustOrWriteOffBatch, _auditRef, _batchesRef, _db, deleteProduct, fetchProductBatches, InventoryService (+5 more)

### Community 33 - "sales_service.dart"
Cohesion: 0.15
Nodes (12): Product, CartLineRequest, completeBarcodeSale, _db, overrideBatchId, product, quantity, SalesService (+4 more)

### Community 34 - "login_screen.dart"
Cohesion: 0.17
Nodes (12): build, createState, dispose, _emailCtrl, _formKey, LoginScreen, _LoginScreenState, _obscurePassword (+4 more)

### Community 35 - "firebase_config.dart"
Cohesion: 0.17
Nodes (11): apiKey, appId, authDomain, FirebaseConfig, isConfigured, messagingSenderId, projectId, storageBucket (+3 more)

### Community 36 - "State"
Cohesion: 0.20
Nodes (14): PharmacyAdminApp, _PharmacyAdminAppState, BatchesExpiryScreen, _BatchesExpiryScreenState, AddBatchDialog, _AddBatchDialogState, InventoryScreen, _InventoryScreenState (+6 more)

### Community 37 - "formatters.dart"
Cohesion: 0.18
Nodes (10): csvCell, currency, _dateOnly, _dateTime, Formatters, _inr, _monthKey, package:intl/intl.dart (+2 more)

### Community 38 - "manifest.json"
Cohesion: 0.18
Nodes (10): background_color, description, display, icons, name, orientation, prefer_related_applications, short_name (+2 more)

### Community 39 - "package:cloud_firestore/cloud_firestore.dart"
Cohesion: 0.22
Nodes (8): _db, _docRef, fetchPublicConfig, savePublicConfig, StoreConfigService, streamPublicConfig, DocumentReference, package:cloud_firestore/cloud_firestore.dart

### Community 40 - "../models/inventory_batch.dart"
Cohesion: 0.29
Nodes (6): _db, processReturn, ReturnsService, streamRecentReturns, ../models/inventory_batch.dart, ../models/return_record.dart

### Community 41 - "auth_service.dart"
Cohesion: 0.17
Nodes (11): _auth, AuthService, authStateChanges, currentFirebaseUser, _db, fetchAndVerifyProfile, signIn, signOut (+3 more)

### Community 42 - "../models/store_config.dart"
Cohesion: 0.29
Nodes (6): buildCounterSignagePdf, QrPdfService, dart:typed_data, ../models/store_config.dart, package:pdf/pdf.dart, package:pdf/widgets.dart

### Community 43 - "batches_expiry_screen.dart"
Cohesion: 0.17
Nodes (11): _adjustBatch, build, createState, _filter, _inventoryService, _pickProductAndAddBatch, user, _writeOffExpired (+3 more)

### Community 53 - "../models/app_user.dart"
Cohesion: 0.22
Nodes (8): createStaffUser, _db, StaffService, streamUsers, updateStaffUser, FirebaseFirestore, ../models/app_user.dart, package:firebase_auth/firebase_auth.dart

### Community 54 - "router.js"
Cohesion: 0.50
Nodes (7): applyRouteDom(), closeMobileDrawer(), getCurrentRoute(), initRouter(), normalizeRoute(), ROUTES, updateNavActiveState()

### Community 55 - "package:flutter/material.dart"
Cohesion: 0.40
Nodes (4): AppTheme, light, parseHexColor, package:flutter/material.dart

## Knowledge Gaps
- **574 isolated node(s):** `XCTest`, `AppTheme`, `parseHexColor`, `light`, `mimeType` (+569 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **6 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `StoreConfig` connect `snapshot_qr_screen.dart` to `inventory_screen.dart`, `session_controller.dart`, `store_config.dart`, `store_settings_screen.dart`, `barcode_sale_screen.dart`, `csv_import_screen.dart`?**
  _High betweenness centrality (0.034) - this node is a cross-community bridge._
- **Why does `AppUser` connect `app_user.dart` to `inventory_screen.dart`, `snapshot_qr_screen.dart`, `session_controller.dart`, `batches_expiry_screen.dart`, `barcode_sale_screen.dart`, `returns_screen.dart`, `csv_import_screen.dart`?**
  _High betweenness centrality (0.022) - this node is a cross-community bridge._
- **Why does `Product` connect `sales_service.dart` to `inventory_screen.dart`, `barcode_sale_screen.dart`, `batches_expiry_screen.dart`, `product.dart`?**
  _High betweenness centrality (0.009) - this node is a cross-community bridge._
- **What connects `XCTest`, `AppTheme`, `parseHexColor` to the rest of the system?**
  _574 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `inventory_screen.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.047619047619047616 - nodes in this community are weakly interconnected._
- **Should `csv_import_models.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.05 - nodes in this community are weakly interconnected._
- **Should `snapshot_qr_screen.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.06218487394957983 - nodes in this community are weakly interconnected._