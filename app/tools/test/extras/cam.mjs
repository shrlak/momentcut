import { open } from '../rw-test.mjs';
const [w, h] = (process.argv[2] || '393x852').split('x').map(Number);
const app = process.argv[3] || 'next';
const { b, p, errs } = await open({ width: w, height: h }, { mobile: w < 800, touch: w < 1100 });
await p.addInitScript(() => { localStorage.setItem('momentcut:pose:v1', JSON.stringify({ on: true, order: 'seq', mission: false })); localStorage.setItem('momentcut:pet:v1', JSON.stringify({ on: true, sound: 'squeak', vol: 0.8 }));
  localStorage.setItem('momentcut:gesture:v1', JSON.stringify({ hand: false, voice: true }));
  window.__osc = 0; const C = window.AudioContext; if (C) { const o = C.prototype.createOscillator; C.prototype.createOscillator = function () { window.__osc++; return o.call(this); }; } });
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const D = '/tmp/react-rw/shots-extras/';
const shot = async (n) => { await p.screenshot({ path: `${D}${app}-${n}-${w}x${h}.png` }); console.log('shot', n); };
if (app === 'next') {
  await p.goto('http://app.local/momentcut/next/?demo', { waitUntil: 'load' });
  await p.waitForFunction(() => window.MC && MC._ready && MC.pose, null, { timeout: 30000 });
  await p.click('[data-ed="bday"]'); await sleep(1200); await shot('bday-start');
  await p.goto('http://app.local/momentcut/next/?demo#/shoot'); await sleep(2000);
} else {
  await p.goto('http://app.local/momentcut/index.html?demo', { waitUntil: 'load' });
  await p.waitForFunction(() => window.MC && MC._ready && MC.pose, null, { timeout: 30000 }); await sleep(800);
  await p.evaluate(() => MC.setEdition('bday')); await sleep(1200); await shot('bday-start');
  await p.evaluate(() => { MC.show('s-cam'); MC.openCamera(true); }); await sleep(1500);
}
await p.getByRole('button', { name: /^3초$/ }).first().click(); await sleep(300);
await shot('cam-idle');
await p.getByRole('button', { name: /촬영 시작/ }).first().click();
await sleep(1300); await shot('cam-countdown');
console.log('pose card text:', await p.evaluate(() => { const c = document.querySelector('[class*="card"][aria-hidden="true"], .mcp-card'); return c ? c.textContent : 'none'; }));
console.log('gesture chip:', await p.evaluate(() => { const c = document.querySelector('[class*="chip"], .mcg-chip'); return c ? c.textContent + ' hidden=' + c.hidden : 'none'; }));
await sleep(2500);
console.log('oscillators so far (pet cue):', await p.evaluate(() => window.__osc));
await p.keyboard.press('Escape'); await sleep(500);
await p.getByRole('button', { name: /옵션/ }).first().click(); await sleep(600); await shot('cam-opts');
console.log('opts:', (await p.evaluate(() => { const d = [...document.querySelectorAll('[role=dialog]')].find(x => x.offsetParent || !x.hidden); return d ? d.innerText : ''; })).replace(/\n+/g, ' | ').slice(0, 600));
console.log('ERRORS', errs.length, errs.slice(0, 5));
await b.close();
