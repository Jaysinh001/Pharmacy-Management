# Sample Firestore & Auth Seeding

Seeds comprehensive dummy pharmacy data into `pharmacy-base-template`:
- **2 users** in Firebase Auth + Firestore `users/{uid}`: **1 `admin`** (`admin@arogyasevapharmacy.example`) and **1 `staff`** (`staff@arogyasevapharmacy.example`).
- **`store_config/public`** configured with UP Circular `FSDA/OC/2026-27/3208` details.
- **26 real Indian medicines** in `products` and `batches` (including multi-batch FEFO, expired, <= 30/60/90-day expiry alerts, and 2 out-of-stock medicines).
- Sample **`sales`**, **`returns`**, and **`audit_logs`**.
- **`public_stock_meta/current`** and **`public_stock_chunks/chunk_0`** for the Customer Website (`web/`).
- Includes [sample_stock_import.csv](sample_stock_import.csv) to test the Admin Panel CSV/Excel dry-run importer.

## Usage

Install dependencies once:
```bash
cd firebase/seed && npm install
```

Run against the live Firebase project (using a service account key or OAuth access token):
```bash
SEED_ADMIN_PASSWORD='<choose-admin-password>' \
SEED_STAFF_PASSWORD='<choose-staff-password>' \
GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json \
node firebase/seed/seed_sample.mjs
```
Or with a short-lived OAuth2 access token (`gcloud auth print-access-token`):
```bash
SEED_ADMIN_PASSWORD='<choose-admin-password>' \
SEED_STAFF_PASSWORD='<choose-staff-password>' \
FIRESTORE_ACCESS_TOKEN="$(gcloud auth print-access-token)" \
node firebase/seed/seed_sample.mjs
```
If `SEED_ADMIN_PASSWORD` / `SEED_STAFF_PASSWORD` are omitted, strong random passwords are generated at runtime and printed once to stdout.

> Never commit service-account JSON keys, tokens, or real passwords to Git.
