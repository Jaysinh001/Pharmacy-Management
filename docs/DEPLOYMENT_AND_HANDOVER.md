# Deployment, Backup & Client Handover Runbook

## 1. Per-Pharmacy Onboarding & Setup

Because every pharmacy runs in its own isolated Firebase project and repository, repeat this checklist for each new client deployment:

### 1.1 Create Client Repository & Environment Config
1. Fork or instantiate from this base repository into the client pharmacy's dedicated repository.
2. **Customer Website (`web/`):**
   * Copy `web/.env.example` to `web/.env` (never commit `web/.env`) and populate the client's Firebase Web App config (`VITE_FIREBASE_*`).
   * Keep custom branding/text in Firestore `store_config/public` rather than hard-coding client details in `web/src/`.
3. **Admin Panel (`admin/`):**
   * Copy `admin/config/firebase.example.json` to `admin/config/firebase.local.json` (gitignored) and populate `FIREBASE_*` values from the client's Firebase Web App config.
4. **Firebase CLI Config:**
   * Copy `firebase/.firebaserc.example` to `.firebaserc` at the repo root (gitignored) and set `"default": "<CLIENT_FIREBASE_PROJECT_ID>"`.

### 1.2 Provision Client Firebase Project (Spark Free Plan)
Under the pharmacy owner's Google/Firebase account:
1. Create a new Firebase project (remain on the **Spark (Free)** plan).
2. Enable **Cloud Firestore** in the nearest region (e.g., `asia-south1` Mumbai or `asia-south2` Delhi for UP pharmacies).
3. Enable **Firebase Authentication** (`Email/Password` sign-in provider).
4. Initialize **Firebase Hosting**.

### 1.3 Verify Security Rules & Deploy
1. **Run automated Firestore Security Rules tests** (requires Java JDK 11+ and `firebase/tests` deps):
   ```bash
   cd firebase/tests && npm install && npm test
   ```
   Confirm all public, inactive-user, `staff`, `admin`, immutability, and hospital-mode schema checks pass.
2. **Deploy rules, indexes, and auth configuration:**
   ```bash
   npx -y firebase-tools@latest deploy --only firestore,auth --project <CLIENT_PROJECT_ID>
   ```
3. **Bootstrap Initial Admin & Store Config:**
   * Create the owner's `admin` user in **Firebase Console → Authentication** (or via `firebase/seed/seed_sample.mjs` for staging/demo environments) and create `users/{uid}` with `role: "admin"`, `active: true`.
   * Sign into the Admin Panel (`admin/`) as the `admin` user and complete **Store & Compliance** (`store_config/public`): registered name, address, licence holder name, Form 20 & Form 21 numbers, pharmacist full name + UPPC reg. no. + portrait photo (`< 100 KB` compressed WebP or static asset), `storeMode` (`retail` or `hospital`), `snapshotCacheHours` (default `24`), and `returnPolicyText`.
4. **Build & Deploy Apps:**
   * Customer Website (`web/`):
     ```bash
     cd web && npm install && npm run build
     cd .. && npx -y firebase-tools@latest deploy --only hosting --project <CLIENT_PROJECT_ID>
     ```
   * Admin Panel (`admin/`):
     ```bash
     cd admin && flutter pub get && flutter build web --dart-define-from-file=config/firebase.local.json
     ```
     Deploy `admin/build/web` to a separate Hosting site/target (recommended, e.g., `<client-id>-admin.web.app`) or dedicated internal URL.
5. **Custom Domain (Optional, Client-Paid):**
   * Default URL is `https://<CLIENT_PROJECT_ID>.web.app`. If the owner purchases a custom domain, map it in **Firebase Hosting → Add custom domain** and verify SSL provisioning.

### 1.4 Initial Stock & UP Circular `FSDA/OC/2026-27/3208` Verification
1. Upload the pharmacy's opening stock sheet in **Admin Panel → CSV / Excel Import**, inspect the **Dry-Run Validation Preview**, and commit valid rows.
2. Click **Publish Public Stock Snapshot Now** in **Snapshot & QR**.
3. Print/save the A4 **Counter QR Signage PDF** from **Snapshot & QR** and place it visibly at the billing counter.
4. Scan the printed QR code on a mobile phone over cellular data to verify:
   * Instant loading & search across product name, generic salt, brand, manufacturer, category, pack, and barcode.
   * Exact unit stock visibility, `Out of Stock` badge when `0`, and `Rx / Prescription Required` counter warning.
   * Pharmacy Form 20/21 numbers, pharmacist name + UPPC reg. no. + photo, `Last Updated` timestamp, and return policy.
   * Local Drug Inspector guidance confirmation for `retail` vs `hospital` field disclosures.

---

## 2. Backup & Restore Runbook (Spark Tier)

Because the Firebase **Spark** plan does not include automated GCP `gcloud firestore export` (which requires Blaze + Cloud Storage), use the Admin Panel's built-in **Local Backup Export**:

### 2.1 Weekly Backup Procedure
1. Sign in as `admin` → **Reports & Backup → Local Backup Export**.
2. Click **Download Full JSON Backup** (exports `store_config`, `products`, `batches`, `sales`, `returns`, and `audit_logs`).
3. Also export monthly sales CSVs from **Monthly Revenue & Sales → Export Month CSV** for accounting.
4. Store the downloaded JSON/CSV files in at least two safe locations (e.g., pharmacy billing PC + encrypted Google Drive/USB drive).

### 2.2 Restore Procedure
1. Obtain a temporary **Firebase Service Account JSON key** from **Firebase Console → Project Settings → Service accounts** (delete the key after restore, never commit it).
2. Restore collections (`store_config/public`, `users`, `products`, `batches`, `sales`, `returns`, `audit_logs`) using `GOOGLE_APPLICATION_CREDENTIALS=/path/to/key.json` and a Firestore Admin restore script (following the Firestore REST/Admin SDK pattern in `firebase/seed/seed_sample.mjs`), then click **Publish Public Stock Snapshot Now** in the Admin Panel to regenerate `public_stock_meta` and `public_stock_chunks`.
3. Optional Upgrade: If the owner upgrades to **Blaze**, scheduled exports (`gcloud firestore export gs://<bucket>`) can be enabled without code changes.

---

## 3. Weekly Operational & Compliance Routine

1. **Before Opening / Weekly:**
   * Review **Batches & Expiry** (`Expired`, `≤ 30 Days`, `31–60 Days`, `61–90 Days`).
   * Write off expired batches via **Write Off** (excluded automatically from sellable stock and recorded in `audit_logs`).
2. **After Stock Receipts or POS Imports:**
   * Click **Publish Public Stock Snapshot Now** so the customer website's `Last Updated` timestamp stays current (at least weekly per UP Circular `FSDA/OC/2026-27/3208`).

---

## 4. Incident Response & Access Revocation

If a staff device is lost or an account is suspected compromised:
1. Sign in as `admin` → **Staff & Roles** → toggle the user's `Active` switch **OFF** (immediately blocks all Firestore reads/writes via `firestore.rules` `isActiveUser()`).
2. In **Firebase Console → Authentication → Users**, **Disable** or delete the Firebase Auth account to invalidate refresh tokens.
3. Review **Reports & Backup → Audit Logs** for any unauthorized stock adjustments, returns, or sales.
4. **Support Terms:** Free bug-fix & configuration support for **Year 1**; paid support agreement after **Year 1**.
