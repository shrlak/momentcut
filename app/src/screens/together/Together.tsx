// 함께 tab (live s-together, js/shell.js): 친구와 · 행사 · 더 즐기기 groups of cards.
// Visibility rules as the live shell: 친구와 cards only with 프로 (MC.billing state / ALL_FREE), 행사 모드 only when signed in
// (or already on), 행사 앨범 once an event exists, nothing in 행사 모드. Other areas add cards with addTogetherCard().
import { useEffect, useState } from 'react';
import { useT } from '../../engine/i18n';
import { useEngine } from '../../engine';
import { Page } from '../../components/Page';
import { Icon } from '../../components/Icon';
import { navigate } from '../../router';
import { useStore, paidActive, loggedIn, MC, ready } from '../../engine/together/common';
import { cards, type TCard } from '../../engine/together/cards';
import { useSlot } from '../../engine/extras/slots';
import * as Duo from '../../engine/together/duo';
import * as Relay from '../../engine/together/relay';
import * as Remote from '../../engine/together/remote';
import * as Guests from '../../engine/together/guests';
import * as Ev from '../../engine/together/event';
import * as Kit from '../../engine/together/eventkit';
import s from './Together.module.css';

// js/shell.js EMOJI → line icon names (cards from other modules may pass an emoji)
const EMOJI: Record<string, string> = { '🔒': 'lock', '🔐': 'lock', '👯': 'duo', '👭': 'duo', '👫': 'duo', '💐': 'bouquet', '🌸': 'bouquet', '🖼️': 'album', '🖼': 'album', '📲': 'qr',
  '📚': 'book', '📖': 'book', '🐾': 'paw', '🐶': 'paw', '🎯': 'target', '🔗': 'link', '📱': 'remote', '⏳': 'hourglass', '⌛': 'hourglass', '🎁': 'gift', '💌': 'message', '✉️': 'message',
  '💖': 'heart', '❤️': 'heart', '💘': 'heart', '⭐': 'star', '🌟': 'star', '✨': 'sparkle', '📸': 'shoot', '📷': 'shoot', '🎥': 'video', '🎞️': 'video', '🎬': 'video', '🎵': 'music', '🎶': 'music',
  '🗓️': 'calendar', '📅': 'calendar', '☀️': 'sun', '🖊️': 'pen', '✏️': 'pen', '👛': 'wallet', '💳': 'wallet', '👗': 'shirt', '👕': 'shirt', '🕺': 'pose', '💃': 'pose', '🪞': 'mirror', '🏷️': 'stamp', '🎨': 'palette', '🎂': 'gift', '🎉': 'sparkle' };
const iconName = (ic: any) => (typeof ic !== 'string' ? null : /^[a-z]+$/.test(ic) ? ic : EMOJI[ic.trim()] || EMOJI[ic.trim().replace(/\uFE0F/g, '')] || null);
const GROUPS: [string, string, string][] = [['friends', '친구와', '멀리 있어도 한 프레임에 같이 담아요.'], ['event', '행사', '결혼식·교회·회사 행사에서 손님을 맞아요.'], ['more', '더 즐기기', '']];

