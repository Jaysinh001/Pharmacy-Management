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

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const samplePath = path.resolve(__dirname, '../../firebase/seed/sample_data.json');
const sample = JSON.parse(await fs.readFile(samplePath, 'utf8'));
const indexed = indexCatalogItems(sample.items);

test('indexCatalogItems indexes all 14 sample medicines with exact quantities', () => {
  assert.equal(indexed.length, 14);
  const oos = indexed.filter((i) => !i.inStock);
  assert.equal(oos.length, 2);
  assert.equal(oos[0].qty, 0);
});

test('filterMedicines matches every product field (name, generic, brand, manufacturer, category, pack, barcode, composition)', () => {
  // Generic + dosage multi-token
  assert.equal(filterMedicines(indexed, { query: 'paracetamol 650' })[0].id, 'med-para-500');
  assert.equal(filterMedicines(indexed, { query: 'calpol 500' })[0].id, 'med-calpol-500');
  // Manufacturer
  assert.equal(filterMedicines(indexed, { query: 'cipla' })[0].id, 'med-montair-lc');
  // Barcode
  assert.equal(filterMedicines(indexed, { query: '8901234500035' })[0].id, 'med-azithro-500');
  // Composition
  assert.equal(filterMedicines(indexed, { query: 'clavulanate' })[0].id, 'med-augmentin-625');
  // Pack size
  assert.equal(filterMedicines(indexed, { query: 'pre-filled pen' })[0].id, 'med-lantus-pen');
  // Category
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
