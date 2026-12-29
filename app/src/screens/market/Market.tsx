// 프레임 마켓 둘러보기 (js/market.js renderBrowse / drawGrid / officialSection): balance, ＋ 내 프레임 올리기, search,
// 새로 올라온 · 인기 · 무료 나눔 · 받은 프레임, edition filter, the 공식 프레임 row, the server grid, 더 보기,
// hidden sellers (this device). Without a configured server: the 공식 프레임 row and one calm "준비 중" line.
import { useEffect, useRef, useState } from 'react';
import { useT } from '../../engine/i18n';
import { toast } from '../../components/Toast';
import { navigate } from '../../router';
import * as M from '../../engine/frames/market';
import { MC } from '../../engine/frames/studio';
import { q, offCountry, setOffCountry, openDlg, reloadSeq, useMkt, fire } from './state';
import { MarketDialogs } from './Dialogs';
import s from './Market.module.css';

export function needLogin(t: (s: string) => string) {
  if (M.signedIn()) return false;
  toast(t('로그인하면 프레임을 받고 올릴 수 있어요'));
  navigate('/login');
  return true;
}
function priceTag(it: any, t: (s: string) => string) {
  if (it.mine) return <span className={s.price + ' ' + s.own}>{t('내가 올림')}</span>;
  if (it.owned) return <span className={s.price + ' ' + s.own}>{t('받음')}</span>;
  return it.price ? <span className={s.price}>{M.cr(it.price)}</span> : <span className={s.price + ' ' + s.free}>{t('무료 나눔')}</span>;
}
function Img({ src, className }: { src: string; className?: string }) {
  const [bad, setBad] = useState(false);
  return bad ? null : <img alt="" loading="lazy" decoding="async" src={src} className={className} onError={() => setBad(true)} />;
}

export function OfficialRow() {
  const t = useT();
  useMkt();
  const [list, setList] = useState<M.Official[] | null>(M.offItems);
  useEffect(() => { M.loadOfficial().then((l) => setList(l.slice())); }, []);
  if (!list || !list.length) return null;
  const match = (it: M.Official) => {
    if (offCountry && it.country !== offCountry) return false;
    if (q.edition && it.edition !== q.edition) return false;
    const tx = (q.text || '').toLowerCase();
    if (!tx) return true;
    return [it.name, it.nameEn, it.desc, it.descEn, it.when, it.whenEn, 'moment cut', '공식'].concat(it.tags).some((v) => String(v).toLowerCase().includes(tx));
  };
  const show = list.filter(match);
  if (!show.length && (q.text || q.edition)) return null;
  const g = M.got();
  return (
    <section className={s.off} aria-labelledby="mktOffT">
      <div className={s.offhead}>
        <h3 id="mktOffT">{t('공식 프레임')}</h3>
        <span className={s.badge}>{t('Moment Cut · 무료')}</span>
        <span className={s.sp} />
        <div className={s.sorts + ' ' + s.offsorts} role="group" aria-label={t('공식 프레임 나라')}>
          {[['', '전체'], ['kr', '한국 명절'], ['us', '미국 기념일']].map(([v, l]) => <button key={v} type="button" aria-pressed={offCountry === v} onClick={() => setOffCountry(v)}>{t(l)}</button>)}
        </div>
      </div>
      <ul className={s.offrow} aria-labelledby="mktOffT">
        {show.map((it) => {
          const name = M.offTxt(it, 'name');
          return (
            <li key={it.id}>
              <button type="button" className={s.cardbtn} aria-label={`${name}, ${M.offTxt(it, 'when')}, ${t('무료')}`} onClick={() => openDlg({ kind: 'official', id: it.id })}>
                <span className={s.th}><Img src={M.offURL(it.thumb)} /></span>
                <span className={s.meta}><b data-no-i18n="">{name}</b><small data-no-i18n="">{M.offTxt(it, 'when')}</small>
                  <span className={s.price + ' ' + s.offp}>{t(g['off:' + it.id] ? '받음' : '무료')}</span></span>
              </button>
            </li>
          );
        })}
        {!show.length && <li><span className={s.calm}>{t('이 조건에 맞는 공식 프레임이 없어요.')}</span></li>}
      </ul>
    </section>
  );
}

let items: any[] = [], next: number | null = null, listSeq = 0, loadedFor = -1, lastErr = '', loading = false;
export function invalidateList() { loadedFor = -1; }

