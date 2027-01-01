# Deployment & Client Handover Checklist

## 1. Per-Pharmacy Onboarding & Setup

Because every pharmacy owns its own isolated environment, repeat this checklist for each new client deployment:

1. **Create Client Repository & Config:**
   * Fork/instantiate from the base repository into the client's dedicated repository.
   * Populate the pharmacy configuration from `store_config` schema (registered name, address, licence holder, Form 20/21 numbers, pharmacist name/reg no/photo, `retail` vs `hospital` mode, theme colors, logo, return policy).
2. **Create Client Firebase Project (Under Pharmacy Owner's Account):**
   * Enable **Cloud Firestore** (select nearest region, e.g., `asia-south1` Mumbai for UP pharmacies).
   * Enable **Firebase Authentication** (Email/Password provider).
   * Initialize **Firebase Hosting**.
   * Verify the project stays on the **Spark (Free)** plan unless the owner opts into paid add-ons.
3. **Deploy Rules, Indexes & Apps:**
   * Deploy `firestore.rules` and `firestore.indexes.json`.
   * Run security rule verification tests (authorized & unauthorized cases).
   * Create the initial `admin` user in Firebase Auth + `users/{uid}` document.
   * Build and deploy `web/` (Customer Website) and `admin/` (Flutter Web Admin Panel) to Firebase Hosting targets.
4. **Domain Setup:**
   * Default: Use Firebase Hosting URL (`https://<project-id>.web.app`).
   * Optional (Client-Paid): Map custom domain in Firebase Hosting (or deploy static `web/dist` to client-provided hosting) and verify SSL certificate activation.
5. **Initial Stock & Weekly Snapshot:**
   * Import initial stock via the Admin Panel's validated CSV/Excel importer (dry-run validation first).
   * Publish the initial public stock snapshot and confirm the visible `Last Updated` timestamp appears on the customer website.
6. **UP Circular (`FSDA/OC/2026-27/3208`) Counter Signage:**
   * Generate and print the Counter QR Signage from the Admin Panel.
   * Scan the printed QR code on a mobile device over mobile data to confirm fast loading and accurate compliance details.

---

## 2. Owner Handover & Support Terms

### Support Policy
* **Year 1 (Free Support):** Bug fixes, deployment/configuration assistance, and guidance within the agreed V1 scope.
* **After Year 1 (Paid Support):** Ongoing maintenance, feature updates, troubleshooting, and compliance updates billed under a paid support agreement.

### Handover Package to Pharmacy Owner
At go-live, hand over documented ownership of:
1. **Firebase Console Access:** Owner holds Primary Owner permissions on their Google/Firebase project.
2. **Quota & Cost Monitoring:** How to check Spark daily quotas (Firestore 50K reads / 20K writes / 1 GiB storage; Hosting bandwidth) in the Firebase Console.
3. **Backup & Restore:**
   * Spark tier lacks automated GCP scheduled Firestore exports (`gcloud firestore export` requires Blaze).
   * Provide the Admin Panel's **JSON/CSV Data Export** workflow so the pharmacy owner/admin can take regular local backups of products, batches, sales, and audit logs (plus optional upgrade path to Blaze scheduled exports if desired).
4. **Weekly Compliance Routine:** How staff/admin publish/verify the weekly stock update and keep pharmacist/licence details current.
5. **Incident Contact & Escalation:** Clear instructions for revoking a compromised staff account (`users/{uid}.active = false` + Auth disable) and contacting support.
