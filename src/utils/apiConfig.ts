/**
 * Resolves the API base URL cleanly for both:
 * - Same-origin full-stack deployments (Express serves SPA + /api/* -> returns '')
 * - Split frontend/backend deployments (Vercel/Netlify frontend -> VITE_API_BASE_URL)
 */
export function resolveApiBaseUrl(rawBase?: string): string {
  const envBase =
    rawBase !== undefined
      ? rawBase
      : typeof import.meta !== 'undefined' && (import.meta as any).env?.VITE_API_BASE_URL
        ? String((import.meta as any).env.VITE_API_BASE_URL)
        : '';
  const cleaned = String(envBase || '').trim().replace(/\/+$/, '');
  if (!cleaned) return '';
  if (cleaned.startsWith('http://') || cleaned.startsWith('https://')) {
    return cleaned;
  }
  return '';
}

export function apiUrl(path: string, rawBase?: string): string {
  const normalizedPath = path.startsWith('/') ? path : `/${path}`;
  const base = resolveApiBaseUrl(rawBase);
  return base ? `${base}${normalizedPath}` : normalizedPath;
}
