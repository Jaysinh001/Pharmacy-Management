const prefersReducedMotion = () =>
  window.matchMedia('(prefers-reduced-motion: reduce)').matches;

let revealObserver = null;
let supportsDisplayTransition;

function canTransitionDisplay() {
  if (supportsDisplayTransition !== undefined) return supportsDisplayTransition;
  if (!window.CSS?.supports?.('transition-behavior', 'allow-discrete') || !document.body) {
    return false;
  }
  const probe = document.createElement('div');
  probe.style.cssText = 'transition: display 1s allow-discrete !important; display: block;';
  document.body.appendChild(probe);
  void getComputedStyle(probe).display;
  probe.style.display = 'none';
  supportsDisplayTransition = getComputedStyle(probe).display === 'block';
  probe.remove();
  return supportsDisplayTransition;
}

function supportsTopLayerExit() {
  return Boolean(window.CSS?.supports?.('overlay', 'auto')) && canTransitionDisplay();
}

/**
 * Closes a modal <dialog> using native top-layer transitions when supported,
 * or [data-closing] animation fallback when overlay/discrete display is missing.
 */
export async function closeModalWithAnimation(dialog) {
  if (!dialog || !dialog.open) return;

  if (!supportsTopLayerExit() && !prefersReducedMotion()) {
    dialog.setAttribute('data-closing', '');
    const animations = dialog.getAnimations({ subtree: true });
    if (animations.length > 0) {
      await Promise.race([
        Promise.allSettled(animations.map((a) => a.finished)),
        new Promise((resolve) => setTimeout(resolve, 600))
      ]);
    }
    if (!dialog.hasAttribute('data-closing')) return;
    dialog.removeAttribute('data-closing');
  }

  dialog.close();
}

/**
 * Triggers the "Button a tick" micro-interaction with optional temporary label.
 */
export function triggerButtonTick(button, tempLabel, durationMs = 2000) {
  if (!button) return;
  const labelEl = button.querySelector('.btn-label');
  const originalLabel = button.dataset.originalLabel || labelEl?.textContent || '';
  if (!button.dataset.originalLabel && labelEl) {
    button.dataset.originalLabel = originalLabel;
  }

  if (button._tickTimer) {
    clearTimeout(button._tickTimer);
  }

  button.classList.add('is-ticked');
  if (labelEl && tempLabel) {
    labelEl.textContent = tempLabel;
  }

  button._tickTimer = setTimeout(() => {
    button.classList.remove('is-ticked');
    if (labelEl && button.dataset.originalLabel) {
      labelEl.textContent = button.dataset.originalLabel;
    }
  }, durationMs);
}

/**
 * Triggers a gentle "Soft shake" micro-animation on validation or zero-result cues.
 */
export function triggerSoftShake(element) {
  if (!element || prefersReducedMotion()) return;
  element.classList.remove('is-soft-shaking');
  void element.offsetWidth;
  element.classList.add('is-soft-shaking');
  element.addEventListener(
    'animationend',
    () => element.classList.remove('is-soft-shaking'),
    { once: true }
  );
}

/**
 * Positions the sliding pill inside .glide-tabs containers.
 */
export function syncTabGlide(tablistEl) {
  if (!tablistEl) return;
  const activeTab = tablistEl.querySelector('[aria-selected="true"], .active');
  if (!activeTab) return;

  const left = activeTab.offsetLeft;
  const width = activeTab.offsetWidth;
  if (width <= 0) return;

  tablistEl.style.setProperty('--glide-x', `${left}px`);
  tablistEl.style.setProperty('--glide-w', `${width}px`);
  tablistEl.classList.add('is-glide-ready');
}

export function syncAllTabGlides() {
  document.querySelectorAll('.glide-tabs').forEach((tablist) => syncTabGlide(tablist));
}

/**
 * Refreshes IntersectionObserver fallback for growing cards and curtain reveals
 * on browsers without CSS scroll-driven view() timelines.
 */
export function refreshRevealObservers() {
  const supportsViewTimeline = Boolean(
    window.CSS?.supports?.('(animation-timeline: view()) and (animation-range: entry)')
  );

  if (supportsViewTimeline || prefersReducedMotion()) return;

  if (revealObserver) {
    revealObserver.disconnect();
  }

  const targets = document.querySelectorAll(
    '.page-view:not([hidden]) .growing-card, .page-view:not([hidden]) .medicine-list-item, .page-view:not([hidden]) .curtain-reveal'
  );

  if (!targets.length) return;

  revealObserver = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-revealed');
          entry.target.classList.remove('will-reveal');
          revealObserver.unobserve(entry.target);
        }
      }
    },
    { threshold: 0.06, rootMargin: '0px 0px -20px 0px' }
  );

  for (const el of targets) {
    if (!el.classList.contains('is-revealed')) {
      el.classList.add('will-reveal');
      revealObserver.observe(el);
    }
  }
}

function initScrollShrinkFallback() {
  const supportsScrollTimeline = Boolean(
    window.CSS?.supports?.('(animation-timeline: scroll()) and (animation-range: 0% 100%)')
  );

  const header = document.getElementById('site-header');
  const parallaxShapes = Array.from(document.querySelectorAll('.grey-shape[data-parallax]'));

  let ticking = false;
  const updateOnScroll = () => {
    ticking = false;
    if (prefersReducedMotion()) return;

    const y = window.scrollY;
    if (!supportsScrollTimeline) {
      if (header) {
        header.classList.toggle('is-scrolled', y > 24);
      }
      const shrinkRatio = Math.min(1, Math.max(0, y / 300));
      document.documentElement.style.setProperty('--headline-shrink', shrinkRatio.toFixed(3));
    }

    // Subtle parallax drift for Grey Shapes
    for (const shape of parallaxShapes) {
      const speed = Number(shape.dataset.parallax || 0);
      const offset = Math.round(y * speed);
      if (shape.classList.contains('grey-shape-pill-1')) {
        shape.style.transform = `translateY(${offset}px) rotate(-16deg)`;
      } else {
        shape.style.transform = `translateY(${offset}px)`;
      }
    }
  };

  window.addEventListener(
    'scroll',
    () => {
      if (!ticking) {
        ticking = true;
        requestAnimationFrame(updateOnScroll);
      }
    },
    { passive: true }
  );
  updateOnScroll();
}

function initGalleryStretch() {
  const gallery = document.querySelector('.gallery-stretch');
  if (!gallery) return;

  const panels = Array.from(gallery.querySelectorAll('.gallery-panel'));
  const activatePanel = (target) => {
    for (const panel of panels) {
      const active = panel === target;
      panel.classList.toggle('is-expanded', active);
      panel.setAttribute('aria-expanded', String(active));
    }
  };

  for (const panel of panels) {
    panel.addEventListener('click', () => activatePanel(panel));
    panel.addEventListener('focus', () => activatePanel(panel));
  }
}

function initPageCurtainCleanup() {
  const curtain = document.getElementById('page-curtain');
  if (!curtain) return;

  if (prefersReducedMotion()) {
    curtain.remove();
    return;
  }

  setTimeout(() => {
    curtain.remove();
  }, 850);
}

export function initMotionSystem() {
  initPageCurtainCleanup();
  initScrollShrinkFallback();
  initGalleryStretch();
  refreshRevealObservers();
  syncAllTabGlides();

  window.addEventListener('resize', () => {
    requestAnimationFrame(syncAllTabGlides);
  });
}
