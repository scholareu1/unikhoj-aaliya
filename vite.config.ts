import tailwindcss from '@tailwindcss/vite';
import react from '@vitejs/plugin-react';
import path from 'path';
import { defineConfig, loadEnv } from 'vite';

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), '');
  if (mode === 'production') {
    const supabaseUrl = env.VITE_SUPABASE_URL?.trim() || '';
    const supabaseKey = env.VITE_SUPABASE_ANON_KEY?.trim() || '';
    const missingVariables = [
      !supabaseUrl ? 'VITE_SUPABASE_URL' : '',
      !supabaseKey || supabaseKey.startsWith('sb_secret_') ? 'VITE_SUPABASE_ANON_KEY' : ''
    ].filter(Boolean);
    const hasValidSupabaseUrl = /^https:\/\/[^/]+/i.test(supabaseUrl);

    if (missingVariables.length > 0 || !hasValidSupabaseUrl) {
      const invalidUrl = !hasValidSupabaseUrl && !missingVariables.includes('VITE_SUPABASE_URL');
      const requiredVariables = [
        ...missingVariables,
        ...(invalidUrl ? ['VITE_SUPABASE_URL must be a valid HTTPS URL'] : [])
      ];
      throw new Error(
        `[build] Configure valid Supabase browser settings before deploying: ${requiredVariables.join(', ')}. Never use a service-role or secret key in VITE_ variables.`
      );
    }
  }

  return {
    plugins: [react(), tailwindcss()],
    resolve: {
      alias: {
        '@': path.resolve(import.meta.dirname, '.'),
      },
      dedupe: ['react', 'react-dom', 'react/jsx-runtime', 'react/jsx-dev-runtime'],
    },
    optimizeDeps: {
      include: [
        'react',
        'react-dom',
        'react-dom/client',
        'react/jsx-runtime',
        'react/jsx-dev-runtime',
        'lucide-react',
        '@supabase/supabase-js',
        'jspdf',
        'html2canvas',
      ],
    },
    server: {
      // HMR is disabled in AI Studio via DISABLE_HMR env var.
      // Do not modify—file watching is disabled to prevent flickering during agent edits.
      hmr: process.env.DISABLE_HMR !== 'true',
      // Disable file watching when DISABLE_HMR is true to save CPU during agent edits.
      watch: process.env.DISABLE_HMR === 'true' ? null : {},
    },
    build: {
      target: 'es2020',
      cssCodeSplit: true,
      rollupOptions: {
        output: {
          manualChunks(id) {
            if (id.includes('node_modules')) {
              if (id.includes('react') || id.includes('react-dom') || id.includes('scheduler')) {
                return 'vendor-react';
              }
              if (id.includes('@supabase')) {
                return 'vendor-supabase';
              }
              if (id.includes('lucide-react')) {
                return 'vendor-icons';
              }
            }
          },
        },
      },
    },
  };
});
