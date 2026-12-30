# Moment Cut — App Store Connect 입력값 (KR / EN)

고친 날: 2026-12-30 · iPhone·iPad·Mac용 새 앱(`apple/`)에 맞춰 1–5절과 7절을 다시 썼어요. 6절(인앱 구매)은 결제 작업 때 다시 봐요.

**쓰는 법:** 회색 칸의 글을 그대로 붙여 넣으면 돼요. `[오너 결정]`은 직접 정해야 하는 것, `[제출 화면에서 확인]`은 App Store Connect 화면에서 한 번 더 볼 것이에요. 글자 수는 `python3 store/check.py`로 세요.

- 기본 언어: **한국어**. 영어(U.S.)는 현지화로 추가해요. 앱은 16개 언어로 보여요(한국어, 영어, 일본어, 중국어(간체·번체), 베트남어, 태국어, 인도네시아어, 힌디어, 스페인어, 포르투갈어(브라질), 프랑스어, 독일어, 이탈리아어, 튀르키예어, 러시아어). 처음에는 기기의 언어를 따르고, 설정 › 언어의 메뉴에서 바꿔요. 이용약관, 개인정보 처리방침, 사진에 찍히는 기본 문구는 한국어와 영어로 있어요.
- 요금제: 베이직 월 구독 ₩9,900 / $9.99 · 행사 7일 이용권 ₩12,900 / $12.99 (자동 갱신 없음) · 프로 월 구독 ₩15,000 / $14.99 · 내 프레임 1개 ₩4,900 / $4.99. 유럽 가격은 아직 임시예요.

---

## 1. 앱 정보 (App Information)

이름과 부제는 각각 30자까지예요. (Source: https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/)

### 이름 KR (≤30)
```
Moment Cut - 네컷 포토부스
```
### Name EN (≤30)
```
Moment Cut: 4-Cut Photo Booth
```
### 부제 KR (≤30)
```
멀리 있는 친구와도 함께 찍는 네컷
```
### Subtitle EN (≤30)
```
Photo strips, near or far
```

| 항목 | 값 |
|---|---|
| Primary category | Photo & Video |
| Secondary category (선택) | Entertainment |
| Bundle ID | `com.shrlak.momentcut` (앱에 들어 있는 값이에요. 빌드를 올린 뒤에는 못 바꿔요) |
| SKU | `momentcut-001` |
| 나라 | **프랑스를 뺀** 모든 나라 (2026-12-30 결정, 이유는 5절) |
| 플랫폼 | iOS(iPhone·iPad)와 macOS를 **같은 앱**에 추가하고 **함께 출시해요** (2026-12-30 결정). 한 번 산 것을 두 곳에서 써요 |
| Support URL | https://shrlak.github.io/momentcut/support.html |
| Marketing URL | https://shrlak.github.io/momentcut/ |
| Privacy Policy URL | https://shrlak.github.io/momentcut/privacy.html |
| License Agreement | Apple 표준 EULA. 설명 끝에 이용약관 링크가 있어요 |

- **Content Rights:** "Yes, it contains, shows, or accesses third-party content, and I have the necessary rights." 프레임 마켓에 다른 사람이 만든 프레임이 보이기 때문이에요. 올리는 사람은 직접 만들었거나 쓸 권리가 있는 것만 올릴 수 있고, 받는 사람이 쓰도록 허락해요(이용약관의 프레임 마켓 조항). 날씨는 MET Norway(CC BY 4.0) 자료이고 앱 안에 출처를 적었어요.
- **글꼴과 라이브러리:** 글꼴 8종(Asta Sans, Dancing Script, Gaegu, IBM Plex Sans KR, Jua, Nanum Brush Script, Playfair Display, Song Myung)은 SIL OFL 1.1, Mountains of Christmas는 Apache 2.0, WebRTC는 BSD예요. 라이선스 글은 앱 안 `Resources/Fonts`와 `Resources/Licences`에 들어 있어요.

### 사용 권한 문구
앱의 `ko.lproj`, `en.lproj` 같은 폴더에 16개 언어로 들어 있어요. 앱이 묻는 것: 카메라, 마이크, 음성 인식, 사진 추가, 사진 보관함, 위치(사용 중), 캘린더(추가만), 로컬 네트워크. 모두 그 기능을 처음 쓸 때 물어요.

