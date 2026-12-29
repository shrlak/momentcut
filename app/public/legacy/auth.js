/* copied verbatim from js/auth.js by tools/extract-engine.mjs */
// Moment Cut login: Sign in with Apple, Google and Kakao on Firebase Auth (free Spark plan), plus account deletion.
// Needs js/backend.js (and lib/firebase.js). Does nothing (no button) while the backend is not configured.
//
// Web, Google / Apple: Firebase signInWithPopup (linkWithPopup when this device has an anonymous user, so the uid stays).
//   If the browser blocks the popup, the Worker's login broker below is used instead (full-page redirect).
// Native app (all providers) and Kakao everywhere: the Worker's login broker (server/src/oauth.js):
//   1. we make a random verifier and send only its SHA-256 (challenge) to  <API_BASE>/auth/start
//   2. the provider page opens in @capacitor/browser (SFSafariViewController / Chrome Custom Tabs) — or the same tab on the web
//   3. the Worker finishes the OAuth exchange and returns a one-time ticket to momentcut://auth/callback?ticket=…
//      (the App plugin's 'appUrlOpen' hands it to us) — or to <app url>?mc_ticket=… on the web
//   4. POST /v1/auth-redeem {ticket, verifier} → Google/Apple: an id token → signInWithCredential / linkWithCredential;
//      Kakao (no Firebase provider): a Firebase custom token → signInWithCustomToken.
// Why not signInWithPopup/Redirect in the app: the Capacitor WebView isn't a browser tab (popups and the authDomain
// iframe don't work reliably there), and Google refuses OAuth inside embedded WebViews. The system browser sheet is allowed.
// If the Google/Apple account already belongs to another Moment Cut user, we simply sign in to that account.
//
// Header button (#slotHeader, next to ⚙️ / 🏠): signed out "로그인" → this sheet; signed in, the profile photo or the
// name's first letter → 내 정보 (js/account.js). Hidden on guest routes (body.mcs-guest), in 행사 모드 and while shooting.
// Account deletion: the Worker removes our data (and cancels web subscriptions); the Firebase user is deleted by the
// Worker when it has the service-account key, otherwise here with the user's own fresh ID token (accounts:delete).
// API: MC.auth = { open(), user(), signedIn(), signIn(provider), signOut(), deleteAccount() }
(() => {
  'use strict';
  const MC = window.MC;
  if (!MC || !MC.backend || !MC.backend.configured) return;
  const B = MC.backend;
  const auth = B.client;
  const F = B.firebase;
  const CFG = window.MC_BACKEND || {};
  const C = window.Capacitor;
  const native = B.native;
  const platform = (() => { try { return C.getPlatform(); } catch (e) { return 'web'; } })();
  const REDIRECT_NATIVE = CFG.NATIVE_REDIRECT || 'momentcut://auth/callback';
  const LS_PENDING = 'mc_auth_pending';

  function plugin(name) {
    if (!C) return null;
    if (C.Plugins && C.Plugins[name]) return C.Plugins[name];
    if (typeof C.registerPlugin === 'function') { try { return C.registerPlugin(name); } catch (e) { /* fall through */ } }
    return null;
  }
  const Browser = native ? plugin('Browser') : null;
  const App = native ? plugin('App') : null;

  const toast = (t) => { try { MC.toast(t); } catch (e) { console.info(t); } };
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const lsGet = (k) => { try { return localStorage.getItem(k); } catch (e) { return null; } };
  const lsSet = (k, v) => { try { if (v == null) localStorage.removeItem(k); else localStorage.setItem(k, v); } catch (e) { /* ignore */ } };
  const webRedirect = () => CFG.WEB_REDIRECT || (typeof MC.appBase === 'function' ? MC.appBase() : location.origin + location.pathname);
  const b64url = (bytes) => btoa(String.fromCharCode.apply(null, Array.from(bytes))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');

  const PROVIDERS = {
    apple: { label: 'Apple', button: 'Apple로 로그인' },
    google: { label: 'Google', button: 'Google 계정으로 로그인' },
    kakao: { label: '카카오', button: '카카오 로그인' }
  };
  // Official-style marks (Apple: white logo on black; Google: four-colour G on white; Kakao: black bubble on #FEE500).
  const ICON = {
    apple: '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M16.37 1.43c0 1.14-.49 2.27-1.18 3.08-.74.9-1.99 1.57-2.99 1.57-.12 0-.23-.02-.3-.03-.01-.06-.04-.22-.04-.39 0-1.15.57-2.27 1.21-2.98.8-.94 2.14-1.64 3.25-1.68.03.13.05.28.05.43zm4.56 15.71c-.03.07-.46 1.58-1.52 3.12-.94 1.34-1.94 2.71-3.43 2.71-1.52 0-1.9-.88-3.63-.88-1.7 0-2.3.91-3.67.91-1.38 0-2.33-1.26-3.43-2.8-1.29-1.82-2.32-4.63-2.32-7.28 0-4.28 2.8-6.55 5.55-6.55 1.45 0 2.68.95 3.6.95.87 0 2.22-1.01 3.9-1.01.61 0 2.89.06 4.37 2.19-.13.09-2.38 1.37-2.38 4.19 0 3.26 2.85 4.42 2.96 4.45z"/></svg>',
    google: '<svg viewBox="0 0 48 48" aria-hidden="true"><path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/><path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/><path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/><path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/></svg>',
    kakao: '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="#000" d="M12 3C6.48 3 2 6.48 2 10.78c0 2.78 1.86 5.21 4.66 6.59-.15.52-.97 3.36-1 3.58 0 0-.02.17.09.23.1.06.23.01.23.01.3-.04 3.48-2.28 4.03-2.67.64.09 1.3.14 1.99.14 5.52 0 10-3.48 10-7.78S17.52 3 12 3z"/></svg>',
    user: '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M12 12a4.5 4.5 0 1 0 0-9 4.5 4.5 0 0 0 0 9zm0 2.25c-4.1 0-8.25 2.06-8.25 5.25 0 .83.67 1.5 1.5 1.5h13.5c.83 0 1.5-.67 1.5-1.5 0-3.19-4.15-5.25-8.25-5.25z"/></svg>'
  };

  /* ---------- user helpers ---------- */
  const isReal = (u) => !!(u && !u.is_anonymous);
  const providerOf = (u) => (u && PROVIDERS[u.provider] ? u.provider : null);
  function nameOf(u) {
    const n = u && u.name;
    if (n) return String(n).trim().slice(0, 40);
    const email = u && u.email;
    if (email && !/privaterelay\.appleid\.com$/i.test(email)) return String(email).split('@')[0].slice(0, 40);
    return '내 계정';
  }
  function orderedProviders() {
    const want = Array.isArray(CFG.PROVIDERS) && CFG.PROVIDERS.length ? CFG.PROVIDERS : ['apple', 'google', 'kakao'];
    const list = want.filter((p) => PROVIDERS[p]);
    // App Store guideline 4.8: on iOS, Sign in with Apple must be offered whenever Google/Kakao are.
    if (platform === 'ios' && !list.includes('apple')) list.unshift('apple');
    return list;
  }

  /* ---------- errors ---------- */
  function errKind(e) {
    const c = String((e && e.code) || '');
    if (/popup-closed-by-user|cancelled-popup-request|user-cancelled|^cancelled$/.test(c)) return 'cancelled';
    if (/popup-blocked|operation-not-supported-in-this-environment|web-storage-unsupported/.test(c)) return 'popup_blocked';
    if (/credential-already-in-use|account-exists-with-different-credential|email-already-in-use/.test(c)) return 'in_use';
    if (/operation-not-allowed|provider_disabled|invalid-oauth-client-id|unauthorized-domain/.test(c)) return 'provider_disabled';
    if (/too-many-requests|rate_limited/.test(c)) return 'rate_limited';
    return c || 'unknown';
  }
  function koError(kind) {
    return kind === 'provider_disabled' ? '이 로그인 방법은 아직 준비 중이에요.'
      : kind === 'cancelled' ? '로그인을 취소했어요.'
      : kind === 'rate_limited' ? '요청이 너무 많아요. 잠시 뒤 다시 해 주세요.'
      : kind === 'in_use' ? '같은 이메일로 다른 방법으로 가입한 계정이 있어요. 처음 가입한 방법으로 로그인해 주세요.'
      : '로그인하지 못했어요. 잠시 뒤 다시 시도해 주세요.';
  }

  /* ---------- Firebase credentials ---------- */
  function popupProvider(p) {
    if (p === 'google') { const g = new F.GoogleAuthProvider(); g.setCustomParameters({ prompt: 'select_account' }); return g; }
    const a = new F.OAuthProvider('apple.com'); a.addScope('email'); a.addScope('name'); a.setCustomParameters({ locale: 'ko_KR' }); return a;
  }
  const credentialFromError = (p, e) => { try { return p === 'google' ? F.GoogleAuthProvider.credentialFromError(e) : F.OAuthProvider.credentialFromError(e); } catch (x) { return null; } };

  // Link to the anonymous user when there is one (uid stays), else sign in. Already someone else's → sign in to that account.
  async function useCredential(p, cred) {
    const cur = auth.currentUser;
    if (cur && cur.isAnonymous) {
      try { return await F.linkWithCredential(cur, cred); }
      catch (e) {
        if (errKind(e) !== 'in_use' || !/credential-already-in-use/.test(String(e.code))) throw e;
        return F.signInWithCredential(auth, credentialFromError(p, e) || cred);
      }
    }
    return F.signInWithCredential(auth, cred);
  }

  /* ---------- sign in ---------- */
  let busy = false;
  async function signIn(provider) {
    if (!PROVIDERS[provider] || busy) return;
    busy = true; setSheetBusy(true, provider);
    let leaving = false;
    try {
      if (!native && provider !== 'kakao') {
        // Must run synchronously inside the click, or Safari blocks the popup: no awaits before this call.
        const prov = popupProvider(provider);
        const cur = auth.currentUser;
        try {
          if (cur && cur.isAnonymous) {
            try { await F.linkWithPopup(cur, prov, F.browserPopupRedirectResolver); }
            catch (e) {
              if (!/credential-already-in-use/.test(String(e && e.code))) throw e;
              const cred = credentialFromError(provider, e);
              if (!cred) throw e;
              await F.signInWithCredential(auth, cred);
            }
          } else await F.signInWithPopup(auth, prov, F.browserPopupRedirectResolver);
          await afterSignIn({});
          return;
        } catch (e) {
          if (errKind(e) !== 'popup_blocked') throw e;
          console.warn('[auth] popup blocked, using redirect login');
        }
      }
      await startBroker(provider);
      leaving = !native;
    } catch (e) {
      console.warn('[auth] sign-in', e);
      setSheetMsg(koError(errKind(e)));
    } finally {
      busy = false;
      if (!leaving) setSheetBusy(false);
    }
  }

  async function startBroker(provider) {
    const verifier = b64url(crypto.getRandomValues(new Uint8Array(32)));
    const challenge = b64url(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier))));
    lsSet(LS_PENDING, JSON.stringify({ provider, verifier, at: Date.now() }));
    const q = new URLSearchParams({ provider, return: native ? 'native' : 'web', challenge });
    if (!native) q.set('web', webRedirect());
    const url = B.apiBase + '/auth/start?' + q.toString();
    if (native) {
      if (!Browser) throw new Error('Browser plugin missing');
      await Browser.open({ url, presentationStyle: 'popover' });
    } else location.assign(url);
  }

  function readPending() {
    const p = (() => { try { return JSON.parse(lsGet(LS_PENDING) || 'null'); } catch (e) { return null; } })();
    lsSet(LS_PENDING, null);
    return p && p.verifier && Date.now() - p.at < 15 * 60 * 1000 ? p : null;
  }

  const handled = new Set();
  async function redeem(ticket) {
    if (!ticket || handled.has(ticket)) return;
    handled.add(ticket);
    const pending = readPending();
    if (!pending) { openSheet(); setSheetMsg(koError('unknown')); return; }
    openSheet(); setSheetBusy(true, pending.provider);
    try {
      const r = await B.invoke('auth-redeem', { ticket, verifier: pending.verifier });
      if (r.provider === 'google') await useCredential('google', F.GoogleAuthProvider.credential(r.idToken));
      else if (r.provider === 'apple') await useCredential('apple', new F.OAuthProvider('apple.com').credential({ idToken: r.idToken, rawNonce: r.rawNonce }));
      else if (r.provider === 'kakao') await F.signInWithCustomToken(auth, r.customToken);
      else throw new Error('unknown provider');
      await afterSignIn(r);
    } catch (e) {
      console.warn('[auth] redeem', e);
      setSheetMsg(koError(errKind(e)));
    } finally { setSheetBusy(false); }
  }

  // Native deep link: momentcut://auth/callback?ticket=… (or ?error=…)
  async function handleCallback(url) {
    if (!url || String(url).toLowerCase().indexOf(REDIRECT_NATIVE.toLowerCase()) !== 0) return false;
    try { if (Browser) await Browser.close(); } catch (e) { /* already closed */ }
    let params;
    try { params = new URL(url).searchParams; } catch (e) { return true; }
    const err = params.get('error');
    if (err) { lsSet(LS_PENDING, null); openSheet(); setSheetMsg(koError(err === 'cancelled' ? 'cancelled' : err)); busy = false; setSheetBusy(false); return true; }
    const ticket = params.get('ticket');
    if (ticket && /^[A-Za-z0-9_-]{43}$/.test(ticket)) await redeem(ticket);
    return true;
  }

  async function afterSignIn(r) {
    const u = auth.currentUser;
    // Names the provider gave us that Firebase doesn't store by itself (Kakao nickname; Apple sends the name once).
    if (u && r && (r.displayName || r.photoURL)) {
      const upd = {};
      if (r.displayName && !u.displayName) upd.displayName = r.displayName;
      if (r.photoURL && !u.photoURL) upd.photoURL = r.photoURL;
      if (Object.keys(upd).length) { try { await F.updateProfile(u, upd); } catch (e) { console.warn('[auth] profile', e && e.code); } }
    }
    const m = await B.refreshUser();
    closeSheet();
    if (isReal(m)) toast(nameOf(m) + '님, 로그인했어요');
    render(m);
  }

  async function signOut() {
    try { await F.signOut(auth); } catch (e) { console.warn('[auth] sign-out', e); }
    closeSheet();
    toast('로그아웃했어요');
    render(null);
  }

  // App Store guideline 5.1.1(v): in-app account deletion.
  //  1. Firebase wants a sign-in from the last 5 minutes before a user can be deleted: on the web an older one first asks
  //     for one more Google sign-in (a popup, so it runs straight from a tap; view 'reauth').
  //  2. The Worker removes our rows, media and market listings and cancels running web subscriptions at Stripe; with its
  //     service-account key it deletes the Firebase user too (authDeleted). Without the key (org policy) it answers
  //     not_configured (older Worker) or {authDeleted:false}.
  //  3. Otherwise the Firebase user is deleted here: F.deleteUser when lib/firebase.js has it, else Identity Toolkit
  //     accounts:delete with the user's own ID token (what deleteUser does inside the SDK).
  const RECENT_MS = 4.5 * 60000;
  let delUid = null;
  let cleanedUid = null;   // the Worker already removed this uid's data (a retry after a fresh sign-in must not call it again)
  function recentSignIn(u) {
    const t = Date.parse((u && u.metadata && u.metadata.lastSignInTime) || '');
    return !!t && Date.now() - t < RECENT_MS;
  }
  const canPopup = () => !native && typeof F.signInWithPopup === 'function';
  const webSubRunning = () => {
    try { const st = MC.billing && MC.billing.state && MC.billing.state(); const sb = st && st.sub; return !!(sb && sb.active && sb.renews && !sb.test && !native); } catch (e) { return false; }
  };
  async function deleteAuthUser(u) {
    if (typeof F.deleteUser === 'function') return F.deleteUser(u);
    const key = CFG.FIREBASE && CFG.FIREBASE.apiKey;
    const idToken = await F.getIdToken(u, true);
    const r = await fetch('https://identitytoolkit.googleapis.com/v1/accounts:delete?key=' + encodeURIComponent(key), {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ idToken })
    });
    if (r.ok) return true;
    let msg = ''; try { msg = String(((await r.json()).error || {}).message || ''); } catch (e) { /* ignore */ }
    if (/USER_NOT_FOUND/.test(msg)) return true;
    throw Object.assign(new Error(msg || 'HTTP ' + r.status), { code: /CREDENTIAL_TOO_OLD|TOKEN_EXPIRED|INVALID_ID_TOKEN/.test(msg) ? 'auth/requires-recent-login' : 'auth/delete-failed' });
  }
  // the 계정 삭제 button: a recent sign-in first, then the deletion
  function confirmDelete() {
    const u = auth.currentUser;
    if (!u || u.isAnonymous) { view = 'login'; return draw(); }
    if (!recentSignIn(u)) { view = 'reauth'; draw(); return; }
    return deleteAccount();
  }
  // "Google로 다시 확인": must run synchronously inside the tap (Safari blocks popups after an await)
  function reauth() {
    const u = auth.currentUser;
    if (!u || !canPopup()) return;
    const p = providerOf(B.user()) === 'apple' ? 'apple' : 'google';
    const prov = popupProvider(p);
    if (p === 'google' && u.email) { try { prov.setCustomParameters({ prompt: 'select_account', login_hint: u.email }); } catch (e) { /* ignore */ } }
    delUid = u.uid;
    setSheetBusy(true);
    F.signInWithPopup(auth, prov, F.browserPopupRedirectResolver).then(async () => {
      if (!auth.currentUser || auth.currentUser.uid !== delUid) {
        await B.refreshUser().catch(() => null);
        view = 'me'; draw();
        setSheetMsg('다른 계정으로 로그인했어요. 아무것도 지우지 않았어요. 지우려던 계정으로 다시 해 주세요.');
        return;
      }
      await deleteAccount();
    }).catch((e) => { setSheetBusy(false); setSheetMsg(errKind(e) === 'cancelled' ? '확인을 취소했어요. 아무것도 지우지 않았어요.' : koError(errKind(e))); });
  }
  async function deleteAccount() {
    const u = auth.currentUser;
    if (!u) return;
    build();                 // the result is shown in the sheet (also when called without it open)
    if (sheet.hidden) { view = 'delete'; draw(); lastFocus = document.activeElement; sheet.hidden = false; }
    setSheetBusy(true);
    let authDeleted = false, serverDone = cleanedUid === u.uid;
    try {
      if (!serverDone) try {
        const r = await B.invoke('delete-account', { confirm: 'DELETE', clientDeletesAuth: true });
        serverDone = true; cleanedUid = u.uid;
        authDeleted = !!(r && r.authDeleted === true) || (r && r.authDeleted === undefined);   // an older Worker with the key deletes it
      } catch (e) {
        if (!(e && (e.code === 'not_configured' || e.status === 503))) throw e;
        // The Worker can't clean up yet. Never leave a web subscription charging a deleted account.
        if (webSubRunning()) {
          view = 'subfirst'; draw();
          return;
        }
      }
      if (!authDeleted) await deleteAuthUser(u);
      try { await F.signOut(auth); } catch (e) { /* user is gone */ }
      lsSet(LS_PENDING, null);
      try { document.dispatchEvent(new CustomEvent('mc:account-deleted', { detail: { server: serverDone } })); } catch (e) { /* ignore */ }
      view = serverDone ? 'deleted' : 'deleted-local';
      draw();
      toast('계정을 삭제했어요');
      render(null);
    } catch (e) {
      console.warn('[auth] delete', e && (e.code || e.message));
      if (e && e.code === 'auth/requires-recent-login' && canPopup()) { view = 'reauth'; draw(); setSheetMsg('보안을 위해 한 번 더 로그인해 주세요.'); return; }
      if (e && e.code === 'auth/requires-recent-login') { setSheetMsg('보안을 위해 로그아웃한 뒤 다시 로그인하고, 5분 안에 계정 삭제를 눌러 주세요.'); return; }
      setSheetMsg(e && e.code === 'rate_limited' ? '잠시 뒤 다시 시도해 주세요.' : '계정을 삭제하지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요.');
    } finally { setSheetBusy(false); }
  }

  /* ---------- UI ---------- */
  const CSS = `
  .mca-chip{display:inline-flex;align-items:center;gap:7px;min-height:40px;max-width:180px;padding:6px 14px 6px 8px;border-radius:var(--mc-r-pill,999px);background:var(--mc-surface,var(--panel));border:1px solid var(--mc-border,var(--line));color:var(--mc-text,var(--text));font:inherit;font-size:var(--mc-fs-sm,13px);font-weight:500;cursor:pointer;transition:background .15s,border-color .15s}
  .mca-chip:hover{background:var(--mc-surface-hover,rgba(255,255,255,.13))}
  .mca-chip:focus-visible{outline:2px solid var(--mc-focus,#f2c14e);outline-offset:2px}
  .mca-chip .mca-av{flex:none;display:inline-flex;align-items:center;justify-content:center;width:26px;height:26px;border-radius:50%;background:var(--mc-surface-2,rgba(255,255,255,.09))}
  .mca-chip .mca-av svg{width:15px;height:15px}
  .mca-chip .mca-av.p-apple{background:#000;color:#fff}.mca-chip .mca-av.p-google{background:#fff}.mca-chip .mca-av.p-kakao{background:#FEE500}
  .mca-chip .mca-nm{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
  .mca-chip{order:10;min-height:44px}
  .mca-chip .mca-av img{width:100%;height:100%;border-radius:50%;object-fit:cover;display:block}
  .mca-chip .mca-ini{font-family:var(--mc-font-display,Georgia,serif);font-style:italic;font-weight:700;font-size:14px;line-height:1;color:var(--mc-gold,#f2c14e)}
  .mca-chip.in .mca-av{background:var(--mc-sel-bg,rgba(242,193,78,.16));box-shadow:inset 0 0 0 1px var(--mc-gold,#f2c14e)}
  body.mcs-guest .mca-chip,body.mc-shooting .mca-chip,body.mc-event .mca-chip{display:none!important}
  @media (prefers-reduced-motion:reduce){.mca-chip{transition:none}}
  .modal.mca{z-index:210}
  .mca .modal-card{max-width:400px;text-align:center}
  .mca h2{margin:2px 0 6px}
  .mca-lead{margin:0 0 18px;color:var(--mc-muted,var(--muted));font-size:var(--mc-fs-sm,13px);line-height:1.6}
  .mca-btns{display:flex;flex-direction:column;gap:10px}
  .mca-btn{position:relative;display:flex;align-items:center;justify-content:center;gap:10px;width:100%;min-height:50px;padding:0 18px;border-radius:12px;border:1px solid transparent;font:inherit;font-size:16px;font-weight:600;cursor:pointer;transition:transform .1s,filter .15s}
  .mca-btn svg{position:absolute;left:18px;top:50%;transform:translateY(-50%);width:20px;height:20px}
  .mca-btn:active{transform:scale(.985)}
  .mca-btn:hover{filter:brightness(1.06)}
  .mca-btn:focus-visible{outline:2px solid var(--mc-focus,#f2c14e);outline-offset:2px}
  .mca-btn:disabled{opacity:.55;cursor:default}
  .mca-btn.p-apple{background:#000;color:#fff;border-color:rgba(255,255,255,.28)}
  .mca-btn.p-google{background:#fff;color:#1f1f1f;border-color:#dadce0}
  .mca-btn.p-kakao{background:#FEE500;color:rgba(0,0,0,.85)}
  .mca-btn.busy::after{content:'';position:absolute;right:16px;top:50%;width:16px;height:16px;margin-top:-8px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:mca-spin .7s linear infinite}
  @keyframes mca-spin{to{transform:rotate(360deg)}}
  .mca-msg{min-height:20px;margin:12px 0 0;font-size:var(--mc-fs-sm,13px);color:var(--mc-gold,var(--gold))}
  .mca-legal{margin:14px 0 0;font-size:var(--mc-fs-xs,12px);color:var(--mc-faint,var(--muted));line-height:1.6}
  .mca-legal button,.mca-link{background:none;border:none;padding:2px;color:inherit;font:inherit;text-decoration:underline;cursor:pointer}
  .mca-x{position:absolute;top:10px;right:12px;width:40px;height:40px;background:none;border:none;color:var(--mc-muted,var(--muted));font-size:24px;line-height:1;cursor:pointer;border-radius:50%}
  .mca-x:hover{background:var(--mc-surface,rgba(255,255,255,.06))}
  .mca-me{display:flex;align-items:center;gap:12px;text-align:left;padding:14px;border-radius:var(--mc-r-md,14px);background:var(--mc-surface,var(--panel));border:1px solid var(--mc-border,var(--line));margin:0 0 16px}
  .mca-me .mca-av{flex:none;width:44px;height:44px;border-radius:50%;display:flex;align-items:center;justify-content:center;background:var(--mc-surface-2,rgba(255,255,255,.09))}
  .mca-me .mca-av svg{width:22px;height:22px}
  .mca-me .mca-av.p-apple{background:#000;color:#fff}.mca-me .mca-av.p-google{background:#fff}.mca-me .mca-av.p-kakao{background:#FEE500}
  .mca-me b{display:block;font-size:var(--mc-fs-lg,17px);font-weight:600;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
  .mca-me small{color:var(--mc-muted,var(--muted));font-size:var(--mc-fs-xs,12px)}
  .mca-row{display:flex;gap:10px;justify-content:center;flex-wrap:wrap}
  .mca-row .secondary,.mca-row .primary{flex:1;min-width:120px}
  .mca-danger{margin-top:14px;background:none;border:none;color:var(--mc-danger,#ffb3bb);font:inherit;font-size:var(--mc-fs-sm,13px);text-decoration:underline;cursor:pointer;padding:6px}
  .mca-warn{text-align:left;font-size:var(--mc-fs-sm,13px);line-height:1.65;color:var(--mc-text,var(--text));background:rgba(255,179,187,.08);border:1px solid rgba(255,179,187,.35);border-radius:var(--mc-r-md,14px);padding:12px 14px;margin:0 0 16px}
  .mca-warn ul{margin:6px 0 0;padding-left:18px}
  .mca-del{background:#c8202f!important;border-color:#c8202f!important;color:#fff!important}
  `;
  let chip = null, sheet = null, card = null, view = 'login', lastFocus = null;
  function injectCSS() { const st = document.createElement('style'); st.textContent = CSS; document.head.appendChild(st); }

  // header button: the profile photo, else the first letter of the name
  function avatarHTML(u) {
    if (u && /^https:\/\//.test(String(u.photo || ''))) return `<img alt="" src="${esc(u.photo)}" referrerpolicy="no-referrer" decoding="async">`;
    const n = nameOf(u);
    const ch = n && n !== '내 계정' ? Array.from(n.trim())[0] : '';
    return ch ? `<span class="mca-ini">${esc(ch.toUpperCase())}</span>` : ICON.user;
  }
  function render(user) {
    const slot = document.getElementById('slotHeader');
    if (!slot) return;
    if (!chip) {
      chip = document.createElement('button');
      chip.type = 'button';
      chip.className = 'mca-chip';
      // signed in → 내 정보 (설정 > 계정: profile, Moments, purchases, sales, perks) when js/account.js is loaded; else this sheet
      chip.addEventListener('click', () => { if (isReal(B.user()) && MC.account && typeof MC.account.open === 'function') MC.account.open('profile'); else openSheet(); });
      slot.appendChild(chip);
    }
    const u = user === undefined ? B.user() : user;
    if (isReal(u)) {
      chip.classList.add('in');
      chip.innerHTML = `<span class="mca-av">${avatarHTML(u)}</span><span class="mca-nm">내 정보</span>`;
      chip.title = '내 정보: ' + nameOf(u); chip.setAttribute('aria-label', '내 정보: ' + nameOf(u));
    } else {
      chip.classList.remove('in');
      chip.innerHTML = `<span class="mca-av">${ICON.user}</span><span class="mca-nm">로그인</span>`;
      chip.title = '로그인'; chip.setAttribute('aria-label', '로그인');
    }
    if (sheet && !sheet.hidden && !/^(delete|reauth|subfirst|deleted)/.test(view) && !busy) draw();
  }

  function build() {
    if (sheet) return;
    sheet = document.createElement('div');
    sheet.className = 'modal mca';
    sheet.hidden = true;
    sheet.setAttribute('role', 'dialog');
    sheet.setAttribute('aria-modal', 'true');
    sheet.setAttribute('aria-labelledby', 'mcaTitle');
    sheet.innerHTML = '<div class="modal-card"></div>';
    card = sheet.firstChild;
    document.body.appendChild(sheet);
    sheet.addEventListener('click', onClick);
    sheet.addEventListener('keydown', (e) => { if (e.key === 'Escape') { e.stopPropagation(); closeSheet(); } });
  }

  function draw() {
    const u = B.user();
    const legal = `<p class="mca-legal">로그인하면 <button data-a="terms">이용약관</button>과 <button data-a="privacy">개인정보처리방침</button>이 적용돼요.</p>`;
    const close = '<button class="mca-x" data-a="close" aria-label="닫기">×</button>';
    if (view === 'reauth') {
      const p = providerOf(u) === 'apple' ? 'apple' : 'google';
      card.innerHTML = `${close}<h2 id="mcaTitle">본인 확인</h2>
        <p class="mca-lead">계정을 지우기 전에, 보안을 위해 ${esc(PROVIDERS[p].label)} 계정으로 한 번 더 로그인해 주세요.<br>확인이 끝나면 바로 삭제해요.</p>
        ${canPopup() ? `<div class="mca-btns"><button class="mca-btn p-${p}" data-a="reauth" data-p="${p}">${ICON[p]}${esc(PROVIDERS[p].label)}로 확인하고 삭제</button></div>`
          : '<p class="mca-lead">앱에서는 로그아웃한 뒤 다시 로그인하고, 5분 안에 계정 삭제를 눌러 주세요.</p>'}
        <div class="mca-row" style="margin-top:12px"><button class="secondary" data-a="back">취소</button></div>
        <p class="mca-msg" aria-live="polite"></p>`;
      return;
    }
    if (view === 'subfirst') {
      card.innerHTML = `${close}<h2 id="mcaTitle">구독을 먼저 해지해 주세요</h2>
        <div class="mca-warn">웹에서 결제한 월 구독이 아직 켜져 있어요. 계정을 지워도 구독이 해지되지 않을 수 있어서, 아무것도 지우지 않았어요.
          <ul><li>구독 관리에서 해지한 뒤 다시 계정 삭제를 눌러 주세요.</li><li>해지해도 결제한 달 끝까지 쓸 수 있어요.</li></ul></div>
        <div class="mca-row"><button class="secondary" data-a="back">돌아가기</button>${MC.billing && MC.billing.manage ? '<button class="primary" data-a="manage">구독 관리 열기</button>' : ''}</div>
        <p class="mca-msg" aria-live="polite"></p>`;
      return;
    }
    if (view === 'deleted' || view === 'deleted-local') {
      card.innerHTML = `${close}<h2 id="mcaTitle">계정을 삭제했어요</h2>
        ${view === 'deleted' ? '<p class="mca-lead">로그인 정보와 서버에 있던 프로필·구독·이용권·Moments 기록을 지웠어요. 기기에 저장한 사진은 그대로 남아요.</p>'
          : `<p class="mca-lead">로그인 계정과 이 기기의 로그인 정보를 지웠어요. 기기에 저장한 사진은 그대로 남아요.</p>
            <div class="mca-warn">서버에 있던 프로필·Moments·마켓 기록은 아직 자동으로 지우지 못했어요. 더는 이 계정으로 열 수 없고, 지우기를 원하면 고객지원으로 알려 주세요. 바로 정리해 드려요.</div>`}
        <div class="mca-row"><button class="primary" data-a="close">닫기</button></div>
        <p class="mca-msg" aria-live="polite"></p>`;
      return;
    }
    if (view === 'delete') {
      const store = 'App Store';   // the only in-app store (iOS app); web subscriptions (Stripe) end with the account
      card.innerHTML = `${close}<h2 id="mcaTitle">계정을 삭제할까요?</h2>
        <div class="mca-warn">삭제하면 되돌릴 수 없어요.
          <ul><li>로그인 정보, 프로필과 서버에 있는 구독·이용권 기록이 모두 지워지고, 프레임 마켓에 올린 프레임은 내려가요.</li>
          ${MC.wallet && MC.wallet.deleteNote && MC.wallet.deleteNote() ? '<li>' + esc(MC.wallet.deleteNote()) + '</li>' : ''}
          <li>${esc(store)}에서 시작한 구독은 계정을 지워도 <b>자동으로 해지되지 않아요</b>. 구독 관리에서 따로 해지해 주세요.</li>
          <li>찍은 사진은 서버에 저장되지 않아서, 기기에 저장한 사진은 그대로 남아요.</li></ul></div>
        <div class="mca-row"><button class="secondary" data-a="back">취소</button><button class="primary mca-del" data-a="delete-yes">계정 삭제</button></div>
        ${native && MC.billing && MC.billing.manage ? '<div class="mca-row" style="margin-top:10px"><button class="mca-link" data-a="manage">구독 관리 열기</button></div>' : ''}
        <p class="mca-msg" aria-live="polite"></p>`;
    } else if (isReal(u)) {
      view = 'me';
      const p = providerOf(u) || 'user';
      card.innerHTML = `${close}<h2 id="mcaTitle">내 계정</h2>
        <div class="mca-me"><span class="mca-av p-${esc(p)}">${ICON[p] || ICON.user}</span><span style="min-width:0"><b>${esc(nameOf(u))}</b><small>${PROVIDERS[p] ? esc(PROVIDERS[p].label) + '로 로그인했어요' : '로그인했어요'}</small></span></div>
        <div class="mca-row">${MC.account && MC.account.open ? '<button class="secondary" data-a="account">내 정보 · Moments</button>' : ''}<button class="secondary" data-a="signout">로그아웃</button></div>
        <button class="mca-danger" data-a="delete">계정 삭제</button>
        <p class="mca-msg" aria-live="polite"></p>`;
    } else {
      view = 'login';
      card.innerHTML = `${close}<h2 id="mcaTitle">Moment Cut 로그인</h2>
        <p class="mca-lead">로그인하면 구독과 이용권을 다른 기기에서도 쓸 수 있어요.<br>로그인하지 않아도 촬영은 그대로 할 수 있어요.</p>
        <div class="mca-btns">${orderedProviders().map((p) => `<button class="mca-btn p-${p}" data-a="signin" data-p="${p}">${ICON[p]}${esc(PROVIDERS[p].button)}</button>`).join('')}</div>
        <p class="mca-msg" aria-live="polite"></p>${legal}`;
    }
  }

  function openSheet() {
    build();
    if (sheet.hidden) { view = isReal(B.user()) ? 'me' : 'login'; draw(); lastFocus = document.activeElement; }
    sheet.hidden = false;
    setTimeout(() => { const f = card.querySelector('.mca-btn,.secondary,.mca-x'); try { f && f.focus(); } catch (e) { /* ignore */ } }, 30);
  }
  function closeSheet() {
    if (!sheet || sheet.hidden) return;
    sheet.hidden = true;
    try { lastFocus && lastFocus.focus && lastFocus.focus(); } catch (e) { /* ignore */ }
  }
  function setSheetMsg(t) { if (!card) return; const m = card.querySelector('.mca-msg'); if (m) m.textContent = t || ''; }
  function setSheetBusy(on, provider) {
    if (!card) return;
    card.querySelectorAll('button').forEach((b) => {
      if (b.dataset.a === 'close') return;
      b.disabled = !!on;
      b.classList.toggle('busy', !!on && !!provider && b.dataset.p === provider);
    });
    if (on) setSheetMsg('');
  }
  const pageURL = (name) => { let b = ''; try { b = MC.appBase(); } catch (e) { b = MC.PUBLIC_URL || ''; } return b.replace(/[^/]*$/, '') + name; };
  function openExternal(url) { const a = document.createElement('a'); a.href = url; a.target = '_blank'; a.rel = 'noopener'; document.body.appendChild(a); a.click(); a.remove(); }

  function onClick(e) {
    if (e.target === sheet) { closeSheet(); return; }
    const b = e.target.closest('[data-a]');
    if (!b || b.disabled) return;
    const a = b.dataset.a;
    if (a === 'close') return closeSheet();
    if (a === 'signin') return signIn(b.dataset.p);
    if (a === 'back') { view = isReal(B.user()) ? (view === 'subfirst' || view === 'reauth' ? 'delete' : 'me') : 'login'; return draw(); }
    if (a === 'signout') return signOut();
    if (a === 'account') { closeSheet(); try { MC.account.open('profile'); } catch (err) { /* ignore */ } return; }
    if (a === 'delete') { view = 'delete'; return draw(); }
    if (a === 'delete-yes') return confirmDelete();
    if (a === 'reauth') return reauth();
    if (a === 'manage') { try { MC.billing.manage(); } catch (err) { /* ignore */ } return; }
    if (a === 'terms') return openExternal(pageURL('terms.html'));
    if (a === 'privacy') return openExternal(pageURL('privacy.html'));
  }

  /* ---------- wiring ---------- */
  B.onUser((u) => render(u));

  if (native && App && typeof App.addListener === 'function') {
    try { Promise.resolve(App.addListener('appUrlOpen', (ev) => { handleCallback(ev && ev.url); })).catch(() => {}); } catch (e) { console.warn('[auth] appUrlOpen', e); }
    try { if (typeof App.getLaunchUrl === 'function') App.getLaunchUrl().then((r) => { if (r && r.url) handleCallback(r.url); }).catch(() => {}); } catch (e) { /* ignore */ }
  }
  if (native && Browser && typeof Browser.addListener === 'function') {
    // User closed the sign-in sheet without finishing.
    try { Promise.resolve(Browser.addListener('browserFinished', () => { busy = false; setSheetBusy(false); })).catch(() => {}); } catch (e) { /* ignore */ }
  }

  MC.onReady(() => {
    injectCSS();
    render();
    // Web: back from the Worker's login broker (Kakao, or Google/Apple when the popup was blocked).
    if (B.urlTicket) setTimeout(() => redeem(B.urlTicket), 0);
    else if (B.urlError) setTimeout(() => { lsSet(LS_PENDING, null); openSheet(); setSheetMsg(koError(B.urlError.code)); }, 0);
  });

  MC.auth = {
    open: () => openSheet(),
    user: () => B.user(),
    signedIn: () => isReal(B.user()),
    signIn, signOut, deleteAccount, confirmDelete,
    // for js/shell.js (설정 > 계정): providers in sheet order and their marks (static SVG strings)
    providers: () => orderedProviders().map((p) => ({ id: p, label: PROVIDERS[p].label, button: PROVIDERS[p].button })),
    icon: (p) => ICON[p] || ICON.user, nameOf: (u) => nameOf(u), providerOf: (u) => providerOf(u),
    _handleCallback: handleCallback, _providerOf: providerOf, _nameOf: nameOf, _redeem: redeem
  };
})();
