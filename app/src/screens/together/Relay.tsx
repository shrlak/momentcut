// 릴레이 네컷 (live s-relay, js/relay.js): hub (new relay, 한 기기로 돌려 찍기, 내 릴레이), the relay page (slots, progress,
// share card, host card, finished photo) and the offline pass-the-phone flow. ?relay=<id> opens the relay page for friends.
import { useEffect, useMemo, useRef, useState } from 'react';
import { useT } from '../../engine/i18n';
import { useEngine } from '../../engine';
import { useStore, state, core, reduceMotion } from '../../engine/together/common';
import * as RL from '../../engine/together/relay';
import { Button } from '../../components/Button';
import { RelayCam } from './RelayCam';
import { Qr } from './Qr';
import u from './ui.module.css';
import s from './Relay.module.css';

function CanvasBox({ make, deps, className, label }: { make: () => HTMLCanvasElement | null; deps: any[]; className?: string; label?: string }) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const el = ref.current; if (!el) return; el.textContent = '';
    try { const c = make(); if (c) { if (label) { c.setAttribute('role', 'img'); c.setAttribute('aria-label', label); } el.appendChild(c); } } catch (e) { console.warn(e); }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, deps);
  return <div ref={ref} className={className} />;
}
function Head({ title, sub }: { title: string; sub?: string }) {
  const t = useT(); const h = useRef<HTMLHeadingElement>(null);
  useEffect(() => { try { h.current?.focus({ preventScroll: true }); } catch (e) { /* */ } }, [title]);
  return <div className={u.head}><h2 ref={h} tabIndex={-1}>{t(title)}</h2>{sub && <p>{t(sub)}</p>}</div>;
}
function Back() {
  const t = useT(); const r = useStore(RL.relay);
  return <div className={u.row}>{r.guest ? <Button onClick={RL.leaveToApp}>📸 {t('나도 네컷 만들기')}</Button> : <Button onClick={RL.openHub}>‹ {t('릴레이 목록')}</Button>}</div>;
}

export function Relay() {
  const t = useT(); const r = useStore(RL.relay); useEngine();
  const v = r.view;
  return (
    <main className={s.page}>
      {v.v === 'hub' && <Hub server={v.server} err={v.err} />}
      {v.v === 'loading' && <Head title="릴레이 네컷" sub="불러오는 중이에요…" />}
      {v.v === 'msg' && <><Head title={v.title} /><div className={u.card}><p className={u.calm}>{t(v.text)}</p>{v.sub && <p>{t(v.sub)}</p>}<Back /></div></>}
      {v.v === 'relay' && r.cur && <RelayPage />}
      {v.v === 'offline' && <Offline />}
      {v.v === 'turn' && <Turn i={v.i} />}
      {v.v === 'pass' && <Pass i={v.i} />}
      {v.v === 'reveal' && <Reveal />}
      {r.cam && <RelayCam o={r.cam} />}
    </main>
  );
}

function Hub({ server, err }: { server: any[] | null; err: string }) {
  const t = useT(); const conf = RL.isConfigured();
  const rows = RL.knownRows(server);
  return <>
    <Head title="릴레이 네컷" sub="링크를 보내면 친구들이 각자 시간 날 때 한 컷씩 채워서 네컷이 완성돼요." />
    {conf ? <Create /> : <div className={u.card}><p className={u.calm}>{t('릴레이 링크는 서버가 준비되면 쓸 수 있어요. 지금은 한 기기로 돌려 찍을 수 있어요.')}</p></div>}
    <div className={u.card}>
      <h3>📱 {t('한 기기로 돌려 찍기')}</h3>
      <p>{t('폰 하나를 차례로 건네며 한 컷씩 찍어요. 서로의 컷은 마지막에 한꺼번에 공개돼요. 인터넷이 없어도 돼요.')}</p>
      <div className={u.row}><Button variant={conf ? 'secondary' : 'primary'} onClick={RL.openOffline}>{t('돌려 찍기 시작')}</Button></div>
    </div>
    {(rows.length > 0 || err) && <div className={u.card}>
      <h3>{t('내 릴레이')}</h3>
      {err && <p className={u.err}>{t(err)}</p>}
      <ul className={u.list}>{rows.map((x) => <li key={x.id}>
        <span><b>{x.title || t('릴레이 네컷')}</b><br />{x.slots ? t(x.finished ? '완성됐어요' : `${x.slots}칸 중 ${x.count || 0}칸 채웠어요`) + (x.expiresAt ? ' · ' + t(`${RL.dateKo(x.expiresAt)}까지`) : '') : t(x.host ? '내가 만든 릴레이' : '참여한 릴레이')}</span>
        <Button onClick={() => RL.openRelay(x.id)}>{t('열기')}</Button></li>)}</ul>
    </div>}
  </>;
}

