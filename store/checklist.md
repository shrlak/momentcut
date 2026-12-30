# Moment Cut 출시 체크리스트 (오너가 직접 할 일)

고친 날: 2026-12-30 · **앱은 App Store에 iPhone·iPad·Mac용으로 내요.** Android 폰은 웹사이트로 써요. · 위에서부터 순서대로 하면 돼요. `[미확인]`은 공식 문서로 확인하지 못한 내용이에요. 금액은 2026-12 기준.

## 0. 먼저 정할 것
- [ ] **어디 거주자로 등록할지** (한국 / 미국). 세금 양식, 한국 준수 정보(사업자등록번호), 수익 신고가 이걸로 갈려요.
- [ ] **개인 계정**으로 갈지 (권장, D-U-N-S 불필요) / 사업자(법인)로 갈지.
- [x] 요금제·가격 (2026-12-26 결정): 베이직 **월 구독** ₩9,900 / $9.99 · 행사 **7일 이용권** ₩12,900 / $12.99 (자동 갱신 없음) · 프로 **월 구독** ₩15,000 / $14.99 · 내 프레임 1개 ₩4,900 / $4.99. 바꿀 때는 `js/config.js`의 `PRICES`, `server/src/billing.js`의 `PRODUCTS`, 스토어 가격을 같이 고쳐요.
- [ ] 유럽 가격 확정: 지금 €9.99 / €12.99 / €14.99 / €4.99는 **임시**예요(같은 세 곳).
- [ ] Bundle ID는 `com.shrlak.momentcut`이에요. 올린 뒤에는 못 바꾸니 바꾸려면 지금 말해 주세요.
- [x] Mac 앱 (2026-12-30 결정): iPhone·iPad와 **함께 내요.** 그래서 Mac 스크린샷이 꼭 필요해요(6번).
- [x] 나라 (2026-12-30 결정): 첫 출시에서 **프랑스를 빼요.** 앱에 넣은 WebRTC의 암호화 때문에 프랑스는 신고 서류가 필요해요. `store/app-store.md` 5절.
- [x] 연령 등급 (2026-12-30 결정): **13+** (Social Media에 Yes). `store/app-store.md` 3절.
- [ ] 심사용 Google 계정 하나 만들기 (2단계 인증 없이, 심사에만 쓰기). 비밀번호는 App Store Connect에만 적고 GitHub에는 적지 않아요.
- [ ] "Moment Cut" 상표 충돌 확인 (특허청 KIPRIS, 미국 USPTO 검색) `[권장, 법률 자문 아님]`.

## 1. 웹 페이지 확인 (10분)
- [ ] 네 주소가 열리고 내용이 맞는지 읽기: https://shrlak.github.io/momentcut/privacy.html · /terms.html · /support.html · /pricing.html
- [ ] 개인정보 처리방침의 시행일(2027-01-01)이 출시일보다 늦지 않은지 보기.

## 2. Apple Developer Program 가입 — **US$99/년 (현지 통화로 청구)**
- [ ] Apple 계정에 이중 인증 켜기, 법적 성인 나이일 것.
- [ ] 개인으로 가입. 이름은 **법적 실명** (App Store 판매자로 표시돼요. 별명 넣으면 승인 지연).
- [ ] 개인 카드 본인 명의로 결제 (아니면 신분증 사본 요청).
- [ ] D-U-N-S: **개인은 필요 없음** (조직만).
- [ ] 결제 후 24시간 안에 확인 메일이 없으면 Enrollment ID로 문의.
Source: https://developer.apple.com/help/account/membership/program-enrollment/ ("annual fee is 99 USD… in local currency where available", "your personal legal name will be listed as the seller", "Your organization must have a D-U-N-S Number")

## 3. App Store Connect 계약·세금·은행 (1시간, 승인 며칠 `[미확인]`)
- [ ] Business › Agreements: **Paid Apps Agreement** 동의 (인앱 결제 필수).
- [ ] 세금 양식: 미국 세법상 미국인이면 W-9, 아니면 W-8BEN (조세조약 혜택 칸) `[개인 상황에 따라 — 세무 상담 권장]`. 한국 사업자등록번호가 있으면 Korean Tax Forms에 입력.
- [ ] 은행 계좌 등록 (해외 송금 받을 수 있는 계좌, SWIFT).
- [ ] **한국 거주 개인이면** Compliance › Korean Law: 이메일 + **사업자등록번호(BRN)** 필요 — 전자상거래법 때문에 Apple이 제품 페이지에 표시해요. Source: https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-korea-compliance-information/ (개인: Email "Yes", BRN "Yes")
  - 사업자등록은 홈택스에서 무료, 업종은 보통 응용 소프트웨어 개발·공급 / 통신판매업 신고 필요 여부는 관할 구청 확인 `[미확인, 세무사 확인 권장]`.
