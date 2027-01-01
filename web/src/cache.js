import { fetchStoreConfig, fetchStockMeta, fetchStockChunks } from './firebase.js';

const DB_NAME = 'pharmacy_catalog_cache';
const DB_VERSION = 1;
const STORE_NAME = 'snapshots';
const KEY_CONFIG = 'store_config_public';
const KEY_STOCK = 'catalog_snapshot';
const KEY_RATE_LIMIT = 'refresh_rate_limit';

const DEFAULT_CACHE_HOURS = 24;
const MIN_CACHE_HOURS = 1;
const MAX_CACHE_HOURS = 168;

export const REFRESH_COOLDOWN_MS = 60 * 1000;
export const COLD_RETRY_COOLDOWN_MS = 5 * 1000;
export const MAX_MANUAL_REFRESHES_PER_HOUR = 5;
export const MAX_MANUAL_REFRESHES_PER_DAY = 10;

const HOUR_MS = 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

const memoryFallback = new Map();
let inFlightSync = null;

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

async function readRateLimitState() {
  const fromIdb = await idbGet(KEY_RATE_LIMIT);
  if (fromIdb && Array.isArray(fromIdb.timestamps)) {
    return fromIdb;
  }
  try {
    if (typeof localStorage !== 'undefined') {
      const raw = localStorage.getItem(KEY_RATE_LIMIT);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (parsed && Array.isArray(parsed.timestamps)) return parsed;
      }
    }
  } catch {
    // Ignore storage errors in restricted environments
  }
  return { timestamps: [], lastColdAttemptAt: 0 };
}

async function writeRateLimitState(state) {
  try {
    if (typeof localStorage !== 'undefined') {
      localStorage.setItem(KEY_RATE_LIMIT, JSON.stringify(state));
    }
  } catch {
    // Ignore storage errors
  }
  await idbSet(KEY_RATE_LIMIT, state);
}

/**
 * Evaluates whether a manual refresh is permitted under cooldown and sliding window limits.
 */
export function evaluateRateLimit(rateState, now = Date.now(), { hasCache = true } = {}) {
  const timestamps = Array.isArray(rateState?.timestamps)
    ? rateState.timestamps.filter((ts) => typeof ts === 'number' && now - ts < DAY_MS && ts <= now).sort((a, b) => a - b)
    : [];

  if (!hasCache) {
    const lastCold = typeof rateState?.lastColdAttemptAt === 'number' ? rateState.lastColdAttemptAt : 0;
    const elapsed = now - lastCold;
    if (lastCold > 0 && elapsed < COLD_RETRY_COOLDOWN_MS) {
      const retryAfterMs = COLD_RETRY_COOLDOWN_MS - elapsed;
      return {
        allowed: false,
        reason: 'cooldown',
        retryAfterMs,
        retryAfterSec: Math.ceil(retryAfterMs / 1000),
        prunedTimestamps: timestamps
      };
    }
    return {
      allowed: true,
      reason: null,
      retryAfterMs: 0,
      retryAfterSec: 0,
      prunedTimestamps: timestamps
    };
  }

  const lastRefresh = timestamps.length > 0 ? timestamps[timestamps.length - 1] : 0;
  if (lastRefresh > 0 && now - lastRefresh < REFRESH_COOLDOWN_MS) {
    const retryAfterMs = REFRESH_COOLDOWN_MS - (now - lastRefresh);
    return {
      allowed: false,
      reason: 'cooldown',
      retryAfterMs,
      retryAfterSec: Math.ceil(retryAfterMs / 1000),
      prunedTimestamps: timestamps
    };
  }

  const inLastHour = timestamps.filter((ts) => now - ts < HOUR_MS);
  if (inLastHour.length >= MAX_MANUAL_REFRESHES_PER_HOUR) {
    const retryAfterMs = HOUR_MS - (now - inLastHour[0]);
    return {
      allowed: false,
      reason: 'hourly-limit',
      retryAfterMs,
      retryAfterSec: Math.ceil(retryAfterMs / 1000),
      prunedTimestamps: timestamps
    };
  }

  if (timestamps.length >= MAX_MANUAL_REFRESHES_PER_DAY) {
    const retryAfterMs = DAY_MS - (now - timestamps[0]);
    return {
      allowed: false,
      reason: 'daily-limit',
      retryAfterMs,
      retryAfterSec: Math.ceil(retryAfterMs / 1000),
      prunedTimestamps: timestamps
    };
  }

  return {
    allowed: true,
    reason: null,
    retryAfterMs: 0,
    retryAfterSec: 0,
    prunedTimestamps: timestamps
  };
}

/**
 * Synchronizes store_config/public and public_stock_meta/chunks respecting the 24-48h cache TTL
 * and client-side rate limiting on manual refreshes.
 * Consumes 0 Firestore reads when cached data is fresh or rate-limited.
 */
export async function syncCatalogData({ forceRefresh = false } = {}) {
  if (inFlightSync) {
    return inFlightSync;
  }

  inFlightSync = (async () => {
    const { configEntry, stockEntry } = await readCachedState();
    const initialTtlHours = clampCacheHours(configEntry?.data?.snapshotCacheHours);
    const hasCache = Boolean(configEntry?.data && stockEntry?.data);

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

    if (forceRefresh) {
      const now = Date.now();
      const rateState = await readRateLimitState();
      const decision = evaluateRateLimit(rateState, now, { hasCache });

      if (!decision.allowed) {
        return {
          config: configEntry?.data || null,
          snapshot: stockEntry?.data || null,
          source: 'rate-limited',
          rateLimitReason: decision.reason,
          retryAfterSec: decision.retryAfterSec,
          cachedAt: stockEntry?.cachedAt || null,
          ttlHours: initialTtlHours,
          error: null
        };
      }

      const nextRateState = hasCache
        ? {
            timestamps: [...decision.prunedTimestamps, now],
            lastColdAttemptAt: rateState.lastColdAttemptAt || 0
          }
        : {
            timestamps: decision.prunedTimestamps,
            lastColdAttemptAt: now
          };
      await writeRateLimitState(nextRateState);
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
  })();

  try {
    return await inFlightSync;
  } finally {
    inFlightSync = null;
  }
}
