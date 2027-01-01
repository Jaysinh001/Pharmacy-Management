import test, { after, before, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  deleteDoc,
  doc,
  getDoc,
  setDoc,
  updateDoc
} from 'firebase/firestore';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rulesPath = path.resolve(__dirname, '../firestore.rules');

let testEnv;

const ADMIN_UID = 'admin-1';
const STAFF_UID = 'staff-1';
const INACTIVE_UID = 'inactive-1';

function validStoreConfig(mode = 'retail') {
  return {
    pharmacyName: 'Test Pharmacy',
    registeredName: 'Test Pharmacy Pvt Ltd',
    address: '10 MG Road, Lucknow, UP',
    phone: '+91-522-4000000',
    email: 'care@testpharmacy.in',
    licenceHolderName: 'Owner Name',
    form20Number: 'UP-20-1234',
    form21Number: 'UP-21-5678',
    pharmacist: {
      name: 'Pharmacist Name',
      registrationNumber: 'UPPC-10001',
      photoUrlOrData: '/assets/pharmacist-placeholder.svg'
    },
    storeMode: mode,
    retailShowPricing: false,
    snapshotCacheHours: 24,
    returnPolicyText: 'Unopened packs within 7 days.',
    theme: {
      primaryColor: '#0F766E',
      accentColor: '#0284C7',
      logoUrl: '/assets/logo-placeholder.svg',
      fontPreset: 'system-clean'
    },
    updatedAt: Timestamp.now()
  };
}

function validProduct({ hospitalFields = false } = {}) {
  const base = {
    name: 'Dolo 650',
    requiresPrescription: false,
    totalSellableStock: 20,
    isActive: true,
    createdAt: Timestamp.now(),
    updatedAt: Timestamp.now()
  };
  if (hospitalFields) {
    base.genericName = 'Paracetamol 650 mg';
    base.brandName = 'Dolo';
    base.manufacturer = 'Micro Labs Ltd';
    base.defaultPtr = 26.8;
    base.defaultPtc = 33.76;
  }
  return base;
}

function validBatch(productId = 'prod-1') {
  return {
    productId,
    batchNumber: 'B-101',
    expiryDate: Timestamp.fromDate(new Date(Date.now() + 90 * 86400 * 1000)),
    quantity: 20,
    status: 'active',
    createdAt: Timestamp.now(),
    updatedAt: Timestamp.now()
  };
}

before(async () => {
  const rules = await fs.readFile(rulesPath, 'utf8');
  testEnv = await initializeTestEnvironment({
    projectId: 'pharmacy-rules-test',
    firestore: {
      rules,
      host: '127.0.0.1',
      port: 8080
    }
  });
});

after(async () => {
  if (testEnv) {
    await testEnv.cleanup();
  }
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const now = Timestamp.now();
    await setDoc(doc(db, 'users', ADMIN_UID), {
      email: 'admin@testpharmacy.in',
      displayName: 'Admin User',
      role: 'admin',
      active: true,
      createdAt: now,
      updatedAt: now
    });
    await setDoc(doc(db, 'users', STAFF_UID), {
      email: 'staff@testpharmacy.in',
      displayName: 'Staff User',
      role: 'staff',
      active: true,
      createdAt: now,
      updatedAt: now
    });
    await setDoc(doc(db, 'users', INACTIVE_UID), {
      email: 'inactive@testpharmacy.in',
      displayName: 'Inactive User',
      role: 'staff',
      active: false,
      createdAt: now,
      updatedAt: now
    });
    await setDoc(doc(db, 'store_config', 'public'), validStoreConfig('retail'));
    await setDoc(doc(db, 'public_stock_meta', 'current'), {
      version: 1,
      updatedAt: now,
      chunkCount: 1,
      totalProducts: 1,
      storeMode: 'retail'
    });
    await setDoc(doc(db, 'public_stock_chunks', 'chunk_0'), {
      items: [{ id: 'prod-1', name: 'Dolo 650', qty: 20, inStock: true, rx: false }]
    });
    await setDoc(doc(db, 'products', 'prod-1'), validProduct({ hospitalFields: true }));
    await setDoc(doc(db, 'batches', 'bat-1'), validBatch('prod-1'));
  });
});

