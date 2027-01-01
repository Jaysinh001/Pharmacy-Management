#!/usr/bin/env node
/**
 * Comprehensive sample seeder for Pharmacy-Management (`pharmacy-base-template`).
 *
 * Seeds:
 * - Firebase Auth accounts (1 admin + 1 staff) via Identity Toolkit REST API (when not emulator)
 * - Firestore `users/{uid}` (1 admin + 1 staff)
 * - Firestore `store_config/public`
 * - Firestore `products/{productId}` (26 real Indian medicines)
 * - Firestore `batches/{batchId}` (multi-batch FEFO, expiry alerts, and out-of-stock samples)
 * - Firestore `sales/{saleId}`, `returns/{returnId}`, and `audit_logs/{logId}`
 * - Firestore `public_stock_meta/current` & `public_stock_chunks/chunk_0`
 *
 * Authentication options:
 * 1. GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json
 * 2. FIRESTORE_ACCESS_TOKEN=<oauth2-access-token>
 * 3. FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 (plus optional FIREBASE_AUTH_EMULATOR_HOST)
 *
 * Passwords for the 2 seeded users default to generated random passwords printed once
 * to stdout unless SEED_ADMIN_PASSWORD / SEED_STAFF_PASSWORD env vars are provided.
 */

import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const projectId = process.env.FIREBASE_PROJECT_ID || 'pharmacy-base-template';
const firestoreEmulator = process.env.FIRESTORE_EMULATOR_HOST;
const authEmulator = process.env.FIREBASE_AUTH_EMULATOR_HOST;

function toFirestoreValue(val) {
  if (val === null) return { nullValue: null };
  if (typeof val === 'boolean') return { booleanValue: val };
  if (typeof val === 'number') {
    return Number.isInteger(val)
      ? { integerValue: String(val) }
      : { doubleValue: val };
  }
  if (typeof val === 'string') return { stringValue: val };
  if (val instanceof Date) return { timestampValue: val.toISOString() };
  if (Array.isArray(val)) {
    return { arrayValue: { values: val.map(toFirestoreValue) } };
  }
  if (typeof val === 'object') {
    const fields = {};
    for (const [k, v] of Object.entries(val)) {
      if (v !== undefined) {
        fields[k] = toFirestoreValue(v);
      }
    }
    return { mapValue: { fields } };
  }
  throw new Error(`Unsupported value type: ${typeof val}`);
}

function toFirestoreDocument(obj) {
  const fields = {};
  for (const [k, v] of Object.entries(obj)) {
    if (v !== undefined) {
      fields[k] = toFirestoreValue(v);
    }
  }
  return { fields };
}

async function resolveAccessToken() {
  if (firestoreEmulator) return 'owner';
  if (process.env.FIRESTORE_ACCESS_TOKEN) {
    return process.env.FIRESTORE_ACCESS_TOKEN.trim();
  }
  if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    const { GoogleAuth } = await import('google-auth-library');
    const auth = new GoogleAuth({
      scopes: [
        'https://www.googleapis.com/auth/datastore',
        'https://www.googleapis.com/auth/cloud-platform',
        'https://www.googleapis.com/auth/identitytoolkit',
      ],
    });
    const client = await auth.getClient();
    const tokenResp = await client.getAccessToken();
    if (!tokenResp?.token) {
      throw new Error('Failed to obtain access token from GOOGLE_APPLICATION_CREDENTIALS');
    }
    return tokenResp.token;
  }

  throw new Error(
    'Missing credentials. Set GOOGLE_APPLICATION_CREDENTIALS, FIRESTORE_ACCESS_TOKEN, or FIRESTORE_EMULATOR_HOST.',
  );
}

async function patchDoc(baseUrl, docPath, payload, token) {
  const url = `${baseUrl}/${docPath}`;
  const res = await fetch(url, {
    method: 'PATCH',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify(toFirestoreDocument(payload)),
  });

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`PATCH ${docPath} failed (${res.status}): ${text}`);
  }
  return res.json();
}

/**
 * Creates or updates a Firebase Auth email/password user via Identity Toolkit Admin API.
 */
