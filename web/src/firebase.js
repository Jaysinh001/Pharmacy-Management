import { initializeApp, getApps } from 'firebase/app';
import {
  getFirestore,
  doc,
  getDoc,
  collection,
  getDocs
} from 'firebase/firestore/lite';

let dbPromise = null;

/**
 * Resolves Firebase Web App configuration from Vite env vars first,
 * falling back to Firebase Hosting's auto-served /__/firebase/init.json.
 */
async function resolveFirebaseConfig() {
  const envConfig = {
    apiKey: import.meta.env.VITE_FIREBASE_API_KEY,
    authDomain: import.meta.env.VITE_FIREBASE_AUTH_DOMAIN,
    projectId: import.meta.env.VITE_FIREBASE_PROJECT_ID,
    storageBucket: import.meta.env.VITE_FIREBASE_STORAGE_BUCKET,
    messagingSenderId: import.meta.env.VITE_FIREBASE_MESSAGING_SENDER_ID,
    appId: import.meta.env.VITE_FIREBASE_APP_ID
  };

  if (envConfig.apiKey && envConfig.projectId && envConfig.appId) {
    return envConfig;
  }

  const response = await fetch('/__/firebase/init.json', { cache: 'no-store' });
  if (!response.ok) {
    throw new Error('Firebase Web App configuration is missing.');
  }
  return response.json();
}

async function getDb() {
  if (!dbPromise) {
    dbPromise = resolveFirebaseConfig().then((config) => {
      const app = getApps().length > 0 ? getApps()[0] : initializeApp(config);
      return getFirestore(app);
    });
  }
  return dbPromise;
}

/**
 * Converts Firestore Timestamp, Date, number, or ISO string into epoch ms.
 */
export function toMillis(value) {
  if (!value) return null;
  if (typeof value === 'number' && Number.isFinite(value)) return value;
  if (value instanceof Date) return value.getTime();
  if (typeof value.toMillis === 'function') return value.toMillis();
  if (typeof value.seconds === 'number') {
    return value.seconds * 1000 + Math.floor((value.nanoseconds || 0) / 1e6);
  }
  if (typeof value === 'string') {
    const parsed = Date.parse(value);
    return Number.isFinite(parsed) ? parsed : null;
  }
  return null;
}

/**
 * Fetches public pharmacy configuration and UP compliance details (1 Firestore read).
 */
export async function fetchStoreConfig() {
  const db = await getDb();
  const snap = await getDoc(doc(db, 'store_config', 'public'));
  if (!snap.exists()) {
    throw new Error('Store configuration (store_config/public) has not been published yet.');
  }
  const data = snap.data();
  return {
    ...data,
    updatedAtMs: toMillis(data.updatedAt)
  };
}

/**
 * Fetches public stock snapshot metadata (1 Firestore read).
 */
export async function fetchStockMeta() {
  const db = await getDb();
  const snap = await getDoc(doc(db, 'public_stock_meta', 'current'));
  if (!snap.exists()) {
    return null;
  }
  const data = snap.data();
  return {
    ...data,
    updatedAtMs: toMillis(data.updatedAt)
  };
}

/**
 * Fetches compact public stock chunks (typically 1-2 reads for thousands of items).
 */
export async function fetchStockChunks(chunkCount) {
  const db = await getDb();
  if (typeof chunkCount === 'number' && chunkCount === 0) {
    return [];
  }

  if (typeof chunkCount === 'number' && chunkCount > 0) {
    const chunkRefs = Array.from({ length: chunkCount }, (_, i) =>
      doc(db, 'public_stock_chunks', `chunk_${i}`)
    );
    const snaps = await Promise.all(chunkRefs.map((ref) => getDoc(ref)));
    const allPresent = snaps.every((s) => s.exists());
    if (allPresent) {
      return snaps.flatMap((s) => {
        const items = s.data()?.items;
        return Array.isArray(items) ? items : [];
      });
    }
  }

  const querySnap = await getDocs(collection(db, 'public_stock_chunks'));
  const docs = querySnap.docs
    .map((d) => ({ id: d.id, data: d.data() }))
    .sort((a, b) => {
      const idxA = typeof a.data?.chunkIndex === 'number' ? a.data.chunkIndex : Number.MAX_SAFE_INTEGER;
      const idxB = typeof b.data?.chunkIndex === 'number' ? b.data.chunkIndex : Number.MAX_SAFE_INTEGER;
      if (idxA !== idxB) return idxA - idxB;
      return a.id.localeCompare(b.id, undefined, { numeric: true });
    });

  return docs.flatMap((entry) =>
    Array.isArray(entry.data?.items) ? entry.data.items : []
  );
}
