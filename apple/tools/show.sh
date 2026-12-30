#!/bin/bash
# Takes pictures of the app's screens: apple/tools/show.sh <iphone|ipad|mac> <folder of the built app> <folder for the pictures> [screens]
# The app shows its screens one after the other (MomentCut/Show/ShowRoom.swift); this script waits for each and takes the picture.
# "show.sh iphone start" only starts the device, so that it is ready later. An iPad is held sideways as in design/app.
# Looks: "ipad-upright" holds it upright, "iphone-dark" and "iphone-large" show the dark app and very large text, "iphone-de" and "mac-de" show it in German.
set -u
kind=$1 built=$2 out=${3:-} screens=${4:-all}
look=; case "$kind" in *-*) look=${kind#*-} kind=${kind%%-*};; esac
find_device() { xcrun simctl list devices available | grep "$([ "$kind" = ipad ] && echo "iPad Pro 11-inch" || echo "iPhone 17 Pro")" | grep -v Max | tail -1 | grep -oE "[0-9A-F-]{36}"; }
if [ "$built" = start ]; then xcrun simctl boot "$(find_device)"; exit 0; fi
mkdir -p "$out"; hand=$(mktemp -d); mkdir "$hand/taken"
# The picture of an iPad comes as the screen is built, upright. The app that wants to be sideways stands in the middle of it, smaller, with black above and below.
shot() {
  local w h; w=$(sips -g pixelWidth "$1" | tail -1 | grep -oE "[0-9]+$") h=$(sips -g pixelHeight "$1" | tail -1 | grep -oE "[0-9]+$")
  if [ "$kind" = ipad ] && [ "$look" != upright ] && [ "$w" -lt "$h" ]; then sips -c $((w * 834 / 1210)) "$w" "$1" >/dev/null; fi
  sips -s format jpeg -s formatOptions 80 "$1" --out "$out/$2.jpg" >/dev/null; rm -f "$1"
}
if [ "$kind" = mac ]; then
  # GitHub's Macs start with a small screen, on which the window would not fit. Never on a person's Mac.
  [ -n "${GITHUB_ACTIONS:-}" ] && swift - <<'SWIFT'
import CoreGraphics
let screen = CGMainDisplayID()
let modes = (CGDisplayCopyAllDisplayModes(screen, nil) as? [CGDisplayMode] ?? []).sorted { $0.width < $1.width }
print("screens:", modes.map { "\($0.width)x\($0.height)" }.joined(separator: " "))
if let mode = modes.first(where: { $0.width >= 1600 && $0.height >= 1000 }) ?? modes.last {
    var change: CGDisplayConfigRef?
    CGBeginDisplayConfiguration(&change); CGConfigureDisplayWithDisplayMode(change, screen, mode, nil); CGCompleteDisplayConfiguration(change, .forSession)
}
SWIFT
  # A copy, signed on this Mac, runs in the sandbox with the app's own permissions. Only the folder of this script comes on top.
  bundle=$hand/MomentCut.app rights=$hand/rights.plist open=com.apple.security.temporary-exception.files.absolute-path.read-write
  cp -R "$built/MomentCut.app" "$bundle"; cp "$(dirname "$0")/../Config/MomentCut-macOS.entitlements" "$rights"
  /usr/libexec/PlistBuddy -c "Add :$open array" -c "Add :$open:0 string $(cd "$hand" && pwd -P)/" "$rights"
  find "$bundle/Contents" \( -name "*.dylib" -o -name "*.framework" \) -prune -exec codesign --force --sign - {} \; 2>/dev/null
  codesign --force --sign - --entitlements "$rights" "$bundle" || exit 1
  MC_SHOW=$screens MC_SHOW_DIR=$hand MC_SHOW_LOOK=$look "$bundle/Contents/MacOS/MomentCut" >"$out/log.txt" 2>&1 & app=$!
else
  device=$(find_device)
  xcrun simctl bootstatus "$device" -b >/dev/null; echo "device ready after $SECONDS s"
  xcrun simctl status_bar "$device" override --time 9:41 --batteryState discharging --batteryLevel 100 --wifiBars 3 --cellularBars 4 2>/dev/null
  xcrun simctl ui "$device" content_size "$([ "$look" = large ] && echo accessibility-large || echo large)"
  xcrun simctl ui "$device" appearance "$([ "$look" = dark ] && echo dark || echo light)"
  bundle=$built/MomentCut.app
  if [ "$kind" = ipad ] && [ "$look" != upright ]; then
    # In the windows of iPadOS 26 an app cannot turn the iPad. A copy that wants the whole screen, sideways, can; the app itself stays as it is.
    cp -R "$bundle" "$hand/MomentCut.app"; bundle=$hand/MomentCut.app
    plutil -replace UIRequiresFullScreen -bool YES "$bundle/Info.plist"
    plutil -replace "UISupportedInterfaceOrientations~ipad" -json '["UIInterfaceOrientationLandscapeRight","UIInterfaceOrientationLandscapeLeft"]' "$bundle/Info.plist"
  fi
  xcrun simctl install "$device" "$bundle"
  SIMCTL_CHILD_MC_SHOW=$screens SIMCTL_CHILD_MC_SHOW_DIR=$hand SIMCTL_CHILD_MC_SHOW_LOOK=$look xcrun simctl launch --console "$device" com.shrlak.momentcut >"$out/log.txt" 2>&1 & app=$!
fi
# A picture that does not come must not stop the rest.
wait_for() { local end=$((SECONDS + $2)); while [ $SECONDS -lt $end ]; do kill -0 $1 2>/dev/null || return 0; sleep 0.05; done; kill -9 $1 2>/dev/null; echo "no picture of $id"; }
last=$SECONDS patience=240  # A simulator that has just been started takes minutes for the first screen.
while kill -0 $app 2>/dev/null && [ $((SECONDS - last)) -lt $patience ]; do
  if [ ! -f "$hand/ready" ]; then sleep 0.05; continue; fi
  read -r id window <"$hand/ready" || true
  [ "$id" = end ] && break
  # A device that has just started can leave the first picture hanging: once more.
  for _ in 1 2; do
    if [ "$kind" = mac ]; then screencapture -x -o -l "$window" "$hand/a.png"; else xcrun simctl io "$device" screenshot --type=png "$hand/a.png" >/dev/null 2>&1 & wait_for $! 45; fi
    [ -s "$hand/a.png" ] && break
  done
  [ -s "$hand/a.png" ] && mv "$hand/a.png" "$hand/taken/$id.png"
  rm -f "$hand/ready"; last=$SECONDS patience=120
done
# Made smaller only now, four at a time: on a slow machine this took longer than the app waits.
made=() count=0
for file in "$hand"/taken/*.png; do
  [ -f "$file" ] || continue
  shot "$file" "$(basename "$file" .png)" & made+=($!); count=$((count + 1))
  [ $((count % 4)) = 0 ] && { wait "${made[@]}"; made=(); }
done
[ ${#made[@]} -gt 0 ] && wait "${made[@]}"
[ "${id:-}" = end ] && echo "all pictures taken in $SECONDS s" || {
  echo "stopped after ${id:-nothing}"; tail -20 "$out/log.txt"; result=1
  # What the app is busy with, when it hangs.
  sample "$(pgrep -n MomentCut)" 2 -file "$out/hang.txt" >/dev/null 2>&1; grep -A60 "Call graph" "$out/hang.txt" 2>/dev/null | cut -c1-200
}
kill $app 2>/dev/null
if [ "$kind" = mac ]; then
  grep -q "^home: .*/Library/Containers/" "$out/log.txt" && echo "ran in the sandbox" || { echo "the app did not run in the sandbox"; result=1; }
  # What the sandbox has refused: a permission may be missing in Config/MomentCut-macOS.entitlements.
  [ -n "${GITHUB_ACTIONS:-}" ] && log show --last "$((SECONDS / 60 + 1))m" --style compact --predicate 'sender == "Sandbox" AND eventMessage CONTAINS "MomentCut"' 2>/dev/null |
    grep -oE "deny.*" | sed -E "s/[0-9A-F]{8}-[0-9A-F-]{27}/…/g" | sort | uniq -c | sort -rn | head -30
fi
[ "$kind" = mac ] || { [ -n "${result:-}" ] && ls -t ~/Library/Logs/DiagnosticReports 2>/dev/null | head -3; xcrun simctl terminate "$device" com.shrlak.momentcut 2>/dev/null
  # The next look needs it again; a person's Mac gets its memory back.
  [ -n "${GITHUB_ACTIONS:-}" ] || xcrun simctl shutdown "$device"; }
ls "$out" | wc -l
exit ${result:-0}
