# Moment Cut 디자인

아이폰 · 아이패드 · 맥 앱의 모든 화면이에요. **디자인은 Figma에서, 기능은 코드에서** 고쳐요. 서로의 파일을 건드리지 않아요.

## Figma에서 열기

| 파일 | 내용 |
|---|---|
| [00-flow.fig](figma/00-flow.fig) | 사용자 흐름도와 디자인 담당의 유스케이스. 화면은 그림이에요 |
| [01-shoot.fig](figma/01-shoot.fig) | 촬영: 홈, 전체 프레임, 카메라, 고르기 |
| [02-edit.fig](figma/02-edit.fig) | 꾸미기 다섯 도구, 완성 |
| [03-more.fig](figma/03-more.fig) | 움직이는 네컷, 플립북, 카드, 메시지, 선물 링크, 타임캡슐 |
| [04-frames.fig](figma/04-frames.fig) | 내 프레임, 스튜디오, 마켓 |
| [05-gallery.fig](figma/05-gallery.fig) | 사진, 앨범, 선물 |
| [06-together.fig](figma/06-together.fig) | 멀리 있는 친구와 찍기, 릴레이, 리모컨, 행사 |
| [07-received.fig](figma/07-received.fig) | 링크나 QR로 여는 화면 |
| [08-settings.fig](figma/08-settings.fig) | 설정 |
| [09-account.fig](figma/09-account.fig) | 로그인, 계정, 요금제 |

1. 위의 파일 이름을 누르고, 열린 화면 오른쪽의 **Download raw file**(아래 화살표)로 받아요.
2. Figma의 **파일 목록 화면**(캔버스가 아니라)에서 **Import**를 누르고 받은 파일을 골라요. 파일 목록 위로 끌어다 놓아도 돼요.
3. 01부터 09까지는 파일마다 페이지가 셋이에요: iPhone, iPad, Mac. 프레임 이름이 화면 이름이에요.

글자, 색, 간격, 그림을 모두 고칠 수 있어요. 글꼴은 Asta Sans와 Playfair Display이고 둘 다 Figma에 들어 있어요. 색과 크기는 **Variables**(변수)로 묶여 있어서 `accent` 하나를 바꾸면 그 파일의 모든 화면이 함께 바뀌어요.

## 화면의 순서

빨간 글자를 누르면 다음 화면으로 넘어가요.

<details><summary>사용자 흐름도 7개 보기</summary>

**혼자 찍기**

<img src="flow/1-shoot.webp" width="860" alt="혼자 찍기">

**보내기와 더 만들기**

<img src="flow/2-send.webp" width="860" alt="보내기와 더 만들기">

**멀리 있는 친구와 찍기**

<img src="flow/3-duo.webp" width="860" alt="멀리 있는 친구와 찍기">

**내 프레임과 마켓**

<img src="flow/4-frames.webp" width="860" alt="내 프레임과 마켓">

**갤러리**

<img src="flow/5-gallery.webp" width="860" alt="갤러리">

**행사**

<img src="flow/6-event.webp" width="860" alt="행사">

**로그인과 요금제**

<img src="flow/7-account.webp" width="860" alt="로그인과 요금제">

</details>

## 고친 디자인 돌려주기

<img src="flow/use-case.webp" width="640" alt="디자인 담당과 기능 담당이 하는 일">

처음 한 번은 저장소 주인이 **Settings › Collaborators**에서 초대해야 해요. 초대받지 않으면 파일을 올릴 수 없어요.

1. Figma에서 **File › Save local copy…**로 `.fig` 파일을 저장해요. 이름은 받을 때와 같게 해 주세요 (예: `04-frames.fig`).
2. GitHub의 [`design/figma`](figma) 폴더에서 **Add file › Upload files**로 올려요.
3. **Create a new branch … and start a pull request**를 고르고, 무엇을 바꿨는지 한두 줄 적어요. Figma 링크가 있으면 같이 붙여 주세요.
4. 앱에 옮기는 일은 코드 쪽에서 해요. Figma에서 고친 것이 앱에 저절로 들어가지는 않아요.

화면을 새로 만들거나 없애도 돼요. 버튼이 하는 일이 달라지면 그것만 꼭 적어 주세요.

## 지켜 주면 좋은 것

- 네컷 사진은 홈, 꾸미기, 완성에서 **같은 자리, 같은 크기**예요. 단계가 넘어가도 사진은 움직이지 않고 둘레만 바뀌어요.
- 강조색은 화면마다 하나의 주된 버튼과 고른 것에만 써요.
- 상자와 선 대신 여백으로 나눠요. 한 화면에 제목은 하나예요.
- 누르는 곳은 44 × 44보다 작지 않게, 글자는 11보다 작지 않게 해요 (맥은 28 × 28).
- 고를 것이 2~4개면 나란히, 더 많으면 메뉴로 보여 줘요.
- 다섯 메뉴의 순서는 촬영 · 프레임 · 갤러리 · 함께 · 설정이에요. 홈에는 일반과 생일만 있어요.
- 가격, 사람 수, 후기는 지어내지 않아요. 사진과 이름은 보기용 그림이에요.

## 폴더

| 자리 | 누가 | 내용 |
|---|---|---|
| `figma/` | 디자인 | Figma 파일 |
| `tokens.json` | 디자인 → 코드 | 색, 글자, 간격, 움직임. 여기서 앱의 `Tokens.swift`가 만들어져요 |
| `app/` | 저절로 | 화면 그림 (iPhone, iPad, Mac) |
| `flow/` | 저절로 | 사용자 흐름도와 유스케이스 그림 |
| `source/` | 저절로 | 그림과 Figma 파일을 만드는 곳. [`source/README.md`](source/README.md) |
| `settings-plan.md` | 함께 | 설정에 무엇이 있고 왜 거기에 있는지 |
| `web-screens.md`, `web-notes.md`, `screens/`, `thumbs/` | 참고 | 지금 웹사이트의 화면 |

앱의 화면 코드는 [`apple/MomentCut`](../apple/README.md)의 `Design`과 `Screens`에, 기능 코드는 `apple/MomentKit`에 따로 있어요.

## 모든 화면

<!-- screens -->
### 촬영 (10)

[`figma/01-shoot.fig`](figma/01-shoot.fig)

