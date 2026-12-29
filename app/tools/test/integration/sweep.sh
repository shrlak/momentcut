#!/bin/bash
# (1) full 134-screen walk at 4 sizes, (2) fit sweep of the key screens at the other sizes, ko + en; 2 at a time
cd /tmp/react-rw/t-together
KEY=01-home,02-header-more,04-home-signedout,10-intro-basic,12-framepick,15-framepick-6,20-camera,21-camera-options,24-shoot-options,25-select,26-select-picked,30-edit-frame,31-edit-bg,33-edit-text,35-edit-sticker,37-edit-make,38-edit-mine,39-edit-more,40-share-qr,41-more-makers,47-gift-make,60-gallery-empty,61-gallery,62-gallery-viewer,70-together,72-relay,74-guest-phones,75-event-mode,76-eventkit,90-frametab-empty,91-frame-editor,91d-frame-editor-3,92-frame-layers,94-frametab-mine,97-market,98-market-item,100-market-upload,110-settings,111-set-pricing,116-set-save,118-set-x11,130-acct-profile,131-acct-profile-empty,134-acct-wallet,135-acct-perks,137-acct-sales,139-login-sheet,140-paywall,141-pricing-sheet,82-guest-remote
mob() { local vp=$1; local w=${vp%x*}; case $vp in 800x600|1280x800|1920x1080|1440x900) echo 0;; *) [ $w -ge 1100 ] && echo 0 || echo 1;; esac; }
run() { local vp=$1 lg=$2 pt=$3 only=$4; PEER_PORT=$pt NEXT=/tmp/react-rw/work/dist timeout 2400 node walk134.mjs $vp $lg --mobile $(mob $vp) $only > /tmp/react-rw/walk134/log-$vp-$lg.txt 2>&1; echo "$vp $lg: $(grep SUMMARY /tmp/react-rw/walk134/log-$vp-$lg.txt)"; }
port=9100; i=0
JOBS=("393x852 ko" "1440x900 ko" "393x852 en" "1024x1292 ko")
for vp in 375x567 440x856 744x1059 1133x670 1366x950 320x1106 507x1106 800x600 1280x800 1920x1080; do for lg in ko en; do JOBS+=("$vp $lg --only $KEY"); done; done
JOBS+=("1440x900 en --only $KEY" "1024x1292 en --only $KEY")
for j in "${JOBS[@]}"; do set -- $j; port=$((port+1)); run $1 $2 $port "$3 $4" & i=$((i+1)); if [ $((i%2)) -eq 0 ]; then wait; fi; done; wait
echo SWEEP DONE
