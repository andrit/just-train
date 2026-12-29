// ------------------------------------------------------------
// vite.config.ts — Vite build configuration with PWA support
//
// The VitePWA plugin handles all progressive web app requirements:
//   - Generates a manifest.json with app metadata and icons
//   - Creates a service worker that caches assets for offline use
//   - Enables "Add to Home Screen" prompts on iOS and Android
//   - Handles background sync when connectivity returns
// ------------------------------------------------------------

import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import { VitePWA } from 'vite-plugin-pwa'
import { sentryVitePlugin } from '@sentry/vite-plugin'
import { visualizer } from 'rollup-plugin-visualizer'
import path from 'path'

// Source-map upload so production errors symbolicate to TSX file:line. Only
// runs when SENTRY_AUTH_TOKEN is present (Vercel Production env); local and CI
// builds skip it. Maps are 'hidden' (not referenced from the bundle) and are
// deleted after upload so they never ship to browsers.
const sentryUpload = process.env.SENTRY_AUTH_TOKEN
  ? [sentryVitePlugin({
      org:       process.env.SENTRY_ORG,
      project:   process.env.SENTRY_PROJECT,
      authToken: process.env.SENTRY_AUTH_TOKEN,
      release:   { name: process.env.VERCEL_GIT_COMMIT_SHA },
      sourcemaps: { filesToDeleteAfterUpload: ['./dist/**/*.map'] },
    })]
  : []

export default defineConfig({
  plugins: [
    react(),

    VitePWA({
      // Use a custom service worker (src/sw.ts) instead of the auto-generated one.
      // Required for custom event handlers (Background Sync 'sync' event).
      // VitePWA injects the precache manifest into sw.ts at build time
      // at the self.__WB_MANIFEST injection point.
      strategies: 'injectManifest',
      srcDir: 'src',
      filename: 'sw.ts',

      // 'autoUpdate' — the service worker updates silently in the background.
      // The user gets the latest version on their next page load without
      // any prompts or interruption.
      registerType: 'autoUpdate',

      // No injected /registerSW.js — main.tsx registers via virtual:pwa-register
      // so a failed registration is reported to Sentry with a message and tag.
      injectRegister: null,

      // Include these file patterns in the service worker's precache.
      // Everything in the precache is available offline immediately.
      includeAssets: ['favicon.ico', 'apple-touch-icon.png', 'icons/*.png', 'icons/*-maskable.png'],

      // Web App Manifest — defines how the app appears when installed
      // on a home screen (name, icon, colors, display mode).
      manifest: {
        name: 'Just Train',
        short_name: 'Just Train',   // the label under the home-screen icon (≤ 12 chars)
        description: 'A private training record. Log the work, keep going, nothing else.',

        // The URL opened when the user taps the home screen icon
        start_url: '/',

        // 'standalone' makes the app look like a native app:
        // no browser address bar, no navigation buttons
        display: 'standalone',

        // Theme color — affects the status bar on mobile
        theme_color: '#1a1a2e',

        // Background color shown while the app is loading
        background_color: '#1a1a2e',

        // Icons — multiple sizes are required for different devices.
        // Place these PNG files in public/icons/
        // Minimum required: 192x192 and 512x512
        icons: [
          {
            src: '/icons/icon-72x72.png',
            sizes: '72x72',
            type: 'image/png',
          },
          {
            src: '/icons/icon-96x96.png',
            sizes: '96x96',
            type: 'image/png',
          },
          {
            src: '/icons/icon-128x128.png',
            sizes: '128x128',
            type: 'image/png',
          },
          {
            src: '/icons/icon-144x144.png',
            sizes: '144x144',
            type: 'image/png',
          },
          {
            src: '/icons/icon-152x152.png',
            sizes: '152x152',
            type: 'image/png',
          },
          {
            src: '/icons/icon-192x192.png',
            sizes: '192x192',
            type: 'image/png',
            purpose: 'any',
          },
          {
            src: '/icons/icon-192x192-maskable.png',
            sizes: '192x192',
            type: 'image/png',
            purpose: 'maskable',
          },
          {
            src: '/icons/icon-384x384.png',
            sizes: '384x384',
            type: 'image/png',
          },
          {
            src: '/icons/icon-512x512.png',
            sizes: '512x512',
            type: 'image/png',
            purpose: 'any',
          },
          {
            src: '/icons/icon-512x512-maskable.png',
            sizes: '512x512',
            type: 'image/png',
            purpose: 'maskable',
          },
        ],
      },

      // Enable service worker in development so DevTools shows it as active.
      // type: 'module' is required for TypeScript ES module SW files in dev mode.
      devOptions: {
        enabled: true,
        type: 'module',
      },

      // Precache manifest build config — which static assets to include.
      // Runtime caching strategies live in src/sw.ts (injectManifest mode).
      injectManifest: {
        globPatterns: ['**/*.{js,css,html,ico,png,svg,woff2}'],
      },
    }),
    ...sentryUpload,

    // Diagnostic bundle analyzer — only when ANALYZE is set, so normal + Vercel
    // builds are unaffected. Run:  ANALYZE=1 pnpm --filter frontend build
    // → writes (and opens) dist/stats.html with a gzip/brotli treemap.
    ...(process.env.ANALYZE
      ? [visualizer({ filename: 'dist/stats.html', template: 'treemap', gzipSize: true, brotliSize: true, open: true })]
      : []),
  ],

  build: {
    // Hidden maps only when the Sentry upload plugin is active: it uploads them
    // and deletes them from dist. Without the token, no maps at all — otherwise
    // unminified source would be deployed as public (unreferenced) files.
    sourcemap: process.env.SENTRY_AUTH_TOKEN ? 'hidden' : false,
    rollupOptions: {
      output: {
        // Split heavy vendor deps into their own chunks so the main app entry
        // is smaller and each route chunk doesn't repeat shared code.
        manualChunks: {
          'vendor-react':  ['react', 'react-dom', 'react-router-dom'],
          'vendor-query':  ['@tanstack/react-query'],
          'vendor-zustand': ['zustand'],
        },
      },
    },
  },

  resolve: {
    alias: {
      // '@/' maps to 'src/' for clean imports:
      // import { Button } from '@/components/Button'
      '@': path.resolve(__dirname, './src'),

      // Allow importing the shared package without worrying about paths
      '@trainer-app/shared': path.resolve(__dirname, '../../packages/shared/src/index.ts'),
    },
  },

  server: {
    port: 5173,

    // Proxy API requests to the Fastify backend in development.
    // This avoids CORS issues during local development.
    // '/api/v1/clients' → 'http://localhost:3001/api/v1/clients'
    proxy: {
      '/api': {
        target: 'http://localhost:3001',
        changeOrigin: true,
      },
    },
  },
})