function Create() {
  const t = useT(); const ed = state.edition || 'xmas';
  const [pick, setPick] = useState('now'); const [lay, setLay] = useState(RL.portable(state.cfg || {}).layout);
  const [title, setTitle] = useState(''); const [multi, setMulti] = useState(false); const [err, setErr] = useState(''); const [busy, setBusy] = useState(false);
  const presets = useMemo(() => (core.PRESETS || []).filter((p: any) => p.ed === ed).slice(0, 8), [ed]);
  const lays = (core.LAYOUTS || []).filter((l: any) => ['strip', 'wide', 'square', 'grid6', 'grid6w', 'grid9'].includes(l.id));
  const cfg = RL.createCfg(pick, lay);
  return (
    <div className={u.card}>
      <h3>{t('새 릴레이 만들기')}</h3>
      <div className={s.split}>
        <CanvasBox className={s.prev} make={() => RL.composeTo(cfg, [], 0.22)} deps={[JSON.stringify(cfg)]} />
        <div>
          <span className={u.lbl}>{t('프레임')}</span>
          <div className={u.chips} role="group" aria-label={t('프레임')}>
            {[['now', '지금 프레임'], ...presets.map((p: any) => [p.id, p.name])].map(([id, name]) => <button key={id} type="button" aria-pressed={id === pick} onClick={() => setPick(id)}>{t(name)}</button>)}
          </div>
          {pick === 'now' && RL.lostParts(state.cfg) && <p>{t('내 프레임의 그림 파일은 친구 폰에 없어서, 그 부분만 빼고 보내요.')}</p>}
          <span className={u.lbl}>{t('모양 (사람 수)')}</span>
          <div className={u.chips} role="group" aria-label={t('모양')}>
            {lays.map((l: any) => <button key={l.id} type="button" aria-pressed={l.id === lay} onClick={() => setLay(l.id)}>{t(core.layoutName(l.id)) + ' · ' + t(l.n + '명')}</button>)}
          </div>
          <label className={u.lbl} htmlFor="mcrTitle">{t('이름 (선택)')}</label>
          <input className={u.in} id="mcrTitle" maxLength={30} placeholder={t('예) 우리 넷 크리스마스')} autoComplete="off" value={title} onChange={(e) => setTitle(e.target.value)} />
          <label className={u.check}><input type="checkbox" checked={multi} onChange={(e) => setMulti(e.target.checked)} /><span>{t('한 사람이 여러 칸을 채워도 돼요')}</span></label>
        </div>
      </div>
      <p>{t('링크는 30일 동안 열려 있어요. 링크를 가진 사람은 누구나 사진을 볼 수 있어요.')}</p>
      <p className={u.err} role="status">{t(err)}</p>
      <div className={u.row}><Button variant="primary" disabled={busy} onClick={async () => { setBusy(true); setErr(''); setErr(await RL.create(pick, lay, title, multi)); setBusy(false); }}>🔗 {t('링크 만들기')}</Button></div>
    </div>
  );
}

