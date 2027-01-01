#!/usr/bin/env node
/**
 * Seeds sample store_config/public, public_stock_meta/current, and public_stock_chunks/chunk_0
 * into Cloud Firestore using the Firestore REST API (or Firestore Emulator).
 *
 * Authentication options (in order):
 * 1. FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 (no auth needed)
 * 2. GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json (via google-auth-library)
 * 3. FIRESTORE_ACCESS_TOKEN=<oauth2-access-token>
 */

import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

const projectId = process.env.FIREBASE_PROJECT_ID || 'pharmacy-base-template';
const emulatorHost = process.env.FIRESTORE_EMULATOR_HOST;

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
  if (emulatorHost) return 'owner';
  if (process.env.FIRESTORE_ACCESS_TOKEN) {
    return process.env.FIRESTORE_ACCESS_TOKEN.trim();
  }
  if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    const { GoogleAuth } = await import('google-auth-library');
    const auth = new GoogleAuth({
      scopes: ['https://www.googleapis.com/auth/datastore']
    });
    const client = await auth.getClient();
    const tokenResp = await client.getAccessToken();
    if (!tokenResp?.token) {
      throw new Error('Failed to obtain access token from GOOGLE_APPLICATION_CREDENTIALS');
    }
    return tokenResp.token;
  }

  throw new Error(
    'Missing credentials. Set GOOGLE_APPLICATION_CREDENTIALS, FIRESTORE_ACCESS_TOKEN, or FIRESTORE_EMULATOR_HOST.'
  );
}

async function patchDoc(baseUrl, docPath, payload, token) {
  const url = `${baseUrl}/${docPath}`;
  const res = await fetch(url, {
    method: 'PATCH',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`
    },
    body: JSON.stringify(toFirestoreDocument(payload))
  });

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`PATCH ${docPath} failed (${res.status}): ${text}`);
  }
  return res.json();
}

async function main() {
  const sampleRaw = await fs.readFile(path.join(__dirname, 'sample_data.json'), 'utf8');
  const sample = JSON.parse(sampleRaw);
  const now = new Date();
  const version = Math.floor(now.getTime() / 1000);

  const token = await resolveAccessToken();
  const baseUrl = emulatorHost
    ? `http://${emulatorHost}/v1/projects/${projectId}/databases/(default)/documents`
    : `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents`;

  const storeConfig = {
    ...sample.storeConfigPublic,
    updatedAt: now
  };

  const stockMeta = {
    version,
    updatedAt: now,
    chunkCount: 1,
    totalProducts: sample.items.length,
    storeMode: sample.storeConfigPublic.storeMode
  };

  const stockChunk0 = {
    version,
    chunkIndex: 0,
    updatedAt: now,
    items: sample.items
  };

  await patchDoc(baseUrl, 'store_config/public', storeConfig, token);
  console.log('Seeded store_config/public');

  await patchDoc(baseUrl, 'public_stock_meta/current', stockMeta, token);
  console.log('Seeded public_stock_meta/current');

  await patchDoc(baseUrl, 'public_stock_chunks/chunk_0', stockChunk0, token);
  console.log(`Seeded public_stock_chunks/chunk_0 (${sample.items.length} items)`);
}

main().catch((err) => {
  console.error(err.message || err);
  process.exit(1);
});
