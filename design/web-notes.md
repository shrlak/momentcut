# 디자이너를 위한 메모 (Moment Cut)

이 폴더는 재디자인용 자료예요. 체크리스트는 [`web-screens.md`](web-screens.md), 화면 목록 데이터는 [`screens.json`](screens.json).

## 폴더 구조

```
design/
  web-screens.md               재디자인 체크리스트 (영역별, 화면마다 iPhone · iPad · Desktop 썸네일)
  screens.json            모든 화면: id, area, title_ko, title_en, description, files{iphone,ipad,desktop}, full{…}, interactive
  screens/<area>/<id>/    iphone.jpg · ipad.jpg · desktop.jpg  (+ *-full.jpg: 스크롤되는 페이지 전체)
  thumbs/                 README에 쓰는 작은 썸네일
```

## 찍은 크기

| 이름 | CSS 크기 | 배율 | 파일 크기(px) | 비고 |
|---|---|---|---|---|
| iPhone | 393 × 852 | @3x | 1179 × 2556 | iPhone 16, 터치, 모바일 Safari UA |
| iPad | 820 × 1180 | @2x | 1640 × 2360 | iPad Air 세로, 터치 |
| Desktop | 1440 × 900 | @2x | 2880 × 1800 | 마우스 |

- 화면은 웹 버전 그대로예요 (iOS 앱도 같은 화면을 씀). 한국어 UI가 기본이고, 영어는 홈 한 장만 (`05-home-en`).
- 보통은 보이는 화면(viewport)만, 스크롤되는 페이지는 `*-full.jpg` 로 전체 길이도 찍었어요. 넓은 화면의 설정처럼 안쪽 패널만 스크롤되는 곳은 그 패널을 펼쳐 찍었어요.
- 사진은 가짜 카메라용 데모 그림, 계정은 데모 계정(민지 · test@example.com · 프로 월 구독 · Moments 11개)이에요. 정적 페이지의 운영자 이름 · 연락 이메일은 스크린샷에서 예시 값으로 바꿨어요.
- 키보드 포커스 테두리는 캡처할 때 숨겼어요.
- 일부 화면은 크기마다 없어요: 좁은 화면에만 있는 ⋯ 메뉴, 촬영 옵션 펼침 버튼 등 → README에 "이 크기에는 없음".
- 서버나 다른 기기가 있어야 하는 상태(실제로 연결된 같이 찍기, 진짜 선물/메시지 링크 내용 등)는 대기 · 오류 상태로 찍혔어요. 각 화면 설명에 적어 뒀어요.

## 앱 구조 — 어떤 파일이 어떤 화면을 그리나

순수 HTML/CSS/JS (빌드 없음). `index.html` 이 핵심 화면과 공통 스타일을 갖고, `js/*.js` 모듈이 `window.MC` API로 기능을 붙여요.

| 화면 · 기능 | 파일 |
|---|---|
| 디자인 토큰 `--mc-*`, 공통 버튼/세그먼트/카드 스타일, 홈(에디션 고르기 `#s-edition`), 에디션 시작(`#s-intro`), 프레임 고르기(`#s-frame`), 촬영(`#s-cam`), 사진 고르기(`#s-select`), 꾸미기(`#s-edit`), QR 받기(`#s-receive`), 프레임 · 스티커 그리기(캔버스) | `index.html` |
| 아래 탭 바, 갤러리/함께/설정 화면 틀, 설정 목록 + 페이지, 헤더 버튼, 확인 창 | `js/shell.js` |
| 폰 · 아이패드에서 한 화면에 맞추는 레이아웃 (스크롤 없는 홈/촬영/꾸미기) | `js/compact.js` |
| 프레임 탭 (내 프레임 그리드, 프레임 편집기, 레이어) | `js/frametab.js`, `js/studio.js` (꾸미기의 만들기 · 내 프레임 탭) |
| 프레임 마켓 (목록, 자세히, 사기, 올리기, 판매자) | `js/market.js` |
| 갤러리 (기기 보관함, 사진 보기) | `js/library.js` + `js/shell.js` |
| 우리 앨범 | `js/ouralbum.js` |
| 함께: 같이 찍기 / 릴레이 / 폰 리모컨 / 손님 폰 갤러리 | `js/duo.js` / `js/relay.js` / `js/remote.js` / `js/gallery.js` |
| 행사 모드 · 이어서 하기 · 인쇄 / 행사 맞춤 · 행사 앨범 | `js/event.js` / `js/eventkit.js` |
| 꾸미기 부가 기능: 움직이는 네컷(GIF) · 포즈 가이드 · 낙서 · 배경 바꾸기/보정 · 날짜 도장 · 반려동물 · 3D 틸트 · 옷 색 · 카드 · 플립북(+ 더 만들기 메뉴) | `js/motion.js` · `js/pose.js` · `js/doodle.js` · `js/photofx.js` · `js/stamp.js` · `js/pet.js` · `js/tilt.js` · `js/outfit.js` · `js/cards.js` · `js/flipbook.js` |
| 사진 속 메시지 / 선물 링크 / 타임캡슐 | `js/message.js` / `js/gift.js` / `js/capsule.js` |
| 로그인 시트, 내 계정 시트, 계정 삭제 | `js/auth.js` |
| 설정 > 계정 (프로필 · Moments · 혜택 · 구매 · 판매), 수신 동의 시트 | `js/account.js`, `js/wallet.js` |
| 요금제 시트(페이월), 워터마크, 잠금, EU 청약 철회 상자 | `js/billing.js` |
| 요금제 표 (앱 설정 페이지 + `pricing.html`) | `js/pricing.js` |
| 앱 설치 안내, 업데이트 알림 | `js/pwa.js` |
| 영어 문구 | `js/i18n.js`, `js/i18n-en.js` |
| 정적 페이지 | `about.html`, `photos.html` (+ `site/site.css`), `pricing.html`, `privacy.html`, `terms.html`, `support.html` |

## 토큰이 있는 곳

- `index.html` 맨 위 `<style>` 의 `:root { … }` — 색(`--mc-ink`, `--mc-paper`, `--mc-noir`, `--mc-claret`, `--mc-champagne`, `--mc-gold` …), 면/테두리/글자, 글꼴(`--mc-font-ui` IBM Plex Sans KR, `--mc-font-display` Playfair Display + Song Myung), 글자 크기 `--mc-fs-*`, 모서리 `--mc-r-*`, 그림자 `--mc-shadow-*`, 간격 `--mc-s1…s7`.
- 바로 아래 `body.ed-basic / ed-bday / ed-ny / ed-val / ed-grad` 가 에디션별 포인트 색을 덮어써요.
- 모듈은 예전 이름(`--bg1`, `--gold`, `--panel`, `--line`, `--text`, `--muted`)도 읽어요 — `:root` 끝의 alias 참고.
- 정적 페이지는 `site/site.css` (about/photos) 와 각 html 안의 `<style>` 을 써요.
- 프레임 · 스티커 · 사진 결과물은 CSS가 아니라 캔버스 코드(`index.html` 의 compose, `js/studio.js`)로 그려요.
