import {
  formatTimestamp,
  formatInr,
  sanitizeCssColor,
  sanitizeImageUrl
} from './format.js';

const FONT_PRESETS = {
  'system-clean': 'system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif',
  'readable-serif': 'Georgia, "Times New Roman", Times, serif',
  'humanist-sans': '"Segoe UI", system-ui, -apple-system, sans-serif'
};

function createEl(tag, className, textContent) {
  const el = document.createElement(tag);
  if (className) el.className = className;
  if (textContent !== undefined && textContent !== null) {
    el.textContent = String(textContent);
  }
  return el;
}

function setText(id, value, fallback = '—') {
  const el = document.getElementById(id);
  if (!el) return;
  el.textContent = value !== undefined && value !== null && String(value).trim() !== ''
    ? String(value)
    : fallback;
}

/**
 * Determines whether PTR/PTC pricing should be displayed for the active storeMode.
 * Hospital mode mandates manufacturer, brand, generic, PTR, and PTC per UP Circular FSDA/OC/2026-27/3208.
 */
export function shouldShowPricing(config, snapshot) {
  const mode = config?.storeMode || snapshot?.storeMode || 'retail';
  if (mode === 'hospital') return true;
  return Boolean(config?.retailShowPricing);
}

/**
 * Applies white-label theme tokens and pharmacy/UP compliance details to the page.
 */
