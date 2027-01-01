# Architecture & Data Model

## 1. System Architecture (Spark-Compatible)

```text
┌────────────────────────────────────────────────────────────────────┐
│                    Pharmacy Firebase Project                       │
│  ┌──────────────────────┐  ┌────────────────────────────────────┐  │
│  │ Firebase Hosting     │  │ Cloud Firestore (Spark Free Tier)  │  │
│  │ - Customer Web (Vite)│  │ - store_config/public              │  │
│  │ - Admin Web (Flutter)│  │ - public_stock_meta & chunks       │  │
│  └──────────┬───────────┘  │ - users, products, batches         │  │
│             │              │ - sales, returns, audit_logs       │  │
│             │              └──────────────┬─────────────────────┘  │
│             │                             │                        │
│  ┌──────────┴───────────┐                 │                        │
│  │ Firebase Auth        │─────────────────┘                        │
│  │ (staff / admin only) │                                          │
│  └──────────────────────┘                                          │
└────────────────────────────────────────────────────────────────────┘
         ▲                                           ▲
         │ 1–2 reads on cache miss                   │ Authenticated R/W
         │ (cached 24–48h in IndexedDB)              │ (role-gated by Rules)
┌────────┴─────────────┐                  ┌──────────┴─────────────┐
│ Customer Browser     │                  │ Admin Panel (Flutter)  │
│ - Search-first UI    │                  │ - Barcode POS sales    │
│ - Offline/2G cache   │                  │ - CSV/Excel import     │
│ - UP Compliance view │                  │ - Batch & expiry mgmt  │
└──────────────────────┘                  │ - Snapshot publisher   │
                                          │ - Revenue (admin only) │
                                          └────────────────────────┘
```

### Why This Meets the Zero-Cost Requirement
* **No Cloud Functions:** Snapshot compilation, batch aggregation, and atomic sale/import writes run in trusted authenticated Admin/Staff sessions backed by Firestore transactions and Security Rules.
* **No Cloud Storage:** Branding assets (logo, favicon, pharmacist photo) are deployed as optimized static WebP assets in Firebase Hosting (or `< 100 KB` compressed payloads when edited via config), avoiding Blaze-only Storage buckets.
* **1–2 Day Client Caching (`IndexedDB`):**
  1. On first visit (or when `cachedAt + ttlHours` > 24–48h expires), the website reads `public_stock_meta/current` (1 read).
  2. If `snapshotVersion` differs from the local `IndexedDB` version, it fetches `public_stock_chunks/chunk_0..N` (typically 1–2 reads for ~3,000–6,000 compact medicine records).
  3. Within the 24–48h cache window, repeat searches and page reloads consume **0 Firestore reads**.

---

## 2. Proposed Firestore Collections

> **Note:** Exact field types and indexes must remain aligned with `docs/PROJECT_SPEC.md` open decisions before implementing dependent features.

### `store_config/public` (1 document)
* `pharmacyName`, `registeredName`, `address`, `phone`, `email`
* `licenceHolderName`, `form20Number`, `form21Number`
* `pharmacist`: `{ name, registrationNumber, photoUrlOrData }`
* `storeMode`: `'retail' | 'hospital'`
* `retailShowPricing`: `boolean`
* `publicShowExactQty`: `boolean` *(pending confirmation — see `PROJECT_SPEC.md` §7)*
* `snapshotCacheHours`: `number` (default `24` or `48`)
* `returnPolicyText`: `string`
* `theme`: `{ primaryColor, accentColor, logoUrl, fontPreset }`
* `updatedAt`: `timestamp`

### `users/{uid}`
* `email`, `displayName`
* `role`: `'staff' | 'admin'`
* `active`: `boolean`
* `createdAt`, `updatedAt`

### `products/{productId}`
* `name`, `genericName`, `brandName`, `manufacturer`, `category`
* `packSize`, `composition`, `barcode` (string / array of barcodes)
* `requiresPrescription`: `boolean`
* `defaultPtr`: `number`, `defaultPtc`: `number`
* `totalSellableStock`: `number` *(maintained transactionally from non-expired active batches)*
* `isActive`: `boolean`
* `searchKeywords`: `string` *(normalized lowercase summary for admin lookup)*
* `createdAt`, `updatedAt`

