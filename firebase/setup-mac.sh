#!/bin/bash
# Moment Cut 서버(Cloudflare Worker) 설정 — Mac 터미널에서 한 번만 실행해요.
# 비밀값은 이 스크립트에 들어 있지 않아요. 물어볼 때 직접 붙여 넣으면 화면에도 파일에도 남지 않아요.
set -u
cd "$(dirname "$0")" || exit 1

say()  { printf '\n\033[1;35m▶ %s\033[0m\n' "$1"; }
note() { printf '  %s\n' "$1"; }
pause(){ printf '\n  준비되면 Enter, 건너뛰려면 s 를 누르세요: '; read -r ans; [ "${ans:-}" != "s" ]; }

say "0/6 Node.js 확인"
if ! command -v node >/dev/null 2>&1; then
  note "Node.js가 없어요. https://nodejs.org 에서 22 이상을 설치한 뒤 다시 실행해 주세요."; exit 1
fi
node -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit(a>22||(a===22&&b>=13)?0:1)' \
  || { note "Node.js $(node -v) 는 너무 오래됐어요. 22.13 이상으로 올려 주세요."; exit 1; }
note "Node.js $(node -v) 좋아요."

say "1/6 Cloudflare 로그인 (브라우저가 열리면 Allow를 눌러 주세요)"
npx --yes wrangler@latest whoami 2>/dev/null | grep -q "You are logged in" || npx --yes wrangler@latest login || exit 1
W="npx --yes wrangler@latest"

say "2/6 데이터베이스 테이블 만들기"
for db in moment-cut moment-cut-album moment-cut-market moment-cut-social; do
  $W d1 migrations apply "$db" --remote || { note "$db 테이블을 만들지 못했어요. 위 오류를 보여 주세요."; exit 1; }
done

say "3/6 첫 배포"
$W deploy || { note "배포하지 못했어요. 위 오류를 보여 주세요."; exit 1; }

say "4/6 서버용 무작위 비밀값 (자동, 화면에 안 보여요)"
openssl rand -hex 32 | $W secret put STATE_SECRET
openssl rand -hex 16 | $W secret put RATE_LIMIT_SALT
openssl rand -hex 32 | $W secret put REVENUECAT_WEBHOOK_SECRET

say "5/6 직접 붙여 넣는 비밀값"

note "[1] Cloudflare TURN 키"
note "    dash.cloudflare.com → 왼쪽 Realtime → TURN Server → Create → 이름 moment-cut"
note "    화면에 나온 Turn Token ID 를 먼저, 그다음 API Token 을 붙여 넣어요 (토큰은 이때만 보여요)."
if pause; then
  echo "  → Turn Token ID 붙여 넣고 Enter"; $W secret put CF_TURN_KEY_ID
  echo "  → API Token 붙여 넣고 Enter";    $W secret put CF_TURN_API_TOKEN
fi

note "[2] Google 웹 클라이언트 보안 비밀번호"
note "    console.cloud.google.com/auth/clients?project=moment-cut → Web client (auto created by Google Service)"
note "    → 오른쪽 Client secrets → Add secret → 새로 생긴 비밀번호 복사"
if pause; then
  echo "  → 붙여 넣고 Enter"; $W secret put GOOGLE_CLIENT_SECRET
fi

note "[3] 카카오 Client Secret"
note "    developers.kakao.com → Moment Cut 앱 → 앱 → 플랫폼 키 → Default Rest API Key"
note "    → 보안 → 클라이언트 시크릿 → 카카오 로그인 줄의 코드 옆 복사 아이콘 (이미 활성화돼 있어요)"
if pause; then
  echo "  → 붙여 넣고 Enter"; $W secret put KAKAO_CLIENT_SECRET
fi

note "[4] Firebase 서비스 계정 키"
note "    console.firebase.google.com → moment-cut → ⚙ 프로젝트 설정 → 서비스 계정 → 새 비공개 키 생성 → JSON이 받아져요"
if pause; then
  KEY=$(ls -t ~/Downloads/moment-cut-firebase-adminsdk-*.json 2>/dev/null | head -1)
  if [ -z "$KEY" ]; then printf '  JSON 파일 경로를 붙여 넣어 주세요(Finder에서 파일을 끌어 놓아도 돼요): '; read -r KEY; KEY=${KEY%\ }; KEY=${KEY//\\ / }; fi
  if [ -f "$KEY" ]; then
    python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['private_key'],end='')" "$KEY" | $W secret put FIREBASE_SA_PRIVATE_KEY
    python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['private_key_id'],end='')" "$KEY" | $W secret put FIREBASE_SA_KEY_ID
    note "다 넣었으면 이 JSON 파일은 지우거나 비밀번호 관리자에 보관하세요: $KEY"
  else
    note "파일을 찾지 못해서 건너뛰었어요."
  fi
fi

say "6/6 다시 배포하고 확인"
$W deploy >/dev/null && sleep 3
$W secret list | sed -n '1,40p' | grep -o '"name": *"[^"]*"' | sed 's/"name": *//'
echo
curl -s https://moment-cut-api.spencerkim1235.workers.dev/health; echo
note "끝났어요. 위 마지막 줄을 Claude에게 보여 주세요."
