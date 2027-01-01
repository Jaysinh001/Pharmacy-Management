# Pharmacy Website Platform (Base Product)

Reusable, white-label pharmacy website and inventory management platform built for independent single-pharmacy deployments on Firebase's free **Spark** tier, with built-in support for **UP Circular `FSDA/OC/2026-27/3208`**.

## Core Components
* **Customer Website ([web/](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/web/index.html)):** Lightweight (~46 KB gzipped shell), search-first, browse-only catalog built with **Vite + Vanilla HTML5, Modern CSS, and Modular ES JS** (no customer login, cart, payments, delivery, or prescription upload). Uses `firebase/firestore/lite` and a 24–48h `IndexedDB` cache over compact Firestore snapshot chunks.
* **Admin Panel ([admin/](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/admin/pubspec.yaml)):** Responsive **Flutter** application (Web primary, mobile-ready Android/iOS structure) with two rule-enforced roles (`staff` and `admin`), keyboard-wedge/camera barcode sales with FEFO + manual override, validated CSV/Excel dry-run import, 30/60/90-day batch/expiry tracking, returns, immutable `audit_logs`, monthly revenue & JSON/CSV backup export, and printable A4 Counter QR Signage PDFs.
* **Backend & Security ([firebase/](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/firebase/firestore.rules)):** Per-pharmacy isolated **Cloud Firestore**, **Firebase Auth**, **Firebase Hosting**, automated `firestore.rules` emulator tests ([firebase/tests/](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/firebase/tests/firestore.rules.test.mjs)), and sample data seeder ([firebase/seed/](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/firebase/seed/seed_sample.mjs)).

## Quick Test & Build Commands
* **Customer Website (`web/`):**
  ```bash
  cd web && npm install && node --test test/search.test.mjs && npm run build
  ```
* **Admin Panel (`admin/`):**
  ```bash
  cd admin && flutter pub get && flutter analyze && flutter test
  flutter build web --dart-define-from-file=config/firebase.local.json
  ```
* **Firestore Security Rules Emulator Tests (`firebase/tests/`, requires Java JDK 11+):**
  ```bash
  cd firebase/tests && npm install && npm test
  ```

## Documentation & Rules
* **Project Rules (always enforced):** [project-rules.md](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/.agents/rules/project-rules.md)
* **Project Specification & Decisions:** [PROJECT_SPEC.md](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/docs/PROJECT_SPEC.md)
* **Boundaries, RBAC & UP Compliance:** [BOUNDARIES_AND_COMPLIANCE.md](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/docs/BOUNDARIES_AND_COMPLIANCE.md)
* **Architecture & Data Model:** [ARCHITECTURE_AND_DATA_MODEL.md](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/docs/ARCHITECTURE_AND_DATA_MODEL.md)
* **Deployment, Backup & Client Handover Runbook:** [DEPLOYMENT_AND_HANDOVER.md](file:///Users/dhyeydeveloper/Downloads/Pharmacy-Management/docs/DEPLOYMENT_AND_HANDOVER.md)
