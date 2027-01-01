export const ROUTES = ['home', 'about', 'services', 'medicines', 'contact', 'policies'];

let currentRoute = 'home';

export function normalizeRoute(rawHash) {
  const cleaned = String(rawHash || '')
    .replace(/^#/, '')
    .split('?')[0]
    .trim()
    .toLowerCase();

  if (cleaned === 'catalog-section') return 'medicines';
  if (cleaned === 'compliance-section') return 'home';
  if (cleaned === 'return-policy-section') return 'policies';
  return ROUTES.includes(cleaned) ? cleaned : 'home';
}

export function getCurrentRoute() {
  return currentRoute;
}

function updateNavActiveState(route) {
  const nav = document.getElementById('primary-nav');
  if (!nav) return;

  const items = nav.querySelectorAll('li');
  for (const li of items) {
    const link = li.querySelector('a[data-route-link]');
    const isMatch = link?.dataset.routeLink === route;
    li.classList.toggle('active', Boolean(isMatch));
    if (link) {
      if (isMatch) {
        link.setAttribute('aria-current', 'page');
      } else {
        link.removeAttribute('aria-current');
      }
    }
  }
}

function closeMobileDrawer() {
  const nav = document.getElementById('primary-nav');
  const toggle = document.getElementById('mobile-nav-toggle');
  if (nav) nav.classList.remove('is-open');
  if (toggle) toggle.setAttribute('aria-expanded', 'false');
}

function applyRouteDom(route, direction, { skipSlideClass = false } = {}) {
  const views = document.querySelectorAll('.page-view');
  for (const view of views) {
    const isTarget = view.dataset.route === route;
    view.hidden = !isTarget;
    view.classList.remove('is-slide-forward', 'is-slide-backward');
    if (isTarget && !skipSlideClass && direction) {
      view.classList.add(direction === 'backward' ? 'is-slide-backward' : 'is-slide-forward');
    }
  }
  updateNavActiveState(route);
  closeMobileDrawer();
}

export function initRouter({ onRouteChange } = {}) {
  const initialRoute = normalizeRoute(window.location.hash);
  currentRoute = initialRoute;
  applyRouteDom(initialRoute, null, { skipSlideClass: true });

  const navigateTo = (targetRoute, { updateHash = true, focusMain = false } = {}) => {
    const nextRoute = normalizeRoute(targetRoute);
    if (updateHash && window.location.hash !== `#${nextRoute}`) {
      history.pushState(null, '', `#${nextRoute}`);
    }

    if (nextRoute === currentRoute) {
      closeMobileDrawer();
      onRouteChange?.(nextRoute);
      return;
    }

    const prevIdx = ROUTES.indexOf(currentRoute);
    const nextIdx = ROUTES.indexOf(nextRoute);
    const direction = nextIdx < prevIdx ? 'backward' : 'forward';
    currentRoute = nextRoute;

    const commitUpdate = () => {
      applyRouteDom(nextRoute, direction, {
        skipSlideClass: Boolean(document.startViewTransition)
      });
      window.scrollTo({ top: 0, behavior: 'instant' });
      onRouteChange?.(nextRoute);
    };

    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    if (document.startViewTransition && !reducedMotion) {
      const transition = document.startViewTransition({
        update: commitUpdate,
        types: [direction]
      });
      transition.finished.finally(() => {
        if (focusMain) {
          document.getElementById('main-content')?.focus({ preventScroll: true });
        }
      });
    } else {
      commitUpdate();
      if (focusMain) {
        document.getElementById('main-content')?.focus({ preventScroll: true });
      }
    }
  };

  document.addEventListener('click', (event) => {
    const link = event.target.closest('[data-route-link]');
    if (!link) return;
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;

    event.preventDefault();
    navigateTo(link.dataset.routeLink, { updateHash: true, focusMain: true });
  });

  window.addEventListener('hashchange', () => {
    navigateTo(window.location.hash, { updateHash: false });
  });

  window.addEventListener('popstate', () => {
    navigateTo(window.location.hash, { updateHash: false });
  });

  return { navigateTo };
}