| 화면 | iPhone | iPad | Mac |
|---|:---:|:---:|:---:|
| **홈**<br>`home` | <a href="app/01-shoot/home/iphone.webp"><img src="app/01-shoot/home/iphone.webp" width="120" alt="홈 iPhone"></a> | <a href="app/01-shoot/home/ipad.webp"><img src="app/01-shoot/home/ipad.webp" width="240" alt="홈 iPad"></a> | <a href="app/01-shoot/home/mac.webp"><img src="app/01-shoot/home/mac.webp" width="250" alt="홈 Mac"></a> |
| **홈: 생일**<br>`home-birthday` | <a href="app/01-shoot/home-birthday/iphone.webp"><img src="app/01-shoot/home-birthday/iphone.webp" width="120" alt="홈: 생일 iPhone"></a> | <a href="app/01-shoot/home-birthday/ipad.webp"><img src="app/01-shoot/home-birthday/ipad.webp" width="240" alt="홈: 생일 iPad"></a> | <a href="app/01-shoot/home-birthday/mac.webp"><img src="app/01-shoot/home-birthday/mac.webp" width="250" alt="홈: 생일 Mac"></a> |
| **홈: 어두운 화면**<br>`home-dark` | <a href="app/01-shoot/home-dark/iphone.webp"><img src="app/01-shoot/home-dark/iphone.webp" width="120" alt="홈: 어두운 화면 iPhone"></a> | <a href="app/01-shoot/home-dark/ipad.webp"><img src="app/01-shoot/home-dark/ipad.webp" width="240" alt="홈: 어두운 화면 iPad"></a> | <a href="app/01-shoot/home-dark/mac.webp"><img src="app/01-shoot/home-dark/mac.webp" width="250" alt="홈: 어두운 화면 Mac"></a> |
| **전체 프레임**<br>`frames-all` | <a href="app/01-shoot/frames-all/iphone.webp"><img src="app/01-shoot/frames-all/iphone.webp" width="120" alt="전체 프레임 iPhone"></a> | <a href="app/01-shoot/frames-all/ipad.webp"><img src="app/01-shoot/frames-all/ipad.webp" width="240" alt="전체 프레임 iPad"></a> | <a href="app/01-shoot/frames-all/mac.webp"><img src="app/01-shoot/frames-all/mac.webp" width="250" alt="전체 프레임 Mac"></a> |
| **찍던 사진 이어 하기**<br>`resume` | <a href="app/01-shoot/resume/iphone.webp"><img src="app/01-shoot/resume/iphone.webp" width="120" alt="찍던 사진 이어 하기 iPhone"></a> | <a href="app/01-shoot/resume/ipad.webp"><img src="app/01-shoot/resume/ipad.webp" width="240" alt="찍던 사진 이어 하기 iPad"></a> | <a href="app/01-shoot/resume/mac.webp"><img src="app/01-shoot/resume/mac.webp" width="250" alt="찍던 사진 이어 하기 Mac"></a> |
| **카메라: 시작 전**<br>`camera-ready` | <a href="app/01-shoot/camera-ready/iphone.webp"><img src="app/01-shoot/camera-ready/iphone.webp" width="120" alt="카메라: 시작 전 iPhone"></a> | <a href="app/01-shoot/camera-ready/ipad.webp"><img src="app/01-shoot/camera-ready/ipad.webp" width="240" alt="카메라: 시작 전 iPad"></a> | <a href="app/01-shoot/camera-ready/mac.webp"><img src="app/01-shoot/camera-ready/mac.webp" width="250" alt="카메라: 시작 전 Mac"></a> |
| **카메라: 찍는 중**<br>`camera` | <a href="app/01-shoot/camera/iphone.webp"><img src="app/01-shoot/camera/iphone.webp" width="120" alt="카메라: 찍는 중 iPhone"></a> | <a href="app/01-shoot/camera/ipad.webp"><img src="app/01-shoot/camera/ipad.webp" width="240" alt="카메라: 찍는 중 iPad"></a> | <a href="app/01-shoot/camera/mac.webp"><img src="app/01-shoot/camera/mac.webp" width="250" alt="카메라: 찍는 중 Mac"></a> |
| **촬영 옵션**<br>`camera-options` | <a href="app/01-shoot/camera-options/iphone.webp"><img src="app/01-shoot/camera-options/iphone.webp" width="120" alt="촬영 옵션 iPhone"></a> | <a href="app/01-shoot/camera-options/ipad.webp"><img src="app/01-shoot/camera-options/ipad.webp" width="240" alt="촬영 옵션 iPad"></a> | <a href="app/01-shoot/camera-options/mac.webp"><img src="app/01-shoot/camera-options/mac.webp" width="250" alt="촬영 옵션 Mac"></a> |
| **카메라를 쓸 수 없을 때**<br>`camera-off` | <a href="app/01-shoot/camera-off/iphone.webp"><img src="app/01-shoot/camera-off/iphone.webp" width="120" alt="카메라를 쓸 수 없을 때 iPhone"></a> | <a href="app/01-shoot/camera-off/ipad.webp"><img src="app/01-shoot/camera-off/ipad.webp" width="240" alt="카메라를 쓸 수 없을 때 iPad"></a> | <a href="app/01-shoot/camera-off/mac.webp"><img src="app/01-shoot/camera-off/mac.webp" width="250" alt="카메라를 쓸 수 없을 때 Mac"></a> |
| **고르기**<br>`pick` | <a href="app/01-shoot/pick/iphone.webp"><img src="app/01-shoot/pick/iphone.webp" width="120" alt="고르기 iPhone"></a> | <a href="app/01-shoot/pick/ipad.webp"><img src="app/01-shoot/pick/ipad.webp" width="240" alt="고르기 iPad"></a> | <a href="app/01-shoot/pick/mac.webp"><img src="app/01-shoot/pick/mac.webp" width="250" alt="고르기 Mac"></a> |

### 꾸미기와 완성 (15)

[`figma/02-edit.fig`](figma/02-edit.fig)

| 화면 | iPhone | iPad | Mac |
|---|:---:|:---:|:---:|
| **꾸미기: 프레임**<br>`edit-frame` | <a href="app/02-edit/edit-frame/iphone.webp"><img src="app/02-edit/edit-frame/iphone.webp" width="120" alt="꾸미기: 프레임 iPhone"></a> | <a href="app/02-edit/edit-frame/ipad.webp"><img src="app/02-edit/edit-frame/ipad.webp" width="240" alt="꾸미기: 프레임 iPad"></a> | <a href="app/02-edit/edit-frame/mac.webp"><img src="app/02-edit/edit-frame/mac.webp" width="250" alt="꾸미기: 프레임 Mac"></a> |
| **꾸미기: 배경**<br>`edit-background` | <a href="app/02-edit/edit-background/iphone.webp"><img src="app/02-edit/edit-background/iphone.webp" width="120" alt="꾸미기: 배경 iPhone"></a> | <a href="app/02-edit/edit-background/ipad.webp"><img src="app/02-edit/edit-background/ipad.webp" width="240" alt="꾸미기: 배경 iPad"></a> | <a href="app/02-edit/edit-background/mac.webp"><img src="app/02-edit/edit-background/mac.webp" width="250" alt="꾸미기: 배경 Mac"></a> |
| **꾸미기: 장식**<br>`edit-deco` | <a href="app/02-edit/edit-deco/iphone.webp"><img src="app/02-edit/edit-deco/iphone.webp" width="120" alt="꾸미기: 장식 iPhone"></a> | <a href="app/02-edit/edit-deco/ipad.webp"><img src="app/02-edit/edit-deco/ipad.webp" width="240" alt="꾸미기: 장식 iPad"></a> | <a href="app/02-edit/edit-deco/mac.webp"><img src="app/02-edit/edit-deco/mac.webp" width="250" alt="꾸미기: 장식 Mac"></a> |
| **꾸미기: 내 프레임**<br>`edit-mine` | <a href="app/02-edit/edit-mine/iphone.webp"><img src="app/02-edit/edit-mine/iphone.webp" width="120" alt="꾸미기: 내 프레임 iPhone"></a> | <a href="app/02-edit/edit-mine/ipad.webp"><img src="app/02-edit/edit-mine/ipad.webp" width="240" alt="꾸미기: 내 프레임 iPad"></a> | <a href="app/02-edit/edit-mine/mac.webp"><img src="app/02-edit/edit-mine/mac.webp" width="250" alt="꾸미기: 내 프레임 Mac"></a> |
| **꾸미기: 사진 필터**<br>`edit-photo` | <a href="app/02-edit/edit-photo/iphone.webp"><img src="app/02-edit/edit-photo/iphone.webp" width="120" alt="꾸미기: 사진 필터 iPhone"></a> | <a href="app/02-edit/edit-photo/ipad.webp"><img src="app/02-edit/edit-photo/ipad.webp" width="240" alt="꾸미기: 사진 필터 iPad"></a> | <a href="app/02-edit/edit-photo/mac.webp"><img src="app/02-edit/edit-photo/mac.webp" width="250" alt="꾸미기: 사진 필터 Mac"></a> |
| **꾸미기: 사진 보정**<br>`edit-photo-light` | <a href="app/02-edit/edit-photo-light/iphone.webp"><img src="app/02-edit/edit-photo-light/iphone.webp" width="120" alt="꾸미기: 사진 보정 iPhone"></a> | <a href="app/02-edit/edit-photo-light/ipad.webp"><img src="app/02-edit/edit-photo-light/ipad.webp" width="240" alt="꾸미기: 사진 보정 iPad"></a> | <a href="app/02-edit/edit-photo-light/mac.webp"><img src="app/02-edit/edit-photo-light/mac.webp" width="250" alt="꾸미기: 사진 보정 Mac"></a> |
| **꾸미기: 사진 배경**<br>`edit-photo-back` | <a href="app/02-edit/edit-photo-back/iphone.webp"><img src="app/02-edit/edit-photo-back/iphone.webp" width="120" alt="꾸미기: 사진 배경 iPhone"></a> | <a href="app/02-edit/edit-photo-back/ipad.webp"><img src="app/02-edit/edit-photo-back/ipad.webp" width="240" alt="꾸미기: 사진 배경 iPad"></a> | <a href="app/02-edit/edit-photo-back/mac.webp"><img src="app/02-edit/edit-photo-back/mac.webp" width="250" alt="꾸미기: 사진 배경 Mac"></a> |
| **꾸미기: 글자**<br>`edit-text` | <a href="app/02-edit/edit-text/iphone.webp"><img src="app/02-edit/edit-text/iphone.webp" width="120" alt="꾸미기: 글자 iPhone"></a> | <a href="app/02-edit/edit-text/ipad.webp"><img src="app/02-edit/edit-text/ipad.webp" width="240" alt="꾸미기: 글자 iPad"></a> | <a href="app/02-edit/edit-text/mac.webp"><img src="app/02-edit/edit-text/mac.webp" width="250" alt="꾸미기: 글자 Mac"></a> |
| **꾸미기: 스티커**<br>`edit-sticker` | <a href="app/02-edit/edit-sticker/iphone.webp"><img src="app/02-edit/edit-sticker/iphone.webp" width="120" alt="꾸미기: 스티커 iPhone"></a> | <a href="app/02-edit/edit-sticker/ipad.webp"><img src="app/02-edit/edit-sticker/ipad.webp" width="240" alt="꾸미기: 스티커 iPad"></a> | <a href="app/02-edit/edit-sticker/mac.webp"><img src="app/02-edit/edit-sticker/mac.webp" width="250" alt="꾸미기: 스티커 Mac"></a> |
| **꾸미기: 낙서**<br>`edit-doodle` | <a href="app/02-edit/edit-doodle/iphone.webp"><img src="app/02-edit/edit-doodle/iphone.webp" width="120" alt="꾸미기: 낙서 iPhone"></a> | <a href="app/02-edit/edit-doodle/ipad.webp"><img src="app/02-edit/edit-doodle/ipad.webp" width="240" alt="꾸미기: 낙서 iPad"></a> | <a href="app/02-edit/edit-doodle/mac.webp"><img src="app/02-edit/edit-doodle/mac.webp" width="250" alt="꾸미기: 낙서 Mac"></a> |
| **완성**<br>`finish` | <a href="app/02-edit/finish/iphone.webp"><img src="app/02-edit/finish/iphone.webp" width="120" alt="완성 iPhone"></a> | <a href="app/02-edit/finish/ipad.webp"><img src="app/02-edit/finish/ipad.webp" width="240" alt="완성 iPad"></a> | <a href="app/02-edit/finish/mac.webp"><img src="app/02-edit/finish/mac.webp" width="250" alt="완성 Mac"></a> |
| **저장 형식**<br>`finish-save` | <a href="app/02-edit/finish-save/iphone.webp"><img src="app/02-edit/finish-save/iphone.webp" width="120" alt="저장 형식 iPhone"></a> | <a href="app/02-edit/finish-save/ipad.webp"><img src="app/02-edit/finish-save/ipad.webp" width="240" alt="저장 형식 iPad"></a> | <a href="app/02-edit/finish-save/mac.webp"><img src="app/02-edit/finish-save/mac.webp" width="250" alt="저장 형식 Mac"></a> |
| **QR로 보내기**<br>`finish-qr` | <a href="app/02-edit/finish-qr/iphone.webp"><img src="app/02-edit/finish-qr/iphone.webp" width="120" alt="QR로 보내기 iPhone"></a> | <a href="app/02-edit/finish-qr/ipad.webp"><img src="app/02-edit/finish-qr/ipad.webp" width="240" alt="QR로 보내기 iPad"></a> | <a href="app/02-edit/finish-qr/mac.webp"><img src="app/02-edit/finish-qr/mac.webp" width="250" alt="QR로 보내기 Mac"></a> |
| **더 만들기**<br>`finish-more` | <a href="app/02-edit/finish-more/iphone.webp"><img src="app/02-edit/finish-more/iphone.webp" width="120" alt="더 만들기 iPhone"></a> | <a href="app/02-edit/finish-more/ipad.webp"><img src="app/02-edit/finish-more/ipad.webp" width="240" alt="더 만들기 iPad"></a> | <a href="app/02-edit/finish-more/mac.webp"><img src="app/02-edit/finish-more/mac.webp" width="250" alt="더 만들기 Mac"></a> |
| **새로 찍기 전에 묻기**<br>`finish-new` | <a href="app/02-edit/finish-new/iphone.webp"><img src="app/02-edit/finish-new/iphone.webp" width="120" alt="새로 찍기 전에 묻기 iPhone"></a> | <a href="app/02-edit/finish-new/ipad.webp"><img src="app/02-edit/finish-new/ipad.webp" width="240" alt="새로 찍기 전에 묻기 iPad"></a> | <a href="app/02-edit/finish-new/mac.webp"><img src="app/02-edit/finish-new/mac.webp" width="250" alt="새로 찍기 전에 묻기 Mac"></a> |

