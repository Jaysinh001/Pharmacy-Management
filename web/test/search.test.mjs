import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import {
  indexCatalogItems,
  extractCategories,
  filterMedicines
} from '../src/search.js';
import {
  sanitizeCssColor,
  sanitizeImageUrl,
  formatInr,
  formatTimestamp
} from '../src/format.js';
import {
  evaluateRateLimit,
  REFRESH_COOLDOWN_MS,
  COLD_RETRY_COOLDOWN_MS,
  MAX_MANUAL_REFRESHES_PER_HOUR,
  MAX_MANUAL_REFRESHES_PER_DAY
} from '../src/cache.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const samplePath = path.resolve(__dirname, '../../firebase/seed/sample_data.json');
const sample = JSON.parse(await fs.readFile(samplePath, 'utf8'));

// Derive public snapshot items from products + non-expired active batches
const snapshotItems = sample.products.map((p) => {
  const qty = p.batches
    .filter((b) => b.daysToExpiry > 0 && b.quantity > 0)
    .reduce((acc, b) => acc + b.quantity, 0);
  return {
    id: p.id,
    name: p.name,
    generic: p.genericName,
    brand: p.brandName,
    manufacturer: p.manufacturer,
    category: p.category,
    pack: p.packSize,
    composition: p.composition,
    barcode: p.barcode,
    rx: p.requiresPrescription,
    inStock: qty > 0,
    qty,
    ptr: p.defaultPtr,
    ptc: p.defaultPtc
  };
});

const indexed = indexCatalogItems(snapshotItems);

test('indexCatalogItems indexes all 26 real products with exact non-expired quantities', () => {
  assert.equal(indexed.length, 26);
  const oos = indexed.filter((i) => !i.inStock);
  assert.equal(oos.length, 2);
  assert.ok(oos.every((i) => i.qty === 0));
  const dolo = indexed.find((i) => i.id === 'med-dolo-650');
  assert.equal(dolo.qty, 148);
});

test('sample_data.json includes 1 admin and 1 staff user', () => {
  assert.equal(sample.users.length, 2);
  assert.equal(sample.users.filter((u) => u.role === 'admin').length, 1);
  assert.equal(sample.users.filter((u) => u.role === 'staff').length, 1);
});

test('filterMedicines matches every product field (name, generic, brand, manufacturer, category, pack, barcode, composition)', () => {
  assert.equal(filterMedicines(indexed, { query: 'paracetamol 650' })[0].id, 'med-dolo-650');
  assert.equal(filterMedicines(indexed, { query: 'calpol 500' })[0].id, 'med-calpol-500');
  assert.equal(filterMedicines(indexed, { query: 'cipla montair' })[0].id, 'med-montair-lc');
  assert.equal(filterMedicines(indexed, { query: '8901234500035' })[0].id, 'med-azithral-500');
  assert.equal(filterMedicines(indexed, { query: 'clavulanate augmentin' })[0].id, 'med-augmentin-625');
  assert.equal(filterMedicines(indexed, { query: 'pre-filled pen' })[0].id, 'med-lantus-pen');
  assert.equal(filterMedicines(indexed, { query: 'electrolytes' })[0].id, 'med-electral-ors');
});

test('out-of-stock medicines remain searchable when stockFilter is all or out_of_stock', () => {
  const allMatches = filterMedicines(indexed, { query: 'cefixime' });
  assert.equal(allMatches.length, 1);
  assert.equal(allMatches[0].inStock, false);
  assert.equal(allMatches[0].qty, 0);

  const inStockOnly = filterMedicines(indexed, { query: 'cefixime', stockFilter: 'in_stock' });
  assert.equal(inStockOnly.length, 0);

  const oosOnly = filterMedicines(indexed, { stockFilter: 'out_of_stock' });
  assert.equal(oosOnly.length, 2);
});