---

## 2. 버전 정보 (App Version)

한도: 프로모션 텍스트 170자, 설명 4,000자, 키워드 100바이트. iOS와 macOS 버전에 같은 글을 써요. (Source: https://developer.apple.com/help/app-store-connect/reference/platform-version-information/)

### 프로모션 텍스트 KR (≤170)
```
프레임을 고르고, 찍고, 꾸미면 네컷이 완성돼요. 멀리 있는 친구와도 한 배경에 나란히 서서 찍고, 사진과 영상은 QR로 바로 나눠요.
```
### Promotional Text EN (≤170)
```
Pick a frame, shoot and decorate your own photo strip. Stand side by side in one scene with a friend far away, and share photos and video by QR.
```

### 설명 KR (≤4000)
```
Moment Cut은 아이폰, 아이패드, 맥으로 찍는 네컷 포토부스예요.
프레임을 고르고, 여러 장 찍은 뒤, 마음에 드는 사진을 골라 꾸미면 완성이에요.

■ 이렇게 찍어요
1. 4컷, 6컷, 9컷 중에서 고르고 프레임을 골라요
2. 타이머에 맞춰 찍거나 직접 눌러 찍어요. 4컷은 8장, 6컷은 10장, 9컷은 12장을 찍어요
3. 마음에 드는 사진을 골라요
4. 스티커, 글자, 낙서, 날짜와 날씨로 꾸며요
5. 저장하고, 공유하고, 인쇄해요

■ 손을 대지 않고 찰칵
브이나 손바닥을 보여 주거나 "김치"라고 말하면 찍혀요. 포즈 가이드와 포즈 미션, 반려동물 모드도 있어요.

■ 프레임
크리스마스, 설날, 발렌타인, 졸업, 생일, 일반까지 70가지 프레임이 있어요. 입은 옷 색에 맞춘 프레임도 만들어 줘요. 프레임 스튜디오에서 직접 만들고, 프레임 마켓에서 다른 사람이 만든 프레임을 받아요.

■ 멀리 있는 친구와 한 배경에
6자리 코드나 링크로 이어져요. 두 사람의 배경을 하나로 바꾸고, 왼쪽과 오른쪽 자리를 정하고, 같은 순간에 찍어요. 초대받은 친구는 무료예요.

■ 여럿이 함께
· 릴레이 네컷: 한 사람이 한 컷씩, 각자 있는 곳에서 이어 찍어요
· 폰을 리모컨으로: 폰으로 셔터를 눌러요
· 손님 폰으로 찍기: 손님이 QR로 들어와 자기 폰으로 찍어요
· 행사 모드: 4자리 PIN으로 잠그고, 손님이 바뀔 때마다 처음 화면으로 돌아가요

■ 사진 하나로 더
움직이는 네컷, 플립북, 입체 보기, 목소리와 영상 메시지, 긁어서 여는 선물 링크, 타임캡슐을 만들어요. 촬영하는 모습은 짧은 영상으로 남아요. 이 영상에 주변 소리는 담기지 않아요.

■ QR로 바로 받기
화면의 QR을 다른 폰으로 찍으면 사진과 영상이 기기끼리 바로 전송돼요. 받는 사람은 앱이 없어도 돼요.

■ 내 사진은 내 기기에
광고, 분석 도구, 추적이 없어요. 로그인하지 않아도 찍고 꾸미고 저장할 수 있어요. 사진은 기기에 저장되고, 온라인 앨범이나 선물 링크처럼 직접 올린 것만 정해진 기간 동안 서버에 있어요.
온라인 앨범과 프레임 마켓을 쓰려면 Google이나 카카오로 로그인해요. 계정은 앱 안에서 지울 수 있어요.

■ 16개 언어
한국어, English, 日本語, 简体中文, 繁體中文, Tiếng Việt, ไทย, Bahasa Indonesia, हिन्दी, Español, Português, Français, Deutsch, Italiano, Türkçe, Русский

■ 요금제
· 무료: 촬영, 꾸미기, 저장, 공유. 사진에 작은 Moment Cut 표시가 들어가고, 프레임과 스티커의 절반을 쓸 수 있어요.
· 베이직(월 ₩9,900): 표시 없이, 모든 프레임과 스티커
· 행사 7일 이용권(₩12,900): 베이직의 모든 것 + 로고와 이름을 넣은 프레임, 행사 모드, 손님 폰으로 찍기. 구매한 때부터 7일 동안 쓰고, 자동으로 갱신되지 않아요.
· 프로(월 ₩15,000): 모든 기능 + 멀리 있는 친구와 찍기, 릴레이 네컷, 폰을 리모컨으로, 앨범
· 내 프레임(하나에 ₩4,900): 직접 만든 프레임을 저장해 계속 쓰고 고쳐요.

베이직과 프로는 자동 갱신 구독이에요. 구매를 확인하면 Apple 계정으로 청구되고, 현재 기간이 끝나기 24시간 전까지 해지하지 않으면 매달 자동으로 갱신돼요. 기기의 설정 › Apple 계정 › 구독에서 언제든 해지할 수 있고, 해지해도 결제한 기간 끝까지 쓸 수 있어요. 환불은 Apple에 요청해요. 다른 기기에서는 앱의 설정 › 요금제에서 '구매 복원'을 눌러요.

이용약관: https://shrlak.github.io/momentcut/terms.html
개인정보 처리방침: https://shrlak.github.io/momentcut/privacy.html
문의: https://shrlak.github.io/momentcut/support.html
```

### Description EN (≤4000)
```
Moment Cut is a 4-cut photo booth for iPhone, iPad and Mac.
Pick a frame, take a few shots, keep the ones you like, decorate, and your strip is done.

■ How it works
1. Choose 4, 6 or 9 photos and a frame
2. Shoot with a timer or tap the shutter yourself. You take 8 shots for 4 photos, 10 for 6 and 12 for 9
3. Keep your favourites
4. Decorate with stickers, text, drawings, the date and the weather
5. Save, share or print

■ Hands-free
Show a V sign or your palm, or say "cheese", and the shutter goes off. There is also a pose guide, pose missions and a pet mode.

■ Frames
70 frames for Christmas, Lunar New Year, Valentine's Day, graduation, birthdays and every day. Moment Cut can also make one that matches your outfit. Design your own in the frame studio, or get frames other people made in the frame market.

■ One scene with a friend far away
Connect with a 6-digit code or a link. Put both of you in front of one shared background, choose who stands left and right, and shoot at the same moment. The friend you invite joins free.

■ Shoot together
· Relay 4-cut: everyone takes one photo, wherever they are
· Phone as remote: press the shutter from your phone
· Guests' phones: guests scan a QR code and shoot on their own phones
· Event mode: lock the booth with a 4-digit PIN; it starts over for every guest

■ More from one strip
Make a moving 4-cut, a flipbook, a 3D view, a voice or video message, a scratch-to-open gift link or a time capsule. A short video of your session is kept too, without the sound around you.

■ Get it by QR
Scan the code on the screen with another phone, and the photo and video go straight from device to device. The other phone does not need the app.

■ Your photos stay yours
No ads, no analytics, no tracking. You can shoot, decorate and save without signing in. Photos are kept on your device. Only what you choose to upload, such as an online album or a gift link, is on our server, for a set time.
Online albums and the frame market need a Google or Kakao sign-in. You can delete your account in the app.

■ 16 languages
한국어, English, 日本語, 简体中文, 繁體中文, Tiếng Việt, ไทย, Bahasa Indonesia, हिन्दी, Español, Português, Français, Deutsch, Italiano, Türkçe, Русский

■ Plans
· Free: shoot, decorate, save and share. Photos carry a small Moment Cut mark, and half of the frames and stickers are open.
· Basic ($9.99 a month): no mark, every frame and sticker
· Event 7-day pass ($12.99): everything in Basic, plus frames with your logo and name, Event mode and guests' phones. It works for 7 days from purchase and does not renew.
· Pro ($14.99 a month): everything, plus shooting with a friend far away, Relay 4-cut, Phone as remote and albums
· Custom frame ($4.99 each): save a frame you made, and keep using and editing it.

Basic and Pro are auto-renewable subscriptions. Payment is charged to your Apple Account when you confirm the purchase. A subscription renews every month unless you cancel it at least 24 hours before the current period ends. Cancel any time in Settings › Apple Account › Subscriptions; you keep the plan until the end of the period you paid for. Refunds are requested from Apple. On another device, tap Restore purchases in Settings › Plans.

Terms of Service: https://shrlak.github.io/momentcut/terms.html
Privacy Policy: https://shrlak.github.io/momentcut/privacy.html
Support: https://shrlak.github.io/momentcut/support.html
```

### 키워드 KR (≤100 bytes)
한글 한 글자는 3바이트예요. 앱 이름과 부제에 있는 낱말은 이미 검색되니 넣지 않았어요. 다른 회사 상표(인생네컷, 하루필름 등)는 넣지 마세요.
```
사진,프레임,스티커,셀카,커플,생일,졸업,행사,인쇄,꾸미기,크리스마스
```
### Keywords EN (≤100 bytes)
```
selfie,frame,sticker,collage,friends,couple,birthday,party,event,remote,flipbook,print,christmas
```

### 이번 버전의 새로운 기능 (What's New)
첫 버전에는 이 칸이 나오지 않아요.

### 저작권 (Copyright)
```
2027 Spencer Hoyun Kim
```
개인 계정이면 App Store의 판매자 이름은 법적 실명으로 보여요. 약관과 개인정보 처리방침에 적은 이름과 같게 하세요.

---

## 3. 연령 등급 (Age Rating) 답변

Source: https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/

| 항목 | 답 | 이유 |
|---|---|---|
| Parental Controls | No | 보호자용 기능이 없어요. 행사 모드 PIN은 화면 잠금이에요 |
| Age Assurance | No | 나이를 확인하지 않아요 |
| Unrestricted Web Access | No | 앱 안에서 웹을 돌아다닐 수 없어요 |
| User-Generated Content | **Yes** | 프레임 마켓에서 이용자가 만든 프레임을 누구나 봐요. 신고, 판매자 숨기기, 신고 5번이면 자동으로 숨김, 운영자 차단이 있어요 |
| Social Media | **Yes** | 아래 설명 (2026-12-30 결정) |
| Messaging and Chat | **Yes** | 멀리 있는 친구와 찍을 때 서로의 영상이 보이고(소리 없음), 목소리·영상 메시지를 링크로 보내요. 모르는 사람과 이어지지 않아요 |
| Shared Location | No | 날씨 도장에 도시 이름을 찍을 뿐, 다른 사람에게 위치를 실시간으로 알리지 않아요 |
| Advertising | No | 광고가 없어요 |
| Contests, Gambling, Loot Boxes | None / No | 없어요 |
| 나머지 (욕설, 공포, 술·담배, 데이트, 의료, 성적 표현, 폭력, 무기) | None / No | 없어요 |

**결과: 13+.** Social Media에 Yes라고 답해서 이 등급이 돼요. Apple은 "피드나 비슷한 발견 방식으로 이용자가 만든 것을 많은 사람에게 퍼뜨리고, 좋아요나 댓글로 반응하는 기능"이라고 설명해요. 프레임 마켓에는 인기순, 좋아요, 후기가 있어서 이 설명에 닿아요.
Yes라고 답하면 나중에 답을 바꾸라는 요구를 받을 일이 적어요.

한국, 호주, 브라질, 베트남은 등급이 따로 나와요 `[제출 화면에서 확인]`. Kids 카테고리는 고르지 않아요.

---

## 4. 앱 개인정보 보호 (App Privacy) 답변

앱 안의 `apple/MomentCut/Resources/PrivacyInfo.xcprivacy`와 같은 내용이에요. 하나를 바꾸면 둘 다 바꾸세요. (Source: https://developer.apple.com/app-store/app-privacy-details/)

**"Do you or your third-party partners collect data from this app?" → Yes**
**Tracking → 모두 No.** 그래서 추적 허용 팝업(ATT)도 필요 없어요.

| 데이터 유형 | 목적 | 연결(Linked) | 언제 모으나요 |
|---|---|---|---|
| Contact Info › Name | App Functionality | Yes | 로그인할 때, 내 정보에 이름을 적을 때 |
| Contact Info › Email Address | App Functionality, Developer's Advertising or Marketing | Yes | Google 로그인, 내 정보의 연락 이메일. 소식 메일은 따로 동의한 사람에게만 |
| Contact Info › Phone Number | App Functionality, Developer's Advertising or Marketing | Yes | 내 정보에 적은 경우만. 소식 문자는 따로 동의한 사람에게만 |
| Location › Coarse Location | App Functionality, Analytics | Yes | 날씨 도장에서 '내 위치로'를 켤 때 약 1km로 줄인 위치를 보내요(우리 서버에 저장하지 않음). RevenueCat은 구매한 사람의 IP로 나라를 짐작해 구매 기록과 함께 둬요 |
| User Content › Photos or Videos | App Functionality | Yes | 온라인 앨범, 릴레이 네컷, 선물 링크, 영상 메시지, 마켓에 올린 프레임, 프로필 사진 |
| User Content › Audio Data | App Functionality | Yes | 목소리 메시지를 올릴 때 |
| User Content › Other User Content | App Functionality | Yes | 앨범 이름과 문구, 메모, 마켓 후기와 신고 |
| Identifiers › User ID | App Functionality | Yes | 로그인 계정의 ID, 로그인 전에는 무작위 ID |
| Purchases › Purchase History | App Functionality, Analytics | Yes | 구독·이용권·프레임 구매 확인(RevenueCat), Moments 기록 |
| Other Data › Other Data Types | App Functionality | Yes | 내 정보에 적은 생일 |

**모으지 않아요 (No):** Physical Address, Health & Fitness, Financial Info(카드 정보는 Apple만 받아요), Precise Location, Sensitive Info, Contacts, Browsing History, Search History, Device ID, Usage Data, Diagnostics, Surroundings, Body.

답하지 않아도 되는 것과 이유:
- **QR 전송, 멀리 있는 친구와 찍기의 영상:** 기기끼리 암호화해서 주고받고, 중계 서버도 내용을 볼 수 없어요. Apple이 말하는 '수집'이 아니에요.
- **"김치" 셔터:** 말소리는 되도록 기기 안에서 알아듣고, 안 되는 기기에서는 Apple이 처리해요. 우리는 받지 않아요. Apple 자체 서비스가 모으는 것은 답할 필요가 없다고 적혀 있어요.
- **타임캡슐의 캘린더 일정:** 기기의 캘린더에만 써요.

---

## 5. 암호화 (Export Compliance)

앱에는 `ITSAppUsesNonExemptEncryption = NO`가 들어 있어서 올릴 때마다 묻지 않아요. **프랑스에 내지 않는 동안** 이 값이 맞아요.

- 이 앱은 iOS에 들어 있는 HTTPS 말고도 **앱에 넣은 WebRTC**로 영상과 사진을 암호화해요(DTLS·SRTP, 널리 쓰는 표준 방식). Apple은 이런 앱을 "운영체제가 아닌, 업계 표준 암호화"로 나눠요.
- 이 경우 Apple이 요구하는 서류는 **프랑스에서 배포할 때의 프랑스 암호화 신고**뿐이에요. 미국 CCATS는 필요 없어요.
- **첫 출시에서 프랑스를 빼요** (2026-12-30 결정). App Store Connect › Pricing and Availability에서 나라 목록을 열고 France의 선택을 풀어요 `[제출 화면에서 확인]`. iPhone·iPad 앱과 Mac 앱에 함께 적용돼요. 앱의 프랑스어는 캐나다, 벨기에, 스위스에서 써요.
- 나중에 프랑스에 내려면 먼저 신고하고, App Store Connect › App Encryption Documentation에 서류를 올린 뒤, 받은 코드를 앱에 넣어야 해요.
- 미국 상무부(BIS)에 해마다 하는 자가분류 보고 대상일 수 있어요 `[전문가 확인 권장]`.

Source: https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption/ · https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations

---

## 6. 인앱 구매 (In-App Purchases / Subscriptions)

**Source:** Apple, *In-App Purchase information* — Reference Name ≤64, Product ID ≤100 (영문·숫자·하이픈·마침표·밑줄, 저장 후 변경 불가·재사용 불가), Display Name 2–30자, Description ≤45자, Review Notes ≤4000자, App Review Screenshot 필수(심사 전용). https://developer.apple.com/help/app-store-connect/reference/in-app-purchases-and-subscriptions/in-app-purchase-information/

| Product ID | 유형 | Reference Name | 기간 | 가격 (KRW / USD / EUR) |
|---|---|---|---|---|
| `basic_monthly` | **Auto-Renewable Subscription** (구독 그룹 `Moment Cut`, 레벨 2) | Basic Monthly | 1개월, 자동 갱신 | ₩9,900 / $9.99 / €9.99 (EUR 임시) |
| `pro_monthly` | **Auto-Renewable Subscription** (같은 구독 그룹 `Moment Cut`, 레벨 1 = 가장 높음) | Pro Monthly | 1개월, 자동 갱신 | ₩15,000 / $14.99 / €14.99 (EUR 임시) |
| `pass_event_7d` | **Non-Renewing Subscription** | Event Pass 7 days | 7일 | ₩12,900 / $12.99 / €12.99 (EUR 임시) |
| `custom_frame` | **Consumable** | Custom Frame | — | ₩4,900 / $4.99 / €4.99 (EUR 임시) |
| `moments_5` | **Consumable** | 5 Moments | — | $6.99 (웹 Stripe $5.99) |
| `moments_10` | **Consumable** | 10 Moments | — | $12.99 (웹 $11.99) |
| `moments_20` | **Consumable** | 20 Moments | — | $25.99 (웹 $22.99) |
| `moments_50` | **Consumable** | 50 Moments | — | $64.99 (웹 $56.99) |

- **Moments 묶음 4개는 첫 출시에 만들지 않아요.** 앱에서 Moments 충전이 숨겨져 있어서(`AppConfig.topUpVisible = false`) 심사하는 사람이 찾을 수 없어요.
- Moments 묶음(Spencer 2026-12-27 확정): 1 Moment = $1 가치, 앱 가격은 애플 수수료 15%(소규모 개발자 프로그램) 뒤에도 약 10%가 남게 잡았어요. 30%면 더 올려야 해요. 원화·유로는 App Store 가격표에서 가장 가까운 값을 고르세요. 웹 충전은 아직 숨겨져 있어요.

- 베이직과 프로를 **같은 구독 그룹**에 넣으면 Apple이 업그레이드(베이직 → 프로, 바로 바뀜)·다운그레이드(다음 갱신부터)를 처리하고, 한 사람이 두 구독을 동시에 결제하지 않아요. 프로를 레벨 1(가장 높은 등급)로 두세요 `[App Store Connect 구독 그룹 문서로 확인]`.
- 예전 계획의 `pass_basic_7d`, `pass_pro_7d`, `plus_monthly`, `event_pass_7d`, `pro_yearly`는 **만들지 않아요**. 앱은 혹시 있는 옛 (테스트) 구매를 읽기만 해요(`pass_basic_7d` → 베이직, `pass_pro_7d` → 프로, `plus_monthly` → 이전 플러스, `event_pass_7d` → 행사).
- 가격은 App Store Connect의 가격 등급에서 대한민국 ₩9,900 / ₩15,000 / ₩12,900 / ₩4,900, 미국 $9.99 / $14.99 / $12.99 / $4.99에 맞는 등급을 고르고, 유로 국가는 €9.99 / €14.99 / €12.99 / €4.99(임시)로 맞추거나 자동 환산을 써요. 정확한 등급 번호는 콘솔에서 확인하세요 `[미확인]`.
- `custom_frame`은 소모성이라 여러 번 살 수 있어요. 한 번 살 때마다 프레임 1개를 저장할 수 있어요(앱이 RevenueCat의 `nonSubscriptionTransactions`에서 개수를 세요). 소모성 구매는 '구매 복원'으로 돌아오지 않을 수 있어서, 계정 로그인(Firebase uid로 RevenueCat logIn)이 켜지기 전에는 기기를 바꾸면 개수가 사라질 수 있어요 `[RevenueCat 문서로 확인 권장]`.
- RevenueCat 엔타이틀먼트: **`basic` ← `basic_monthly`**, **`pro` ← `pro_monthly`** (자동 갱신 구독이라 만료일이 있어 앱이 그대로 믿어요), `event` ← `pass_event_7d`(선택, 앱은 구매 시각 + 7일로 계산). `default` 오퍼링에 패키지 4개(앱은 상품 ID로 찾아요).
- 자동 갱신 구독 필수 사항 `[가이드라인 3.1.2 확인]`: 구매 화면에 이름·기간·가격·자동 갱신 안내(페이월과 설정 › 요금제 문구에 있음), 앱 안과 App Store 설명(또는 EULA 칸)에 **이용약관(EULA)·개인정보처리방침 링크**. 아래 앱 설명 끝에 두 링크가 있는지 확인하세요. Source: https://developer.apple.com/app-store/review/guidelines/#3.1.2

> ⚠️ billing 참고: RevenueCat은 Apple 비갱신 구독에 만료일을 붙이지 않아요. 앱(js/billing.js)은 만료일이 없는 엔타이틀먼트를 믿지 않고 `nonSubscriptionTransactions`의 구매 시각 + 7일로 직접 끝내요. 그래서 RevenueCat에서 행사 이용권을 엔타이틀먼트에 붙여도 평생권이 되지 않아요. Source: https://community.revenuecat.com/general-questions-7/is-there-an-officially-supported-way-to-configure-ios-non-renewing-subscriptions-in-revenuecat-7808

### basic_monthly — 표시 이름 KR / EN (≤30)
```
베이직 (월 구독)
```
```
Basic (Monthly)
```
### basic_monthly — 설명 KR / EN (≤45)
```
워터마크 없이 모든 프레임·스티커
```
```
No watermark, all frames & stickers.
```
### pro_monthly — 표시 이름 KR / EN (≤30)
```
프로 (월 구독)
```
```
Pro (Monthly)
```
### pro_monthly — 설명 KR / EN (≤45)
```
모든 기능, 친구와 같이 찍기·앨범 포함
```
```
Everything, incl. Duo shoot & albums.
```
### pass_event_7d — 표시 이름 KR / EN (≤30)
```
행사 7일 이용권
```
```
Event Pass (7 days)
```
### pass_event_7d — 설명 KR / EN (≤45)
```
로고 프레임·행사 모드·손님 갤러리, 7일
```
```
Logo frame, event mode, guest gallery. 7 days
```
### custom_frame — 표시 이름 KR / EN (≤30)
```
내 프레임 1개
```
```
Custom Frame
```
### custom_frame — 설명 KR / EN (≤45)
```
직접 만든 프레임 하나를 저장해요
```
```
Save one frame you made yourself.
```
### 구독 그룹 표시 이름 KR / EN
```
Moment Cut
```
```
Moment Cut
```

### 6-2. 웹 결제(Stripe)와 앱 안 결제 — 스토어별 메모 (2026-12-26)

웹사이트(shrlak.github.io/momentcut)는 로그인한 계정으로 **Stripe Checkout**에서 베이직·프로 월 구독, 행사 7일 이용권, 내 프레임을 팔아요(server/src/billing.js, 지금은 테스트 모드). 웹 가격은 방문자가 있는 곳에 따라 한 통화로만 보여요(한국 KRW, 유럽 EUR, 그 밖 USD). 앱 안에서는 지금처럼 **Apple 인앱 결제(RevenueCat)** 만 써요. 앱에서 웹 결제로 보내는 링크·버튼은 **아직 넣지 않았어요**. 넣기 전에 아래를 다시 확인하세요. 법률 판단이 아니라 공개된 정보를 정리한 메모예요 `[법률 검토 권장]`.

- **미국 스토어프런트**: Epic v. Apple 법원 명령(2025-04-30)에 따라 Apple이 미국 앱에서 외부 결제 링크·버튼을 허용하고, 그 구매에는 수수료를 받지 않게 됐어요(가이드라인 3.1.1(a)·3.1.3 미국 예외). 항소 결과에 따라 **바뀔 수 있어요** `[현재 상태 확인 필요]`. Source: https://developer.apple.com/app-store/review/guidelines/#3.1.1(a) (미국 예외 문단) `[제출 직전에 다시 읽기]`
- **한국 스토어프런트**: 미국 예외는 한국에 적용되지 않아요. 디지털 상품은 **인앱 결제**를 쓰거나, Apple의 **한국 외부 결제 프로그램**(StoreKit External Purchase Entitlement (South Korea), 별도 신청·수수료 있음)에 들어가야 해요 `[수수료·조건 확인 필요]`. Source: https://developer.apple.com/support/storekit-external-entitlement-kr/
- 계정에 묶인 구매는 서버(/v1/entitlements)가 웹·앱 구매를 함께 읽어서, 웹에서 결제한 구독도 같은 계정으로 로그인한 앱에서 보이게 할 수 있어요. 다만 앱이 지금은 RevenueCat 정보만 읽으니, 앱에 반영하려면 billing.js에서 네이티브일 때도 /v1/entitlements를 합치는 작업이 필요해요(심사에서 "앱 밖에서 산 디지털 상품 사용"은 3.1.3(b) 멀티플랫폼 규정에 맞춰야 해요) `[확인 필요]`.


**각 IAP의 App Review Screenshot:** 페이월 화면(상품·가격·기간·약관/개인정보 링크·구매 복원 버튼이 보이게)을 iPhone 6.9" 크기로 1장씩. **Review Notes:** review-notes.md의 "Purchases" 문단을 붙여 넣기.
첫 IAP는 앱 버전과 **함께** 심사에 제출해야 해요 (버전 페이지의 "In-App Purchases and Subscriptions" 섹션에서 선택) `[일반 지식, 제출 화면에서 확인]`.

페이월 필수 표기 (Guideline 3.1.2(c): "clearly describe what the user will get for the price"): 상품명, 기간, 가격, 자동 갱신 안내, 이용약관·개인정보 처리방침 링크, 구매 복원. Source: https://developer.apple.com/app-store/review/guidelines/

---

## 7. 스크린샷

크기마다 1–10장, PNG나 JPEG, 투명한 부분 없이. (Source: https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)

| 기기 | 크기 | 필요한가요 |
|---|---|---|
| iPhone 6.9" (Pro Max, Air, Plus) | **1320 × 2868** (또는 1290 × 2796, 1260 × 2736) | 대표 크기 |
| iPhone 6.3" (Dynamic Island, 보통 크기) | **1206 × 2622** (또는 1179 × 2556) | 필수로 적혀 있어요 |
| iPad 13" | **2064 × 2752** (또는 2048 × 2732) | 필수 |
| Mac | **2880 × 1800** (또는 2560 × 1600, 1440 × 900, 1280 × 800) | 필수 (Mac도 함께 출시) |
| iPhone Duo | 바깥 1398 × 2034, 안쪽 2007 × 2853 | 2027년 4월부터, iOS 27.1 SDK 이상으로 만든 앱에 필수 |

### 6장 구성 (모든 기기에서 같은 순서)

캡션은 20자까지로 짧게 써요. 사진 속 인물은 촬영과 게시에 동의한 사람만 써요.

1. 촬영 첫 화면 — 프레임 고르기
   ```
   프레임 먼저, 그다음 찰칵
   ```
2. 카메라 — 카운트다운
   ```
   타이머도, 손짓도, 김치도
   ```
3. 꾸미기 — 스티커와 글자가 들어간 네컷
   ```
   스티커와 글자로 꾸며요
   ```
4. 멀리 있는 친구와 찍기 — 한 배경에 선 두 사람, 작게 "프로" 표시
   ```
   멀리 있어도 한 배경에
   ```
5. 더 만들기 — 움직이는 네컷, 플립북, 선물
   ```
   사진 하나로 더 많이
   ```
6. QR로 보내기
   ```
   QR로 친구 폰에 바로
   ```

영어 캡션: 1 "Pick a frame, then smile" · 2 "Timer, hand sign or voice" · 3 "Add stickers and text" · 4 "Far apart, one scene" · 5 "More from one strip" · 6 "Send to any phone by QR"

유료 기능이 나오는 스크린샷에는 요금제 이름을 함께 적어요.
