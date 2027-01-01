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

const LOW_STOCK_THRESHOLD = 15;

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

function buildStockBadgeText(item) {
  if (!item.inStock) return 'Out of Stock (0 units)';
  if (item.qty <= LOW_STOCK_THRESHOLD) return `Few left: ${item.qty} units`;
  return `In Stock: ${item.qty} units`;
}

function buildStockBadgeClass(item) {
  if (!item.inStock) return 'badge badge-out-stock';
  if (item.qty <= LOW_STOCK_THRESHOLD) return 'badge badge-low-stock';
  return 'badge badge-in-stock';
}

/**
 * Applies white-label theme tokens and pharmacy/UP compliance details across all pages.
 */
export function renderStoreConfig(config, snapshot, cacheMeta = {}) {
  const mode = config?.storeMode || snapshot?.storeMode || 'retail';
  const isHospital = mode === 'hospital';

  const root = document.documentElement;
  const primary = sanitizeCssColor(config?.theme?.primaryColor, '#0F766E');
  const accent = sanitizeCssColor(config?.theme?.accentColor, '#0284C7');
  const fontStack = FONT_PRESETS[config?.theme?.fontPreset] || FONT_PRESETS['system-clean'];

  root.style.setProperty('--brand-primary', primary);
  root.style.setProperty('--brand-accent', accent);
  root.style.setProperty('--font-sans', fontStack);

  const pharmacyName = config?.pharmacyName || 'Licensed Pharmacy';
  document.title = `${pharmacyName} — Medicine Stock & Compliance`;

  setText('pharmacy-name', pharmacyName);
  setText('pharmacy-subtitle', config?.address || 'Medicine stock & pharmacy information');

  const modeBadge = document.getElementById('store-mode-badge');
  if (modeBadge) {
    modeBadge.textContent = isHospital ? 'Hospital Pharmacy' : 'Retail Medical Store';
    modeBadge.hidden = false;
  }

  const heroEyebrow = document.getElementById('hero-eyebrow-text');
  if (heroEyebrow) {
    heroEyebrow.textContent = isHospital
      ? 'Licensed Hospital Pharmacy • Uttar Pradesh'
      : 'Licensed Pharmacy • Uttar Pradesh';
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
    const cleanedBanner = String(config?.bannerText || '')
      .trim()
      .replace(/^browse-only\s+medicine\s+stock\s+portal\.?\s*/i, '');
    if (cleanedBanner) {
      bannerTextEl.textContent = cleanedBanner;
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

  setText('hero-updated-date', formattedUpdated);
  setText('med-page-updated', formattedUpdated);
  setText('comp-last-updated', formattedUpdated);

  const cacheBadge = document.getElementById('cache-status-badge');
  if (cacheBadge) {
    if (cacheMeta.source === 'cache' || cacheMeta.source === 'rate-limited') {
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
      disclosureNote.textContent = 'Retail mode: exact unit stock and reference PTR/PTC shown.';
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

  // About & Contact fields
  setText('about-registered-name', config?.registeredName || pharmacyName);
  if (config?.address) {
    setText('about-subtitle', `Serving patients and families near ${config.address}.`);
  }

  const phone = config?.phone || 'Available at counter';
  setText('home-step-phone', phone);
  setText('contact-phone-display', phone);
  setText('contact-phone', phone);
  setText('contact-address', config?.address);
  setText('contact-email', config?.email);
  setText('contact-hours', config?.hours || 'Confirm store hours by phone');

  const callCard = document.getElementById('contact-call-card');
  if (callCard) {
    const cleanPhone = String(config?.phone || '').replace(/[^+\d]/g, '');
    callCard.href = cleanPhone ? `tel:${cleanPhone}` : '#contact';
  }

  const hoursChip = document.getElementById('comp-hours-chip');
  if (hoursChip) {
    if (config?.hours && config.hours.trim()) {
      setText('comp-hours', config.hours.trim());
      hoursChip.hidden = false;
    } else {
      hoursChip.hidden = true;
    }
  }

  const pharmacist = config?.pharmacist || {};
  const pharmacistName = pharmacist.name || 'Registered Pharmacist';
  setText('hero-pharmacist-name', pharmacistName);
  setText('comp-pharmacist-name', pharmacistName);
  setText('comp-pharmacist-reg', pharmacist.registrationNumber);
  setText('about-pharmacist-name', pharmacistName);
  setText('about-pharmacist-reg', pharmacist.registrationNumber);
  setText(
    'comp-store-mode',
    isHospital
      ? 'Hospital / In-Patient Pharmacy (Full Disclosure)'
      : 'Retail Medical Store'
  );

  const safePhoto = sanitizeImageUrl(
    pharmacist.photoUrlOrData,
    '/assets/pharmacist-placeholder.svg'
  );
  const photoAlt = pharmacist.name
    ? `Registered Pharmacist ${pharmacist.name}`
    : 'Registered Pharmacist portrait';

  for (const photoId of ['pharmacist-photo', 'about-pharmacist-photo']) {
    const photoEl = document.getElementById(photoId);
    if (photoEl) {
      photoEl.src = safePhoto;
      photoEl.alt = photoAlt;
      photoEl.onerror = () => {
        if (!photoEl.src.endsWith('/assets/pharmacist-placeholder.svg')) {
          photoEl.src = '/assets/pharmacist-placeholder.svg';
        }
      };
    }
  }

  setText(
    'return-policy-text',
    config?.returnPolicyText || 'Please enquire at the pharmacy counter regarding return eligibility.'
  );

  // Footer
  setText('footer-store-name', pharmacyName);
  setText('footer-store-line', config?.address || config?.registeredName || '');
  setText('footer-phone-line', config?.phone || '');
  setText('footer-licence-holder', config?.licenceHolderName);
  setText('footer-form20', config?.form20Number);
  setText('footer-form21', config?.form21Number);
  setText('footer-cache-hours', cacheMeta.ttlHours || config?.snapshotCacheHours || 24);
}

/**
 * Populates quick search chips on the Home Hero from live catalog categories.
 */
export function renderHomeQuickChips(categories, onQuickSelect) {
  const wrap = document.getElementById('hero-quick-chips');
  if (!wrap) return;

  wrap.replaceChildren();
  const topCats = categories.slice(0, 4);

  for (const cat of topCats) {
    const btn = createEl('button', 'chip-btn', cat);
    btn.type = 'button';
    btn.addEventListener('click', () => onQuickSelect({ category: cat, query: '' }));
    wrap.appendChild(btn);
  }

  const allBtn = createEl('button', 'chip-btn', 'Browse all stock →');
  allBtn.type = 'button';
  allBtn.addEventListener('click', () => onQuickSelect({ category: '', query: '' }));
  wrap.appendChild(allBtn);
}

/**
 * Populates category dropdown and horizontal "Shop by category" cards with product counts.
 */
export function renderCategoryFilters(indexedItems, categories, selectedValue, onSelectCategory) {
  const select = document.getElementById('category-filter');
  if (select) {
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

  const strip = document.getElementById('category-cards-strip');
  if (!strip) return;

  const counts = new Map();
  for (const item of indexedItems) {
    if (!item.category) continue;
    counts.set(item.category, (counts.get(item.category) || 0) + 1);
  }

  strip.replaceChildren();

  const buildTile = (label, count, value) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = value === selectedValue ? 'category-tile-btn active' : 'category-tile-btn';
    btn.setAttribute('aria-pressed', String(value === selectedValue));
    btn.appendChild(createEl('strong', null, label));
    btn.appendChild(createEl('span', null, `${count} ${count === 1 ? 'product' : 'products'}`));
    btn.addEventListener('click', () => onSelectCategory(value));
    return btn;
  };

  strip.appendChild(buildTile('All products', indexedItems.length, ''));
  for (const cat of categories) {
    strip.appendChild(buildTile(cat, counts.get(cat) || 0, cat));
  }
}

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

  const header = document.createElement('header');
  header.className = 'med-card-header';

  if (item.category) {
    header.appendChild(createEl('span', 'med-cat-pill', item.category));
  }

  const titleGroup = document.createElement('div');
  titleGroup.appendChild(createEl('h2', 'med-name', item.name));

  if (item.generic || isHospital) {
    titleGroup.appendChild(createEl('p', 'med-generic', item.generic || 'Generic not specified'));
  }
  header.appendChild(titleGroup);

  const badgeRow = document.createElement('div');
  badgeRow.className = 'badge-row';

  badgeRow.appendChild(createEl('span', buildStockBadgeClass(item), buildStockBadgeText(item)));
  badgeRow.appendChild(
    createEl(
      'span',
      item.rx ? 'badge badge-rx' : 'badge badge-otc',
      item.rx ? 'Rx / Prescription Required' : 'Non-Rx'
    )
  );

  header.appendChild(badgeRow);
  article.appendChild(header);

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

  if (item.barcodes.length > 0) {
    addMeta('Barcode', item.barcodes[0]);
  }

  if (showPricing) {
    addMeta('PTR (Retail)', formatInr(item.ptr), isHospital);
    addMeta('PTC (Ceiling/Cost)', formatInr(item.ptc), isHospital);
  }

  article.appendChild(metaList);

  if (item.rx) {
    article.appendChild(
      createEl('p', 'med-rx-note', 'Counter Notice: Valid prescription required at billing counter.')
    );
  }

  const footer = document.createElement('footer');
  footer.className = 'med-card-footer';
  const detailsBtn = createEl('button', 'btn-secondary btn-compact med-details-btn', 'View details');
  detailsBtn.type = 'button';
  detailsBtn.setAttribute('aria-label', `View full details for ${item.name}`);
  detailsBtn.addEventListener('click', () => onOpenDetails(item));
  footer.appendChild(detailsBtn);
  article.appendChild(footer);

  li.appendChild(article);
  return li;
}

function buildMedicineTableRow(item, { showPricing, isHospital, onOpenDetails }) {
  const tr = document.createElement('tr');

  const nameCell = document.createElement('td');
  const strongName = createEl('strong', null, item.name);
  nameCell.appendChild(strongName);
  if (item.generic || isHospital) {
    nameCell.appendChild(createEl('div', 'med-generic', item.generic || '—'));
  }
  if (item.rx) {
    const rxTag = createEl('span', 'badge badge-rx', 'Rx');
    rxTag.style.marginTop = '0.25rem';
    nameCell.appendChild(rxTag);
  }
  tr.appendChild(nameCell);

  tr.appendChild(createEl('td', null, item.brand || '—'));
  tr.appendChild(createEl('td', null, item.manufacturer || '—'));

  const ptrCell = createEl('td', 'col-pricing', showPricing ? formatInr(item.ptr) : 'At counter');
  ptrCell.hidden = !showPricing;
  tr.appendChild(ptrCell);

  const ptcCell = createEl('td', 'col-pricing', showPricing ? formatInr(item.ptc) : 'At counter');
  ptcCell.hidden = !showPricing;
  tr.appendChild(ptcCell);

  const stockCell = document.createElement('td');
  stockCell.appendChild(createEl('span', buildStockBadgeClass(item), buildStockBadgeText(item)));
  tr.appendChild(stockCell);

  const actionCell = document.createElement('td');
  const btn = createEl('button', 'btn-secondary btn-compact', 'View');
  btn.type = 'button';
  btn.setAttribute('aria-label', `View full details for ${item.name}`);
  btn.addEventListener('click', () => onOpenDetails(item));
  actionCell.appendChild(btn);
  tr.appendChild(actionCell);

  return tr;
}

/**
 * Renders the filtered medicine list as either Cards or Hospital/Retail Table.
 */
export function renderMedicineResults({
  items,
  totalCatalogCount,
  visibleLimit,
  layoutMode = 'cards',
  config,
  snapshot,
  onOpenDetails
}) {
  const listEl = document.getElementById('medicine-results');
  const tableWrapEl = document.getElementById('medicine-table-wrap');
  const tableBodyEl = document.getElementById('medicine-table-body');
  const tableFootnote = document.getElementById('table-pricing-footnote');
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
    if (tableWrapEl) tableWrapEl.hidden = true;
    if (tableBodyEl) tableBodyEl.replaceChildren();
    if (loadMoreWrap) loadMoreWrap.hidden = true;
    if (emptyEl) emptyEl.hidden = false;
    return;
  }

  if (emptyEl) emptyEl.hidden = true;
  const slice = items.slice(0, visibleLimit);

  if (layoutMode === 'table' && tableWrapEl && tableBodyEl) {
    if (listEl) listEl.hidden = true;

    tableWrapEl.querySelectorAll('th.col-pricing').forEach((th) => {
      th.hidden = !showPricing;
    });
    if (tableFootnote) {
      tableFootnote.hidden = !showPricing;
    }

    const fragment = document.createDocumentFragment();
    for (const item of slice) {
      fragment.appendChild(
        buildMedicineTableRow(item, { showPricing, isHospital, onOpenDetails })
      );
    }
    tableBodyEl.replaceChildren(fragment);
    tableWrapEl.hidden = false;
  } else if (listEl) {
    if (tableWrapEl) tableWrapEl.hidden = true;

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
    badgesEl.appendChild(createEl('span', buildStockBadgeClass(item), buildStockBadgeText(item)));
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

  dialog.removeAttribute('data-closing');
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