export function builtins(): TCard[] {
  const ev = Kit.activeEv();
  return [
    { id: 'duo', group: 'friends', order: 1, icon: 'duo', title: '멀리 있는 친구와 같이 찍기', desc: '코드 하나로 두 카메라를 한 프레임에 담아요', onClick: () => Duo.openModal('choose') },
    { id: 'relay', group: 'friends', order: 6, icon: 'link', title: '릴레이 네컷', desc: '링크를 보내면 친구들이 각자 시간 날 때 한 컷씩 채워요', onClick: Relay.openHubPaid },
    { id: 'remote', group: 'friends', order: 40, icon: 'remote', title: '폰을 리모컨으로', desc: '아이패드로 찍을 때 이 폰으로 셔터를 눌러요', onClick: Remote.openEntryPaid },
    Guests.hosting()
      ? { id: 'guests', group: 'event', order: 1, icon: 'qr', title: '손님 폰 갤러리 열기', desc: `받은 사진 ${Guests.gal.photos.length}장 · 다시 열어 QR을 보여 줘요`, badge: '열려 있어요', onClick: Guests.openGallery }
      : { id: 'guests', group: 'event', order: 1, icon: 'qr', title: '손님 폰으로 찍기', desc: 'QR 하나로 손님 사진이 이 화면에 모여요', onClick: Guests.openGallery },
    { id: 'event', group: 'event', order: 2, icon: 'lock', title: '행사 모드', desc: 'PIN으로 잠그고 손님을 차례로 맞아요', onClick: () => Ev.open(), when: () => Ev.isOn() || loggedIn() },
    { id: 'eventkit', group: 'event', order: 3, icon: 'bouquet', title: '행사 맞춤', desc: ev ? Kit.cardDesc() : '행사 종류에 맞춘 로고·문구 프레임을 만들어요', label: '행사 맞춤: 행사 프레임과 공유 앨범 만들기', onClick: () => navigate('/eventkit') },
    { id: 'evalbum', group: 'event', order: 4, icon: 'album', title: '행사 앨범', desc: Kit.albumDesc(), badge: ev ? '모으는 중' : '', when: () => Kit.kit.events.length > 0, onClick: () => { const e = Kit.albumEv(); if (e) Kit.openAlbum(e.id); else navigate('/eventkit'); } },
  ];
}
export function visible(c: TCard) {
  if (c.group === 'friends' && !paidActive()) return false;
  if (Ev.isOn() && !c.showInEvent) return false;
  if (c.when) { try { if (!c.when()) return false; } catch (e) { return false; } }
  return true;
}

export function Together() {
  const t = useT(); useEngine(); useStore(cards); useStore(Kit.kit); useStore(Guests.gal); useStore(Ev.evui);
  const [, setN] = useState(0);
  // billing / login state come from the service modules; redraw when they report
  useEffect(() => {
    let off: any = null; ready().then(() => { const B = MC().backend; if (B && B.onUser) off = B.onUser(() => setN((x) => x + 1)); const bl = MC().billing; if (bl && bl.onChange) bl.onChange(() => setN((x) => x + 1)); setN((x) => x + 1); });
    return () => { if (typeof off === 'function') off(); };
  }, []);
  const more = useSlot('homeMore').map((c: any) => ({ group: 'more', ...c }) as TCard);   // extras area (포즈 미션, 반려동물)
  const all = [...builtins(), ...cards.list, ...more.filter((m) => !cards.list.some((c) => c.id === m.id))].filter(visible).sort((a, b) => (a.order || 0) - (b.order || 0));
  return (
    <Page width="xl" className={s.page}>
      <div className={s.head}><h2>{t('함께')}</h2><p>{t('친구와 같이 찍거나, 행사에서 손님을 맞아요.')}</p></div>
      {GROUPS.map(([g, label, lead]) => {
        const list = all.filter((c) => (GROUPS.some(([x]) => x === c.group) ? c.group : 'more') === g);
        if (!list.length) return null;
        return (
          <section key={g} className={s.group} aria-labelledby={'tg-' + g}>
            <h3 id={'tg-' + g}>{t(label)}</h3>
            {lead && <p>{t(lead)}</p>}
            <div className={s.grid}>
              {list.map((c) => (
                <button key={c.id} type="button" className={s.card} data-home-card={c.id} aria-label={c.label ? t(c.label) : undefined} disabled={c.disabled}
                  onClick={(e) => { try { const r = c.onClick(e); if (r && typeof (r as any).catch === 'function') (r as any).catch((x: any) => console.warn(x)); } catch (x) { console.warn(x); } }}>
                  <span className={s.ico} aria-hidden="true">{iconName(c.icon) ? <Icon name={iconName(c.icon)!} size={21} /> : (c.icon ?? '•')}</span>
                  <span className={s.tx}>
                    <span className={s.tt}><span>{t(c.title)}</span>{c.badge && <span className={s.badge}>{t(c.badge)}</span>}</span>
                    {c.desc && <span className={s.desc}>{t(typeof c.desc === 'function' ? c.desc() : c.desc)}</span>}
                  </span>
                  <span className={s.chev} aria-hidden="true"><Icon name="chev" size={18} /></span>
                </button>
              ))}
            </div>
          </section>
        );
      })}
    </Page>
  );
}