test('rxFilter separates Rx Required and Non-Rx medicines accurately', () => {
  const rx = filterMedicines(indexed, { rxFilter: 'rx' });
  const otc = filterMedicines(indexed, { rxFilter: 'otc' });
  assert.ok(rx.every((i) => i.rx === true));
  assert.ok(otc.every((i) => i.rx === false));
  assert.equal(rx.length + otc.length, indexed.length);
});

test('extractCategories returns sorted unique categories', () => {
  const cats = extractCategories(indexed);
  assert.ok(cats.includes('Antibiotic'));
  assert.ok(cats.includes('Anti-Diabetic'));
  assert.deepEqual(cats, [...cats].sort((a, b) => a.localeCompare(b)));
});

test('format & sanitization helpers reject unsafe CSS colors and image URLs', () => {
  assert.equal(sanitizeCssColor('#0F766E', '#000'), '#0F766E');
  assert.equal(sanitizeCssColor('red; background: url(x)', '#000'), '#000');
  assert.equal(sanitizeImageUrl('/assets/logo.svg', '/fallback.svg'), '/assets/logo.svg');
  assert.equal(sanitizeImageUrl('javascript:alert(1)', '/fallback.svg'), '/fallback.svg');
  assert.equal(sanitizeImageUrl('data:image/svg+xml;base64,abc', '/fallback.svg'), '/fallback.svg');
  assert.match(formatInr(119.25), /119\.25/);
  assert.match(formatTimestamp(Date.UTC(2027, 0, 1, 8, 0, 0)), /IST/);
});

test('evaluateRateLimit enforces cooldown, hourly cap, daily cap, and cold-retry guard', () => {
  const t0 = 1_700_000_000_000;

  // Cold start without cache: allowed initially, blocked within 5s, allowed after 5s
  assert.equal(evaluateRateLimit({ timestamps: [], lastColdAttemptAt: 0 }, t0, { hasCache: false }).allowed, true);
  const coldBlocked = evaluateRateLimit({ timestamps: [], lastColdAttemptAt: t0 }, t0 + 2000, { hasCache: false });
  assert.equal(coldBlocked.allowed, false);
  assert.equal(coldBlocked.reason, 'cooldown');
  assert.equal(coldBlocked.retryAfterSec, 3);
  assert.equal(evaluateRateLimit({ timestamps: [], lastColdAttemptAt: t0 }, t0 + COLD_RETRY_COOLDOWN_MS, { hasCache: false }).allowed, true);

  // Cached cooldown: blocked within 60s, allowed after 60s
  const cooldownBlocked = evaluateRateLimit({ timestamps: [t0] }, t0 + 15_000, { hasCache: true });
  assert.equal(cooldownBlocked.allowed, false);
  assert.equal(cooldownBlocked.reason, 'cooldown');
  assert.equal(cooldownBlocked.retryAfterSec, 45);
  assert.equal(evaluateRateLimit({ timestamps: [t0] }, t0 + REFRESH_COOLDOWN_MS, { hasCache: true }).allowed, true);

  // Hourly cap: 5 manual refreshes within 1 hour blocks the 6th
  const fiveInHour = Array.from({ length: MAX_MANUAL_REFRESHES_PER_HOUR }, (_, i) => t0 + i * 120_000);
  const hourBlocked = evaluateRateLimit({ timestamps: fiveInHour }, t0 + 600_000, { hasCache: true });
  assert.equal(hourBlocked.allowed, false);
  assert.equal(hourBlocked.reason, 'hourly-limit');

  // Daily cap: 10 manual refreshes spread across hours blocks the 11th
  const tenInDay = Array.from({ length: MAX_MANUAL_REFRESHES_PER_DAY }, (_, i) => t0 + i * 3_700_000);
  const dayBlocked = evaluateRateLimit(
    { timestamps: tenInDay },
    tenInDay[tenInDay.length - 1] + REFRESH_COOLDOWN_MS + 1000,
    { hasCache: true }
  );
  assert.equal(dayBlocked.allowed, false);
  assert.equal(dayBlocked.reason, 'daily-limit');
});