### `batches/{batchId}`
* `productId`: `string`
* `batchNumber`: `string`
* `expiryDate`: `timestamp`
* `quantity`: `number` *(>= 0)*
* `purchasePrice`, `ptr`, `ptc`: `number`
* `supplierName`: `string`
* `status`: `'active' | 'depleted' | 'expired' | 'returned'`
* `createdAt`, `updatedAt`

### `sales/{saleId}` *(Admin-only read; Staff & Admin create)*
* `saleNumber`: `string`
* `source`: `'barcode_scan' | 'pos_import'`
* `items`: `Array<{ productId, productName, batchId, batchNumber, qty, unitPtc, lineTotal }>`
* `totalAmount`: `number`
* `soldByUid`, `soldByName`, `soldByRole`
* `createdAt`: `timestamp`
* `monthKey`: `string` (`YYYY-MM`, for fast monthly revenue aggregation without scanning all history)

### `returns/{returnId}`
* `returnType`: `'customer_return' | 'supplier_return'`
* `productId`, `batchId`, `batchNumber`, `qty`
* `restocked`: `boolean` *(false if damaged/expired)*
* `reason`: `string`
* `refundOrCreditAmount`: `number`
* `processedByUid`, `createdAt`

### `audit_logs/{logId}` *(Append-only; no client update/delete)*
* `actionType`: `'stock_add' | 'barcode_sale' | 'pos_import' | 'customer_return' | 'supplier_return' | 'expiry_writeoff' | 'manual_adjustment' | 'snapshot_publish'`
* `actorUid`, `actorName`, `actorRole`
* `productId`, `batchId` *(nullable for snapshot publish)*
* `quantityDelta`, `beforeQty`, `afterQty`
* `reason`, `referenceId`
* `createdAt`: `timestamp`

### `public_stock_meta/current` & `public_stock_chunks/{chunkId}`
* **`public_stock_meta/current`**: `{ version, updatedAt, chunkCount, totalProducts, storeMode }`
* **`public_stock_chunks/chunk_0..N`**: `{ items: Array<CompactPublicMedicine> }`
  * Compact fields per item (abbreviated keys optional to fit maximum items per 1 MiB doc):
    * `id`, `name`, `generic`, `brand`, `manufacturer`, `category`, `barcode`, `pack`
    * `rx` (`boolean` — Prescription Required)
    * `inStock` (`boolean` — `totalSellableStock > 0`)
    * `qty` *(optional, omitted unless configured)*
    * `ptr`, `ptc` *(always included in `hospital` mode; optional in `retail` mode)*

---

## 3. Public Search & Performance Design

* **Zero-Scroll Search-First UI:** Above-the-fold search input with instant debounce (`~100ms`), optional filters (`In Stock Only`, `Rx Required`, `Category`), and clean result cards.
* **Client-Side Multi-Field Matching:** Tokenized case-insensitive matching across `name`, `generic`, `brand`, `manufacturer`, `category`, `pack`, and `barcode` so partial queries (e.g., `"para 500"`, `"cipla"`, `"azithro"`) work instantaneously on thousands of products.
* **Low-Bandwidth Targets:**
  * Initial Customer Website shell target: `< 80 KB` gzipped (HTML + CSS + JS).
  * Show clear loading skeleton on initial cache warm, offline fallback message if never cached, and `"Stock List Last Updated: <Date & Time>"` header at all times.

---

## 4. Planned Repository Structure

```text
Pharmacy-Management/
├── .agents/
│   ├── rules/
│   │   ├── graphify.md              # Knowledge-graph workflow rules
│   │   └── project-rules.md         # Non-negotiable project rules (always_on)
│   └── workflows/
├── docs/
│   ├── PROJECT_SPEC.md              # Canonical scope, decisions & vision
│   ├── BOUNDARIES_AND_COMPLIANCE.md # Non-goals, RBAC matrix & UP circular
│   ├── ARCHITECTURE_AND_DATA_MODEL.md
│   └── DEPLOYMENT_AND_HANDOVER.md   # Onboarding, Spark setup & support handover
├── firebase/                        # Shared rules, indexes & Firebase templates
│   ├── firestore.rules
│   ├── firestore.indexes.json
│   └── firebase.json.template
├── web/                             # Customer website (Vite + Vanilla HTML/CSS/JS)
├── admin/                           # Admin panel (Flutter Web / future mobile)
├── config/                          # Pharmacy config schema & example templates
├── .gitignore
└── README.md
```
