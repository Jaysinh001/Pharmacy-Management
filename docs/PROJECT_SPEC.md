# Pharmacy Website Platform — Project Specification

> **Document status:** Active Baseline (v1.0)
> **Purpose:** Single source of truth for project vision, confirmed scope, non-negotiable engineering boundaries, UP compliance requirements, and pending confirmations.

---

## 1. Project Vision

Build a reusable, lightweight, white-label pharmacy website and management platform that can be configured and deployed independently for multiple pharmacies while sharing a unified core codebase.

**Core principle:** *Build once, customize via configuration, and deploy separately.*

This repository contains the **base product**. Individual pharmacy deployments must be instantiated from this base into their own isolated repository and Firebase project.

---

## 2. Deployment, Ownership & Support Model

* **Independent Client Firebase Projects:** Every pharmacy uses its own Firebase project (Cloud Firestore, Firebase Authentication, Firebase Hosting) under the pharmacy owner's Google/Firebase account.
* **No Shared Infrastructure:** There is **no** shared Firebase project, shared operational database, central customer database, or multi-pharmacy marketplace.
* **Separate Client Repositories:** Each pharmacy deployment maintains its own repository synced from this base product, with client-specific differences kept in configuration rather than ad-hoc forks of core features.
* **Hosting Strategy:**
  * Default: **Firebase Hosting** (`*.web.app` / `*.firebaseapp.com`) for zero infrastructure cost.
  * Optional: Custom domain mapping (or client-paid hosting) when the pharmacy owner chooses to pay for a domain/custom hosting.
* **Support & Operational Handover:**
  * Backup, restore, and monitoring procedures are **handed over to the pharmacy owner** using documented runbooks.
  * Support terms: **Free support for Year 1**; **paid support after Year 1**.

---

## 3. Applications & Technology Stack

| Component | Technology | Rationale |
| :--- | :--- | :--- |
| **Customer Website** (`web/`) | **Vite + Vanilla HTML5, Modern CSS, Modular ES JS** | Ultra-lightweight payload for slow 2G/3G networks, zero framework bloat, strong SEO, modern responsive UI, `IndexedDB` caching. |
| **Admin Panel** (`admin/`) | **Flutter** (Web primary, mobile-ready architecture) | Single codebase targeting responsive Flutter Web with clean separation for future Android/iOS builds. |
| **Database** | **Cloud Firestore** | Free tier on Firebase Spark (50K reads / 20K writes / 20K deletes per day, 1 GiB storage). |
| **Authentication** | **Firebase Authentication** | Email/password login for `staff` and `admin` roles only. No customer login. |
| **Hosting** | **Firebase Hosting** | Fast global CDN, free Spark tier, optional custom domain support. |

### Zero-Cost (Firebase Spark) Design Constraint
New Firebase projects on the **Spark (Free)** plan include Firestore, Authentication, and Hosting, whereas **Cloud Functions** and **Cloud Storage** require the pay-as-you-go Blaze plan. Therefore, the base platform **must not depend on Cloud Functions or Cloud Storage** for any core workflow:
* Public stock snapshots are compiled by the Admin Panel into compact chunked Firestore documents (`public_stock_chunks`) and cached in the visitor's browser (`IndexedDB`) for **24–48 hours (1–2 days)**.
* Pharmacist photos and store logos are kept lightweight (static optimized WebP assets in Hosting or compressed `< 100 KB` payloads in store config).
* Role enforcement (`staff` vs `admin`) uses a Firestore Security Rules-protected `users/{uid}` collection rather than Cloud Function custom claims.

---

## 4. Confirmed Feature Scope

### 4.1 Customer Website (Browse-Only & Search-First)
* **No Customer Accounts or Transactions:** Browse-only catalog. No customer login, no shopping cart, no checkout, no online payment gateway, no delivery or pickup scheduling, and no prescription upload.
* **Search-First UX:** Customers search immediately rather than scrolling through thousands of products. Search matches **any field held by the product** (product name, generic name, brand name, manufacturer, category, SKU/barcode, composition/pack size).
* **Stock Visibility:** Out-of-stock medicines remain searchable and display a clear **`Out of Stock`** badge.
* **Prescription Tagging & Notice:** Medicines requiring a prescription display an **`Rx / Prescription Required`** badge plus a prominent website warning that tagged medicines require a valid prescription at the billing counter.
* **Store & Compliance Pages:** Pharmacy details, licence credentials, pharmacist profile & photo, visible weekly stock-list timestamp, and configurable return policy.

