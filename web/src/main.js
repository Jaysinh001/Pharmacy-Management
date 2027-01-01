import { syncCatalogData, readCachedState } from './cache.js';
import {
  indexCatalogItems,
  extractCategories,
  filterMedicines
} from './search.js';
import {
  renderStoreConfig,
  renderCategoryFilters,
  renderHomeQuickChips,
  renderMedicineResults,
  openMedicineDialog,
  showNetworkAlert
} from './render.js';
import { initRouter, getCurrentRoute } from './router.js';
import {
  initMotionSystem,
  refreshRevealObservers,
  syncTabGlide,
  syncAllTabGlides,
  triggerButtonTick,
  triggerSoftShake,
  closeModalWithAnimation
} from './motion.js';

const PAGE_SIZE = 40;

const state = {
  config: null,
  snapshot: null,
  indexedItems: [],
  filteredItems: [],
  categories: [],
  query: '',
  stockFilter: 'all',
  rxFilter: 'all',
  category: '',
  layoutMode: 'cards',
  visibleLimit: PAGE_SIZE
};

let routerApi = null;

function setGlideTabSelected(tablistEl, matcherAttr, value) {
  if (!tablistEl) return;
  const tabs = tablistEl.querySelectorAll('[role="tab"]');
  for (const tab of tabs) {
    const selected = tab.dataset[matcherAttr] === value;
    tab.classList.toggle('active', selected);
    tab.setAttribute('aria-selected', String(selected));
  }
  syncTabGlide(tablistEl);
}

function applyFiltersAndRender({ shakeOnEmpty = false } = {}) {
  state.filteredItems = filterMedicines(state.indexedItems, {
    query: state.query,
    stockFilter: state.stockFilter,
    rxFilter: state.rxFilter,
    category: state.category
  });

  renderCategoryFilters(
    state.indexedItems,
    state.categories,
    state.category,
    (nextCat) => {
      state.category = nextCat;
      state.visibleLimit = PAGE_SIZE;
      applyFiltersAndRender();
    }
  );

  renderMedicineResults({
    items: state.filteredItems,
    totalCatalogCount: state.indexedItems.length,
    visibleLimit: state.visibleLimit,
    layoutMode: state.layoutMode,
    config: state.config,
    snapshot: state.snapshot,
    onOpenDetails: (item) => openMedicineDialog(item, state.config, state.snapshot)
  });

  if (shakeOnEmpty && state.filteredItems.length === 0 && state.indexedItems.length > 0) {
    triggerSoftShake(document.getElementById('search-box-row'));
  }

  requestAnimationFrame(() => {
    refreshRevealObservers();
  });
}

function hydrateView(config, snapshot, cacheMeta) {
  state.config = config;
  state.snapshot = snapshot;
  state.indexedItems = indexCatalogItems(snapshot?.items || []);
  state.categories = extractCategories(state.indexedItems);
  state.visibleLimit = PAGE_SIZE;

  renderStoreConfig(config, snapshot, cacheMeta);
  renderHomeQuickChips(state.categories, ({ category, query }) => {
    state.category = category;
    state.query = query;
    state.visibleLimit = PAGE_SIZE;
    const medInput = document.getElementById('medicine-search-input');
    const clearBtn = document.getElementById('clear-search-btn');
    if (medInput) medInput.value = query;
    if (clearBtn) clearBtn.hidden = query.length === 0;
    applyFiltersAndRender();
    routerApi?.navigateTo('medicines');
  });

  applyFiltersAndRender();
}

let cooldownTimer = null;

function formatRetryWait(seconds) {
  if (seconds < 60) return `${seconds}s`;
  const mins = Math.ceil(seconds / 60);
  if (mins < 60) return `${mins}m`;
  const hrs = Math.floor(mins / 60);
  const remMins = mins % 60;
  return remMins > 0 ? `${hrs}h ${remMins}m` : `${hrs}h`;
}

function startRefreshCooldownIndicator(refreshBtn, seconds) {
  const labelEl = refreshBtn?.querySelector('.btn-label');
  if (!refreshBtn || !labelEl) return;

  if (refreshBtn._tickTimer) {
    clearTimeout(refreshBtn._tickTimer);
    refreshBtn._tickTimer = null;
  }
  refreshBtn.classList.remove('is-ticked');

  if (cooldownTimer) {
    clearInterval(cooldownTimer);
    cooldownTimer = null;
  }

  let remaining = Math.max(1, seconds);
  const updateLabel = () => {
    if (remaining <= 0) {
      clearInterval(cooldownTimer);
      cooldownTimer = null;
      labelEl.textContent = 'Check for Updates';
      return;
    }
    labelEl.textContent = remaining < 60 ? `Wait ${remaining}s` : 'Limit reached';
  };

  updateLabel();
  cooldownTimer = setInterval(() => {
    remaining -= 1;
    updateLabel();
  }, 1000);
}

