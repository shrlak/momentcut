/* Moment Cut · 내 사진 (photos.html)
 * 1) No query: the finished 4-cuts kept on THIS device by the app (IndexedDB 'momentcut-library', written by js/library.js),
 *    for the account signed in on this device (owner 'u:<uid>', read from the Firebase session the app keeps) or, signed
 *    out, the device's own photos (owner 'local'). Read-only: the page never creates, changes or deletes a database.
 *    Below: links to this device's 행사 앨범 (localStorage 'momentcut:eventkit', js/eventkit.js) that are still open.
 * 2) ?album=<22-char id>: a shared online album (server/src/album.js POST /v1/album-view, GET /album/<id>/<photo>.jpg),
 *    the same data the app's guest page shows. Needs the backend in js/backend-config.js; otherwise a calm line.
 * Nothing is uploaded from this page. Text is Korean; js/i18n.js (loaded after) shows it in English when chosen. */
(() => {
  'use strict';
  const $ = (s) => document.querySelector(s);
  const LIB = 'momentcut-library', FB = 'firebaseLocalStorageDb', FB_STORE = 'firebaseLocalStorage';
  const ALBUM_RE = /^[A-Za-z0-9_-]{22}$/, PHOTO_RE = /^[A-Za-z0-9_-]{16}$/;
  const CFG = window.MC_BACKEND || {};
  const API = typeof CFG.API_BASE === 'string' && /^https:\/\/[^/]+$/.test(CFG.API_BASE) && !/REPLACE_ME/.test(CFG.API_BASE) ? CFG.API_BASE : '';
  const KEY = CFG.FIREBASE && typeof CFG.FIREBASE.apiKey === 'string' && !/REPLACE_ME/.test(CFG.FIREBASE.apiKey) ? CFG.FIREBASE.apiKey : '';
  const h = (tag, attrs, ...kids) => {
    const e = document.createElement(tag);
    for (const k in attrs || {}) { const v = attrs[k]; if (v == null || v === false) continue; if (k === 'text') e.textContent = v; else if (k === 'class') e.className = v; else if (k.startsWith('on')) e.addEventListener(k.slice(2), v); else e.setAttribute(k, v === true ? '' : String(v)); }
    for (const c of kids.flat()) if (c != null && c !== false) e.append(c);
    return e;
  };
  let toastT = 0;
  function toast(t) { const el = $('#phToast'); el.textContent = t; el.hidden = false; clearTimeout(toastT); toastT = setTimeout(() => { el.hidden = true; }, 2600); }
  const pad = (n) => String(n).padStart(2, '0');
  const ymd = (t) => { const d = new Date(t); return d.getFullYear() + '.' + pad(d.getMonth() + 1) + '.' + pad(d.getDate()); };
  const ym = (t) => { const d = new Date(t); return d.getFullYear() + '.' + pad(d.getMonth() + 1); };
  const stamp = (t) => { const d = new Date(t); return d.getFullYear() + pad(d.getMonth() + 1) + pad(d.getDate()) + '-' + pad(d.getHours()) + pad(d.getMinutes()) + pad(d.getSeconds()); };

  /* ---------- IndexedDB, read-only: an open that would create the database is aborted ---------- */
  function openExisting(name) {
    return new Promise((res) => {
      let r, made = false;
      try { r = indexedDB.open(name); } catch (e) { res(null); return; }
      r.onupgradeneeded = () => { made = true; try { r.transaction.abort(); } catch (e) { /* ignore */ } };
      r.onsuccess = () => { if (made) { try { r.result.close(); } catch (e) { /* ignore */ } res(null); return; } res(r.result); };
      r.onerror = (e) => { try { e.preventDefault(); } catch (x) { /* ignore */ } res(null); };
      r.onblocked = () => res(null);
    });
  }
  function getAll(db, store) {
    return new Promise((res) => {
      try { const q = db.transaction(store, 'readonly').objectStore(store).getAll(); q.onsuccess = () => res(q.result || []); q.onerror = () => res([]); }
      catch (e) { res([]); }
    });
  }
  function getOne(db, store, key) {
    return new Promise((res) => {
      try { const q = db.transaction(store, 'readonly').objectStore(store).get(key); q.onsuccess = () => res(q.result); q.onerror = () => res(null); }
      catch (e) { res(null); }
    });
  }
  // The account signed in on this device: the Firebase session the app keeps (IndexedDB, else localStorage).
  async function signedInUid() {
    if (!KEY) return null;
    const k = 'firebase:authUser:' + KEY + ':[DEFAULT]';
    let u = null;
    const db = await openExisting(FB);
    if (db) { if (db.objectStoreNames.contains(FB_STORE)) { const row = await getOne(db, FB_STORE, k); u = row && row.value; } db.close(); }
    if (!u) { try { u = JSON.parse(localStorage.getItem(k) || 'null'); } catch (e) { u = null; } }
    return u && typeof u.uid === 'string' && u.uid && !u.isAnonymous ? u.uid : null;
  }

  /* ---------- viewer ---------- */
  const V = { list: [], i: 0, url: '', blobOf: null, nameOf: null };
  let lastFocus = null;
  const canShareFiles = () => { try { return !!(navigator.canShare && navigator.canShare({ files: [new File([new Blob(['x'], { type: 'image/jpeg' })], 'x.jpg', { type: 'image/jpeg' })] })); } catch (e) { return false; } };
  function openViewer(list, i, srcOf, blobOf, nameOf) {
    V.list = list; V.srcOf = srcOf; V.blobOf = blobOf; V.nameOf = nameOf;
    lastFocus = document.activeElement;
    $('#phViewer').hidden = false; document.body.style.overflow = 'hidden';
    $('#phVShare').hidden = !canShareFiles();
    show(i); $('#phVClose').focus();
  }
  async function show(i) {
    V.i = Math.max(0, Math.min(V.list.length - 1, i));
    $('#phVCap').textContent = (V.i + 1) + ' / ' + V.list.length;
    $('#phVPrev').disabled = V.i === 0; $('#phVNext').disabled = V.i === V.list.length - 1;
    const img = $('#phVImg'); img.removeAttribute('src');
    if (V.url) { URL.revokeObjectURL(V.url); V.url = ''; }
    try { const s = await V.srcOf(V.list[V.i]); if (s.revoke) V.url = s.url; img.src = s.url; img.alt = '사진 ' + (V.i + 1); } catch (e) { toast('사진을 열지 못했어요'); }
  }
  function closeViewer() {
    $('#phViewer').hidden = true; document.body.style.overflow = '';
    if (V.url) { URL.revokeObjectURL(V.url); V.url = ''; }
    try { lastFocus && lastFocus.focus(); } catch (e) { /* ignore */ }
  }
  function download(blob, name) { const u = URL.createObjectURL(blob), a = h('a', { href: u, download: name }); document.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(u), 4000); }
  async function saveCur() { try { const b = await V.blobOf(V.list[V.i]); download(b, V.nameOf(V.list[V.i], V.i)); } catch (e) { toast('저장하지 못했어요'); } }
  async function shareCur() {
    try { const b = await V.blobOf(V.list[V.i]), f = new File([b], V.nameOf(V.list[V.i], V.i), { type: b.type || 'image/jpeg' }); await navigator.share({ files: [f], title: 'Moment Cut' }); }
    catch (e) { if (!e || e.name !== 'AbortError') toast('공유하지 못했어요. 저장한 뒤 보내 주세요'); }
  }
  $('#phVClose').addEventListener('click', closeViewer);
  $('#phVPrev').addEventListener('click', () => show(V.i - 1));
  $('#phVNext').addEventListener('click', () => show(V.i + 1));
  $('#phVSave').addEventListener('click', saveCur);
  $('#phVShare').addEventListener('click', shareCur);
  $('#phViewer').addEventListener('keydown', (e) => {
    if (e.key === 'Escape') { e.preventDefault(); closeViewer(); }
    else if (e.key === 'ArrowLeft') show(V.i - 1);
    else if (e.key === 'ArrowRight') show(V.i + 1);
    else if (e.key === 'Tab') {   // keep focus inside the dialog
      const f = [...$('#phViewer').querySelectorAll('button:not([disabled]):not([hidden])')];
      if (!f.length) return; const a = f[0], z = f[f.length - 1];
      if (e.shiftKey && document.activeElement === a) { e.preventDefault(); z.focus(); } else if (!e.shiftKey && document.activeElement === z) { e.preventDefault(); a.focus(); }
    }
  });
  let tx0 = null;
  $('#phViewer').addEventListener('touchstart', (e) => { tx0 = e.touches.length === 1 ? e.touches[0].clientX : null; }, { passive: true });
  $('#phViewer').addEventListener('touchend', (e) => { if (tx0 == null) return; const dx = e.changedTouches[0].clientX - tx0; tx0 = null; if (Math.abs(dx) > 60) show(V.i + (dx < 0 ? 1 : -1)); });

  /* ---------- grid ---------- */
  function grid(list, thumbOf, onOpen) {
    const body = h('div');
    let cur = '', ul = null;
    list.forEach((it, i) => {
      const m = ym(it.ts || Date.now());
      if (m !== cur) { cur = m; body.appendChild(h('h2', { class: 'ph-month', text: m })); ul = h('ul', { class: 'ph-grid' }); body.appendChild(ul); }
      const img = h('img', { alt: '', loading: 'lazy', decoding: 'async' });
      thumbOf(it).then((u) => { if (u) img.src = u; }).catch(() => {});
      ul.appendChild(h('li', null, h('button', { type: 'button', 'aria-label': '사진 크게 보기 · ' + ymd(it.ts || Date.now()), onclick: () => onOpen(i) }, img)));
    });
    return body;
  }
  function empty(title, text, link) {
    return h('div', { class: 'card ph-empty' }, h('h2', { text: title, style: 'font-size:22px' }), h('p', { class: 'muted', text }),
      link ? h('a', { class: 'btn primary', href: link[0], text: link[1] }) : null);
  }

  /* ---------- mode 1: this device ---------- */
  async function mine() {
    const body = $('#phBody'), sub = $('#phSub');
    const uid = await signedInUid().catch(() => null);
    const db = typeof indexedDB !== 'undefined' ? await openExisting(LIB) : null;
    let all = [];
    if (db && db.objectStoreNames.contains('items')) all = (await getAll(db, 'items')).filter((x) => x && typeof x.id === 'string' && typeof x.owner === 'string');
    const mineOwner = uid ? 'u:' + uid : 'local';
    const groups = { mine: all.filter((x) => x.owner === mineOwner), local: uid ? all.filter((x) => x.owner === 'local') : [] };
    let which = groups.mine.length || !groups.local.length ? 'mine' : 'local';
    const tools = $('#phTools');
    const seg = h('div', { class: 'seg', role: 'group', 'aria-label': '보기' });
    if (uid && groups.local.length) {
      [['mine', '내 계정'], ['local', '로그인 전 사진']].forEach(([v, t]) => seg.appendChild(h('button', { type: 'button', 'data-v': v, text: t, 'aria-pressed': v === which ? 'true' : 'false', onclick: () => { which = v; draw(); } })));
      tools.appendChild(seg);
    }
    tools.appendChild(h('a', { class: 'btn ghost small', href: './', text: '새로 찍기' }));
    const urls = [];
    function draw() {
      seg.querySelectorAll('button').forEach((b) => b.setAttribute('aria-pressed', b.dataset.v === which ? 'true' : 'false'));
      urls.splice(0).forEach((u) => URL.revokeObjectURL(u));
      const list = groups[which].slice().sort((a, b) => (b.ts || 0) - (a.ts || 0));
      body.innerHTML = '';
      $('#phKicker').textContent = uid ? (which === 'mine' ? '이 기기에 저장한 내 계정의 네컷' : '로그인하기 전에 이 기기에 저장한 네컷') : '이 기기에 저장한 네컷';
      sub.textContent = list.length ? list.length + '장' : '';
      if (typeof indexedDB === 'undefined') { body.appendChild(empty('이 브라우저에서는 사진을 볼 수 없어요', '사진 보관함을 쓸 수 없는 브라우저예요. 앱에서 네컷을 저장하거나 QR로 폰에 받아 주세요.', ['./', '앱 열기'])); return; }
      if (!list.length) {
        body.appendChild(empty('아직 저장한 네컷이 없어요', uid ? '앱에서 네컷을 완성해 저장하면 여기에 모여요. 사진은 찍은 기기에만 있어서, 다른 기기의 사진은 그 기기에서 볼 수 있어요.' : '앱에서 네컷을 완성해 저장하면 여기에 모여요. 사진은 이 기기에만 있어요.', ['./', '네컷 찍으러 가기']));
      } else {
        const thumbOf = async (it) => { if (it.thumb instanceof Blob) { const u = URL.createObjectURL(it.thumb); urls.push(u); return u; } return null; };
        const blobOf = async (it) => { const b = await getOne(db, 'blobs', it.id); if (b instanceof Blob) return b; if (b && b.buf) return new Blob([b.buf], { type: b.type || it.type || 'image/jpeg' }); throw new Error('missing'); };
        const srcOf = async (it) => ({ url: URL.createObjectURL(await blobOf(it)), revoke: true });
        const nameOf = (it) => 'MomentCut-' + stamp(it.ts || Date.now()) + (/png/.test(it.type || '') ? '.png' : '.jpg');
        body.appendChild(grid(list, thumbOf, (i) => openViewer(list, i, srcOf, blobOf, nameOf)));
      }
      body.appendChild(h('p', { class: 'ph-calm', style: 'margin-top:22px', text: '사진은 이 기기의 브라우저 안에만 있어요. 브라우저 데이터를 지우면 함께 지워지니, 꼭 남기고 싶은 사진은 저장해 두세요.' }));
      albums(body);
    }
    draw();
  }
  function albums(body) {
    let evs = [];
    try { const raw = JSON.parse(localStorage.getItem('momentcut:eventkit') || '{}'); evs = Array.isArray(raw.events) ? raw.events : []; } catch (e) { evs = []; }
    const now = Date.now();
    const list = evs.filter((e) => e && e.album && ALBUM_RE.test(e.album.id || '') && (!e.album.expiresAt || +e.album.expiresAt > now)).slice(0, 20);
    if (!list.length) return;
    const box = h('div', { class: 'ph-albums' });
    list.forEach((e) => box.appendChild(h('a', { class: 'card', href: 'photos.html?album=' + e.album.id },
      h('b', { text: String(e.name || '행사').slice(0, 30), 'data-no-i18n': '' }),
      h('small', { text: e.album.expiresAt ? ymd(+e.album.expiresAt) + '까지' : '공유 앨범' }))));
    body.append(h('h2', { class: 'ph-month', text: '내 행사 앨범' }), box);
  }

  /* ---------- mode 2: a shared album ---------- */
  async function album(id) {
    const body = $('#phBody'), sub = $('#phSub');
    $('#phKicker').textContent = '공유 앨범'; $('#phTitle').textContent = '공유 앨범';
    document.querySelector('nav.links a[aria-current]') && document.querySelector('nav.links a[aria-current]').removeAttribute('aria-current');
    const calm = (t, s) => { sub.textContent = ''; body.innerHTML = ''; body.appendChild(empty(t, s || '', ['./', 'Moment Cut 열기'])); };
    if (!API) { calm('이 앨범은 지금 열 수 없어요.', '앨범을 만든 분께 사진을 받아 주세요.'); return; }
    let data = null, res;
    try {
      const ctl = typeof AbortController === 'function' ? new AbortController() : null;
      const t = ctl ? setTimeout(() => ctl.abort(), 15000) : 0;
      res = await fetch(API + '/v1/album-view', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ albumId: id }), signal: ctl ? ctl.signal : undefined });
      if (t) clearTimeout(t);
      data = await res.json().catch(() => null);
    } catch (e) { calm('앨범을 불러오지 못했어요.', '인터넷 연결을 확인하고 다시 열어 주세요.'); return; }
    if (!res.ok || !data || !data.album) {
      calm(res.status === 404 ? '앨범을 찾지 못했어요.' : res.status === 429 ? '잠시 뒤 다시 열어 주세요.' : '앨범을 불러오지 못했어요.', res.status === 404 ? '링크가 맞는지, 기간이 지나지 않았는지 확인해 주세요.' : '');
      return;
    }
    const A = data.album, photos = (Array.isArray(data.photos) ? data.photos : []).filter((p) => p && PHOTO_RE.test(p.id || ''));
    const title = String(A.title || '').replace(/[\x00-\x1f<>]/g, '').trim().slice(0, 40) || '공유 앨범';
    $('#phTitle').textContent = title; $('#phTitle').setAttribute('data-no-i18n', '');
    try { document.title = title + ' · Moment Cut'; } catch (e) { /* ignore */ }
    sub.textContent = [photos.length + '장', A.expiresAt ? ymd(+A.expiresAt) + '까지 볼 수 있어요' : ''].filter(Boolean).join(' · ');
    const urlOf = (p) => API + '/album/' + id + '/' + p.id + '.jpg';
    const blobOf = async (p) => { const r = await fetch(urlOf(p)); if (!r.ok) throw new Error('http ' + r.status); return r.blob(); };
    const nameOf = (p, i) => 'MomentCut-album-' + String(photos.length - i).padStart(3, '0') + '.jpg';
    body.innerHTML = '';
    if (!photos.length) { body.appendChild(empty('아직 올라온 사진이 없어요', '조금 뒤 다시 열어 주세요.')); return; }
    const list = photos.map((p) => Object.assign({}, p, { ts: +p.ts || Date.now() }));
    body.appendChild(grid(list, async (p) => urlOf(p), (i) => openViewer(list, i, async (p) => ({ url: urlOf(p) }), blobOf, nameOf)));
    body.appendChild(h('p', { class: 'ph-calm', style: 'margin-top:22px', text: 'Moment Cut으로 만든 앨범이에요. 사진을 누르면 크게 보고 저장할 수 있어요.' }));
  }

  let q = null;
  try { q = new URLSearchParams(location.search); } catch (e) { q = new URLSearchParams(''); }
  const aid = q.get('album');
  if (aid != null) { if (ALBUM_RE.test(aid)) album(aid); else { $('#phSub').textContent = ''; $('#phBody').appendChild(empty('링크가 올바르지 않아요.', '받은 링크를 다시 확인해 주세요.', ['./', 'Moment Cut 열기'])); } }
  else mine().catch((e) => { console.warn('[photos]', e); $('#phSub').textContent = ''; $('#phBody').appendChild(empty('사진을 불러오지 못했어요', '페이지를 새로 고쳐 주세요.')); });
  window.MCPhotos = { _t: { openExisting, signedInUid } };
})();
