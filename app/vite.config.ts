import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// Preview build for shrlak.github.io/momentcut/next/ (the live site at /momentcut/ is untouched).
// Change `base` to '/momentcut/' only when this app replaces the live one.
export default defineConfig({
  base: process.env.MC_BASE || '/momentcut/next/',
  plugins: [react()],
  build: { outDir: 'dist', emptyOutDir: true, sourcemap: false, chunkSizeWarningLimit: 1200 },
  server: { port: 5173 },
});
