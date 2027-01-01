# Pharmacy Website Platform (Base Product)

Reusable, white-label pharmacy website and inventory management platform built for independent single-pharmacy deployments on Firebase's free **Spark** tier, with built-in support for **UP Circular `FSDA/OC/2026-27/3208`**.

## Core Architecture
* **Customer Website (`web/` — planned):** Lightweight, search-first, browse-only catalog built with **Vite + Vanilla HTML5, Modern CSS, and Modular JS** (no customer login, cart, payments, delivery, or prescription upload). Uses a 1–2 day `IndexedDB` cache over compact Firestore snapshot chunks to minimize reads.
* **Admin Panel (`admin/` — planned):** Responsive **Flutter** application (Web first, mobile-ready) with two rule-enforced roles (`staff` and `admin`), hardware/camera barcode sales, validated POS CSV/Excel import, batch/expiry tracking, returns, immutable audit logs, and printable QR counter signage.
* **Backend (`firebase/` — planned):** Per-pharmacy isolated **Cloud Firestore**, **Firebase Auth**, and **Firebase Hosting** (Spark-compatible; no required Cloud Functions or Cloud Storage).

## Documentation & Rules
* **Project Rules (always enforced):** [project-rules.md](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/.agents/rules/project-rules.md)
* **Project Specification & Open Decisions:** [PROJECT_SPEC.md](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/docs/PROJECT_SPEC.md)
* **Boundaries, RBAC & UP Compliance:** [BOUNDARIES_AND_COMPLIANCE.md](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/docs/BOUNDARIES_AND_COMPLIANCE.md)
* **Architecture & Data Model:** [ARCHITECTURE_AND_DATA_MODEL.md](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/docs/ARCHITECTURE_AND_DATA_MODEL.md)
* **Deployment & Client Handover:** [DEPLOYMENT_AND_HANDOVER.md](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/docs/DEPLOYMENT_AND_HANDOVER.md)