### 더 만들기 (10)

[`figma/03-more.fig`](figma/03-more.fig)

| 화면 | iPhone | iPad | Mac |
|---|:---:|:---:|:---:|
| **움직이는 네컷**<br>`moving` | <a href="app/03-more/moving/iphone.webp"><img src="app/03-more/moving/iphone.webp" width="120" alt="움직이는 네컷 iPhone"></a> | <a href="app/03-more/moving/ipad.webp"><img src="app/03-more/moving/ipad.webp" width="240" alt="움직이는 네컷 iPad"></a> | <a href="app/03-more/moving/mac.webp"><img src="app/03-more/moving/mac.webp" width="250" alt="움직이는 네컷 Mac"></a> |
| **플립북**<br>`flipbook` | <a href="app/03-more/flipbook/iphone.webp"><img src="app/03-more/flipbook/iphone.webp" width="120" alt="플립북 iPhone"></a> | <a href="app/03-more/flipbook/ipad.webp"><img src="app/03-more/flipbook/ipad.webp" width="240" alt="플립북 iPad"></a> | <a href="app/03-more/flipbook/mac.webp"><img src="app/03-more/flipbook/mac.webp" width="250" alt="플립북 Mac"></a> |
| **카드**<br>`card` | <a href="app/03-more/card/iphone.webp"><img src="app/03-more/card/iphone.webp" width="120" alt="카드 iPhone"></a> | <a href="app/03-more/card/ipad.webp"><img src="app/03-more/card/ipad.webp" width="240" alt="카드 iPad"></a> | <a href="app/03-more/card/mac.webp"><img src="app/03-more/card/mac.webp" width="250" alt="카드 Mac"></a> |
| **메시지: 녹음**<br>`message` | <a href="app/03-more/message/iphone.webp"><img src="app/03-more/message/iphone.webp" width="120" alt="메시지: 녹음 iPhone"></a> | <a href="app/03-more/message/ipad.webp"><img src="app/03-more/message/ipad.webp" width="240" alt="메시지: 녹음 iPad"></a> | <a href="app/03-more/message/mac.webp"><img src="app/03-more/message/mac.webp" width="250" alt="메시지: 녹음 Mac"></a> |
| **메시지: 사진에 넣기**<br>`message-place` | <a href="app/03-more/message-place/iphone.webp"><img src="app/03-more/message-place/iphone.webp" width="120" alt="메시지: 사진에 넣기 iPhone"></a> | <a href="app/03-more/message-place/ipad.webp"><img src="app/03-more/message-place/ipad.webp" width="240" alt="메시지: 사진에 넣기 iPad"></a> | <a href="app/03-more/message-place/mac.webp"><img src="app/03-more/message-place/mac.webp" width="250" alt="메시지: 사진에 넣기 Mac"></a> |
| **선물 링크**<br>`gift` | <a href="app/03-more/gift/iphone.webp"><img src="app/03-more/gift/iphone.webp" width="120" alt="선물 링크 iPhone"></a> | <a href="app/03-more/gift/ipad.webp"><img src="app/03-more/gift/ipad.webp" width="240" alt="선물 링크 iPad"></a> | <a href="app/03-more/gift/mac.webp"><img src="app/03-more/gift/mac.webp" width="250" alt="선물 링크 Mac"></a> |
| **선물 링크: 보내기**<br>`gift-done` | <a href="app/03-more/gift-done/iphone.webp"><img src="app/03-more/gift-done/iphone.webp" width="120" alt="선물 링크: 보내기 iPhone"></a> | <a href="app/03-more/gift-done/ipad.webp"><img src="app/03-more/gift-done/ipad.webp" width="240" alt="선물 링크: 보내기 iPad"></a> | <a href="app/03-more/gift-done/mac.webp"><img src="app/03-more/gift-done/mac.webp" width="250" alt="선물 링크: 보내기 Mac"></a> |
| **타임캡슐**<br>`capsule` | <a href="app/03-more/capsule/iphone.webp"><img src="app/03-more/capsule/iphone.webp" width="120" alt="타임캡슐 iPhone"></a> | <a href="app/03-more/capsule/ipad.webp"><img src="app/03-more/capsule/ipad.webp" width="240" alt="타임캡슐 iPad"></a> | <a href="app/03-more/capsule/mac.webp"><img src="app/03-more/capsule/mac.webp" width="250" alt="타임캡슐 Mac"></a> |
| **입체 사진**<br>`tilt` | <a href="app/03-more/tilt/iphone.webp"><img src="app/03-more/tilt/iphone.webp" width="120" alt="입체 사진 iPhone"></a> | <a href="app/03-more/tilt/ipad.webp"><img src="app/03-more/tilt/ipad.webp" width="240" alt="입체 사진 iPad"></a> | <a href="app/03-more/tilt/mac.webp"><img src="app/03-more/tilt/mac.webp" width="250" alt="입체 사진 Mac"></a> |
| **옷에 어울리는 색**<br>`outfit` | <a href="app/03-more/outfit/iphone.webp"><img src="app/03-more/outfit/iphone.webp" width="120" alt="옷에 어울리는 색 iPhone"></a> | <a href="app/03-more/outfit/ipad.webp"><img src="app/03-more/outfit/ipad.webp" width="240" alt="옷에 어울리는 색 iPad"></a> | <a href="app/03-more/outfit/mac.webp"><img src="app/03-more/outfit/mac.webp" width="250" alt="옷에 어울리는 색 Mac"></a> |