async function ensureAuthUser({ uid, email, displayName, password, token }) {
  if (firestoreEmulator && !authEmulator) {
    console.log(`[auth] Skipping Auth creation for ${email} (set FIREBASE_AUTH_EMULATOR_HOST to create in emulator)`);
    return uid;
  }

  const baseAuthUrl = authEmulator
    ? `http://${authEmulator}/identitytoolkit.googleapis.com/v1/projects/${projectId}`
    : `https://identitytoolkit.googleapis.com/v1/projects/${projectId}`;

  // Check if account already exists by email
  const lookupRes = await fetch(`${baseAuthUrl}/accounts:lookup`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify({ email: [email] }),
  });

  if (lookupRes.ok) {
    const lookupJson = await lookupRes.json();
    const existing = lookupJson.users?.[0];
    if (existing?.localId) {
      await fetch(`${baseAuthUrl}/accounts:update`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({
          localId: existing.localId,
          password,
          displayName,
          emailVerified: true,
        }),
      });
      return existing.localId;
    }
  }

  // Create new account with deterministic localId
  const createRes = await fetch(`${baseAuthUrl}/accounts`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify({
      localId: uid,
      email,
      password,
      displayName,
      emailVerified: true,
    }),
  });

  if (!createRes.ok) {
    const errText = await createRes.text();
    throw new Error(`Failed creating Auth user ${email} (${createRes.status}): ${errText}`);
  }
  const created = await createRes.json();
  return created.localId || uid;
}

function formatMonthKey(date) {
  const y = date.getUTCFullYear();
  const m = String(date.getUTCMonth() + 1).padStart(2, '0');
  return `${y}-${m}`;
}

