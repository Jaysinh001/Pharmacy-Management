# Boundaries, Security & Compliance Matrix

## 1. Explicit Non-Goals (Out of Scope)

Unless explicitly approved as a new requirement and assessed for security, Spark cost, and compliance impact, do **not** build:
* A shared multi-tenant Firebase backend across multiple pharmacies.
* A central marketplace listing or comparing multiple pharmacies.
* Cross-pharmacy stock visibility or order routing.
* Customer authentication, user profiles, or saved customer health records.
* Shopping cart, online checkout, delivery tracking, or pickup scheduling.
* Online payment gateway integrations.
* Customer prescription upload or online prescription approval workflows.
* Real-time automated ERP/POS webhooks (POS integration is via validated CSV/Excel import).
* Complex microservices or Cloud Functions-dependent core pipelines.

---

## 2. Role & Access Boundary Matrix

| Resource / Action | Public Visitor (Unauthenticated) | `staff` (Authenticated) | `admin` (Authenticated) |
| :--- | :--- | :--- | :--- |
| Read `store_config/public` | Allow | Allow | Allow |
| Write `store_config/public` | Deny | Deny | Allow |
| Read `public_stock_meta` & `public_stock_chunks` | Allow | Allow | Allow |
| Write `public_stock_meta` & `public_stock_chunks` | Deny | Allow | Allow |
| Read/Write `products` & `batches` | Deny | Allow | Allow |
| Create `sales` (barcode scan / POS import) | Deny | Allow | Allow |
| Read `sales` & monthly revenue summaries | Deny | **Deny** | Allow |
| Update / Delete `sales` | Deny | Deny | Deny *(use returns/adjustments)* |
| Read/Create `returns` | Deny | Allow | Allow |
| Append `audit_logs` | Deny | Allow | Allow |
| Read `audit_logs` | Deny | Deny *(or scoped to own recent actions if needed)* | Allow |
| Update / Delete `audit_logs` | **Deny** | **Deny** | **Deny** |
| Read own `users/{uid}` profile | Deny | Allow (`uid == auth.uid`) | Allow |
| Create / Update `users/{uid}` roles | Deny | Deny | Allow |

### Security Implementation Rules
1. **No UI-Only Security:** Every restriction above must be enforced in `firestore.rules`.
2. **Role Lookup Helper:** `firestore.rules` must verify `request.auth != null` and read `users/$(request.auth.uid).role` (`'staff'` or `'admin'`) and `active == true`.
3. **Immutable History:** Neither `staff` nor `admin` may edit or delete `audit_logs` from client apps; corrections must create new adjustment/return entries.
4. **No Public Operational Reads:** Public visitors read **only** `store_config/public`, `public_stock_meta/current`, and `public_stock_chunks/*`—never raw `products`, `batches`, `sales`, `returns`, `users`, or `audit_logs`.
5. **Credential Hygiene:** Never commit `firebase-adminsdk` JSON files, API secrets, or client-specific `.firebaserc` overrides containing private info into the shared base repository.

---

## 3. Medicine & Pharmacy Workflow Boundaries

* **Prescription Flag (`requiresPrescription`):**
  * Clearly tagged on both Admin Panel and Customer Website.
  * Website displays an explicit counter notice: *"Prescription Required: This medicine can only be dispensed at the pharmacy counter upon presenting a valid medical prescription."*
  * **No prescription upload:** The platform never collects, stores, or auto-approves customer prescription images.
* **Expiry Safety:**
  * Expired batches (`expiryDate <= today`) must be flagged in Admin expiry alerts and **excluded** from sellable stock totals in both barcode sales and the public stock snapshot.
* **Auditability:**
  * Every stock-affecting operation records `actorUid`, `actorRole`, `actionType`, `productId`, `batchId`, `quantityDelta`, `beforeQty`, `afterQty`, `reason`, `source` (`barcode_scan` | `pos_csv` | `manual` | `return` | `expiry_writeoff`), and server timestamp.

---

## 4. UP Circular `FSDA/OC/2026-27/3208` Verification Checklist

Before marking a pharmacy deployment ready for production, verify:
- [ ] Registered pharmacy name, full address, licence holder name, and Form 20/21 numbers are filled and visible on the public website.
- [ ] Pharmacist full name, UP Pharmacy Council registration number, and clear portrait photo are configured and visible.
- [ ] `storeMode` (`retail` or `hospital`) is set accurately; in `hospital` mode, manufacturer, brand name, generic name, PTR, and PTC are enforced on products and visible in public search results.
- [ ] Public stock snapshot is published with a visible `Last Updated` timestamp (updated weekly at minimum).
- [ ] Printable counter signage (website URL + scannable QR code) has been generated from the Admin Panel and verified to scan cleanly to the live URL.
- [ ] Store's local Drug Inspector guidance on retail pricing/brand display and quantity visibility has been confirmed by the pharmacy owner.