async function loadData({ forceRefresh = false } = {}) {
  const refreshBtn = document.getElementById('refresh-snapshot-btn');
  const labelEl = refreshBtn?.querySelector('.btn-label');

  if (refreshBtn) {
    refreshBtn.disabled = true;
    if (labelEl) labelEl.textContent = 'Checking…';
  }

  let refreshedSuccessfully = false;
  let rateLimitedResult = null;

  try {
    if (!forceRefresh && !state.snapshot) {
      const { configEntry, stockEntry } = await readCachedState();
      if (configEntry?.data && stockEntry?.data) {
        hydrateView(configEntry.data, stockEntry.data, {
          source: 'cache',
          ttlHours: configEntry.data.snapshotCacheHours
        });
      }
    }

    const result = await syncCatalogData({ forceRefresh });

    if (result.source === 'rate-limited') {
      rateLimitedResult = result;
      const waitLabel = formatRetryWait(result.retryAfterSec || 60);

      if (result.config && result.snapshot && !state.snapshot) {
        hydrateView(result.config, result.snapshot, {
          source: 'rate-limited',
          ttlHours: result.ttlHours
        });
      }

      const reasonMsg =
        result.rateLimitReason === 'hourly-limit' || result.rateLimitReason === 'daily-limit'
          ? `Refresh limit reached (${result.rateLimitReason === 'hourly-limit' ? 'max 5 checks/hour' : 'max 10 checks/day'}). Showing cached stock; try again in ${waitLabel}.`
          : `Stock list was just checked. Please wait ${waitLabel} before refreshing again.`;

      showNetworkAlert(reasonMsg, { showRetry: false });
    } else if (result.config && result.snapshot) {
      refreshedSuccessfully = result.source === 'network';
      hydrateView(result.config, result.snapshot, {
        source: result.source,
        ttlHours: result.ttlHours
      });

      if (result.source === 'offline-cache') {
        showNetworkAlert(
          'Showing locally cached medicine stock because the network is unreachable or slow.',
          { showRetry: true }
        );
      } else {
        showNetworkAlert(null);
      }
    } else if (result.error) {
      const skeletonEl = document.getElementById('loading-skeleton');
      if (skeletonEl) skeletonEl.hidden = true;
      const summaryEl = document.getElementById('results-summary');
      if (summaryEl) summaryEl.textContent = 'Unable to load medicine catalog.';
      const pharmacyNameEl = document.getElementById('pharmacy-name');
      if (pharmacyNameEl && pharmacyNameEl.textContent === 'Licensed Pharmacy') {
        pharmacyNameEl.textContent = 'Licensed Pharmacy';
      }
      const subtitleEl = document.getElementById('pharmacy-subtitle');
      if (subtitleEl && subtitleEl.textContent === 'Loading store information…') {
        subtitleEl.textContent = 'Medicine stock & pharmacy information';
      }
      const policyTextEl = document.getElementById('return-policy-text');
      if (policyTextEl && policyTextEl.textContent === 'Loading return policy…') {
        policyTextEl.textContent = 'Return policy will appear once store configuration is published.';
      }
      showNetworkAlert(
        `Could not load pharmacy stock data (${result.error.message || 'network error'}).`,
        { showRetry: true }
      );
    }
  } finally {
    if (refreshBtn) {
      refreshBtn.disabled = false;
      if (rateLimitedResult) {
        triggerSoftShake(refreshBtn);
        startRefreshCooldownIndicator(refreshBtn, rateLimitedResult.retryAfterSec || 60);
      } else {
        if (labelEl) labelEl.textContent = 'Check for Updates';
        if (forceRefresh && refreshedSuccessfully) {
          triggerButtonTick(refreshBtn, 'Up to date');
        }
      }
    }
  }
}

