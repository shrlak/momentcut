#!/bin/bash
# Moment Cut 재디자인 GitHub Project 만들기 (Mac 터미널에서 한 번 실행)
#   bash design/setup-project.sh
# 하는 일: 프로젝트 "Moment Cut 재디자인"을 만들고, 저장소에 연결하고, 재디자인 이슈 12개를 넣고,
#          시작·마감 날짜를 채워요. 타임라인 보기는 마지막에 화면에서 한 번 눌러 켜요.
set -euo pipefail
OWNER=shrlak
REPO=momentcut
TITLE="Moment Cut 재디자인"

command -v gh >/dev/null || { echo "gh가 없어요. 먼저 실행: brew install gh"; exit 1; }
gh auth status >/dev/null 2>&1 || gh auth login
gh auth refresh -h github.com -s project   # 프로젝트 권한 (브라우저에서 한 번 승인)

NUM=$(gh project create --owner "$OWNER" --title "$TITLE" --format json --jq .number)
gh project link "$NUM" --owner "$OWNER" --repo "$OWNER/$REPO" >/dev/null
PID=$(gh project view "$NUM" --owner "$OWNER" --format json --jq .id)
gh project field-create "$NUM" --owner "$OWNER" --name "시작" --data-type DATE >/dev/null
gh project field-create "$NUM" --owner "$OWNER" --name "마감" --data-type DATE >/dev/null
F_START=$(gh project field-list "$NUM" --owner "$OWNER" --format json --jq '.fields[] | select(.name=="시작") | .id')
F_END=$(gh project field-list "$NUM" --owner "$OWNER" --format json --jq '.fields[] | select(.name=="마감") | .id')

# 이슈 번호  시작        마감
while read -r N S E; do
  ITEM=$(gh project item-add "$NUM" --owner "$OWNER" --url "https://github.com/$OWNER/$REPO/issues/$N" --format json --jq .id)
  gh project item-edit --id "$ITEM" --project-id "$PID" --field-id "$F_START" --date "$S" >/dev/null
  gh project item-edit --id "$ITEM" --project-id "$PID" --field-id "$F_END" --date "$E" >/dev/null
  echo "추가: #$N  $S → $E"
done <<'LIST'
1 2026-12-29 2027-01-04
2 2026-12-29 2027-01-04
3 2026-12-29 2027-01-04
4 2027-01-05 2027-01-11
5 2027-01-05 2027-01-11
6 2027-01-12 2027-01-18
7 2027-01-12 2027-01-18
8 2027-01-12 2027-01-18
9 2027-01-19 2027-01-25
10 2027-01-19 2027-01-25
11 2027-01-19 2027-01-25
12 2026-12-29 2027-01-25
LIST

URL=$(gh project view "$NUM" --owner "$OWNER" --format json --jq .url)
echo
echo "다 됐어요: $URL"
echo "타임라인 보기: 프로젝트에서 '+ New view' → 'Roadmap'을 누르고, 날짜 칸을 '시작'과 '마감'으로 고르세요."
open "$URL" 2>/dev/null || true
