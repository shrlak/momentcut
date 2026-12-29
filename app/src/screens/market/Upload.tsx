// 내 프레임 올리기 / 마켓 프레임 고치기 (js/market.js openUpload): pick a 내 프레임, title, price (무료 or 1 Moment —
// js/config.js MARKET.PRICE_STEPS), description, tags, first-time seller name + 판매자 약관 동의, "직접 만들었어요" check.
// The file is the same momentcut-frame JSON (v:2, pictures included) and goes up as a raw body (market-upload).
import { useEffect, useState } from 'react';
import { useT } from '../../engine/i18n';
import { toast } from '../../components/Toast';
import * as M from '../../engine/frames/market';
import { useStudio, sampleImages } from '../../engine/frames/studio';
import * as F from '../../engine/frames/session';
import { DrawCanvas } from '../frames/ui';
import { Modal } from './Modal';
import { toMine } from './Dialogs';
import s from './Market.module.css';

export function Upload({ edit, onClose, onDone }: { edit?: any; onClose: () => void; onDone: (edit: boolean) => void }) {
  const t = useT();
  const S = useStudio();
  const frames: any[] = S ? S.loadFrames() : [];
  const [prof, setProf] = useState<any>(null);
  const [err, setErr] = useState('');
  const [picked, setPicked] = useState<any>(edit ? null : frames[0] || null);
  const [title, setTitle] = useState(edit ? edit.title : (frames[0] ? frames[0].name : ''));
  const [desc, setDesc] = useState(edit ? edit.description || '' : '');
  const [tags, setTags] = useState(edit ? edit.tags.map((x: string) => '#' + x).join(' ') : '');
  const steps = M.priceSteps();
  if (edit && !steps.includes(edit.price)) steps.push(edit.price);
  const [price, setPrice] = useState(String(edit ? edit.price : 0));
  const [own, setOwn] = useState(false);
  const [sname, setSname] = useState(''), [agree, setAgree] = useState(false);
  const [msg, setMsg] = useState(''), [busy, setBusy] = useState(false);
  useEffect(() => {
    M.call('profile-get', {}).then((r: any) => { setProf(r.profile); setSname(r.profile.sellerName || ''); setAgree(!!r.profile.sellerAgreedAt); }).catch((e: any) => setErr(M.errText(e)));
  }, []);
  const head = <h2>{t(edit ? '마켓 프레임 고치기' : '내 프레임 올리기')}</h2>;
  if (!S || (!prof && !err)) return <Modal label={edit ? '마켓 프레임 고치기' : '내 프레임 올리기'} onClose={onClose}>{head}<div className={s.form} /></Modal>;
  if (err) return <Modal label={edit ? '마켓 프레임 고치기' : '내 프레임 올리기'} onClose={onClose}>{head}<div className={s.form}><p className={s.calm}>{t(err)}</p></div></Modal>;
  if (!edit && !frames.length) {
    return (
      <Modal label="내 프레임 올리기" onClose={onClose}>{head}
        <div className={s.form}>
          <p className={s.calm}>{t('올릴 내 프레임이 없어요. 내 프레임에서 먼저 만들어 주세요.')}</p>
          <div className={s.btns}><button type="button" className={s.btn + ' ' + s.primary} onClick={() => { onClose(); toMine(); F.open('new'); }}>{t('프레임 만들러 가기')}</button></div>
        </div>
      </Modal>
    );
  }
  const choose = (fr: any) => {
    setPicked(fr);
    if (fr && !edit && (!title.trim() || frames.some((x) => x.name === title))) setTitle(fr.name);
  };
  const needSeller = !prof.sellerName || !prof.sellerAgreedAt;
  const go = async () => {
    if (!own) { setMsg('직접 만든 프레임인지 확인해 주세요.'); (document.getElementById('mktOwn') as HTMLInputElement | null)?.focus(); return; }
    if (!edit && !picked) { setMsg('올릴 프레임을 골라 주세요.'); return; }
    setBusy(true);
    try {
      if (needSeller) {
        const patch: any = {};
        if (sname.trim() !== (prof.sellerName || '')) patch.sellerName = sname;
        if (!prof.sellerAgreedAt) { if (!agree) { setMsg('판매자 약관 동의가 필요해요.'); return; } patch.sellerAgree = true; }
        if (Object.keys(patch).length) { setMsg('판매자 정보를 저장하는 중이에요…'); await M.call('profile-update', patch); }
      }
      setMsg('올리는 중이에요…');
      const payload: any = { title, description: desc, tags, price: +price };
      if (edit) payload.id = edit.id;
      if (picked) {
        const imgs = await M.frameImages(picked);
        payload.file = M.frameFile(picked, imgs);
        const th = await M.makeThumb(picked);
        if (th) payload.thumb = th;
      }
      const r = await M.rawCall('market-upload', JSON.stringify(payload));
      onClose();
      toast(t(edit ? '고쳤어요' : `"${r.item.title}"을 마켓에 올렸어요`));
      onDone(!!edit);
    } catch (e) { console.warn('[market] upload', e); setMsg(M.errText(e)); }
    finally { setBusy(false); }
  };
  return (
    <Modal label={edit ? '마켓 프레임 고치기' : '내 프레임 올리기'} onClose={onClose}>
      {head}
      <div className={s.form}>
        <label className={s.f}>{t(edit ? '파일 바꾸기 (선택)' : '올릴 프레임')}
          <ul className={s.pick} aria-label={t('올릴 프레임')}>
            {edit && <li><button type="button" aria-pressed={!picked} onClick={() => choose(null)}><span>{t('파일은 그대로')}</span></button></li>}
            {frames.map((fr) => <li key={fr.id}><button type="button" aria-pressed={!!picked && picked.id === fr.id} onClick={() => choose(fr)}>
              <DrawCanvas dep={fr.id + fr.at} draw={(c) => S.renderPreview(c, fr.cfg, { scale: 0.08, layout: fr.cfg.layout, images: sampleImages() })} /><span data-no-i18n="">{fr.name}</span></button></li>)}
          </ul>
        </label>
        <div className={s.two}>
          <label className={s.f}>{t('제목')}<input type="text" maxLength={30} value={title} onChange={(e) => setTitle(e.target.value)} /></label>
          <label className={s.f}>{t('가격')}<select value={price} onChange={(e) => setPrice(e.target.value)}>{steps.map((p) => <option key={p} value={String(p)}>{p ? M.cr(p) : t(`무료 나눔 (0 ${M.CNAME()})`)}</option>)}</select></label>
        </div>
        <label className={s.f}>{t('설명 (선택)')}<textarea maxLength={400} rows={2} placeholder={t('어떤 행사·분위기에 어울리는지 적어 주세요')} value={desc} onChange={(e) => setDesc(e.target.value)} /></label>
        <label className={s.f}>{t('태그 (선택)')}<input type="text" maxLength={80} placeholder={t('#겨울 #가족 (최대 6개)')} value={tags} onChange={(e) => setTags(e.target.value)} /></label>
        {needSeller && <>
          <label className={s.f}>{t('판매자 이름 (처음 한 번)')}<input type="text" maxLength={20} placeholder={t('마켓에 보일 판매자 이름')} value={sname} onChange={(e) => setSname(e.target.value)} /></label>
          <label className={s.check}><input type="checkbox" checked={agree} disabled={!!prof.sellerAgreedAt} onChange={(e) => setAgree(e.target.checked)} />
            <span>{t('판매자 약관에 동의해요 · ')}<a href={M.pageURL('terms.html#market')} target="_blank" rel="noopener">{t('약관 보기')}</a></span></label>
        </>}
        <label className={s.check}><input id="mktOwn" type="checkbox" checked={own} onChange={(e) => setOwn(e.target.checked)} /><span>{t('내가 직접 만들었고, 다른 사람의 캐릭터·로고·사진·글꼴 그림을 허락 없이 쓰지 않았어요.')}</span></label>
      </div>
      <p className={s.msg} role="status" aria-live="polite">{t(msg)}</p>
      <p className={s.note}>{t(`유료 프레임은 판매 금액에서 수수료를 뺀 만큼이 판매 수익으로 쌓여요. 출금(정산)은 아직 준비 중이에요.${M.testMode ? ' 지금은 테스트 모드예요.' : ''}`)}</p>
      <div className={s.btns}>
        <button type="button" className={s.btn + ' ' + s.secondary} onClick={onClose}>{t('취소')}</button>
        <button type="button" className={s.btn + ' ' + s.primary} disabled={busy} onClick={go}>{t(edit ? '저장' : '마켓에 올리기')}</button>
      </div>
    </Modal>
  );
}