### 프레임 (17)

[`figma/04-frames.fig`](figma/04-frames.fig)

| 화면 | iPhone | iPad | Mac |
|---|:---:|:---:|:---:|
| **내 프레임**<br>`frames` | <a href="app/04-frames/frames/iphone.webp"><img src="app/04-frames/frames/iphone.webp" width="120" alt="내 프레임 iPhone"></a> | <a href="app/04-frames/frames/ipad.webp"><img src="app/04-frames/frames/ipad.webp" width="240" alt="내 프레임 iPad"></a> | <a href="app/04-frames/frames/mac.webp"><img src="app/04-frames/frames/mac.webp" width="250" alt="내 프레임 Mac"></a> |
| **내 프레임: 비어 있음**<br>`frames-empty` | <a href="app/04-frames/frames-empty/iphone.webp"><img src="app/04-frames/frames-empty/iphone.webp" width="120" alt="내 프레임: 비어 있음 iPhone"></a> | <a href="app/04-frames/frames-empty/ipad.webp"><img src="app/04-frames/frames-empty/ipad.webp" width="240" alt="내 프레임: 비어 있음 iPad"></a> | <a href="app/04-frames/frames-empty/mac.webp"><img src="app/04-frames/frames-empty/mac.webp" width="250" alt="내 프레임: 비어 있음 Mac"></a> |
| **프레임 만들기 시작**<br>`frames-new` | <a href="app/04-frames/frames-new/iphone.webp"><img src="app/04-frames/frames-new/iphone.webp" width="120" alt="프레임 만들기 시작 iPhone"></a> | <a href="app/04-frames/frames-new/ipad.webp"><img src="app/04-frames/frames-new/ipad.webp" width="240" alt="프레임 만들기 시작 iPad"></a> | <a href="app/04-frames/frames-new/mac.webp"><img src="app/04-frames/frames-new/mac.webp" width="250" alt="프레임 만들기 시작 Mac"></a> |
| **프레임 메뉴**<br>`frames-menu` | <a href="app/04-frames/frames-menu/iphone.webp"><img src="app/04-frames/frames-menu/iphone.webp" width="120" alt="프레임 메뉴 iPhone"></a> | <a href="app/04-frames/frames-menu/ipad.webp"><img src="app/04-frames/frames-menu/ipad.webp" width="240" alt="프레임 메뉴 iPad"></a> | <a href="app/04-frames/frames-menu/mac.webp"><img src="app/04-frames/frames-menu/mac.webp" width="250" alt="프레임 메뉴 Mac"></a> |
| **공유 코드**<br>`frames-code` | <a href="app/04-frames/frames-code/iphone.webp"><img src="app/04-frames/frames-code/iphone.webp" width="120" alt="공유 코드 iPhone"></a> | <a href="app/04-frames/frames-code/ipad.webp"><img src="app/04-frames/frames-code/ipad.webp" width="240" alt="공유 코드 iPad"></a> | <a href="app/04-frames/frames-code/mac.webp"><img src="app/04-frames/frames-code/mac.webp" width="250" alt="공유 코드 Mac"></a> |
| **프레임 지우기**<br>`frames-delete` | <a href="app/04-frames/frames-delete/iphone.webp"><img src="app/04-frames/frames-delete/iphone.webp" width="120" alt="프레임 지우기 iPhone"></a> | <a href="app/04-frames/frames-delete/ipad.webp"><img src="app/04-frames/frames-delete/ipad.webp" width="240" alt="프레임 지우기 iPad"></a> | <a href="app/04-frames/frames-delete/mac.webp"><img src="app/04-frames/frames-delete/mac.webp" width="250" alt="프레임 지우기 Mac"></a> |
| **스튜디오: 배경**<br>`studio-background` | <a href="app/04-frames/studio-background/iphone.webp"><img src="app/04-frames/studio-background/iphone.webp" width="120" alt="스튜디오: 배경 iPhone"></a> | <a href="app/04-frames/studio-background/ipad.webp"><img src="app/04-frames/studio-background/ipad.webp" width="240" alt="스튜디오: 배경 iPad"></a> | <a href="app/04-frames/studio-background/mac.webp"><img src="app/04-frames/studio-background/mac.webp" width="250" alt="스튜디오: 배경 Mac"></a> |
| **스튜디오: 사진 칸**<br>`studio-slots` | <a href="app/04-frames/studio-slots/iphone.webp"><img src="app/04-frames/studio-slots/iphone.webp" width="120" alt="스튜디오: 사진 칸 iPhone"></a> | <a href="app/04-frames/studio-slots/ipad.webp"><img src="app/04-frames/studio-slots/ipad.webp" width="240" alt="스튜디오: 사진 칸 iPad"></a> | <a href="app/04-frames/studio-slots/mac.webp"><img src="app/04-frames/studio-slots/mac.webp" width="250" alt="스튜디오: 사진 칸 Mac"></a> |
| **스튜디오: 글자**<br>`studio-text` | <a href="app/04-frames/studio-text/iphone.webp"><img src="app/04-frames/studio-text/iphone.webp" width="120" alt="스튜디오: 글자 iPhone"></a> | <a href="app/04-frames/studio-text/ipad.webp"><img src="app/04-frames/studio-text/ipad.webp" width="240" alt="스튜디오: 글자 iPad"></a> | <a href="app/04-frames/studio-text/mac.webp"><img src="app/04-frames/studio-text/mac.webp" width="250" alt="스튜디오: 글자 Mac"></a> |
| **스튜디오: 레이어**<br>`studio-layers` | <a href="app/04-frames/studio-layers/iphone.webp"><img src="app/04-frames/studio-layers/iphone.webp" width="120" alt="스튜디오: 레이어 iPhone"></a> | <a href="app/04-frames/studio-layers/ipad.webp"><img src="app/04-frames/studio-layers/ipad.webp" width="240" alt="스튜디오: 레이어 iPad"></a> | <a href="app/04-frames/studio-layers/mac.webp"><img src="app/04-frames/studio-layers/mac.webp" width="250" alt="스튜디오: 레이어 Mac"></a> |
| **스튜디오: 나가기 전에**<br>`studio-leave` | <a href="app/04-frames/studio-leave/iphone.webp"><img src="app/04-frames/studio-leave/iphone.webp" width="120" alt="스튜디오: 나가기 전에 iPhone"></a> | <a href="app/04-frames/studio-leave/ipad.webp"><img src="app/04-frames/studio-leave/ipad.webp" width="240" alt="스튜디오: 나가기 전에 iPad"></a> | <a href="app/04-frames/studio-leave/mac.webp"><img src="app/04-frames/studio-leave/mac.webp" width="250" alt="스튜디오: 나가기 전에 Mac"></a> |
| **프레임 자리 사기**<br>`frame-buy` | <a href="app/04-frames/frame-buy/iphone.webp"><img src="app/04-frames/frame-buy/iphone.webp" width="120" alt="프레임 자리 사기 iPhone"></a> | <a href="app/04-frames/frame-buy/ipad.webp"><img src="app/04-frames/frame-buy/ipad.webp" width="240" alt="프레임 자리 사기 iPad"></a> | <a href="app/04-frames/frame-buy/mac.webp"><img src="app/04-frames/frame-buy/mac.webp" width="250" alt="프레임 자리 사기 Mac"></a> |
| **마켓**<br>`market` | <a href="app/04-frames/market/iphone.webp"><img src="app/04-frames/market/iphone.webp" width="120" alt="마켓 iPhone"></a> | <a href="app/04-frames/market/ipad.webp"><img src="app/04-frames/market/ipad.webp" width="240" alt="마켓 iPad"></a> | <a href="app/04-frames/market/mac.webp"><img src="app/04-frames/market/mac.webp" width="250" alt="마켓 Mac"></a> |
| **마켓: 프레임 자세히**<br>`market-item` | <a href="app/04-frames/market-item/iphone.webp"><img src="app/04-frames/market-item/iphone.webp" width="120" alt="마켓: 프레임 자세히 iPhone"></a> | <a href="app/04-frames/market-item/ipad.webp"><img src="app/04-frames/market-item/ipad.webp" width="240" alt="마켓: 프레임 자세히 iPad"></a> | <a href="app/04-frames/market-item/mac.webp"><img src="app/04-frames/market-item/mac.webp" width="250" alt="마켓: 프레임 자세히 Mac"></a> |
| **마켓: 사기 전에**<br>`market-buy` | <a href="app/04-frames/market-buy/iphone.webp"><img src="app/04-frames/market-buy/iphone.webp" width="120" alt="마켓: 사기 전에 iPhone"></a> | <a href="app/04-frames/market-buy/ipad.webp"><img src="app/04-frames/market-buy/ipad.webp" width="240" alt="마켓: 사기 전에 iPad"></a> | <a href="app/04-frames/market-buy/mac.webp"><img src="app/04-frames/market-buy/mac.webp" width="250" alt="마켓: 사기 전에 Mac"></a> |
| **마켓에 올리기**<br>`market-upload` | <a href="app/04-frames/market-upload/iphone.webp"><img src="app/04-frames/market-upload/iphone.webp" width="120" alt="마켓에 올리기 iPhone"></a> | <a href="app/04-frames/market-upload/ipad.webp"><img src="app/04-frames/market-upload/ipad.webp" width="240" alt="마켓에 올리기 iPad"></a> | <a href="app/04-frames/market-upload/mac.webp"><img src="app/04-frames/market-upload/mac.webp" width="250" alt="마켓에 올리기 Mac"></a> |
| **판매자 등록**<br>`market-seller` | <a href="app/04-frames/market-seller/iphone.webp"><img src="app/04-frames/market-seller/iphone.webp" width="120" alt="판매자 등록 iPhone"></a> | <a href="app/04-frames/market-seller/ipad.webp"><img src="app/04-frames/market-seller/ipad.webp" width="240" alt="판매자 등록 iPad"></a> | <a href="app/04-frames/market-seller/mac.webp"><img src="app/04-frames/market-seller/mac.webp" width="250" alt="판매자 등록 Mac"></a> |