function RelayPage() {
  const t = useT(); const r = useStore(RL.relay); const cur = r.cur!;
  const { data, imgs } = cur, R0 = data.relay, cfg = R0.cfg || { layout: 'strip' };
  const n = R0.slots || RL.nOf(cfg), filled = (data.cuts || []).length;
  const mineCut = (data.cuts || []).find((c: any) => c.mine);
  const can = !mineCut || R0.multi;
  const [nick, setNick] = useState(RL.local.name || '');
  const [hostErr, setHostErr] = useState('');
  useEffect(() => {
    if (R0.finished) return;
    const id = setInterval(() => { if (RL.relay.cur && !document.hidden && !RL.relay.cam) RL.refreshQuiet(); }, 20000);
    return () => clearInterval(id);
  }, [cur.id, R0.finished]);
  const sub = R0.finished ? (R0.done ? '모든 칸이 채워져서 완성됐어요!' : '마감된 릴레이예요.') : `${n}칸 중 ${filled}칸 채웠어요 · ${RL.dateKo(R0.expiresAt)}까지 열려 있어요`;
  const act = async (a: string, ask?: string) => { setHostErr(''); setHostErr(await RL.manage(a, ask)); };
  return <>
    <Head title={R0.title || '릴레이 네컷'} sub={sub} />
    {R0.finished ? <Final cfg={cfg} n={n} /> : <>
      {data.host && cur.fresh && <ShareCard />}
      <div className={u.card}>
        <div className={s.split}>
          <CanvasBox className={s.prev} make={() => RL.composeTo(cfg, imgs.map((x) => x && x.img), 0.26)} deps={[cur, imgs]} />
          <div>
            <h3>{t(can ? '빈 칸을 골라 한 컷 찍어 주세요' : '내 컷이 들어갔어요 💛')}</h3>
            <p>{t(can ? '1~3번 찍어 보고 가장 마음에 드는 컷을 올려요. 다 채워지면 이 링크에서 완성된 사진을 볼 수 있어요.' : '다른 친구들이 채우면 이 링크에서 완성된 사진을 볼 수 있어요.')}</p>
            <div className={u.bar} role="progressbar" aria-valuemin={0} aria-valuemax={n} aria-valuenow={filled} aria-label={t('채운 칸')}><i style={{ width: Math.round(filled / n * 100) + '%' }} /></div>
            {can && <><label className={u.lbl} htmlFor="mcrNick">{t('내 이름 (사진 아래 칸 목록에만 보여요)')}</label>
              <input className={u.in} id="mcrNick" maxLength={12} placeholder={t('예) 지민')} autoComplete="nickname" value={nick} onChange={(e) => setNick(e.target.value)} onBlur={() => { RL.local.name = RL.clean(nick, 12); RL.saveLocal(); }} /></>}
          </div>
        </div>
        <div className={s.slots} role="list" aria-label={t('칸')}>
          {Array.from({ length: n }, (_, i) => {
            const c = (data.cuts || []).find((x: any) => x.slot === i), im = imgs[i];
            if (c) return <div key={i} className={s.slot + ' ' + s.filled} role="listitem">
              {im && im.url ? <img src={im.url} alt="" /> : <div className={s.ph}>🖼️</div>}
              <b>{t(`${i + 1}번`)} · {c.name || t('이름 없음')}</b><small>{t(c.mine ? '내가 찍은 컷' : '채웠어요')}</small>
              {(c.mine || data.host) && <Button className={s.x} aria-label={t(`${i + 1}번 컷 빼기`)} onClick={() => RL.removeCut(i, c.mine)}>{t(c.mine ? '내 컷 빼기' : '이 컷 빼기')}</Button>}
            </div>;
            return <button key={i} type="button" className={s.slot} role="listitem" disabled={!can} aria-label={t(`${i + 1}번 칸에 찍기`)} onClick={() => RL.takeCut(i, () => RL.clean(nick, 12))}>
              <div className={s.ph} aria-hidden="true">📷</div><b>{t(`${i + 1}번 칸`)}</b><small>{t(can ? '여기에 찍기' : '비어 있어요')}</small></button>;
          })}
        </div>
        <div className={u.row}>
          <Button onClick={() => RL.openRelay(cur.id)}>↻ {t('새로고침')}</Button>
          {!data.host && <Button onClick={() => RL.shareLink(false)}>🔗 {t('링크 공유')}</Button>}
        </div>
      </div>
    </>}
    {data.host && <div className={u.card}>
      <h3>{t('내가 만든 릴레이')}</h3>
      <p>{R0.finished ? t('완성된 사진은 링크를 가진 친구 모두가 볼 수 있어요.') : t(`${n - filled}칸이 남았어요. 다 안 채워져도 마감하면 지금까지의 컷으로 완성돼요.`)}</p>
      <p className={u.err} role="status">{t(hostErr)}</p>
      <div className={u.row}>
        {!R0.finished && <Button onClick={() => RL.shareLink(true)}>🔔 {t('다시 알리기')}</Button>}
        {!R0.finished && !cur.fresh && <Button onClick={RL.showShare}>🔗 {t('링크 · QR')}</Button>}
        {!R0.finished && <Button onClick={() => act('close', filled ? `지금 ${filled}칸으로 마감할까요? 빈 칸은 비워 둔 채로 완성돼요.` : '아직 아무도 안 찍었어요. 마감할까요?')}>{t('마감하기')}</Button>}
        {R0.closed && <Button onClick={() => act('reopen')}>{t('다시 열기')}</Button>}
        <Button onClick={() => act('delete', '릴레이와 모든 컷을 지울까요? 링크로 더 이상 볼 수 없어요.')}>{t('릴레이 지우기')}</Button>
      </div>
    </div>}
    <Back />
  </>;
}
function ShareCard() {
  const t = useT(); const cur = RL.relay.cur!; const url = RL.linkOf(cur.id);
  return <div className={u.card}>
    <h3>{t('링크를 친구들에게 보내 주세요')}</h3>
    <div className={s.qrRow}><Qr text={url} size={264} label={t('릴레이 링크 QR 코드')} className={s.qr} />
      <div className={s.grow}><p>{t('친구가 링크를 열고 빈 칸을 골라 한 컷씩 찍어요. 나도 한 칸을 채울 수 있어요.')}</p><div className={u.link}>{url}</div></div></div>
    <div className={u.row}><Button variant="primary" onClick={() => RL.shareLink(false)}>{t('공유하기')}</Button><Button onClick={() => RL.copyLink(url)}>{t('링크 복사')}</Button></div>
  </div>;
}
function Final({ cfg, n }: { cfg: any; n: number }) {
  const t = useT(); const cur = RL.relay.cur!; const imgs = cur.imgs.map((x) => x && x.img);
  const filled = imgs.filter(Boolean).length; const names = (cur.data.cuts || []).map((c: any) => c.name).filter(Boolean);
  return <div className={u.card}>
    <div className={s.final}>
      <CanvasBox className={reduceMotion() ? '' : s.pop} make={() => RL.composeTo(cfg, imgs, 0.5)} deps={[cur]} label={t('완성된 릴레이 사진')} />
      <p>{(names.length ? names.join(' · ') + ' ' + t('함께 만든 사진이에요') : t(`${filled}명이 함께 만든 사진이에요`)) + (filled < n ? ' ' + t(`(${n - filled}칸은 비어 있어요)`) : '')}</p>
    </div>
    <div className={u.row}>
      <Button variant="primary" onClick={() => RL.saveFinal(cfg, imgs)}>💾 {t('사진 저장')}</Button>
      {filled > 0 && <Button onClick={() => RL.decorate(cfg, imgs, n)}>✨ {t('꾸미기')}</Button>}
    </div>
  </div>;
}
/* ---- 한 기기로 돌려 찍기 ---- */
function Offline() {
  const t = useT(); const off = RL.relay.off!;
  return <>
    <Head title="한 기기로 돌려 찍기" sub={`폰을 차례로 건네며 ${off.n}명이 한 컷씩 찍어요. 서로의 컷은 마지막에 한꺼번에 공개돼요.`} />
    <div className={u.card}><div className={s.split}>
      <CanvasBox className={s.prev} make={() => RL.composeTo(off.cfg, [], 0.22)} deps={[off]} />
      <div><h3>{t('지금 프레임으로 찍어요')}</h3><p>{t('다른 프레임이나 사람 수로 하려면 촬영 탭에서 프레임을 먼저 바꿔 주세요.')}</p>
        <div className={u.row}><Button variant="primary" onClick={() => RL.offTurn(0)}>{t('첫 번째 사람부터 시작')}</Button></div></div>
    </div></div>
    <div className={u.row}><Button onClick={RL.openHub}>‹ {t('릴레이 네컷')}</Button></div>
  </>;
}
function Turn({ i }: { i: number }) {
  const t = useT(); const off = RL.relay.off!; const [nick, setNick] = useState('');
  return <>
    <Head title={`${i + 1}번째 사람 차례예요`} sub={i ? '앞사람 컷은 마지막까지 비밀이에요.' : ''} />
    <div className={u.card}><div className={s.turn}>
      <div className={s.bigEmoji} aria-hidden="true">{i ? '🤝' : '📸'}</div>
      <h3>{t(i ? '폰을 받았나요?' : '준비됐나요?')}</h3>
      <p>{t(`${off.n}칸 중 ${i + 1}번째 칸을 찍어요. 1~3번 찍고 가장 좋은 컷을 골라요.`)}</p>
      <label className={u.lbl} htmlFor="mcrOffNick">{t('내 이름')}</label>
      <input className={u.in} id="mcrOffNick" maxLength={12} placeholder={t('이름 (선택)')} autoComplete="off" value={nick} onChange={(e) => setNick(e.target.value)} />
      <div className={u.row}>
        <Button variant="primary" onClick={() => RL.offShoot(i, nick)}>{t('카메라 켜기')}</Button>
        {i > 0 && <Button onClick={RL.offReveal}>{t('여기서 끝내고 공개')}</Button>}
      </div>
    </div></div>
  </>;
}
function Pass({ i }: { i: number }) {
  const t = useT();
  return <><Head title="찍었어요!" />
    <div className={u.card}><div className={s.turn}>
      <div className={s.bigEmoji} aria-hidden="true">🙈</div><h3>{t('다음 사람에게 폰을 건네 주세요')}</h3><p>{t('방금 찍은 컷은 마지막에 다 같이 봐요.')}</p>
      <div className={u.row}><Button variant="primary" onClick={() => RL.offTurn(i + 1)}>{t(`${i + 2}번째 사람 시작`)}</Button></div>
    </div></div></>;
}
function Reveal() {
  const t = useT(); const off = RL.relay.off!; const names = off.names.filter(Boolean);
  return <><Head title="짜잔! 완성됐어요" sub={names.length ? names.join(' · ') + ' ' + t('함께 찍었어요') : ''} />
    <div className={u.card}>
      <div className={s.final}><CanvasBox className={reduceMotion() ? '' : s.pop} make={() => RL.composeTo(off.cfg, off.cuts.slice(), 0.5)} deps={[off]} label={t('완성된 사진')} /></div>
      <div className={u.row}>
        <Button variant="primary" onClick={() => RL.decorate(off.cfg, off.cuts.slice(), off.n)}>✨ {t('꾸미고 저장하기')}</Button>
        <Button onClick={RL.offSave}>💾 {t('바로 저장')}</Button>
        <Button onClick={RL.openOffline}>{t('다시 하기')}</Button>
      </div>
    </div></>;
}
