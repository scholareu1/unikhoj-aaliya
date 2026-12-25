import { createClient, SupabaseClient } from '@supabase/supabase-js';

export const SUPABASE_URL = (import.meta.env?.VITE_SUPABASE_URL || '').trim();
export const SUPABASE_KEY = (import.meta.env?.VITE_SUPABASE_ANON_KEY || '').trim();

export const CUSTOM_SMTP_SENDER = 'noreply@meraj.com.np';
export const CUSTOM_SMTP_HOST = 'smtp.sendgrid.net';
export const CUSTOM_SMTP_PORT = 587;

// Validate that browser-safe Supabase credentials are configured
export const isSupabaseConfigured = (): boolean => {
  return Boolean(
    SUPABASE_URL &&
      SUPABASE_KEY &&
      SUPABASE_URL.startsWith('https://') &&
      !SUPABASE_KEY.startsWith('sb_secret_') &&
      !SUPABASE_URL.includes('unconfigured.invalid')
  );
};

if (!isSupabaseConfigured()) {
  const missingVariables = [
    !SUPABASE_URL ? 'VITE_SUPABASE_URL' : '',
    !SUPABASE_KEY || SUPABASE_KEY.startsWith('sb_secret_') ? 'VITE_SUPABASE_ANON_KEY' : ''
  ].filter(Boolean);
  console.error(
    `[Supabase] Invalid browser configuration (${missingVariables.join(', ') || 'VITE_SUPABASE_URL must be an HTTPS URL'}). Set the VITE_ variables in the local .env and Vercel project settings.`
  );
}

// Singleton Supabase client instance (uses an inert sentinel only if unconfigured so the SPA does not crash on load)
const _supabaseSingleton: SupabaseClient = isSupabaseConfigured()
  ? createClient(SUPABASE_URL, SUPABASE_KEY, {
      auth: {
        persistSession: true,
        autoRefreshToken: true,
        detectSessionInUrl: true
      }
    })
  : createClient('https://unconfigured.invalid', 'unconfigured-anon-key', {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false
      }
    });

export const supabase: SupabaseClient = _supabaseSingleton;

export const getSupabase = (): SupabaseClient => _supabaseSingleton;
