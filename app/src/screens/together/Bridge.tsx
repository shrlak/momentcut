// The together area's always-mounted layer (its own React root, created by src/areas/together.tsx): the dialogs
// 같이 찍기, 폰으로 셔터, 행사 모드 setup / PIN / countdown / badge and 이어서 하기.
// The in-screen parts are rendered by the screens themselves: CamStage + CamPanel in Camera.tsx, GuestBanner in Start.tsx,
// GuestSend in Editor.tsx; link-opened guest pages (?remote= ?relay= ?album=) by App.tsx through guestScreen().
import { DuoSheet } from './DuoSheet';
import { RemoteHost } from './RemoteHost';
import { EventSetup, PinAsk, EventOver, EventBadge, Recovery } from './EventMode';

export function Bridge(_p: { guest?: () => JSX.Element | null }) {
  return <><DuoSheet /><RemoteHost /><EventSetup /><PinAsk /><EventOver /><EventBadge /><Recovery /></>;
}
