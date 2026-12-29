// 내 계정 > 구매 · 판매 (js/market.js renderOwned / renderSales). Account.tsx (another port) renders these two views.
//   OwnedView  마켓에서 받거나 산 프레임 (market-list sort:'owned') → 내 프레임에 넣기
//   SalesView  판매 수익 · 판매 건수 · 수수료, 내가 올린 프레임 (보기 opens the market detail), 최근 판매 (market-sales)
import { useEffect, useState, type ReactNode } from 'react';
import { useT } from '../../engine/i18n';
import { toast } from '../../components/Toast';
import * as M from '../../engine/frames/market';
import { ensureStudio } from '../../engine/frames/studio';
import { openDlg } from './state';
import { MarketDialogs, toMine } from './Dialogs';
import s from './Market.module.css';

const STATUS: Record<string, string> = { hidden: '숨김(검토 중)', blocked: '차단됨', deleted: '내려감' };
function RowItem({ it, children }: { it: any; children: ReactNode }) {
  const t = useT();
  const [bad, setBad] = useState(false);
  return (
    <li>
      <img alt="" loading="lazy" src={M.thumbURL(it)} style={bad ? { visibility: 'hidden' } : undefined} onError={() => setBad(true)} />
      <span><b data-no-i18n="">{it.title}</b><small>{[it.sellerName || '', it.price ? M.cr(it.price) : t('무료'), it.status && it.status !== 'live' ? t(STATUS[it.status] || '') : ''].filter(Boolean).join(' · ')}</small></span>
      <span className={s.rowB}>{children}</span>
    </li>
  );
}

export function OwnedView() {
  const t = useT();
  const [items, setItems] = useState<any[] | null>(null);
  const [msg, setMsg] = useState('');
  useEffect(() => { ensureStudio(); if (!M.B()) return; M.call('market-list', { sort: 'owned' }).then((r: any) => setItems(r.items || [])).catch((e: any) => setMsg(M.errText(e))); }, []);
  if (!M.B()) return <p className={s.calm}>{t('프레임 마켓은 준비 중이에요.')}</p>;
  return (
    <div className={s.acct}>
      <p className={s.calm}>{t('마켓에서 받거나 산 프레임이에요. 내 프레임에서 지웠다면 다시 넣을 수 있어요.')}</p>
      <ul className={s.rows} aria-label={t('받은 프레임')}>
        {items && !items.length && <li className={s.one}><span className={s.calm}>{t('아직 받은 프레임이 없어요.')}</span></li>}
        {(items || []).map((it) => <RowItem key={it.id} it={it}><button type="button" className={s.btn + ' ' + s.secondary} onClick={async () => {
          await ensureStudio();
          const fr = await M.download(it, setMsg);
          if (fr) { toast(t(`"${fr.name}"을 내 프레임에 넣었어요`)); toMine(); }
        }}>{t('내 프레임에 넣기')}</button></RowItem>)}
      </ul>
      <p className={s.msg} role="status" aria-live="polite">{t(msg)}</p>
    </div>
  );
}

export function SalesView() {
  const t = useT();
  const [r, setR] = useState<any>(null);
  const [err, setErr] = useState('');
  const load = () => M.call('market-sales', {}).then(setR).catch((e: any) => setErr(M.errText(e)));
  useEffect(() => { ensureStudio(); if (M.B()) load(); }, []);
  if (!M.B()) return <p className={s.calm}>{t('프레임 마켓은 준비 중이에요.')}</p>;
  if (err) return <p className={s.calm}>{t(err)}</p>;
  if (!r) return <p className={s.calm}>{t('불러오는 중이에요…')}</p>;
  const pct = Math.round((r.commissionBps || 0) / 100);
  return (
    <div className={s.acct}>
      <div className={s.sum}>
        <div>{t('판매 수익')}<b>{(r.earned || 0).toLocaleString('ko-KR')}</b></div>
        <div>{t('판매 건수')}<b>{String(r.sales.length)}</b></div>
        <div>{t('수수료')}<b>{pct + '%'}</b></div>
      </div>
      <p className={s.calm}>{t(`판매 금액의 ${pct}%는 Moment Cut 수수료, 나머지가 판매 수익이에요. 출금은 준비 중이에요.${r.test ? ' (테스트 기록)' : ''}`)}</p>
      <h3 className={s.p}>{t('내가 올린 프레임')}</h3>
      <ul className={s.rows} aria-label={t('내가 올린 프레임')}>
        {!r.items.length && <li className={s.one}><span className={s.calm}>{t('아직 올린 프레임이 없어요. 프레임 탭 › 프레임 마켓에서 올릴 수 있어요.')}</span></li>}
        {r.items.map((it: any) => <RowItem key={it.id} it={{ thumb: '/market/' + it.id + '/thumb.jpg', ...it }}>
          <small>{t(`${it.sales}회 · 수익 ${(it.earned || 0).toLocaleString('ko-KR')}`)}</small>
          <button type="button" className={s.btn + ' ' + s.secondary} onClick={() => openDlg({ kind: 'item', id: it.id })}>{t('보기')}</button>
        </RowItem>)}
      </ul>
      {r.sales.length > 0 && <>
        <h3 className={s.p}>{t('최근 판매')}</h3>
        <ul className={s.rows} aria-label={t('최근 판매')}>
          {r.sales.slice(0, 10).map((x: any, i: number) => <li key={i} className={s.sale}><span><b data-no-i18n="">{x.title || t('프레임')}</b>
            <small>{new Date(x.at).toLocaleDateString('ko-KR') + ` · ${M.cr(x.price)} − ${t('수수료')} ${x.fee.toLocaleString('ko-KR')}` + (x.test ? ' · ' + t('테스트') : '')}</small></span><b>{'+' + x.share.toLocaleString('ko-KR')}</b></li>)}
        </ul>
      </>}
      <MarketDialogs withAsk onChanged={load} />
    </div>
  );
}
