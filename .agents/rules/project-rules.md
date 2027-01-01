---
trigger: always_on
description: Non-negotiable architectural, security, compliance, and implementation rules for the Pharmacy Website Platform base product.
---

# Pharmacy Website Platform — Project Rules

Every implementation, schema change, UI screen, and deployment script in this repository **must** follow these rules unless explicitly modified by the project owner in `docs/PROJECT_SPEC.md`.

## 1. Core Product & Isolation Model
- **Base Product First:** Build a reusable, white-label base platform—never hard-code a specific pharmacy's name, address, license numbers, logo, colors, or Firebase IDs in common application code.
- **Per-Pharmacy Isolation:** Each deployed pharmacy runs in its own Firebase project (own Firestore, Auth, Hosting) and its own repository. Never introduce a shared multi-tenant backend, central marketplace, or cross-pharmacy data dependency.
- **Configuration-Driven Branding:** Load all pharmacy details, branding, compliance fields, and feature toggles from configuration (`store_config` / environment config). Keep custom client overrides isolated and documented.

## 2. Zero-Cost Architecture (Firebase Spark Compatibility)
- **No Required Paid Firebase Services in Base Path:** Design core features to run on the **Firebase Spark (free) plan** (Cloud Firestore, Firebase Auth, Firebase Hosting).
- **Avoid Cloud Functions & Cloud Storage Dependencies in Default Flow:** Do not require Cloud Functions or Cloud Storage for core catalog search, stock publishing, role enforcement, or storefront rendering. (Optional Blaze enhancements must be gated behind config and never break the Spark baseline.)
- **1–2 Day Cached Public Snapshot:** Never query thousands of individual product documents per customer page load. Serve public catalog/search data from compact chunked snapshot documents cached in the browser (`IndexedDB`) with a configurable 24–48 hour TTL.

## 3. Confirmed Application Scope & Non-Goals
- **Customer Website (`web/`):**
  - Tech stack: **Vite + Vanilla HTML5, Modern CSS, Modular ES JavaScript** (lightweight, fast on slow 2G/3G networks, no heavy SPA runtime).
  - Strictly **browse-only & search-first**: NO customer login, NO cart/checkout, NO online payment gateway, NO delivery/pickup, and NO prescription upload feature.
  - Search must match **any field held by the product** (name, generic name, brand, manufacturer, category, SKU/barcode, pack/composition).
  - **Out-of-stock** products must remain searchable and display an explicit `Out of Stock` status.
  - **Prescription-required (`Rx`)** products must show an `Rx / Prescription Required` badge alongside a clear notice that a valid prescription must be presented at the pharmacy counter.
- **Admin Panel (`admin/`):**
  - Tech stack: **Flutter** (initially targeting Flutter Web, structured cleanly for future Android/iOS builds).
  - Strictly **2 roles**: `staff` (inventory, batches, returns, barcode sales entry, POS CSV/Excel import, stock snapshot publish) and `admin` (all `staff` capabilities + sales history, monthly revenue, financial reports, staff user management, and store/compliance settings).

## 4. Data, Inventory & Audit Integrity
- **Product vs. Batch Separation:** Always store product definitions separately from inventory batches (`batchNumber`, `expiryDate`, `quantity`, `ptr`, `ptc`, purchase details). Never collapse inventory into a single `quantity` field on the product document.
- **Trusted & Atomic Stock Mutations:** Customers must never write to stock or operational collections. All stock deductions (barcode sales, returns, adjustments, imports) must use atomic Firestore transactions/batched writes and validate against non-expired batch stock.
- **Immutable Audit Trail:** Every stock change (addition, barcode sale, POS CSV/Excel import, customer/supplier return, expiry write-off, manual adjustment) must append an entry to `audit_logs`. Security Rules must forbid updating or deleting `audit_logs` from any client.
- **Validated Imports:** CSV/Excel imports from existing billing/POS software or initial stock sheets must validate columns, types, and errors with a dry-run preview before writing to live inventory.

## 5. Security & Privacy Boundaries
- **Least-Privilege Firestore Rules:** Enforce `public` vs `staff` vs `admin` access in `firestore.rules` (not merely in Flutter UI). `staff` accounts must be denied read access to revenue/sales aggregation records restricted to `admin`.
- **No Secrets in Repos or Frontend:** Never commit Firebase service-account keys, private tokens, or admin credentials to Git or frontend bundles.
- **Rule Verification:** Test Firestore Security Rules against both authorized and unauthorized scenarios before shipping rule changes.

## 6. UP Regulatory Compliance (`FSDA/OC/2026-27/3208`)
- Every pharmacy deployment must support displaying:
  - Registered pharmacy name, address, licence holder name, and Form 20/21 numbers.
  - Pharmacist full name, UP Pharmacy Council registration number, and clear photo.
  - Publicly viewable medicine stock list with a visible weekly `Last Updated` timestamp.
  - Billing counter website URL + downloadable/printable scannable QR code signage from the Admin Panel.
  - Configurable `retail` vs `hospital` mode: `hospital` mode **mandates** manufacturer, brand name, generic name, PTR, and PTC; `retail` mode allows toggling pricing/brand disclosures per local Drug Inspector guidance.
- Note: Software features support pharmacy compliance workflows; legal compliance for each jurisdiction must still be verified with local authorities/Drug Inspector before go-live.

## 7. Engineering Discipline & Open Decisions
- **Do Not Silently Assume Unconfirmed Decisions:** Check `docs/PROJECT_SPEC.md` ("Open Decisions Pending Confirmation") before implementing dependent features. Confirm unresolved choices (such as default FEFO batch deduction and public unit-quantity visibility) before coding them.
- **Separate Layers:** Keep UI/presentation separate from Firestore/data-access and business logic. Handle loading, empty, error, and offline/slow-network states explicitly.
- **Keep Docs & Knowledge Graph Current:** Update `docs/` when architectural or scope decisions change, and run `graphify update .` after modifying code files.