- [ ] **App Store Small Business Program** 가입 → 수수료 30% → **15%** (전년도·올해 수익 100만 달러 이하). Paid Apps Agreement 동의 후 신청. Source: https://developer.apple.com/app-store/small-business-program/
- [ ] Compliance › MRDP(디지털 플랫폼 보고): Moment Cut은 "personal services"가 아니므로 **아니요**. Source: https://developer.apple.com/kr/help/app-store-connect/manage-compliance-information/manage-information-for-model-reporting-rules-for-digital-platforms/
- [ ] **EU DSA 판매자(trader) 여부** 선언: 유료로 팔면 trader일 가능성이 높고, 그러면 주소·연락처가 EU 제품 페이지에 공개돼요. 원치 않으면 처음엔 EU 국가를 배포에서 빼는 방법도 있어요. Source: https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/ ("If you're a trader, the DSA requires that you provide… your address and contact details")

## 4. 앱·상품 만들기 (2–3시간)
- [ ] Certificates, Identifiers & Profiles에서 Bundle ID `com.shrlak.momentcut` 등록 (In-App Purchase 기능 켜기).
- [ ] App Store Connect에 앱 생성 (기본 언어 한국어, SKU `momentcut-001`, 플랫폼 iOS와 macOS).
- [ ] Pricing and Availability에서 나라 목록을 열고 **France의 선택을 풀기** (`store/app-store.md` 5절).
- [ ] 자동 갱신 구독 `basic_monthly`·`pro_monthly` (하나의 구독 그룹 `Moment Cut`, 1개월, 프로가 레벨 1) + 비갱신 구독 `pass_event_7d` + 소모성 `custom_frame` 만들기 → 이름·설명·가격은 `store/app-store.md` 6절. 예전 `pass_basic_7d`·`pass_pro_7d`·`plus_monthly`는 만들지 않아요.
- [ ] 각 상품의 심사용 스크린샷(페이월 화면) 업로드.
- [ ] RevenueCat: 프로젝트 만들고 iOS 앱 연결 (App Store Connect의 In-App Purchase Key 업로드), 엔타이틀먼트 `basic` ← `basic_monthly`, `pro` ← `pro_monthly` (필수), `event` ← `pass_event_7d`(선택), `default` Offering에 상품 4개. **비갱신 행사 7일권은 RevenueCat이 만료를 안 붙여요 → 앱이 구매일+7일로 처리해요** (이미 구현). RevenueCat 요금: 월 매출 일정 금액까지 무료 `[금액 미확인 — revenuecat.com/pricing 확인]`.
- [ ] Users and Access › Sandbox에서 샌드박스 테스터 계정 만들기.

## 5. 빌드·테스트 (Xcode)
- [ ] `apple/MomentCut.xcodeproj`를 Xcode로 열고, 대상 MomentCut › Signing & Capabilities에서 **내 팀**을 골라요. 나머지는 이미 들어 있어요: 권한 문구, 개인정보 목록(`PrivacyInfo.xcprivacy`), 암호화 답, Mac 앱의 샌드박스 권한(`Config/MomentCut-macOS.entitlements`).
- [ ] RevenueCat 공개 키를 `BillingService.revenueCatKey`에 넣기. 없으면 아무것도 살 수 없어요.
- [ ] Product › Archive를 두 번: iPhone·iPad용(Any iOS Device)과 Mac용(Any Mac). 각각 App Store Connect로 올려요.
- [ ] TestFlight로 **실제 기기에서** 확인: 카메라, 저장, 인쇄, QR 전송(와이파이와 LTE), 멀리 있는 친구와 찍기(기기 두 대), 손짓과 "김치" 셔터, 목소리 메시지, 위치로 날씨 넣기, 행사 모드 잠금, 샌드박스 구매와 복원, iPad 가로와 세로.
- [ ] 설정 › 언어에서 아는 언어를 골라 화면을 읽어 보기. 새 언어 14개는 사람이 아니라 컴퓨터가 옮긴 글이라, 그 언어를 쓰는 사람이 한 번 보면 좋아요.
- [ ] Mac에서 확인: 카메라와 마이크 허용, 파일로 저장, 사진 앱에 저장, 인쇄, QR 전송.
- [ ] 멀리 있는 친구와 찍기를 녹화 → `store/review-notes.md`의 `{{DUO_DEMO_VIDEO_URL}}`.