async function main() {
  const sampleRaw = await fs.readFile(path.join(__dirname, 'sample_data.json'), 'utf8');
  const sample = JSON.parse(sampleRaw);
  const now = new Date();
  const version = Math.floor(now.getTime() / 1000);
  const token = await resolveAccessToken();

  const baseUrl = firestoreEmulator
    ? `http://${firestoreEmulator}/v1/projects/${projectId}/databases/(default)/documents`
    : `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents`;

  const adminPassword =
    process.env.SEED_ADMIN_PASSWORD || crypto.randomBytes(12).toString('base64url');
  const staffPassword =
    process.env.SEED_STAFF_PASSWORD || crypto.randomBytes(12).toString('base64url');

  // 1. Seed store_config/public
  await patchDoc(
    baseUrl,
    'store_config/public',
    { ...sample.storeConfigPublic, updatedAt: now },
    token,
  );
  console.log('Seeded store_config/public');

  // 2. Seed 1 admin + 1 staff user in Firebase Auth and Firestore users/{uid}
  const seededUsers = [];
  for (const userSpec of sample.users) {
    const password = userSpec.role === 'admin' ? adminPassword : staffPassword;
    const actualUid = await ensureAuthUser({
      uid: userSpec.uid,
      email: userSpec.email,
      displayName: userSpec.displayName,
      password,
      token,
    });
    await patchDoc(
      baseUrl,
      `users/${actualUid}`,
      {
        email: userSpec.email,
        displayName: userSpec.displayName,
        role: userSpec.role,
        active: userSpec.active,
        createdAt: now,
        updatedAt: now,
      },
      token,
    );
    seededUsers.push({ ...userSpec, uid: actualUid, password });
    console.log(`Seeded ${userSpec.role} user: ${userSpec.email} (uid: ${actualUid})`);
  }

  const adminUser = seededUsers.find((u) => u.role === 'admin') || seededUsers[0];
  const staffUser = seededUsers.find((u) => u.role === 'staff') || seededUsers[0];

  // 3. Seed products, batches, and public snapshot items
  const includePricing =
    sample.storeConfigPublic.storeMode === 'hospital' ||
    sample.storeConfigPublic.retailShowPricing;
  const publicItems = [];

  for (const prod of sample.products) {
    let sellableStock = 0;

    for (const batch of prod.batches) {
      const expiryDate = new Date(now.getTime() + batch.daysToExpiry * 86400 * 1000);
      const isExpired = batch.daysToExpiry <= 0;
      const status = isExpired
        ? 'expired'
        : batch.quantity <= 0
          ? 'depleted'
          : 'active';

      if (status === 'active' && batch.quantity > 0) {
        sellableStock += batch.quantity;
      }

      await patchDoc(
        baseUrl,
        `batches/${batch.id}`,
        {
          productId: prod.id,
          batchNumber: batch.batchNumber,
          expiryDate,
          quantity: batch.quantity,
          purchasePrice: batch.purchasePrice,
          ptr: prod.defaultPtr,
          ptc: prod.defaultPtc,
          supplierName: batch.supplierName,
          status,
          createdAt: now,
          updatedAt: now,
        },
        token,
      );

      await patchDoc(
        baseUrl,
        `audit_logs/seed-log-${batch.id}`,
        {
          actionType: 'stock_add',
          actorUid: adminUser.uid,
          actorName: adminUser.displayName,
          actorRole: adminUser.role,
          productId: prod.id,
          batchId: batch.id,
          quantityDelta: batch.quantity,
          beforeQty: 0,
          afterQty: sellableStock,
          reason: `Initial seed batch ${batch.batchNumber}`,
          referenceId: batch.id,
          source: 'manual',
          createdAt: now,
        },
        token,
      );
    }

    const searchKeywords = [
      prod.name,
      prod.genericName,
      prod.brandName,
      prod.manufacturer,
      prod.category,
      prod.packSize,
      prod.composition,
      prod.barcode,
    ]
      .join(' ')
      .toLowerCase();

    await patchDoc(
      baseUrl,
      `products/${prod.id}`,
      {
        name: prod.name,
        genericName: prod.genericName,
        brandName: prod.brandName,
        manufacturer: prod.manufacturer,
        category: prod.category,
        packSize: prod.packSize,
        composition: prod.composition,
        barcode: prod.barcode,
        requiresPrescription: prod.requiresPrescription,
        defaultPtr: prod.defaultPtr,
        defaultPtc: prod.defaultPtc,
        totalSellableStock: sellableStock,
        isActive: true,
        searchKeywords,
        createdAt: now,
        updatedAt: now,
      },
      token,
    );

    const compactItem = {
      id: prod.id,
      name: prod.name,
      generic: prod.genericName,
      brand: prod.brandName,
      manufacturer: prod.manufacturer,
      category: prod.category,
      pack: prod.packSize,
      composition: prod.composition,
      barcode: prod.barcode,
      rx: prod.requiresPrescription,
      inStock: sellableStock > 0,
      qty: sellableStock,
    };
    if (includePricing) {
      compactItem.ptr = prod.defaultPtr;
      compactItem.ptc = prod.defaultPtc;
    }
    publicItems.push(compactItem);
  }
  console.log(`Seeded ${sample.products.length} products + batches + audit logs`);

  // 4. Seed sample historical sales & return for Admin Reports
  const monthKey = formatMonthKey(now);
  await patchDoc(
    baseUrl,
    'sales/seed-sale-001',
    {
      saleNumber: 'BILL-202701-001',
      source: 'barcode_scan',
      items: [
        {
          productId: 'med-dolo-650',
          productName: 'Dolo 650 Tablet',
          batchId: 'bat-dolo-1',
          batchNumber: 'DL65-2601',
          qty: 2,
          unitPtc: 33.76,
          lineTotal: 67.52,
        },
        {
          productId: 'med-azithral-500',
          productName: 'Azithral 500 Tablet',
          batchId: 'bat-azith-1',
          batchNumber: 'AZ50-2512',
          qty: 1,
          unitPtc: 119.25,
          lineTotal: 119.25,
        },
      ],
      totalAmount: 186.77,
      soldByUid: staffUser.uid,
      soldByName: staffUser.displayName,
      soldByRole: staffUser.role,
      createdAt: now,
      monthKey,
    },
    token,
  );

  await patchDoc(
    baseUrl,
    'sales/seed-sale-002',
    {
      saleNumber: 'POS-202701-002',
      source: 'pos_import',
      items: [
        {
          productId: 'med-pan-d',
          productName: 'Pan-D Capsule PR',
          batchId: 'bat-pand-1',
          batchNumber: 'PD40-2604',
          qty: 2,
          unitPtc: 210.00,
          lineTotal: 420.00,
        },
      ],
      totalAmount: 420.00,
      soldByUid: adminUser.uid,
      soldByName: adminUser.displayName,
      soldByRole: adminUser.role,
      createdAt: now,
      monthKey,
    },
    token,
  );

  await patchDoc(
    baseUrl,
    'returns/seed-return-001',
    {
      returnType: 'customer_return',
      productId: 'med-calpol-500',
      batchId: 'bat-calpol-1',
      batchNumber: 'CP50-2603',
      qty: 1,
      restocked: true,
      reason: 'Unopened strip returned within 24 hours with bill',
      refundOrCreditAmount: 15.12,
      processedByUid: staffUser.uid,
      createdAt: now,
    },
    token,
  );
  console.log('Seeded sample sales & returns');

  // 5. Seed public_stock_meta/current & public_stock_chunks/chunk_0
  await patchDoc(
    baseUrl,
    'public_stock_meta/current',
    {
      version,
      updatedAt: now,
      chunkCount: 1,
      totalProducts: publicItems.length,
      storeMode: sample.storeConfigPublic.storeMode,
      publishedByUid: adminUser.uid,
      publishedByName: adminUser.displayName,
    },
    token,
  );

  await patchDoc(
    baseUrl,
    'public_stock_chunks/chunk_0',
    {
      version,
      chunkIndex: 0,
      updatedAt: now,
      items: publicItems,
    },
    token,
  );
  console.log(`Seeded public_stock_meta/current & public_stock_chunks/chunk_0 (${publicItems.length} items)`);

  console.log('\n--- Seeded Test Accounts (do not commit passwords) ---');
  for (const u of seededUsers) {
    console.log(`${u.role.toUpperCase()}: ${u.email} | password: ${u.password}`);
  }
}

main().catch((err) => {
  console.error(err.message || err);
  process.exit(1);
});