export function renderStoreConfig(config, snapshot, cacheMeta = {}) {
  const mode = config?.storeMode || snapshot?.storeMode || 'retail';
  const isHospital = mode === 'hospital';

  // Apply dynamic white-label theme safely via CSS custom properties
  const root = document.documentElement;
  const primary = sanitizeCssColor(config?.theme?.primaryColor, '#0F766E');
  const accent = sanitizeCssColor(config?.theme?.accentColor, '#0284C7');
  const fontStack = FONT_PRESETS[config?.theme?.fontPreset] || FONT_PRESETS['system-clean'];

  root.style.setProperty('--brand-primary', primary);
  root.style.setProperty('--brand-accent', accent);
  root.style.setProperty('--font-sans', fontStack);

  const pharmacyName = config?.pharmacyName || 'Pharmacy Stock Portal';
  document.title = `${pharmacyName} — Medicine Stock & Compliance`;

  setText('pharmacy-name', pharmacyName);
  setText('pharmacy-subtitle', config?.address || 'Browse-only medicine stock availability');

  const modeBadge = document.getElementById('store-mode-badge');
  if (modeBadge) {
    modeBadge.textContent = isHospital ? 'Hospital Pharmacy' : 'Retail Medical Store';
    modeBadge.hidden = false;
  }

  const logoImg = document.getElementById('store-logo');
  if (logoImg) {
    logoImg.src = sanitizeImageUrl(config?.theme?.logoUrl, '/assets/logo-placeholder.svg');
    logoImg.alt = `${pharmacyName} logo`;
    logoImg.onerror = () => {
      if (!logoImg.src.endsWith('/assets/logo-placeholder.svg')) {
        logoImg.src = '/assets/logo-placeholder.svg';
      }
    };
  }

  const bannerEl = document.getElementById('store-banner');
  const bannerTextEl = document.getElementById('store-banner-text');
  if (bannerEl && bannerTextEl) {
    if (config?.bannerText && config.bannerText.trim()) {
      bannerTextEl.textContent = config.bannerText.trim();
      bannerEl.hidden = false;
    } else {
      bannerEl.hidden = true;
    }
  }

  const updatedMs = snapshot?.updatedAtMs || config?.updatedAtMs || null;
  const formattedUpdated = formatTimestamp(updatedMs);
  const lastUpdatedEl = document.getElementById('last-updated-value');
  if (lastUpdatedEl) {
    lastUpdatedEl.textContent = formattedUpdated;
    if (updatedMs) {
      lastUpdatedEl.setAttribute('datetime', new Date(updatedMs).toISOString());
    }
  }

  const cacheBadge = document.getElementById('cache-status-badge');
  if (cacheBadge) {
    if (cacheMeta.source === 'cache') {
      cacheBadge.textContent = 'Offline-ready cache';
    } else if (cacheMeta.source === 'offline-cache') {
      cacheBadge.textContent = 'Cached (Offline)';
    } else {
      cacheBadge.textContent = 'Live synced';
    }
    cacheBadge.hidden = false;
  }

  const disclosureNote = document.getElementById('disclosure-mode-note');
  if (disclosureNote) {
    if (isHospital) {
      disclosureNote.textContent = 'Hospital mode: showing manufacturer, brand, generic, PTR & PTC.';
    } else if (config?.retailShowPricing) {
      disclosureNote.textContent = 'Retail mode: unit stock and reference PTR/PTC shown.';
    } else {
      disclosureNote.textContent = 'Retail mode: exact unit stock shown; pricing available at counter.';
    }
  }

  // UP Circular FSDA/OC/2026-27/3208 Compliance Fields
  setText('comp-pharmacy-name', config?.pharmacyName);
  setText('comp-registered-name', config?.registeredName);
  setText('comp-licence-holder', config?.licenceHolderName);
  setText('comp-form20', config?.form20Number);
  setText('comp-form21', config?.form21Number);
  setText('comp-address', config?.address);
  setText('comp-phone', config?.phone);
  setText('comp-email', config?.email);

  const hoursRow = document.getElementById('comp-hours-row');
  if (hoursRow) {
    if (config?.hours && config.hours.trim()) {
      setText('comp-hours', config.hours.trim());
      hoursRow.hidden = false;
    } else {
      hoursRow.hidden = true;
    }
  }

  const pharmacist = config?.pharmacist || {};
  setText('comp-pharmacist-name', pharmacist.name);
  setText('comp-pharmacist-reg', pharmacist.registrationNumber);
  setText(
    'comp-store-mode',
    isHospital
      ? 'Hospital / In-Patient Pharmacy (Full Disclosure)'
      : 'Retail Medical Store'
  );
  setText('comp-last-updated', formattedUpdated);

  const pharmacistPhoto = document.getElementById('pharmacist-photo');
  if (pharmacistPhoto) {
    pharmacistPhoto.src = sanitizeImageUrl(
      pharmacist.photoUrlOrData,
      '/assets/pharmacist-placeholder.svg'
    );
    pharmacistPhoto.alt = pharmacist.name
      ? `Registered Pharmacist ${pharmacist.name}`
      : 'Registered Pharmacist portrait';
    pharmacistPhoto.onerror = () => {
      if (!pharmacistPhoto.src.endsWith('/assets/pharmacist-placeholder.svg')) {
        pharmacistPhoto.src = '/assets/pharmacist-placeholder.svg';
      }
    };
  }

  setText(
    'return-policy-text',
    config?.returnPolicyText || 'Please enquire at the pharmacy counter regarding return eligibility.'
  );
  setText('footer-store-line', `${config?.registeredName || pharmacyName} • ${config?.address || ''}`);
  setText('footer-cache-hours', cacheMeta.ttlHours || config?.snapshotCacheHours || 24);
}

/**
 * Populates category dropdown options dynamically from loaded items.
 */
export function renderCategoryOptions(categories, selectedValue) {
  const select = document.getElementById('category-filter');
  if (!select) return;

  select.replaceChildren();
  const allOpt = document.createElement('option');
  allOpt.value = '';
  allOpt.textContent = 'All Categories';
  select.appendChild(allOpt);

  for (const cat of categories) {
    const opt = document.createElement('option');
    opt.value = cat;
    opt.textContent = cat;
    if (cat === selectedValue) opt.selected = true;
    select.appendChild(opt);
  }
}

/**
 * Builds a single accessible medicine card (<article>) inside an <li>.
 */
