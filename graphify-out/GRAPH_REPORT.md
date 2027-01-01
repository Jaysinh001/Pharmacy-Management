# Graph Report - Pharmacy-Management  (2027-01-01)

## Corpus Check
- 87 files · ~61,311 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 1285 nodes · 1801 edges · 67 communities (56 shown, 11 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 16 edges (avg confidence: 0.89)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `40a3db44`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- inventory_screen.dart
- csv_import_models.dart
- snapshot_qr_screen.dart
- session_controller.dart
- Architecture & Data Model
- motion_primitives.dart
- main.js
- dashboard_screen.dart
- web/package.json
- store_config.dart
- seed_sample.mjs
- seed/package.json
- Sample Firestore & Auth Seeding
- main.dart
- store_settings_screen.dart
- package:flutter/material.dart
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
- audit_log_entry.dart
- inventory_service.dart
- firestore.rules.test.mjs
- sales_service.dart
- batches_expiry_screen.dart
- staff_management_screen.dart
- State
- formatters.dart
- manifest.json
- app_user.dart
- StatelessWidget
- auth_service.dart
- ../models/store_config.dart
- app_theme.dart
- MainActivity.kt
- LaunchImage.imageset/README.md
- file_downloader.dart
- admin/README.md
- return_record.dart
- login_screen.dart
- status_badges.dart
- CustomPainter
- AddBatchDialog
- InventoryScreen
- _ProductBatchesCurtainBody
- _ProductFormDialog
- package:cloud_firestore/cloud_firestore.dart
- firebase_config.dart
- ../models/app_user.dart
- AdminDataStore
- admin_data_store.dart
- store_config_service.dart
- BarcodeSaleScreen

## God Nodes (most connected - your core abstractions)
1. `syncCatalogData()` - 13 edges
2. `AdminDataStore` - 12 edges
3. `loadData()` - 10 edges
4. `applyFiltersAndRender()` - 9 edges
5. `openMedicineDialog()` - 9 edges
6. `Architecture & Data Model` - 9 edges
7. `Project Specification (v1.0)` - 9 edges
8. `firestore.rules (Least-Privilege RBAC)` - 8 edges
9. `bindEvents()` - 7 edges
10. `hydrateView()` - 7 edges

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

## Communities (67 total, 11 thin omitted)

### Community 0 - "inventory_screen.dart"
Cohesion: 0.04
Nodes (55): actor, _addBatch, _barcodeCtrl, _batchNoCtrl, _brandCtrl, build, _catCtrl, compact (+47 more)

### Community 1 - "csv_import_models.dart"
Cohesion: 0.05
Nodes (42): barcode, barcodeCol, batchNumber, batchNumberCol, brandCol, brandName, category, categoryCol (+34 more)

### Community 2 - "snapshot_qr_screen.dart"
Cohesion: 0.07
Nodes (29): build, color, config, _copyUrl, createState, dataStore, dispose, _format (+21 more)

### Community 3 - "session_controller.dart"
Cohesion: 0.08
Nodes (23): StoreConfig, _authService, _authSub, busy, _configService, _configSub, currentUser, dispose (+15 more)

### Community 4 - "Architecture & Data Model"
Cohesion: 0.08
Nodes (42): graphify-out Knowledge Graph Artifacts, Graphify Knowledge Graph Rule, Immutable Audit Trail, Pharmacy Website Platform Project Rules, Product vs. Batch Separation, Firebase Spark Zero-Cost Constraint, Per-Pharmacy Isolation & White-Label Base Model, Graphify Pipeline Workflow (+34 more)

### Community 5 - "motion_primitives.dart"
Cohesion: 0.02
Nodes (94): accentColor, actions, active, _activeIndex, amplitude, _anim, animateEntrance, backgroundColor (+86 more)

### Community 6 - "main.js"
Cohesion: 0.06
Nodes (78): clampCacheHours(), COLD_RETRY_COOLDOWN_MS, evaluateRateLimit(), idbGet(), idbSet(), isFresh(), MAX_MANUAL_REFRESHES_PER_DAY, MAX_MANUAL_REFRESHES_PER_HOUR (+70 more)

### Community 7 - "dashboard_screen.dart"
Cohesion: 0.06
Nodes (32): accent, activeCount, build, _buildContent, caption, color, count, createState (+24 more)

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

### Community 14 - "main.dart"
Cohesion: 0.14
Nodes (14): build, createState, dispose, initError, initState, main, PharmacyAdminApp, _PharmacyAdminAppState (+6 more)

### Community 15 - "store_settings_screen.dart"
Cohesion: 0.06
Nodes (35): _accentColorCtrl, _addressCtrl, _bannerCtrl, build, _cacheHoursCtrl, _configService, createState, dataStore (+27 more)

### Community 16 - "package:flutter/material.dart"
Cohesion: 0.05
Nodes (39): downloadTextFile, false, mimeType, anchor, blob, bytes, downloadTextFile, mimeType (+31 more)

### Community 17 - "reports_audit_screen.dart"
Cohesion: 0.06
Nodes (31): _activeTab, _auditFilter, _auditSearch, build, _buildAuditTab, _buildBackupTab, _buildSalesTab, _buildValuationTab (+23 more)

### Community 18 - "barcode_sale_screen.dart"
Cohesion: 0.04
Nodes (44): _addByBarcode, _addProductToCart, _barcodeCtrl, _barcodeFocus, _billShakeCtrl, build, _cart, _checkout (+36 more)

### Community 19 - "returns_screen.dart"
Cohesion: 0.10
Nodes (21): _amountCtrl, build, createState, dataStore, dispose, _formKey, _historyQuery, _qtyCtrl (+13 more)

### Community 20 - "product.dart"
Cohesion: 0.08
Nodes (24): barcodes, brandName, buildSearchKeywords, category, composition, createdAt, defaultPtc, defaultPtr (+16 more)

### Community 21 - "sale_record.dart"
Cohesion: 0.08
Nodes (24): batchId, batchNumber, createdAt, fromFirestore, fromMap, id, items, lineTotal (+16 more)

### Community 22 - "admin_shell.dart"
Cohesion: 0.06
Nodes (35): adminOnly, _allItems, build, _buildBody, compact, createState, _dataStore, dispose (+27 more)

### Community 23 - "csv_import_screen.dart"
Cohesion: 0.07
Nodes (29): build, _colDropdown, _commitValid, createState, CsvImportScreen, _CsvImportScreenState, dataStore, dispose (+21 more)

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
Cohesion: 0.09
Nodes (21): barcodeBills, billCount, bills, buildDailySalesSeries, buildFullJsonBackup, buildSalesCsv, DailySalesPoint, date (+13 more)

### Community 28 - "snapshot_service.dart"
Cohesion: 0.13
Nodes (14): chunkCount, _db, fromFirestore, maxItemsPerChunk, PublicSnapshotMeta, publishedByName, publishPublicSnapshot, SnapshotService (+6 more)

### Community 29 - ".application"
Cohesion: 0.15
Nodes (10): AppDelegate, RunnerTests, Any, Bool, Flutter, FlutterAppDelegate, UIApplication, UIKit (+2 more)

### Community 30 - "audit_log_entry.dart"
Cohesion: 0.10
Nodes (19): actionType, actorName, actorRole, actorUid, afterQty, AuditLogEntry, batchId, beforeQty (+11 more)

### Community 31 - "inventory_service.dart"
Cohesion: 0.14
Nodes (13): addBatch, adjustOrWriteOffBatch, _auditRef, _batchesRef, _db, deleteProduct, fetchProductBatches, InventoryService (+5 more)

### Community 33 - "sales_service.dart"
Cohesion: 0.17
Nodes (11): Product, CartLineRequest, completeBarcodeSale, _db, overrideBatchId, product, quantity, SalesService (+3 more)

### Community 34 - "batches_expiry_screen.dart"
Cohesion: 0.07
Nodes (29): _adjustBatch, batch, BatchesExpiryScreen, _BatchesExpiryScreenState, build, compact, createState, dataStore (+21 more)

### Community 35 - "staff_management_screen.dart"
Cohesion: 0.13
Nodes (15): adminAllowed, build, capability, createState, currentUser, _openCreateDialog, _PermissionRow, _query (+7 more)

### Community 36 - "State"
Cohesion: 0.14
Nodes (23): AdminShell, _AdminShellState, CurtainReveal, _CurtainRevealState, _DirectionalSlideContainer, _DirectionalSlideContainerState, DrawnUnderline, _DrawnUnderlineState (+15 more)

### Community 37 - "formatters.dart"
Cohesion: 0.18
Nodes (10): csvCell, currency, _dateOnly, _dateTime, Formatters, _inr, _monthKey, package:intl/intl.dart (+2 more)

### Community 38 - "manifest.json"
Cohesion: 0.18
Nodes (10): background_color, description, display, icons, name, orientation, prefer_related_applications, short_name (+2 more)

### Community 39 - "app_user.dart"
Cohesion: 0.12
Nodes (16): active, AppUser, copyWith, createdAt, displayName, email, fromFirestore, isAdmin (+8 more)

### Community 40 - "StatelessWidget"
Cohesion: 0.10
Nodes (20): _GlidingSidebar, _CartLineWidget, _BatchRowCard, _ExpiryStatCard, _AlertRow, _HealthBarRow, _InventoryHealthPanel, _KpiMetricCard (+12 more)

### Community 41 - "auth_service.dart"
Cohesion: 0.17
Nodes (11): _auth, AuthService, authStateChanges, currentFirebaseUser, _db, fetchAndVerifyProfile, signIn, signOut (+3 more)

### Community 42 - "../models/store_config.dart"
Cohesion: 0.13
Nodes (15): buildCounterSignagePdf, label, _parsePdfColor, _pdfStepBadge, QrPdfService, _shade, SignageFormat, _tint (+7 more)

### Community 43 - "app_theme.dart"
Cohesion: 0.07
Nodes (30): AppTheme, borderSubtle, canvas, copyWith, danger, dangerSoft, greyShapeLight, greyShapeMid (+22 more)

### Community 52 - "return_record.dart"
Cohesion: 0.12
Nodes (15): batchId, batchNumber, createdAt, fromFirestore, id, processedByUid, productId, qty (+7 more)

### Community 53 - "login_screen.dart"
Cohesion: 0.14
Nodes (14): build, createState, dispose, _emailCtrl, _formKey, LoginScreen, _LoginScreenState, _obscurePassword (+6 more)

### Community 54 - "status_badges.dart"
Cohesion: 0.11
Nodes (17): breakpoint, build, first, icon, label, ResponsiveFieldRow, second, SectionHeader (+9 more)

### Community 55 - "CustomPainter"
Cohesion: 0.40
Nodes (5): _CornerBracketPainter, _DrawnUnderlinePainter, _GreyShapesPainter, _TickCheckPainter, CustomPainter

### Community 60 - "package:cloud_firestore/cloud_firestore.dart"
Cohesion: 0.22
Nodes (8): createStaffUser, _db, StaffService, streamUsers, updateStaffUser, ../core/firebase_config.dart, package:cloud_firestore/cloud_firestore.dart, package:firebase_auth/firebase_auth.dart

### Community 61 - "firebase_config.dart"
Cohesion: 0.17
Nodes (11): apiKey, appId, authDomain, FirebaseConfig, isConfigured, messagingSenderId, projectId, storageBucket (+3 more)

### Community 62 - "../models/app_user.dart"
Cohesion: 0.25
Nodes (7): _db, processReturn, ReturnsService, streamRecentReturns, ../models/app_user.dart, ../models/inventory_batch.dart, ../models/return_record.dart

### Community 63 - "AdminDataStore"
Cohesion: 0.50
Nodes (4): AdminDataStore, SessionController, SoftShakeController, ChangeNotifier

### Community 64 - "admin_data_store.dart"
Cohesion: 0.07
Nodes (29): batches, batchesReady, _batchSub, computeAlertCount, dispose, _inventoryService, _metaSub, _prodSub (+21 more)

### Community 65 - "store_config_service.dart"
Cohesion: 0.22
Nodes (8): _db, _docRef, fetchPublicConfig, savePublicConfig, StoreConfigService, streamPublicConfig, DocumentReference, FirebaseFirestore

## Knowledge Gaps
- **838 isolated node(s):** `AppTheme`, `canvas`, `surfaceSubtle`, `borderSubtle`, `inkPrimary` (+833 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **11 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AdminDataStore` connect `AdminDataStore` to `admin_data_store.dart`, `inventory_screen.dart`, `batches_expiry_screen.dart`, `snapshot_qr_screen.dart`, `dashboard_screen.dart`, `store_settings_screen.dart`, `reports_audit_screen.dart`, `barcode_sale_screen.dart`, `returns_screen.dart`, `admin_shell.dart`, `csv_import_screen.dart`?**
  _High betweenness centrality (0.019) - this node is a cross-community bridge._
- **Why does `StoreConfig` connect `session_controller.dart` to `store_config.dart`?**
  _High betweenness centrality (0.002) - this node is a cross-community bridge._
- **Why does `StatusTone` connect `status_badges.dart` to `batches_expiry_screen.dart`, `snapshot_qr_screen.dart`, `dashboard_screen.dart`?**
  _High betweenness centrality (0.002) - this node is a cross-community bridge._
- **What connects `AppTheme`, `canvas`, `surfaceSubtle` to the rest of the system?**
  _838 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `inventory_screen.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.03571428571428571 - nodes in this community are weakly interconnected._
- **Should `csv_import_models.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.046511627906976744 - nodes in this community are weakly interconnected._
- **Should `snapshot_qr_screen.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.06896551724137931 - nodes in this community are weakly interconnected._