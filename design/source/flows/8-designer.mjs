// The work of the friend who makes the design: no ways through the app, one use case.
export const cases = [
  { id: 'use-designer', name: '디자인을 고쳐 앱에 옮기기', system: 'GitHub 프로젝트와 Figma', left: [['친구', '디자인 담당']], right: [['저장소 주인', '기능 담당'], ['GitHub', '저절로']],
    before: `**시작 전에 한 번**

- [ ] 저장소 주인: 저장소의 **Settings › Collaborators › Add people**에서 친구를 초대해요. 초대받지 않으면 파일을 올릴 수 없어요.
- [ ] 저장소 주인: 프로젝트의 **··· › Settings › Manage access**에서도 친구를 넣어요. 역할은 **Write**.
- [ ] 친구: 메일로 온 초대를 받고, Figma에 로그인해요.`,
    what: [
      { text: '초대하고 초대받기', who: [0, 1], also: '초대 전에는 파일을 올릴 수 없어요' },
      { text: '흐름도로 순서 보기', who: [0] },
      { text: '카드에서 화면 고르기', who: [0] },
      { text: 'Figma에서 열기', who: [0], also: '글꼴이 없으면 Google Fonts에서' },
      { text: '화면 고치기', who: [0], also: 'iPhone, iPad, Mac 세 가지 모두' },
      { text: '색과 크기 한 번에 바꾸기', who: [0] },
      { text: '긴 글자 자리 남기기', who: [0], also: '앱은 16개 언어로 나와요' },
      { text: '새 화면 더하기', who: [0], also: '언제 나오는지 꼭 적어요' },
      { text: '고친 파일 돌려주기', who: [0, 2], also: '잘못 올렸으면 다시 올려요' },
      { text: '바뀐 점 묻고 답하기', who: [0, 1] },
      { text: '앱 화면에 옮기고 기능 맞추기', who: [1], also: '저절로 되지 않아요' },
      { text: '기기와 언어마다 화면 찍기', who: [2] },
      { text: '디자인과 견주고 체크하기', who: [0, 1], also: '다르면 카드에 적어요' },
    ],
    rows: [
      { do: '초대하고 초대받기', by: '둘 다', steps: '저장소와 프로젝트에서 초대 → 친구가 메일에서 받기', other: '초대가 오래되어 열리지 않으면 다시 보내요', end: '친구가 카드를 고치고 파일을 올릴 수 있어요' },
      { do: '흐름도로 순서 보기', by: '친구', steps: '사용자 흐름도 카드 → 영역 펼치기 → 그림 누르기', other: '분홍 칸은 다른 번호의 흐름으로 이어져요', end: '고칠 화면의 앞뒤를 알아요' },
      { do: '카드에서 화면 고르기', by: '친구', steps: '프로젝트의 카드 열기 → iPhone, iPad, Mac 그림 보기', other: '누가 왜 쓰는 화면인지는 유스케이스 카드에 있어요', end: '무엇을 고칠지 알아요' },
      { do: 'Figma에서 열기', by: '친구', steps: '[momentcut.fig 받기](https://github.com/shrlak/momentcut/raw/main/design/figma/momentcut.fig) → Figma 파일 목록에서 **Import**', other: '글꼴이 없다고 나오면 Asta Sans와 Playfair Display를 골라요', end: '화면마다 iPhone, iPad, Mac이 나란히 있어요' },
      { do: '화면 고치기', by: '친구', steps: '프레임에서 고치기 → 다른 기기에도 똑같이', other: '누르는 곳은 44보다 작지 않게, 글자는 11보다 작지 않게 해요', end: '앱은 아직 그대로예요' },
      { do: '색과 크기 한 번에 바꾸기', by: '친구', steps: '**Variables** 열기 → `accent` 같은 값 바꾸기', other: '웹사이트 페이지에는 변수가 없어서 화면마다 바꿔요', end: '앱의 모든 화면이 같이 바뀌어요' },
      { do: '긴 글자 자리 남기기', by: '친구', steps: '버튼과 제목 옆에 빈 자리 두기 → 두 배로 긴 말을 넣어 보기', other: '독일어와 러시아어가 가장 길어요. 새 글은 한국어로만 적으면 돼요', end: '어느 언어에서도 잘리지 않아요' },
      { do: '새 화면 더하기', by: '친구', steps: '프레임 복사 → 이름 정하기 → 무엇을 누르면 나오는지 적기', other: '화면을 없앨 때도 적어요', end: '저장소 주인이 기능을 만들 수 있어요' },
      { do: '고친 파일 돌려주기', by: '친구', steps: '**File › Save local copy…** → `design/figma`에 **Upload files** → **Create a new branch … pull request**', other: '같은 이름으로 올려요. 버튼이 하는 일이나 순서가 바뀌면 꼭 적어요. 잘못 올렸으면 다시 올리면 돼요', end: '저장소 주인에게 알림이 가요' },
      { do: '바뀐 점 묻고 답하기', by: '둘 다', steps: '풀 리퀘스트에 질문 → 답하거나 파일 다시 올리기', other: '급하지 않은 의견은 카드의 댓글로', end: '무엇을 만들지 둘이 같게 알아요' },
      { do: '앱 화면에 옮기고 기능 맞추기', by: '저장소 주인', steps: '디자인을 앱 화면에 옮기기 → 기능 맞추기 → 흐름도 고치기', other: '저절로 되지 않아요', end: '새 앱이 만들어져요' },
      { do: '기기와 언어마다 화면 찍기', by: 'GitHub', steps: '올릴 때마다 iPhone, iPad, Mac에서 앱을 열어 찍기 → 다른 언어로도 찍기', other: '저장소의 **Actions › Apple app**에서 가장 최근 것 → **Artifacts**의 `screens-…`', end: '앱의 실제 화면이 있어요' },
      { do: '디자인과 견주고 체크하기', by: '둘 다', steps: '디자인과 견주기 → 같으면 카드의 화면 이름에 체크', other: '다르면 카드에 화면 이름과 다른 점을 적어요', end: '모두 체크되면 카드를 **Done**으로 옮겨요' },
    ] },
];