function buildMedicineCard(item, { showPricing, isHospital, onOpenDetails }) {
  const li = document.createElement('li');
  li.className = 'medicine-list-item';

  const article = document.createElement('article');
  article.className = item.inStock ? 'medicine-card' : 'medicine-card is-out-of-stock';

  // Header region
  const header = document.createElement('header');
  header.className = 'med-card-header';

  const titleGroup = document.createElement('div');
  const title = createEl('h3', 'med-name', item.name);
  titleGroup.appendChild(title);

  if (item.generic || isHospital) {
    const genericLabel = item.generic || 'Generic not specified';
    titleGroup.appendChild(createEl('p', 'med-generic', genericLabel));
  }
  header.appendChild(titleGroup);

  const badgeRow = document.createElement('div');
  badgeRow.className = 'badge-row';

  // Stock badge: exact unit quantity always shown publicly
  const stockBadge = createEl(
    'span',
    item.inStock ? 'badge badge-in-stock' : 'badge badge-out-stock',
    item.inStock ? `In Stock: ${item.qty} units` : 'Out of Stock (0 units)'
  );
  badgeRow.appendChild(stockBadge);

  if (item.rx) {
    const rxBadge = createEl('span', 'badge badge-rx', 'Rx / Prescription Required');
    badgeRow.appendChild(rxBadge);
  } else {
    const otcBadge = createEl('span', 'badge badge-otc', 'Non-Rx');
    badgeRow.appendChild(otcBadge);
  }

  header.appendChild(badgeRow);
  article.appendChild(header);

  // Content region: metadata list
  const metaList = document.createElement('dl');
  metaList.className = 'med-meta';

  const addMeta = (label, value, forceShow = false) => {
    if (!forceShow && !value) return;
    const row = document.createElement('div');
    row.className = 'med-meta-row';
    row.appendChild(createEl('dt', null, label));
    row.appendChild(createEl('dd', null, value || '—'));
    metaList.appendChild(row);
  };

  addMeta('Brand', item.brand, isHospital);
  addMeta('Manufacturer', item.manufacturer, isHospital);
  addMeta('Pack / Form', item.pack);
  addMeta('Category', item.category);

  if (item.barcodes.length > 0) {
    addMeta('Barcode', item.barcodes[0]);
  }

  if (showPricing) {
    addMeta('PTR (Retail)', formatInr(item.ptr), isHospital);
    addMeta('PTC (Ceiling/Cost)', formatInr(item.ptc), isHospital);
  }

  article.appendChild(metaList);

  if (item.rx) {
    const rxNote = createEl(
      'p',
      'med-rx-note',
      'Counter Notice: Valid prescription required at billing counter.'
    );
    article.appendChild(rxNote);
  }

  // Footer region
  const footer = document.createElement('footer');
  footer.className = 'med-card-footer';
  const detailsBtn = createEl('button', 'btn-secondary btn-compact med-details-btn', 'View Full Details');
  detailsBtn.type = 'button';
  detailsBtn.setAttribute('aria-label', `View full details for ${item.name}`);
  detailsBtn.addEventListener('click', () => onOpenDetails(item));
  footer.appendChild(detailsBtn);
  article.appendChild(footer);

  li.appendChild(article);
  return li;
}

/**
 * Renders the filtered medicine list with pagination for smooth 2G/3G performance.
 */