### 갤러리 (8)

[`figma/05-gallery.fig`](figma/05-gallery.fig)

| 화면 | iPhone | iPad | Mac |
|---|:---:|:---:|:---:|
| **사진**<br>`gallery` | <a href="app/05-gallery/gallery/iphone.webp"><img src="app/05-gallery/gallery/iphone.webp" width="120" alt="사진 iPhone"></a> | <a href="app/05-gallery/gallery/ipad.webp"><img src="app/05-gallery/gallery/ipad.webp" width="240" alt="사진 iPad"></a> | <a href="app/05-gallery/gallery/mac.webp"><img src="app/05-gallery/gallery/mac.webp" width="250" alt="사진 Mac"></a> |
| **사진: 비어 있음**<br>`gallery-empty` | <a href="app/05-gallery/gallery-empty/iphone.webp"><img src="app/05-gallery/gallery-empty/iphone.webp" width="120" alt="사진: 비어 있음 iPhone"></a> | <a href="app/05-gallery/gallery-empty/ipad.webp"><img src="app/05-gallery/gallery-empty/ipad.webp" width="240" alt="사진: 비어 있음 iPad"></a> | <a href="app/05-gallery/gallery-empty/mac.webp"><img src="app/05-gallery/gallery-empty/mac.webp" width="250" alt="사진: 비어 있음 Mac"></a> |
| **사진 보기**<br>`photo` | <a href="app/05-gallery/photo/iphone.webp"><img src="app/05-gallery/photo/iphone.webp" width="120" alt="사진 보기 iPhone"></a> | <a href="app/05-gallery/photo/ipad.webp"><img src="app/05-gallery/photo/ipad.webp" width="240" alt="사진 보기 iPad"></a> | <a href="app/05-gallery/photo/mac.webp"><img src="app/05-gallery/photo/mac.webp" width="250" alt="사진 보기 Mac"></a> |
| **사진 지우기**<br>`photo-delete` | <a href="app/05-gallery/photo-delete/iphone.webp"><img src="app/05-gallery/photo-delete/iphone.webp" width="120" alt="사진 지우기 iPhone"></a> | <a href="app/05-gallery/photo-delete/ipad.webp"><img src="app/05-gallery/photo-delete/ipad.webp" width="240" alt="사진 지우기 iPad"></a> | <a href="app/05-gallery/photo-delete/mac.webp"><img src="app/05-gallery/photo-delete/mac.webp" width="250" alt="사진 지우기 Mac"></a> |
| **앨범**<br>`albums` | <a href="app/05-gallery/albums/iphone.webp"><img src="app/05-gallery/albums/iphone.webp" width="120" alt="앨범 iPhone"></a> | <a href="app/05-gallery/albums/ipad.webp"><img src="app/05-gallery/albums/ipad.webp" width="240" alt="앨범 iPad"></a> | <a href="app/05-gallery/albums/mac.webp"><img src="app/05-gallery/albums/mac.webp" width="250" alt="앨범 Mac"></a> |
| **앨범 보기**<br>`album` | <a href="app/05-gallery/album/iphone.webp"><img src="app/05-gallery/album/iphone.webp" width="120" alt="앨범 보기 iPhone"></a> | <a href="app/05-gallery/album/ipad.webp"><img src="app/05-gallery/album/ipad.webp" width="240" alt="앨범 보기 iPad"></a> | <a href="app/05-gallery/album/mac.webp"><img src="app/05-gallery/album/mac.webp" width="250" alt="앨범 보기 Mac"></a> |
| **앨범에 넣기**<br>`album-add` | <a href="app/05-gallery/album-add/iphone.webp"><img src="app/05-gallery/album-add/iphone.webp" width="120" alt="앨범에 넣기 iPhone"></a> | <a href="app/05-gallery/album-add/ipad.webp"><img src="app/05-gallery/album-add/ipad.webp" width="240" alt="앨범에 넣기 iPad"></a> | <a href="app/05-gallery/album-add/mac.webp"><img src="app/05-gallery/album-add/mac.webp" width="250" alt="앨범에 넣기 Mac"></a> |
| **선물**<br>`gifts` | <a href="app/05-gallery/gifts/iphone.webp"><img src="app/05-gallery/gifts/iphone.webp" width="120" alt="선물 iPhone"></a> | <a href="app/05-gallery/gifts/ipad.webp"><img src="app/05-gallery/gifts/ipad.webp" width="240" alt="선물 iPad"></a> | <a href="app/05-gallery/gifts/mac.webp"><img src="app/05-gallery/gifts/mac.webp" width="250" alt="선물 Mac"></a> |

### 함께 (19)

[`figma/06-together.fig`](figma/06-together.fig)

