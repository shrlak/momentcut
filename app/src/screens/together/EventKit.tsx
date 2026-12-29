// 💐 행사 맞춤 (live s-eventkit, js/eventkit.js): 내 행사 list + the wizard (type, name, date, hashtag, phrase, initials,
// logo, colours, live previews of every shape, 앨범에 모으기 / 행사 모드로 고정). The frame is drawn by the verbatim engine.
import { useEffect, useRef, useState } from 'react';
import { useT } from '../../engine/i18n';
import { useEngine } from '../../engine';
import { useStore, core, navigate } from '../../engine/together/common';
import * as K from '../../engine/together/eventkit';
import { Button } from '../../components/Button';
import u from './ui.module.css';
import s from './EventKit.module.css';

export function EventKit() {
  const t = useT(); const k = useStore(K.kit); const [, setS] = useState(0);
  useEffect(() => { K.studioReady().then(() => setS((x) => x + 1)); }, []);
  return <main className={s.page}>
    <div className={u.head}><h2 tabIndex={-1}>{t('행사 맞춤')}</h2><p>{t('결혼식, 교회, 회사 행사에 맞춰 로고와 문구를 넣은 프레임을 만들고, 그날 찍은 네컷을 한 앨범에 모아요.')}</p></div>
    {k.events.length > 0 && <EventList />}
    <Wizard />
  </main>;
}
function Count({ ev }: { ev: any }) {
  const t = useT(); const [n, setN] = useState<number | null>(null);
  useEffect(() => { K.countOf(ev).then(setN); }, [ev]);
  return n == null ? null : <span>{' · ' + t(`사진 ${n}장`)}</span>;
}
function EventList() {
  const t = useT(); const k = useStore(K.kit);
  return <div className={u.card} role="group" aria-labelledby="mcekListT">
    <h3 id="mcekListT" className={s.cardT}>{t('내 행사')}</h3>
    {k.events.map((ev: any) => { const T = K.typeOf(ev.type); const meta = [t(T.name), K.fmtDate(ev.date), ev.album ? t('온라인 앨범 있음') : ''].filter(Boolean).join(' · ');
      return <div key={ev.id} className={s.ev}>
        <div className={s.evIco} aria-hidden="true" style={{ background: ev.bg, color: ev.accent }}>{T.icon}</div>
        <div><b>{ev.name}{ev.collect && <span className={s.live}>{t('모으는 중')}</span>}</b>
          <div className={s.meta}>{meta}<Count ev={ev} /></div>
          <div className={s.evRow}>
            <Button variant="primary" onClick={() => K.useFrame(ev, false)}>{t('이 프레임으로 찍기')}</Button>
            <Button onClick={() => K.useFrame(ev, true)}>🔒 {t('행사 모드로 고정')}</Button>
            <Button onClick={() => K.openAlbum(ev.id)}>{t('앨범 보기')}</Button>
            <Button aria-pressed={ev.collect} onClick={() => { K.setCollect(ev, !ev.collect); K.kit.emit(); }}>{t(ev.collect ? '앨범에 모으는 중 · 멈추기' : '이 행사 앨범에 모으기')}</Button>
            <Button aria-label={t(`${ev.name} 행사 지우기`)} onClick={() => K.removeEvent(ev)}>{t('지우기')}</Button>
          </div></div>
      </div>; })}
  </div>;
}
function Preview({ type, name, spec }: { type: string; name: string; spec: any }) {
  const t = useT(); const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const c = ref.current; if (!c) return;
    const id = setTimeout(() => {
      try {
        const cfg = K.buildCfg(spec, null);
        core.compose(c, Object.assign({}, cfg, { layout: type }), [], { scale: 0.34 });
        const ov = K.overlayCanvas(type, spec, cfg, 0.68); const x = c.getContext('2d');
        if (x && ov.width) { x.setTransform(1, 0, 0, 1, 0, 0); x.drawImage(ov, 0, 0, c.width, c.height); }
      } catch (e) { console.warn('[eventkit] preview', e); }
    }, 60);
    return () => clearTimeout(id);
  });
  return <figure><canvas ref={ref} className={s[type]} role="img" aria-label={t(name) + ' ' + t('프레임 미리보기')} /><figcaption>{t(name)}</figcaption></figure>;
}
function Wizard() {
  const t = useT(); const k = useStore(K.kit); useEngine();
  const [sp, setSp] = useState<any>(() => K.defaultSpec());
  const [name, setName] = useState(''); const [date, setDate] = useState(''); const [tag, setTag] = useState(''); const [phrase, setPhrase] = useState(() => K.defaultSpec().phrase); const [mono, setMono] = useState('');
  const [collect, setCollect] = useState(true); const [lock, setLock] = useState(false); const [err, setErr] = useState(''); const [busy, setBusy] = useState(false); const [, bumpLogo] = useState(0);
  const T = K.typeOf(sp.type);
  const spec = { ...sp, name: K.clean(name, 22) || T.ph, date: /^\d{4}-\d{2}-\d{2}$/.test(date) ? date : '', phrase: K.clean(phrase, 28),
    hashtag: K.clean(tag, 21).replace(/^#+/, '').replace(/\s+/g, '').slice(0, 20), monogram: sp.type === 'wedding' ? K.clean(mono, 7) : '' };
  const setType = (id: string) => {
    const N = K.typeOf(id), was = K.typeOf(sp.type); const n = { ...sp, type: N.id };
    if (!phrase || was.phrases.includes(phrase) || was.phrases.map((p: string) => t(p)).includes(phrase)) setPhrase(t(N.phrases[0]));
    if ((sp.bg === was.bg && sp.accent === was.accent) || was.swatches.some(([b, a]: string[]) => b === sp.bg && a === sp.accent)) { n.bg = N.bg; n.accent = N.accent; }
    setSp(n);
  };
  const onLogo = async (f: File | undefined) => {
    if (!f) return;
    if (!/^image\/(png|jpeg)$/.test(f.type)) { setErr('PNG나 JPG 파일만 쓸 수 있어요'); return; }
    if (f.size > 20 * 1024 * 1024) { setErr('파일이 너무 커요 (20MB까지)'); return; }
    try { const logo = await K.resizeLogo(f); setErr(''); setSp((x: any) => ({ ...x, logo })); setTimeout(() => bumpLogo((n) => n + 1), 400); } catch (e) { setErr('이미지를 읽지 못했어요'); }
  };
  const go = async () => {
    if (busy) return;
    if (!K.clean(name, 22)) { setErr('행사 이름을 넣어 주세요'); document.getElementById('mcekName')?.focus(); return; }
    setErr(''); setBusy(true);
    try { const ev = await K.createEvent(spec, { collect, lock }); if (ev && !lock) { setName(''); setDate(''); setTag(''); setMono(''); } } finally { setBusy(false); }
  };
  const PREV = K.previewLayouts();
  return <div className={u.card} role="group" aria-labelledby="mcekNewT">
    <h3 id="mcekNewT" className={s.cardT}>{t(k.events.length ? '새 행사 만들기' : '행사 프레임 만들기')}</h3>
    <fieldset className={s.fs}><legend className={s.lbl}>{t('어떤 행사예요?')}</legend>
      <div className={s.types} role="radiogroup" aria-label={t('행사 종류')} onKeyDown={(e) => {
        if (!/^Arrow(Left|Right|Up|Down)$/.test(e.key)) return; e.preventDefault();
        const i = K.TYPES.findIndex((x: any) => x.id === sp.type), d = /Left|Up/.test(e.key) ? -1 : 1, n = K.TYPES[(i + d + K.TYPES.length) % K.TYPES.length];
        setType(n.id); setTimeout(() => (document.querySelector(`[data-ektype="${n.id}"]`) as HTMLElement | null)?.focus(), 0);
      }}>
        {K.TYPES.map((x: any) => <button key={x.id} type="button" className={s.type} role="radio" aria-checked={x.id === sp.type} data-ektype={x.id} tabIndex={x.id === sp.type ? 0 : -1} onClick={() => setType(x.id)}><span aria-hidden="true">{x.icon}</span>{t(x.name)}</button>)}
      </div></fieldset>
    <div className={s.field}><label className={s.lbl} htmlFor="mcekName">{t('행사 이름')}<small>{t('프레임 제목이 돼요 · 22자')}</small></label>
      <input className={u.in} id="mcekName" maxLength={22} autoComplete="off" placeholder={t(T.ph)} value={name} onChange={(e) => setName(e.target.value)} /></div>
    <div className={s.grid2}>
      <div className={s.field}><label className={s.lbl} htmlFor="mcekDate">{t('날짜')}<small>{t('선택')}</small></label><input className={u.in} id="mcekDate" type="date" value={date} onChange={(e) => setDate(e.target.value)} /></div>
      <div className={s.field}><label className={s.lbl} htmlFor="mcekTag">{t('해시태그')}<small>{t('선택 · 20자')}</small></label><input className={u.in} id="mcekTag" maxLength={21} placeholder={t('#우리의날')} autoComplete="off" value={tag} onChange={(e) => setTag(e.target.value)} /></div>
    </div>
    <div className={s.field}><label className={s.lbl} htmlFor="mcekPhrase">{t('짧은 문구')}<small>{t('28자')}</small></label>
      <input className={u.in} id="mcekPhrase" maxLength={28} autoComplete="off" value={phrase} onChange={(e) => setPhrase(e.target.value)} />
      <div className={s.sugg} role="group" aria-label={t('문구 추천')}>{T.phrases.map((p: string) => <button key={p} type="button" onClick={() => setPhrase(t(p))}>{t(p)}</button>)}</div></div>
    {sp.type === 'wedding' && <div className={s.field}><label className={s.lbl} htmlFor="mcekMono">{t('이니셜')}<small>{t('선택 · 프레임 위 동그라미 안에 들어가요')}</small></label>
      <input className={u.in} id="mcekMono" maxLength={7} placeholder="M & J" autoComplete="off" value={mono} onChange={(e) => setMono(e.target.value)} /></div>}
    <div className={s.field}><div className={s.lbl}>{t('로고')}<small>{t('선택 · PNG(투명 배경 추천) 또는 JPG')}</small></div>
      <div className={s.logo}>{sp.logo && <img src={sp.logo} alt={t('고른 로고')} />}
        <label className={s.file}>{t('로고 파일 고르기')}<input type="file" accept="image/png,image/jpeg" aria-label={t('로고 파일 고르기')} onChange={(e) => { const f = e.target.files && e.target.files[0]; e.target.value = ''; onLogo(f || undefined); }} /></label>
        {sp.logo && <Button onClick={() => setSp((x: any) => ({ ...x, logo: '' }))}>{t('로고 빼기')}</Button>}</div></div>
    <div className={s.field}><div className={s.lbl}>{t('색')}</div>
      <div className={s.sw} role="group" aria-label={t('추천 색 조합')}>{T.swatches.map(([b, a]: string[], i: number) => <button key={i} type="button" aria-label={t(`색 조합 ${i + 1}`)} aria-pressed={b === sp.bg && a === sp.accent} style={{ background: b }} onClick={() => setSp((x: any) => ({ ...x, bg: b, accent: a }))}><i style={{ background: a }} /></button>)}</div>
      <div className={u.row + ' ' + s.colors}>
        <label className={s.color}><input type="color" aria-label={t('배경 색')} value={sp.bg} onChange={(e) => setSp((x: any) => ({ ...x, bg: K.hexOr(e.target.value, x.bg) }))} />{t('배경 색')}</label>
        <label className={s.color}><input type="color" aria-label={t('포인트 색')} value={sp.accent} onChange={(e) => setSp((x: any) => ({ ...x, accent: K.hexOr(e.target.value, x.accent) }))} />{t('포인트 색')}</label></div></div>
    <div className={s.field}><div className={s.lbl}>{t('미리보기')}</div>
      <div className={s.prev} role="group" aria-label={t('프레임 미리보기')}>{PREV.map(([ty, n]: string[]) => <Preview key={ty} type={ty} name={n} spec={spec} />)}</div>
      <p className={u.small}>{t('세 모양 모두 만들어져요. 촬영할 때 고른 모양으로 나와요.')}</p></div>
    <div className={s.field}>
      <label className={u.check}><input type="checkbox" checked={collect} onChange={(e) => setCollect(e.target.checked)} /><span>{t('행사 앨범에 모으기')}<small>{t('이 기기에서 완성한 네컷과 손님 폰에서 온 사진을 이 행사 앨범에 담아요.')}</small></span></label>
      <label className={u.check}><input type="checkbox" checked={lock} onChange={(e) => setLock(e.target.checked)} /><span>{t('만든 뒤 행사 모드로 고정하기')}<small>{t('PIN을 정하면 손님은 이 프레임으로 바로 찍어요.')}</small></span></label></div>
    <div className={u.err} aria-live="polite">{t(err)}</div>
    <div className={u.row}><Button variant="primary" disabled={busy} onClick={go}>{t(busy ? '만드는 중…' : '프레임 만들기')}</Button><Button onClick={() => navigate('/start')}>{t('홈으로')}</Button></div>
  </div>;
}