### 4.2 Admin Panel (2 Roles: `staff` & `admin`)
* **`staff` role:**
  * Product and category management (including `requiresPrescription`, PTR, PTC, generic/brand/manufacturer).
  * Batch and inventory management (batch number, expiry date, purchase details, quantities).
  * **Barcode sales recording** (hardware USB/Bluetooth scanner keyboard-wedge support + optional camera scan).
  * **POS / Billing CSV/Excel import** with column mapping, row validation, error reporting, and preview.
  * **Expiry alerts** (configurable warning thresholds + expired batch tracking/write-off).
  * **Returns management** (customer returns and supplier/distributor returns).
  * Publishing/refreshing the public weekly stock snapshot and printing/downloading the **Counter QR Signage**.
* **`admin` role:**
  * All `staff` capabilities.
  * **Sales history & monthly revenue** dashboards and reports (strictly hidden and rule-blocked from `staff`).
  * Audit log inspection across all inventory, sales, return, and import actions.
  * Staff account/role management and white-label store/compliance settings.

---

## 5. White-Label & Customization Rules

Each pharmacy configures:
* Pharmacy registered name, address, contact details, and hours.
* Store mode: `retail` vs `hospital` (controls mandatory UP disclosure fields).
* Logo, favicon, brand color palette, supported typography, and homepage notice/banners.
* Licence details (licence holder, Form 20/21 numbers) and pharmacist credentials (full name, UP Pharmacy Council registration number, clear photo).
* Return policy text and public cache TTL (default 1–2 days).
* Custom domain or default Firebase Hosting URL.

**Rule:** Reusable UI and business logic stay in common modules; client-specific values live exclusively in configuration.

---

## 6. UP Regulatory Compliance (`FSDA/OC/2026-27/3208`)

The platform provides built-in fields and workflows for Uttar Pradesh Circular **FSDA/OC/2026-27/3208**:

| Requirement | Retail Medical Stores | Hospital / In-Patient Pharmacies | Platform Support |
| :--- | :--- | :--- | :--- |
| **Pharmacy & Licence Details** | Registered name, address, licence holder name, Form 20/21 numbers | Same | Stored in `store_config/public`; displayed prominently on website footer/info & compliance page |
| **Pharmacist Credentials** | Full name, UP Pharmacy Council reg. no., clear photo | Same | Stored in `store_config/public`; displayed on compliance/about section |
| **Medicine Stock List** | Publicly viewable inventory list, updated weekly with visible timestamp | Same | Public searchable catalog powered by published snapshot with visible `Last Updated` timestamp |
| **Counter Signage** | Website URL + scannable QR code at billing counter | Same | Built-in Admin QR Signage generator exporting printable A4/A5 counter card |
| **Pricing & Brand Disclosures** | Generally not required (confirm with local Drug Inspector) | **Mandatory:** manufacturer, brand name, generic name, PTR, PTC | `hospital` mode enforces & displays all 5 fields; `retail` mode makes them configurable toggles |

*Disclaimer: This document is an engineering specification, not legal advice. Every pharmacy deployment must verify exact regulatory interpretation with its local Drug Inspector prior to launch.*

---

## 7. Open Decisions Pending Final Confirmation

Do **not** silently assume the following before implementing dependent inventory deduction or snapshot formatting code:

1. **Default Batch Deduction Rule on Barcode Sale:**
   * *Recommendation:* Automatically deduct from the earliest-expiring non-expired batch (**FEFO — First-Expired, First-Out**) by default, with a manual batch-override option for staff.
   * *Status:* Pending owner confirmation.
2. **Public Stock Quantity Display:**
   * *Recommendation:* Make this a per-pharmacy toggle in `store_config` (`status_only`: `In Stock` / `Out of Stock` vs. `exact_quantity`: e.g. `24 units`), defaulting to `status_only` unless required otherwise by the local Drug Inspector.
   * *Status:* Pending owner confirmation.

---

## 8. Working Agreement for Development

1. Follow `.agents/rules/project-rules.md` and this document for every implementation.
2. Distinguish **confirmed requirements** from **recommendations** and **open decisions**.
3. Explain material architecture, security, or Spark-quota trade-offs briefly before irreversible choices.
4. Keep responses, schemas, and code concise, modular, and maintainable.
5. Update `docs/` whenever an important decision changes.
