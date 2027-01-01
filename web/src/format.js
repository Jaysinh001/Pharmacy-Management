const dateTimeFormatter = new Intl.DateTimeFormat('en-IN', {
  dateStyle: 'medium',
  timeStyle: 'short',
  timeZone: 'Asia/Kolkata'
});

const currencyFormatter = new Intl.NumberFormat('en-IN', {
  style: 'currency',
  currency: 'INR',
  minimumFractionDigits: 2,
  maximumFractionDigits: 2
});

export function formatTimestamp(epochMs) {
  if (!epochMs || !Number.isFinite(epochMs)) return 'Not yet published';
  return `${dateTimeFormatter.format(new Date(epochMs))} IST`;
}

export function formatInr(amount) {
  if (typeof amount !== 'number' || !Number.isFinite(amount)) return '—';
  return currencyFormatter.format(amount);
}

/**
 * Validates theme colors from store_config to prevent CSS injection.
 */
export function sanitizeCssColor(value, fallback) {
  if (typeof value !== 'string') return fallback;
  const trimmed = value.trim();
  if (/^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(trimmed)) {
    return trimmed;
  }
  if (/^(rgb|hsl|oklch|oklab)\([0-9a-zA-Z.,%\s/+-]+\)$/.test(trimmed)) {
    return trimmed;
  }
  return fallback;
}

/**
 * Validates image URLs or compressed raster data URIs (rejects javascript: or SVG data URIs).
 */
export function sanitizeImageUrl(url, fallback) {
  if (typeof url !== 'string' || !url.trim()) return fallback;
  const trimmed = url.trim();
  if (trimmed.startsWith('/') && !trimmed.startsWith('//')) {
    return trimmed;
  }
  if (/^https:\/\/.+/i.test(trimmed)) {
    return trimmed;
  }
  if (/^data:image\/(webp|png|jpeg|jpg);base64,[A-Za-z0-9+/=]+$/i.test(trimmed)) {
    return trimmed;
  }
  return fallback;
}
