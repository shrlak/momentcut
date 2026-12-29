# Moment Cut 재디자인 체크리스트

Moment Cut(웹 네컷 포토부스) 의 **모든 화면과 모든 열리는 상태**(시트, 대화상자, 탭, 편집 패널, 페이월, 로그인 …)를 아이폰 · 아이패드 · 컴퓨터 세 가지 크기로 찍어 모은 재디자인 체크리스트예요.

## Figma에서 고치기

이 가운데 66개 화면을 Figma에서 바로 고칠 수 있어요 (휴대폰과 컴퓨터). [momentcut.fig](https://github.com/shrlak/momentcut/raw/claude/bold-albattani-iph0r4/design/figma/momentcut.fig)의 **10 웹사이트** 페이지예요. 여는 방법과 돌려주는 방법은 [README.md](README.md)에 있어요.

## 쓰는 법

- 화면 하나를 새로 디자인하면 그 화면의 `- [ ]` 를 `- [x]` 로 바꿔 주세요 (GitHub에서 이 파일을 편집하거나, 이슈/프로젝트에 체크리스트로 옮겨도 돼요).
- 썸네일을 누르면 원본 크기 스크린샷이 열려요. 스크롤되는 페이지는 **전체** 링크가 페이지 전체 길이 캡처예요.
- 모든 화면 목록은 [`screens.json`](screens.json) 에도 있어요 (id, 영역, 제목, 설명, 파일 경로, interactive 여부).
- 앱 구조와 어떤 파일이 어떤 화면을 그리는지는 [`web-notes.md`](web-notes.md) 에 정리했어요.
- 크기: iPhone (393×852 @3x) · iPad (820×1180 @2x) · Desktop (1440×900 @2x). 한국어 UI 기준 (영어 홈 한 장 포함).
- 사진은 가짜 카메라 데모 그림이고, 계정은 데모 계정(민지, test@example.com)이에요. 실제 개인정보는 없어요.
- 캡처할 때 키보드 포커스 테두리(빨간 outline)는 숨겼어요. 그 밖에는 지금 화면 그대로예요.

## 일정 · GitHub 이슈

- 영역마다 이슈가 하나씩 있어요 (#1–#11, 라벨 `design`), React 작업은 #12 (라벨 `react`). 이슈 안에도 같은 체크리스트가 있어요.
- 임시 일정 (마일스톤): 1주차 12/29–1/4 홈·촬영·꾸미기 · 2주차 1/5–1/11 프레임·갤러리 · 3주차 1/12–1/18 설정·계정·요금제 · 4주차 1/19–1/25 함께·링크 화면·정적 페이지.
- GitHub Project(타임라인)는 Mac에서 `bash design/setup-project.sh` 한 번으로 만들 수 있어요.

## 브랜드 기본

- 이름: **Moment Cut** (로고: 이탤릭 세리프 *Moment* + 작은 대문자 CUT, 네컷 필름 아이콘)
- 크레딧 이름: **Moments** (1 Moment = $1, 마켓 프레임 1개 = 1 Moment)
- 요금제: 무료 · 베이직 월 구독 · 행사 7일 이용권 · 프로 월 구독 (가격과 약관은 지금 그대로 유지)
- 지금 디자인 토큰: "paper & ink" — 아이보리 종이 + 잉크 + 클라렛 + 샴페인. `index.html` 의 `:root` 에 있는 `--mc-*` 변수예요.

| 토큰 | 값 | 쓰임 |
|---|---|---|
| `--mc-ink` | `#f4ecdf` | 페이지 바탕 (종이색, 이름은 예전 그대로) |
| `--mc-ink-2` | `#faf5ec` | 바탕 2 |
| `--mc-paper` | `#fffbf4` | 종이 (카드) |
| `--mc-noir` | `#1f1c2b` | 잉크: 진한 글자 · 기본 버튼 |
| `--mc-noir-2` | `#34304a` | 잉크 2 |
| `--mc-on-noir` | `#fbf6ec` | 잉크 위 글자 |
| `--mc-claret` | `#8a2433` | 클라렛 (포인트, 포커스) |
| `--mc-claret-deep` | `#6b1a27` | 클라렛 진하게 |
| `--mc-champagne` | `#b99560` | 샴페인 (선, 장식) |
| `--mc-rule` | `rgba(185,149,96,.55)` | 구분선 |
| `--mc-gold` | `#7a5c22` | 앤티크 골드 (선택 상태, 작은 라벨) |
| `--mc-gold-hi / -lo` | `#94733a / #5f4718` |  |
| `--mc-plum` | `#5a2558` |  |
| `--mc-accent / -2` | `#9b2335 / #2f5d43` | 에디션 포인트 (에디션마다 바뀜, 아래 참고) |
| `--mc-surface / -2 / -hover` | `#fffbf4 / #fdf7ee / #f7efe2` | 카드 · 패널 면 |
| `--mc-sunken` | `rgba(60,44,28,.055)` | 들어간 면 (세그먼트 바탕) |
| `--mc-scrim` | `rgba(33,27,24,.42)` | 시트 뒤 어둡게 |
| `--mc-field` | `#fffdf9` | 입력칸 |
| `--mc-border / -strong` | `rgba(31,28,43,.13) / .28` | 테두리 |
| `--mc-sel-bg` | `rgba(185,149,96,.15)` | 선택된 항목 바탕 |
| `--mc-text / muted / faint` | `#1f1c2b / #57505d / #675f69` | 글자 |
| `--mc-danger` | `#a3262f` | 위험 (지우기) |
| `--mc-font-ui` | `'IBM Plex Sans KR', system-ui …` | 본문 · UI 글꼴 |
| `--mc-font-display` | `'Playfair Display', 'Song Myung' …` | 제목 글꼴 |
| `--mc-font-brand` | `'Playfair Display', Georgia …` | 로고 글꼴 |
| `--mc-fs-xs … 2xl` | `12 · 13 · 15 · 17 · 22 · 28px` | 글자 크기 |
| `--mc-r-xs … xl / pill / btn` | `6 · 8 · 10 · 14 · 18px / 999px / 12px` | 모서리 |
| `--mc-s1 … s7` | `4 · 8 · 12 · 16 · 24 · 32 · 48px` | 간격 |
| `--mc-shadow-1 … 3, -photo` | `(index.html 참고)` | 그림자 |
| `--mc-ease` | `cubic-bezier(.2,.7,.2,1)` | 움직임 |

에디션별로 `body.ed-basic` · `ed-bday` · `ed-ny` · `ed-val` · `ed-grad` 가 `--mc-accent*` · `--mc-glow-*` · `--mc-ink` 만 살짝 바꿔요 (일반 = 잉크 + 클라렛, 생일 = 로즈 #a8325e + 보라 #5b3f99). 사진/프레임 캔버스는 CSS가 아니라 코드로 직접 그려요.

## 목차

| 영역 | 화면 수 |
|---|---|
| [홈](#area-home) | 7 |
| [촬영](#area-shoot) | 16 |
| [꾸미기 · 결과 만들기](#area-edit) | 28 |
| [갤러리 · 우리 앨범](#area-gallery) | 6 |
| [함께 (친구 · 행사)](#area-together) | 13 |
| [링크로 여는 화면 (손님 · 받는 사람)](#area-guest) | 7 |
| [프레임 · 프레임 마켓](#area-frame) | 21 |
| [설정](#area-settings) | 13 |
| [계정 · 로그인](#area-account) | 13 |
| [요금제 · 결제](#area-plans) | 4 |
| [정적 페이지 (앱 밖)](#area-pages) | 6 |
| **합계** | **134** |

<a id="area-home"></a>

## 홈 · Home

- [ ] **01-home 홈 · 에디션 고르기** (Home · edition picker) — 앱을 열면 보이는 첫 화면. 일반 · 생일 두 에디션 카드와 위쪽 헤더(로고, ⋯, 홈, 내 정보).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/home/01-home/iphone.jpg"><img src="thumbs/01-home-iphone.jpg" width="220" alt="01-home iphone"></a> | <a href="screens/home/01-home/ipad.jpg"><img src="thumbs/01-home-ipad.jpg" width="280" alt="01-home ipad"></a> | <a href="screens/home/01-home/desktop.jpg"><img src="thumbs/01-home-desktop.jpg" width="360" alt="01-home desktop"></a> |

- [ ] **02-header-more 헤더 ⋯ 메뉴** (Header ⋯ menu) — 좁은 화면에서 헤더의 ⋯ 버튼을 누르면 열리는 메뉴.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/home/02-header-more/iphone.jpg"><img src="thumbs/02-header-more-iphone.jpg" width="220" alt="02-header-more iphone"></a> | — 이 크기에는 없음 | — 이 크기에는 없음 |

- [ ] **03-account-button 내 정보 버튼을 누른 뒤** (After tapping the account button) — 헤더 오른쪽 위 동그란 프로필 버튼(로그인 상태)을 누르면 열리는 곳.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/home/03-account-button/iphone.jpg"><img src="thumbs/03-account-button-iphone.jpg" width="220" alt="03-account-button iphone"></a> | <a href="screens/home/03-account-button/ipad.jpg"><img src="thumbs/03-account-button-ipad.jpg" width="280" alt="03-account-button ipad"></a> | <a href="screens/home/03-account-button/desktop.jpg"><img src="thumbs/03-account-button-desktop.jpg" width="360" alt="03-account-button desktop"></a> |

- [ ] **04-home-signedout 홈 · 로그인 전** (Home · signed out) — 로그인하지 않았을 때의 홈. 오른쪽 위가 로그인 버튼.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/home/04-home-signedout/iphone.jpg"><img src="thumbs/04-home-signedout-iphone.jpg" width="220" alt="04-home-signedout iphone"></a> | <a href="screens/home/04-home-signedout/ipad.jpg"><img src="thumbs/04-home-signedout-ipad.jpg" width="280" alt="04-home-signedout ipad"></a> | <a href="screens/home/04-home-signedout/desktop.jpg"><img src="thumbs/04-home-signedout-desktop.jpg" width="360" alt="04-home-signedout desktop"></a> |

- [ ] **05-home-en 홈 · 영어** (Home · English) — 영어 UI(?lang=en)의 홈. 영어 화면은 이 한 장만 넣었어요.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/home/05-home-en/iphone.jpg"><img src="thumbs/05-home-en-iphone.jpg" width="220" alt="05-home-en iphone"></a> | <a href="screens/home/05-home-en/ipad.jpg"><img src="thumbs/05-home-en-ipad.jpg" width="280" alt="05-home-en ipad"></a> | <a href="screens/home/05-home-en/desktop.jpg"><img src="thumbs/05-home-en-desktop.jpg" width="360" alt="05-home-en desktop"></a> |

- [ ] **06-install-help 홈 화면에 추가 안내** (Add to Home Screen help) — iPhone Safari에서 앱 설치를 누르면 뜨는 안내 시트 (MC.pwa.showInstallHelp).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/home/06-install-help/iphone.jpg"><img src="thumbs/06-install-help-iphone.jpg" width="220" alt="06-install-help iphone"></a> | <a href="screens/home/06-install-help/ipad.jpg"><img src="thumbs/06-install-help-ipad.jpg" width="280" alt="06-install-help ipad"></a> | <a href="screens/home/06-install-help/desktop.jpg"><img src="thumbs/06-install-help-desktop.jpg" width="360" alt="06-install-help desktop"></a> |

- [ ] **07-toast 토스트 알림** (Toast) — 화면 아래에 잠깐 뜨는 알림 (예: 사진을 저장했어요).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/home/07-toast/iphone.jpg"><img src="thumbs/07-toast-iphone.jpg" width="220" alt="07-toast iphone"></a> | <a href="screens/home/07-toast/ipad.jpg"><img src="thumbs/07-toast-ipad.jpg" width="280" alt="07-toast ipad"></a> | <a href="screens/home/07-toast/desktop.jpg"><img src="thumbs/07-toast-desktop.jpg" width="360" alt="07-toast desktop"></a> |

<a id="area-shoot"></a>

## 촬영 · Shooting

- [ ] **10-intro-basic 에디션 시작 화면 · 일반** (Edition intro · Basic) — 홈에서 일반 카드를 누르면 나오는 시작 화면 (미리보기 + 프레임 고르고 시작하기).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/10-intro-basic/iphone.jpg"><img src="thumbs/10-intro-basic-iphone.jpg" width="220" alt="10-intro-basic iphone"></a> | <a href="screens/shoot/10-intro-basic/ipad.jpg"><img src="thumbs/10-intro-basic-ipad.jpg" width="280" alt="10-intro-basic ipad"></a> | <a href="screens/shoot/10-intro-basic/desktop.jpg"><img src="thumbs/10-intro-basic-desktop.jpg" width="360" alt="10-intro-basic desktop"></a> |

- [ ] **11-intro-bday 에디션 시작 화면 · 생일** (Edition intro · Birthday) — 홈에서 생일 카드를 누르면 나오는 시작 화면.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/11-intro-bday/iphone.jpg"><img src="thumbs/11-intro-bday-iphone.jpg" width="220" alt="11-intro-bday iphone"></a> | <a href="screens/shoot/11-intro-bday/ipad.jpg"><img src="thumbs/11-intro-bday-ipad.jpg" width="280" alt="11-intro-bday ipad"></a> | <a href="screens/shoot/11-intro-bday/desktop.jpg"><img src="thumbs/11-intro-bday-desktop.jpg" width="360" alt="11-intro-bday desktop"></a> |

- [ ] **12-framepick 프레임 고르기 · 4컷 세로** (Frame picker · 4 cuts strip) — "어떤 프레임으로 찍을까요?" 화면. 4/6/9컷, 세로/가로/사각형, 프레임 색을 고르고 촬영으로.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/12-framepick/iphone.jpg"><img src="thumbs/12-framepick-iphone.jpg" width="220" alt="12-framepick iphone"></a> | <a href="screens/shoot/12-framepick/ipad.jpg"><img src="thumbs/12-framepick-ipad.jpg" width="280" alt="12-framepick ipad"></a> | <a href="screens/shoot/12-framepick/desktop.jpg"><img src="thumbs/12-framepick-desktop.jpg" width="360" alt="12-framepick desktop"></a> |

- [ ] **13-framepick-wide 프레임 고르기 · 가로** (Frame picker · wide) — 프레임 고르기에서 모양을 가로 (4×1)로 바꾼 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/13-framepick-wide/iphone.jpg"><img src="thumbs/13-framepick-wide-iphone.jpg" width="220" alt="13-framepick-wide iphone"></a> | <a href="screens/shoot/13-framepick-wide/ipad.jpg"><img src="thumbs/13-framepick-wide-ipad.jpg" width="280" alt="13-framepick-wide ipad"></a> | <a href="screens/shoot/13-framepick-wide/desktop.jpg"><img src="thumbs/13-framepick-wide-desktop.jpg" width="360" alt="13-framepick-wide desktop"></a> |

- [ ] **14-framepick-square 프레임 고르기 · 사각형** (Frame picker · square) — 프레임 고르기에서 모양을 사각형 (2×2)로 바꾼 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/14-framepick-square/iphone.jpg"><img src="thumbs/14-framepick-square-iphone.jpg" width="220" alt="14-framepick-square iphone"></a> | <a href="screens/shoot/14-framepick-square/ipad.jpg"><img src="thumbs/14-framepick-square-ipad.jpg" width="280" alt="14-framepick-square ipad"></a> | <a href="screens/shoot/14-framepick-square/desktop.jpg"><img src="thumbs/14-framepick-square-desktop.jpg" width="360" alt="14-framepick-square desktop"></a> |

- [ ] **15-framepick-6 프레임 고르기 · 6컷** (Frame picker · 6 cuts) — 단체 모드: 사진 수를 6컷으로 고른 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/15-framepick-6/iphone.jpg"><img src="thumbs/15-framepick-6-iphone.jpg" width="220" alt="15-framepick-6 iphone"></a> | <a href="screens/shoot/15-framepick-6/ipad.jpg"><img src="thumbs/15-framepick-6-ipad.jpg" width="280" alt="15-framepick-6 ipad"></a> | <a href="screens/shoot/15-framepick-6/desktop.jpg"><img src="thumbs/15-framepick-6-desktop.jpg" width="360" alt="15-framepick-6 desktop"></a> |

- [ ] **16-framepick-9 프레임 고르기 · 9컷** (Frame picker · 9 cuts) — 단체 모드: 사진 수를 9컷으로 고른 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/16-framepick-9/iphone.jpg"><img src="thumbs/16-framepick-9-iphone.jpg" width="220" alt="16-framepick-9 iphone"></a> | <a href="screens/shoot/16-framepick-9/ipad.jpg"><img src="thumbs/16-framepick-9-ipad.jpg" width="280" alt="16-framepick-9 ipad"></a> | <a href="screens/shoot/16-framepick-9/desktop.jpg"><img src="thumbs/16-framepick-9-desktop.jpg" width="360" alt="16-framepick-9 desktop"></a> |

- [ ] **17-framepick-color 프레임 고르기 · 다른 색** (Frame picker · another colour) — 프레임 색을 클라렛으로 바꾼 상태 (선택 표시 확인용).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/17-framepick-color/iphone.jpg"><img src="thumbs/17-framepick-color-iphone.jpg" width="220" alt="17-framepick-color iphone"></a> | <a href="screens/shoot/17-framepick-color/ipad.jpg"><img src="thumbs/17-framepick-color-ipad.jpg" width="280" alt="17-framepick-color ipad"></a> | <a href="screens/shoot/17-framepick-color/desktop.jpg"><img src="thumbs/17-framepick-color-desktop.jpg" width="360" alt="17-framepick-color desktop"></a> |

- [ ] **18-framepick-bday 프레임 고르기 · 생일 에디션** (Frame picker · Birthday) — 생일 에디션의 프레임 고르기 (에디션마다 프레임 목록이 달라요).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/18-framepick-bday/iphone.jpg"><img src="thumbs/18-framepick-bday-iphone.jpg" width="220" alt="18-framepick-bday iphone"></a> | <a href="screens/shoot/18-framepick-bday/ipad.jpg"><img src="thumbs/18-framepick-bday-ipad.jpg" width="280" alt="18-framepick-bday ipad"></a> | <a href="screens/shoot/18-framepick-bday/desktop.jpg"><img src="thumbs/18-framepick-bday-desktop.jpg" width="360" alt="18-framepick-bday desktop"></a> |

- [ ] **20-camera 촬영 화면 · 준비** (Camera · ready) — 카메라 미리보기, 타이머, 필터, 좌우반전, 구도 안내선, 촬영 시작 버튼.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/20-camera/iphone.jpg"><img src="thumbs/20-camera-iphone.jpg" width="220" alt="20-camera iphone"></a> | <a href="screens/shoot/20-camera/ipad.jpg"><img src="thumbs/20-camera-ipad.jpg" width="280" alt="20-camera ipad"></a> | <a href="screens/shoot/20-camera/desktop.jpg"><img src="thumbs/20-camera-desktop.jpg" width="360" alt="20-camera desktop"></a> |

- [ ] **21-camera-options 촬영 화면 · 옵션 펼침** (Camera · options open) — 좁은 화면에서 촬영 옵션(타이머·필터 등) 버튼을 눌러 펼친 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/21-camera-options/iphone.jpg"><img src="thumbs/21-camera-options-iphone.jpg" width="220" alt="21-camera-options iphone"></a> | — 이 크기에는 없음 | — 이 크기에는 없음 |

- [ ] **22-camera-countdown 촬영 중 · 카운트다운** (Shooting · countdown) — 촬영 시작을 누른 뒤 숫자가 세어지는 상태 (구도 안내선 켬).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/22-camera-countdown/iphone.jpg"><img src="thumbs/22-camera-countdown-iphone.jpg" width="220" alt="22-camera-countdown iphone"></a> | <a href="screens/shoot/22-camera-countdown/ipad.jpg"><img src="thumbs/22-camera-countdown-ipad.jpg" width="280" alt="22-camera-countdown ipad"></a> | <a href="screens/shoot/22-camera-countdown/desktop.jpg"><img src="thumbs/22-camera-countdown-desktop.jpg" width="360" alt="22-camera-countdown desktop"></a> |

- [ ] **23-camera-shots 촬영 중 · 몇 장 찍힌 뒤** (Shooting · after a few shots) — 연속 촬영 중간: 아래 썸네일 줄에 찍힌 사진이 채워진 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/23-camera-shots/iphone.jpg"><img src="thumbs/23-camera-shots-iphone.jpg" width="220" alt="23-camera-shots iphone"></a> | <a href="screens/shoot/23-camera-shots/ipad.jpg"><img src="thumbs/23-camera-shots-ipad.jpg" width="280" alt="23-camera-shots ipad"></a> | <a href="screens/shoot/23-camera-shots/desktop.jpg"><img src="thumbs/23-camera-shots-desktop.jpg" width="360" alt="23-camera-shots desktop"></a> |

- [ ] **24-shoot-options 촬영 옵션 페이지** (Shooting options page) — 촬영 화면의 "⚙︎ 촬영 옵션"을 누르면 열리는 페이지 (타이머, 필터, 기본 모양, 움직이는 네컷, 포즈 가이드 …).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/24-shoot-options/iphone.jpg"><img src="thumbs/24-shoot-options-iphone.jpg" width="220" alt="24-shoot-options iphone"></a><br><a href="screens/shoot/24-shoot-options/iphone-full.jpg">전체</a> | <a href="screens/shoot/24-shoot-options/ipad.jpg"><img src="thumbs/24-shoot-options-ipad.jpg" width="280" alt="24-shoot-options ipad"></a><br><a href="screens/shoot/24-shoot-options/ipad-full.jpg">전체</a> | <a href="screens/shoot/24-shoot-options/desktop.jpg"><img src="thumbs/24-shoot-options-desktop.jpg" width="360" alt="24-shoot-options desktop"></a><br><a href="screens/shoot/24-shoot-options/desktop-full.jpg">전체</a> |

- [ ] **25-select 사진 고르기 · 선택 전** (Pick photos · none picked) — 8장을 찍은 뒤 4장을 고르는 화면. 앞의 4장, 랜덤, 이 컷만 다시 찍기.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/25-select/iphone.jpg"><img src="thumbs/25-select-iphone.jpg" width="220" alt="25-select iphone"></a> | <a href="screens/shoot/25-select/ipad.jpg"><img src="thumbs/25-select-ipad.jpg" width="280" alt="25-select ipad"></a> | <a href="screens/shoot/25-select/desktop.jpg"><img src="thumbs/25-select-desktop.jpg" width="360" alt="25-select desktop"></a> |

- [ ] **26-select-picked 사진 고르기 · 4장 고름** (Pick photos · four picked) — 4장을 고른 상태 (번호 표시, 꾸미러 가기 버튼 활성).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/shoot/26-select-picked/iphone.jpg"><img src="thumbs/26-select-picked-iphone.jpg" width="220" alt="26-select-picked iphone"></a> | <a href="screens/shoot/26-select-picked/ipad.jpg"><img src="thumbs/26-select-picked-ipad.jpg" width="280" alt="26-select-picked ipad"></a> | <a href="screens/shoot/26-select-picked/desktop.jpg"><img src="thumbs/26-select-picked-desktop.jpg" width="360" alt="26-select-picked desktop"></a> |

<a id="area-edit"></a>

## 꾸미기 · 결과 만들기 · Decorate & outputs

- [ ] **30-edit-frame 꾸미기 · 프레임 탭** (Decorate · Frame tab) — 사진 고르기 → 꾸미러 가기. 큰 미리보기 + 탭(프레임·배경·장식·글자·사진·스티커·낙서·만들기·내 프레임) + 저장 버튼들.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/30-edit-frame/iphone.jpg"><img src="thumbs/30-edit-frame-iphone.jpg" width="220" alt="30-edit-frame iphone"></a> | <a href="screens/edit/30-edit-frame/ipad.jpg"><img src="thumbs/30-edit-frame-ipad.jpg" width="280" alt="30-edit-frame ipad"></a> | <a href="screens/edit/30-edit-frame/desktop.jpg"><img src="thumbs/30-edit-frame-desktop.jpg" width="360" alt="30-edit-frame desktop"></a> |

- [ ] **31-edit-bg 꾸미기 · 배경 탭** (Decorate · Background tab) — 꾸미기 화면에서 "배경" 탭을 연 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/31-edit-bg/iphone.jpg"><img src="thumbs/31-edit-bg-iphone.jpg" width="220" alt="31-edit-bg iphone"></a> | <a href="screens/edit/31-edit-bg/ipad.jpg"><img src="thumbs/31-edit-bg-ipad.jpg" width="280" alt="31-edit-bg ipad"></a> | <a href="screens/edit/31-edit-bg/desktop.jpg"><img src="thumbs/31-edit-bg-desktop.jpg" width="360" alt="31-edit-bg desktop"></a> |

- [ ] **32-edit-deco 꾸미기 · 장식 탭** (Decorate · Decorations tab) — 꾸미기 화면에서 "장식" 탭을 연 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/32-edit-deco/iphone.jpg"><img src="thumbs/32-edit-deco-iphone.jpg" width="220" alt="32-edit-deco iphone"></a> | <a href="screens/edit/32-edit-deco/ipad.jpg"><img src="thumbs/32-edit-deco-ipad.jpg" width="280" alt="32-edit-deco ipad"></a> | <a href="screens/edit/32-edit-deco/desktop.jpg"><img src="thumbs/32-edit-deco-desktop.jpg" width="360" alt="32-edit-deco desktop"></a> |

- [ ] **33-edit-text 꾸미기 · 글자 탭** (Decorate · Text tab) — 꾸미기 화면에서 "글자" 탭을 연 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/33-edit-text/iphone.jpg"><img src="thumbs/33-edit-text-iphone.jpg" width="220" alt="33-edit-text iphone"></a> | <a href="screens/edit/33-edit-text/ipad.jpg"><img src="thumbs/33-edit-text-ipad.jpg" width="280" alt="33-edit-text ipad"></a> | <a href="screens/edit/33-edit-text/desktop.jpg"><img src="thumbs/33-edit-text-desktop.jpg" width="360" alt="33-edit-text desktop"></a> |

- [ ] **34-edit-photo 꾸미기 · 사진 탭** (Decorate · Photo tab) — 꾸미기 화면에서 "사진" 탭을 연 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/34-edit-photo/iphone.jpg"><img src="thumbs/34-edit-photo-iphone.jpg" width="220" alt="34-edit-photo iphone"></a> | <a href="screens/edit/34-edit-photo/ipad.jpg"><img src="thumbs/34-edit-photo-ipad.jpg" width="280" alt="34-edit-photo ipad"></a> | <a href="screens/edit/34-edit-photo/desktop.jpg"><img src="thumbs/34-edit-photo-desktop.jpg" width="360" alt="34-edit-photo desktop"></a> |

- [ ] **35-edit-sticker 꾸미기 · 스티커 탭** (Decorate · Stickers tab) — 꾸미기 화면에서 "스티커" 탭을 연 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/35-edit-sticker/iphone.jpg"><img src="thumbs/35-edit-sticker-iphone.jpg" width="220" alt="35-edit-sticker iphone"></a> | <a href="screens/edit/35-edit-sticker/ipad.jpg"><img src="thumbs/35-edit-sticker-ipad.jpg" width="280" alt="35-edit-sticker ipad"></a> | <a href="screens/edit/35-edit-sticker/desktop.jpg"><img src="thumbs/35-edit-sticker-desktop.jpg" width="360" alt="35-edit-sticker desktop"></a> |

- [ ] **35b-edit-sticker-placed 꾸미기 · 스티커를 붙인 상태** (Decorate · sticker placed) — 스티커를 눌러 사진 위에 붙인 상태 (끌어서 옮기고 크기 조절).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/35b-edit-sticker-placed/iphone.jpg"><img src="thumbs/35b-edit-sticker-placed-iphone.jpg" width="220" alt="35b-edit-sticker-placed iphone"></a> | <a href="screens/edit/35b-edit-sticker-placed/ipad.jpg"><img src="thumbs/35b-edit-sticker-placed-ipad.jpg" width="280" alt="35b-edit-sticker-placed ipad"></a> | <a href="screens/edit/35b-edit-sticker-placed/desktop.jpg"><img src="thumbs/35b-edit-sticker-placed-desktop.jpg" width="360" alt="35b-edit-sticker-placed desktop"></a> |

- [ ] **36-edit-doodle 꾸미기 · 낙서 탭** (Decorate · Doodle tab) — 꾸미기 화면에서 "낙서" 탭을 연 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/36-edit-doodle/iphone.jpg"><img src="thumbs/36-edit-doodle-iphone.jpg" width="220" alt="36-edit-doodle iphone"></a> | <a href="screens/edit/36-edit-doodle/ipad.jpg"><img src="thumbs/36-edit-doodle-ipad.jpg" width="280" alt="36-edit-doodle ipad"></a> | <a href="screens/edit/36-edit-doodle/desktop.jpg"><img src="thumbs/36-edit-doodle-desktop.jpg" width="360" alt="36-edit-doodle desktop"></a> |

- [ ] **36b-edit-doodle-drawn 꾸미기 · 낙서한 상태** (Decorate · doodle drawn) — 낙서 탭에서 펜으로 사진 위에 그린 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/36b-edit-doodle-drawn/iphone.jpg"><img src="thumbs/36b-edit-doodle-drawn-iphone.jpg" width="220" alt="36b-edit-doodle-drawn iphone"></a> | <a href="screens/edit/36b-edit-doodle-drawn/ipad.jpg"><img src="thumbs/36b-edit-doodle-drawn-ipad.jpg" width="280" alt="36b-edit-doodle-drawn ipad"></a> | <a href="screens/edit/36b-edit-doodle-drawn/desktop.jpg"><img src="thumbs/36b-edit-doodle-drawn-desktop.jpg" width="360" alt="36b-edit-doodle-drawn desktop"></a> |

- [ ] **37-edit-make 꾸미기 · 만들기 탭** (Decorate · 만들기 tab) — 꾸미기 화면에서 "만들기" 탭을 연 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/37-edit-make/iphone.jpg"><img src="thumbs/37-edit-make-iphone.jpg" width="220" alt="37-edit-make iphone"></a> | <a href="screens/edit/37-edit-make/ipad.jpg"><img src="thumbs/37-edit-make-ipad.jpg" width="280" alt="37-edit-make ipad"></a> | <a href="screens/edit/37-edit-make/desktop.jpg"><img src="thumbs/37-edit-make-desktop.jpg" width="360" alt="37-edit-make desktop"></a> |

- [ ] **38-edit-mine 꾸미기 · 내 프레임 탭** (Decorate · My frames tab) — 꾸미기 화면에서 "내 프레임" 탭을 연 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/38-edit-mine/iphone.jpg"><img src="thumbs/38-edit-mine-iphone.jpg" width="220" alt="38-edit-mine iphone"></a> | <a href="screens/edit/38-edit-mine/ipad.jpg"><img src="thumbs/38-edit-mine-ipad.jpg" width="280" alt="38-edit-mine ipad"></a> | <a href="screens/edit/38-edit-mine/desktop.jpg"><img src="thumbs/38-edit-mine-desktop.jpg" width="360" alt="38-edit-mine desktop"></a> |

- [ ] **39-edit-more 꾸미기 · 저장 더 보기** (Decorate · more save options) — 좁은 화면에서 저장 버튼 옆 ⋯ 를 눌러 나머지 버튼(JPG, 복사, 인쇄 …)을 펼친 상태.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/39-edit-more/iphone.jpg"><img src="thumbs/39-edit-more-iphone.jpg" width="220" alt="39-edit-more iphone"></a> | — 이 크기에는 없음 | — 이 크기에는 없음 |

- [ ] **40-share-qr QR로 핸드폰에 받기** (Get it on your phone (QR)) — 꾸미기의 "📱 QR로 핸드폰에 받기". 다른 폰으로 QR을 찍어 사진·영상을 받아요.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/40-share-qr/iphone.jpg"><img src="thumbs/40-share-qr-iphone.jpg" width="220" alt="40-share-qr iphone"></a> | <a href="screens/edit/40-share-qr/ipad.jpg"><img src="thumbs/40-share-qr-ipad.jpg" width="280" alt="40-share-qr ipad"></a> | <a href="screens/edit/40-share-qr/desktop.jpg"><img src="thumbs/40-share-qr-desktop.jpg" width="360" alt="40-share-qr desktop"></a> |

- [ ] **41-more-makers ✨ 더 만들기** (More things to make) — 꾸미기의 "✨ 더 만들기" — GIF, 카드, 플립북, 3D 틸트, 코디 색 등 모음.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/41-more-makers/iphone.jpg"><img src="thumbs/41-more-makers-iphone.jpg" width="220" alt="41-more-makers iphone"></a> | <a href="screens/edit/41-more-makers/ipad.jpg"><img src="thumbs/41-more-makers-ipad.jpg" width="280" alt="41-more-makers ipad"></a> | <a href="screens/edit/41-more-makers/desktop.jpg"><img src="thumbs/41-more-makers-desktop.jpg" width="360" alt="41-more-makers desktop"></a> |

- [ ] **42-motion-gif 움직이는 네컷 (GIF·영상)** (Moving 4-cut (GIF/video)) — "🎞️ 움직이는 네컷" — 찍는 동안 녹화한 짧은 클립으로 GIF/영상 만들기.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/42-motion-gif/iphone.jpg"><img src="thumbs/42-motion-gif-iphone.jpg" width="220" alt="42-motion-gif iphone"></a> | <a href="screens/edit/42-motion-gif/ipad.jpg"><img src="thumbs/42-motion-gif-ipad.jpg" width="280" alt="42-motion-gif ipad"></a> | <a href="screens/edit/42-motion-gif/desktop.jpg"><img src="thumbs/42-motion-gif-desktop.jpg" width="360" alt="42-motion-gif desktop"></a> |

- [ ] **43-cards 카드 만들기** (Cards) — 네컷으로 엽서·카드·PDF를 만드는 창.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/43-cards/iphone.jpg"><img src="thumbs/43-cards-iphone.jpg" width="220" alt="43-cards iphone"></a> | <a href="screens/edit/43-cards/ipad.jpg"><img src="thumbs/43-cards-ipad.jpg" width="280" alt="43-cards ipad"></a> | <a href="screens/edit/43-cards/desktop.jpg"><img src="thumbs/43-cards-desktop.jpg" width="360" alt="43-cards desktop"></a> |

- [ ] **44-flipbook 플립북** (Flipbook) — 찍은 8장으로 넘기는 플립북(영상·GIF) 만들기.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/44-flipbook/iphone.jpg"><img src="thumbs/44-flipbook-iphone.jpg" width="220" alt="44-flipbook iphone"></a> | <a href="screens/edit/44-flipbook/ipad.jpg"><img src="thumbs/44-flipbook-ipad.jpg" width="280" alt="44-flipbook ipad"></a> | <a href="screens/edit/44-flipbook/desktop.jpg"><img src="thumbs/44-flipbook-desktop.jpg" width="360" alt="44-flipbook desktop"></a> |

- [ ] **45-message-voice 사진 속 메시지 · 음성** (Message in the photo · voice) — "메시지 넣기" — 음성 메시지를 녹음해 프레임 구석 QR로 넣기.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/45-message-voice/iphone.jpg"><img src="thumbs/45-message-voice-iphone.jpg" width="220" alt="45-message-voice iphone"></a> | <a href="screens/edit/45-message-voice/ipad.jpg"><img src="thumbs/45-message-voice-ipad.jpg" width="280" alt="45-message-voice ipad"></a> | <a href="screens/edit/45-message-voice/desktop.jpg"><img src="thumbs/45-message-voice-desktop.jpg" width="360" alt="45-message-voice desktop"></a> |

- [ ] **46-message-video 사진 속 메시지 · 영상** (Message in the photo · video) — 같은 창의 영상 메시지 녹화.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/46-message-video/iphone.jpg"><img src="thumbs/46-message-video-iphone.jpg" width="220" alt="46-message-video iphone"></a> | <a href="screens/edit/46-message-video/ipad.jpg"><img src="thumbs/46-message-video-ipad.jpg" width="280" alt="46-message-video ipad"></a> | <a href="screens/edit/46-message-video/desktop.jpg"><img src="thumbs/46-message-video-desktop.jpg" width="360" alt="46-message-video desktop"></a> |

- [ ] **47-gift-make 선물 링크 만들기** (Gift link (scratch card)) — "긁어서 여는 선물 링크 만들기" — 받는 사람이 긁어서 여는 링크.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/47-gift-make/iphone.jpg"><img src="thumbs/47-gift-make-iphone.jpg" width="220" alt="47-gift-make iphone"></a> | <a href="screens/edit/47-gift-make/ipad.jpg"><img src="thumbs/47-gift-make-ipad.jpg" width="280" alt="47-gift-make ipad"></a> | <a href="screens/edit/47-gift-make/desktop.jpg"><img src="thumbs/47-gift-make-desktop.jpg" width="360" alt="47-gift-make desktop"></a> |

- [ ] **48-capsule-make 타임캡슐 (1년 뒤에 다시 찍기)** (Time capsule) — "⏳ 1년 뒤에 다시 찍기" — 1년 뒤 알림과 함께 비교 촬영.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/48-capsule-make/iphone.jpg"><img src="thumbs/48-capsule-make-iphone.jpg" width="220" alt="48-capsule-make iphone"></a> | <a href="screens/edit/48-capsule-make/ipad.jpg"><img src="thumbs/48-capsule-make-ipad.jpg" width="280" alt="48-capsule-make ipad"></a> | <a href="screens/edit/48-capsule-make/desktop.jpg"><img src="thumbs/48-capsule-make-desktop.jpg" width="360" alt="48-capsule-make desktop"></a> |

- [ ] **49-tilt 3D 틸트 사진** (3D tilt) — 기울이면 움직이는 입체 네컷 만들기.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/49-tilt/iphone.jpg"><img src="thumbs/49-tilt-iphone.jpg" width="220" alt="49-tilt iphone"></a> | <a href="screens/edit/49-tilt/ipad.jpg"><img src="thumbs/49-tilt-ipad.jpg" width="280" alt="49-tilt ipad"></a> | <a href="screens/edit/49-tilt/desktop.jpg"><img src="thumbs/49-tilt-desktop.jpg" width="360" alt="49-tilt desktop"></a> |

- [ ] **50-outfit 코디 색 추천** (Outfit colours) — 옷 색을 읽어 프레임 색 조합을 추천해요.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/50-outfit/iphone.jpg"><img src="thumbs/50-outfit-iphone.jpg" width="220" alt="50-outfit iphone"></a> | <a href="screens/edit/50-outfit/ipad.jpg"><img src="thumbs/50-outfit-ipad.jpg" width="280" alt="50-outfit ipad"></a> | <a href="screens/edit/50-outfit/desktop.jpg"><img src="thumbs/50-outfit-desktop.jpg" width="360" alt="50-outfit desktop"></a> |

- [ ] **51-stamp 날짜·날씨 도장** (Date & weather stamp) — 사진에 찍히는 날짜·날씨 도장 설정.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/51-stamp/iphone.jpg"><img src="thumbs/51-stamp-iphone.jpg" width="220" alt="51-stamp iphone"></a> | <a href="screens/edit/51-stamp/ipad.jpg"><img src="thumbs/51-stamp-ipad.jpg" width="280" alt="51-stamp ipad"></a> | <a href="screens/edit/51-stamp/desktop.jpg"><img src="thumbs/51-stamp-desktop.jpg" width="360" alt="51-stamp desktop"></a> |

- [ ] **52-pet 반려동물과 찍기** (Shoot with pets) — 소리로 시선을 끄는 반려동물 모드.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/52-pet/iphone.jpg"><img src="thumbs/52-pet-iphone.jpg" width="220" alt="52-pet iphone"></a> | <a href="screens/edit/52-pet/ipad.jpg"><img src="thumbs/52-pet-ipad.jpg" width="280" alt="52-pet ipad"></a> | <a href="screens/edit/52-pet/desktop.jpg"><img src="thumbs/52-pet-desktop.jpg" width="360" alt="52-pet desktop"></a> |

- [ ] **53-remote-host 폰으로 셔터 (호스트 QR)** (Phone as remote shutter (host)) — 촬영 화면의 "📱 폰으로 셔터" — 다른 폰을 리모컨으로 연결하는 QR.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/53-remote-host/iphone.jpg"><img src="thumbs/53-remote-host-iphone.jpg" width="220" alt="53-remote-host iphone"></a> | <a href="screens/edit/53-remote-host/ipad.jpg"><img src="thumbs/53-remote-host-ipad.jpg" width="280" alt="53-remote-host ipad"></a> | <a href="screens/edit/53-remote-host/desktop.jpg"><img src="thumbs/53-remote-host-desktop.jpg" width="360" alt="53-remote-host desktop"></a> |

- [ ] **54-paywall-watermark 워터마크 없애기 → 요금제** (Remove watermark → plans) — 꾸미기의 "워터마크 없애기" (무료 사용자). 요금제 시트가 열려요.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/54-paywall-watermark/iphone.jpg"><img src="thumbs/54-paywall-watermark-iphone.jpg" width="220" alt="54-paywall-watermark iphone"></a> | <a href="screens/edit/54-paywall-watermark/ipad.jpg"><img src="thumbs/54-paywall-watermark-ipad.jpg" width="280" alt="54-paywall-watermark ipad"></a> | <a href="screens/edit/54-paywall-watermark/desktop.jpg"><img src="thumbs/54-paywall-watermark-desktop.jpg" width="360" alt="54-paywall-watermark desktop"></a> |

- [ ] **55-edit-free 꾸미기 · 무료 사용자** (Decorate · free plan) — 무료 사용자의 꾸미기 화면 (워터마크, 잠긴 프레임 표시).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/edit/55-edit-free/iphone.jpg"><img src="thumbs/55-edit-free-iphone.jpg" width="220" alt="55-edit-free iphone"></a> | <a href="screens/edit/55-edit-free/ipad.jpg"><img src="thumbs/55-edit-free-ipad.jpg" width="280" alt="55-edit-free ipad"></a> | <a href="screens/edit/55-edit-free/desktop.jpg"><img src="thumbs/55-edit-free-desktop.jpg" width="360" alt="55-edit-free desktop"></a> |

<a id="area-gallery"></a>

## 갤러리 · 우리 앨범 · Gallery & albums

- [ ] **60-gallery-empty 갤러리 · 비어 있음** (Gallery · empty) — 아래 탭 "갤러리" — 아직 저장한 사진이 없을 때.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/gallery/60-gallery-empty/iphone.jpg"><img src="thumbs/60-gallery-empty-iphone.jpg" width="220" alt="60-gallery-empty iphone"></a> | <a href="screens/gallery/60-gallery-empty/ipad.jpg"><img src="thumbs/60-gallery-empty-ipad.jpg" width="280" alt="60-gallery-empty ipad"></a> | <a href="screens/gallery/60-gallery-empty/desktop.jpg"><img src="thumbs/60-gallery-empty-desktop.jpg" width="360" alt="60-gallery-empty desktop"></a> |

- [ ] **61-gallery 갤러리 · 사진 있음** (Gallery · with photos) — 저장한 네컷이 이 기기에 모인 갤러리 (계정별).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/gallery/61-gallery/iphone.jpg"><img src="thumbs/61-gallery-iphone.jpg" width="220" alt="61-gallery iphone"></a><br><a href="screens/gallery/61-gallery/iphone-full.jpg">전체</a> | <a href="screens/gallery/61-gallery/ipad.jpg"><img src="thumbs/61-gallery-ipad.jpg" width="280" alt="61-gallery ipad"></a> | <a href="screens/gallery/61-gallery/desktop.jpg"><img src="thumbs/61-gallery-desktop.jpg" width="360" alt="61-gallery desktop"></a> |

- [ ] **62-gallery-viewer 갤러리 · 사진 보기** (Gallery · photo viewer) — 갤러리에서 사진을 누르면 열리는 크게 보기 (공유, 저장, 앨범에 넣기, 지우기 …).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/gallery/62-gallery-viewer/iphone.jpg"><img src="thumbs/62-gallery-viewer-iphone.jpg" width="220" alt="62-gallery-viewer iphone"></a> | <a href="screens/gallery/62-gallery-viewer/ipad.jpg"><img src="thumbs/62-gallery-viewer-ipad.jpg" width="280" alt="62-gallery-viewer ipad"></a> | <a href="screens/gallery/62-gallery-viewer/desktop.jpg"><img src="thumbs/62-gallery-viewer-desktop.jpg" width="360" alt="62-gallery-viewer desktop"></a> |

- [ ] **63-our-album 우리 앨범** (Our album) — 같은 친구·커플끼리 찍은 네컷을 묶어 책처럼 보는 우리 앨범 (함께 탭 카드 또는 갤러리). _어두운 배경은 지금 화면 그대로예요._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/gallery/63-our-album/iphone.jpg"><img src="thumbs/63-our-album-iphone.jpg" width="220" alt="63-our-album iphone"></a> | <a href="screens/gallery/63-our-album/ipad.jpg"><img src="thumbs/63-our-album-ipad.jpg" width="280" alt="63-our-album ipad"></a> | <a href="screens/gallery/63-our-album/desktop.jpg"><img src="thumbs/63-our-album-desktop.jpg" width="360" alt="63-our-album desktop"></a> |

- [ ] **63b-our-album-book 우리 앨범 · 책으로 보기** (Our album · book view) — 우리 앨범에서 그룹을 열면 날짜순으로 넘겨 보는 책 화면.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/gallery/63b-our-album-book/iphone.jpg"><img src="thumbs/63b-our-album-book-iphone.jpg" width="220" alt="63b-our-album-book iphone"></a> | <a href="screens/gallery/63b-our-album-book/ipad.jpg"><img src="thumbs/63b-our-album-book-ipad.jpg" width="280" alt="63b-our-album-book ipad"></a> | <a href="screens/gallery/63b-our-album-book/desktop.jpg"><img src="thumbs/63b-our-album-book-desktop.jpg" width="360" alt="63b-our-album-book desktop"></a> |

- [ ] **64-album-tag 앨범에 넣기** (Add to album) — 사진 보기의 "앨범에 넣기" — 그룹을 고르거나 새로 만드는 창.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/gallery/64-album-tag/iphone.jpg"><img src="thumbs/64-album-tag-iphone.jpg" width="220" alt="64-album-tag iphone"></a> | <a href="screens/gallery/64-album-tag/ipad.jpg"><img src="thumbs/64-album-tag-ipad.jpg" width="280" alt="64-album-tag ipad"></a> | <a href="screens/gallery/64-album-tag/desktop.jpg"><img src="thumbs/64-album-tag-desktop.jpg" width="360" alt="64-album-tag desktop"></a> |

<a id="area-together"></a>

## 함께 (친구 · 행사) · Together (friends & events)

- [ ] **70-together 함께 탭 · 프로** (Together tab · Pro) — 아래 탭 "함께" — 친구와(같이 찍기·릴레이·리모컨), 행사(손님 폰·행사 모드·행사 맞춤), 더 즐기기.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/70-together/iphone.jpg"><img src="thumbs/70-together-iphone.jpg" width="220" alt="70-together iphone"></a><br><a href="screens/together/70-together/iphone-full.jpg">전체</a> | <a href="screens/together/70-together/ipad.jpg"><img src="thumbs/70-together-ipad.jpg" width="280" alt="70-together ipad"></a> | <a href="screens/together/70-together/desktop.jpg"><img src="thumbs/70-together-desktop.jpg" width="360" alt="70-together desktop"></a> |

- [ ] **70b-together-free 함께 탭 · 무료** (Together tab · free plan) — 무료 사용자의 함께 탭 (친구와 기능은 프로에서만 보여요).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/70b-together-free/iphone.jpg"><img src="thumbs/70b-together-free-iphone.jpg" width="220" alt="70b-together-free iphone"></a> | <a href="screens/together/70b-together-free/ipad.jpg"><img src="thumbs/70b-together-free-ipad.jpg" width="280" alt="70b-together-free ipad"></a> | <a href="screens/together/70b-together-free/desktop.jpg"><img src="thumbs/70b-together-free-desktop.jpg" width="360" alt="70b-together-free desktop"></a> |

- [ ] **70c-together-signedout 함께 탭 · 로그인 전** (Together tab · signed out) — 로그인 전 함께 탭 (행사 모드는 로그인 뒤에 보여요).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/70c-together-signedout/iphone.jpg"><img src="thumbs/70c-together-signedout-iphone.jpg" width="220" alt="70c-together-signedout iphone"></a> | <a href="screens/together/70c-together-signedout/ipad.jpg"><img src="thumbs/70c-together-signedout-ipad.jpg" width="280" alt="70c-together-signedout ipad"></a> | <a href="screens/together/70c-together-signedout/desktop.jpg"><img src="thumbs/70c-together-signedout-desktop.jpg" width="360" alt="70c-together-signedout desktop"></a> |

- [ ] **71-duo 멀리 있는 친구와 같이 찍기** (Shoot together remotely) — 함께 > "멀리 있는 친구와 같이 찍기" — 코드 하나로 두 카메라를 한 프레임에.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/71-duo/iphone.jpg"><img src="thumbs/71-duo-iphone.jpg" width="220" alt="71-duo iphone"></a> | <a href="screens/together/71-duo/ipad.jpg"><img src="thumbs/71-duo-ipad.jpg" width="280" alt="71-duo ipad"></a> | <a href="screens/together/71-duo/desktop.jpg"><img src="thumbs/71-duo-desktop.jpg" width="360" alt="71-duo desktop"></a> |

- [ ] **71a-duo-host 같이 찍기 · 방 만들기 (코드 대기)** (Shoot together · host waiting) — 같이 찍기 > 방 만들기 — 친구에게 줄 코드와 QR을 보여주며 기다리는 상태. _친구가 들어오기 전, 기다리는 상태예요._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/71a-duo-host/iphone.jpg"><img src="thumbs/71a-duo-host-iphone.jpg" width="220" alt="71a-duo-host iphone"></a> | <a href="screens/together/71a-duo-host/ipad.jpg"><img src="thumbs/71a-duo-host-ipad.jpg" width="280" alt="71a-duo-host ipad"></a> | <a href="screens/together/71a-duo-host/desktop.jpg"><img src="thumbs/71a-duo-host-desktop.jpg" width="360" alt="71a-duo-host desktop"></a> |

- [ ] **71b-duo-join 같이 찍기 · 코드로 참여** (Shoot together · join with code) — 같이 찍기 > 코드 입력 — 친구가 준 코드로 들어가는 화면.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/71b-duo-join/iphone.jpg"><img src="thumbs/71b-duo-join-iphone.jpg" width="220" alt="71b-duo-join iphone"></a> | <a href="screens/together/71b-duo-join/ipad.jpg"><img src="thumbs/71b-duo-join-ipad.jpg" width="280" alt="71b-duo-join ipad"></a> | <a href="screens/together/71b-duo-join/desktop.jpg"><img src="thumbs/71b-duo-join-desktop.jpg" width="360" alt="71b-duo-join desktop"></a> |

- [ ] **72-relay 릴레이 네컷** (Relay 4-cut) — 함께 > "릴레이 네컷" — 링크로 친구들이 한 컷씩 채우기.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/72-relay/iphone.jpg"><img src="thumbs/72-relay-iphone.jpg" width="220" alt="72-relay iphone"></a><br><a href="screens/together/72-relay/iphone-full.jpg">전체</a> | <a href="screens/together/72-relay/ipad.jpg"><img src="thumbs/72-relay-ipad.jpg" width="280" alt="72-relay ipad"></a> | <a href="screens/together/72-relay/desktop.jpg"><img src="thumbs/72-relay-desktop.jpg" width="360" alt="72-relay desktop"></a><br><a href="screens/together/72-relay/desktop-full.jpg">전체</a> |

- [ ] **73-remote 폰을 리모컨으로** (Phone as remote) — 함께 > "폰을 리모컨으로".

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/73-remote/iphone.jpg"><img src="thumbs/73-remote-iphone.jpg" width="220" alt="73-remote iphone"></a> | <a href="screens/together/73-remote/ipad.jpg"><img src="thumbs/73-remote-ipad.jpg" width="280" alt="73-remote ipad"></a> | <a href="screens/together/73-remote/desktop.jpg"><img src="thumbs/73-remote-desktop.jpg" width="360" alt="73-remote desktop"></a> |

- [ ] **74-guest-phones 손님 폰으로 찍기 (호스트)** (Guest phones (host)) — 함께 > "손님 폰으로 찍기" — QR 하나로 손님 사진이 이 화면에 모여요. _손님이 아직 없는 상태예요._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/74-guest-phones/iphone.jpg"><img src="thumbs/74-guest-phones-iphone.jpg" width="220" alt="74-guest-phones iphone"></a><br><a href="screens/together/74-guest-phones/iphone-full.jpg">전체</a> | <a href="screens/together/74-guest-phones/ipad.jpg"><img src="thumbs/74-guest-phones-ipad.jpg" width="280" alt="74-guest-phones ipad"></a> | <a href="screens/together/74-guest-phones/desktop.jpg"><img src="thumbs/74-guest-phones-desktop.jpg" width="360" alt="74-guest-phones desktop"></a> |

- [ ] **75-event-mode 행사 모드 설정** (Event mode) — 함께 > "행사 모드" — PIN으로 잠그고 손님을 차례로 맞는 키오스크 모드.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/75-event-mode/iphone.jpg"><img src="thumbs/75-event-mode-iphone.jpg" width="220" alt="75-event-mode iphone"></a> | <a href="screens/together/75-event-mode/ipad.jpg"><img src="thumbs/75-event-mode-ipad.jpg" width="280" alt="75-event-mode ipad"></a> | <a href="screens/together/75-event-mode/desktop.jpg"><img src="thumbs/75-event-mode-desktop.jpg" width="360" alt="75-event-mode desktop"></a> |

- [ ] **76-eventkit 행사 맞춤 (행사 프레임 · 공유 앨범)** (Event kit) — 함께 > "행사 맞춤" — 행사 종류·이름·날짜로 프레임과 공유 앨범 만들기.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/76-eventkit/iphone.jpg"><img src="thumbs/76-eventkit-iphone.jpg" width="220" alt="76-eventkit iphone"></a><br><a href="screens/together/76-eventkit/iphone-full.jpg">전체</a> | <a href="screens/together/76-eventkit/ipad.jpg"><img src="thumbs/76-eventkit-ipad.jpg" width="280" alt="76-eventkit ipad"></a><br><a href="screens/together/76-eventkit/ipad-full.jpg">전체</a> | <a href="screens/together/76-eventkit/desktop.jpg"><img src="thumbs/76-eventkit-desktop.jpg" width="360" alt="76-eventkit desktop"></a><br><a href="screens/together/76-eventkit/desktop-full.jpg">전체</a> |

- [ ] **77-pose-mission 포즈 미션 게임** (Pose mission game) — 함께 > "포즈 미션 게임" — 컷마다 깜짝 미션.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/77-pose-mission/iphone.jpg"><img src="thumbs/77-pose-mission-iphone.jpg" width="220" alt="77-pose-mission iphone"></a> | <a href="screens/together/77-pose-mission/ipad.jpg"><img src="thumbs/77-pose-mission-ipad.jpg" width="280" alt="77-pose-mission ipad"></a> | <a href="screens/together/77-pose-mission/desktop.jpg"><img src="thumbs/77-pose-mission-desktop.jpg" width="360" alt="77-pose-mission desktop"></a> |

- [ ] **78-pet-mode 반려동물과 찍기** (Shoot with pets) — 함께 > "반려동물과 찍기".

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/together/78-pet-mode/iphone.jpg"><img src="thumbs/78-pet-mode-iphone.jpg" width="220" alt="78-pet-mode iphone"></a> | <a href="screens/together/78-pet-mode/ipad.jpg"><img src="thumbs/78-pet-mode-ipad.jpg" width="280" alt="78-pet-mode ipad"></a> | <a href="screens/together/78-pet-mode/desktop.jpg"><img src="thumbs/78-pet-mode-desktop.jpg" width="360" alt="78-pet-mode desktop"></a> |

<a id="area-guest"></a>

## 링크로 여는 화면 (손님 · 받는 사람) · Link-opened screens (guests & receivers)

- [ ] **80-guest-get QR로 받기 (받는 폰)** (Receive on phone) — 다른 폰이 QR을 찍고 열리는 받기 화면 (?get=…). 보내는 기기 없이 열면 연결 대기/오류 상태. _보내는 기기가 없어서 "연결하고 있어요" 대기 상태로 찍혔어요._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/guest/80-guest-get/iphone.jpg"><img src="thumbs/80-guest-get-iphone.jpg" width="220" alt="80-guest-get iphone"></a> | <a href="screens/guest/80-guest-get/ipad.jpg"><img src="thumbs/80-guest-get-ipad.jpg" width="280" alt="80-guest-get ipad"></a> | <a href="screens/guest/80-guest-get/desktop.jpg"><img src="thumbs/80-guest-get-desktop.jpg" width="360" alt="80-guest-get desktop"></a> |

- [ ] **81-guest-join 손님 폰 (행사 손님)** (Guest phone (event guest)) — 손님이 행사 QR로 연 화면 (?join=…). _행사 호스트가 없어서 연결 대기 상태예요._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/guest/81-guest-join/iphone.jpg"><img src="thumbs/81-guest-join-iphone.jpg" width="220" alt="81-guest-join iphone"></a> | <a href="screens/guest/81-guest-join/ipad.jpg"><img src="thumbs/81-guest-join-ipad.jpg" width="280" alt="81-guest-join ipad"></a> | <a href="screens/guest/81-guest-join/desktop.jpg"><img src="thumbs/81-guest-join-desktop.jpg" width="360" alt="81-guest-join desktop"></a> |

- [ ] **82-guest-remote 리모컨 폰** (Remote shutter phone) — 폰을 리모컨으로 — 리모컨 쪽 폰 화면 (?remote=…). _호스트가 없어서 "연결이 끊겼어요" 상태예요._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/guest/82-guest-remote/iphone.jpg"><img src="thumbs/82-guest-remote-iphone.jpg" width="220" alt="82-guest-remote iphone"></a> | <a href="screens/guest/82-guest-remote/ipad.jpg"><img src="thumbs/82-guest-remote-ipad.jpg" width="280" alt="82-guest-remote ipad"></a> | <a href="screens/guest/82-guest-remote/desktop.jpg"><img src="thumbs/82-guest-remote-desktop.jpg" width="360" alt="82-guest-remote desktop"></a> |

- [ ] **83-guest-duo 같이 찍기 · 손님** (Shoot together · guest) — 같이 찍기 링크로 들어온 친구 화면 (?duo=…). _코드 입력 창이 홈 위에 뜬 상태예요._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/guest/83-guest-duo/iphone.jpg"><img src="thumbs/83-guest-duo-iphone.jpg" width="220" alt="83-guest-duo iphone"></a> | <a href="screens/guest/83-guest-duo/ipad.jpg"><img src="thumbs/83-guest-duo-ipad.jpg" width="280" alt="83-guest-duo ipad"></a> | <a href="screens/guest/83-guest-duo/desktop.jpg"><img src="thumbs/83-guest-duo-desktop.jpg" width="360" alt="83-guest-duo desktop"></a> |

- [ ] **84-guest-relay 릴레이 · 친구가 연 링크** (Relay · friend link) — 릴레이 링크를 연 친구 화면 (?relay=…). 없는 링크라 오류 상태. _없는 링크라 오류 상태예요._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/guest/84-guest-relay/iphone.jpg"><img src="thumbs/84-guest-relay-iphone.jpg" width="220" alt="84-guest-relay iphone"></a> | <a href="screens/guest/84-guest-relay/ipad.jpg"><img src="thumbs/84-guest-relay-ipad.jpg" width="280" alt="84-guest-relay ipad"></a> | <a href="screens/guest/84-guest-relay/desktop.jpg"><img src="thumbs/84-guest-relay-desktop.jpg" width="360" alt="84-guest-relay desktop"></a> |

- [ ] **85-guest-gift 선물 링크 · 받는 사람** (Gift link · receiver) — 선물 링크를 연 화면 (?gift=…). 없는 링크라 오류 상태. _없는 링크라 "선물을 찾지 못했어요" 상태예요._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/guest/85-guest-gift/iphone.jpg"><img src="thumbs/85-guest-gift-iphone.jpg" width="220" alt="85-guest-gift iphone"></a> | <a href="screens/guest/85-guest-gift/ipad.jpg"><img src="thumbs/85-guest-gift-ipad.jpg" width="280" alt="85-guest-gift ipad"></a> | <a href="screens/guest/85-guest-gift/desktop.jpg"><img src="thumbs/85-guest-gift-desktop.jpg" width="360" alt="85-guest-gift desktop"></a> |

- [ ] **86-guest-msg 사진 속 메시지 · 재생** (Message playback) — QR로 연 메시지 재생 화면 (?msg=…). 없는 링크라 오류 상태. _없는 링크라 오류 상태. 지금 이 오류 카드가 동그랗게 깨져 보여요 (현재 화면 그대로)._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/guest/86-guest-msg/iphone.jpg"><img src="thumbs/86-guest-msg-iphone.jpg" width="220" alt="86-guest-msg iphone"></a> | <a href="screens/guest/86-guest-msg/ipad.jpg"><img src="thumbs/86-guest-msg-ipad.jpg" width="280" alt="86-guest-msg ipad"></a> | <a href="screens/guest/86-guest-msg/desktop.jpg"><img src="thumbs/86-guest-msg-desktop.jpg" width="360" alt="86-guest-msg desktop"></a> |

<a id="area-frame"></a>

## 프레임 · 프레임 마켓 · Frames & market

- [ ] **90-frametab-empty 프레임 탭 · 내 프레임 없음** (Frames tab · none yet) — 아래 탭 "프레임" — 아직 만든 프레임이 없을 때 (지금 테마로 / 빈 프레임에서 시작).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/90-frametab-empty/iphone.jpg"><img src="thumbs/90-frametab-empty-iphone.jpg" width="220" alt="90-frametab-empty iphone"></a> | <a href="screens/frame/90-frametab-empty/ipad.jpg"><img src="thumbs/90-frametab-empty-ipad.jpg" width="280" alt="90-frametab-empty ipad"></a> | <a href="screens/frame/90-frametab-empty/desktop.jpg"><img src="thumbs/90-frametab-empty-desktop.jpg" width="360" alt="90-frametab-empty desktop"></a> |

- [ ] **91-frame-editor 프레임 만들기 · 편집기** (Frame studio · editor) — "+ 지금 테마로 만들기" — 큰 미리보기 + 도구 패널(배경, 글자, 스티커, 로고, 사진 칸 …).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/91-frame-editor/iphone.jpg"><img src="thumbs/91-frame-editor-iphone.jpg" width="220" alt="91-frame-editor iphone"></a> | <a href="screens/frame/91-frame-editor/ipad.jpg"><img src="thumbs/91-frame-editor-ipad.jpg" width="280" alt="91-frame-editor ipad"></a> | <a href="screens/frame/91-frame-editor/desktop.jpg"><img src="thumbs/91-frame-editor-desktop.jpg" width="360" alt="91-frame-editor desktop"></a> |

- [ ] **91b-frame-editor-1 프레임 편집기 · 배경·색** (Frame studio · tool 2) — 프레임 편집기의 "배경·색" 도구.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/91b-frame-editor-1/iphone.jpg"><img src="thumbs/91b-frame-editor-1-iphone.jpg" width="220" alt="91b-frame-editor-1 iphone"></a> | <a href="screens/frame/91b-frame-editor-1/ipad.jpg"><img src="thumbs/91b-frame-editor-1-ipad.jpg" width="280" alt="91b-frame-editor-1 ipad"></a> | <a href="screens/frame/91b-frame-editor-1/desktop.jpg"><img src="thumbs/91b-frame-editor-1-desktop.jpg" width="360" alt="91b-frame-editor-1 desktop"></a> |

- [ ] **91c-frame-editor-2 프레임 편집기 · 사진 칸** (Frame studio · tool 3) — 프레임 편집기의 "사진 칸" 도구.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/91c-frame-editor-2/iphone.jpg"><img src="thumbs/91c-frame-editor-2-iphone.jpg" width="220" alt="91c-frame-editor-2 iphone"></a> | <a href="screens/frame/91c-frame-editor-2/ipad.jpg"><img src="thumbs/91c-frame-editor-2-ipad.jpg" width="280" alt="91c-frame-editor-2 ipad"></a> | <a href="screens/frame/91c-frame-editor-2/desktop.jpg"><img src="thumbs/91c-frame-editor-2-desktop.jpg" width="360" alt="91c-frame-editor-2 desktop"></a> |

- [ ] **91d-frame-editor-3 프레임 편집기 · 글자** (Frame studio · tool 4) — 프레임 편집기의 "글자" 도구.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/91d-frame-editor-3/iphone.jpg"><img src="thumbs/91d-frame-editor-3-iphone.jpg" width="220" alt="91d-frame-editor-3 iphone"></a> | <a href="screens/frame/91d-frame-editor-3/ipad.jpg"><img src="thumbs/91d-frame-editor-3-ipad.jpg" width="280" alt="91d-frame-editor-3 ipad"></a> | <a href="screens/frame/91d-frame-editor-3/desktop.jpg"><img src="thumbs/91d-frame-editor-3-desktop.jpg" width="360" alt="91d-frame-editor-3 desktop"></a> |

- [ ] **91e-frame-editor-4 프레임 편집기 · 스티커** (Frame studio · tool 5) — 프레임 편집기의 "스티커" 도구.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/91e-frame-editor-4/iphone.jpg"><img src="thumbs/91e-frame-editor-4-iphone.jpg" width="220" alt="91e-frame-editor-4 iphone"></a> | <a href="screens/frame/91e-frame-editor-4/ipad.jpg"><img src="thumbs/91e-frame-editor-4-ipad.jpg" width="280" alt="91e-frame-editor-4 ipad"></a> | <a href="screens/frame/91e-frame-editor-4/desktop.jpg"><img src="thumbs/91e-frame-editor-4-desktop.jpg" width="360" alt="91e-frame-editor-4 desktop"></a> |

- [ ] **91f-frame-editor-5 프레임 편집기 · 로고** (Frame studio · tool 6) — 프레임 편집기의 "로고" 도구.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/91f-frame-editor-5/iphone.jpg"><img src="thumbs/91f-frame-editor-5-iphone.jpg" width="220" alt="91f-frame-editor-5 iphone"></a> | <a href="screens/frame/91f-frame-editor-5/ipad.jpg"><img src="thumbs/91f-frame-editor-5-ipad.jpg" width="280" alt="91f-frame-editor-5 ipad"></a> | <a href="screens/frame/91f-frame-editor-5/desktop.jpg"><img src="thumbs/91f-frame-editor-5-desktop.jpg" width="360" alt="91f-frame-editor-5 desktop"></a> |

- [ ] **91g-frame-editor-6 프레임 편집기 · 그림** (Frame studio · tool 7) — 프레임 편집기의 "그림" 도구.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/91g-frame-editor-6/iphone.jpg"><img src="thumbs/91g-frame-editor-6-iphone.jpg" width="220" alt="91g-frame-editor-6 iphone"></a> | <a href="screens/frame/91g-frame-editor-6/ipad.jpg"><img src="thumbs/91g-frame-editor-6-ipad.jpg" width="280" alt="91g-frame-editor-6 ipad"></a> | <a href="screens/frame/91g-frame-editor-6/desktop.jpg"><img src="thumbs/91g-frame-editor-6-desktop.jpg" width="360" alt="91g-frame-editor-6 desktop"></a> |

- [ ] **92-frame-layers 프레임 편집기 · 레이어** (Frame studio · layers) — 편집기의 레이어 목록 (순서 바꾸기, 숨기기, 잠그기).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/92-frame-layers/iphone.jpg"><img src="thumbs/92-frame-layers-iphone.jpg" width="220" alt="92-frame-layers iphone"></a> | — 이 크기에는 없음 | — 이 크기에는 없음 |

- [ ] **93-frame-blank 빈 프레임에서 시작** (Start from a blank frame) — "□ 빈 프레임에서 시작" — 장식 없이 처음부터.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/93-frame-blank/iphone.jpg"><img src="thumbs/93-frame-blank-iphone.jpg" width="220" alt="93-frame-blank iphone"></a> | <a href="screens/frame/93-frame-blank/ipad.jpg"><img src="thumbs/93-frame-blank-ipad.jpg" width="280" alt="93-frame-blank ipad"></a> | <a href="screens/frame/93-frame-blank/desktop.jpg"><img src="thumbs/93-frame-blank-desktop.jpg" width="360" alt="93-frame-blank desktop"></a> |

- [ ] **94-frametab-mine 프레임 탭 · 내 프레임** (Frames tab · my frames) — 만든 프레임이 있는 내 프레임 그리드 (4/6/9컷, 모양, 공유 코드).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/94-frametab-mine/iphone.jpg"><img src="thumbs/94-frametab-mine-iphone.jpg" width="220" alt="94-frametab-mine iphone"></a><br><a href="screens/frame/94-frametab-mine/iphone-full.jpg">전체</a> | <a href="screens/frame/94-frametab-mine/ipad.jpg"><img src="thumbs/94-frametab-mine-ipad.jpg" width="280" alt="94-frametab-mine ipad"></a> | <a href="screens/frame/94-frametab-mine/desktop.jpg"><img src="thumbs/94-frametab-mine-desktop.jpg" width="360" alt="94-frametab-mine desktop"></a> |

- [ ] **95-frame-menu 내 프레임 · 메뉴** (My frame · menu) — 내 프레임 카드의 ⋯ 메뉴 (이름 바꾸기, 복제, PNG 내보내기, 지우기 …).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/95-frame-menu/iphone.jpg"><img src="thumbs/95-frame-menu-iphone.jpg" width="220" alt="95-frame-menu iphone"></a> | <a href="screens/frame/95-frame-menu/ipad.jpg"><img src="thumbs/95-frame-menu-ipad.jpg" width="280" alt="95-frame-menu ipad"></a> | <a href="screens/frame/95-frame-menu/desktop.jpg"><img src="thumbs/95-frame-menu-desktop.jpg" width="360" alt="95-frame-menu desktop"></a> |

- [ ] **95b-frame-buy 내 프레임 저장 · 결제 시트** (Save my frame · purchase sheet) — 직접 만든 프레임을 저장할 자리가 없을 때 뜨는 "내 프레임 만들기" 결제 시트 (프레임 하나 ₩4,900).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/95b-frame-buy/iphone.jpg"><img src="thumbs/95b-frame-buy-iphone.jpg" width="220" alt="95b-frame-buy iphone"></a> | <a href="screens/frame/95b-frame-buy/ipad.jpg"><img src="thumbs/95b-frame-buy-ipad.jpg" width="280" alt="95b-frame-buy ipad"></a> | <a href="screens/frame/95b-frame-buy/desktop.jpg"><img src="thumbs/95b-frame-buy-desktop.jpg" width="360" alt="95b-frame-buy desktop"></a> |

- [ ] **96-share-code 공유 코드** (Share code) — "공유 코드" — 코드로 프레임 받기/보내기 (받은 프레임은 무료).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/96-share-code/iphone.jpg"><img src="thumbs/96-share-code-iphone.jpg" width="220" alt="96-share-code iphone"></a> | <a href="screens/frame/96-share-code/ipad.jpg"><img src="thumbs/96-share-code-ipad.jpg" width="280" alt="96-share-code ipad"></a> | <a href="screens/frame/96-share-code/desktop.jpg"><img src="thumbs/96-share-code-desktop.jpg" width="360" alt="96-share-code desktop"></a> |

- [ ] **97-market 프레임 마켓** (Frame market) — 프레임 탭 위 "프레임 마켓" — 공식 프레임(무료) + 사람들이 올린 프레임, 검색·정렬.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/97-market/iphone.jpg"><img src="thumbs/97-market-iphone.jpg" width="220" alt="97-market iphone"></a><br><a href="screens/frame/97-market/iphone-full.jpg">전체</a> | <a href="screens/frame/97-market/ipad.jpg"><img src="thumbs/97-market-ipad.jpg" width="280" alt="97-market ipad"></a><br><a href="screens/frame/97-market/ipad-full.jpg">전체</a> | <a href="screens/frame/97-market/desktop.jpg"><img src="thumbs/97-market-desktop.jpg" width="360" alt="97-market desktop"></a><br><a href="screens/frame/97-market/desktop-full.jpg">전체</a> |

- [ ] **98-market-item 마켓 · 프레임 자세히** (Market · frame detail) — 마켓에서 프레임을 누르면 열리는 자세히 (미리보기, 가격 1 Moment, 리뷰, 받기/사기).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/98-market-item/iphone.jpg"><img src="thumbs/98-market-item-iphone.jpg" width="220" alt="98-market-item iphone"></a> | <a href="screens/frame/98-market-item/ipad.jpg"><img src="thumbs/98-market-item-ipad.jpg" width="280" alt="98-market-item ipad"></a> | <a href="screens/frame/98-market-item/desktop.jpg"><img src="thumbs/98-market-item-desktop.jpg" width="360" alt="98-market-item desktop"></a> |

- [ ] **98b-market-official 마켓 · 공식 프레임 자세히** (Market · official frame) — 공식 프레임(무료)의 자세히.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/98b-market-official/iphone.jpg"><img src="thumbs/98b-market-official-iphone.jpg" width="220" alt="98b-market-official iphone"></a> | <a href="screens/frame/98b-market-official/ipad.jpg"><img src="thumbs/98b-market-official-ipad.jpg" width="280" alt="98b-market-official ipad"></a> | <a href="screens/frame/98b-market-official/desktop.jpg"><img src="thumbs/98b-market-official-desktop.jpg" width="360" alt="98b-market-official desktop"></a> |

- [ ] **99-market-buy 마켓 · 사기 확인** (Market · buy confirm) — 자세히에서 사기를 누르면 뜨는 확인 시트 (Moments 잔액에서 1 Moment).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/99-market-buy/iphone.jpg"><img src="thumbs/99-market-buy-iphone.jpg" width="220" alt="99-market-buy iphone"></a> | <a href="screens/frame/99-market-buy/ipad.jpg"><img src="thumbs/99-market-buy-ipad.jpg" width="280" alt="99-market-buy ipad"></a> | <a href="screens/frame/99-market-buy/desktop.jpg"><img src="thumbs/99-market-buy-desktop.jpg" width="360" alt="99-market-buy desktop"></a> |

- [ ] **100-market-upload 마켓 · 내 프레임 올리기** (Market · upload my frame) — "＋ 내 프레임 올리기" — 프레임·제목·설명·태그·가격을 정해 판매/나눔.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/100-market-upload/iphone.jpg"><img src="thumbs/100-market-upload-iphone.jpg" width="220" alt="100-market-upload iphone"></a><br><a href="screens/frame/100-market-upload/iphone-full.jpg">전체</a> | <a href="screens/frame/100-market-upload/ipad.jpg"><img src="thumbs/100-market-upload-ipad.jpg" width="280" alt="100-market-upload ipad"></a><br><a href="screens/frame/100-market-upload/ipad-full.jpg">전체</a> | <a href="screens/frame/100-market-upload/desktop.jpg"><img src="thumbs/100-market-upload-desktop.jpg" width="360" alt="100-market-upload desktop"></a><br><a href="screens/frame/100-market-upload/desktop-full.jpg">전체</a> |

- [ ] **101-market-owned 마켓 · 받은 프레임** (Market · my received frames) — 마켓의 "받은 프레임" 정렬 탭.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/101-market-owned/iphone.jpg"><img src="thumbs/101-market-owned-iphone.jpg" width="220" alt="101-market-owned iphone"></a> | <a href="screens/frame/101-market-owned/ipad.jpg"><img src="thumbs/101-market-owned-ipad.jpg" width="280" alt="101-market-owned ipad"></a> | <a href="screens/frame/101-market-owned/desktop.jpg"><img src="thumbs/101-market-owned-desktop.jpg" width="360" alt="101-market-owned desktop"></a> |

- [ ] **102-market-seller-terms 마켓 · 판매자 등록** (Market · become a seller) — 처음 올릴 때: 판매자 이름과 판매자 약관 동의.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/frame/102-market-seller-terms/iphone.jpg"><img src="thumbs/102-market-seller-terms-iphone.jpg" width="220" alt="102-market-seller-terms iphone"></a> | <a href="screens/frame/102-market-seller-terms/ipad.jpg"><img src="thumbs/102-market-seller-terms-ipad.jpg" width="280" alt="102-market-seller-terms ipad"></a> | <a href="screens/frame/102-market-seller-terms/desktop.jpg"><img src="thumbs/102-market-seller-terms-desktop.jpg" width="360" alt="102-market-seller-terms desktop"></a> |

<a id="area-settings"></a>

## 설정 · Settings

- [ ] **110-settings 설정** (Settings) — 아래 탭 "설정" — 그룹으로 묶인 목록 (휴대폰: 목록 → 페이지, 넓은 화면: 왼쪽 목록 + 오른쪽 페이지).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/110-settings/iphone.jpg"><img src="thumbs/110-settings-iphone.jpg" width="220" alt="110-settings iphone"></a><br><a href="screens/settings/110-settings/iphone-full.jpg">전체</a> | <a href="screens/settings/110-settings/ipad.jpg"><img src="thumbs/110-settings-ipad.jpg" width="280" alt="110-settings ipad"></a> | <a href="screens/settings/110-settings/desktop.jpg"><img src="thumbs/110-settings-desktop.jpg" width="360" alt="110-settings desktop"></a><br><a href="screens/settings/110-settings/desktop-full.jpg">전체</a> |

- [ ] **111-set-pricing 설정 · 요금제** (Settings · Plans) — 설정 > 요금제 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/111-set-pricing/iphone.jpg"><img src="thumbs/111-set-pricing-iphone.jpg" width="220" alt="111-set-pricing iphone"></a><br><a href="screens/settings/111-set-pricing/iphone-full.jpg">전체</a> | <a href="screens/settings/111-set-pricing/ipad.jpg"><img src="thumbs/111-set-pricing-ipad.jpg" width="280" alt="111-set-pricing ipad"></a><br><a href="screens/settings/111-set-pricing/ipad-full.jpg">전체</a> | <a href="screens/settings/111-set-pricing/desktop.jpg"><img src="thumbs/111-set-pricing-desktop.jpg" width="360" alt="111-set-pricing desktop"></a><br><a href="screens/settings/111-set-pricing/desktop-full.jpg">전체</a> |

- [ ] **112-set-event 설정 · 행사 모드** (Settings · Event mode) — 설정 > 행사 모드 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/112-set-event/iphone.jpg"><img src="thumbs/112-set-event-iphone.jpg" width="220" alt="112-set-event iphone"></a> | <a href="screens/settings/112-set-event/ipad.jpg"><img src="thumbs/112-set-event-ipad.jpg" width="280" alt="112-set-event ipad"></a> | <a href="screens/settings/112-set-event/desktop.jpg"><img src="thumbs/112-set-event-desktop.jpg" width="360" alt="112-set-event desktop"></a> |

- [ ] **113-set-x10 설정 · 사진 속 메시지** (Settings · Message in photo) — 설정 > 사진 속 메시지 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/113-set-x10/iphone.jpg"><img src="thumbs/113-set-x10-iphone.jpg" width="220" alt="113-set-x10 iphone"></a> | <a href="screens/settings/113-set-x10/ipad.jpg"><img src="thumbs/113-set-x10-ipad.jpg" width="280" alt="113-set-x10 ipad"></a> | <a href="screens/settings/113-set-x10/desktop.jpg"><img src="thumbs/113-set-x10-desktop.jpg" width="360" alt="113-set-x10 desktop"></a> |

- [ ] **114-set-x12 설정 · 선물 링크** (Settings · Gift link) — 설정 > 선물 링크 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/114-set-x12/iphone.jpg"><img src="thumbs/114-set-x12-iphone.jpg" width="220" alt="114-set-x12 iphone"></a> | <a href="screens/settings/114-set-x12/ipad.jpg"><img src="thumbs/114-set-x12-ipad.jpg" width="280" alt="114-set-x12 ipad"></a> | <a href="screens/settings/114-set-x12/desktop.jpg"><img src="thumbs/114-set-x12-desktop.jpg" width="360" alt="114-set-x12 desktop"></a> |

- [ ] **115-set-x13 설정 · 타임캡슐** (Settings · Time capsule) — 설정 > 타임캡슐 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/115-set-x13/iphone.jpg"><img src="thumbs/115-set-x13-iphone.jpg" width="220" alt="115-set-x13 iphone"></a> | <a href="screens/settings/115-set-x13/ipad.jpg"><img src="thumbs/115-set-x13-ipad.jpg" width="280" alt="115-set-x13 ipad"></a> | <a href="screens/settings/115-set-x13/desktop.jpg"><img src="thumbs/115-set-x13-desktop.jpg" width="360" alt="115-set-x13 desktop"></a> |

- [ ] **116-set-save 설정 · 저장** (Settings · Saving) — 설정 > 저장 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/116-set-save/iphone.jpg"><img src="thumbs/116-set-save-iphone.jpg" width="220" alt="116-set-save iphone"></a> | <a href="screens/settings/116-set-save/ipad.jpg"><img src="thumbs/116-set-save-ipad.jpg" width="280" alt="116-set-save ipad"></a> | <a href="screens/settings/116-set-save/desktop.jpg"><img src="thumbs/116-set-save-desktop.jpg" width="360" alt="116-set-save desktop"></a> |

- [ ] **117-set-sound 설정 · 소리** (Settings · Sound) — 설정 > 소리 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/117-set-sound/iphone.jpg"><img src="thumbs/117-set-sound-iphone.jpg" width="220" alt="117-set-sound iphone"></a> | <a href="screens/settings/117-set-sound/ipad.jpg"><img src="thumbs/117-set-sound-ipad.jpg" width="280" alt="117-set-sound ipad"></a> | <a href="screens/settings/117-set-sound/desktop.jpg"><img src="thumbs/117-set-sound-desktop.jpg" width="360" alt="117-set-sound desktop"></a> |

- [ ] **118-set-x11 설정 · 날짜·날씨 도장** (Settings · Date & weather stamp) — 설정 > 날짜·날씨 도장 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/118-set-x11/iphone.jpg"><img src="thumbs/118-set-x11-iphone.jpg" width="220" alt="118-set-x11 iphone"></a> | <a href="screens/settings/118-set-x11/ipad.jpg"><img src="thumbs/118-set-x11-ipad.jpg" width="280" alt="118-set-x11 ipad"></a> | <a href="screens/settings/118-set-x11/desktop.jpg"><img src="thumbs/118-set-x11-desktop.jpg" width="360" alt="118-set-x11 desktop"></a> |

- [ ] **119-set-x9 설정 · 언어** (Settings · Language) — 설정 > 언어 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/119-set-x9/iphone.jpg"><img src="thumbs/119-set-x9-iphone.jpg" width="220" alt="119-set-x9 iphone"></a> | <a href="screens/settings/119-set-x9/ipad.jpg"><img src="thumbs/119-set-x9-ipad.jpg" width="280" alt="119-set-x9 ipad"></a> | <a href="screens/settings/119-set-x9/desktop.jpg"><img src="thumbs/119-set-x9-desktop.jpg" width="360" alt="119-set-x9 desktop"></a> |

- [ ] **120-set-data 설정 · 데이터** (Settings · Data) — 설정 > 데이터 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/120-set-data/iphone.jpg"><img src="thumbs/120-set-data-iphone.jpg" width="220" alt="120-set-data iphone"></a> | <a href="screens/settings/120-set-data/ipad.jpg"><img src="thumbs/120-set-data-ipad.jpg" width="280" alt="120-set-data ipad"></a> | <a href="screens/settings/120-set-data/desktop.jpg"><img src="thumbs/120-set-data-desktop.jpg" width="360" alt="120-set-data desktop"></a> |

- [ ] **121-set-app 설정 · 앱** (Settings · App) — 설정 > 앱 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/121-set-app/iphone.jpg"><img src="thumbs/121-set-app-iphone.jpg" width="220" alt="121-set-app iphone"></a> | <a href="screens/settings/121-set-app/ipad.jpg"><img src="thumbs/121-set-app-ipad.jpg" width="280" alt="121-set-app ipad"></a> | <a href="screens/settings/121-set-app/desktop.jpg"><img src="thumbs/121-set-app-desktop.jpg" width="360" alt="121-set-app desktop"></a> |

- [ ] **122-set-info 설정 · 정보** (Settings · About) — 설정 > 정보 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/settings/122-set-info/iphone.jpg"><img src="thumbs/122-set-info-iphone.jpg" width="220" alt="122-set-info iphone"></a> | <a href="screens/settings/122-set-info/ipad.jpg"><img src="thumbs/122-set-info-ipad.jpg" width="280" alt="122-set-info ipad"></a> | <a href="screens/settings/122-set-info/desktop.jpg"><img src="thumbs/122-set-info-desktop.jpg" width="360" alt="122-set-info desktop"></a> |

<a id="area-account"></a>

## 계정 · 로그인 · Account & sign-in

- [ ] **130-acct-profile 계정 · 프로필 (등록 완료·잠김)** (Account · Profile (saved, locked)) — 설정 > 계정 > 프로필. 이름·생일·이메일은 한 번 등록하면 잠겨서 읽기 전용, 전화번호와 수신 동의만 바꿀 수 있어요.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/130-acct-profile/iphone.jpg"><img src="thumbs/130-acct-profile-iphone.jpg" width="220" alt="130-acct-profile iphone"></a><br><a href="screens/account/130-acct-profile/iphone-full.jpg">전체</a> | <a href="screens/account/130-acct-profile/ipad.jpg"><img src="thumbs/130-acct-profile-ipad.jpg" width="280" alt="130-acct-profile ipad"></a> | <a href="screens/account/130-acct-profile/desktop.jpg"><img src="thumbs/130-acct-profile-desktop.jpg" width="360" alt="130-acct-profile desktop"></a><br><a href="screens/account/130-acct-profile/desktop-full.jpg">전체</a> |

- [ ] **131-acct-profile-empty 계정 · 프로필 (처음)** (Account · profile (empty)) — 처음 로그인한 사용자의 프로필 — 이름·생일·이메일·전화번호(모든 국가 번호) 입력.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/131-acct-profile-empty/iphone.jpg"><img src="thumbs/131-acct-profile-empty-iphone.jpg" width="220" alt="131-acct-profile-empty iphone"></a><br><a href="screens/account/131-acct-profile-empty/iphone-full.jpg">전체</a> | <a href="screens/account/131-acct-profile-empty/ipad.jpg"><img src="thumbs/131-acct-profile-empty-ipad.jpg" width="280" alt="131-acct-profile-empty ipad"></a> | <a href="screens/account/131-acct-profile-empty/desktop.jpg"><img src="thumbs/131-acct-profile-empty-desktop.jpg" width="360" alt="131-acct-profile-empty desktop"></a><br><a href="screens/account/131-acct-profile-empty/desktop-full.jpg">전체</a> |

- [ ] **132-lock-confirm 한 번만 등록 확인 시트** (Save-once confirm sheet) — 프로필 첫 저장 때 뜨는 확인 — 잠기는 값(이름·생일·이메일)을 보여줘요.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/132-lock-confirm/iphone.jpg"><img src="thumbs/132-lock-confirm-iphone.jpg" width="220" alt="132-lock-confirm iphone"></a> | <a href="screens/account/132-lock-confirm/ipad.jpg"><img src="thumbs/132-lock-confirm-ipad.jpg" width="280" alt="132-lock-confirm ipad"></a> | <a href="screens/account/132-lock-confirm/desktop.jpg"><img src="thumbs/132-lock-confirm-desktop.jpg" width="360" alt="132-lock-confirm desktop"></a> |

- [ ] **133-country-select 전화번호 · 국가 번호 선택** (Phone · country code) — 프로필의 국가 번호 선택 (모든 국가). 네이티브 select라 열린 목록은 OS가 그려요. _펼친 목록은 OS(iOS/브라우저)가 그려서 캡처에 안 나와요._

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/133-country-select/iphone.jpg"><img src="thumbs/133-country-select-iphone.jpg" width="220" alt="133-country-select iphone"></a> | <a href="screens/account/133-country-select/ipad.jpg"><img src="thumbs/133-country-select-ipad.jpg" width="280" alt="133-country-select ipad"></a> | <a href="screens/account/133-country-select/desktop.jpg"><img src="thumbs/133-country-select-desktop.jpg" width="360" alt="133-country-select desktop"></a> |

- [ ] **134-acct-wallet 계정 · Moments** (Account · Moments) — 설정 > 계정 > Moments — 잔액과 내역.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/134-acct-wallet/iphone.jpg"><img src="thumbs/134-acct-wallet-iphone.jpg" width="220" alt="134-acct-wallet iphone"></a><br><a href="screens/account/134-acct-wallet/iphone-full.jpg">전체</a> | <a href="screens/account/134-acct-wallet/ipad.jpg"><img src="thumbs/134-acct-wallet-ipad.jpg" width="280" alt="134-acct-wallet ipad"></a> | <a href="screens/account/134-acct-wallet/desktop.jpg"><img src="thumbs/134-acct-wallet-desktop.jpg" width="360" alt="134-acct-wallet desktop"></a><br><a href="screens/account/134-acct-wallet/desktop-full.jpg">전체</a> |

- [ ] **135-acct-perks 계정 · 혜택 (프로모 코드 · 친구 초대)** (Account · Perks (promo · invite)) — 설정 > 계정 > 혜택 — 프로모 코드 입력, 친구 초대 링크 (최대 5명).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/135-acct-perks/iphone.jpg"><img src="thumbs/135-acct-perks-iphone.jpg" width="220" alt="135-acct-perks iphone"></a><br><a href="screens/account/135-acct-perks/iphone-full.jpg">전체</a> | <a href="screens/account/135-acct-perks/ipad.jpg"><img src="thumbs/135-acct-perks-ipad.jpg" width="280" alt="135-acct-perks ipad"></a> | <a href="screens/account/135-acct-perks/desktop.jpg"><img src="thumbs/135-acct-perks-desktop.jpg" width="360" alt="135-acct-perks desktop"></a><br><a href="screens/account/135-acct-perks/desktop-full.jpg">전체</a> |

- [ ] **136-acct-owned 계정 · 구매** (Account · Purchases) — 설정 > 계정 > 구매 — 받은/산 프레임.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/136-acct-owned/iphone.jpg"><img src="thumbs/136-acct-owned-iphone.jpg" width="220" alt="136-acct-owned iphone"></a> | <a href="screens/account/136-acct-owned/ipad.jpg"><img src="thumbs/136-acct-owned-ipad.jpg" width="280" alt="136-acct-owned ipad"></a> | <a href="screens/account/136-acct-owned/desktop.jpg"><img src="thumbs/136-acct-owned-desktop.jpg" width="360" alt="136-acct-owned desktop"></a> |

- [ ] **137-acct-sales 계정 · 판매** (Account · Sales) — 설정 > 계정 > 판매 — 판매자 정보와 판매 내역.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/137-acct-sales/iphone.jpg"><img src="thumbs/137-acct-sales-iphone.jpg" width="220" alt="137-acct-sales iphone"></a><br><a href="screens/account/137-acct-sales/iphone-full.jpg">전체</a> | <a href="screens/account/137-acct-sales/ipad.jpg"><img src="thumbs/137-acct-sales-ipad.jpg" width="280" alt="137-acct-sales ipad"></a> | <a href="screens/account/137-acct-sales/desktop.jpg"><img src="thumbs/137-acct-sales-desktop.jpg" width="360" alt="137-acct-sales desktop"></a><br><a href="screens/account/137-acct-sales/desktop-full.jpg">전체</a> |

- [ ] **138-consent-sheet 광고성 정보 수신 동의 시트** (Marketing consent sheet) — 첫 로그인 뒤 한 번 뜨는 문자·이메일 수신 동의 시트 (둘 다 선택, 건너뛰기 가능).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/138-consent-sheet/iphone.jpg"><img src="thumbs/138-consent-sheet-iphone.jpg" width="220" alt="138-consent-sheet iphone"></a> | <a href="screens/account/138-consent-sheet/ipad.jpg"><img src="thumbs/138-consent-sheet-ipad.jpg" width="280" alt="138-consent-sheet ipad"></a> | <a href="screens/account/138-consent-sheet/desktop.jpg"><img src="thumbs/138-consent-sheet-desktop.jpg" width="360" alt="138-consent-sheet desktop"></a> |

- [ ] **139-login-sheet 로그인 시트** (Sign-in sheet) — 로그인 버튼을 누르면 뜨는 시트 (Google · Kakao · Apple).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/139-login-sheet/iphone.jpg"><img src="thumbs/139-login-sheet-iphone.jpg" width="220" alt="139-login-sheet iphone"></a> | <a href="screens/account/139-login-sheet/ipad.jpg"><img src="thumbs/139-login-sheet-ipad.jpg" width="280" alt="139-login-sheet ipad"></a> | <a href="screens/account/139-login-sheet/desktop.jpg"><img src="thumbs/139-login-sheet-desktop.jpg" width="360" alt="139-login-sheet desktop"></a> |

- [ ] **139b-set-account-signedout 설정 · 계정 (로그인 전)** (Settings · account (signed out)) — 로그인 전 설정 > 계정 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/139b-set-account-signedout/iphone.jpg"><img src="thumbs/139b-set-account-signedout-iphone.jpg" width="220" alt="139b-set-account-signedout iphone"></a> | <a href="screens/account/139b-set-account-signedout/ipad.jpg"><img src="thumbs/139b-set-account-signedout-ipad.jpg" width="280" alt="139b-set-account-signedout ipad"></a> | <a href="screens/account/139b-set-account-signedout/desktop.jpg"><img src="thumbs/139b-set-account-signedout-desktop.jpg" width="360" alt="139b-set-account-signedout desktop"></a> |

- [ ] **139c-auth-me 내 계정 시트 (로그인 상태)** (Account sheet (signed in)) — 로그인한 상태에서 계정 버튼/로그인 시트를 열면 보이는 내 계정 시트 (로그아웃, 계정 관리·삭제).

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/139c-auth-me/iphone.jpg"><img src="thumbs/139c-auth-me-iphone.jpg" width="220" alt="139c-auth-me iphone"></a> | <a href="screens/account/139c-auth-me/ipad.jpg"><img src="thumbs/139c-auth-me-ipad.jpg" width="280" alt="139c-auth-me ipad"></a> | <a href="screens/account/139c-auth-me/desktop.jpg"><img src="thumbs/139c-auth-me-desktop.jpg" width="360" alt="139c-auth-me desktop"></a> |

- [ ] **143-delete-account 계정 삭제 확인** (Delete account confirm) — 설정 > 계정 > 계정 삭제를 누르면 뜨는 확인 창.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/account/143-delete-account/iphone.jpg"><img src="thumbs/143-delete-account-iphone.jpg" width="220" alt="143-delete-account iphone"></a> | <a href="screens/account/143-delete-account/ipad.jpg"><img src="thumbs/143-delete-account-ipad.jpg" width="280" alt="143-delete-account ipad"></a> | <a href="screens/account/143-delete-account/desktop.jpg"><img src="thumbs/143-delete-account-desktop.jpg" width="360" alt="143-delete-account desktop"></a> |

<a id="area-plans"></a>

## 요금제 · 결제 · Plans & payment

- [ ] **140-paywall 요금제 시트 (페이월)** (Paywall sheet) — 잠긴 기능(예: 친구와 같이 찍기)을 누르면 뜨는 요금제 시트.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/plans/140-paywall/iphone.jpg"><img src="thumbs/140-paywall-iphone.jpg" width="220" alt="140-paywall iphone"></a> | <a href="screens/plans/140-paywall/ipad.jpg"><img src="thumbs/140-paywall-ipad.jpg" width="280" alt="140-paywall ipad"></a> | <a href="screens/plans/140-paywall/desktop.jpg"><img src="thumbs/140-paywall-desktop.jpg" width="360" alt="140-paywall desktop"></a> |

- [ ] **141-pricing-sheet 요금제 보기** (Plans) — "요금제 보기" — 베이직/행사/프로 비교와 가격.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/plans/141-pricing-sheet/iphone.jpg"><img src="thumbs/141-pricing-sheet-iphone.jpg" width="220" alt="141-pricing-sheet iphone"></a><br><a href="screens/plans/141-pricing-sheet/iphone-full.jpg">전체</a> | <a href="screens/plans/141-pricing-sheet/ipad.jpg"><img src="thumbs/141-pricing-sheet-ipad.jpg" width="280" alt="141-pricing-sheet ipad"></a><br><a href="screens/plans/141-pricing-sheet/ipad-full.jpg">전체</a> | <a href="screens/plans/141-pricing-sheet/desktop.jpg"><img src="thumbs/141-pricing-sheet-desktop.jpg" width="360" alt="141-pricing-sheet desktop"></a><br><a href="screens/plans/141-pricing-sheet/desktop-full.jpg">전체</a> |

- [ ] **142-eu-waiver 청약 철회 안내 (EU)** (EU withdrawal waiver) — 유럽 사용자가 결제 전에 보는 청약 철회권 동의 상자.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/plans/142-eu-waiver/iphone.jpg"><img src="thumbs/142-eu-waiver-iphone.jpg" width="220" alt="142-eu-waiver iphone"></a> | <a href="screens/plans/142-eu-waiver/ipad.jpg"><img src="thumbs/142-eu-waiver-ipad.jpg" width="280" alt="142-eu-waiver ipad"></a> | <a href="screens/plans/142-eu-waiver/desktop.jpg"><img src="thumbs/142-eu-waiver-desktop.jpg" width="360" alt="142-eu-waiver desktop"></a> |

- [ ] **144-set-pricing-free 설정 · 요금제 (무료 사용자)** (Settings · plans (free)) — 무료 사용자가 보는 설정 > 요금제 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/plans/144-set-pricing-free/iphone.jpg"><img src="thumbs/144-set-pricing-free-iphone.jpg" width="220" alt="144-set-pricing-free iphone"></a><br><a href="screens/plans/144-set-pricing-free/iphone-full.jpg">전체</a> | <a href="screens/plans/144-set-pricing-free/ipad.jpg"><img src="thumbs/144-set-pricing-free-ipad.jpg" width="280" alt="144-set-pricing-free ipad"></a><br><a href="screens/plans/144-set-pricing-free/ipad-full.jpg">전체</a> | <a href="screens/plans/144-set-pricing-free/desktop.jpg"><img src="thumbs/144-set-pricing-free-desktop.jpg" width="360" alt="144-set-pricing-free desktop"></a><br><a href="screens/plans/144-set-pricing-free/desktop-full.jpg">전체</a> |

<a id="area-pages"></a>

## 정적 페이지 (앱 밖) · Static pages

- [ ] **150-page-about 소개 페이지** (About · 정적) — about.html — 앱 밖의 정적 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/pages/150-page-about/iphone.jpg"><img src="thumbs/150-page-about-iphone.jpg" width="220" alt="150-page-about iphone"></a><br><a href="screens/pages/150-page-about/iphone-full.jpg">전체</a> | <a href="screens/pages/150-page-about/ipad.jpg"><img src="thumbs/150-page-about-ipad.jpg" width="280" alt="150-page-about ipad"></a><br><a href="screens/pages/150-page-about/ipad-full.jpg">전체</a> | <a href="screens/pages/150-page-about/desktop.jpg"><img src="thumbs/150-page-about-desktop.jpg" width="360" alt="150-page-about desktop"></a><br><a href="screens/pages/150-page-about/desktop-full.jpg">전체</a> |

- [ ] **151-page-photos 사진 갤러리 페이지** (Photos · 정적) — photos.html — 앱 밖의 정적 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/pages/151-page-photos/iphone.jpg"><img src="thumbs/151-page-photos-iphone.jpg" width="220" alt="151-page-photos iphone"></a> | <a href="screens/pages/151-page-photos/ipad.jpg"><img src="thumbs/151-page-photos-ipad.jpg" width="280" alt="151-page-photos ipad"></a> | <a href="screens/pages/151-page-photos/desktop.jpg"><img src="thumbs/151-page-photos-desktop.jpg" width="360" alt="151-page-photos desktop"></a> |

- [ ] **152-page-pricing 요금제 페이지** (Pricing · 정적) — pricing.html — 앱 밖의 정적 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/pages/152-page-pricing/iphone.jpg"><img src="thumbs/152-page-pricing-iphone.jpg" width="220" alt="152-page-pricing iphone"></a><br><a href="screens/pages/152-page-pricing/iphone-full.jpg">전체</a> | <a href="screens/pages/152-page-pricing/ipad.jpg"><img src="thumbs/152-page-pricing-ipad.jpg" width="280" alt="152-page-pricing ipad"></a><br><a href="screens/pages/152-page-pricing/ipad-full.jpg">전체</a> | <a href="screens/pages/152-page-pricing/desktop.jpg"><img src="thumbs/152-page-pricing-desktop.jpg" width="360" alt="152-page-pricing desktop"></a><br><a href="screens/pages/152-page-pricing/desktop-full.jpg">전체</a> |

- [ ] **153-page-privacy 개인정보 처리방침** (Privacy policy · 정적) — privacy.html — 앱 밖의 정적 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/pages/153-page-privacy/iphone.jpg"><img src="thumbs/153-page-privacy-iphone.jpg" width="220" alt="153-page-privacy iphone"></a><br><a href="screens/pages/153-page-privacy/iphone-full.jpg">전체 (앞부분)</a> | <a href="screens/pages/153-page-privacy/ipad.jpg"><img src="thumbs/153-page-privacy-ipad.jpg" width="280" alt="153-page-privacy ipad"></a><br><a href="screens/pages/153-page-privacy/ipad-full.jpg">전체 (앞부분)</a> | <a href="screens/pages/153-page-privacy/desktop.jpg"><img src="thumbs/153-page-privacy-desktop.jpg" width="360" alt="153-page-privacy desktop"></a><br><a href="screens/pages/153-page-privacy/desktop-full.jpg">전체 (앞부분)</a> |

- [ ] **154-page-terms 이용약관** (Terms · 정적) — terms.html — 앱 밖의 정적 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/pages/154-page-terms/iphone.jpg"><img src="thumbs/154-page-terms-iphone.jpg" width="220" alt="154-page-terms iphone"></a><br><a href="screens/pages/154-page-terms/iphone-full.jpg">전체 (앞부분)</a> | <a href="screens/pages/154-page-terms/ipad.jpg"><img src="thumbs/154-page-terms-ipad.jpg" width="280" alt="154-page-terms ipad"></a><br><a href="screens/pages/154-page-terms/ipad-full.jpg">전체 (앞부분)</a> | <a href="screens/pages/154-page-terms/desktop.jpg"><img src="thumbs/154-page-terms-desktop.jpg" width="360" alt="154-page-terms desktop"></a><br><a href="screens/pages/154-page-terms/desktop-full.jpg">전체</a> |

- [ ] **155-page-support 고객 지원** (Support · 정적) — support.html — 앱 밖의 정적 페이지.

  | iPhone | iPad | Desktop |
  |:---:|:---:|:---:|
  | <a href="screens/pages/155-page-support/iphone.jpg"><img src="thumbs/155-page-support-iphone.jpg" width="220" alt="155-page-support iphone"></a><br><a href="screens/pages/155-page-support/iphone-full.jpg">전체</a> | <a href="screens/pages/155-page-support/ipad.jpg"><img src="thumbs/155-page-support-ipad.jpg" width="280" alt="155-page-support ipad"></a><br><a href="screens/pages/155-page-support/ipad-full.jpg">전체</a> | <a href="screens/pages/155-page-support/desktop.jpg"><img src="thumbs/155-page-support-desktop.jpg" width="360" alt="155-page-support desktop"></a><br><a href="screens/pages/155-page-support/desktop-full.jpg">전체</a> |

