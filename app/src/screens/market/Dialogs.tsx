// The market's dialogs (js/market.js openItem · openOfficial · openUpload · openReport) and their host.
import { useEffect, useState } from 'react';
import { useT } from '../../engine/i18n';
import { toast } from '../../components/Toast';
import { navigate } from '../../router';
import * as M from '../../engine/frames/market';
import { useStudio, studio, MC } from '../../engine/frames/studio';
import { confirmAsk } from '../../engine/frames/dialog';
import * as F from '../../engine/frames/session';
import { FtDialogHost } from '../frames/Dialog';
import { DrawCanvas } from '../frames/ui';
import { useMkt, openDlg, closeDlg, q, reload } from './state';
import { Modal } from './Modal';
import { Upload } from './Upload';
import s from './Market.module.css';

const needLogin = (t: (s: string) => string) => {
  if (M.signedIn()) return false;
  toast(t('로그인하면 프레임을 받고 올릴 수 있어요'));
  closeDlg(); navigate('/login');
  return true;
};
/** After a frame lands in 내 프레임: the 프레임 tab shows 내 프레임 (live: setOpen(false) + MC.frameTab.open()). */
export function toMine() { M.setPrefOpen(false); F.open(); navigate('/frames'); }
const layName = (l: string) => { try { return MC.layoutName(l); } catch (e) { return M.LAYN[l] || l; } };

function Preview({ title, thumb, cfg, lays, note, onThumbError, className, scaleOf }: { title: string; thumb: string; cfg: () => Promise<any> | any; lays: string[]; note?: string; onThumbError?: boolean; className?: string; scaleOf: (l: string) => number }) {
  const t = useT();
  const S = useStudio();
  const [lay, setLay] = useState('');
  const [c, setC] = useState<any>(null);
  const [err, setErr] = useState('');
  const [bad, setBad] = useState(false);
  useEffect(() => { if (!lay) return; Promise.resolve(cfg()).then((x) => setC(x)).catch((e) => setErr(M.errText(e))); }, [lay]);   // eslint-disable-line react-hooks/exhaustive-deps
  const live = lay || (bad && onThumbError ? lays[0] : '');
  return (
    <div className={s.prev + (className ? ' ' + className : '')}>
      <div className={s.stage}>
        {!live && <img alt={t(title + ' 미리보기')} src={thumb} onError={() => { setBad(true); if (onThumbError) setLay(lays[0]); }} />}
        {live && c && S && <DrawCanvas label={t(title + ' · ' + layName(live) + ' 미리보기')} dep={live + (c ? 1 : 0)}
          draw={(cv) => { const x = S.sanitizeCfg ? S.sanitizeCfg(c) : null; if (x) S.renderPreview(cv, x, { scale: scaleOf(live), layout: live, images: M.samples() }); }} />}
      </div>
      <div className={s.seg} role="group" aria-label={t('미리보기')}>
        <button type="button" className={!lay ? s.on : ''} aria-pressed={!lay} onClick={() => setLay('')}>{t('대표 이미지')}</button>
        {lays.map((l) => <button key={l} type="button" className={lay === l ? s.on : ''} aria-pressed={lay === l} onClick={() => setLay(l)}>{t(layName(l))}</button>)}
      </div>
      {err && <p className={s.msg}>{t(err)}</p>}
      {note && <p className={s.note}>{t(note)}</p>}
    </div>
  );
}