## 6. 스크린샷 (반나절)
- [ ] iPhone 6.9" **1320×2868** 6장, iPhone 6.3" **1206×2622**(필수 표시라 같이), iPad 13" **2064×2752** 6장, Mac **2880×1800** 6장. 알파 채널 없는 PNG/JPEG, 기기당 1–10장.
- [ ] 6.5"(1284×2778)는 6.9"를 올리면 생략 가능.
- [ ] 사진 속 인물은 촬영·게시 동의를 받은 사람만.
Source: https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/

## 7. App Store 제출
- [ ] `store/app-store.md` 내용 입력: 이름·부제·프로모션 텍스트·설명·키워드·URL·카테고리(Photo & Video)·저작권.
- [ ] 연령 등급(3절), 앱 개인정보(4절의 표 그대로: 10가지, 모두 연결됨, 추적 없음), 콘텐츠 권리(1절), 암호화(5절).
- [ ] App Review 정보: **Sign-in required 체크**하고 심사용 계정 적기, 연락처, `store/review-notes.md` 붙여 넣기.
- [ ] 버전 페이지에서 **인앱 상품 4개를 같이 선택**해 제출 `[첫 IAP는 버전과 함께 심사]`.
- [ ] 심사 제출 → 결과는 보통 1–3일 `[Apple 공식 수치 미확인]`. 반려되면 Resolution Center에서 답변.

## 8. 출시 후
- [ ] 수익 신고: 한국 거주자면 해외(Apple) 수익도 종합소득세 신고 대상 `[세무 상담 권장]`.
- [ ] 마켓 신고를 날마다 보기. 신고 5번이면 저절로 숨겨지고, 그다음은 사람이 정해요.
- [ ] Cloudflare 사용량(서버, 중계)과 PeerJS 공개 서버가 잘 되는지 보기.
- [ ] 설날(2027-02-06)과 크리스마스 전에 프로모션 텍스트를 바꾸기. 심사 없이 언제든 바꿀 수 있어요.

## 비용 요약
| 항목 | 금액 | 주기 |
|---|---|---|
| Apple Developer Program | US$99 (현지 통화) | 매년 |
| RevenueCat | 초기 무료 구간 `[요금 미확인]` | 월 |
| Cloudflare (서버, 중계) | 무료 구간 `[한도 확인]` | 월 |
| 사업자등록(한국) | 무료 | 1회 |
| 수수료 | Apple 15%(Small Business) · 웹은 Stripe 수수료 | 판매마다 |

## 웹 결제 (Stripe, 테스트 모드)
- [ ] Stripe 계정(개인, 미국, SSN)에서 **테스트 모드** 비밀 키(`sk_test_…`)를 Worker에 넣기: `npx wrangler secret put STRIPE_SECRET_KEY`.
- [ ] Stripe › Developers › Webhooks(테스트 모드): 엔드포인트 `<워커주소>/hooks/stripe`, 이벤트 `checkout.session.completed`, `checkout.session.async_payment_succeeded`, `checkout.session.expired`, `customer.subscription.created`, `customer.subscription.updated`, `customer.subscription.deleted`, `invoice.paid`, `invoice.payment_failed`, `charge.refunded`, `charge.dispute.created` → 서명 비밀(`whsec_…`)을 `npx wrangler secret put STRIPE_WEBHOOK_SECRET`.
- [ ] `npx wrangler d1 migrations apply moment-cut --remote` (마이그레이션 `0005_web_billing.sql`, 그리고 유로 결제용 `0006_web_orders_eur.sql`) 후 `npx wrangler deploy`.
- [ ] 테스트 카드(4242 4242 4242 4242)로 베이직·프로 월 구독, 행사 이용권 구매 → 설정 › 요금제 › 구독 관리에서 해지까지 확인. 웹은 계정당 구독 하나예요(베이직 → 프로는 해지 후 새로 시작). 상품·가격은 Stripe 대시보드에 만들 필요 없어요(Worker가 price_data로 보냄).
- [ ] 실제 판매(live)는 Spencer가 결정할 때만: wrangler.toml `PAYMENT_MODE = "live"`, live 키·웹훅, 약관·가격 확정 후.