| 화면 | iPhone | iPad | Mac |
|---|:---:|:---:|:---:|
| **함께**<br>`together` | <a href="app/06-together/together/iphone.webp"><img src="app/06-together/together/iphone.webp" width="120" alt="함께 iPhone"></a> | <a href="app/06-together/together/ipad.webp"><img src="app/06-together/together/ipad.webp" width="240" alt="함께 iPad"></a> | <a href="app/06-together/together/mac.webp"><img src="app/06-together/together/mac.webp" width="250" alt="함께 Mac"></a> |
| **친구와 찍기: 시작**<br>`duo-start` | <a href="app/06-together/duo-start/iphone.webp"><img src="app/06-together/duo-start/iphone.webp" width="120" alt="친구와 찍기: 시작 iPhone"></a> | <a href="app/06-together/duo-start/ipad.webp"><img src="app/06-together/duo-start/ipad.webp" width="240" alt="친구와 찍기: 시작 iPad"></a> | <a href="app/06-together/duo-start/mac.webp"><img src="app/06-together/duo-start/mac.webp" width="250" alt="친구와 찍기: 시작 Mac"></a> |
| **친구와 찍기: 기다리기**<br>`duo-wait` | <a href="app/06-together/duo-wait/iphone.webp"><img src="app/06-together/duo-wait/iphone.webp" width="120" alt="친구와 찍기: 기다리기 iPhone"></a> | <a href="app/06-together/duo-wait/ipad.webp"><img src="app/06-together/duo-wait/ipad.webp" width="240" alt="친구와 찍기: 기다리기 iPad"></a> | <a href="app/06-together/duo-wait/mac.webp"><img src="app/06-together/duo-wait/mac.webp" width="250" alt="친구와 찍기: 기다리기 Mac"></a> |
| **친구와 찍기: 코드로 들어가기**<br>`duo-join` | <a href="app/06-together/duo-join/iphone.webp"><img src="app/06-together/duo-join/iphone.webp" width="120" alt="친구와 찍기: 코드로 들어가기 iPhone"></a> | <a href="app/06-together/duo-join/ipad.webp"><img src="app/06-together/duo-join/ipad.webp" width="240" alt="친구와 찍기: 코드로 들어가기 iPad"></a> | <a href="app/06-together/duo-join/mac.webp"><img src="app/06-together/duo-join/mac.webp" width="250" alt="친구와 찍기: 코드로 들어가기 Mac"></a> |
| **친구와 찍기: 한 배경**<br>`duo-one` | <a href="app/06-together/duo-one/iphone.webp"><img src="app/06-together/duo-one/iphone.webp" width="120" alt="친구와 찍기: 한 배경 iPhone"></a> | <a href="app/06-together/duo-one/ipad.webp"><img src="app/06-together/duo-one/ipad.webp" width="240" alt="친구와 찍기: 한 배경 iPad"></a> | <a href="app/06-together/duo-one/mac.webp"><img src="app/06-together/duo-one/mac.webp" width="250" alt="친구와 찍기: 한 배경 Mac"></a> |
| **친구와 찍기: 자리 옮기기**<br>`duo-swap` | <a href="app/06-together/duo-swap/iphone.webp"><img src="app/06-together/duo-swap/iphone.webp" width="120" alt="친구와 찍기: 자리 옮기기 iPhone"></a> | <a href="app/06-together/duo-swap/ipad.webp"><img src="app/06-together/duo-swap/ipad.webp" width="240" alt="친구와 찍기: 자리 옮기기 iPad"></a> | <a href="app/06-together/duo-swap/mac.webp"><img src="app/06-together/duo-swap/mac.webp" width="250" alt="친구와 찍기: 자리 옮기기 Mac"></a> |
| **친구와 찍기: 이어지게**<br>`duo-blend` | <a href="app/06-together/duo-blend/iphone.webp"><img src="app/06-together/duo-blend/iphone.webp" width="120" alt="친구와 찍기: 이어지게 iPhone"></a> | <a href="app/06-together/duo-blend/ipad.webp"><img src="app/06-together/duo-blend/ipad.webp" width="240" alt="친구와 찍기: 이어지게 iPad"></a> | <a href="app/06-together/duo-blend/mac.webp"><img src="app/06-together/duo-blend/mac.webp" width="250" alt="친구와 찍기: 이어지게 Mac"></a> |
| **친구와 찍기: 나란히**<br>`duo-split` | <a href="app/06-together/duo-split/iphone.webp"><img src="app/06-together/duo-split/iphone.webp" width="120" alt="친구와 찍기: 나란히 iPhone"></a> | <a href="app/06-together/duo-split/ipad.webp"><img src="app/06-together/duo-split/ipad.webp" width="240" alt="친구와 찍기: 나란히 iPad"></a> | <a href="app/06-together/duo-split/mac.webp"><img src="app/06-together/duo-split/mac.webp" width="250" alt="친구와 찍기: 나란히 Mac"></a> |
| **친구와 찍기: 연결이 끊겼을 때**<br>`duo-lost` | <a href="app/06-together/duo-lost/iphone.webp"><img src="app/06-together/duo-lost/iphone.webp" width="120" alt="친구와 찍기: 연결이 끊겼을 때 iPhone"></a> | <a href="app/06-together/duo-lost/ipad.webp"><img src="app/06-together/duo-lost/ipad.webp" width="240" alt="친구와 찍기: 연결이 끊겼을 때 iPad"></a> | <a href="app/06-together/duo-lost/mac.webp"><img src="app/06-together/duo-lost/mac.webp" width="250" alt="친구와 찍기: 연결이 끊겼을 때 Mac"></a> |
| **릴레이 만들기**<br>`relay-new` | <a href="app/06-together/relay-new/iphone.webp"><img src="app/06-together/relay-new/iphone.webp" width="120" alt="릴레이 만들기 iPhone"></a> | <a href="app/06-together/relay-new/ipad.webp"><img src="app/06-together/relay-new/ipad.webp" width="240" alt="릴레이 만들기 iPad"></a> | <a href="app/06-together/relay-new/mac.webp"><img src="app/06-together/relay-new/mac.webp" width="250" alt="릴레이 만들기 Mac"></a> |
| **릴레이 네컷**<br>`relay` | <a href="app/06-together/relay/iphone.webp"><img src="app/06-together/relay/iphone.webp" width="120" alt="릴레이 네컷 iPhone"></a> | <a href="app/06-together/relay/ipad.webp"><img src="app/06-together/relay/ipad.webp" width="240" alt="릴레이 네컷 iPad"></a> | <a href="app/06-together/relay/mac.webp"><img src="app/06-together/relay/mac.webp" width="250" alt="릴레이 네컷 Mac"></a> |
| **폰을 리모컨으로**<br>`remote` | <a href="app/06-together/remote/iphone.webp"><img src="app/06-together/remote/iphone.webp" width="120" alt="폰을 리모컨으로 iPhone"></a> | <a href="app/06-together/remote/ipad.webp"><img src="app/06-together/remote/ipad.webp" width="240" alt="폰을 리모컨으로 iPad"></a> | <a href="app/06-together/remote/mac.webp"><img src="app/06-together/remote/mac.webp" width="250" alt="폰을 리모컨으로 Mac"></a> |
| **손님 폰으로 찍기**<br>`guests` | <a href="app/06-together/guests/iphone.webp"><img src="app/06-together/guests/iphone.webp" width="120" alt="손님 폰으로 찍기 iPhone"></a> | <a href="app/06-together/guests/ipad.webp"><img src="app/06-together/guests/ipad.webp" width="240" alt="손님 폰으로 찍기 iPad"></a> | <a href="app/06-together/guests/mac.webp"><img src="app/06-together/guests/mac.webp" width="250" alt="손님 폰으로 찍기 Mac"></a> |
| **행사 모드**<br>`event-mode` | <a href="app/06-together/event-mode/iphone.webp"><img src="app/06-together/event-mode/iphone.webp" width="120" alt="행사 모드 iPhone"></a> | <a href="app/06-together/event-mode/ipad.webp"><img src="app/06-together/event-mode/ipad.webp" width="240" alt="행사 모드 iPad"></a> | <a href="app/06-together/event-mode/mac.webp"><img src="app/06-together/event-mode/mac.webp" width="250" alt="행사 모드 Mac"></a> |
| **행사 모드: 손님 화면**<br>`event-start` | <a href="app/06-together/event-start/iphone.webp"><img src="app/06-together/event-start/iphone.webp" width="120" alt="행사 모드: 손님 화면 iPhone"></a> | <a href="app/06-together/event-start/ipad.webp"><img src="app/06-together/event-start/ipad.webp" width="240" alt="행사 모드: 손님 화면 iPad"></a> | <a href="app/06-together/event-start/mac.webp"><img src="app/06-together/event-start/mac.webp" width="250" alt="행사 모드: 손님 화면 Mac"></a> |
| **행사 프레임**<br>`event-frame` | <a href="app/06-together/event-frame/iphone.webp"><img src="app/06-together/event-frame/iphone.webp" width="120" alt="행사 프레임 iPhone"></a> | <a href="app/06-together/event-frame/ipad.webp"><img src="app/06-together/event-frame/ipad.webp" width="240" alt="행사 프레임 iPad"></a> | <a href="app/06-together/event-frame/mac.webp"><img src="app/06-together/event-frame/mac.webp" width="250" alt="행사 프레임 Mac"></a> |
| **행사 앨범**<br>`event-album` | <a href="app/06-together/event-album/iphone.webp"><img src="app/06-together/event-album/iphone.webp" width="120" alt="행사 앨범 iPhone"></a> | <a href="app/06-together/event-album/ipad.webp"><img src="app/06-together/event-album/ipad.webp" width="240" alt="행사 앨범 iPad"></a> | <a href="app/06-together/event-album/mac.webp"><img src="app/06-together/event-album/mac.webp" width="250" alt="행사 앨범 Mac"></a> |
| **포즈 미션**<br>`mission` | <a href="app/06-together/mission/iphone.webp"><img src="app/06-together/mission/iphone.webp" width="120" alt="포즈 미션 iPhone"></a> | <a href="app/06-together/mission/ipad.webp"><img src="app/06-together/mission/ipad.webp" width="240" alt="포즈 미션 iPad"></a> | <a href="app/06-together/mission/mac.webp"><img src="app/06-together/mission/mac.webp" width="250" alt="포즈 미션 Mac"></a> |
| **반려동물과 찍기**<br>`pet` | <a href="app/06-together/pet/iphone.webp"><img src="app/06-together/pet/iphone.webp" width="120" alt="반려동물과 찍기 iPhone"></a> | <a href="app/06-together/pet/ipad.webp"><img src="app/06-together/pet/ipad.webp" width="240" alt="반려동물과 찍기 iPad"></a> | <a href="app/06-together/pet/mac.webp"><img src="app/06-together/pet/mac.webp" width="250" alt="반려동물과 찍기 Mac"></a> |

### 받은 링크 (9)

[`figma/07-received.fig`](figma/07-received.fig)