function OfficialDetail({ id, onClose }: { id: string; onClose: () => void }) {
  const t = useT();
  const it = (M.offItems || []).find((x) => x.id === id);
  const [msg, setMsg] = useState('');
  const [busy, setBusy] = useState(false);
  const [text, setText] = useState<string | null>(null);
  if (!it) return null;
  const name = M.offTxt(it, 'name');
  const getText = async () => { if (text) return text; const x = await M.officialFile(it); setText(x); return x; };
  const lays = ((MC.LAYOUTS || []) as any[]).map((l) => l.id).slice(0, 6);
  const has = !!M.got()['off:' + it.id];
  const ed = M.edName(it.edition);
  const add = async () => {
    if (!studio() || !studio().importText) { setMsg('이 버전에서는 프레임을 넣을 수 없어요.'); return; }
    setBusy(true); setMsg('내 프레임에 넣는 중이에요…');
    try {
      const fr = await M.addOfficial(it, await getText());
      if (!fr) { setMsg('내 프레임에 넣지 못했어요.'); return; }
      setMsg(''); onClose();
      toast(t(`"${fr.name}"을 내 프레임에 넣었어요`));
      toMine();
    } catch (e) { setMsg(M.errText(e)); }
    finally { setBusy(false); }
  };
  return (
    <Modal label={name} onClose={onClose} wide>
      <div className={s.det + ' ' + s.offdet}>
        <Preview title={name} thumb={M.offURL(it.thumb)} lays={lays} scaleOf={(l) => (l === 'strip' ? 0.26 : l === 'wide' ? 0.22 : 0.3)} cfg={async () => { const raw = JSON.parse(await getText()); return raw.cfg; }} />
        <div className={s.info}>
          <h2 data-no-i18n="">{name}</h2>
          <p className={s.by}>{[t('Moment Cut 공식'), M.offTxt(it, 'when'), ed ? t(ed + ' 에디션') : ''].filter(Boolean).join(' · ')}</p>
          {it.tags.length > 0 && <div className={s.tags}>{it.tags.map((x) => <span key={x} data-no-i18n="">{'#' + x}</span>)}</div>}
          <p className={s.desc} data-no-i18n="">{M.offTxt(it, 'desc')}</p>
          <div className={s.actions}><button type="button" className={s.btn + ' ' + s.primary} data-focus="" disabled={busy} onClick={add}>{t(has ? '내 프레임에 한 번 더 넣기' : '무료로 받기')}</button></div>
          <p className={s.msg} role="status" aria-live="polite">{t(msg)}</p>
          <p className={s.note}>{t('무료예요. 로그인하지 않아도 받을 수 있어요. 받으면 이 프레임의 에디션 음악과 스티커로 바뀌고, 4·6·9컷 모든 모양에 맞춰져요.')}</p>
        </div>
      </div>
    </Modal>
  );
}

