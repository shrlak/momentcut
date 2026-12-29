#!/bin/bash
# Takes pictures of the app's screens: apple/tools/show.sh <iphone|ipad|mac> <folder of the built app> <folder for the pictures> [screens]
# The app shows its screens one after the other (MomentCut/Show/ShowRoom.swift); this script waits for each and takes the picture.
set -u
kind=$1 built=$2 out=$3 screens=${4:-all}
mkdir -p "$out"; hand=$(mktemp -d)
shot() { sips -s format jpeg -s formatOptions 80 "$1" --out "$out/$2.jpg" >/dev/null; rm -f "$1"; }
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
  MC_SHOW=$screens MC_SHOW_DIR=$hand "$built/MomentCut.app/Contents/MacOS/MomentCut" >"$out/log.txt" 2>&1 & app=$!
else
  name=$([ "$kind" = ipad ] && echo "iPad Pro 11-inch" || echo "iPhone 17 Pro")
  device=$(xcrun simctl list devices available | grep "$name" | grep -v Max | tail -1 | grep -oE "[0-9A-F-]{36}")
  xcrun simctl bootstatus "$device" -b >/dev/null
  xcrun simctl status_bar "$device" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 2>/dev/null
  xcrun simctl install "$device" "$built/MomentCut.app"
  SIMCTL_CHILD_MC_SHOW=$screens SIMCTL_CHILD_MC_SHOW_DIR=$hand xcrun simctl launch --console "$device" com.shrlak.momentcut >"$out/log.txt" 2>&1 & app=$!
fi
last=$SECONDS
while kill -0 $app 2>/dev/null && [ $((SECONDS - last)) -lt 60 ]; do
  if [ ! -f "$hand/ready" ]; then sleep 0.05; continue; fi
  read -r id window <"$hand/ready" || true
  [ "$id" = end ] && break
  if [ "$kind" = mac ]; then screencapture -x -o -l "$window" "$hand/a.png"; else xcrun simctl io "$device" screenshot --type=png "$hand/a.png" >/dev/null 2>&1; fi
  rm -f "$hand/ready"; last=$SECONDS
  [ -f "$hand/a.png" ] && shot "$hand/a.png" "$id"
done
[ "${id:-}" = end ] && echo "all pictures taken" || { echo "stopped after ${id:-nothing}"; tail -20 "$out/log.txt"; result=1; }
kill $app 2>/dev/null
[ "$kind" = mac ] || { [ -n "${result:-}" ] && ls -t ~/Library/Logs/DiagnosticReports 2>/dev/null | head -3; xcrun simctl shutdown "$device"; }
ls "$out" | wc -l
exit ${result:-0}
