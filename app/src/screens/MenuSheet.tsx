// The header "•••" menu: language, full screen, static pages.
import { useT, setLang, lang } from '../engine/i18n';
import { navigate } from '../router';
import { Sheet } from '../components/Sheet';
import { Button } from '../components/Button';
import { Segmented } from '../components/Controls';
import { pageURL } from '../engine/account';
import { toast } from '../components/Toast';

export function MenuSheet({ open, onClose }: { open: boolean; onClose: () => void }) {
  const t = useT();
  const go = (to: string) => { onClose(); navigate(to); };
  const fs = () => { try { document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen(); } catch (e) { toast(t('전체 화면을 쓸 수 없어요')); } onClose(); };
  return (
    <Sheet open={open} onClose={onClose} title={t('메뉴')}>
      <Segmented label={t('언어')} value={lang()} onChange={(v) => setLang(v)} options={[{ v: 'ko', label: '한국어' }, { v: 'en', label: 'English' }]} />
      <Button block onClick={() => go('/gallery')}>{t('갤러리')}</Button>
      <Button block onClick={() => go('/pricing')}>{t('요금제')}</Button>
      <Button block onClick={fs}>{t('전체 화면')}</Button>
      <div style={{ display: 'flex', gap: 12, justifyContent: 'center', flexWrap: 'wrap', fontSize: 13 }}>
        <a href={pageURL('about.html')} target="_blank" rel="noopener">{t('소개')}</a>
        <a href={pageURL('support.html')} target="_blank" rel="noopener">{t('고객센터')}</a>
        <a href={pageURL('terms.html')} target="_blank" rel="noopener">{t('이용약관')}</a>
        <a href={pageURL('privacy.html')} target="_blank" rel="noopener">{t('개인정보 처리방침')}</a>
      </div>
    </Sheet>
  );
}