| 화면 | iPhone | iPad | Mac |
|---|:---:|:---:|:---:|
| **QR로 받은 사진**<br>`receive` | <a href="app/07-received/receive/iphone.webp"><img src="app/07-received/receive/iphone.webp" width="120" alt="QR로 받은 사진 iPhone"></a> | <a href="app/07-received/receive/ipad.webp"><img src="app/07-received/receive/ipad.webp" width="240" alt="QR로 받은 사진 iPad"></a> | <a href="app/07-received/receive/mac.webp"><img src="app/07-received/receive/mac.webp" width="250" alt="QR로 받은 사진 Mac"></a> |
| **QR로 받는 중**<br>`receive-wait` | <a href="app/07-received/receive-wait/iphone.webp"><img src="app/07-received/receive-wait/iphone.webp" width="120" alt="QR로 받는 중 iPhone"></a> | <a href="app/07-received/receive-wait/ipad.webp"><img src="app/07-received/receive-wait/ipad.webp" width="240" alt="QR로 받는 중 iPad"></a> | <a href="app/07-received/receive-wait/mac.webp"><img src="app/07-received/receive-wait/mac.webp" width="250" alt="QR로 받는 중 Mac"></a> |
| **손님으로 찍기**<br>`guest` | <a href="app/07-received/guest/iphone.webp"><img src="app/07-received/guest/iphone.webp" width="120" alt="손님으로 찍기 iPhone"></a> | <a href="app/07-received/guest/ipad.webp"><img src="app/07-received/guest/ipad.webp" width="240" alt="손님으로 찍기 iPad"></a> | <a href="app/07-received/guest/mac.webp"><img src="app/07-received/guest/mac.webp" width="250" alt="손님으로 찍기 Mac"></a> |
| **리모컨이 된 폰**<br>`remote-phone` | <a href="app/07-received/remote-phone/iphone.webp"><img src="app/07-received/remote-phone/iphone.webp" width="120" alt="리모컨이 된 폰 iPhone"></a> | <a href="app/07-received/remote-phone/ipad.webp"><img src="app/07-received/remote-phone/ipad.webp" width="240" alt="리모컨이 된 폰 iPad"></a> | <a href="app/07-received/remote-phone/mac.webp"><img src="app/07-received/remote-phone/mac.webp" width="250" alt="리모컨이 된 폰 Mac"></a> |
| **릴레이에 참여하기**<br>`relay-join` | <a href="app/07-received/relay-join/iphone.webp"><img src="app/07-received/relay-join/iphone.webp" width="120" alt="릴레이에 참여하기 iPhone"></a> | <a href="app/07-received/relay-join/ipad.webp"><img src="app/07-received/relay-join/ipad.webp" width="240" alt="릴레이에 참여하기 iPad"></a> | <a href="app/07-received/relay-join/mac.webp"><img src="app/07-received/relay-join/mac.webp" width="250" alt="릴레이에 참여하기 Mac"></a> |
| **받은 선물**<br>`gift-open` | <a href="app/07-received/gift-open/iphone.webp"><img src="app/07-received/gift-open/iphone.webp" width="120" alt="받은 선물 iPhone"></a> | <a href="app/07-received/gift-open/ipad.webp"><img src="app/07-received/gift-open/ipad.webp" width="240" alt="받은 선물 iPad"></a> | <a href="app/07-received/gift-open/mac.webp"><img src="app/07-received/gift-open/mac.webp" width="250" alt="받은 선물 Mac"></a> |
| **받은 메시지**<br>`message-open` | <a href="app/07-received/message-open/iphone.webp"><img src="app/07-received/message-open/iphone.webp" width="120" alt="받은 메시지 iPhone"></a> | <a href="app/07-received/message-open/ipad.webp"><img src="app/07-received/message-open/ipad.webp" width="240" alt="받은 메시지 iPad"></a> | <a href="app/07-received/message-open/mac.webp"><img src="app/07-received/message-open/mac.webp" width="250" alt="받은 메시지 Mac"></a> |
| **열 수 없는 링크**<br>`link-gone` | <a href="app/07-received/link-gone/iphone.webp"><img src="app/07-received/link-gone/iphone.webp" width="120" alt="열 수 없는 링크 iPhone"></a> | <a href="app/07-received/link-gone/ipad.webp"><img src="app/07-received/link-gone/ipad.webp" width="240" alt="열 수 없는 링크 iPad"></a> | <a href="app/07-received/link-gone/mac.webp"><img src="app/07-received/link-gone/mac.webp" width="250" alt="열 수 없는 링크 Mac"></a> |
| **인터넷이 끊겼을 때**<br>`offline` | <a href="app/07-received/offline/iphone.webp"><img src="app/07-received/offline/iphone.webp" width="120" alt="인터넷이 끊겼을 때 iPhone"></a> | <a href="app/07-received/offline/ipad.webp"><img src="app/07-received/offline/ipad.webp" width="240" alt="인터넷이 끊겼을 때 iPad"></a> | <a href="app/07-received/offline/mac.webp"><img src="app/07-received/offline/mac.webp" width="250" alt="인터넷이 끊겼을 때 Mac"></a> |

### 설정 (9)

[`figma/08-settings.fig`](figma/08-settings.fig)

| 화면 | iPhone | iPad | Mac |
|---|:---:|:---:|:---:|
| **설정**<br>`settings` | <a href="app/08-settings/settings/iphone.webp"><img src="app/08-settings/settings/iphone.webp" width="120" alt="설정 iPhone"></a> | <a href="app/08-settings/settings/ipad.webp"><img src="app/08-settings/settings/ipad.webp" width="240" alt="설정 iPad"></a> | <a href="app/08-settings/settings/mac.webp"><img src="app/08-settings/settings/mac.webp" width="250" alt="설정 Mac"></a> |
| **설정: 촬영**<br>`settings-shoot` | <a href="app/08-settings/settings-shoot/iphone.webp"><img src="app/08-settings/settings-shoot/iphone.webp" width="120" alt="설정: 촬영 iPhone"></a> | – | – |
| **설정: 사진과 저장**<br>`settings-saving` | <a href="app/08-settings/settings-saving/iphone.webp"><img src="app/08-settings/settings-saving/iphone.webp" width="120" alt="설정: 사진과 저장 iPhone"></a> | <a href="app/08-settings/settings-saving/ipad.webp"><img src="app/08-settings/settings-saving/ipad.webp" width="240" alt="설정: 사진과 저장 iPad"></a> | <a href="app/08-settings/settings-saving/mac.webp"><img src="app/08-settings/settings-saving/mac.webp" width="250" alt="설정: 사진과 저장 Mac"></a> |
| **설정: 날짜·날씨 도장**<br>`settings-stamp` | <a href="app/08-settings/settings-stamp/iphone.webp"><img src="app/08-settings/settings-stamp/iphone.webp" width="120" alt="설정: 날짜·날씨 도장 iPhone"></a> | <a href="app/08-settings/settings-stamp/ipad.webp"><img src="app/08-settings/settings-stamp/ipad.webp" width="240" alt="설정: 날짜·날씨 도장 iPad"></a> | <a href="app/08-settings/settings-stamp/mac.webp"><img src="app/08-settings/settings-stamp/mac.webp" width="250" alt="설정: 날짜·날씨 도장 Mac"></a> |
| **설정: 소리와 진동**<br>`settings-sound` | <a href="app/08-settings/settings-sound/iphone.webp"><img src="app/08-settings/settings-sound/iphone.webp" width="120" alt="설정: 소리와 진동 iPhone"></a> | <a href="app/08-settings/settings-sound/ipad.webp"><img src="app/08-settings/settings-sound/ipad.webp" width="240" alt="설정: 소리와 진동 iPad"></a> | <a href="app/08-settings/settings-sound/mac.webp"><img src="app/08-settings/settings-sound/mac.webp" width="250" alt="설정: 소리와 진동 Mac"></a> |
| **설정: 언어**<br>`settings-language` | <a href="app/08-settings/settings-language/iphone.webp"><img src="app/08-settings/settings-language/iphone.webp" width="120" alt="설정: 언어 iPhone"></a> | <a href="app/08-settings/settings-language/ipad.webp"><img src="app/08-settings/settings-language/ipad.webp" width="240" alt="설정: 언어 iPad"></a> | <a href="app/08-settings/settings-language/mac.webp"><img src="app/08-settings/settings-language/mac.webp" width="250" alt="설정: 언어 Mac"></a> |
| **설정: 저장 공간**<br>`settings-storage` | <a href="app/08-settings/settings-storage/iphone.webp"><img src="app/08-settings/settings-storage/iphone.webp" width="120" alt="설정: 저장 공간 iPhone"></a> | <a href="app/08-settings/settings-storage/ipad.webp"><img src="app/08-settings/settings-storage/ipad.webp" width="240" alt="설정: 저장 공간 iPad"></a> | <a href="app/08-settings/settings-storage/mac.webp"><img src="app/08-settings/settings-storage/mac.webp" width="250" alt="설정: 저장 공간 Mac"></a> |
| **설정: 갤러리 비우기**<br>`settings-storage-clear` | <a href="app/08-settings/settings-storage-clear/iphone.webp"><img src="app/08-settings/settings-storage-clear/iphone.webp" width="120" alt="설정: 갤러리 비우기 iPhone"></a> | <a href="app/08-settings/settings-storage-clear/ipad.webp"><img src="app/08-settings/settings-storage-clear/ipad.webp" width="240" alt="설정: 갤러리 비우기 iPad"></a> | <a href="app/08-settings/settings-storage-clear/mac.webp"><img src="app/08-settings/settings-storage-clear/mac.webp" width="250" alt="설정: 갤러리 비우기 Mac"></a> |
| **설정: 정보**<br>`settings-about` | <a href="app/08-settings/settings-about/iphone.webp"><img src="app/08-settings/settings-about/iphone.webp" width="120" alt="설정: 정보 iPhone"></a> | <a href="app/08-settings/settings-about/ipad.webp"><img src="app/08-settings/settings-about/ipad.webp" width="240" alt="설정: 정보 iPad"></a> | <a href="app/08-settings/settings-about/mac.webp"><img src="app/08-settings/settings-about/mac.webp" width="250" alt="설정: 정보 Mac"></a> |