export function Market() {
  const t = useT();
  useMkt();
  const [, setN] = useState(0);
  const re = () => setN((x) => x + 1);
  const [text, setText] = useState(q.text);
  const st = useRef<ReturnType<typeof setTimeout>>();
  const configured = !!M.B();
  // reload when the query, the login or the reload counter changes
  const load = async () => {
    const seq = ++listSeq;
    loading = true; re();
    try {
      const r = await M.call('market-list', { sort: q.sort, edition: q.edition || undefined, q: q.text || undefined, offset: q.offset });
      if (seq !== listSeq) return;
      M.setTest(r.test !== false);
      items = q.offset ? items.concat(r.items || []) : (r.items || []);
      next = r.next; lastErr = '';
    } catch (e) { if (seq !== listSeq) return; lastErr = M.errText(e); items = []; next = null; }
    loading = false; re();
  };
  const reloadNow = () => { q.offset = 0; items = []; next = null; load(); };
  useEffect(() => { if (!configured) return; if (loadedFor !== reloadSeq || !items.length) { loadedFor = reloadSeq; reloadNow(); } }, [configured, reloadSeq]);   // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => M.onWallet(re), []);
  useEffect(() => { let first = true; return M.onUser(() => { if (first) { first = false; return; } reloadNow(); }); }, []);   // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => { try { MC.ambience && MC.ambience.reset && MC.ambience.reset(); } catch (e) { /* */ } }, []);

  if (!configured) {
    return (
      <div className={s.mkt}>
        <div className={s.head}><h2 id="mktTitle">{t('프레임 마켓')}</h2></div>
        <OfficialRow />
        <p className={s.calm}>{t('다른 사람이 만든 프레임을 나누는 마켓은 준비 중이에요. 열리면 내 프레임도 올릴 수 있어요.')}</p>
        <MarketDialogs />
      </div>
    );
  }
  const ws = M.walletState();
  const balText = M.signedIn() && ws ? '✦ ' + M.cr(ws.balance) : '✦ ' + M.CNAME();
  const hide = M.hiddenSellers();
  const off = q.sort === 'owned' ? new Set<string>() : M.offIds();   // 공식 프레임 have their own row above
  const show = items.filter((x) => (!hide.has(x.sellerKey) || x.mine) && !off.has(x.id));
  return (
    <div className={s.mkt}>
      <div className={s.head}>
        <h2 id="mktTitle" tabIndex={-1}>{t('프레임 마켓')}</h2>
        {M.testMode && <span className={s.badge} title={t('테스트 모드: 실제 결제가 되지 않아요')}>{t('테스트')}</span>}
        <span className={s.sp} />
        <button type="button" className={s.bal} aria-label={t('내 {0}', { 0: M.CNAME() }) + (ws ? ' ' + M.cr(ws.balance) : '')} onClick={() => { if (needLogin(t)) return; navigate('/settings/account?v=wallet'); }}>{balText}</button>
        <button type="button" className={s.btn + ' ' + s.primary} onClick={() => { if (needLogin(t)) return; openDlg({ kind: 'upload' }); }}>{t('＋ 내 프레임 올리기')}</button>
      </div>
      <div className={s.tools}>
        <input type="search" placeholder={t('프레임, 태그, 만든 사람 검색')} aria-label={t('프레임 검색')} value={text} maxLength={40}
          onChange={(e) => { const v = e.target.value; setText(v); clearTimeout(st.current); st.current = setTimeout(() => { q.text = v.trim(); fire(); reloadNow(); }, 350); }} />
        <div className={s.sorts} role="group" aria-label={t('정렬')}>
          {[['new', '새로 올라온'], ['popular', '인기'], ['free', '무료 나눔'], ['owned', '받은 프레임']].map(([v, l]) => <button key={v} type="button" aria-pressed={q.sort === v}
            onClick={() => { if (v === 'owned' && needLogin(t)) return; q.sort = v; fire(); reloadNow(); }}>{t(l)}</button>)}
        </div>
        <select aria-label={t('에디션')} value={q.edition} onChange={(e) => { q.edition = e.target.value; fire(); reloadNow(); }}>
          <option value="">{t('모든 에디션')}</option>
          {Object.keys(MC.ED || {}).map((k) => <option key={k} value={k}>{t(M.edName(k))}</option>)}
        </select>
      </div>
      <OfficialRow />
      <div aria-live="polite">
        {loading && !items.length ? <p className={s.calm}>{t('불러오는 중이에요…')}</p>
          : lastErr ? <p className={s.calm}>{t(lastErr)}</p>
          : <>
            {!show.length && <p className={s.calm}>{t(q.sort === 'owned' ? '아직 받은 프레임이 없어요.' : q.text ? '찾는 프레임이 없어요. 다른 말로 찾아보세요.' : '아직 올라온 프레임이 없어요. 첫 프레임을 올려 보세요!')}</p>}
            <ul className={s.grid} aria-labelledby="mktTitle">
              {show.map((it) => (
                <li key={it.id}>
                  <button type="button" className={s.cardbtn} aria-label={`${it.title}, ${it.sellerName}, ${it.price ? M.cr(it.price) : t('무료')}`} onClick={() => openDlg({ kind: 'item', id: it.id })}>
                    <span className={s.th}><Img src={M.thumbURL(it)} /></span>
                    <span className={s.meta}><b data-no-i18n="">{it.title}</b>
                      <small>{[it.sellerName, t(M.edName(it.edition)), it.likes ? '♥ ' + it.likes : '', it.rating ? '★ ' + it.rating : ''].filter(Boolean).join(' · ')}</small>
                      {priceTag(it, t)}</span>
                  </button>
                </li>
              ))}
            </ul>
            {hide.size > 0 && items.some((x) => hide.has(x.sellerKey)) && <div className={s.more}><button type="button" className={s.btn + ' ' + s.secondary} onClick={() => { M.lsS(M.LS_HIDE, []); re(); }}>{t(`숨긴 판매자 ${hide.size}명 다시 보기`)}</button></div>}
            {next != null && <div className={s.more}><button type="button" className={s.btn + ' ' + s.secondary} disabled={loading} onClick={() => { q.offset = next!; load(); }}>{t('더 보기')}</button></div>}
          </>}
      </div>
      <MarketDialogs onChanged={reloadNow} />
    </div>
  );
}
