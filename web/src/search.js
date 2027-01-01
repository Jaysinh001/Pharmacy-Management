/**
 * Normalizes a barcode field that may be a string or an array of strings.
 */
export function normalizeBarcodes(barcode) {
  if (Array.isArray(barcode)) {
    return barcode.map((b) => String(b).trim()).filter(Boolean);
  }
  if (typeof barcode === 'string' && barcode.trim()) {
    return [barcode.trim()];
  }
  return [];
}

/**
 * Precomputes normalized search text across EVERY product field so multi-word
 * queries match instantaneously on thousands of records without allocations per keystroke.
 */
export function indexCatalogItems(items) {
  if (!Array.isArray(items)) return [];

  return items.map((raw) => {
    const barcodes = normalizeBarcodes(raw.barcode);
    const qty = typeof raw.qty === 'number' && Number.isFinite(raw.qty)
      ? Math.max(0, Math.floor(raw.qty))
      : 0;
    const inStock = typeof raw.inStock === 'boolean' ? raw.inStock && qty > 0 : qty > 0;

    const searchableParts = [
      raw.name,
      raw.generic,
      raw.genericName,
      raw.brand,
      raw.brandName,
      raw.manufacturer,
      raw.category,
      raw.pack,
      raw.packSize,
      raw.composition,
      raw.id,
      ...barcodes
    ]
      .filter((val) => val !== undefined && val !== null && String(val).trim() !== '')
      .map((val) => String(val).toLowerCase());

    return {
      id: raw.id || '',
      name: raw.name || 'Unnamed Medicine',
      generic: raw.generic || raw.genericName || '',
      brand: raw.brand || raw.brandName || '',
      manufacturer: raw.manufacturer || '',
      category: raw.category || '',
      pack: raw.pack || raw.packSize || '',
      composition: raw.composition || '',
      barcodes,
      rx: Boolean(raw.rx ?? raw.requiresPrescription),
      qty,
      inStock,
      ptr: typeof raw.ptr === 'number' ? raw.ptr : null,
      ptc: typeof raw.ptc === 'number' ? raw.ptc : null,
      _nameLower: (raw.name || '').toLowerCase(),
      _genericLower: (raw.generic || raw.genericName || '').toLowerCase(),
      _searchText: searchableParts.join(' ')
    };
  });
}

/**
 * Extracts a sorted list of distinct category names from indexed items.
 */
export function extractCategories(indexedItems) {
  const categories = new Set();
  for (const item of indexedItems) {
    if (item.category) {
      categories.add(item.category);
    }
  }
  return Array.from(categories).sort((a, b) => a.localeCompare(b));
}

/**
 * Filters and ranks medicines across every indexed product field.
 * Out-of-stock items remain searchable and visible unless stockFilter === 'in_stock'.
 */
export function filterMedicines(indexedItems, { query = '', stockFilter = 'all', rxFilter = 'all', category = '' } = {}) {
  const tokens = query
    .trim()
    .toLowerCase()
    .split(/\s+/)
    .filter(Boolean);

  const categoryLower = category.trim().toLowerCase();

  const matches = [];
  for (const item of indexedItems) {
    if (stockFilter === 'in_stock' && !item.inStock) continue;
    if (stockFilter === 'out_of_stock' && item.inStock) continue;
    if (rxFilter === 'rx' && !item.rx) continue;
    if (rxFilter === 'otc' && item.rx) continue;
    if (categoryLower && item.category.toLowerCase() !== categoryLower) continue;

    if (tokens.length > 0) {
      let allMatch = true;
      for (const token of tokens) {
        if (!item._searchText.includes(token)) {
          allMatch = false;
          break;
        }
      }
      if (!allMatch) continue;
    }

    matches.push(item);
  }

  if (tokens.length > 0) {
    const lead = tokens[0];
    matches.sort((a, b) => {
      const aStarts = a._nameLower.startsWith(lead) || a._genericLower.startsWith(lead) ? 0 : 1;
      const bStarts = b._nameLower.startsWith(lead) || b._genericLower.startsWith(lead) ? 0 : 1;
      if (aStarts !== bStarts) return aStarts - bStarts;
      if (a.inStock !== b.inStock) return a.inStock ? -1 : 1;
      return a.name.localeCompare(b.name);
    });
  } else {
    matches.sort((a, b) => {
      if (a.inStock !== b.inStock) return a.inStock ? -1 : 1;
      return a.name.localeCompare(b.name);
    });
  }

  return matches;
}