function ItemDetail({ id, onClose, onChanged }: { id: string; onClose: () => void; onChanged: () => void }) {
  const t = useT();
  const [r, setR] = useState<any>(null);
  const [msg, setMsg] = useState('');
  const [busy, setBusy] = useState(false);
  const [, setN] = useState(0);
  const [rate, setRate] = useState('5'), [rev, setRev] = useState('');
  useEffect(() => {
    M.call('market-item', { id }).then((x: any) => {
      setR(x);
      const mine = (x.reviews || []).find((v: any) => v.mine); if (mine) { setRate(String(mine.rating)); setRev(mine.body); }
    }).catch((e: any) => { toast(t(M.errText(e))); onClose(); });
  }, [id]);   // eslint-disable-line react-hooks/exhaustive-deps
  if (!r) return null;
  const it = r.item, owned = it.owned || it.mine;
  const download = async () => {
    if (needLogin(t)) return;
    const fr = await M.download(it, setMsg);
    if (!fr) return;
    onClose();
    toast(t(`"${fr.name}"을 내 프레임에 넣었어요`));
    toMine();
  };
  const buy = async () => {
    if (needLogin(t)) return;
    if (it.price) {
      const ws = M.walletState(), bal = ws ? ws.balance : null;
      const lines = [bal != null ? t(`내 ${M.CNAME()} ${M.cr(bal)} → ${M.cr(Math.max(0, bal - it.price))}`) : t(`${M.cr(it.price)}가 빠져요.`),
        '받은 프레임은 내 프레임에 바로 저장돼요. 디지털 콘텐츠라 받은 뒤에는 환불이 어려울 수 있어요.'];
      if (M.testMode) lines.push(t(`테스트 모드: 테스트 ${M.CNAME()}만 쓰여요.`));
      if (!(await confirmAsk(`${M.cr(it.price)}로 살까요?`, lines, '사기'))) return;
    }
    setMsg('받는 중이에요…');
    try { await M.call('market-buy', { id: it.id, price: it.price, idem: M.newIdem() }); }
    catch (e: any) {
      if (e.code === 'insufficient_credits') {
        // 충전 is hidden for now (Spencer: "충전은 일단 숨기기"): say how much is missing, offer nothing to buy
        const need = Number(e.need) > 0 ? Number(e.need) : null;
        const short = need ? t(`${M.CNAME()}가 모자라요. ${M.cr(need)}가 더 필요해요.`) : t(`${M.CNAME()}가 모자라요.`);
        setMsg(short);
        if (MC.wallet && MC.wallet.topupOn && MC.wallet.topupOn() && MC.wallet.topupSheet) {
          const okUp = await MC.wallet.topupSheet(need || it.price);
          if (okUp) setMsg('충전했어요. 다시 눌러 받아 주세요.');
        }
        return;
      }
      setMsg(M.errText(e)); return;
    }
    try { if (MC.wallet && MC.wallet.refresh) MC.wallet.refresh().catch(() => {}); } catch (e) { /* */ }
    it.owned = true; setN((x) => x + 1);
    await download();
  };
  const like = async () => {
    if (needLogin(t)) return;
    try { const x = await M.call('market-like', { id: it.id, on: !it.liked }); it.liked = x.liked; it.likes = x.likes; setN((n) => n + 1); }
    catch (e) { setMsg(M.errText(e)); }
  };
  const statusNote = it.status !== 'live' ? (it.status === 'hidden' ? '지금은 마켓에 보이지 않는 프레임이에요(검토 중).' : it.status === 'blocked' ? '운영 정책에 따라 내려간 프레임이에요.' : '') : '';
  const lays = Object.keys(M.LAYN);
  return (
    <Modal label={it.title} onClose={onClose} wide>
      <div className={s.det}>
        <Preview title={it.title} thumb={M.thumbURL(it)} lays={lays} scaleOf={(l) => (l === 'square' ? 0.32 : 0.26)} cfg={() => r.previewCfg} onThumbError note={it.pictures ? '모양별 미리보기에는 프레임 그림·로고가 빠져 있어요. 받으면 모두 들어가요.' : undefined} />
        <div className={s.info}>
          <h2 data-no-i18n="">{it.title}</h2>
          <p className={s.by}>{[it.sellerName, t(M.edName(it.edition)), t(M.LAYN[it.layout] || ''), it.sales ? t(`${it.sales}명이 받았어요`) : ''].filter(Boolean).join(' · ')}</p>
          {it.tags.length > 0 && <div className={s.tags}>{it.tags.map((x: string) => <span key={x} data-no-i18n="">{'#' + x}</span>)}</div>}
          {it.description && <p className={s.desc} data-no-i18n="">{it.description}</p>}
          {statusNote && <p className={s.note}>{t(statusNote)}</p>}
          <div className={s.actions}>
            {(it.status === 'live' || owned) && <button type="button" className={s.btn + ' ' + s.primary} data-focus="" disabled={busy}
              onClick={async () => { setBusy(true); try { await (owned ? download() : buy()); } finally { setBusy(false); } }}>{owned ? t('내 프레임에 넣기') : it.price ? t(`${M.cr(it.price)}로 사기`) : t('무료로 받기')}</button>}
            <button type="button" className={s.btn + ' ' + s.secondary} aria-pressed={!!it.liked} aria-label={t('좋아요')} onClick={like}>{(it.liked ? '♥ ' : '♡ ') + (it.likes || 0)}</button>
            {it.mine ? <>
              <button type="button" className={s.btn + ' ' + s.secondary} onClick={() => openDlg({ kind: 'upload', edit: it })}>{t('고치기')}</button>
              <button type="button" className={s.btn + ' ' + s.secondary} onClick={async () => {
                if (!(await confirmAsk('이 프레임을 마켓에서 내릴까요?', ['이미 받은 사람은 계속 쓸 수 있어요.'], '내리기', true))) return;
                try { await M.call('market-delete', { id: it.id }); toast(t('마켓에서 내렸어요')); onClose(); onChanged(); } catch (e) { toast(t(M.errText(e))); }
              }}>{t('내리기')}</button>
            </> : <>
              <button type="button" className={s.btn + ' ' + s.secondary} onClick={() => { if (needLogin(t)) return; openDlg({ kind: 'report', it }); }}>{t('신고')}</button>
              <button type="button" className={s.btn + ' ' + s.secondary} onClick={() => {
                const h = M.hiddenSellers(); h.add(it.sellerKey); M.lsS(M.LS_HIDE, [...h]); onClose(); onChanged(); toast(t('이 기기에서 이 판매자의 프레임을 숨겼어요'));
              }}>{t('이 판매자 숨기기')}</button>
            </>}
          </div>
          <p className={s.msg} role="status" aria-live="polite">{t(msg)}</p>
          {r.admin && <div className={s.actions}><span className={s.note}>{t('관리자')}</span>
            {[['hide', '숨기기'], ['unhide', '다시 보이기'], ['block', '차단']].map(([a, l]) => <button key={a} type="button" className={s.btn + ' ' + s.secondary}
              onClick={async () => { try { await M.call('market-admin', { action: a, id: it.id }); setMsg(l + ' 완료'); reload(); onChanged(); } catch (e) { setMsg(M.errText(e)); } }}>{t(l)}</button>)}</div>}
          {it.price > 0 && !owned && <p className={s.note}>{t('디지털 콘텐츠라 받은 뒤에는 청약철회가 제한될 수 있어요. 미리보기로 먼저 확인해 주세요.' + (r.test ? ' 지금은 테스트 모드라 실제 결제가 되지 않아요.' : ''))}</p>}
          <div>
            <h3 className={s.p}>{it.ratingN ? t(`후기 ${it.ratingN}개 · ★ ${it.rating}`) : t('후기')}</h3>
            <ul className={s.revs}>
              {(r.reviews || []).map((x: any, i: number) => <li key={i}><b>{'★'.repeat(x.rating) + '☆'.repeat(5 - x.rating)}</b> <small>{x.author + (x.mine ? t(' (나)') : '')}</small>{x.body && <div data-no-i18n="">{x.body}</div>}</li>)}
              {!(r.reviews || []).length && <li><small>{t('아직 후기가 없어요.')}</small></li>}
            </ul>
            {it.owned && !it.mine && <div className={s.rev + ' ' + s.form}>
              <select aria-label={t('별점')} value={rate} onChange={(e) => setRate(e.target.value)}>{[5, 4, 3, 2, 1].map((n) => <option key={n} value={String(n)}>{'★'.repeat(n)}</option>)}</select>
              <textarea maxLength={300} rows={2} placeholder={t('이 프레임 어땠나요? (선택)')} aria-label={t('후기')} value={rev} onChange={(e) => setRev(e.target.value)} />
              <div className={s.btns}><button type="button" className={s.btn + ' ' + s.secondary} onClick={async () => {
                try { await M.call('market-review', { id: it.id, rating: +rate, body: rev }); setMsg('후기를 남겼어요. 고마워요!'); } catch (e) { setMsg(M.errText(e)); }
              }}>{t((r.reviews || []).some((x: any) => x.mine) ? '후기 고치기' : '후기 남기기')}</button></div>
            </div>}
          </div>
        </div>
      </div>
    </Modal>
  );
}