test('Public visitor can read public config/snapshot only and is denied all operational collections', async () => {
  const pubDb = testEnv.unauthenticatedContext().firestore();

  await assertSucceeds(getDoc(doc(pubDb, 'store_config', 'public')));
  await assertSucceeds(getDoc(doc(pubDb, 'public_stock_meta', 'current')));
  await assertSucceeds(getDoc(doc(pubDb, 'public_stock_chunks', 'chunk_0')));

  await assertFails(getDoc(doc(pubDb, 'store_config', 'private')));
  await assertFails(getDoc(doc(pubDb, 'users', STAFF_UID)));
  await assertFails(getDoc(doc(pubDb, 'products', 'prod-1')));
  await assertFails(getDoc(doc(pubDb, 'batches', 'bat-1')));
  await assertFails(getDoc(doc(pubDb, 'sales', 'sale-1')));
  await assertFails(getDoc(doc(pubDb, 'returns', 'ret-1')));
  await assertFails(getDoc(doc(pubDb, 'audit_logs', 'log-1')));

  await assertFails(setDoc(doc(pubDb, 'public_stock_meta', 'current'), { version: 2 }));
  await assertFails(setDoc(doc(pubDb, 'products', 'prod-new'), validProduct()));
});

test('Inactive user is denied staff and admin operations', async () => {
  const inactiveDb = testEnv.authenticatedContext(INACTIVE_UID).firestore();
  await assertFails(getDoc(doc(inactiveDb, 'products', 'prod-1')));
  await assertFails(setDoc(doc(inactiveDb, 'batches', 'bat-2'), validBatch('prod-1')));
});

test('Staff can manage products, batches, returns, snapshots, and create sales/audit_logs, but CANNOT read sales or audit_logs or edit store_config', async () => {
  const staffDb = testEnv.authenticatedContext(STAFF_UID).firestore();
  const now = Timestamp.now();

  // Allowed reads/writes
  await assertSucceeds(getDoc(doc(staffDb, 'users', STAFF_UID)));
  await assertSucceeds(getDoc(doc(staffDb, 'products', 'prod-1')));
  await assertSucceeds(setDoc(doc(staffDb, 'products', 'prod-2'), validProduct()));
  await assertSucceeds(setDoc(doc(staffDb, 'batches', 'bat-2'), validBatch('prod-2')));
  await assertSucceeds(setDoc(doc(staffDb, 'public_stock_meta', 'current'), {
    version: 2,
    updatedAt: now,
    chunkCount: 1,
    totalProducts: 2,
    storeMode: 'retail',
    publishedByUid: STAFF_UID
  }));
  await assertSucceeds(setDoc(doc(staffDb, 'sales', 'sale-1'), {
    saleNumber: 'BILL-1',
    source: 'barcode_scan',
    items: [{ productId: 'prod-1', qty: 1 }],
    totalAmount: 33.76,
    soldByUid: STAFF_UID,
    soldByRole: 'staff',
    createdAt: now,
    monthKey: '2027-01'
  }));
  await assertSucceeds(setDoc(doc(staffDb, 'returns', 'ret-1'), {
    returnType: 'customer_return',
    productId: 'prod-1',
    batchId: 'bat-1',
    batchNumber: 'B-101',
    qty: 1,
    restocked: true,
    reason: 'Sealed strip return',
    processedByUid: STAFF_UID,
    createdAt: now
  }));
  await assertSucceeds(setDoc(doc(staffDb, 'audit_logs', 'log-1'), {
    actionType: 'barcode_sale',
    actorUid: STAFF_UID,
    actorRole: 'staff',
    productId: 'prod-1',
    batchId: 'bat-1',
    quantityDelta: -1,
    beforeQty: 20,
    afterQty: 19,
    createdAt: now
  }));

  // Denied for staff
  await assertFails(getDoc(doc(staffDb, 'sales', 'sale-1')));
  await assertFails(getDoc(doc(staffDb, 'audit_logs', 'log-1')));
  await assertFails(getDoc(doc(staffDb, 'users', ADMIN_UID)));
  await assertFails(setDoc(doc(staffDb, 'store_config', 'public'), validStoreConfig('hospital')));
  await assertFails(deleteDoc(doc(staffDb, 'products', 'prod-1')));
  await assertFails(deleteDoc(doc(staffDb, 'batches', 'bat-1')));

  // Spoofing another uid or admin role must fail
  await assertFails(setDoc(doc(staffDb, 'sales', 'sale-spoof'), {
    saleNumber: 'BILL-2',
    source: 'barcode_scan',
    items: [{ productId: 'prod-1', qty: 1 }],
    totalAmount: 33.76,
    soldByUid: ADMIN_UID,
    soldByRole: 'admin',
    createdAt: now,
    monthKey: '2027-01'
  }));
});