### 계정과 요금제 (15)

[`figma/09-account.fig`](figma/09-account.fig)

| 화면 | iPhone | iPad | Mac |
|---|:---:|:---:|:---:|
| **로그인**<br>`login` | <a href="app/09-account/login/iphone.webp"><img src="app/09-account/login/iphone.webp" width="120" alt="로그인 iPhone"></a> | <a href="app/09-account/login/ipad.webp"><img src="app/09-account/login/ipad.webp" width="240" alt="로그인 iPad"></a> | <a href="app/09-account/login/mac.webp"><img src="app/09-account/login/mac.webp" width="250" alt="로그인 Mac"></a> |
| **설정: 로그인 전**<br>`signed-out` | <a href="app/09-account/signed-out/iphone.webp"><img src="app/09-account/signed-out/iphone.webp" width="120" alt="설정: 로그인 전 iPhone"></a> | <a href="app/09-account/signed-out/ipad.webp"><img src="app/09-account/signed-out/ipad.webp" width="240" alt="설정: 로그인 전 iPad"></a> | <a href="app/09-account/signed-out/mac.webp"><img src="app/09-account/signed-out/mac.webp" width="250" alt="설정: 로그인 전 Mac"></a> |
| **처음 로그인한 뒤**<br>`news-ask` | <a href="app/09-account/news-ask/iphone.webp"><img src="app/09-account/news-ask/iphone.webp" width="120" alt="처음 로그인한 뒤 iPhone"></a> | <a href="app/09-account/news-ask/ipad.webp"><img src="app/09-account/news-ask/ipad.webp" width="240" alt="처음 로그인한 뒤 iPad"></a> | <a href="app/09-account/news-ask/mac.webp"><img src="app/09-account/news-ask/mac.webp" width="250" alt="처음 로그인한 뒤 Mac"></a> |
| **계정**<br>`account` | <a href="app/09-account/account/iphone.webp"><img src="app/09-account/account/iphone.webp" width="120" alt="계정 iPhone"></a> | <a href="app/09-account/account/ipad.webp"><img src="app/09-account/account/ipad.webp" width="240" alt="계정 iPad"></a> | <a href="app/09-account/account/mac.webp"><img src="app/09-account/account/mac.webp" width="250" alt="계정 Mac"></a> |
| **프로필**<br>`profile` | <a href="app/09-account/profile/iphone.webp"><img src="app/09-account/profile/iphone.webp" width="120" alt="프로필 iPhone"></a> | <a href="app/09-account/profile/ipad.webp"><img src="app/09-account/profile/ipad.webp" width="240" alt="프로필 iPad"></a> | <a href="app/09-account/profile/mac.webp"><img src="app/09-account/profile/mac.webp" width="250" alt="프로필 Mac"></a> |
| **프로필: 처음 적기**<br>`profile-new` | <a href="app/09-account/profile-new/iphone.webp"><img src="app/09-account/profile-new/iphone.webp" width="120" alt="프로필: 처음 적기 iPhone"></a> | <a href="app/09-account/profile-new/ipad.webp"><img src="app/09-account/profile-new/ipad.webp" width="240" alt="프로필: 처음 적기 iPad"></a> | <a href="app/09-account/profile-new/mac.webp"><img src="app/09-account/profile-new/mac.webp" width="250" alt="프로필: 처음 적기 Mac"></a> |
| **프로필: 저장 전에 묻기**<br>`profile-lock` | <a href="app/09-account/profile-lock/iphone.webp"><img src="app/09-account/profile-lock/iphone.webp" width="120" alt="프로필: 저장 전에 묻기 iPhone"></a> | <a href="app/09-account/profile-lock/ipad.webp"><img src="app/09-account/profile-lock/ipad.webp" width="240" alt="프로필: 저장 전에 묻기 iPad"></a> | <a href="app/09-account/profile-lock/mac.webp"><img src="app/09-account/profile-lock/mac.webp" width="250" alt="프로필: 저장 전에 묻기 Mac"></a> |
| **Moments**<br>`moments` | <a href="app/09-account/moments/iphone.webp"><img src="app/09-account/moments/iphone.webp" width="120" alt="Moments iPhone"></a> | <a href="app/09-account/moments/ipad.webp"><img src="app/09-account/moments/ipad.webp" width="240" alt="Moments iPad"></a> | <a href="app/09-account/moments/mac.webp"><img src="app/09-account/moments/mac.webp" width="250" alt="Moments Mac"></a> |
| **구매와 판매**<br>`trade` | <a href="app/09-account/trade/iphone.webp"><img src="app/09-account/trade/iphone.webp" width="120" alt="구매와 판매 iPhone"></a> | <a href="app/09-account/trade/ipad.webp"><img src="app/09-account/trade/ipad.webp" width="240" alt="구매와 판매 iPad"></a> | <a href="app/09-account/trade/mac.webp"><img src="app/09-account/trade/mac.webp" width="250" alt="구매와 판매 Mac"></a> |
| **친구 초대**<br>`invite` | <a href="app/09-account/invite/iphone.webp"><img src="app/09-account/invite/iphone.webp" width="120" alt="친구 초대 iPhone"></a> | <a href="app/09-account/invite/ipad.webp"><img src="app/09-account/invite/ipad.webp" width="240" alt="친구 초대 iPad"></a> | <a href="app/09-account/invite/mac.webp"><img src="app/09-account/invite/mac.webp" width="250" alt="친구 초대 Mac"></a> |
| **소식 받기**<br>`news` | <a href="app/09-account/news/iphone.webp"><img src="app/09-account/news/iphone.webp" width="120" alt="소식 받기 iPhone"></a> | <a href="app/09-account/news/ipad.webp"><img src="app/09-account/news/ipad.webp" width="240" alt="소식 받기 iPad"></a> | <a href="app/09-account/news/mac.webp"><img src="app/09-account/news/mac.webp" width="250" alt="소식 받기 Mac"></a> |
| **계정 삭제**<br>`account-delete` | <a href="app/09-account/account-delete/iphone.webp"><img src="app/09-account/account-delete/iphone.webp" width="120" alt="계정 삭제 iPhone"></a> | <a href="app/09-account/account-delete/ipad.webp"><img src="app/09-account/account-delete/ipad.webp" width="240" alt="계정 삭제 iPad"></a> | <a href="app/09-account/account-delete/mac.webp"><img src="app/09-account/account-delete/mac.webp" width="250" alt="계정 삭제 Mac"></a> |
| **요금제 고르기**<br>`paywall` | <a href="app/09-account/paywall/iphone.webp"><img src="app/09-account/paywall/iphone.webp" width="120" alt="요금제 고르기 iPhone"></a> | <a href="app/09-account/paywall/ipad.webp"><img src="app/09-account/paywall/ipad.webp" width="240" alt="요금제 고르기 iPad"></a> | <a href="app/09-account/paywall/mac.webp"><img src="app/09-account/paywall/mac.webp" width="250" alt="요금제 고르기 Mac"></a> |
| **설정: 요금제**<br>`plan` | <a href="app/09-account/plan/iphone.webp"><img src="app/09-account/plan/iphone.webp" width="120" alt="설정: 요금제 iPhone"></a> | <a href="app/09-account/plan/ipad.webp"><img src="app/09-account/plan/ipad.webp" width="240" alt="설정: 요금제 iPad"></a> | <a href="app/09-account/plan/mac.webp"><img src="app/09-account/plan/mac.webp" width="250" alt="설정: 요금제 Mac"></a> |
| **설정: 요금제 (무료)**<br>`plan-free` | <a href="app/09-account/plan-free/iphone.webp"><img src="app/09-account/plan-free/iphone.webp" width="120" alt="설정: 요금제 (무료) iPhone"></a> | <a href="app/09-account/plan-free/ipad.webp"><img src="app/09-account/plan-free/ipad.webp" width="240" alt="설정: 요금제 (무료) iPad"></a> | <a href="app/09-account/plan-free/mac.webp"><img src="app/09-account/plan-free/mac.webp" width="250" alt="설정: 요금제 (무료) Mac"></a> |
<!-- /screens -->
