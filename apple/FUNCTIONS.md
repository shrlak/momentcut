# Functions

Every function of the website, 878 in all, and where it is in this app. The name is the one people see on the website. The place names the section and the page of the app; "automatic" means that nobody has to press anything.

States:

- **tested**: the code is there, and the tests of `MomentKit` run it. What only an iPhone, iPad or Mac can do (camera, Photos, App Store, printing, connections) is tested with a stand-in.
- **written**: the code is there, but no test runs it.
- **next**: not written yet. A note says which part of it is ready. "Only a view" is a button or a layout without function code; it comes with the screen.
- **left out**: the app does not need it. The note says why.

The screens are not counted here: a function is "tested" as soon as its code is, even if its screen does not exist yet.

`Type.one/two` stands for `Type.one` and `Type.two`. All types are in `MomentKit/Sources`; the line "Code" under each heading names the folders. Change the row when you write, move or remove a function.

| Area | tested | written | next | left out | All |
|---|---|---|---|---|---|
| [Shooting and decorating](#shooting-and-decorating) | 125 | 1 | 0 | 4 | 130 |
| [Photo tools](#photo-tools) | 88 | 1 | 0 | 0 | 89 |
| [Frames and market](#frames-and-market) | 149 | 2 | 0 | 1 | 152 |
| [Messages, gifts, time capsules, albums, cards](#messages-gifts-time-capsules-albums-cards) | 88 | 6 | 0 | 1 | 95 |
| [Together with friends](#together-with-friends) | 115 | 1 | 0 | 1 | 117 |
| [Events](#events) | 81 | 1 | 0 | 0 | 82 |
| [Account, plans, Moments](#account-plans-moments) | 69 | 1 | 0 | 12 | 82 |
| [App shell, gallery, settings](#app-shell-gallery-settings) | 114 | 4 | 0 | 13 | 131 |
| **All** | 829 | 17 | 0 | 32 | 878 |

## Shooting and decorating

Code: MomentFeatures/Shoot, MomentFeatures/Edit, MomentServices/Shoot

| Function | Name | Place in the app | Swift | State |
|---|---|---|---|---|
| shoot-edit-loading | 불러오는 화면 |  |  | left out. Nothing is downloaded at the start. |
| shoot-edit-edition | 네컷 종류 고르기 | 촬영 홈, 일반 / 생일 | `HomeModel.choose/edition` | tested |
| shoot-edit-edition-change | 네컷 종류 바꾸기 | 촬영 홈 | `HomeModel.choose` | tested |
| shoot-edit-edition-design-memory | 종류마다 꾸민 모양 기억하기 | automatic | `FrameMemory.save/frame`, `ShootSession.open` | tested |
| shoot-edit-default-text-language | 기본 문구가 앱 언어를 따라가기 | 설정 › 언어 | `ShootSession.languageChanged`, `FrameMemory.frame` | tested |
| shoot-edit-start | 프레임 고르고 시작하기 | 촬영 홈 | `ShootModel.start` | tested |
| shoot-edit-home-button | 홈으로 | 카메라 to 완성 | `AppModel.goHome` | tested |
| shoot-edit-home-logo | 로고 눌러 처음으로 | 카메라 to 완성 | `AppModel.goHome` | tested |
| shoot-edit-full-screen | 전체 화면 |  |  | left out. The app is full screen on iPhone and iPad; on the Mac the window has the button. |
| shoot-edit-return-last-screen | 촬영으로 돌아오면 하던 화면 이어 가기 | 촬영 | `ShootModel.returned/place` | tested |
| shoot-edit-leave-confirm | 나가기 전에 물어보기 | 카메라 to 완성 | `AppModel.goHome`, `ShootModel.retakeAll` | tested |
| shoot-edit-close-guard | 창을 닫기 전에 물어보기 | Mac | `AppModel.mayQuit`, `ShootModel.keepForLater` | tested |
| shoot-edit-frame-pick | 프레임 고르기 | 촬영 홈 | `HomeModel.choices/shown/move/choose/tile` | tested |
| shoot-edit-frame-locked | 잠긴 프레임 열기 | 촬영 홈 | `HomeModel.choose`, `Plans.isLocked` | tested |
| shoot-edit-count | 사진 수 고르기 | 촬영 홈 | `HomeModel.count/choose`, `ShootSession.use` | tested |
| shoot-edit-shape | 모양 고르기 | 촬영 홈 | `HomeModel.shapes/choose`, `ShootSession.use` | tested |
| shoot-edit-frame-preview | 큰 미리 보기 | 촬영 홈 | `HomeModel.picture` | tested |
| shoot-edit-shoot-with-frame | 이 프레임으로 촬영하기 | 촬영 홈 | `ShootModel.start` | tested |
| shoot-edit-frame-enter-key | Enter로 촬영 화면 가기 | 촬영 홈 | `ShootModel.perform` | tested |
| shoot-edit-my-frames-row | 내 프레임에서 고르기 | 촬영 홈 | `HomeModel.mine` | tested |
| shoot-edit-camera | 카메라 열기 | 카메라 | `CameraModel.open`, `CameraDevice.start` | tested |
| shoot-edit-camera-error | 카메라를 켜지 못했을 때 안내 | 카메라 | `CameraModel.problemTitle/problemText` | tested |
| shoot-edit-camera-retry | 카메라 다시 시도 | 카메라 | `CameraModel.solveProblem` | tested |
| shoot-edit-demo-camera | 카메라 없이 체험해 보기 | 카메라 | `CameraModel.openDemo` | tested |
| shoot-edit-camera-choose | 다른 카메라 고르기 | 카메라 › 옵션 | `CameraModel.cameras/showsCameras/flip/choose` | tested |
| shoot-edit-timer | 타이머 고르기 | 카메라, 설정 › 촬영 | `CameraModel.timer/choose` | tested |
| shoot-edit-manual-mode | 수동으로 한 장씩 찍기 | 카메라 | `CameraModel.isWaiting/tapPicture` | tested |
| shoot-edit-live-filter | 미리 보는 필터 | 카메라 | `CameraModel.filter/moveFilter` | tested |
| shoot-edit-mirror | 거울처럼 좌우반전 | 카메라 › 옵션, 설정 › 촬영 | `CameraModel.mirrors` | tested |
| shoot-edit-guide | 구도 안내선 | 카메라 › 옵션, 설정 › 촬영 | `CameraModel.showsFaceGuide` | tested |
| shoot-edit-sound | 카운트다운 소리 | 카메라 › 옵션, 설정 › 소리와 진동 | `SoundDevice.beep`, `Preferences.values` | tested |
| shoot-edit-options-sheet | 촬영 옵션 펼치기 | 카메라 › 옵션 | `CameraModel.isCovered` | tested. The sheet itself is a view. |
| shoot-edit-options-to-settings | 촬영 옵션 더 보기 |  |  | left out. Not needed: the options sheet has all options. |
| shoot-edit-settings-start | 이 설정으로 촬영하기 | 촬영 홈 | `ShootModel.start` | tested |
| shoot-edit-camera-change-frame | 촬영 화면에서 프레임 바꾸기 | 촬영 홈 | `HomeView` | written. × goes back to 촬영, where every frame is; the shots stay until a new shoot starts. |
| shoot-edit-live-strip | 찍히는 대로 채워지는 네컷 | 카메라 | `CameraModel.strip` | tested |
| shoot-edit-thumbs | 찍은 사진 줄 | 카메라 | `CameraModel.places` | tested |
| shoot-edit-shoot | 촬영 시작 | 카메라 | `CameraModel.press` | tested |
| shoot-edit-countdown | 숫자 세기 | 카메라 | `CameraModel.shutter/label` | tested |
| shoot-edit-flash | 번쩍임과 찰칵 | 카메라 | `CameraModel.flashes`, `SoundDevice.shutter` | tested |
| shoot-edit-haptic | 찍을 때 진동 | 카메라 | `SystemDevice.tap` | tested |
| shoot-edit-tap-to-start | 화면을 눌러 찍기 | 카메라 | `CameraModel.tapPicture` | tested |
| shoot-edit-key-space | Space로 찍기 | 카메라 | `CameraModel.space` | tested |
| shoot-edit-key-esc-stop | Esc로 촬영 멈추기 | 카메라 | `CameraModel.stop` | tested |
| shoot-edit-session-video | 촬영 영상 찍기 | automatic | `CameraDevice.startVideo/finishVideo`, `ShootSession.setVideo` | tested |
| shoot-edit-retake-one | 한 장만 다시 찍기 | 고르기 | `PickModel.retake`, `ShootModel.retake`, `CameraModel.cancelRetake` | tested |
| shoot-edit-pick | 사진 고르기 | 고르기 | `PickModel.toggle/photos/strip` | tested |
| shoot-edit-pick-keyboard | 키보드로 사진 고르기 | 고르기 | `PickModel.toggle` | tested. The keyboard is the job of the system's focus. |
| shoot-edit-pick-first | 앞의 장수만큼 고르기 | 고르기 | `PickModel.chooseFirst` | tested |
| shoot-edit-pick-random | 랜덤으로 고르기 | 고르기 | `PickModel.chooseRandom` | tested |
| shoot-edit-pick-clear | 선택 지우기 | 고르기 | `PickModel.clear` | tested |
| shoot-edit-retake-all | 전부 다시 찍기 | 고르기 | `PickModel.retakeAll`, `ShootModel.retakeAll` | tested |
| shoot-edit-go-edit | 꾸미러 가기 | 고르기 | `PickModel.goOn/canGoOn`, `ShootModel.openEditor` | tested |
| shoot-edit-go-edit-enter | Enter로 꾸미러 가기 | 고르기 | `ShootModel.perform` | tested |
| shoot-edit-editor-canvas | 꾸미는 화면 | 꾸미기 | `EditModel.picture/layout/tap/startDrag` | tested |
| shoot-edit-tabs | 꾸미기 탭 바꾸기 | 꾸미기 | `EditModel.tool/framePart/photoPart/stickerPart` | tested. Five tools: 프레임, 사진, 글자, 스티커, 낙서. |
| shoot-edit-edit-count | 꾸미면서 사진 수 바꾸기 | 꾸미기 › 프레임 | `EditModel.choose`, `ShootSession.use` | tested. With too few photos it asks and takes only the missing ones. |
| shoot-edit-edit-shape | 꾸미면서 모양 바꾸기 | 꾸미기 › 프레임 | `EditModel.choose`, `ShootSession.use` | tested |
| shoot-edit-edit-frame | 꾸미면서 프레임 바꾸기 | 꾸미기 › 프레임 | `EditModel.choose/theme/saveFrame`, `HomeModel.choose` | tested |
| shoot-edit-background | 배경 고르기 | 꾸미기 › 프레임 › 배경 | `EditModel.backgrounds/choose/tile` | tested |
| shoot-edit-background-color | 단색 배경 | 꾸미기 › 프레임 › 배경 | `EditModel.paper/papers/pattern/choose` | tested |
| shoot-edit-background-photo | 내 사진을 배경으로 | 꾸미기 › 프레임 › 배경 | `EditModel.useBackground/usesOwnBackground` | tested |
| shoot-edit-deco-top | 위쪽 장식 | 꾸미기 › 프레임 › 장식 | `EditModel.topDecorations/toggle` | tested |
| shoot-edit-deco-corner | 사진 모서리 장식 | 꾸미기 › 프레임 › 장식 | `EditModel.corners/choose` | tested |
| shoot-edit-deco-bottom | 아래쪽 장식 | 꾸미기 › 프레임 › 장식 | `EditModel.bottoms/choose` | tested |
| shoot-edit-border | 사진 테두리 | 꾸미기 › 프레임 › 장식 | `EditModel.borders/choose/hasRoundPhotos` | tested |
| shoot-edit-border-color | 테두리 색 | 꾸미기 › 프레임 › 장식 | `EditModel.borderColor` | tested |
| shoot-edit-reset | 꾸미기 초기화 | 꾸미기 | `EditModel.reset` | tested. Can be undone. |
| shoot-edit-birthday | 생일 주인공 이름과 나이 | 꾸미기 › 글자 | `EditModel.birthdayName/birthdayAge` | tested |
| shoot-edit-title | 큰 제목 쓰기 | 꾸미기 › 글자 | `EditModel.title` | tested |
| shoot-edit-title-font | 제목 글꼴 고르기 | 꾸미기 › 글자 | `EditModel.fonts/choose` | tested |
| shoot-edit-message | 작은 문구 쓰기 | 꾸미기 › 글자 | `EditModel.message` | tested |
| shoot-edit-title-color | 제목 색 | 꾸미기 › 글자 | `EditModel.titleColor` | tested |
| shoot-edit-text-color | 문구 색 | 꾸미기 › 글자 | `EditModel.textColor` | tested |
| shoot-edit-date | 날짜 넣기 | 꾸미기 › 글자 | `EditModel.showsDate` | tested |
| shoot-edit-date-format | 날짜 모양 고르기 | 꾸미기 › 글자 | `EditModel.dateFormats/choose` | tested |
| shoot-edit-brand-line | 맨 아래 작은 글씨 | 꾸미기 › 글자 | `EditModel.showsBrand/brand` | tested |
| shoot-edit-filter | 필터 바꾸기 | 꾸미기 › 사진 | `EditModel.filters/choose/tile` | tested |
| shoot-edit-swap-order | 사진 순서 바꾸기 | 꾸미기 › 사진 | `EditModel.swapPhotos/movePhoto` | tested |
| shoot-edit-reselect | 다른 사진으로 다시 고르기 | 꾸미기 › 사진 | `EditModel.chooseAgain/replacePhoto/spareShots` | tested |
| shoot-edit-sticker-art | 그림 스티커 붙이기 | 꾸미기 › 스티커 | `EditModel.stickerArt/add/tile` | tested |
| shoot-edit-sticker-emoji | 이모지 스티커 붙이기 | 꾸미기 › 스티커 | `EditModel.stickerEmoji/add` | tested |
| shoot-edit-sticker-text | 글자 스티커 붙이기 | 꾸미기 › 스티커 | `EditModel.add` | tested |
| shoot-edit-sticker-text-enter | Enter로 글자 스티커 붙이기 | 꾸미기 › 스티커 | `EditModel.add` | tested. The key belongs to the text field. |
| shoot-edit-sticker-locked | 잠긴 스티커 열기 | 꾸미기 › 스티커 | `EditModel.add` | tested |
| shoot-edit-sticker-select | 스티커 고르기 | 꾸미기 | `EditModel.tap/sticker/box` | tested |
| shoot-edit-sticker-drag | 스티커 옮기기 | 꾸미기 | `EditModel.startDrag/drag/endStep` | tested |
| shoot-edit-sticker-wheel-size | 휠로 스티커 크기 바꾸기 | 꾸미기 | `EditModel.wheel/startTransform/transform` | tested. Also with two fingers. |
| shoot-edit-sticker-wheel-rotate | Shift와 휠로 스티커 돌리기 | 꾸미기 | `EditModel.wheel/startTransform/transform` | tested. Also with two fingers. |
| shoot-edit-sticker-smaller | 스티커 작게 | 꾸미기 › 스티커 | `EditModel.shrink` | tested |
| shoot-edit-sticker-bigger | 스티커 크게 | 꾸미기 › 스티커 | `EditModel.enlarge` | tested |
| shoot-edit-sticker-rotate-left | 스티커 왼쪽으로 돌리기 | 꾸미기 › 스티커 | `EditModel.turn` | tested |
| shoot-edit-sticker-rotate-right | 스티커 오른쪽으로 돌리기 | 꾸미기 › 스티커 | `EditModel.turn` | tested |
| shoot-edit-sticker-front | 스티커 맨 앞으로 | 꾸미기 › 스티커 | `EditModel.bringToFront` | tested |
| shoot-edit-sticker-duplicate | 스티커 복제 | 꾸미기 › 스티커 | `EditModel.duplicateSticker` | tested |
| shoot-edit-sticker-delete | 스티커 지우기 | 꾸미기 › 스티커 | `EditModel.deleteSticker` | tested |
| shoot-edit-sticker-clear | 스티커 모두 지우기 | 꾸미기 › 스티커 | `EditModel.clearStickers` | tested |
| shoot-edit-key-arrows | 방향키로 스티커 옮기기 | 꾸미기 | `EditModel.perform/nudge` | tested |
| shoot-edit-key-delete | Delete로 스티커 지우기 | 꾸미기 | `EditModel.perform/deleteSticker` | tested |
| shoot-edit-key-esc-deselect | Esc로 고른 스티커 놓기 | 꾸미기 | `EditModel.perform` | tested |
| shoot-edit-undo | 되돌리기 | 꾸미기 | `EditModel.undo/redo/perform` | tested. One history over all tools, 100 steps. |
| shoot-edit-save | 사진 저장하기 | 완성 | `FinishModel.save/format`, `PhotoSaver.save` | tested |
| shoot-edit-save-jpg | JPG로 저장 | 완성 | `FinishModel.save/format` | tested |
| shoot-edit-save-format | 기본 저장 형식 | 설정 › 사진과 저장 | `Preferences.values` | tested |
| shoot-edit-key-save | Ctrl+S로 저장 | 완성 | `FinishModel.perform/save` | tested |
| shoot-edit-auto-gallery | 갤러리에 자동으로 담기 | automatic | `GalleryKeeper.used/keep` | tested. The calls from 완성 come with it. |
| shoot-edit-save-video | 촬영 영상 저장 | 완성 | `FinishModel.saveFilm/filmReason/includesFilm` | tested |
| shoot-edit-copy | 복사하기 | 완성 | `FinishModel.copy`, `PasteboardDevice.copy` | tested |
| shoot-edit-print | 인쇄하기 | 완성 | `StripPrintModel.print` | tested. The button comes with 완성. |
| shoot-edit-save-raw | 원본 사진 저장 | 완성 | `FinishModel.saveOriginals/canSaveOriginals` | tested |
| shoot-edit-more-menu | 저장과 공유 더 보기 | 완성 | `FinishModel.extras/open` | tested. Row "더 만들기". |
| shoot-edit-watermark | 워터마크 | finished picture | `Plans.showsWatermark` | tested. The engine draws it. |
| shoot-edit-watermark-remove | 워터마크 없애기 | 완성 | `Plans.require` | tested. The button comes with 완성. |
| shoot-edit-start-over | 처음부터 다시 | 완성 | `FinishModel.startOver/saveAndStartOver/startOverWithoutSaving` | tested |
| shoot-edit-qr-send | QR로 핸드폰에 받기 | 완성 | `QRSendModel.open` | tested. The button comes with 완성. |
| shoot-edit-qr-many | 여러 핸드폰이 받기 | QR로 보내기 | `QRSendModel.open` | tested |
| shoot-edit-qr-close | QR 창 닫기 | QR로 보내기 | `QRSendModel.close/end` | tested |
| shoot-edit-receive | 핸드폰에서 사진 받기 | link ?get= | `ReceiveModel.open` | tested |
| shoot-edit-receive-save | 받은 사진을 사진 앱에 저장 | 사진 받기 | `ReceiveModel.save` | tested |
| shoot-edit-receive-save-video | 받은 영상을 사진 앱에 저장 | 사진 받기 | `ReceiveModel.save/canSaveToPhotos` | tested |
| shoot-edit-receive-save-gif | 받은 움직이는 네컷 저장 | 사진 받기 | `ReceiveModel.save/kind` | tested |
| shoot-edit-receive-file | 파일로 받기 | 사진 받기 | `ReceiveModel.save` | tested |
| shoot-edit-receive-long-press | 길게 눌러 저장 |  |  | left out. Web only: the app has the button. |
| shoot-edit-receive-retry | 받기 다시 시도하기 | 사진 받기 | `ReceiveModel.retry` | tested |
| shoot-edit-music | 프레임에 맞는 음악 | automatic | `AmbienceModel.song` | tested |
| shoot-edit-music-follow | 프레임을 바꾸면 음악도 바뀌기 | automatic | `AmbienceModel.show/song` | tested |
| shoot-edit-tint | 화면 색이 프레임을 따라가기 | 촬영 to 완성 | `AmbienceModel.show/colors` | tested |
| shoot-edit-particles | 흩날리는 눈과 꽃가루 | 촬영 홈 | `AmbienceModel.particles` | tested |
| shoot-edit-prefs | 촬영 옵션 기억하기 | automatic | `Preferences.values`, `FrameMemory.save` | tested |
| shoot-edit-toast | 짧은 안내 말 | everywhere | `Announcements.say` | tested |

## Photo tools

Code: MomentFeatures/Edit, MomentFeatures/Shoot, MomentServices/Edit, drawing in MomentEngine/PhotoTools and MomentEngine/Makers

| Function | Name | Place in the app | Swift | State |
|---|---|---|---|---|
| photo-tools-motion-toggle | 움직이는 네컷 켜고 끄기 | 카메라 › 옵션, 설정 › 촬영 | `SettingsModel.switches`, `Preferences.values` | tested |
| photo-tools-motion-record | 컷마다 앞뒤 2초 같이 찍기 | automatic | `ShootSession.clips`, `MotionRecorder.tick/shutter/clips` | tested |
| photo-tools-motion-open | 움직이는 네컷 만들기 열기 | 완성 › 더 만들기 | `FinishModel.open`, `MotionModel.open` | tested |
| photo-tools-motion-unavailable | 만들 수 없는 이유 보기 | 움직이는 네컷 | `MotionModel.reason` | tested |
| photo-tools-motion-play | 움직임 멈추기와 다시 보기 | 움직이는 네컷 | `MotionModel.togglePlaying/picture` | tested |
| photo-tools-motion-gif | 움직이는 네컷 GIF로 저장 | 움직이는 네컷 | `MotionModel.saveGif`, `MotionStrip.makeGif` | tested. Tests use a stand-in for the encoder in the app; the engine comparison checks the encoder. |
| photo-tools-motion-video | 라이브 영상으로 저장 | 움직이는 네컷 | `MotionModel.saveFilm`, `VideoWriter.write` | tested |
| photo-tools-motion-qr | 움직이는 네컷을 QR로 받기 | 움직이는 네컷 | `FinishModel.openQR` | tested |
| photo-tools-motion-in-qr | 만든 GIF와 영상이 QR 전송에 같이 담기기 | automatic | `FinishModel.filesToSend` | tested |
| photo-tools-motion-close | 만드는 중에 닫아서 취소하기 | 움직이는 네컷 | `MotionModel.close`, `FileMaker.cancel` | tested |
| photo-tools-camera-options-summary | 카메라에서 촬영 옵션 요약 보기 | 카메라 | `CameraModel.summary` | tested |
| photo-tools-more-open | 더 만들기 목록 열기 | 완성 › 더 만들기 | `FinishModel.extras/open` | tested |
| photo-tools-more-disabled | 지금 쓸 수 없는 이유 알려 주기 | 완성 › 더 만들기 | `FinishModel.reason/open` | tested |
| photo-tools-flipbook-open | 플립북 만들기 | 완성 › 더 만들기 | `FlipbookModel.open` | tested |
| photo-tools-flipbook-play | 플립북 넘겨 보기 | 플립북 | `FlipbookModel.togglePlaying/scene` | tested |
| photo-tools-flipbook-video | 플립북 영상으로 저장 | 플립북 | `FlipbookModel.saveFilm` | tested |
| photo-tools-flipbook-gif | 플립북 GIF로 저장 | 플립북 | `FlipbookModel.saveGif` | tested |
| photo-tools-flipbook-in-qr | 플립북이 QR 전송에 같이 담기기 | automatic | `FinishModel.filesToSend` | tested |
| photo-tools-doodle-draw | 사진 위에 낙서하기 | 꾸미기 › 낙서 | `EditModel.startStroke/moveStroke/endStroke/doodle` | tested |
| photo-tools-doodle-pen | 펜 | 꾸미기 › 낙서 | `EditModel.doodleTool` | tested |
| photo-tools-doodle-brush | 붓 | 꾸미기 › 낙서 | `EditModel.doodleTool` | tested |
| photo-tools-doodle-highlighter | 형광펜 | 꾸미기 › 낙서 | `EditModel.doodleTool` | tested |
| photo-tools-doodle-eraser | 지우개 | 꾸미기 › 낙서 | `EditModel.doodleTool` | tested |
| photo-tools-doodle-color | 낙서 색 고르기 | 꾸미기 › 낙서 | `EditModel.doodleColor` | tested |
| photo-tools-doodle-custom-color | 다른 색 고르기 | 꾸미기 › 낙서 | `EditModel.doodleColor` | tested |
| photo-tools-doodle-size | 굵기 고르기 | 꾸미기 › 낙서 | `EditModel.doodleWidth` | tested |
| photo-tools-doodle-undo | 낙서 되돌리기 | 꾸미기 › 낙서 | `EditModel.undo` | tested |
| photo-tools-doodle-redo | 낙서 다시 하기 | 꾸미기 › 낙서 | `EditModel.redo` | tested |
| photo-tools-doodle-clear | 낙서 모두 지우기 | 꾸미기 › 낙서 | `EditModel.clearDoodle` | tested |
| photo-tools-doodle-shortcuts | 낙서 단축키 | 꾸미기 › 낙서 | `EditModel.perform` | tested |
| photo-tools-doodle-done | 그리기 끝 | 꾸미기 › 낙서 | `EditModel.finishDrawing` | tested |
| photo-tools-doodle-palm | 손바닥과 두 손가락 무시하기 | 꾸미기 › 낙서 | `EditModel.startStroke/endStroke` | tested |
| photo-tools-doodle-marker | 낙서가 있다는 표시 | 꾸미기 › 낙서 | `EditModel.doodleLabel/hasDoodle` | tested |
| photo-tools-doodle-layout-fit | 모양을 바꿔도 낙서 유지하기 | automatic | `EditModel.doodle`, `DoodleLayer.draw` | tested |
| photo-tools-filter | 사진 필터 고르기 | 카메라, 꾸미기 › 사진 | `CameraModel.filters/choose` | tested. In 꾸미기: next. |
| photo-tools-skin | 피부 보정 | 꾸미기 › 사진 › 보정 | `EditModel.skin` | tested |
| photo-tools-brightness | 밝기 | 꾸미기 › 사진 › 보정 | `EditModel.brightness` | tested |
| photo-tools-contrast | 대비 | 꾸미기 › 사진 › 보정 | `EditModel.contrast` | tested |
| photo-tools-adjust-reset | 보정 처음으로 | 꾸미기 › 사진 › 보정 | `EditModel.resetAdjust/isAdjusted` | tested |
| photo-tools-bg-target | 배경을 바꿀 사진 고르기 | 꾸미기 › 사진 › 배경 바꾸기 | `EditModel.selectedPhoto/name` | tested |
| photo-tools-bg-blur | 배경 흐리게 | 꾸미기 › 사진 › 배경 바꾸기 | `EditModel.choose` | tested |
| photo-tools-bg-scene | 그림 배경으로 바꾸기 | 꾸미기 › 사진 › 배경 바꾸기 | `EditModel.photoBackgrounds/choose` | tested |
| photo-tools-bg-upload | 내 사진을 배경으로 쓰기 | 꾸미기 › 사진 › 배경 바꾸기 | `EditModel.choose/usesBackdrop` | tested |
| photo-tools-bg-restore | 원래 배경으로 돌리기 | 꾸미기 › 사진 › 배경 바꾸기 | `EditModel.choose` | tested |
| photo-tools-bg-prepare | 배경 바꾸기 준비 상태 보기 | 꾸미기 › 사진 › 배경 바꾸기 | `EditModel.backgroundStatus`, `PersonMaskDevice.mask` | tested. Nothing is downloaded; it only says that it is looking for people. |
| photo-tools-fx-in-motion | 보정과 배경을 움직이는 네컷에도 넣기 | automatic | `MakingParts.clipMasks/retouch` | tested |
| photo-tools-pose-toggle | 포즈 가이드 켜고 끄기 | 카메라 › 옵션, 설정 › 촬영 | `PoseModel.help`, `SettingsModel.name` | tested. One choice with 미션. |
| photo-tools-pose-card | 카운트다운 동안 포즈 보여 주기 | 카메라 | `PoseModel.card` | tested |
| photo-tools-pose-order | 포즈 순서 정하기 | 카메라 › 옵션 › 포즈 | `PoseModel.order` | tested |
| photo-tools-pose-list | 포즈 미리 보기 | 카메라 › 옵션 › 포즈 | `PoseModel.poses` | tested |
| photo-tools-mission-toggle | 포즈 미션 켜고 끄기 | 카메라 › 옵션, 설정 › 촬영 | `PoseModel.help`, `SettingsModel.name` | tested. One choice with 따라 하기. |
| photo-tools-mission-start | 함께에서 포즈 미션 시작하기 | 함께 › 포즈 미션 | `ShootModel.startMissions` | tested |
| photo-tools-mission-card | 컷마다 미션 보여 주기 | 카메라 | `PoseModel.card` | tested |
| photo-tools-mission-list | 미션 목록 보기 | 함께 › 포즈 미션, 카메라 › 옵션 › 포즈 | `PoseModel.missions` | tested |
| photo-tools-mission-score | 미션 성공 표시하고 점수 보기 | 완성 | `PoseModel.results/toggle/score/cheer` | tested. The box comes with 완성. |
| photo-tools-mission-names | 사진에 미션 이름 넣기 | 완성 | `PoseModel.showsNames/layer` | tested. The switch comes with 완성. |
| photo-tools-hand-toggle | 손짓 셔터 켜고 끄기 | 카메라 › 옵션, 설정 › 촬영 | `SettingsModel.switches`, `HandsFreeModel.hasHand` | tested |
| photo-tools-hand-shutter | 브이나 손바닥으로 찍기 | 카메라 | `HandsFreeModel.update`, `HandDevice.start`, `SignHold.feed` | tested |
| photo-tools-voice-toggle | 김치 셔터 켜고 끄기 | 카메라 › 옵션, 설정 › 촬영 | `SettingsModel.switches`, `HandsFreeModel.hasVoice` | tested |
| photo-tools-voice-shutter | 김치라고 말해서 찍기 | 카메라 | `HandsFreeModel.update`, `VoiceDevice.start` | tested |
| photo-tools-gesture-chip | 동작 셔터 안내 보기 | 카메라 | `HandsFreeModel.hint` | tested |
| photo-tools-tilt-open | 입체 보기 열기 | 완성 › 더 만들기 | `TiltModel.open/draw` | tested |
| photo-tools-tilt-sensor | 폰을 기울여서 보기 | 입체 보기 | `TiltModel.useSensor/sensor`, `MotionSensor.start` | tested |
| photo-tools-tilt-center | 기울기 가운데 맞추기 | 입체 보기 | `TiltModel.recenter` | tested |
| photo-tools-tilt-drag | 손가락이나 마우스로 움직여 보기 | 입체 보기 | `TiltModel.point/pointLeft/step` | tested |
| photo-tools-tilt-save | 입체 영상 저장 | 입체 보기 | `TiltModel.saveFilm` | tested |
| photo-tools-outfit-open | 옷 색 맞춤 열기 | 꾸미기 or 완성 | `FinishModel.open`, `OutfitModel.open` | tested |
| photo-tools-outfit-colors | 찍힌 옷 색 보기 | 옷 색 맞춤 | `OutfitModel.state` | tested |
| photo-tools-outfit-apply | 추천 색 적용하기 | 옷 색 맞춤 | `OutfitModel.apply/preview` | tested |
| photo-tools-outfit-undo | 원래 프레임 색으로 돌리기 | 옷 색 맞춤 | `OutfitModel.restore/canRestore` | tested |
| photo-tools-stamp-toggle | 날짜·날씨 도장 찍기 | 꾸미기 › 글자 › 날짜 | `StampModel.isOn`, `EditModel.stamp` | tested |
| photo-tools-stamp-settings | 설정에서 도장 바꾸기 | 설정 › 사진과 저장 | `AppModel.stamp`, `StampModel.summary` | tested |
| photo-tools-stamp-preview | 도장 미리 보기 | 날짜·날씨 도장 | `StampModel.preview` | tested |
| photo-tools-stamp-mode | 직접 입력과 내 위치 고르기 | 날짜·날씨 도장 | `StampModel.usesPlace` | tested |
| photo-tools-stamp-city | 도시 이름 적기 | 날짜·날씨 도장 | `StampModel.city` | tested |
| photo-tools-stamp-temp | 기온 적기 | 날짜·날씨 도장 | `StampModel.temperature/setTemperature` | tested |
| photo-tools-stamp-weather | 날씨 그림 고르기 | 날짜·날씨 도장 | `StampModel.sky/skies/name` | tested |
| photo-tools-stamp-locate | 위치로 도시와 날씨 가져오기 | 날짜·날씨 도장 | `StampModel.locate/search`, `LocationDevice.place` | tested |
| photo-tools-stamp-items | 도장에 넣을 것 고르기 | 날짜·날씨 도장 | `StampModel.showsDate/showsCity/showsWeather` | tested |
| photo-tools-stamp-position | 도장 위치 고르기 | 날짜·날씨 도장 | `StampModel.place/places` | tested |
| photo-tools-pet-open | 반려동물과 찍기 열기 | 함께 › 반려동물과 찍기, 카메라 › 옵션 | `PetModel.note/timing` | tested |
| photo-tools-pet-toggle | 반려동물 모드 켜고 끄기 | 카메라 › 옵션, 설정 › 촬영 | `PetModel.isOn` | tested |
| photo-tools-pet-cue | 찍기 직전에 소리로 시선 끌기 | 카메라 | `PetModel.cue`, `SoundDevice.call` | tested |
| photo-tools-pet-sound | 부르는 소리 고르기 | 반려동물과 찍기 | `PetModel.choose/sound` | tested |
| photo-tools-pet-volume | 소리 크기 맞추기 | 반려동물과 찍기 | `PetModel.volume` | tested |
| photo-tools-pet-test | 소리 들어 보기 | 반려동물과 찍기 | `PetModel.test` | tested |
| photo-tools-pet-frames | 반려동물 프레임 넣기 | 반려동물과 찍기 | `PetModel.addFrames` | tested |
| photo-tools-pet-stickers | 반려동물 스티커 붙이기 | 꾸미기 › 스티커 | `PetModel.showsStickers` | tested. The row of stickers comes with 꾸미기. |
| photo-tools-pet-go | 촬영하러 가기 | 반려동물과 찍기 | `CameraView` | written. 반려동물 시선 끌기 is one of the 촬영 옵션, so nobody has to go anywhere. |

## Frames and market

Code: MomentFeatures/Market, MomentFeatures/Studio, MomentServices/Market, drawing in MomentEngine/Studio

| Function | Name | Place in the app | Swift | State |
|---|---|---|---|---|
| frames-switch | 내 프레임 / 프레임 마켓 바꾸기 | 프레임 | `FramesModel.show/section` | tested |
| frames-open-tab | 프레임 탭 열기 | 프레임 | `AppModel.select` | tested |
| frames-grid | 내 프레임 목록 | 프레임 › 내 프레임 | `FramesModel.cards/countText/preview` | tested |
| frames-in-use-badge | 다음 촬영에 쓰는 중 표시 | 내 프레임 | `FramesModel.cards` | tested |
| frames-price-hint | 남은 프레임 자리와 가격 안내 | 내 프레임 | `FramesModel.placeText/placesLeft` | tested |
| frames-grid-shape | 목록 미리보기 모양 바꾸기 | 내 프레임 | `FramesModel.shape/show` | tested |
| frames-new-from-theme | 지금 테마로 만들기 | 내 프레임 › + | `FramesModel.newFromCurrent/new` | tested |
| frames-new-blank | 빈 프레임에서 시작 | 내 프레임 › + | `FramesModel.newBlank`, `blankCfg` | tested |
| frames-draft-resume | 저장하지 않은 프레임 이어서 고치기 | 내 프레임 | `FramesModel.draftText/resumeDraft` | tested |
| frames-draft-discard | 저장하지 않은 프레임 버리기 | 내 프레임 | `FramesModel.discardDraft` | tested |
| frames-edit | 프레임 고치기 | 내 프레임 | `FramesModel.edit` | tested. Opens the studio (next). |
| frames-shoot | 이 프레임으로 찍기 | 내 프레임 | `FramesModel.use`, `ShootModel.use` | tested |
| frames-card-menu | 프레임 더 보기 메뉴 | 내 프레임 | `FramesView` | written. Press and hold, or right click. |
| frames-rename | 프레임 이름 바꾸기 | 내 프레임 | `FramesModel.rename` | tested |
| frames-duplicate | 프레임 복제 | 내 프레임 | `FramesModel.duplicate`, `FrameStore.duplicate` | tested |
| frames-delete | 프레임 지우기 | 내 프레임 | `FramesModel.delete`, `FrameStore.delete` | tested |
| frames-limit-20 | 내 프레임 20개 제한 | message | `FrameStore.isFull/limit`, `FramesModel.save` | tested |
| frames-delete-all | 저장한 프레임 모두 지우기 | 설정 › 저장 공간 | `SettingsModel.clearFrames`, `FrameStore.delete` | tested |
| frames-import-png | 프레임 PNG 불러오기 | 내 프레임 › + | `FramesModel.importFile`, `FramePNG.read` | tested |
| frames-import-same | 이미 있는 프레임 열기 | 내 프레임 › + | `FramesModel.importFile`, `FrameConfig.isSameDesign` | tested |
| frames-import-json | 프레임 파일(JSON) 불러오기 | 내 프레임 › + | `FramesModel.importFile`, `FramePNG.read` | tested |
| frames-import-picture | 보통 그림으로 새 프레임 만들기 | 내 프레임 › + | `FramesModel.importFile`, `closestLayout` | tested |
| frames-import-drop | 파일 끌어다 놓기 | 프레임, iPad and Mac | `FramesModel.importFile` | tested |
| frames-import-code | 공유 코드로 불러오기 | 내 프레임 › + | `FramesModel.importCode`, `ShareCode.read` | tested |
| frames-studio | 프레임 스튜디오 | 프레임 스튜디오 | `FramesModel.studio`, `StudioModel.start/maker` | tested |
| frames-tool-switch | 도구 고르기 | 프레임 스튜디오 | `StudioModel.tool/show/part` | tested |
| frames-tool-collapse | 도구 접기·펴기 | 프레임 만들기, the line above the tools | `StudioPage.handle` | written. Only a view. |
| frames-name | 프레임 이름 적기 | 프레임 스튜디오 | `StudioModel.rename/suggestedName` | tested |
| frames-status | 저장 상태 표시 | 프레임 스튜디오 | `StudioModel.status/statusText` | tested |
| frames-undo | 되돌리기 | 프레임 스튜디오 | `StudioModel.undo/canUndo` | tested |
| frames-redo | 다시 하기 | 프레임 스튜디오 | `StudioModel.redo/canRedo` | tested |
| frames-undo-keys | 되돌리기 단축키 | 프레임 스튜디오 | `StudioModel.perform` | tested. Ctrl+Y is left out; the website has it only on Windows. |
| frames-save | 프레임 저장 | 프레임 스튜디오 | `FramesModel.save` | tested. The button comes with the studio. |
| frames-save-applies | 쓰는 프레임을 고치면 바로 반영 | 프레임 스튜디오 | `FramesModel.save`, `LiveFrame.use` | tested. The button comes with the studio. |
| frames-save-as-new | 새 프레임으로 저장 | 프레임 스튜디오 | `FramesModel.saveAsNew` | tested. The button comes with the studio. |
| frames-leave | 나가기 전에 저장할지 묻기 | 프레임 스튜디오 | `StudioModel.mayClose/leaving/answer` | tested |
| frames-autosave | 만들던 프레임 자동 보관 | 프레임 스튜디오 | `FrameStore.saveDraft` | tested. The calls come with the studio. |
| frames-buy-place | 프레임 자리 구매 | plan window | `FramePlaces.buy`, `Plans.requireFramePlace`, `PlansModel.isFrameSale` | tested |
| frames-preview-shape | 미리보기 사진 수와 모양 | 프레임 스튜디오 | `StudioModel.show/shape` | tested |
| frames-preview-photos | 샘플 / 내 사진으로 보기 | 프레임 스튜디오 | `StudioModel.photos/hasOwnPhotos` | tested |
| frames-zoom-buttons | 확대·축소 | 프레임 스튜디오 | `StudioModel.zoomIn/zoomOut/zoomText` | tested |
| frames-zoom-fit | 화면에 맞추기 | 프레임 스튜디오 | `StudioModel.zoomToFit` | tested |
| frames-zoom-real | 실제 크기로 보기 | 프레임 스튜디오 | `StudioModel.zoomToReal` | tested |
| frames-zoom-pinch | 두 손가락으로 확대 | 프레임 스튜디오 | `StudioModel.pinch/pinchEnded` | tested |
| frames-zoom-wheel | Ctrl + 휠로 확대 | 프레임 스튜디오 | `StudioModel.wheel` | tested |
| frames-pan | 확대한 프레임 옮겨 보기 | 프레임 스튜디오 | `StudioModel.pan/offset` | tested |
| frames-select-canvas | 프레임에서 눌러 고르기 | 프레임 스튜디오 | `StudioModel.press/selectionBox` | tested |
| frames-drag | 끌어서 옮기기 | 프레임 스튜디오 | `StudioModel.drag/release` | tested |
| frames-nudge | 방향키로 조금씩 옮기기 | 프레임 스튜디오 | `StudioModel.perform` | tested |
| frames-delete-key | 키보드로 지우기 | 프레임 스튜디오 | `StudioModel.perform` | tested |
| frames-esc-key | Esc로 고르기 풀기 | 프레임 스튜디오 | `StudioModel.perform` | tested |
| frames-edition | 에디션 바꾸기 | 프레임 스튜디오 | `StudioModel.choose/edition` | tested |
| frames-theme | 테마 고르기 | 프레임 스튜디오 | `StudioModel.choose/themes` | tested |
| frames-plain | 기본 장식·글자 끄기 | 프레임 스튜디오 | `StudioModel.clearDecoration` | tested |
| frames-background | 배경 고르기 | 프레임 스튜디오 | `StudioModel.choose/backgrounds` | tested |
| frames-background-own | 배경 직접 만들기 | 프레임 스튜디오 | `StudioModel.choose/pattern/set` | tested |
| frames-colors | 글자와 테두리 색 바꾸기 | 프레임 스튜디오 | `StudioModel.colours/set/value` | tested |
| frames-color-picker | 색 고르기 판 | 프레임 스튜디오 | `StudioModel.set/swatches` | tested |
| frames-photo-border | 사진 테두리 | 프레임 스튜디오 | `StudioModel.choose/set` | tested |
| frames-photo-slots | 사진 칸 다듬기 | 프레임 스튜디오 | `StudioModel.set/sliders` | tested |
| frames-photo-slots-reset | 사진 칸 처음대로 | 프레임 스튜디오 | `StudioModel.resetSlots` | tested |
| frames-title | 제목 넣기 | 프레임 스튜디오 | `StudioModel.write/choose` | tested |
| frames-message | 문구 넣기 | 프레임 스튜디오 | `StudioModel.write` | tested |
| frames-date | 날짜 넣기 | 프레임 스튜디오 | `StudioModel.showsDate/choose` | tested |
| frames-brand | 작은 글씨 넣기 | 프레임 스튜디오 | `StudioModel.showsBrand/write` | tested |
| frames-text-add | 글자 추가 | 프레임 스튜디오 | `StudioModel.addText` | tested |
| frames-text-edit | 넣은 글자 고치기 | 프레임 스튜디오 | `StudioModel.write/choose/set` | tested |
| frames-text-duplicate | 넣은 글자 복제 | 프레임 스튜디오 | `StudioModel.duplicate` | tested |
| frames-text-delete | 넣은 글자 지우기 | 프레임 스튜디오 | `StudioModel.delete` | tested |
| frames-deco-top | 위 장식 | 프레임 스튜디오 | `StudioModel.toggle` | tested |
| frames-deco-corner | 모서리 장식 | 프레임 스튜디오 | `StudioModel.choose` | tested |
| frames-deco-bottom | 아래 장식 | 프레임 스튜디오 | `StudioModel.choose` | tested |
| frames-sticker-add | 프레임 스티커 붙이기 | 프레임 스튜디오 | `StudioModel.add` | tested |
| frames-sticker-edit | 고른 스티커 크기와 기울기 | 프레임 스튜디오 | `StudioModel.set` | tested |
| frames-sticker-duplicate | 스티커 복제 | 프레임 스튜디오 | `StudioModel.duplicate` | tested |
| frames-sticker-delete | 스티커 지우기 | 프레임 스튜디오 | `StudioModel.delete` | tested |
| frames-sticker-clear | 프레임 스티커 모두 지우기 | 프레임 스튜디오 | `StudioModel.clearStickers` | tested |
| frames-logo-add | 로고 넣기 | 프레임 스튜디오 | `StudioModel.addLogo`, `FramePictures.picture` | tested |
| frames-logo-replace | 로고 바꾸기 | 프레임 스튜디오 | `StudioModel.addLogo` | tested |
| frames-logo-remove | 로고 빼기 | 프레임 스튜디오 | `StudioModel.removeLogo` | tested |
| frames-logo-position | 로고 위치 | 프레임 스튜디오 | `StudioModel.choose` | tested |
| frames-logo-size | 로고 크기와 투명도 | 프레임 스튜디오 | `StudioModel.set` | tested |
| frames-template | 프레임 그림 템플릿 받기 | 프레임 스튜디오 | `StudioModel.saveTemplate` | tested |
| frames-art-add | 프레임 그림 넣기 | 프레임 스튜디오 | `StudioModel.addPicture`, `FramePictures.picture` | tested |
| frames-art-remove | 프레임 그림 빼기 | 프레임 스튜디오 | `StudioModel.removePicture` | tested |
| frames-art-position | 프레임 그림을 사진 위·아래로 | 프레임 스튜디오 | `StudioModel.pictureIsUnder` | tested |
| frames-layers | 레이어 목록 보기 | 프레임 스튜디오 | `StudioModel.layers/showsLayers` | tested |
| frames-layer-select | 레이어 고르기 | 프레임 스튜디오 | `StudioModel.select/selectNeighbour` | tested |
| frames-layer-hide | 레이어 숨기기 / 보이기 | 프레임 스튜디오 | `StudioModel.hide` | tested |
| frames-layer-lock | 레이어 잠그기 | 프레임 스튜디오 | `StudioModel.lock` | tested |
| frames-layer-order | 레이어 순서 바꾸기 | 프레임 스튜디오 | `StudioModel.moveUp/moveDown` | tested |
| frames-layer-drag | 레이어 끌어서 순서 바꾸기 | 프레임 스튜디오 | `StudioModel.moveLayer` | tested |
| frames-layer-order-keys | 레이어 순서 단축키 | 프레임 스튜디오 | `StudioModel.moveUp/moveDown` | tested. The keys (Option and arrows) belong to the view. |
| frames-layer-rename | 레이어 이름 바꾸기 | 프레임 스튜디오 | `StudioModel.rename` | tested |
| frames-layer-duplicate | 레이어 복제 | 프레임 스튜디오 | `StudioModel.duplicate` | tested |
| frames-layer-delete | 레이어 지우기 | 프레임 스튜디오 | `StudioModel.delete` | tested |
| frames-layer-props | 레이어 속성 열기 | 프레임 스튜디오 | `StudioModel.showsLayers` | tested |
| frames-rail | 스튜디오에서 다른 프레임 열기 | 프레임 스튜디오 | `StudioModel.saved/savedText/open` | tested |
| frames-rail-template | 템플릿에서 시작 | 프레임 스튜디오 | `StudioModel.startNew/templateTile` | tested |
| frames-export-png | 프레임 PNG로 저장 | 내 프레임, 프레임 스튜디오 | `FramesModel.exportPNG`, `FramePNG.embed` | tested |
| frames-export-preview | 미리보기 PNG 저장 | 내 프레임, 프레임 스튜디오 | `FramesModel.exportPNG` | tested |
| frames-export-needs-save | 새 프레임은 저장한 뒤 내보내기 | 프레임 스튜디오 | `StudioModel.exportPNG` | tested |
| frames-share-code | 공유 코드 복사 | 내 프레임 | `FramesModel.copyCode/code`, `ShareCode.make` | tested |
| frames-pick-mine | 프레임 고를 때 내 프레임 쓰기 | 촬영 홈 | `HomeModel.mine/choose` | tested |
| frames-apply | 내 프레임 적용 | 내 프레임, 촬영 홈, 꾸미기 | `FramesModel.use`, `HomeModel.choose` | tested. In 꾸미기: next. |
| frames-theme-keeps | 테마를 바꿔도 내 꾸미기 유지 | 촬영 홈, 꾸미기 | `ShootSession.use` | tested |
| frames-editor-save | 지금 프레임을 내 프레임으로 저장 | 꾸미기 › 프레임 › 내 프레임 | `FramesModel.saveCurrent` | tested. The button comes with 꾸미기. |
| frames-editor-list | 꾸미기 화면의 내 프레임 목록 | 꾸미기 › 프레임 › 내 프레임 | `FramesModel.cards` | tested. The list comes with 꾸미기. |
| frames-editor-export | 지금 프레임을 PNG로 저장 | 꾸미기 › 프레임 › 내 프레임 | `FramesModel.exportCurrentPNG` | tested. The button comes with 꾸미기. |
| frames-editor-import | 꾸미기 화면에서 PNG 불러오기 | 꾸미기 › 프레임 › 내 프레임 | `FramesModel.importFile` | tested. The button comes with 꾸미기. |
| frames-editor-code-copy | 지금 프레임 코드 복사 | 꾸미기 › 프레임 › 내 프레임 | `FramesModel.copyCurrentCode` | tested. The button comes with 꾸미기. |
| frames-editor-code-load | 꾸미기 화면에서 코드로 불러오기 | 꾸미기 › 프레임 › 내 프레임 | `FramesModel.importCode` | tested. The button comes with 꾸미기. |
| frames-editor-make | 꾸미는 중에 직접 만들기 | 꾸미기 › 프레임 | `FramesModel.newFromCurrent`, `StudioModel.useOnPhotos` | tested. "사진에 적용" costs nothing, as on the website. |
| frames-editor-art | 꾸미는 중에 프레임 그림 넣기 | 꾸미기 › 프레임 › 직접 만들기 (프레임 스튜디오) | `StudioModel.addPicture/useOnPhotos` | tested. In the studio, opened from 꾸미기. |
| frames-editor-bg | 직접 만든 배경 쓰기 | 꾸미기 › 프레임 › 배경 | `EditModel.paper/pattern`, `StudioModel.useOnPhotos` | tested |
| frames-editor-slots | 꾸미는 중에 사진 칸 다듬기 | 꾸미기 › 프레임 › 직접 만들기 (프레임 스튜디오) | `StudioModel.set/useOnPhotos` | tested. In the studio, opened from 꾸미기. |
| frames-editor-text | 꾸미는 중에 글자 더 넣기 | 꾸미기 › 프레임 › 직접 만들기 (프레임 스튜디오) | `StudioModel.addText/useOnPhotos` | tested. In the studio, opened from 꾸미기. |
| frames-editor-logo | 꾸미는 중에 로고 넣기 | 꾸미기 › 프레임 › 직접 만들기 (프레임 스튜디오) | `StudioModel.addLogo/useOnPhotos` | tested. In the studio, opened from 꾸미기. |
| frames-editor-text-drag | 꾸미기 화면에서 글자 끌기 | 꾸미기 › 프레임 › 직접 만들기 (프레임 스튜디오) | `StudioModel.drag/useOnPhotos` | tested. In the studio, opened from 꾸미기. |
| frames-pin | 붙인 스티커 고정하기 | 꾸미기 › 프레임 › 직접 만들기 (프레임 스튜디오) | `StudioModel.pinPhotoStickers/photoStickers` | tested. In the studio, opened from 꾸미기. |
| frames-unpin | 고정 풀기 |  |  | left out. Pinned stickers can be moved, turned and deleted in the studio, which was the reason for unpinning. |
| frames-pin-clear | 고정 스티커 지우기 | 꾸미기 › 프레임 › 직접 만들기 (프레임 스튜디오) | `StudioModel.clearStickers` | tested. In the studio. |
| frames-editor-links | 프레임 스튜디오로 가기 | 꾸미기 › 프레임 | `FramesModel.newFromCurrent` | tested. The button comes with 꾸미기. |
| frames-official | 공식 프레임 보기 | 프레임 › 마켓 | `MarketModel.official/showsOfficial`, `officialFrames` | tested |
| frames-official-country | 공식 프레임 나라 고르기 | 마켓 | `MarketModel.country/show` | tested |
| frames-official-detail | 공식 프레임 자세히 보기 | 공식 프레임 | `MarketModel.open`, `OfficialItemModel.byText/note/preview` | tested |
| frames-official-get | 공식 프레임 받기 | 공식 프레임 | `OfficialItemModel.get/getTitle` | tested |
| frames-market | 프레임 마켓 보기 | 프레임 › 마켓 | `MarketModel.load/cards/refresh` | tested |
| frames-market-search | 마켓 검색 | 마켓 | `MarketModel.search` | tested |
| frames-market-sort | 마켓 정렬 | 마켓 | `MarketModel.show/sort` | tested |
| frames-market-owned | 받은 프레임만 보기 | 마켓 | `MarketModel.show` | tested |
| frames-market-edition | 마켓 에디션 고르기 | 마켓 | `MarketModel.edition/show` | tested |
| frames-market-more | 마켓 더 보기 | 마켓 | `MarketModel.loadMore/hasMore` | tested |
| frames-market-balance | 내 Moments 보기 | 마켓 | `MarketModel.balanceText/openWallet` | tested |
| frames-market-detail | 마켓 프레임 자세히 보기 | 마켓 프레임 | `MarketItemModel.load/byText/shapes/preview` | tested |
| frames-market-like | 마켓 프레임 좋아요 | 마켓 프레임 | `MarketItemModel.like` | tested |
| frames-market-get-free | 무료 나눔 받기 | 마켓 프레임 | `MarketItemModel.get/action`, `MarketService.download` | tested |
| frames-market-buy | Moments로 프레임 사기 | 마켓 프레임 | `MarketItemModel.get/buyNote`, `MarketService.buy` | tested |
| frames-market-get-again | 받은 프레임 다시 넣기 | 마켓 프레임 | `MarketItemModel.get/actionTitle` | tested |
| frames-owned-list | 구매 목록 | 프레임 › 마켓 › 받은 프레임 | `OwnedFramesModel.load/addToMine` | tested |
| frames-market-review-read | 마켓 후기 읽기 | 마켓 프레임 | `MarketItemModel.reviews/reviewsTitle/reviewsEmptyText` | tested |
| frames-market-review-write | 마켓 후기 남기기 | 마켓 프레임 | `MarketItemModel.sendReview/deleteReview/canReview` | tested |
| frames-market-report | 마켓 프레임 신고 | 마켓 프레임 | `MarketItemModel.startReport/report` | tested |
| frames-market-hide-seller | 판매자 숨기기 | 마켓 프레임 | `MarketItemModel.hideSeller`, `MarketMemory.hide` | tested |
| frames-market-unhide-sellers | 숨긴 판매자 다시 보기 | 마켓 | `MarketModel.showHiddenSellers/hiddenSellersText` | tested |
| frames-market-upload | 내 프레임 마켓에 올리기 | 마켓 › 내 프레임 올리기 | `MarketModel.startUpload`, `MarketUploadModel.pick/send` | tested |
| frames-market-seller-signup | 판매자 이름과 약관 동의 | 내 프레임 올리기 | `MarketUploadModel.needsSeller/needsTerms/sellerName/agreesToTerms`, `MarketService.becomeSeller` | tested |
| frames-market-upload-empty | 올릴 프레임이 없을 때 | 내 프레임 올리기 | `MarketUploadModel.isEmpty/emptyText/makeFrame` | tested |
| frames-market-edit | 올린 프레임 고치기 | 마켓 프레임 | `MarketItemModel.edit`, `MarketUploadModel.send` | tested |
| frames-market-delete | 마켓에서 내리기 | 마켓 프레임 | `MarketItemModel.takeDown`, `MarketService.delete` | tested |
| frames-sales | 판매 내역 보기 | 프레임 › 마켓 › 판매 내역 | `SalesModel.load/earnedText/feeText/listings/recent` | tested |
| frames-market-admin | 마켓 관리자 버튼 | 마켓 프레임, operators only | `MarketItemModel.isAdmin/admin` | tested |

## Messages, gifts, time capsules, albums, cards

Code: MomentFeatures/Keepsakes, MomentServices/Keepsakes

| Function | Name | Place in the app | Swift | State |
|---|---|---|---|---|
| keepsakes-message-open | 사진 속 메시지 열기 | 완성 › 더 만들기 | `MessageMakerModel.open/isAvailable/introText/privacyText` | tested |
| keepsakes-message-kind | 목소리 / 영상 편지 고르기 | 사진 속 메시지 | `MessageMakerModel.choose` | tested |
| keepsakes-message-record-voice | 목소리 녹음 | 사진 속 메시지 | `MessageMakerModel.startRecording`, `RecorderDevice.start` | tested |
| keepsakes-message-record-video | 영상 편지 녹화 | 사진 속 메시지 | `MessageMakerModel.startRecording`, `RecorderDevice.start` | tested |
| keepsakes-message-stop | 녹음 멈추기 (자동 멈춤) | 사진 속 메시지 | `MessageMakerModel.stopRecording` | tested |
| keepsakes-message-review | 들어 보고 다시 하기 | 사진 속 메시지 | `MessageMakerModel.recordAgain`, `MessagePlayback.toggle` | tested |
| keepsakes-message-attach | 이걸로 넣기 (올리고 QR 넣기) | 사진 속 메시지 | `MessageMakerModel.attach`, `MessageService.create` | tested |
| keepsakes-message-retry | 다시 올리기 | 사진 속 메시지 | `MessageMakerModel.retryUpload` | tested |
| keepsakes-message-qr | 사진 속 QR | finished picture | `MessageMakerModel.plate` | tested |
| keepsakes-message-qr-position | QR 위치 | 사진 속 메시지 | `MessageMakerModel.corner` | tested |
| keepsakes-message-qr-size | QR 크기 | 사진 속 메시지 | `MessageMakerModel.size/sizeText` | tested |
| keepsakes-message-page-photo | 재생 화면에 사진 보여 주기 | 사진 속 메시지 | `MessageMakerModel.setShowsPhoto/photoWasSaved` | tested |
| keepsakes-message-copy-link | 메시지 링크 복사 | 사진 속 메시지 | `MessageMakerModel.copyLink/shareLink` | tested |
| keepsakes-message-save-file | 녹음 파일로 저장 | 사진 속 메시지 | `MessageMakerModel.saveFile` | tested |
| keepsakes-message-rerecord | 새로 녹음 | 사진 속 메시지 | `MessageMakerModel.replace` | tested |
| keepsakes-message-detach | 사진에서 빼기 | 사진 속 메시지 | `MessageMakerModel.detach` | tested |
| keepsakes-message-delete | 서버에서 지우기 | 사진 속 메시지 | `MessageMakerModel.deleteFromServer` | tested |
| keepsakes-message-close | 메시지 창 닫기 | 사진 속 메시지 | `MessageMakerModel.close` | tested |
| keepsakes-message-after-save | 새 촬영 때 QR 빼기 | automatic | `MessageMakerModel.startSession` | tested |
| keepsakes-message-account-change | 계정이 바뀌면 QR 빼기 | automatic | `MessageMakerModel.userChanged` | tested |
| keepsakes-message-list | 올린 메시지 보기 | 갤러리 › 선물 | `GiftsModel.load/items` | tested |
| keepsakes-message-list-refresh | 목록 새로 고침 | 갤러리 › 선물 | `GiftsModel.reload` | tested |
| keepsakes-message-list-attach | 예전 메시지를 사진에 넣기 | 갤러리 › 선물 | `GiftsModel.use` | tested |
| keepsakes-message-list-copy | 목록에서 링크 복사 | 갤러리 › 선물 | `GiftsModel.copyLink` | tested |
| keepsakes-message-list-delete | 목록에서 지우기 | 갤러리 › 선물 | `GiftsModel.delete` | tested |
| keepsakes-message-receive | 받은 메시지 열기 | link ?msg= | `MessageOpenModel.load` | tested |
| keepsakes-message-play | 메시지 재생 | 받은 메시지 | `MessageOpenModel.togglePlay` | tested |
| keepsakes-message-receive-file | 메시지 파일로 받기 | 받은 메시지 | `MessageOpenModel.saveFile/needsBrowser/webPage` | tested |
| keepsakes-message-receive-make | 나도 네컷 만들기 (메시지) | 받은 메시지 | `ReceivedPage` | written. × goes to 촬영. |
| keepsakes-gift-open | 선물 만들기 열기 | 완성 › 더 만들기, 갤러리 | `GiftMakerModel.infoText` | tested |
| keepsakes-gift-text | 보내는 사람과 메모 | 선물 만들기 | `GiftMakerModel.from/note` | tested |
| keepsakes-gift-cover | 카드 무늬 | 선물 만들기 | `GiftMakerModel.cover` | tested |
| keepsakes-gift-link | 선물 링크 만들기 | 선물 만들기 | `GiftMakerModel.createLink`, `GiftService.create` | tested |
| keepsakes-gift-qr | 선물 QR | 선물 만들기 | `GiftMakerModel.link` | tested |
| keepsakes-gift-share | 선물 링크 공유하기 | 선물 만들기 | `GiftMakerModel.shareLink` | tested |
| keepsakes-gift-copy | 선물 링크 복사 | 선물 만들기 | `GiftMakerModel.copyLink` | tested |
| keepsakes-gift-file | 파일로 보내기 | 선물 만들기 | `GiftMakerModel.sendFile`, `GiftFile.html` | tested |
| keepsakes-gift-file-open | 받은 선물 파일 열기 |  |  | left out. The file is a web page: it opens in every browser, no app needed. |
| keepsakes-gift-receive | 받은 선물 열기 | link ?gift= | `GiftOpenModel.load` | tested |
| keepsakes-gift-scratch | 카드 긁기 | 받은 선물 | `GiftOpenModel.rub/lift`, `ScratchCard.progress` | tested |
| keepsakes-gift-reveal-all | 한 번에 열기 | 받은 선물 | `GiftOpenModel.reveal` | tested |
| keepsakes-gift-sound | 선물 소리 켜기 / 끄기 | 받은 선물 | `GiftOpenModel.sound` | tested |
| keepsakes-gift-reveal | 선물 공개 순간 | 받은 선물 | `GiftOpenModel.reveal/note/signature` | tested |
| keepsakes-gift-opened | 열어 봤는지 알려 주기 | automatic | `GiftOpenModel.reveal`, `GiftService.view` | tested |
| keepsakes-gift-save-photo | 받은 사진 저장 | 받은 선물 | `GiftOpenModel.savePhoto` | tested |
| keepsakes-gift-receive-make | 나도 네컷 만들기 (선물) | 받은 선물 | `ReceivedPage` | written. × goes to 촬영. |
| keepsakes-gift-list | 만든 선물 링크 보기 | 갤러리 › 선물 | `GiftsModel.items/title/detail` | tested |
| keepsakes-gift-list-copy | 목록에서 선물 링크 복사 | 갤러리 › 선물 | `GiftsModel.copyLink` | tested |
| keepsakes-gift-delete | 선물 링크 지우기 | 갤러리 › 선물 | `GiftsModel.delete`, `GiftService.delete` | tested |
| keepsakes-gift-close | 선물 창 닫기 | 선물 만들기 | `MakerView` | written. Back to 완성. |
| keepsakes-capsule-make | 타임캡슐 담기 | 완성 › 더 만들기, 갤러리 | `CapsuleMakerModel.create` | tested |
| keepsakes-capsule-text | 이름과 메모 | 타임캡슐 담기 | `CapsuleMakerModel.title/note` | tested |
| keepsakes-capsule-calendar | 캘린더에 넣기 | 타임캡슐 담기, 타임캡슐 | `CapsuleMakerModel.addToCalendar/shareCalendarFile`, `CalendarEvent.ics` | tested |
| keepsakes-capsule-link | 캘린더 링크로 열기 | link ?capsule= | `CapsulesModel.model`, `AppModel.open` | tested |
| keepsakes-capsule-home-card | 홈 알림 | 촬영 홈 | `CapsulesModel.note/open/refresh`, `AppModel.openCapsuleNote` | tested |
| keepsakes-capsule-gallery-note | 갤러리 알림 | 갤러리 | `CapsulesModel.note` | tested |
| keepsakes-capsule-list | 타임캡슐 목록 | 갤러리 › 선물 | `GiftsModel.items`, `CapsulesModel.line` | tested |
| keepsakes-capsule-view | 타임캡슐 보기 | 타임캡슐 | `CapsuleModel.capsule/state/title/stateText` | tested |
| keepsakes-capsule-redo | 같은 프레임으로 다시 찍기 | 타임캡슐 | `CapsuleModel.redo` | tested |
| keepsakes-capsule-redo-again | 한 번 더 찍기 | 타임캡슐 | `CapsulesModel.redoing` | tested |
| keepsakes-capsule-compare | 작년과 나란히 보기 | 완성, after 다시 찍기 | `CapsuleCompareModel.draw` | tested |
| keepsakes-capsule-compare-save | 나란히 저장 | 작년과 나란히 | `CapsuleCompareModel.save/share` | tested |
| keepsakes-capsule-again | 또 1년 뒤에 담기 | 작년과 나란히 | `CapsuleCompareModel.again` | tested |
| keepsakes-capsule-delete | 타임캡슐 지우기 | 타임캡슐, 갤러리 › 선물 | `CapsulesModel.delete`, `CapsuleModel.delete` | tested |
| keepsakes-capsule-close | 타임캡슐 창 닫기 | 타임캡슐 | `MakerView` | written. Back to 완성. |
| keepsakes-album-card | 함께에서 우리 앨범 열기 | 갤러리 › 앨범 | `GalleryView` | written. Albums have one place now: 갤러리 › 앨범. |
| keepsakes-album-strip | 갤러리의 앨범 줄 | 갤러리 › 앨범 | `AlbumsModel.items` | tested |
| keepsakes-album-list | 앨범 목록 | 갤러리 › 앨범 | `AlbumsModel.items/isLocked` | tested |
| keepsakes-album-create | 새 앨범 만들기 | 갤러리 › 앨범 | `AlbumsModel.newAlbum`, `AlbumEditorModel.save` | tested |
| keepsakes-album-name | 이름 추천 | 앨범 만들기 | `AlbumEditorModel.name/suggestions/nameProblem` | tested |
| keepsakes-album-cover | 표지 그림 고르기 | 앨범 만들기 | `AlbumEditorModel.cover` | tested |
| keepsakes-album-pick | 담을 사진 고르기 | 앨범 만들기 | `AlbumEditorModel.toggle/chosen/chosenText` | tested |
| keepsakes-album-edit | 앨범 고치기 | 앨범 | `AlbumsModel.edit`, `AlbumEditorModel.save/hasChanges` | tested |
| keepsakes-album-delete | 앨범 지우기 | 앨범 | `AlbumsModel.delete`, `AlbumEditorModel.delete` | tested |
| keepsakes-album-tag | 사진을 앨범에 넣기 | 사진 크게 보기 | `AlbumsModel.toggle/contains` | tested |
| keepsakes-album-tag-new | 이 사진으로 새 앨범 | 사진 크게 보기 | `AlbumsModel.newAlbum` | tested |
| keepsakes-album-book | 한 권처럼 보기 | 앨범 | `AlbumBookModel.pages/page/cover/counter` | tested |
| keepsakes-album-turn | 쪽 넘기기 | 앨범 | `AlbumBookModel.next/previous/go/goToEnd` | tested |
| keepsakes-album-swipe | 밀어서 넘기기 | 앨범 | `AlbumBookModel.next/previous` | tested |
| keepsakes-album-keys | 키보드로 넘기기 | 앨범 | `AlbumBookModel.next/previous`, `AppModel.perform` | tested |
| keepsakes-album-long-image | 긴 이미지로 저장 | 앨범 | `AlbumBookModel.saveLongImage` | tested |
| keepsakes-album-pdf | PDF로 저장 | 앨범 | `AlbumBookModel.savePDF` | tested |
| keepsakes-album-close | 앨범 닫기와 목록으로 | 앨범 | `AlbumEditorModel.close`, `AppModel.back` | tested |
| keepsakes-album-auto-clean | 지운 사진은 앨범에서도 빼기 | automatic | `AlbumStore.photos` | tested |
| keepsakes-card-open | 카드 만들기 열기 | 완성 › 더 만들기, 갤러리 | `CardMakerModel.kinds/infoText` | tested |
| keepsakes-card-kind | 카드 종류 | 카드 만들기 | `CardMakerModel.choose` | tested |
| keepsakes-card-template | 어떤 카드 | 카드 만들기 | `CardMakerModel.choose/templates` | tested |
| keepsakes-card-text | 글 바꾸기 | 카드 만들기 | `CardMakerModel.setText/text/label/placeholder` | tested |
| keepsakes-card-remember | 쓴 내용 기억하기 | automatic | `CardMakerModel.setText` | tested |
| keepsakes-card-side | 면 고르기 | 카드 만들기 | `CardMakerModel.show/side` | tested |
| keepsakes-card-preview | 카드 미리 보기 | 카드 만들기 | `CardMakerModel.preview`, `KeepsakeDrawing.card` | tested |
| keepsakes-card-png | PNG로 저장 | 카드 만들기 | `CardMakerModel.savePNG` | tested |
| keepsakes-card-pdf | PDF로 저장 | 카드 만들기 | `CardMakerModel.savePDF` | tested |
| keepsakes-card-print | 카드 인쇄하기 | 카드 만들기 | `CardMakerModel.print` | tested |
| keepsakes-card-close | 카드 창 닫기 | 카드 만들기 | `MakerView` | written. Back to 완성. |

## Together with friends

Code: MomentFeatures/Together, MomentServices/Together

| Function | Name | Place in the app | Swift | State |
|---|---|---|---|---|
| together-tab | 함께 탭 | 함께 | `TogetherModel.cards/title/text/isRunning` | tested |
| together-friends-hidden | 친구와 묶음 보이기 | 함께 | `TogetherModel.needsPlan` | tested. The cards stay visible and open the plan window. |
| together-duo-open | 멀리 있는 친구와 찍기 시작 | 함께 › 멀리 있는 친구와 찍기 | `DuoModel.role/state/showsCode` | tested |
| together-duo-create-room | 같이 찍을 방 만들기 | 멀리 있는 친구와 찍기 | `DuoModel.create` | tested |
| together-duo-room-code | 방 코드와 QR 보여 주기 | 멀리 있는 친구와 찍기 | `DuoModel.spacedCode/inviteLink` | tested |
| together-duo-send-link | 초대 링크 보내기 | 멀리 있는 친구와 찍기 | `DuoModel.inviteText/inviteLink/copyInvite` | tested |
| together-duo-close-code | 코드 창 닫아도 방 유지 | 멀리 있는 친구와 찍기 | `DuoModel.showsCode` | tested |
| together-duo-show-code | 코드 다시 보기 | 멀리 있는 친구와 찍기 | `DuoModel.showsCode` | tested |
| together-duo-keep-room | 다른 앱에 다녀와도 방 유지 | automatic | `DuoModel.appIsBack` | tested |
| together-duo-join-code | 코드로 들어가기 | 멀리 있는 친구와 찍기 | `DuoModel.typedCode/join` | tested |
| together-duo-join-link | 링크나 QR로 들어가기 | link ?duo= | `DuoModel.open/cameWithLink` | tested |
| together-duo-cancel-join | 연결 중에 그만두기 | 멀리 있는 친구와 찍기 | `DuoModel.cancelJoin` | tested |
| together-duo-live-preview | 두 사람을 한 화면에 보기 | 카메라 | `DuoStage.layers`, `DuoModel.myCamera/friendCamera/shownArrangement` | tested |
| together-duo-waiting | 친구 기다리는 화면 | 카메라 | `DuoModel.state/status` | tested |
| together-duo-shutter-wait | 친구 카메라가 올 때까지 촬영 막기 | 카메라 | `DuoModel.isShutterReady/mayShoot` | tested |
| together-duo-camera-switch | 같이 찍는 중에 카메라 바꾸기 | 카메라 | `DuoModel.cameraChanged` | tested |
| together-duo-frame-sync | 방장 프레임을 친구에게도 적용 | automatic | `DuoBooth.follow/followBackground`, `ShootSession.follow` | tested |
| together-duo-shoot | 같이 촬영하기 | 카메라 | `DuoModel.showCount/showLabel/tookShot/takePhoto` | tested |
| together-duo-manual | 수동 셔터로 같이 찍기 | 카메라 | `DuoModel.showCount/countText` | tested |
| together-duo-guest-locked | 친구 쪽 촬영 버튼 잠그기 | 카메라 | `DuoModel.mayShoot/canMove/canChooseBackground` | tested |
| together-duo-photos | 찍은 사진 자동으로 나눠 갖기 | 고르기 | `DuoModel.choosingOpened/receiving`, `ShootSession.receive` | tested |
| together-duo-retake | 한 컷 다시 찍어 친구에게 보내기 | 고르기, 카메라 | `DuoModel.cameraOpened/tookShot/choosingOpened` | tested |
| together-duo-decorate | 각자 따로 꾸미기 | 꾸미기 | `ShootSession.receive` | tested. Both have all pictures; each decorates on the own device. |
| together-duo-video | 같이 찍은 촬영 영상 | automatic | `DuoBooth.beginFriendsSession`, `CameraModel.beginFriendsVideo/endFriendsVideo` | tested |
| together-duo-one-friend | 한 방에 친구 한 명만 | 멀리 있는 친구와 찍기 | `DuoModel.state` | tested |
| together-duo-end | 같이 찍기 끝내기 | 멀리 있는 친구와 찍기 | `DuoModel.leave` | tested |
| together-duo-lost | 연결이 끊겼을 때 알려 주기 | 카메라 | `DuoModel.leave/problem` | tested |
| together-duo-background | 같은 배경으로 합치기 (새 기능) | 카메라 | `DuoModel.choose`, `DuoStage.background` | tested |
| together-duo-side | 왼쪽·오른쪽 자리 정하기 (새 기능) | 카메라 | `DuoModel.swap/move`, `DuoStage.moved` | tested |
| together-relay-hub | 릴레이 네컷 열기 | 함께 › 릴레이 네컷 | `RelayModel.open` | tested |
| together-relay-list | 내 릴레이 목록 | 릴레이 네컷 | `RelayModel.rows/reload/listProblem` | tested |
| together-relay-frame | 릴레이 프레임 고르기 | 릴레이 네컷 › 새로 만들기 | `RelayModel.chosenFrame` | tested |
| together-relay-layout | 모양과 사람 수 고르기 | 릴레이 네컷 › 새로 만들기 | `RelayModel.shape` | tested |
| together-relay-title | 릴레이 이름 짓기 | 릴레이 네컷 › 새로 만들기 | `RelayModel.title` | tested |
| together-relay-multi | 한 사람이 여러 칸 허락하기 | 릴레이 네컷 › 새로 만들기 | `RelayModel.allowsMany` | tested |
| together-relay-create | 릴레이 링크 만들기 | 릴레이 네컷 › 새로 만들기 | `RelayModel.create` | tested |
| together-relay-qr | 릴레이 QR 보여 주기 | 릴레이 화면 | `RelayPageModel.link/showsShare` | tested |
| together-relay-copy | 릴레이 링크 복사 | 릴레이 화면 | `RelayPageModel.copyLink` | tested |
| together-relay-share | 릴레이 링크 공유 | 릴레이 화면 | `RelayPageModel.shareTitle/shareText/link` | tested |
| together-relay-share-guest | 친구도 링크 공유하기 | 릴레이 화면 | `RelayPageModel.shareTitle/shareText/link` | tested |
| together-relay-open-link | 링크로 릴레이 참여하기 | link ?relay= | `TogetherModel.destination`, `RelayPageModel.appeared` | tested |
| together-relay-progress | 채운 칸 보기 | 릴레이 화면 | `RelayPageModel.subtitle/progress/slots/strip` | tested |
| together-relay-nickname | 내 이름 적기 | 릴레이 화면 | `RelayPageModel.name` | tested |
| together-relay-pick-slot | 빈 칸 골라 찍기 | 릴레이 화면 | `RelayPageModel.shoot` | tested |
| together-relay-refresh | 릴레이 새로고침 | 릴레이 화면 | `RelayPageModel.reload` | tested |
| together-relay-auto-refresh | 새 컷 자동으로 보기 | automatic | `RelayPageModel.appeared/disappeared` | tested |
| together-relay-shoot | 릴레이 한 컷 찍기 | 릴레이 카메라 | `CutModel.shoot` | tested |
| together-relay-tries | 세 번까지 찍고 고르기 | 릴레이 카메라 | `CutModel.tries/choose` | tested |
| together-relay-flip | 릴레이 카메라 바꾸기 | 릴레이 카메라 | `CutModel.flip` | tested |
| together-relay-photo-pick | 사진첩에서 고르기 | 릴레이 카메라 | `CutModel.pick` | tested |
| together-relay-upload | 내 컷 올리기 | 릴레이 카메라 | `CutModel.useChosen`, `RelayService.upload` | tested |
| together-relay-camera-close | 한 컷 찍기 창 닫기 | 릴레이 카메라 | `CutModel.close`, `RelayPageModel.cutClosed` | tested |
| together-relay-remove-own | 내 컷 빼기 | 릴레이 화면 | `RelayPageModel.remove` | tested |
| together-relay-remove-cut | 다른 사람 컷 빼기 (만든 사람) | 릴레이 화면 | `RelayPageModel.remove` | tested |
| together-relay-remind | 친구에게 다시 알리기 | 릴레이 화면 | `RelayPageModel.reminder` | tested |
| together-relay-show-qr | 링크와 QR 다시 보기 | 릴레이 화면 | `RelayPageModel.showsShare` | tested |
| together-relay-close | 릴레이 마감하기 | 릴레이 화면 | `RelayPageModel.close` | tested |
| together-relay-reopen | 마감한 릴레이 다시 열기 | 릴레이 화면 | `RelayPageModel.reopen` | tested |
| together-relay-delete | 릴레이 지우기 | 릴레이 화면 | `RelayPageModel.delete` | tested |
| together-relay-result | 완성된 릴레이 보기 | 릴레이 화면 | `RelayPageModel.isFinished/credits/strip` | tested |
| together-relay-save | 완성된 릴레이 저장 | 릴레이 화면 | `RelayPageModel.save` | tested |
| together-relay-decorate | 완성된 릴레이 꾸미기 | 릴레이 화면 | `RelayPageModel.decorate`, `ShootModel.decorate` | tested |
| together-relay-guest-make-own | 나도 네컷 만들기 | 릴레이 화면 | `ReceivedPage` | written. × goes to 촬영. |
| together-relay-pass-start | 한 기기로 돌려 찍기 | 릴레이 네컷 › 한 기기로 돌려 찍기 | `PassAroundModel.start` | tested |
| together-relay-pass-turn | 내 차례에 찍기 | 돌려 찍기 | `PassAroundModel.shoot/cutClosed` | tested |
| together-relay-pass-handover | 다음 사람에게 건네기 | 돌려 찍기 | `PassAroundModel.next` | tested |
| together-relay-pass-early | 여기서 끝내고 공개 | 돌려 찍기 | `PassAroundModel.endEarly` | tested |
| together-relay-pass-result | 한꺼번에 공개 | 돌려 찍기 | `PassAroundModel.step` | tested |
| together-relay-pass-save | 돌려 찍은 사진 바로 저장 | 돌려 찍기 | `PassAroundModel.save` | tested |
| together-relay-pass-decorate | 돌려 찍은 사진 꾸미기 | 돌려 찍기 | `PassAroundModel.decorate` | tested |
| together-relay-pass-again | 돌려 찍기 다시 하기 | 돌려 찍기 | `PassAroundModel.startOver` | tested |
| together-remote-host-open | 폰으로 셔터 연결하기 | 함께 › 폰을 리모컨으로 | `RemoteHostModel.open` | tested |
| together-remote-host-qr | 리모컨 QR 보여 주기 | 폰을 리모컨으로 | `RemoteHostModel.link` | tested |
| together-remote-host-code | 리모컨 코드 보여 주기 | 폰을 리모컨으로 | `RemoteHostModel.spacedCode` | tested |
| together-remote-host-copy | 리모컨 링크 복사 | 폰을 리모컨으로 | `RemoteHostModel.copyLink` | tested |
| together-remote-host-keep | 창을 닫아도 리모컨 유지 | automatic | `RemoteHostModel.isShown` | tested |
| together-remote-host-badge | 리모컨 연결 표시 | 카메라 | `RemoteHostModel.isConnected` | tested |
| together-remote-host-disconnect | 리모컨 연결 끊기 | 폰을 리모컨으로 | `RemoteHostModel.disconnect` | tested |
| together-remote-one-phone | 리모컨은 한 대만 | automatic | `RemoteHostModel.open` | tested. A second phone gets "busy". |
| together-remote-idle-close | 안 쓰면 자동으로 닫기 | automatic | `RemoteHostModel.disconnect` | tested. After 20 minutes without a phone. |
| together-remote-scan | QR로 리모컨 되기 | link ?remote=, scanner | `RemoteModel.open` | tested |
| together-remote-open | 폰을 리모컨으로 열기 | 리모컨 화면 | `RemoteModel.open` | tested |
| together-remote-code | 코드로 리모컨 연결 | 리모컨 화면 | `RemoteModel.typedCode/join` | tested |
| together-remote-shutter | 폰으로 촬영 시작 | 리모컨 화면 | `RemoteModel.shoot`, `ShootModel.press` | tested |
| together-remote-manual | 폰으로 한 컷씩 찍기 | 리모컨 화면 | `RemoteModel.shoot`, `ShootModel.press` | tested |
| together-remote-stop | 폰으로 촬영 멈추기 | 리모컨 화면 | `RemoteModel.stop`, `ShootModel.stop` | tested |
| together-remote-retake | 폰으로 마지막 컷 다시 찍기 | 리모컨 화면 | `RemoteModel.retake`, `ShootModel.retakeLast` | tested |
| together-remote-timer | 폰으로 타이머 바꾸기 | 리모컨 화면 | `RemoteModel.setTimer`, `ShootModel.setTimer` | tested |
| together-remote-status | 폰에서 촬영 상황 보기 | 리모컨 화면 | `RemoteModel.line/shutterText/count/taken/total/pill` | tested |
| together-remote-haptics | 폰 진동과 번쩍임 | 리모컨 화면 | `RemoteModel.flashes`, `SystemDevice.tap` | tested |
| together-remote-awake | 리모컨 화면 안 꺼지게 하기 | automatic | `SystemDevice.keepAwake`, `RemoteModel.end` | tested |
| together-remote-reconnect | 리모컨 다시 연결 | 리모컨 화면 | `RemoteModel.reconnect` | tested |
| together-remote-end | 리모컨 끝내기 | 리모컨 화면 | `RemoteModel.end` | tested |
| together-guests-open | 손님 폰 갤러리 열기 | 함께 › 손님 폰으로 찍기 | `GuestsHostModel.open` | tested |
| together-guests-qr | 손님용 QR 보여 주기 | 손님 폰으로 찍기 | `GuestsHostModel.link` | tested |
| together-guests-copy | 손님 링크 복사 | 손님 폰으로 찍기 | `GuestsHostModel.copyLink` | tested |
| together-guests-counts | 손님 수와 사진 수 보기 | 손님 폰으로 찍기 | `GuestsHostModel.guestCountText/photoCountText` | tested |
| together-guests-receive | 손님 사진 바로 받기 | 손님 폰으로 찍기 | `GuestsHostModel.photos` | tested |
| together-guests-viewer | 손님 사진 크게 보기 | 손님 폰으로 찍기 | `GuestsHostModel.view/closeViewer` | tested |
| together-guests-viewer-move | 사진 넘겨 보기 | 손님 폰으로 찍기 | `GuestsHostModel.viewNewer/viewOlder` | tested |
| together-guests-save-one | 손님 사진 한 장 저장 | 손님 폰으로 찍기 | `GuestsHostModel.save` | tested |
| together-guests-slideshow | 슬라이드쇼 | 손님 폰으로 찍기 | `GuestsHostModel.startSlideshow` | tested |
| together-guests-slideshow-next | 슬라이드쇼 넘기기와 끝내기 | 손님 폰으로 찍기 | `GuestsHostModel.nextSlide/endSlideshow` | tested |
| together-guests-save-all | 받은 사진 모두 저장 | 손님 폰으로 찍기 | `GuestsHostModel.saveAll` | tested |
| together-guests-own-shoot | 갤러리를 열어 둔 채 내 네컷 찍기 | 손님 폰으로 찍기 | `GuestsHostModel.disappeared` | tested. Leaves the page; the room stays open. |
| together-guests-awake | 갤러리 화면 안 꺼지게 하기 | automatic | `GuestsHostModel.appeared/disappeared` | tested |
| together-guests-recover | 연결 저절로 살리기 | automatic | `GuestsHostModel.appIsBack` | tested |
| together-guests-event-album | 손님 사진을 행사 앨범에 담기 | automatic | `EventCollector.guestPhoto` | tested |
| together-guests-close | 손님 갤러리 닫기 | 손님 폰으로 찍기 | `GuestsHostModel.close/deleteAll` | tested |
| together-guests-leave-warning | 사진이 있을 때 나가기 전 확인 |  |  | left out. Not needed: every picture is on the disk before the guest is told that it arrived. |
| together-guest-join | 행사 갤러리에 들어가기 | link ?join= | `GuestModel.open` | tested |
| together-guest-frame | 행사 프레임으로 찍기 | 손님 화면 | `GuestModel.open` | tested |
| together-guest-frame-changed | 프레임이 바뀌면 알려 주기 | 손님 화면 | `GuestModel.roundStarted/roundEnded` | tested |
| together-guest-shoot | 손님 폰에서 찍고 꾸미기 | 손님 화면 | `ShootModel.start` | tested. The normal way of shooting. |
| together-guest-send | 행사 갤러리로 보내기 | 손님 화면 | `GuestModel.send` | tested |
| together-guest-resend | 한 번 더 보내기 | 손님 화면 | `GuestModel.retry` | tested |
| together-guest-reconnect | 보낼 때 다시 연결하기 | automatic | `GuestModel.retry` | tested |

## Events

Code: MomentFeatures/Event, MomentServices/Event

| Function | Name | Place in the app | Swift | State |
|---|---|---|---|---|
| event-mode-open-together | 행사 모드 열기 | 함께 › 행사 | `EventHubModel.modeLine`, `EventModeModel.open` | tested |
| event-mode-settings-page | 설정의 행사 모드 | 함께 › 행사 › 행사 모드 | `EventModeModel.statusText/idleText/frameText/isOn` | tested. No setting any more; it belongs to 행사. |
| event-mode-setup | PIN 정하고 켜기 | 행사 › 행사 모드 | `EventModeModel.open/setup/turnOn/cancelSetup/suggestsGuidedAccess` | tested |
| event-mode-idle-choice | 돌아가는 시간 고르기 | 행사 › 행사 모드 | `EventModeModel.idleChoices`, `EventMode.idle` | tested |
| event-mode-lock-frame | 프레임 고정 | 행사 › 행사 모드 | `EventStore.turnOn/lockedBackground`, `EventModeModel.isFrameLocked` | tested |
| event-mode-hide-menus | 손님에게 메뉴 숨기기 | event mode | `EventModeModel.isOn`, `AppModel.showsTabs` | tested |
| event-mode-badge-off | 행사 모드 끄기 | event mode, top | `EventModeModel.askToTurnOff`, `HeaderModel.showsEventBadge` | tested |
| event-mode-pin-check | PIN 확인 | event mode | `EventModeModel.pinPrompt/confirmPin/cancelPin/unlockAsOwner`, `EventStore.check` | tested |
| event-mode-direct-shoot | 시작하면 바로 촬영 | event mode | `EventModeModel.isFrameLocked`, `ShootModel.startOver` | tested |
| event-mode-home-pin | 로고로 처음 화면 가기 | event mode | `EventModeModel.askToGoHome` | tested |
| event-mode-idle-return | 안 쓰면 처음 화면으로 | automatic | `EventModeModel.moved/touched/tick` | tested |
| event-mode-after-save-return | 저장 뒤 빨리 돌아가기 | automatic | `EventModeModel.finished/qrOpened/qrClosed` | tested |
| event-mode-countdown-overlay | 돌아가기 전 알림 | event mode | `EventModeModel.countdown/moreTime` | tested |
| event-mode-session-reset | 다음 손님 준비 | automatic | `EventModeModel.nextGuest`, `EventStage.startOver` | tested |
| event-mode-back-block | 뒤로 가기 막기 | event mode | `EventModeModel.isOn/blockedBack` | tested |
| event-mode-leave-warning | 닫기 전 확인 | Mac | `EventModeModel.askToQuit`, `AppModel.mayQuit` | tested |
| event-mode-persist | 다시 열어도 유지 | automatic | `EventStore.mode`, `EventModeModel.resumeAfterLaunch` | tested |
| event-recovery-autosave | 찍던 사진 자동 보관 | automatic | `RecoveryModel.shotTaken/save/clear`, `RecoveryStore.save` | tested |
| event-recovery-offer | 이어서 할지 묻기 | window at the start | `RecoveryModel.check/offer` | tested |
| event-recovery-restore | 이어서 하기 | window at the start | `RecoveryModel.resume`, `ShootModel.resume` | tested |
| event-recovery-continue | 남은 컷 이어서 찍기 | 카메라 | `RecoveryModel.continuing/continued/stopContinuing` | tested |
| event-recovery-discard | 남은 사진 지우기 | window at the start | `RecoveryModel.discard` | tested |
| event-recovery-autoclose | 행사 중 자동으로 닫기 | automatic | `RecoveryModel.check` | tested |
| event-print | 인쇄하기 | 완성 | `StripPrintModel.print/isPrinting/pickPrinter/forgetPrinter` | tested. The button comes with 완성. |
| event-print-strip-pair | 세로 네컷 두 장 인쇄 | 완성 | `StripPrintJob.copies` | tested |
| event-print-paper-size | 종이 방향 자동 | 완성 | `StripPrintJob.width/height/isLandscape` | tested |
| event-kit-open | 행사 맞춤 열기 | 함께 › 행사 | `EventHubModel.kitLine` | tested |
| event-kit-list | 내 행사 | 행사 › 행사 맞춤 | `EventKitModel.events/line` | tested |
| event-kit-type | 행사 종류 고르기 | 행사 맞춤 | `EventForm.kind`, `EventKind.phrases` | tested |
| event-kit-name | 행사 이름 넣기 | 행사 맞춤 | `EventForm.name`, `EventKitModel.nameError` | tested |
| event-kit-date | 행사 날짜 넣기 | 행사 맞춤 | `EventForm.date/day` | tested |
| event-kit-hashtag | 해시태그 넣기 | 행사 맞춤 | `EventForm.hashtag` | tested |
| event-kit-phrase | 짧은 문구 넣기 | 행사 맞춤 | `EventForm.phrase` | tested |
| event-kit-phrase-suggest | 문구 추천 | 행사 맞춤 | `EventKitModel.phrases` | tested |
| event-kit-monogram | 이니셜 넣기 | 행사 맞춤 | `EventForm.monogram/hasMonogram` | tested |
| event-kit-logo-add | 로고 넣기 | 행사 맞춤 | `EventKitModel.setLogo/logoError` | tested |
| event-kit-logo-remove | 로고 빼기 | 행사 맞춤 | `EventKitModel.removeLogo` | tested |
| event-kit-swatch | 추천 색 조합 | 행사 맞춤 | `EventKitModel.swatches` | tested |
| event-kit-colors | 배경 색과 포인트 색 | 행사 맞춤 | `EventForm.background/accent` | tested |
| event-kit-preview | 프레임 미리보기 | 행사 맞춤 | `EventKitModel.preview/previewLayouts` | tested |
| event-kit-create | 행사 프레임 만들기 | 행사 맞춤 | `EventKitModel.create`, `EventFrame.config` | tested |
| event-kit-option-collect | 만들면서 앨범에 모으기 | 행사 맞춤 | `EventForm.collect` | tested |
| event-kit-option-lock | 만들고 바로 고정하기 | 행사 맞춤 | `EventForm.lock` | tested |
| event-kit-cancel | 홈으로 나가기 | 행사 맞춤 | `EventKitModel.leave` | tested |
| event-kit-use-frame | 행사 프레임으로 찍기 | 행사 맞춤 | `EventKitModel.use` | tested |
| event-kit-lock | 행사 모드로 고정 | 행사 맞춤 | `EventKitModel.lock` | tested |
| event-kit-collect-toggle | 행사별로 모으기 켜고 끄기 | 행사 맞춤 | `EventKitModel.toggleCollecting` | tested |
| event-kit-delete | 행사 지우기 | 행사 맞춤 | `EventKitModel.delete` | tested |
| event-kit-music | 행사에 맞는 음악 | automatic | `EventKind.mood` | tested |
| event-album-open | 행사 앨범 열기 | 함께 › 행사 › 행사 앨범 | `EventHubModel.album/albumLine/isCollecting`, `EventAlbumModel.title/line` | tested |
| event-album-collect-auto | 완성한 네컷 자동으로 모으기 | automatic | `EventCollector.editorOpened/sent/changed/finish` | tested |
| event-album-newest-version | 마지막 모습만 남기기 | automatic | `EventCollector.changed`, `EventStore.removePhoto` | tested |
| event-album-collect-guest | 손님 폰 사진 모으기 | automatic | `EventCollector.guestPhoto` | tested |
| event-album-full | 보관함이 찼을 때 알림 | 행사 앨범 | `EventCollector.notice`, `EventAlbumModel.notice` | tested. No limit of 600 in the app: files are on the disk. Only a full disk is reported. |
| event-album-grid | 앨범 사진 보기 | 행사 앨범 | `EventAlbumModel.photos/thumbnail/picture/isOnline/label/emptyText` | tested |
| event-album-viewer | 사진 크게 보기 | 행사 앨범 | `AlbumViewer.open/next/previous/close/caption` | tested |
| event-album-viewer-keys | 키보드로 넘기기 | 행사 앨범 | `AlbumViewer.next/previous` | tested |
| event-album-save-one | 한 장 저장 | 행사 앨범 | `EventAlbumModel.save` | tested |
| event-album-delete-one | 한 장 지우기 | 행사 앨범 | `EventAlbumModel.delete` | tested |
| event-album-slideshow | 슬라이드쇼 | 행사 앨범 | `AlbumSlideshow.start/current` | tested |
| event-album-slideshow-live | 새 사진 바로 보여주기 | automatic | `AlbumSlideshow.current` | tested |
| event-album-slideshow-close | 슬라이드쇼 닫기 | 행사 앨범 | `AlbumSlideshow.stop` | tested |
| event-album-zip | 모두 ZIP으로 저장 | 행사 앨범 | `EventAlbumModel.saveZip/isZipping`, `ZipWriter.add` | tested |
| event-album-collect-toggle | 앨범에서 모으기 켜고 끄기 | 행사 앨범 | `EventAlbumModel.toggleCollecting` | tested |
| event-album-to-kit | 행사 맞춤으로 가기 | 행사 앨범 | `EventAlbumViews` | written. The button 새 행사 프레임. |
| event-online-unavailable | 온라인 앨범 준비 중 안내 | 온라인 앨범 | `OnlineAlbumModel.state` | tested. A line of text instead of a card. |
| event-online-login | 로그인 안내 | 온라인 앨범 | `OnlineAlbumModel.login` | tested |
| event-online-create | 온라인 앨범 만들기 | 온라인 앨범 | `OnlineAlbumModel.create/createError` | tested |
| event-online-qr | 앨범 QR | 온라인 앨범 | `OnlineAlbumModel.link` | tested |
| event-online-copy-link | 링크 복사 | 온라인 앨범 | `OnlineAlbumModel.copyLink` | tested |
| event-online-upload | 새 사진 올리기 | 온라인 앨범 | `OnlineAlbumModel.upload/canUpload`, `EventUploader.upload` | tested. Runs only while the app is open. |
| event-online-auto-upload | 자동으로 올리기 | 온라인 앨범 | `OnlineAlbumModel.autoUpload/setAutoUpload`, `EventUploader.photosChanged/resume` | tested |
| event-online-progress | 올린 수와 기간 보기 | 온라인 앨범 | `OnlineAlbumModel.total/done/isUploading/progressText` | tested |
| event-online-delete | 온라인 앨범 지우기 | 온라인 앨범 | `OnlineAlbumModel.delete/loadMine/mine`, `OnlineAlbumService.delete` | tested |
| event-guest-open | 링크로 앨범 열기 | link ?album= | `SharedAlbumModel.load/title/line/footer`, `OnlineAlbumService.albumID` | tested |
| event-guest-errors | 앨범을 열 수 없을 때 안내 | 공유 앨범 | `SharedAlbumModel.state` | tested |
| event-guest-grid | 손님이 사진 보기 | 공유 앨범 | `SharedAlbumModel.photos/picture/label/emptyText` | tested |
| event-guest-viewer | 손님이 크게 보기 | 공유 앨범 | `SharedAlbumModel.viewer` | tested |
| event-guest-save-one | 손님이 한 장 저장 | 공유 앨범 | `SharedAlbumModel.save` | tested |
| event-guest-slideshow | 손님 슬라이드쇼 | 공유 앨범 | `SharedAlbumModel.slideshow` | tested |
| event-guest-zip | 손님이 모두 저장 | 공유 앨범 | `SharedAlbumModel.saveAllToPhotos/saveZip/saving` | tested |
| event-account-delete-albums | 계정을 지우면 앨범도 삭제 | 설정 › 계정 | `AccountModel.confirmDeletion`, `EventStore.forgetOnlineAlbums` | tested. The server deletes them. |

## Account, plans, Moments

Code: MomentFeatures/Account, MomentServices/Account

| Function | Name | Place in the app | Swift | State |
|---|---|---|---|---|
| account-money-header-button | 머리말의 로그인 / 내 정보 버튼 | top of every section | `AccountParts.displayName/photo/initial/cardNote`, `HeaderModel.showsAccount/accountLabel`, `AppModel.tapAccount` | tested |
| account-money-login-sheet | 로그인 창 | login window | `AccountModel.showsLogin/loginReason/providers/buttonText/signingIn/loginError` | tested |
| account-money-login-google | Google로 로그인 | login window | `AccountModel.signIn`, `AccountService.startLogin/finishLogin` | tested. LoginDevice shows the page of Google |
| account-money-login-kakao | 카카오로 로그인 | login window | `AccountModel.signIn`, `AccountService.startLogin/finishLogin` | tested. LoginDevice shows the page of Kakao |
| account-money-login-apple | Apple로 로그인 | login window |  | left out. Off on the website too. The App Store may ask for it (App Review 4.8). |
| account-money-login-return | 로그인 뒤 앱으로 돌아오기 | link momentcut://auth | `AccountParts.open`, `AccountModel.open`, `AccountService.loginReturn`, `PKCE.challenge` | tested |
| account-money-login-popup-fallback | 팝업이 막혔을 때 로그인 |  |  | left out. Web only: an app has no popups. |
| account-money-login-legal-links | 로그인 창의 약관 링크 | login window | `AccountModel.openTerms/openPrivacy` | tested |
| account-money-login-close | 로그인 창 닫기 | login window | `AccountModel.closeLogin` | tested |
| account-money-anonymous-session | 로그인 없이 쓰기 | no screen | `AuthSession.token`, `Plans.refresh` | tested |
| account-money-settings-account-row | 설정의 계정 줄 | 설정, first row | `SettingsModel.value`, `AccountParts.cardNote` | tested |
| account-money-settings-account-box | 계정 화면의 로그인 상자 | 설정 › 계정 | `AccountModel.name/signedInText/signOut` | tested |
| account-money-signout | 로그아웃 | 설정 › 계정 | `AccountModel.signOut` | tested |
| account-money-my-account-sheet | 내 계정 창 | 설정 › 계정 | `SettingsModel.page` | tested. The window is now the page 계정. |
| account-money-delete-account | 계정 삭제 | 설정 › 계정 | `AccountModel.startDeletion/confirmDeletion`, `AccountService.deleteData/deleteLogin` | tested |
| account-money-delete-reauth | 삭제 전 본인 확인 | 설정 › 계정 | `AccountModel.confirmIdentity` | tested |
| account-money-delete-subscription-first | 구독을 먼저 해지하기 | 설정 › 계정 | `AccountModel.startDeletion`, `PlanState.websiteRenews` | tested. A subscription of the website stops the deletion; one of the App Store is explained and stays with Apple. |
| account-money-delete-result | 삭제 결과 | 설정 › 계정 | `AccountModel.doneText/openSupport` | tested |
| account-money-tabs | 내 정보의 다섯 탭 | 설정 › 계정 | `SettingsModel.page` | tested. Groups on one page instead of five tabs. |
| account-money-tabs-keys | 화살표 키로 탭 바꾸기 |  |  | left out. There are no tabs any more. |
| account-money-plan-box | 내 요금제 상자 | 설정 › 요금제 | `PlansModel.currentName/currentNote/canManage` | tested |
| account-money-moments-box | Moments 상자 | 설정 › 계정 | `MomentsModel.balanceText` | tested |
| account-money-photo-change | 프로필 사진 바꾸기 | 설정 › 계정 | `ProfileModel.setPhoto` | tested |
| account-money-photo-remove | 프로필 사진 지우기 | 설정 › 계정 | `ProfileModel.removePhoto` | tested |
| account-money-name | 이름 | 설정 › 계정 | `ProfileModel.name` | tested |
| account-money-birthday | 생일 | 설정 › 계정 | `ProfileModel.birthday` | tested |
| account-money-contact-email | 연락용 이메일 | 설정 › 계정 | `ProfileModel.contactEmail` | tested |
| account-money-once-confirm | 한 번만 저장 확인 | 설정 › 계정 | `ProfileModel.save` | tested |
| account-money-locked-fields | 저장한 정보 보기와 바꾸기 문의 | 설정 › 계정 | `Profile.locked/hasLocked`, `ProfileModel.askForChange` | tested |
| account-money-phone | 전화번호와 국가 번호 | 설정 › 계정 | `ProfileModel.phone`, `PhoneNumber.stored`, `DialCode.all` | tested |
| account-money-profile-save | 프로필 저장 | 설정 › 계정 | `ProfileModel.save/hasChanges` | tested |
| account-money-profile-privacy-link | 어떤 정보를 왜 저장하나요 | 설정 › 계정 | `ProfileModel.openPrivacy` | tested |
| account-money-consent-sms | 문자 소식 받기 | 설정 › 계정 › 소식 받기 | `NewsModel.set/isOn/note` | tested |
| account-money-consent-email | 이메일 소식 받기 | 설정 › 계정 › 소식 받기 | `NewsModel.set/isOn/note` | tested |
| account-money-consent-sheet | 첫 로그인 뒤 소식 받기 창 | window after the first login | `NewsModel.isAsking/saveSheet/skipSheet` | tested |
| account-money-birthday-gift | 생일 선물 Moments | automatic | `MomentsModel.checkBirthday` | tested |
| account-money-moments-balance | Moments 잔액과 판매 수익 | 설정 › 계정 | `MomentsModel.balanceText/earnedText` | tested |
| account-money-moments-history | Moments 내역 | 설정 › 계정 | `MomentsModel.lines/loadMore` | tested |
| account-money-moments-invite-link | Moments에서 친구 초대로 가기 | 설정 › 계정 | `AccountViews` | written. Both groups are on the same page. |
| account-money-topup | Moments 충전 |  |  | left out. Hidden by the owner (AppConfig.topUpVisible is false). |
| account-money-topup-test | 테스트 Moments 받기 |  |  | left out. Test button of the website. |
| account-money-topup-sheet | 모자랄 때 충전 창 |  |  | left out. Hidden by the owner, with the top-up. |
| account-money-topup-refund | 충전 환불 요청 |  |  | left out. Web only: refunds of the App Store go through Apple. |
| account-money-topup-return | 충전 결제 뒤 돌아오기 |  |  | left out. Web only: payment page of the website. |
| account-money-promo-code | 프로모 코드 |  |  | left out. Not allowed in the App Store (3.1.1). Offer codes of App Store Connect can take its place. |
| account-money-invite-link | 내 초대 링크 복사 | 설정 › 계정 › 친구 초대 | `InviteModel.link/copyLink` | tested |
| account-money-invite-share | 초대 링크 공유 | 설정 › 계정 › 친구 초대 | `InviteModel.link/shareText` | tested |
| account-money-invite-progress | 초대한 친구 수 | 설정 › 계정 › 친구 초대 | `InviteModel.progress/received/isFull/fullText` | tested |
| account-money-invite-open | 초대 링크로 들어오기 | link ?invite= | `AccountParts.open`, `InviteModel.accept`, `AppLink.invite` | tested |
| account-money-invite-claim | 초대 선물 받기 | automatic after login | `InviteModel.claim` | tested |
| account-money-owned-tab | 구매한 프레임 | 프레임 › 마켓 › 받은 프레임 | `OwnedFramesModel.load/lineText/addToMine` | tested |
| account-money-seller-name | 판매자 이름 | 설정 › 계정 › 구매와 판매 | `ProfileModel.sellerName/saveSeller` | tested |
| account-money-seller-terms | 판매자 약관 동의 | 설정 › 계정 › 구매와 판매 | `ProfileModel.agreesToSellerTerms/openSellerTerms` | tested |
| account-money-payout-info | 정산 안내 | 설정 › 계정 › 구매와 판매 | `ProfileModel.payoutText` | tested |
| account-money-sales-list | 내가 올린 프레임 | 프레임 › 마켓 › 판매 내역 | `SalesModel.load/listings/recent` | tested |
| account-money-pricing-row | 설정의 요금제 줄 | 설정, second row | `SettingsModel.value` | tested |
| account-money-pricing-page | 요금제 비교 | 설정 › 요금제 | `PlansModel.table/offers/frameOffer/legal/load` | tested |
| account-money-current-plan | 이용 중인 구독 보기 | 설정 › 요금제 | `PlansModel.status` | tested |
| account-money-subscribe-basic | 베이직 월 구독 시작하기 | 설정 › 요금제 | `PlansModel.buy`, `BillingService.report` | tested |
| account-money-subscribe-pro | 프로 월 구독 시작하기 | 설정 › 요금제 | `PlansModel.buy`, `BillingService.report` | tested |
| account-money-buy-event-pass | 행사 7일 이용권 사기 | 설정 › 요금제 | `PlansModel.buy`, `BillingService.report` | tested |
| account-money-buy-frame | 내 프레임 1개 사기 | plan window, 내 프레임 | `PlansModel.buy`, `Plans.requireFramePlace` | tested |
| account-money-frame-places | 산 프레임 자리 쓰고 되돌려 받기 | 내 프레임 | `Plans.framesBought/framesLeft/requireFramePlace`, `FrameStore.paidFrames/claimPlace` | tested. The list of used places is on one device only, as on the website. |
| account-money-manage-subscription | 구독 관리 | 설정 › 요금제 | `PlansModel.canManage/manage` | tested |
| account-money-restore | 구매 복원 | 설정 › 요금제 | `PlansModel.restore` | tested |
| account-money-waiver | 유럽 결제 전 동의 |  |  | left out. Web only: Apple asks for it in its own purchase. |
| account-money-checkout-return | 결제 뒤 돌아오기 |  |  | left out. Web only: the App Store never leaves the app. ?mc_bill links open 요금제. |
| account-money-region-price | 나라에 맞는 가격 보기 | 설정 › 요금제 | `PlansModel.offers`, `PhoneNumber.homeCountry` | tested. The App Store gives the price of the country. |
| account-money-paywall | 요금제 고르기 창 | plan window | `Plans.require/asking`, `PlansModel.title/lead/features/offers` | tested |
| account-money-paywall-frame | 내 프레임 사기 창 | plan window | `Plans.requireFramePlace`, `PlansModel.isFrameSale` | tested |
| account-money-locked-frames | 잠긴 프레임 | 홈, 꾸미기 › 프레임 | `Plans.isLocked/require`, `HomeModel.choose` | tested |
| account-money-locked-stickers | 잠긴 스티커 | 꾸미기 › 스티커 | `Plans.isLocked/require` | tested. The sticker page itself comes with 꾸미기. |
| account-money-watermark | 워터마크 | finished picture | `Plans.showsWatermark` | tested. The engine draws it. |
| account-money-remove-watermark | 워터마크 없애기 버튼 | 완성 | `Plans.require` | tested. The button comes with 완성. |
| account-money-plan-chip | 머리말의 요금제 표시 | top of every section | `PlansModel.currentName`, `HeaderModel.plan` | tested |
| account-money-plan-visibility | 요금제와 로그인에 따라 보이는 기능 | everywhere | `Plans.isOpen/require` | tested |
| account-money-plan-refresh | 요금제 상태 새로 읽기 | automatic | `Plans.refresh`, `AccountParts.returned` | tested |
| account-money-plan-offline | 오프라인에서 요금제 쓰기 | automatic | `BillingService.keptPlans/purchases` | tested |
| account-money-legacy-plans | 예전 요금제 계속 쓰기 | automatic | `PlanState.plan/hasPlus`, `Plans.isOpen` | tested |
| account-money-lifetime | 프로 평생 이용 | automatic | `AccountPlans.lifetime` | tested |
| account-money-test-code | 테스트 코드 |  |  | left out. Test only. |
| account-money-server-access | 친구와 연결할 때 쓰는 방과 중계 서버 | no screen | `RoomService.room` | tested |

## App shell, gallery, settings

Code: MomentFeatures/Shell, MomentFeatures/Keepsakes (gallery), MomentFeatures/Account (settings)

| Function | Name | Place in the app | Swift | State |
|---|---|---|---|---|
| shell-tab-bar | 아래 탭 막대 | tab bar, sidebar | `AppSection.title`, `AppModel.select` | tested |
| shell-tab-hidden-rules | 탭 막대 자동으로 숨기기 | automatic | `AppModel.showsTabs/isGuestPage` | tested |
| shell-tab-return-to-place | 촬영하던 곳으로 돌아오기 | 촬영 | `AppModel.select`, `ShootModel.returned` | tested |
| shell-tab-retap-top | 탭을 다시 눌러 맨 위로 | every section | `AppModel.select/scrollsToTop` | tested |
| shell-camera-stop-on-leave | 다른 탭으로 가면 카메라 끄기 | automatic | `ShootModel.left` | tested |
| shell-header-logo-home | 로고 눌러 처음으로 | 카메라 to 완성 | `AppModel.goHome` | tested. There is no logo button; leaving goes through one function. |
| shell-header-home | 홈으로 버튼 | 카메라 to 완성 | `AppModel.goHome` | tested |
| shell-header-settings | 설정 바로가기 | 설정 | `AppModel.show` | tested. 설정 is one of the five sections on every device. |
| shell-header-more-menu | 더 보기 메뉴 |  |  | left out. Not needed: 설정 is a section, full screen belongs to the system. |
| shell-header-account-chip | 로그인 / 내 정보 버튼 | top of every section | `HeaderModel.showsAccount/initial/photo/accountLabel`, `AppModel.tapAccount` | tested |
| shell-header-pro-chip | PRO 표시 | top of every section | `HeaderModel.plan`, `AppModel.tapPlan` | tested |
| shell-header-event-badge | 행사 모드 표시 눌러 끄기 | event mode, top | `HeaderModel.showsEventBadge/eventBadge`, `AppModel.tapEventBadge` | tested |
| shell-fullscreen | 전체 화면 |  |  | left out. The app is full screen on iPhone and iPad; on the Mac the window has the button. |
| shell-start-loading | 시작할 때 불러오는 막대 |  |  | left out. Nothing is downloaded at the start. |
| shell-edition-picker | 어떤 네컷을 찍을지 고르기 | 촬영 홈, 일반 / 생일 | `HomeModel.edition/choose` | tested |
| shell-home-start | 프레임 고르고 시작하기 | 촬영 홈 | `ShootModel.start` | tested. One screen instead of start page and frame page. |
| shell-edition-change | 에디션 바꾸기 | 촬영 홈 | `HomeModel.choose` | tested |
| shell-home-capsule-card | 열린 타임캡슐 알림 카드 | 촬영 홈 | `CapsulesModel.note`, `AppModel.openCapsuleNote` | tested |
| shell-camera-error | 카메라가 안 열릴 때 안내 | 카메라 | `CameraModel.problemTitle/problemText/problemAction/solveProblem` | tested |
| shell-demo-mode | 카메라 없이 체험하기 | 카메라, link ?demo | `CameraModel.openDemo`, `ShootModel.openCamera` | tested |
| shell-leave-confirm | 사진이 사라지기 전 확인 | 카메라 to 완성 | `AppModel.goHome`, `ShootModel.retakeAll` | tested |
| shell-close-guard | 창을 닫기 전 확인 | Mac | `AppModel.mayQuit` | tested |
| shell-confirm-dialog | 되돌릴 수 없는 일 확인 창 | everywhere | `Announcements.ask/answer/question` | tested |
| shell-toast | 짧은 알림 | everywhere | `Announcements.say/notice` | tested |
| shell-key-space-shoot | 스페이스바로 찍기 | 카메라 | `AppModel.press/perform`, `CameraModel.space` | tested |
| shell-key-esc-stop | Esc로 촬영 멈추기 | 카메라 | `AppModel.press`, `ShootModel.perform`, `CameraModel.stop` | tested |
| shell-key-enter-next | Enter로 다음 단계 | 촬영 홈, 고르기 | `AppModel.press`, `ShootModel.perform` | tested |
| shell-key-undo | ⌘Z로 스티커 되돌리기 | 꾸미기 | `KeyState.canUndo`, `ShootModel.perform` | tested. Passed on to WorkModel; its model comes with 꾸미기. |
| shell-key-save | ⌘S로 저장하기 | 꾸미기, 완성 | `KeyState.isFinished`, `ShootModel.perform` | tested. Passed on to WorkModel; its model comes with 완성. |
| shell-key-sticker | 키보드로 스티커 옮기기와 지우기 | 꾸미기 | `KeyState.hasSelection`, `ShootModel.perform` | tested. Passed on to WorkModel; its model comes with 꾸미기. |
| shell-camera-options-link | 촬영 옵션 더 보기 |  |  | left out. Not needed: the options sheet of the camera has all options. |
| shell-camera-options-summary | 켜 둔 촬영 기능 요약 | 카메라 | `CameraModel.summary` | tested |
| shell-camera-options-sheet | 폰의 옵션 창 열고 닫기 | 카메라 › 옵션 | `CameraModel.isCovered` | tested. The sheet itself is a view; hand and voice shutter wait while it is open. |
| shell-camera-frame-thumb | 작은 프레임 그림 눌러 프레임 바꾸기 | 카메라 | `HomeView` | written. The frame is changed on 촬영. |
| shell-option-timer | 타이머 고르기 | 카메라, 설정 › 촬영 | `CameraModel.timer/choose`, `SettingsModel.timerText` | tested |
| shell-option-filter | 미리 보는 필터 | 카메라 | `CameraModel.filter/filters/choose/moveFilter` | tested. Not in 설정: the filter belongs to the frame. |
| shell-option-mirror | 거울처럼 좌우반전 | 카메라, 설정 › 촬영 | `CameraModel.mirrors`, `Preferences.values` | tested. Now "거울처럼 보기". |
| shell-option-guide | 구도 안내선 | 카메라, 설정 › 촬영 | `CameraModel.showsFaceGuide`, `Preferences.values` | tested. Now "얼굴 안내선". |
| shell-option-countdown-sound | 카운트다운 소리 | 카메라, 설정 › 소리와 진동 | `SettingsModel.switches`, `SoundDevice.beep` | tested |
| shell-option-photo-count | 사진 수 고르기 | 촬영 홈 | `HomeModel.count/choose` | tested. The home screen remembers the last choice; no setting. |
| shell-option-layout | 프레임 모양 고르기 | 촬영 홈 | `HomeModel.shape/shapes/choose` | tested. The home screen remembers the last choice; no setting. |
| shell-option-theme | 기본 프레임 테마 | 촬영 홈 | `HomeModel.themes`, `FrameMemory.frame` | tested. The home screen remembers the last choice; no setting. |
| shell-option-preview | 옵션 미리보기 | 촬영 홈 | `HomeModel.picture` | tested. The home screen is the preview. |
| shell-option-start | 이 설정으로 촬영하기 | 촬영 홈 | `ShootModel.start` | tested |
| shell-option-motion | 움직이는 네컷 켜기 | 카메라 › 옵션, 설정 › 촬영 | `SettingsModel.switches`, `Preferences.values` | tested |
| shell-option-pose | 포즈 가이드 켜기 | 카메라 › 옵션, 설정 › 촬영 | `PoseModel.help`, `SettingsModel.name` | tested. 포즈: 끄기, 따라 하기, 미션. |
| shell-option-mission | 포즈 미션 게임 켜기 | 카메라 › 옵션, 설정 › 촬영 | `PoseModel.help`, `SettingsModel.name` | tested. 포즈: 끄기, 따라 하기, 미션. |
| shell-option-gesture-hand | 손동작으로 찍기 켜기 | 카메라 › 옵션, 설정 › 촬영 | `SettingsModel.switches`, `HandsFreeModel.hasHand` | tested |
| shell-option-gesture-voice | 말로 찍기 켜기 | 카메라 › 옵션, 설정 › 촬영 | `SettingsModel.switches`, `HandsFreeModel.hasVoice` | tested |
| shell-option-pet | 반려동물 모드 켜기 | 카메라 › 옵션, 설정 › 촬영 | `PetModel.isOn`, `SettingsModel.switches` | tested |
| shell-frame-tab | 프레임 탭 열기 | 프레임 | `AppModel.select`, `FramesModel.show` | tested |
| shell-frame-generator-basic | 프레임 만들기 (간단한 화면) |  |  | left out. Web only: page for the case that a script did not load. |
| shell-editor-more | 저장 · 공유 더 보기 | 완성 | `FinishModel.extras/open` | tested. Row "더 만들기". |
| shell-fit-to-screen | 화면 크기에 맞춰 한눈에 보이기 | every screen | `Stage` | written. Every screen fits without scrolling where its content allows. |
| shell-gallery-auto-keep | 저장한 사진 자동으로 모으기 | automatic | `GalleryKeeper.used/keep/flush` | tested. The calls from 완성 come with it. |
| shell-gallery-quota | 저장 공간이 부족할 때 알림 | message | `GalleryKeeper.keep/isFull` | tested. Only a full disk is reported. |
| shell-gallery-limit | 갤러리 600장 한도 | automatic | `Library.add`, `GalleryKeeper.keep` | tested |
| shell-gallery-grid | 갤러리 보기 | 갤러리 › 사진 | `GalleryModel.sections/photos/thumbnailURL/label` | tested |
| shell-gallery-account-line | 누구의 사진인지 보기 | 갤러리 › 사진 | `GalleryModel.accountText` | tested |
| shell-gallery-storage-note | 저장 위치와 공간 안내 | 갤러리 › 사진, 설정 › 저장 공간 | `GalleryModel.storageText`, `SettingsModel.usedSpace` | tested |
| shell-gallery-empty | 빈 갤러리에서 촬영하러 가기 | 갤러리 › 사진 | `GalleryModel.emptyText/state` | tested |
| shell-gallery-move-local | 로그인 전 사진을 내 계정으로 옮기기 | 갤러리 › 사진 | `GalleryModel.moveLocalPhotos/localPhotoCount` | tested |
| shell-gallery-select | 여러 장 고르기 | 갤러리 › 사진 | `GalleryModel.startSelecting/toggle/select/endSelecting` | tested |
| shell-gallery-select-all | 모두 고르기와 모두 풀기 | 갤러리 › 사진 | `GalleryModel.toggleAll/isAllSelected` | tested |
| shell-gallery-delete-many | 고른 사진 지우기 | 갤러리 › 사진 | `GalleryModel.deleteSelected` | tested. Several can be saved and shared as well. |
| shell-viewer-open | 사진 크게 보기 | 갤러리 › 사진 | `GalleryModel.open/openPhoto/caption` | tested |
| shell-viewer-prev-next | 앞뒤 사진 넘기기 | 사진 크게 보기 | `GalleryModel.turn/hasNeighbours` | tested |
| shell-viewer-save | 갤러리 사진 저장하기 | 사진 크게 보기 | `GalleryModel.saveOpen`, `PhotoSaver.save` | tested |
| shell-viewer-share | 갤러리 사진 공유하기 | 사진 크게 보기 | `GalleryModel.shareOpen` | tested |
| shell-viewer-add-to-album | 우리 앨범에 넣기 | 사진 크게 보기 | `AlbumsModel.toggle/newAlbum` | tested |
| shell-viewer-delete | 크게 보다가 지우기 | 사진 크게 보기 | `GalleryModel.deleteOpen` | tested |
| shell-viewer-close | 크게 보기 닫기 | 사진 크게 보기 | `GalleryModel.close` | tested |
| shell-gallery-per-account | 계정마다 따로 모으기 | automatic | `GalleryModel.userChanged`, `Library.owner` | tested |
| shell-gallery-account-deleted | 계정을 지워도 사진 남기기 | automatic | `GalleryModel.accountDeleted` | tested |
| shell-together-screen | 함께 탭 보기 | 함께 | `TogetherModel.cards` | tested |
| shell-together-visibility | 쓸 수 있는 함께 기능만 보이기 | 함께 | `TogetherModel.needsPlan`, `Plans.isOpen` | tested |
| shell-card-duo | 멀리 있는 친구와 같이 찍기 카드 | 함께 | `AppModel.open`, `DuoModel.create` | tested |
| shell-card-relay | 릴레이 네컷 카드 | 함께 | `AppModel.open`, `RelayModel.open` | tested |
| shell-card-remote | 폰을 리모컨으로 카드 | 함께, 카메라 | `AppModel.open`, `RemoteHostModel.open` | tested |
| shell-card-guests | 손님 폰으로 찍기 카드 | 함께 | `AppModel.open`, `GuestsHostModel.open` | tested |
| shell-card-event | 행사 모드 카드 | 함께 › 행사 | `EventHubModel.modeLine`, `EventModeModel.open` | tested |
| shell-card-eventkit | 행사 맞춤 카드 | 함께 › 행사 | `EventHubModel.kitLine` | tested |
| shell-card-event-album | 행사 앨범 카드 | 함께 › 행사 | `EventHubModel.albumLine` | tested |
| shell-card-ouralbum | 우리 앨범 카드 | 갤러리 › 앨범 | `GalleryView` | written. Albums have one place now. |
| shell-card-posemission | 포즈 미션 게임 카드 | 함께 › 포즈 미션 | `ShootModel.startMissions` | tested |
| shell-card-pet | 반려동물과 찍기 카드 | 함께 › 반려동물과 찍기, 카메라 › 옵션 | `PetModel.isOn` | tested |
| shell-settings-list | 설정 목록 보기 | 설정 | `SettingsPage.title`, `SettingsModel.value` | tested |
| shell-settings-detail | 설정 자세히 보기와 돌아가기 | 설정 | `SettingsModel.page`, `AppModel.path/setPath` | tested |
| shell-settings-account | 설정의 계정 화면 | 설정 › 계정 | `AccountParts.account/profile/moments/invites/news` | tested |
| shell-settings-pricing | 설정의 요금제 화면 | 설정 › 요금제 | `PlansModel.load` | tested |
| shell-settings-event | 설정의 행사 모드 화면 | 함께 › 행사 | `EventModeModel.statusText` | tested. No setting any more. |
| shell-settings-save-format | 기본 저장 형식 고르기 | 설정 › 사진과 저장 | `Preferences.values`, `SettingsModel.note` | tested |
| shell-settings-sound | 설정의 소리 화면 | 설정 › 소리와 진동 | `SettingsModel.switches` | tested. With switches for music and vibration. |
| shell-settings-language | 언어 바꾸기 | 설정 › 언어 | `Preferences.language`, `SettingsModel.language` | tested |
| shell-settings-data-usage | 저장된 사진과 공간 보기 | 설정 › 저장 공간 | `SettingsModel.photoCount/frameCount/usedSpace` | tested |
| shell-settings-persist | 사진 오래 보관 요청하기 |  |  | left out. Not needed: an app keeps its files. |
| shell-settings-clear-gallery | 갤러리 모두 지우기 | 설정 › 저장 공간 | `SettingsModel.clearGallery`, `GalleryModel.clear` | tested |
| shell-settings-clear-frames | 저장한 프레임 지우기 | 설정 › 저장 공간 | `SettingsModel.clearFrames`, `FramesModel.paidNames` | tested. The question names bought frames. |
| shell-settings-info | 버전과 안내 링크 보기 | 설정 › 정보 | `SettingsModel.version/open` | tested |
| shell-settings-message | 설정의 사진 속 메시지 | 갤러리 › 선물 | `GiftsModel.items` | tested. Not a setting: things the person made. |
| shell-settings-gift | 설정의 선물 링크 | 갤러리 › 선물 | `GiftsModel.items` | tested. Not a setting: things the person made. |
| shell-settings-capsule | 설정의 타임캡슐 | 갤러리 › 선물 | `GiftsModel.items` | tested. Not a setting: things the person made. |
| shell-settings-stamp | 설정의 날짜·날씨 도장 | 설정 › 사진과 저장 | `AppModel.stamp`, `StampModel.isOn/summary` | tested |
| shell-app-install | 앱으로 설치하기 |  |  | left out. App Store. |
| shell-app-install-help | 설치 방법 안내 |  |  | left out. App Store. |
| shell-app-update | 새 버전으로 바꾸기 |  |  | left out. App Store. |
| shell-app-update-dismiss | 새 버전 알림 닫기 |  |  | left out. App Store. |
| shell-offline | 인터넷 없이 쓰기 | everywhere | `AppModel.isOnline/offlineNote`, `ConnectionDevice.isOnline` | tested |
| shell-album-save | Moment Cut 앨범에 저장하기 | every way of saving | `PhotoSaver.save`, `PhotosDevice.add` | tested. The album "Moment Cut" is made by the device part. |
| shell-album-saved-bar | 저장 뒤 바로 공유하기 | message | `PhotoSaver.save` | tested |
| shell-album-denied | 사진 권한이 꺼져 있을 때 안내 | message | `PhotoSaver.save`, `SystemDevice.openAppSettings` | tested |
| shell-shot-haptic | 찍힐 때 진동 | 카메라 | `SystemDevice.tap`, `Preferences.values` | tested |
| shell-permission-texts | 권한을 물을 때 이유 알리기 | system window | `Info.plist` | written. In Korean and English. |
| shell-login-callback | 로그인 뒤 앱으로 돌아오기 | link momentcut://auth | `AppLink.login`, `AppModel.open` | tested |
| shell-link-routes | 받은 링크를 앱에서 바로 열기 | links, scanner | `AppLink.init`, `AppModel.open` | tested |
| shell-guest-minimal | 손님에게는 필요한 화면만 보이기 | pages opened by a link | `AppLink.isForGuests`, `AppModel.isGuestPage` | tested |
| shell-music | 촬영 분위기에 맞는 배경 음악 | automatic | `AmbienceModel.song/update`, `MusicDevice.play` | tested |
| shell-ambience | 프레임에 맞춰 바뀌는 배경색 | 촬영 to 완성 | `AmbienceModel.colors/show` | tested |
| shell-particles | 배경에 흩날리는 조각 | 촬영 홈 | `AmbienceModel.particles/particleFrame`, `Particles.items` | tested |
| shell-reduced-motion | 움직임 줄이기 따르기 | automatic | `AmbienceModel.reduceMotion/fade` | tested |
| shell-region-currency | 지역에 맞는 통화로 가격 보기 | 설정 › 요금제 | `PlansModel.offers` | tested. The App Store gives the price of the country. |
| shell-plan-table | 요금제별로 열리는 기능 | 설정 › 요금제, plan window | `Feature.plan`, `PlansModel.table` | tested |
| shell-page-about | 소개 페이지 | 설정 › 정보 | `SettingsModel.open` | tested. Opens the website. |
| shell-page-photos | 내 사진 웹 페이지 |  |  | left out. The website cannot see the photos of the app. The app has 갤러리. |
| shell-page-event-album-links | 내 행사 앨범 바로가기 | 함께 › 행사 › 온라인 앨범 | `OnlineAlbumModel.mine/loadMine` | tested |
| shell-page-shared-album | 공유받은 행사 앨범 보기 | link photos.html?album= | `SharedAlbumModel.load`, `AppLink.album` | tested |
| shell-page-pricing | 요금 안내 페이지 |  |  | left out. Web only: prices are in 설정 › 요금제 with the values of the App Store. |
| shell-page-support | 고객 지원 페이지 | 설정 › 정보 | `SettingsModel.open` | tested. Opens the website. |
| shell-page-privacy | 개인정보처리방침 | 설정 › 정보 | `SettingsModel.open` | tested. Opens the website. |
| shell-page-terms | 이용약관 | 설정 › 정보 | `SettingsModel.open` | tested. Opens the website. |
| shell-page-language | 안내 페이지 언어 바꾸기 |  |  | left out. Web only: the pages have their own switch. |