function bindEvents() {
  const mobileToggle = document.getElementById('mobile-nav-toggle');
  const primaryNav = document.getElementById('primary-nav');
  if (mobileToggle && primaryNav) {
    mobileToggle.addEventListener('click', () => {
      const nextOpen = !primaryNav.classList.contains('is-open');
      primaryNav.classList.toggle('is-open', nextOpen);
      mobileToggle.setAttribute('aria-expanded', String(nextOpen));
    });
  }

  // Home Hero Search -> slides to Medicines view with query
  const heroForm = document.getElementById('hero-search-form');
  const heroInput = document.getElementById('hero-search-input');
  const searchInput = document.getElementById('medicine-search-input');
  const clearBtn = document.getElementById('clear-search-btn');

  if (heroForm && heroInput) {
    heroForm.addEventListener('submit', (e) => {
      e.preventDefault();
      const q = heroInput.value.trim();
      state.query = q;
      state.visibleLimit = PAGE_SIZE;
      if (searchInput) searchInput.value = q;
      if (clearBtn) clearBtn.hidden = q.length === 0;
      applyFiltersAndRender({ shakeOnEmpty: true });
      routerApi?.navigateTo('medicines');
    });
  }

  // Medicines Catalog Search
  const searchForm = document.getElementById('search-form');
  const categorySelect = document.getElementById('category-filter');
  const resetBtn = document.getElementById('reset-filters-btn');
  const loadMoreBtn = document.getElementById('load-more-btn');
  const refreshBtn = document.getElementById('refresh-snapshot-btn');
  const retryBtn = document.getElementById('retry-fetch-btn');
  const dialog = document.getElementById('medicine-dialog');

  let debounceTimer = null;

  if (searchForm) {
    searchForm.addEventListener('submit', (e) => {
      e.preventDefault();
      if (debounceTimer) clearTimeout(debounceTimer);
      state.query = searchInput?.value || '';
      state.visibleLimit = PAGE_SIZE;
      applyFiltersAndRender({ shakeOnEmpty: true });
    });
  }

  if (searchInput) {
    searchInput.addEventListener('input', () => {
      const val = searchInput.value;
      if (clearBtn) clearBtn.hidden = val.length === 0;
      if (debounceTimer) clearTimeout(debounceTimer);
      debounceTimer = setTimeout(() => {
        state.query = val;
        state.visibleLimit = PAGE_SIZE;
        applyFiltersAndRender();
      }, 100);
    });
  }

  if (clearBtn && searchInput) {
    clearBtn.addEventListener('click', () => {
      searchInput.value = '';
      clearBtn.hidden = true;
      state.query = '';
      state.visibleLimit = PAGE_SIZE;
      applyFiltersAndRender();
      searchInput.focus();
    });
  }

  // Glide Tabs: Stock Filter
  const stockTabList = document.getElementById('stock-tab-list');
  if (stockTabList) {
    stockTabList.addEventListener('click', (e) => {
      const tab = e.target.closest('[data-stock-filter]');
      if (!tab) return;
      state.stockFilter = tab.dataset.stockFilter;
      state.visibleLimit = PAGE_SIZE;
      setGlideTabSelected(stockTabList, 'stockFilter', state.stockFilter);
      applyFiltersAndRender();
    });
  }

  // Glide Tabs: Rx Filter
  const rxTabList = document.getElementById('rx-tab-list');
  if (rxTabList) {
    rxTabList.addEventListener('click', (e) => {
      const tab = e.target.closest('[data-rx-filter]');
      if (!tab) return;
      state.rxFilter = tab.dataset.rxFilter;
      state.visibleLimit = PAGE_SIZE;
      setGlideTabSelected(rxTabList, 'rxFilter', state.rxFilter);
      applyFiltersAndRender();
    });
  }

  // Glide Tabs: Layout Mode (Cards vs Table)
  const layoutTabList = document.getElementById('layout-tab-list');
  if (layoutTabList) {
    layoutTabList.addEventListener('click', (e) => {
      const tab = e.target.closest('[data-layout-mode]');
      if (!tab) return;
      state.layoutMode = tab.dataset.layoutMode;
      setGlideTabSelected(layoutTabList, 'layoutMode', state.layoutMode);
      applyFiltersAndRender();
    });
  }

  if (categorySelect) {
    categorySelect.addEventListener('change', () => {
      state.category = categorySelect.value;
      state.visibleLimit = PAGE_SIZE;
      applyFiltersAndRender();
    });
  }

  if (resetBtn) {
    resetBtn.addEventListener('click', () => {
      state.query = '';
      state.stockFilter = 'all';
      state.rxFilter = 'all';
      state.category = '';
      state.visibleLimit = PAGE_SIZE;

      if (searchInput) searchInput.value = '';
      if (clearBtn) clearBtn.hidden = true;
      if (categorySelect) categorySelect.value = '';
      setGlideTabSelected(stockTabList, 'stockFilter', 'all');
      setGlideTabSelected(rxTabList, 'rxFilter', 'all');

      applyFiltersAndRender();
      searchInput?.focus();
    });
  }

  if (loadMoreBtn) {
    loadMoreBtn.addEventListener('click', () => {
      state.visibleLimit += PAGE_SIZE;
      applyFiltersAndRender();
    });
  }

  if (refreshBtn) {
    refreshBtn.addEventListener('click', () => loadData({ forceRefresh: true }));
  }

  if (retryBtn) {
    retryBtn.addEventListener('click', () => loadData({ forceRefresh: true }));
  }

  // Copy Address button with Button-a-Tick
  const copyAddrBtn = document.getElementById('copy-address-btn');
  if (copyAddrBtn) {
    copyAddrBtn.addEventListener('click', async () => {
      const address = state.config?.address || document.getElementById('contact-address')?.textContent || '';
      if (!address || address === '—') {
        triggerSoftShake(copyAddrBtn);
        return;
      }
      try {
        await navigator.clipboard?.writeText(address);
        triggerButtonTick(copyAddrBtn, 'Address copied');
      } catch {
        triggerButtonTick(copyAddrBtn, 'Address ready');
      }
    });
  }

  // Contact Ask a Question form (Soft Shake validation + Button a Tick)
  const contactForm = document.getElementById('contact-question-form');
  const contactFeedback = document.getElementById('contact-form-feedback');
  const sendQuestionBtn = document.getElementById('send-question-btn');

  if (contactForm) {
    contactForm.addEventListener('submit', async (e) => {
      e.preventDefault();
      const nameInput = document.getElementById('q-name');
      const phoneInput = document.getElementById('q-phone');
      const msgInput = document.getElementById('q-message');

      const fields = [nameInput, phoneInput, msgInput];
      let firstInvalid = null;

      for (const field of fields) {
        if (!field) continue;
        const invalid = field.value.trim().length < 2;
        field.setAttribute('aria-invalid', String(invalid));
        if (invalid && !firstInvalid) firstInvalid = field;
      }

      if (firstInvalid) {
        if (contactFeedback) {
          contactFeedback.textContent = 'Please enter your name, phone number, and question before continuing.';
          contactFeedback.className = 'form-feedback is-error';
          contactFeedback.hidden = false;
        }
        triggerSoftShake(contactForm);
        firstInvalid.focus();
        return;
      }

      const storeName = state.config?.pharmacyName || 'Pharmacy';
      const formattedText =
        `Enquiry for ${storeName}\n` +
        `Name: ${nameInput.value.trim()}\n` +
        `Phone: ${phoneInput.value.trim()}\n` +
        `Question: ${msgInput.value.trim()}`;

      try {
        await navigator.clipboard?.writeText(formattedText);
      } catch {
        // Clipboard permission optional
      }

      const storeEmail = state.config?.email;
      if (storeEmail && storeEmail.includes('@')) {
        const subject = encodeURIComponent(`Medicine Stock Enquiry — ${storeName}`);
        const body = encodeURIComponent(formattedText);
        window.location.href = `mailto:${storeEmail}?subject=${subject}&body=${body}`;
      }

      if (contactFeedback) {
        contactFeedback.textContent = storeEmail
          ? 'Your enquiry is prepared and copied! Your email client should open, or call the store counter directly.'
          : 'Your enquiry message has been copied! Please call the store counter or paste it in your messaging app.';
        contactFeedback.className = 'form-feedback is-success';
        contactFeedback.hidden = false;
      }

      triggerButtonTick(sendQuestionBtn, 'Message prepared');
    });
  }

  // Native Dialog close + light-dismiss + exit transition fallback
  if (dialog) {
    dialog.addEventListener('cancel', (event) => {
      event.preventDefault();
      closeModalWithAnimation(dialog);
    });

    dialog.querySelectorAll('form[method="dialog"] button').forEach((btn) => {
      btn.addEventListener('click', (event) => {
        event.preventDefault();
        closeModalWithAnimation(dialog);
      });
    });

    dialog.addEventListener('click', (e) => {
      const rect = dialog.getBoundingClientRect();
      const outside =
        e.clientX < rect.left ||
        e.clientX > rect.right ||
        e.clientY < rect.top ||
        e.clientY > rect.bottom;
      if (outside) {
        closeModalWithAnimation(dialog);
      }
    });
  }
}

routerApi = initRouter({
  onRouteChange: (route) => {
    refreshRevealObservers();
    if (route === 'medicines') {
      requestAnimationFrame(syncAllTabGlides);
    }
  }
});

bindEvents();
initMotionSystem();
loadData();
if (getCurrentRoute() === 'medicines') {
  requestAnimationFrame(syncAllTabGlides);
}
