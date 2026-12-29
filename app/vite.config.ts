import { defineConfig, type Plugin } from 'vite';
import react from '@vitejs/plugin-react';
import path from 'node:path';
// @ts-ignore — plain ESM helper shared with tools/assemble-site.mjs
import { writeSW } from './tools/sw-build.mjs';

// Bases:
//   MC_BASE=/momentcut/  npm run build:root  → the live site at shrlak.github.io/momentcut/ (tools/assemble-site.mjs adds the
//                                              static pages, lib/, frames/ …; .github/workflows/pages.yml deploys it)
//   MC_BASE=/ MC_NATIVE=1 npm run build:app → the iOS Capacitor app (capacitor://localhost/), see app/README.md
//   default /momentcut/next/                 → a side-by-side preview (noindex, no service worker)
const BASE = process.env.MC_BASE || '/momentcut/next/';
const NATIVE = process.env.MC_NATIVE === '1';
const PREVIEW = /\/next\/$/.test(BASE);
const OUT = process.env.MC_OUT || (NATIVE ? 'dist-app' : 'dist');

/** index.html is the real site's head; the preview gets noindex + its own title, the iOS app gets capacitor.js first. */
function shell(): Plugin {
  return {
    name: 'mc-shell',
    transformIndexHtml(html) {
      if (PREVIEW) html = html.replace('<title>Moment Cut</title>', '<meta name="robots" content="noindex">\n<title>Moment Cut (React preview)</title>');
      if (NATIVE) html = html.replace(/<script type="module"/, '<script src="./capacitor.js"></script>\n<script type="module"');
      return html;
    },
  };
}
/** dist/sw.js with the precache list of this build (tools/sw-build.mjs). Not for the iOS app (it registers no worker). */
function sw(): Plugin {
  let outDir = OUT;
  return {
    name: 'mc-sw', apply: 'build',
    configResolved(c) { outDir = path.resolve(c.root, c.build.outDir); },
    closeBundle() { if (!NATIVE) writeSW(outDir); },
  };
}

export default defineConfig({
  base: BASE,
  plugins: [react(), shell(), sw()],
  build: { outDir: OUT, emptyOutDir: true, sourcemap: false, chunkSizeWarningLimit: 1600 },
  server: { port: 5173 },
});