export function renderMedicineResults({
  items,
  totalCatalogCount,
  visibleLimit,
  config,
  snapshot,
  onOpenDetails
}) {
  const listEl = document.getElementById('medicine-results');
  const skeletonEl = document.getElementById('loading-skeleton');
  const emptyEl = document.getElementById('empty-state');
  const summaryEl = document.getElementById('results-summary');
  const loadMoreWrap = document.getElementById('load-more-wrap');

  if (skeletonEl) skeletonEl.hidden = true;

  const isHospital = (config?.storeMode || snapshot?.storeMode) === 'hospital';
  const showPricing = shouldShowPricing(config, snapshot);

  if (summaryEl) {
    if (totalCatalogCount === 0) {
      summaryEl.textContent = 'No medicines have been published in the stock list yet.';
    } else if (items.length === totalCatalogCount) {
      summaryEl.textContent = `Showing ${Math.min(visibleLimit, items.length)} of ${totalCatalogCount} medicines`;
    } else {
      summaryEl.textContent = `Found ${items.length} matching medicines (out of ${totalCatalogCount} total)`;
    }
  }

  if (!items.length) {
    if (listEl) {
      listEl.replaceChildren();
      listEl.hidden = true;
    }
    if (loadMoreWrap) loadMoreWrap.hidden = true;
    if (emptyEl) emptyEl.hidden = false;
    return;
  }

  if (emptyEl) emptyEl.hidden = true;
  if (listEl) {
    const slice = items.slice(0, visibleLimit);
    const fragment = document.createDocumentFragment();
    for (const item of slice) {
      fragment.appendChild(
        buildMedicineCard(item, { showPricing, isHospital, onOpenDetails })
      );
    }
    listEl.replaceChildren(fragment);
    listEl.hidden = false;
  }

  if (loadMoreWrap) {
    loadMoreWrap.hidden = items.length <= visibleLimit;
  }
}

/**
 * Opens the native modal <dialog> with complete medicine & compliance fields.
 */
export function openMedicineDialog(item, config, snapshot) {
  const dialog = document.getElementById('medicine-dialog');
  if (!dialog) return;

  const isHospital = (config?.storeMode || snapshot?.storeMode) === 'hospital';
  const showPricing = shouldShowPricing(config, snapshot);

  setText('dialog-med-name', item.name);
  setText('dialog-med-generic', item.generic || item.composition || '');

  const badgesEl = document.getElementById('dialog-badges');
  if (badgesEl) {
    badgesEl.replaceChildren();
    badgesEl.appendChild(
      createEl(
        'span',
        item.inStock ? 'badge badge-in-stock' : 'badge badge-out-stock',
        item.inStock ? `In Stock: ${item.qty} units` : 'Out of Stock (0 units)'
      )
    );
    badgesEl.appendChild(
      createEl(
        'span',
        item.rx ? 'badge badge-rx' : 'badge badge-otc',
        item.rx ? 'Rx / Prescription Required' : 'Non-Rx / General'
      )
    );
  }

  const rxWarningEl = document.getElementById('dialog-rx-warning');
  if (rxWarningEl) {
    rxWarningEl.hidden = !item.rx;
  }

  const detailsEl = document.getElementById('dialog-details-list');
  if (detailsEl) {
    detailsEl.replaceChildren();
    const addDetail = (label, value) => {
      const row = document.createElement('div');
      row.appendChild(createEl('dt', null, label));
      row.appendChild(createEl('dd', null, value || '—'));
      detailsEl.appendChild(row);
    };

    addDetail('Available Unit Quantity', `${item.qty} units`);
    addDetail('Generic Name', item.generic);
    addDetail('Brand Name', item.brand);
    addDetail('Manufacturer', item.manufacturer);
    addDetail('Category', item.category);
    addDetail('Pack Size / Form', item.pack);
    if (item.composition) addDetail('Composition', item.composition);
    addDetail('Barcode(s)', item.barcodes.length ? item.barcodes.join(', ') : '—');
    if (showPricing || isHospital) {
      addDetail('PTR (Price to Retailer / MRP ref.)', formatInr(item.ptr));
      addDetail('PTC (Price to Customer / Rate)', formatInr(item.ptc));
    }
  }

  if (typeof dialog.showModal === 'function') {
    dialog.showModal();
  } else {
    dialog.setAttribute('open', '');
  }
}

export function showNetworkAlert(message, { showRetry = false } = {}) {
  const alertEl = document.getElementById('network-alert');
  const textEl = document.getElementById('network-alert-text');
  const retryEl = document.getElementById('retry-fetch-btn');
  if (!alertEl || !textEl) return;

  if (!message) {
    alertEl.hidden = true;
    return;
  }
  textEl.textContent = message;
  if (retryEl) retryEl.hidden = !showRetry;
  alertEl.hidden = false;
}
