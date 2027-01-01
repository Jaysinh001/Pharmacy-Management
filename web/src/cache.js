import { fetchStoreConfig, fetchStockMeta, fetchStockChunks } from './firebase.js';

const DB_NAME = 'pharmacy_catalog_cache';
const DB_VERSION = 1;
const STORE_NAME = 'snapshots';
const KEY_CONFIG = 'store_config_public';
const KEY_STOCK = 'catalog_snapshot';

const DEFAULT_CACHE_HOURS = 24;
const MIN_CACHE_HOURS = 1;
const MAX_CACHE_HOURS = 168;

const memoryFallback = new Map();

function openCacheDb() {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('IndexedDB unavailable'));
      return;
    }
    const request = indexedDB.open(DB_NAME, DB_VERSION);
    request.onupgradeneeded = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains(STORE_NAME)) {
        db.createObjectStore(STORE_NAME);
      }
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error || new Error('IndexedDB open failed'));
  });
}

async function idbGet(key) {
  try {
    const db = await openCacheDb();
    return await new Promise((resolve, reject) => {
      const tx = db.transaction(STORE_NAME, 'readonly');
      const req = tx.objectStore(STORE_NAME).get(key);
      req.onsuccess = () => resolve(req.result ?? null);
      req.onerror = () => reject(req.error);
      tx.oncomplete = () => db.close();
    });
  } catch {
    return memoryFallback.get(key) ?? null;
  }
}

async function idbSet(key, value) {
  memoryFallback.set(key, value);
  try {
    const db = await openCacheDb();
    await new Promise((resolve, reject) => {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      const req = tx.objectStore(STORE_NAME).put(value, key);
      req.onsuccess = () => resolve();
      req.onerror = () => reject(req.error);
      tx.oncomplete = () => db.close();
    });
  } catch {
    // Graceful no-op; memoryFallback already holds the value for this session
  }
}

export function clampCacheHours(hours) {
  if (typeof hours !== 'number' || !Number.isFinite(hours)) {
    return DEFAULT_CACHE_HOURS;
  }
  return Math.min(MAX_CACHE_HOURS, Math.max(MIN_CACHE_HOURS, hours));
}

function isFresh(entry, ttlHours) {
  if (!entry || typeof entry.cachedAt !== 'number') return false;
  const ttlMs = clampCacheHours(ttlHours) * 3600 * 1000;
  return Date.now() - entry.cachedAt < ttlMs;
}

/**
 * Reads cached store_config and catalog snapshot immediately from IndexedDB.
 */
export async function readCachedState() {
  const [configEntry, stockEntry] = await Promise.all([
    idbGet(KEY_CONFIG),
    idbGet(KEY_STOCK)
  ]);

  return {
    configEntry,
    stockEntry
  };
}

/**
 * Synchronizes store_config/public and public_stock_meta/chunks respecting the 24-48h cache TTL.
 * Consumes 0 Firestore reads when cached data is fresh unless forceRefresh is true.
 */
export async function syncCatalogData({ forceRefresh = false } = {}) {
  const { configEntry, stockEntry } = await readCachedState();
  const initialTtlHours = clampCacheHours(configEntry?.data?.snapshotCacheHours);

  const configIsFresh = !forceRefresh && isFresh(configEntry, initialTtlHours);
  const stockIsFresh = !forceRefresh && isFresh(stockEntry, initialTtlHours);

  if (configIsFresh && stockIsFresh) {
    return {
      config: configEntry.data,
      snapshot: stockEntry.data,
      source: 'cache',
      cachedAt: stockEntry.cachedAt,
      ttlHours: initialTtlHours,
      error: null
    };
  }

  let latestConfig = configEntry?.data || null;
  let latestSnapshot = stockEntry?.data || null;
  let latestCachedAt = stockEntry?.cachedAt || null;
  let source = 'network';
  let error = null;

  try {
    if (!configIsFresh) {
      latestConfig = await fetchStoreConfig();
      await idbSet(KEY_CONFIG, { data: latestConfig, cachedAt: Date.now() });
    }

    const effectiveTtl = clampCacheHours(latestConfig?.snapshotCacheHours);

    if (forceRefresh || !isFresh(stockEntry, effectiveTtl)) {
      const meta = await fetchStockMeta();

      if (!meta) {
        latestSnapshot = {
          version: 0,
          updatedAtMs: latestConfig?.updatedAtMs || null,
          chunkCount: 0,
          totalProducts: 0,
          storeMode: latestConfig?.storeMode || 'retail',
          items: []
        };
      } else if (
        stockEntry?.data &&
        stockEntry.data.version === meta.version &&
        Array.isArray(stockEntry.data.items)
      ) {
        // Snapshot version unchanged: renew local TTL with 0 chunk reads
        latestSnapshot = {
          ...stockEntry.data,
          updatedAtMs: meta.updatedAtMs ?? stockEntry.data.updatedAtMs,
          storeMode: meta.storeMode ?? stockEntry.data.storeMode
        };
      } else {
        const items = await fetchStockChunks(meta.chunkCount);
        latestSnapshot = {
          version: meta.version,
          updatedAtMs: meta.updatedAtMs,
          chunkCount: meta.chunkCount ?? 1,
          totalProducts: meta.totalProducts ?? items.length,
          storeMode: meta.storeMode || latestConfig?.storeMode || 'retail',
          items
        };
      }

      latestCachedAt = Date.now();
      await idbSet(KEY_STOCK, { data: latestSnapshot, cachedAt: latestCachedAt });
    } else {
      source = 'cache';
    }
  } catch (err) {
    error = err;
    if (latestConfig && latestSnapshot) {
      source = 'offline-cache';
    }
  }

  return {
    config: latestConfig,
    snapshot: latestSnapshot,
    source,
    cachedAt: latestCachedAt,
    ttlHours: clampCacheHours(latestConfig?.snapshotCacheHours),
    error
  };
}