test('Admin can read sales/audit_logs, manage store_config and users, but cannot update or delete immutable sales/returns/audit_logs', async () => {
  const adminDb = testEnv.authenticatedContext(ADMIN_UID).firestore();
  const staffDb = testEnv.authenticatedContext(STAFF_UID).firestore();
  const now = Timestamp.now();

  await assertSucceeds(setDoc(doc(staffDb, 'sales', 'sale-adm-check'), {
    saleNumber: 'BILL-10',
    source: 'barcode_scan',
    items: [{ productId: 'prod-1', qty: 2 }],
    totalAmount: 67.52,
    soldByUid: STAFF_UID,
    soldByRole: 'staff',
    createdAt: now,
    monthKey: '2027-01'
  }));
  await assertSucceeds(setDoc(doc(staffDb, 'audit_logs', 'log-adm-check'), {
    actionType: 'stock_add',
    actorUid: STAFF_UID,
    actorRole: 'staff',
    createdAt: now
  }));
  await assertSucceeds(setDoc(doc(staffDb, 'returns', 'ret-adm-check'), {
    returnType: 'supplier_return',
    productId: 'prod-1',
    batchId: 'bat-1',
    batchNumber: 'B-101',
    qty: 2,
    restocked: false,
    reason: 'Near expiry return',
    processedByUid: STAFF_UID,
    createdAt: now
  }));

  // Admin reads allowed
  await assertSucceeds(getDoc(doc(adminDb, 'sales', 'sale-adm-check')));
  await assertSucceeds(getDoc(doc(adminDb, 'audit_logs', 'log-adm-check')));
  await assertSucceeds(setDoc(doc(adminDb, 'store_config', 'public'), validStoreConfig('hospital')));
  await assertSucceeds(updateDoc(doc(adminDb, 'users', STAFF_UID), { active: false, updatedAt: Timestamp.now() }));
  await assertSucceeds(deleteDoc(doc(adminDb, 'products', 'prod-1')));

  // Immutability & self-delete protections
  await assertFails(updateDoc(doc(adminDb, 'sales', 'sale-adm-check'), { totalAmount: 0 }));
  await assertFails(deleteDoc(doc(adminDb, 'sales', 'sale-adm-check')));
  await assertFails(updateDoc(doc(adminDb, 'audit_logs', 'log-adm-check'), { reason: 'tampered' }));
  await assertFails(deleteDoc(doc(adminDb, 'audit_logs', 'log-adm-check')));
  await assertFails(updateDoc(doc(adminDb, 'returns', 'ret-adm-check'), { qty: 99 }));
  await assertFails(deleteDoc(doc(adminDb, 'returns', 'ret-adm-check')));
  await assertFails(deleteDoc(doc(adminDb, 'users', ADMIN_UID)));
});

test('Hospital mode enforces manufacturer, brandName, genericName, PTR, and PTC in firestore.rules, and batch productId is immutable', async () => {
  const adminDb = testEnv.authenticatedContext(ADMIN_UID).firestore();
  const staffDb = testEnv.authenticatedContext(STAFF_UID).firestore();

  await assertSucceeds(setDoc(doc(adminDb, 'store_config', 'public'), validStoreConfig('hospital')));

  // Missing hospital fields must fail
  await assertFails(setDoc(doc(staffDb, 'products', 'prod-incomplete'), validProduct({ hospitalFields: false })));

  // Complete hospital fields must succeed
  await assertSucceeds(setDoc(doc(staffDb, 'products', 'prod-complete'), validProduct({ hospitalFields: true })));

  // Immutable batch.productId cannot be reassigned
  await assertFails(updateDoc(doc(staffDb, 'batches', 'bat-1'), {
    productId: 'prod-complete',
    updatedAt: Timestamp.now()
  }));
});
