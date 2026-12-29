// React rewrite test: walks the new app (app/dist at /momentcut/next/) and compares its composed strips with the live app's.
import c from '@sparticuz/chromium';
import { chromium } from '/opt/node-tools/node_modules/playwright/index.mjs';
import fs from 'fs'; import path from 'path'; import crypto from 'crypto';
const LIVE = '/mnt/project-files/christmas-4cut', NEXT = process.env.NEXT || '/tmp/react-rw/work/dist';
const FONTS = '/tmp/design/fonts'; const fontCss = fs.readFileSync(FONTS + '/fonts.css', 'utf8');
const types = { '.html':'text/html', '.js':'text/javascript', '.css':'text/css', '.png':'image/png', '.svg':'image/svg+xml', '.json':'application/json', '.webmanifest':'application/manifest+json', '.jpg':'image/jpeg', '.woff2':'font/woff2', '.wasm':'application/wasm' };
export async function open(vp, opts = {}) {
  const b = await chromium.launch({ executablePath: await c.executablePath(), args: [...c.args, '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream', '--autoplay-policy=no-user-gesture-required'], headless: true });
  const ctx = await b.newContext({ viewport: vp, deviceScaleFactor: 1, locale: opts.locale || 'ko-KR', hasTouch: !!opts.touch, isMobile: !!opts.mobile, permissions: ['camera', 'microphone'], reducedMotion: 'reduce' });
  await ctx.route('**/*', async (route) => {
    const u = new URL(route.request().url());
    if (u.hostname === 'app.local') {
      let p = decodeURIComponent(u.pathname);
      const SITE = '/tmp/react-rw/site';
      let file = p.startsWith('/live/momentcut/') ? path.join(LIVE, p.slice('/live/momentcut/'.length)) : p.startsWith('/momentcut/') ? path.join(SITE, p.slice('/momentcut/'.length)) : null;
      if (file && (file.endsWith('/') || file === SITE || file === LIVE)) file = path.join(file, 'index.html');
      if (file && fs.existsSync(file) && fs.statSync(file).isFile()) return route.fulfill({ status: 200, body: fs.readFileSync(file), headers: { 'content-type': types[path.extname(file)] || 'application/octet-stream' } });
      return route.fulfill({ status: 404, body: 'nf' });
    }
    if (u.hostname === 'fonts.googleapis.com') return route.fulfill({ status: 200, body: fontCss, headers: { 'content-type': 'text/css', 'access-control-allow-origin': '*' } });
    if (u.hostname === 'fonts.gstatic.com') { const n = crypto.createHash('md5').update(u.href + '\n').digest('hex').slice(0, 16); const f = FONTS + '/f/' + n; if (fs.existsSync(f)) return route.fulfill({ status: 200, body: fs.readFileSync(f), headers: { 'content-type': 'font/woff2', 'access-control-allow-origin': '*' } }); }
    return route.abort();
  });
  const p = await ctx.newPage();
  const errs = [];
  p.on('pageerror', e => errs.push('PAGEERR ' + e.message.slice(0, 300)));
  p.on('console', m => { if (m.type() === 'error') { const t = m.text(); if (!/ERR_FAILED|Failed to load resource|net::/.test(t)) errs.push('CONSOLE ' + t.slice(0, 300)); } });
  return { b, ctx, p, errs };
}