function Report({ it, onClose }: { it: any; onClose: () => void }) {
  const t = useT();
  const [why, setWhy] = useState('copyright'), [note, setNote] = useState(''), [msg, setMsg] = useState('');
  return (
    <Modal label="신고하기" onClose={onClose}>
      <h2>{t('이 프레임 신고하기')}</h2>
      <p className={s.p} data-no-i18n="">{it.title + ' · ' + it.sellerName}</p>
      <div className={s.form}>
        <label className={s.f}>{t('이유')}<select aria-label={t('신고 이유')} value={why} onChange={(e) => setWhy(e.target.value)}>
          {[['copyright', '저작권·상표 침해 (남의 캐릭터·로고·사진)'], ['offensive', '불쾌하거나 해로운 내용'], ['personal', '개인정보가 들어 있어요'], ['spam', '광고·스팸'], ['other', '기타']].map(([v, l]) => <option key={v} value={v}>{t(l)}</option>)}
        </select></label>
        <label className={s.f}>{t('내용')}<textarea maxLength={300} rows={3} placeholder={t('자세히 적어 주시면 빨리 확인할 수 있어요 (선택)')} aria-label={t('자세한 내용')} value={note} onChange={(e) => setNote(e.target.value)} /></label>
      </div>
      <p className={s.msg} role="status" aria-live="polite">{t(msg)}</p>
      <div className={s.btns}>
        <button type="button" className={s.btn + ' ' + s.secondary} onClick={onClose}>{t('취소')}</button>
        <button type="button" className={s.btn + ' ' + s.primary} data-focus="" onClick={async () => {
          try { await M.call('market-report', { id: it.id, reason: why, note }); onClose(); toast(t('신고를 받았어요. 확인할게요.')); } catch (e) { setMsg(M.errText(e)); }
        }}>{t('신고하기')}</button>
      </div>
    </Modal>
  );
}

/** Mount once on a screen that can open market dialogs (the market, 내 계정 > 구매 · 판매). */
export function MarketDialogs({ onChanged, withAsk }: { onChanged?: () => void; withAsk?: boolean }) {
  const d = useMkt();
  useEffect(() => () => closeDlg(), []);
  const changed = onChanged || (() => reload());
  return (
    <>
      {d && d.kind === 'item' && <ItemDetail key={d.id} id={d.id} onClose={closeDlg} onChanged={changed} />}
      {d && d.kind === 'official' && <OfficialDetail key={d.id} id={d.id} onClose={closeDlg} />}
      {d && d.kind === 'upload' && <Upload edit={d.edit} onClose={closeDlg} onDone={(edit) => { if (!edit) q.sort = 'new'; changed(); }} />}
      {d && d.kind === 'report' && <Report it={d.it} onClose={closeDlg} />}
      {withAsk && <FtDialogHost />}
    </>
  );
}
