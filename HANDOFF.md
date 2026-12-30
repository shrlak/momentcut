# Moment Cut — 인수인계 (Claude Duet → Claude Code, 2026-12-29)

## 지금 상태
- **라이브 사이트** (https://shrlak.github.io/momentcut/): 저장소 루트의 바닐라 JS 앱(`index.html`, `js/`, `lib/`, `frames/`, `sw.js`)이 그대로 서비스 중이에요. React 버전은 아직 배포하지 않았어요.
- **서버** (`server/`, Cloudflare Worker `moment-cut-api`): 생일 Moments·정보 잠금까지 배포됨. `cd server && npm install && npm test`로 전부 통과.
- **React 버전** (`app/`): 134개 화면 중 133개 동작, 사진 결과는 라이브와 픽셀 단위로 같아요. 화면별 상태는 `app/PARITY.md`, 실행법과 폴더 구조는 `app/README.md`.
  - 테스트: 통합 46/46, 134개 화면 걷기 0개 누락, 13개 화면 크기(한·영) 확인, 라이브 서비스워커 → React 교체 23/23, iOS 연결(스텁) 10/10.
  - 테스트 스크립트는 `app/tools/test/` 아래에 있지만, 일부는 이 세션의 /tmp 도구(크로미움, 글꼴)를 전제로 해요.
- **디자인 넘기기**: `design/README.md`(134개 화면 × 아이폰·아이패드·데스크톱 스크린샷 체크리스트), 이슈 #1–#12, 마일스톤 4개(임시 일정).
- **디자인 토큰**: `design/tokens/tokens.json`(Tokens Studio 형식) → `node app/tools/tokens-to-css.mjs` → `app/src/styles/tokens.css`. 설명은 `design/tokens/README.md`.
- **SwiftUI 앱** (`apple/`): 아이폰·아이패드·Mac 앱. 새 디자인으로 만들고 있어요. 구조는 `apple/README.md`, 지금 웹의 기능 878개가 앱의 어디에 있는지는 `apple/FUNCTIONS.md`.
- **Figma 파일**: `design/figma/`에 9개(새 디자인 112개 화면). 여는 법은 `design/README.md`. 새 앱의 색·글자·간격은 `design/tokens.json`, `design/tokens/tokens.json`은 React 버전용이에요.

## 남은 일
1. **React를 라이브로**
   - GitHub → Settings → Pages → Source를 **GitHub Actions**로 바꾸기.
   - `app/tools/pages.workflow.yml`을 `.github/workflows/pages.yml`로 옮겨 push.
   - 저장소 `.gitignore`에 `_site/` 추가.
   - 배포 뒤 실제 주소에서 확인 (GitHub Pages 캐시로 최대 10분 늦을 수 있음).
2. **iOS 앱 (Capacitor)**: `mobile/scripts/copy-web.mjs`를 `app/tools/copy-web.proposed.mjs`로 바꾸고 `npx cap sync ios` 후 Xcode에서 빌드. SwiftUI로 새로 만들면 건너뛰어도 돼요.
3. **Figma**: `design/figma/`의 파일을 Figma로 가져와 고치고, 고친 파일을 다시 올리기 (`design/README.md`).
4. **깃허브 프로젝트**: Mac에서 `bash design/setup-project.sh` 한 번. React(또는 SwiftUI)로 바꾼 뒤 각 이슈의 파일 위치 고치기.
5. **SwiftUI 전환**: 서버 API(`server/src/*.js`의 `/v1/*` 라우트)와 데이터 형식은 그대로 쓰면 돼요. 화면 목록과 동작 기준은 `design/screens.json`과 `app/PARITY.md`.

## Spencer가 직접 할 일
- Stripe 실제 결제 켜기 (`server/stripe-setup-mac.sh`).
- Apple Developer 가입 ($99/년): Apple 로그인, App Store Connect 상품, RevenueCat 키, 소규모 사업자 프로그램.
- Google Cloud에서 Firebase 웹 키를 Identity Toolkit API·Token Service API로만 제한하고, 깃허브 비밀값 경고를 Won't fix로 닫기.

## 자주 쓰는 명령
```
git clone https://github.com/shrlak/momentcut.git && cd momentcut
cd app && npm ci && npm run dev          # React 개발 서버
npm run build:root                       # /momentcut/ 용 빌드
node tools/assemble-site.mjs             # 배포용 _site 만들기
cd ../server && npm install && npm test  # 서버 테스트
npx wrangler deploy                      # 서버 배포 (server/ 안에서)
```
