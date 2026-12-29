// Test stub for js/backend.js (signed-in real account; invoke → the real Worker in node via window.__api).
// window.__rooms = true → MC.rooms through the Worker's room-create / room-join (same as js/backend.js), else no rooms.
(() => {
  const MC = window.MC;
  class BackendError extends Error { constructor(code, msg, status) { super(msg || code); this.code = code; this.status = status; } }
  const U = window.__stubUser || { id: 'demo', is_anonymous: false, provider: 'google', name: '민지', email: 'test@example.com' };
  const cbs = new Set(); let user = U.signedOut ? null : U;
  async function invoke(name, body) {
    window.__calls = window.__calls || []; window.__calls.push([name, body]);
    const r = await window.__api(name, body || {});
    if (r.status >= 400) throw new BackendError((r.j && r.j.error) || 'server', (r.j && r.j.message) || 'HTTP ' + r.status, r.status);
    return r.j;
  }
  MC.backend = { configured: true, reason: '', native: false, app: false, client: { currentUser: null }, firebase: {}, apiBase: 'https://api.test', BackendError, urlError: null, urlTicket: null,
    session: async () => ({ access_token: 'stub' }), invoke, refreshUser: async () => user, user: () => user,
    onUser(fn) { cbs.add(fn); Promise.resolve().then(() => fn(user, 'INITIAL')); return () => cbs.delete(fn); },
    _set(u) { user = u; cbs.forEach((f) => { try { f(u); } catch (e) { console.warn(e); } }); } };
  MC.getIceServers = async () => [{ urls: ['stun:127.0.0.1:3478'] }];
  if (!window.__rooms) { delete MC.rooms; return; }
  const KINDS = ['duo', 'gallery', 'remote'];
  MC.rooms = {
    available: () => true,
    async create(kind) { const r = await invoke('room-create', { action: 'create', kind }); const room = { id: r.roomId, code: String(r.code), peerId: String(r.peerId), kind, closed: false, renew: async () => room, close() { room.closed = true; return invoke('room-create', { action: 'close', roomId: room.id }).catch(() => {}); } }; return room; },
    async join(code, kind) { if (!KINDS.includes(kind)) throw new BackendError('bad_request'); const r = await invoke('room-join', { code: String(code).replace(/\D/g, ''), kind }); return { peerId: String(r.peerId), kind }; },
    message(e, role) { const c = e && e.code; if (c === 'not_found') return '방을 찾지 못했어요. 코드를 다시 확인해 주세요.'; return role === 'host' ? '방을 만들지 못했어요. 잠시 뒤 다시 시도해 주세요.' : '연결하지 못했어요. 잠시 뒤 다시 시도해 주세요.'; }
  };
})();
