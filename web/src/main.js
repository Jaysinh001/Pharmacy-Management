import { syncCatalogData, readCachedState } from './cache.js';
import {
  indexCatalogItems,
  extractCategories,
  filterMedicines
} from './search.js';
import {
  renderStoreConfig,
  renderCategoryOptions,
  renderMedicineResults,
  openMedicineDialog,
  showNetworkAlert
} from './render.js';

const PAGE_SIZE = 40;

const state = {
  config: null,
  snapshot: null,
  indexedItems: [],
  filteredItems: [],
  query: '',
  stockFilter: 'all',
  rxFilter: 'all',
  category: '',
  visibleLimit: PAGE_SIZE
};

function applyFiltersAndRender() {
  state.filteredItems = filterMedicines(state.indexedItems, {
    query: state.query,
    stockFilter: state.stockFilter,
    rxFilter: state.rxFilter,
    category: state.category
  });

  renderMedicineResults({
    items: state.filteredItems,
    totalCatalogCount: state.indexedItems.length,
    visibleLimit: state.visibleLimit,
    config: state.config,
    snapshot: state.snapshot,
    onOpenDetails: (item) => openMedicineDialog(item, state.config, state.snapshot)
  });
}

function hydrateView(config, snapshot, cacheMeta) {
  state.config = config;
  state.snapshot = snapshot;
  state.indexedItems = indexCatalogItems(snapshot?.items || []);
  state.visibleLimit = PAGE_SIZE;

  renderStoreConfig(config, snapshot, cacheMeta);
  renderCategoryOptions(extractCategories(state.indexedItems), state.category);
  applyFiltersAndRender();
}

async function loadData({ forceRefresh = false } = {}) {
  const refreshBtn = document.getElementById('refresh-snapshot-btn');
  if (refreshBtn) {
    refreshBtn.disabled = true;
    refreshBtn.textContent = 'Checking…';
  }

  try {
    // Paint cached data immediately on initial load for instant 2G/3G UX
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

    if (result.config && result.snapshot) {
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
      if (pharmacyNameEl && pharmacyNameEl.textContent === 'Loading Pharmacy…') {
        pharmacyNameEl.textContent = 'Pharmacy Stock Portal';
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
      refreshBtn.textContent = 'Check for Updates';
    }
  }
}

function bindEvents() {
  const searchForm = document.getElementById('search-form');
  const searchInput = document.getElementById('medicine-search-input');
  const clearBtn = document.getElementById('clear-search-btn');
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
      applyFiltersAndRender();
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

  document.querySelectorAll('input[name="stockFilter"]').forEach((radio) => {
    radio.addEventListener('change', (e) => {
      state.stockFilter = e.target.value;
      state.visibleLimit = PAGE_SIZE;
      applyFiltersAndRender();
    });
  });

  document.querySelectorAll('input[name="rxFilter"]').forEach((radio) => {
    radio.addEventListener('change', (e) => {
      state.rxFilter = e.target.value;
      state.visibleLimit = PAGE_SIZE;
      applyFiltersAndRender();
    });
  });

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
      const defaultStock = document.querySelector('input[name="stockFilter"][value="all"]');
      if (defaultStock) defaultStock.checked = true;
      const defaultRx = document.querySelector('input[name="rxFilter"][value="all"]');
      if (defaultRx) defaultRx.checked = true;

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

  // Fallback light-dismiss on backdrop click for browsers without closedby="any"
  if (dialog) {
    dialog.addEventListener('click', (e) => {
      if (e.target === dialog) {
        dialog.close();
      }
    });
  }
}

bindEvents();
loadData();
