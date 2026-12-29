// Builds the React app (../app) for the iOS app and assembles mobile/www for Capacitor.
// Usage: npm run build   (then: npx cap sync ios)
import { cpSync, existsSync, readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execSync } from 'node:child_process';

const here = dirname(fileURLToPath(import.meta.url));
const repo = resolve(here, '..', '..');                     // /…/christmas-4cut
const app = process.env.MC_APP_DIR || join(repo, 'app');   // the React app (needs `npm ci` there once)
const out = resolve(here, '..', 'www');

if (!existsSync(join(app, 'node_modules'))) { console.error(`run \`npm ci\` in ${app} first`); process.exit(1); }
// 1) Vite build for capacitor://localhost/ (base /, capacitor.js before the bundle, no service worker) → app/dist-app
execSync('npm run build:app', { cwd: app, stdio: 'inherit' });
// 2) dist-app + the static pages, lib/ (MediaPipe), frames/, icons/, site/ … → www (no sw.js / robots / sitemap / og-image)
execSync(`node "${join(app, 'tools', 'assemble-site.mjs')}" --dist "${join(app, 'dist-app')}" --out "${out}" --native --root "${repo}"`, { stdio: 'inherit' });
// 3) Capacitor core JS (registerPlugin, plugin proxies) — index.html already has <script src="./capacitor.js">
const capCore = resolve(here, '..', 'node_modules', '@capacitor', 'core', 'dist', 'capacitor.js');
if (!existsSync(capCore)) { console.error('node_modules/@capacitor/core missing — run npm install in mobile/'); process.exit(1); }
cpSync(capCore, join(out, 'capacitor.js'));
const html = readFileSync(join(out, 'index.html'), 'utf8');
if (!html.includes('src="./capacitor.js"')) { console.error('www/index.html does not load ./capacitor.js (was app/ built with npm run build:app?)'); process.exit(1); }
for (const dep of ['@capacitor/browser', '@capacitor/app', '@capacitor/share', '@capacitor/haptics', '@capacitor-community/media']) {
  if (!existsSync(resolve(here, '..', 'node_modules', dep))) console.warn(`warning: ${dep} missing — run npm install (login / album save / share / haptics need it)`);
}
console.log('www/ ready: React build + static files. Next: npx cap sync ios');
