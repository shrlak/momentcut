/* Moment Cut — compact layout (iPhone + iPad).
 * Makes the home, frame pick, camera, select and editor screens fit the screen with no page scroll: the page height is
 * measured (header, bottom tab bar, safe areas) into CSS variables, and each screen lays itself out inside that box.
 * Panels that can hold more than fits (frame themes, editor tools, camera options, settings) scroll inside themselves.
 *   - iPhone (≤700 px wide): stacked — camera on top, a small control row (frame · shutter · options) below it,
 *     camera options in a sheet; editor = preview on top, tool tabs (wrapping, never sideways) and a short action bar.
 *   - iPad / desktop / phone landscape (≥701 px wide): side by side — camera + control column, preview + tool panel,
 *     frame preview + theme list, multi-column lists in 함께 and 설정.
 * Only layout changes here: every button keeps its id, handler and order, so behaviour stays the same.
 * Public: MC.compact = { refresh(), avail() }.
 */
(() => {
  'use strict';
  const MC = window.MC;
  if (!MC || typeof document === 'undefined') return;
  const $ = (s, r) => (r || document).querySelector(s);
  const $$ = (s, r) => Array.from((r || document).querySelectorAll(s));
  const root = document.documentElement;
  const FIT = { 's-edition': 1, 's-intro': 1, 's-frame': 1, 's-cam': 1, 's-select': 1, 's-edit': 1 };

  const CSS = `
  html.mcx{--mcx-h:100dvh;--mcx-hdr:58px;--mcx-bar:0px;--mcx-avail:calc(var(--mcx-h) - var(--mcx-hdr) - var(--mcx-bar))}
  /* ---------- the page box: no page scroll on the fit screens ---------- */
  html.mcx.mcx-fit body{min-height:0}
  html.mcx.mcx-fit .app{min-height:0}
  html.mcx.mcx-fit main{flex:none;height:var(--mcx-avail);min-height:0;padding-top:4px;padding-bottom:8px!important;align-items:stretch;overflow:hidden;box-sizing:border-box}
  html.mcx.mcx-fit main > .screen.active{position:relative;height:100%;min-height:0;overflow:hidden}
  /* hidden inputs (.vh, file pickers) inside a scrolling panel stay inside it */
  html.mcx.mcx-fit .tabbody,html.mcx.mcx-fit #prePresets{position:relative}
  html.mcx.mcx-fit body.mc-tabs .app{padding-bottom:var(--mcx-bar)}
  html.mcx.mcx-fit body{padding-bottom:0!important}
  html.mcx.mcx-fit body:not(.mc-tabs) main{padding-bottom:max(8px,env(safe-area-inset-bottom,0px))!important}
  html.mcx header{min-height:52px}
  @media (max-width:700px) and (orientation:portrait), (max-width:479px){html.mcx header{min-height:50px;padding-top:max(4px,env(safe-area-inset-top,0px));padding-bottom:2px}
    html.mcx main{padding-left:max(10px,env(safe-area-inset-left,0px));padding-right:max(10px,env(safe-area-inset-right,0px))}}
  html.mcx .mc-tabbar button{min-height:46px}
  html.mcx{--mc-tabbar-h:58px}

  /* ---------- 홈: edition picker ---------- */
  html.mcx #s-edition .edpick{height:100%;display:flex;flex-direction:column;align-items:center;justify-content:flex-start;min-height:0;overflow:auto}
  html.mcx #s-edition .edpick > :first-child,html.mcx #s-intro .intro > :first-child{margin-top:auto}
  html.mcx #s-edition .edpick > :last-child,html.mcx #s-intro .intro > :last-child{margin-bottom:auto}
  html.mcx #s-edition .edchoices{width:100%;min-height:0;display:flex;flex-direction:column}
  html.mcx #s-edition .edcards{width:100%;min-height:0}
  html.mcx #s-edition .edcard canvas{max-height:min(calc(var(--mcx-avail) * .42),300px)}
  html.mcx #s-edition .edq{margin:12px 0 12px}
  @media (max-width:700px) and (orientation:portrait), (max-width:479px){
    html.mcx #s-edition .mc-mark-lg{display:none}
    html.mcx #s-edition .edlogo .wm-hero{font-size:clamp(34px,10.5vw,52px)}
    html.mcx #s-edition .edlogo::after{margin-top:6px}
    html.mcx #s-edition .edsub{margin-top:4px}
    html.mcx #s-edition .edq{font-size:18px;margin:10px 0 10px}
    /* one tidy grid: the season card on top, the rest in one row; never sideways */
    html.mcx #s-edition .edcards{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:8px}
    html.mcx #s-edition .edcards::after{display:none}
    html.mcx #s-edition .edcard{max-width:none;min-width:0}
    html.mcx #s-edition .edcard.now{grid-column:1/-1}
    html.mcx #s-edition .edcards:has(.now ~ .now){grid-template-columns:repeat(6,minmax(0,1fr))}
    html.mcx #s-edition .edcards:has(.now ~ .now) .edcard{grid-column:span 2;max-width:none}
    html.mcx #s-edition .edcards:has(.now ~ .now) .edcard:not(.now){grid-column:span 2}
    html.mcx #s-edition .edcards:not(:has(.now)){grid-template-columns:repeat(3,minmax(0,1fr))}
    /* one in season + five more (일반 last): three on a row, then two wider ones */
    html.mcx #s-edition .edcards:has(.now):not(:has(.now ~ .now)){grid-template-columns:repeat(6,minmax(0,1fr))}
    html.mcx #s-edition .edcards:has(.now):not(:has(.now ~ .now)) .edcard:not(.now){grid-column:span 2}
    html.mcx #s-edition .edcards:has(.now):not(:has(.now ~ .now)) .edcard:not(.now):nth-child(n+5){grid-column:span 3}
    html.mcx #s-edition .edcard canvas{max-height:min(calc(var(--mcx-avail) * .2),150px)}
    html.mcx #s-edition .edcard.now canvas{max-height:min(calc(var(--mcx-avail) * .22),170px)}
    /* three rows (season card + 3 + 2): smaller previews so the shelf still fits a short phone */
    html.mcx #s-edition .edcards:has(.now):not(:has(.now ~ .now)) .edcard canvas{max-height:min(calc(var(--mcx-avail) * .135),130px)}
    html.mcx #s-edition .edcards:has(.now):not(:has(.now ~ .now)) .edcard.now canvas{max-height:min(calc(var(--mcx-avail) * .17),160px)}
  }
  @media (min-width:701px), (orientation:landscape) and (min-width:480px){
    html.mcx #s-edition .edcards{display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:14px;max-width:1120px}
    html.mcx #s-edition .edcard{max-width:none}
    html.mcx #s-edition .edcard b{font-size:clamp(13px,1.7vw,17px)}
    html.mcx #s-edition .mc-mark-lg{width:56px;height:56px;margin-bottom:10px}
    html.mcx #s-edition .edlogo .wm-hero{font-size:clamp(48px,7vw,84px)}
  }
  @media (max-height:520px) and (orientation:landscape){
    html.mcx #s-edition .edlogo .wm-hero{font-size:34px}
    html.mcx #s-edition .edq{margin:6px 0 8px;font-size:16px}
    html.mcx #s-edition .edcard canvas,html.mcx #s-edition .edcard.now canvas{max-height:calc(var(--mcx-avail) - 170px)}
    html.mcx #s-edition .edcard{padding:8px 6px 6px}
  }

  /* 홈 with two cards (일반 · 생일, index.html HOME_EDS): one centred pair at every size, bigger previews */
  html.mcx #s-edition .edcards.home2{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:clamp(10px,3vw,20px);max-width:min(100%,540px);margin:0 auto}
  html.mcx #s-edition .edcards.home2::after{display:none}
  html.mcx #s-edition .edcards.home2 .edcard{max-width:none;min-width:0;padding:clamp(12px,2.4vw,18px) 8px clamp(10px,2vw,14px);gap:3px}
  html.mcx #s-edition .edcards.home2 .edcard b{font-size:clamp(15px,4.2vw,19px)}
  html.mcx #s-edition .edcards.home2 .edcard canvas{max-height:min(calc(var(--mcx-avail) * .46),calc(var(--mcx-avail) - 380px),360px);margin-bottom:10px}
  @media (max-width:700px) and (orientation:portrait), (max-width:479px){
    html.mcx #s-edition .edcards.home2 .edcard canvas{max-height:min(calc(var(--mcx-avail) - 280px),420px);padding:5px}
    html.mcx #s-edition .edpick:has(.edcards.home2) > .edlogo{margin-top:auto}
  }
  @media (max-height:520px) and (orientation:landscape){
    html.mcx #s-edition .edcards.home2{max-width:min(100%,460px)}
    html.mcx #s-edition .edcards.home2 .edcard canvas{max-height:calc(var(--mcx-avail) - 190px);margin-bottom:5px}
    html.mcx #s-edition .edcards.home2 .edcard span{display:none}
  }

  /* ---------- 촬영 홈 (intro) ---------- */
  html.mcx #s-intro .intro{height:100%;display:flex;flex-direction:column;align-items:center;justify-content:flex-start;min-height:0;overflow:auto}
  html.mcx #s-intro .intro > *{flex:none}
  html.mcx #s-intro .intro h1 .wm-hero{font-size:clamp(36px,9vw,72px)}
  html.mcx #s-intro .intro h1::after{margin-top:8px}
  html.mcx #s-intro .intro .sub{margin:8px 0 14px;font-size:17px}
  html.mcx #s-intro .preview-strips{flex-wrap:nowrap;gap:clamp(6px,2vw,18px);margin:0 0 16px;max-width:100%}
  html.mcx #s-intro .preview-strips canvas{height:auto;width:auto;max-width:calc((min(100vw,820px) - 90px) / 4.6);max-height:min(calc(var(--mcx-avail) * .3),200px)}
  html.mcx #s-intro .preview-strips canvas.w{max-width:calc((min(100vw,820px) - 90px) / 2.6);max-height:min(calc(var(--mcx-avail) * .2),130px)}
  html.mcx #s-intro #startBtn{padding:14px 26px}
  html.mcx #s-intro #slotIntro{margin-top:14px}
  html.mcx #s-intro .msg{margin-top:8px;min-height:0}
  @media (max-height:520px) and (orientation:landscape){html.mcx #s-intro .preview-strips canvas{max-height:calc(var(--mcx-avail) * .34)}html.mcx #s-intro .intro .sub{margin:4px 0 8px;font-size:15px}html.mcx #s-intro .intro h1 .wm-hero{font-size:32px}html.mcx #s-intro .intro h1::after{display:none}html.mcx #s-intro .preview-strips{margin-bottom:10px}html.mcx #s-intro #startBtn{padding:10px 22px;font-size:16px}}

  /* ---------- 프레임 고르기 (before shooting) ---------- */
  html.mcx #s-frame .frame-pick{height:100%;min-height:0;display:flex;flex-direction:column;gap:10px;align-items:stretch;max-width:1180px}
  html.mcx #s-frame .frame-pick > div:first-child{flex:0 0 auto;height:clamp(120px,calc(var(--mcx-avail) * .3),300px);display:flex;align-items:center;justify-content:center;min-height:0}
  html.mcx #s-frame #framePrev{height:auto!important;width:auto!important;max-width:100%!important;max-height:100%!important;margin:0 auto}
  html.mcx #s-frame .side{flex:1 1 auto;min-height:0;max-height:none!important;display:flex;flex-direction:column;overflow:hidden;padding:12px 12px 10px}
  html.mcx #s-frame .side > *{flex:none}
  html.mcx #s-frame .side h2{font-size:18px;margin:0 0 8px}
  html.mcx #s-frame .side .lead{display:none}
  html.mcx #s-frame .mcx-pairs{display:grid;grid-template-columns:auto minmax(0,1fr);gap:6px 10px;align-items:end;margin-bottom:8px}
  html.mcx #s-frame .mcx-pair h3{margin:0 0 4px}
  html.mcx #s-frame .mcx-pair .seg{margin:0;flex-wrap:nowrap}
  html.mcx #s-frame .mcx-pair .seg button{min-width:0;padding:6px 8px}
  html.mcx #s-frame .count-hint{margin:0 0 8px;grid-column:1/-1}
  /* English labels (Vertical · Horizontal · Square) are long: smaller on a phone, one segment per row in the side column */
  html.mcx[lang="en"] #s-frame .mcx-pair .seg button{padding:6px 3px;font-size:12px;letter-spacing:-.01em}
  @media (max-width:340px){html.mcx[lang="en"] #s-frame .mcx-pairs{grid-template-columns:minmax(0,1fr)}}
  html.mcx #s-frame #prePresets{flex:1 1 auto;min-height:0;overflow:auto;align-content:start;grid-auto-rows:max-content;padding:2px;margin:0 -2px;overscroll-behavior:contain}
  html.mcx #s-frame #prePresets button{min-height:0}
  html.mcx #s-frame #prePresets button canvas{max-height:84px;max-width:100%}
  @media (max-width:700px) and (orientation:portrait), (max-width:479px){html.mcx #s-frame #prePresets{grid-template-columns:repeat(4,minmax(0,1fr));gap:6px}html.mcx #s-frame #prePresets button{padding:5px 3px 4px;font-size:11px}html.mcx #s-frame #prePresets button canvas{max-height:72px}}
  html.mcx #s-frame #stPreMine{flex:none}
  html.mcx #s-frame #goShootBtn{position:static!important;flex:none;margin-top:8px;width:100%}
  @media (min-width:701px), (orientation:landscape) and (min-width:480px){
    html.mcx #s-frame .frame-pick{flex-direction:row;gap:24px;justify-content:center}
    html.mcx #s-frame .frame-pick > div:first-child{flex:1 1 auto;height:auto;max-width:calc(100% - 360px)}
    html.mcx #s-frame .side{flex:0 0 clamp(320px,38vw,440px)}
    html.mcx #s-frame .side h2{font-size:22px}
    html.mcx[lang="en"] #s-frame .mcx-pairs{grid-template-columns:minmax(0,1fr)}
    html.mcx #s-frame #prePresets{grid-template-columns:repeat(3,minmax(0,1fr))}
    html.mcx #s-frame #prePresets button canvas{max-height:110px}
  }

  @media (max-height:520px) and (orientation:landscape){
    html.mcx #s-frame .side h2,html.mcx #s-frame .count-hint,html.mcx #s-frame .side > h3{display:none}
    html.mcx #s-frame .side{padding:8px 10px}
    html.mcx #s-frame .mcx-pair h3{display:none}
    html.mcx #s-frame #prePresets{grid-template-columns:repeat(4,minmax(0,1fr));gap:6px}
    html.mcx #s-frame #prePresets button canvas{max-height:64px}
    html.mcx #s-frame #goShootBtn{min-height:44px;padding:8px 14px}
    html.mcx .mc-tabbar{padding-top:2px;padding-bottom:calc(2px + env(safe-area-inset-bottom,0px))}
    html.mcx .mc-tabbar button{flex-direction:row;gap:6px;min-height:40px}
    html.mcx .mc-tabbar button svg{width:20px;height:20px;padding:0}
    html.mcx .mc-tabbar button[aria-current="page"]::after{top:auto;bottom:1px}
  }

  /* ---------- 카메라 ---------- */
  html.mcx #s-cam .booth{height:100%;min-height:0;display:flex;flex-direction:column;justify-content:center;gap:8px;max-width:1240px;margin:0 auto;align-items:stretch}
  html.mcx #s-cam .booth > div:first-child{flex:0 1 auto;min-height:0;display:flex;flex-direction:column;align-items:center}
  html.mcx #s-cam .stage{width:100%;max-width:calc((var(--mcx-avail) - 190px) * 4 / 3);box-shadow:0 0 0 4px var(--mc-paper),0 0 0 5px var(--mc-border-strong),var(--mc-shadow-2)}
  html.mcx #s-cam .count{font-size:clamp(84px,24vw,180px)}
  html.mcx #s-cam .shotlabel{top:10px;left:10px;padding:4px 11px;font-size:var(--mc-fs-xs)}
  html.mcx #s-cam .demo-badge{top:10px;right:10px}
  html.mcx #s-cam .thumbs{width:100%;max-width:inherit;margin-top:8px;min-height:0;gap:4px;flex-wrap:nowrap;justify-content:center}
  html.mcx #s-cam .thumbs .t{flex:1 1 0;min-width:0;max-width:64px;width:auto;height:auto;aspect-ratio:4/3;border-width:1px}
  html.mcx #s-cam .side{flex:0 1 auto;min-height:0;overflow:auto;padding:10px 12px;display:grid;grid-template-columns:64px minmax(0,1fr) 64px;grid-template-rows:auto auto;gap:8px 10px;align-items:center;align-content:center}
  html.mcx #s-cam .side > *{grid-column:1/-1;margin:0}
  html.mcx #s-cam .mcx-timer{grid-row:1;display:flex;align-items:center;gap:8px}
  html.mcx #s-cam .mcx-timer h3{margin:0;flex:none}
  html.mcx #s-cam .mcx-timer .seg{flex:1 1 auto;margin:0;flex-wrap:nowrap}
  html.mcx #s-cam .mcx-timer .seg button{min-width:0;padding:6px 4px}
  html.mcx #s-cam .camframe{grid-row:2;grid-column:1;border:0;padding:0;margin:0;display:flex;flex-direction:column;align-items:center;gap:2px}
  html.mcx #s-cam #camFrame{max-height:60px;max-width:60px;margin:0;cursor:pointer}
  html.mcx #s-cam #changeFrameBtn{font-size:11px;min-height:24px;padding:0;white-space:nowrap}
  html.mcx #s-cam #shootBtn{grid-row:2;grid-column:2;position:static!important;width:100%;min-height:56px;margin:0;font-size:var(--mc-fs-lg)}
  html.mcx #s-cam .mcx-optbtn{grid-row:2;grid-column:3;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;min-height:56px;width:64px;padding:4px;
    background:transparent;border:1px solid var(--mc-border-strong);border-radius:var(--mc-r-md);color:var(--mc-text);font:inherit;font-size:11px;cursor:pointer}
  html.mcx #s-cam .mcx-optbtn svg{width:22px;height:22px}
  html.mcx #s-cam .mcx-optbtn[aria-expanded="true"]{background:var(--mc-sel-bg);border-color:var(--mc-gold)}
  html.mcx #s-cam .mcx-optbtn:disabled{opacity:.45}
  html.mcx #s-cam .mcx-camopts{grid-row:3}
  html.mcx #s-cam .mcx-camopts:focus{outline:none}
  html.mcx #s-cam .mcx-camopts h3{margin:0 0 6px}
  html.mcx #s-cam .mcx-camopts .seg{margin-bottom:10px}
  html.mcx #s-cam .mcx-camopts .check{margin-bottom:2px}
  html.mcx #s-cam .mcx-camopts .hint{margin-top:6px;font-size:var(--mc-fs-xs)}
  html.mcx #s-cam .mcx-optshead{display:none}
  html.mcx #s-cam .mcs-camopts{margin:4px 0 0}
  html.mcx #slotCam .mcr-cam:not([role="dialog"]){position:static!important;inset:auto!important;background:none!important;padding:0!important;display:block!important;z-index:auto!important}
  body.mc-shooting #s-cam .mcx-optbtn{visibility:hidden}
  /* iPhone: options in a sheet over the controls, the camera stays in view */
  @media (max-width:700px) and (orientation:portrait), (max-width:479px){
    html.mcx #s-cam .mcx-camopts{position:fixed;left:8px;right:8px;bottom:calc(var(--mcx-bar) + 8px);z-index:40;max-height:calc(var(--mcx-avail) * .62);overflow:auto;overscroll-behavior:contain;
      background:var(--mc-elevated,var(--mc-surface));background-image:var(--mc-grain);border:1px solid var(--mc-border);border-radius:var(--mc-r-lg);box-shadow:var(--mc-shadow-3);padding:0 14px 14px}
    html.mcx #s-cam .mcx-camopts[hidden]{display:none}
    html.mcx #s-cam .mcx-optshead{display:flex;position:sticky;top:0;z-index:1;align-items:center;justify-content:space-between;margin:0 -14px 8px;padding:6px 6px 6px 14px;background:inherit;border-bottom:1px solid var(--mc-border)}
    html.mcx #s-cam .mcx-optshead b{font-weight:600}
    html.mcx #s-cam .mcx-optshead button{min-width:44px;min-height:44px;background:none;border:0;color:var(--mc-text);font-size:22px;cursor:pointer;border-radius:50%}
  }
  /* iPad / desktop / phone landscape: camera + control column side by side */
  @media (min-width:701px), (orientation:landscape) and (min-width:480px){
    html.mcx #s-cam .booth{flex-direction:row;gap:16px;align-items:stretch}
    html.mcx #s-cam .booth > div:first-child{flex:1 1 auto;justify-content:center}
    html.mcx #s-cam .stage{max-width:min(100%,calc((var(--mcx-avail) - 70px) * 4 / 3))}
    html.mcx #s-cam .side{flex:0 0 clamp(260px,30vw,320px);display:flex;flex-direction:column;align-items:stretch;align-content:stretch;overflow:hidden;padding:12px}
    html.mcx #s-cam .side > *{flex:none}
    html.mcx #s-cam .camframe{flex-direction:row;gap:12px;justify-content:center;padding-bottom:8px;border-bottom:1px solid var(--mc-border)}
    html.mcx #s-cam #camFrame{max-height:min(120px,calc(var(--mcx-avail) * .16));max-width:120px}
    html.mcx #s-cam #changeFrameBtn{font-size:var(--mc-fs-sm);min-height:44px}
    html.mcx #s-cam .mcx-timer{flex-direction:column;align-items:stretch;gap:4px}
    html.mcx #s-cam .mcx-optbtn{display:none}
    html.mcx #s-cam .mcx-camopts{flex:1 1 auto;min-height:0;overflow:auto;overscroll-behavior:contain;padding-top:4px}
    html.mcx #s-cam .mcx-camopts[hidden]{display:block}
    html.mcx #s-cam #shootBtn{order:9;min-height:52px}
  }
  @media (min-width:701px) and (orientation:portrait) and (min-height:900px){
    html.mcx #s-cam .booth{flex-direction:column;justify-content:flex-start}
    html.mcx #s-cam .booth > div:first-child{flex:0 1 auto}
    html.mcx #s-cam .stage{max-width:min(100%,calc((var(--mcx-avail) - 330px) * 4 / 3))}
    html.mcx #s-cam .side{flex:1 1 auto;display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1.3fr);grid-template-rows:auto auto minmax(0,1fr);gap:10px 18px;align-content:stretch}
    html.mcx #s-cam .side > *{grid-column:1}
    html.mcx #s-cam .camframe{grid-row:1;justify-content:flex-start;border-bottom:0;padding:0}
    html.mcx #s-cam .mcx-timer{grid-row:2}
    html.mcx #s-cam #shootBtn{grid-row:3;grid-column:1;align-self:end;min-height:60px}
    html.mcx #s-cam .mcx-camopts{grid-column:2;grid-row:1/-1;min-height:0;overflow:auto;padding:0 2px}
  }
  @media (max-height:520px) and (orientation:landscape){
    html.mcx #s-cam .thumbs .t{max-width:44px}
    html.mcx #s-cam .camframe{display:none}
    html.mcx #s-cam .side{padding:8px 10px}
  }

  /* ---------- 사진 고르기 ---------- */
  html.mcx #s-select .select-wrap{height:100%;min-height:0;display:flex;flex-direction:column;align-items:center}
  html.mcx #s-select .select-wrap > *{flex:none}
  html.mcx #s-select h2{font-size:20px;margin:0}
  html.mcx #s-select .sub{margin:0 0 6px;font-size:var(--mc-fs-sm)}
  html.mcx #s-select .quick{margin:0 0 8px}
  html.mcx #s-select .quick button{padding:6px 12px}
  html.mcx #s-select #pickGrid{flex:1 1 auto;min-height:0;width:100%;margin:0 0 8px;align-content:center;justify-content:center;gap:8px}
  html.mcx #s-select #pickGrid.mcx-sized{grid-template-columns:repeat(var(--mcx-pc,4),var(--mcx-pw,1fr))!important}
  html.mcx #s-select .pick .re{right:4px;bottom:4px;padding:4px 9px;min-height:30px}
  html.mcx #s-select .pick .n{width:26px;height:26px;top:5px;left:5px;font-size:14px}
  html.mcx #s-select .actions{width:100%;max-width:560px;flex-wrap:nowrap;gap:8px}
  html.mcx #s-select .actions > button{flex:1 1 0;min-width:0}
  html.mcx #s-select #pickGrid.mcx-tiny .re span{display:none}
  html.mcx #s-select #pickGrid.mcx-tiny .re{padding:3px 8px;min-height:28px}
  html.mcx #s-select .select-wrap > p.small{display:none}
  @media (max-height:520px) and (orientation:landscape){html.mcx #s-select .sub{display:none}html.mcx #s-select h2{font-size:17px}html.mcx #s-select .quick{margin-bottom:4px}}
  @media (hover:hover) and (pointer:fine){html.mcx #s-select .select-wrap > p.small{display:block;margin:6px 0 0}}

  /* ---------- 꾸미기 ---------- */
  html.mcx #s-edit .editor{height:100%;min-height:0;display:flex;flex-direction:column;gap:8px;align-items:stretch;max-width:1320px}
  html.mcx #s-edit .canvas-box{flex:0 0 auto;height:clamp(150px,calc(var(--mcx-avail) * .4),620px);min-height:0;justify-content:center;gap:4px;position:relative}
  html.mcx #s-edit #out{height:auto!important;width:auto!important;max-width:100%!important;max-height:100%!important;margin:0 auto}
  html.mcx #s-edit .canvas-box:has(.dd-quick:not([hidden])) #out,html.mcx #s-edit .canvas-box:has(.canvas-tip:not([hidden])) #out{max-height:calc(100% - 50px)!important}
  html.mcx #s-edit .canvas-tip{font-size:11px;line-height:1.4}
  html.mcx #s-edit .panel{flex:1 1 auto;min-height:0;max-height:none!important;padding-bottom:8px}
  html.mcx #s-edit .tabs{display:grid;grid-template-columns:repeat(auto-fill,minmax(64px,1fr));gap:0 2px;overflow:visible;padding:2px 6px 0}
  html.mcx #s-edit .tabs button{padding:8px 4px 7px;font-size:var(--mc-fs-sm);min-height:40px;text-align:center;overflow:hidden;text-overflow:ellipsis}
  html.mcx #s-edit .tabbody{flex:1 1 auto;min-height:0;padding:10px 12px 2px;overscroll-behavior:contain}
  html.mcx #s-edit .panel section{margin-bottom:12px}
  html.mcx #s-edit .panel .small,html.mcx #s-edit .panel .count-hint{font-size:11.5px}
  html.mcx #s-edit .tiles button canvas{max-height:84px}
  /* 320 px (Split View): four background tiles leave ~50 px for a label; "Custom background" needs three columns */
  @media (max-width:359px){html.mcx #s-edit #bgs.tiles.four{grid-template-columns:repeat(3,minmax(0,1fr))}}
  html.mcx #s-edit .bottom{flex:none;max-height:none;overflow:visible;display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr) 52px;gap:6px;padding:8px 10px 0}
  html.mcx #s-edit .bottom .primary,html.mcx #s-edit .bottom .qrbtn{grid-column:auto;padding:8px 6px;min-height:48px;font-size:var(--mc-fs-sm);letter-spacing:-.01em;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  html.mcx #s-edit .mcx-morebtn{display:flex;align-items:center;justify-content:center;min-height:48px;padding:0;background:transparent;border:1px solid var(--mc-border-strong);border-radius:var(--mc-r-sm);color:var(--mc-text);cursor:pointer}
  html.mcx #s-edit .mcx-morebtn svg{width:22px;height:22px}
  html.mcx #s-edit .mcx-morebtn[aria-expanded="true"]{background:var(--mc-sel-bg);border-color:var(--mc-gold)}
  html.mcx #s-edit .mcx-more{grid-column:1/-1;display:grid;grid-template-columns:repeat(auto-fill,minmax(104px,1fr));gap:6px;max-height:min(calc(42*var(--vh,1vh)),calc(var(--mcx-avail) * .42));overflow:auto;overscroll-behavior:contain;padding:2px 0 2px}
  html.mcx #s-edit .mcx-more[hidden]{display:none}
  html.mcx #s-edit .mcx-more .secondary,html.mcx #s-edit .mcx-more button{width:100%;min-height:44px;padding:6px 6px;font-size:var(--mc-fs-xs);border-radius:var(--mc-r-sm);white-space:normal;line-height:1.25}
  html.mcx #s-edit .mcx-more #slotEdit{display:contents}
  html.mcx #s-edit .mcx-more #slotEdit > *:not(button){grid-column:1/-1}
  html.mcx #s-edit .panel:has(.mcx-more:not([hidden])) .tabbody{min-height:56px}
  /* ⋯ open on a phone: the extra actions take the tool panel's place, so every one of them can be reached */
  html.mcx #s-edit .panel:has(.mcx-morebtn[aria-expanded="true"]) .tabs,html.mcx #s-edit .panel:has(.mcx-morebtn[aria-expanded="true"]) .tabbody{display:none}
  html.mcx #s-edit .panel:has(.mcx-morebtn[aria-expanded="true"]) .bottom{flex:1 1 auto;min-height:0;grid-template-rows:auto minmax(0,1fr);align-content:start}
  html.mcx #s-edit .panel:has(.mcx-morebtn[aria-expanded="true"]) .mcx-more{max-height:none;min-height:0;align-content:start}
  @media (min-width:701px), (orientation:landscape) and (min-width:480px){
    html.mcx #s-edit .editor{flex-direction:row;gap:20px;justify-content:center}
    html.mcx #s-edit .canvas-box{flex:1 1 auto;height:auto;max-width:calc(100% - 340px)}
    html.mcx #s-edit .panel{flex:0 0 clamp(330px,40vw,440px)}
    html.mcx #s-edit .tabs{grid-template-columns:repeat(auto-fill,minmax(72px,1fr))}
  }
  /* iPad and desktop have the room: every save action in view, no ⋯ */
  @media (min-width:701px) and (min-height:900px){
    html.mcx #s-edit .bottom{grid-template-columns:minmax(0,1fr) minmax(0,1fr)}
    html.mcx #s-edit .mcx-morebtn{display:none}
    html.mcx #s-edit .mcx-more[hidden]{display:grid}
    html.mcx #s-edit .mcx-more{grid-template-columns:repeat(3,minmax(0,1fr));max-height:calc(var(--mcx-avail) * .3)}
  }

  /* the doodle bar under the preview: always one line, the hint gives way first */
  html.mcx #s-edit .dd-quick{flex-wrap:nowrap;max-width:100%}
  html.mcx #s-edit .dd-quick button{flex:none}
  html.mcx #s-edit .dd-quick .dd-hint{flex:0 1 auto;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
  /* short landscape phones: two rows of tool tabs at most, the doodle bar on one line */
  @media (max-height:520px) and (orientation:landscape){
    html.mcx #s-edit .tabs{grid-template-columns:repeat(auto-fill,minmax(54px,1fr));padding-top:0}
    html.mcx #s-edit .tabs button{min-height:34px;padding:5px 2px 4px;font-size:var(--mc-fs-xs)}
    html.mcx #s-edit .tabbody{padding-top:6px}
    html.mcx #s-edit .bottom{padding-top:6px}
    html.mcx #s-edit .bottom .primary,html.mcx #s-edit .bottom .qrbtn,html.mcx #s-edit .mcx-morebtn{min-height:44px}
    html.mcx #s-edit .dd-quick{flex-wrap:nowrap;gap:4px}
    html.mcx #s-edit .dd-quick .dd-hint{display:none}
    html.mcx #s-edit .dd-quick button{padding:0 10px;font-size:var(--mc-fs-sm)}
    html.mcx #s-edit .canvas-box:has(.dd-quick:not([hidden])) #out{max-height:calc(100% - 48px)!important}
  }
  /* ---------- the other tabs: denser, fewer words ---------- */
  html.mcx .mcs{padding-top:0}
  html.mcx .mcs-head{margin:2px 0 10px}
  html.mcx .mcs-card{padding:14px;margin-bottom:10px}
  html.mcx .mcs-sgroup{margin-bottom:12px}
  html.mcx .mcs-sgroup > h3{margin-bottom:5px}
  html.mcx .mcs-rowbtn{min-height:48px;padding:6px 12px;gap:10px;grid-template-columns:30px minmax(0,1fr) auto 16px}
  html.mcx .mcs-rico{width:30px;height:30px}
  html.mcx .mcs-rico svg{width:16px;height:16px}
  html.mcx .mcs-tgroup{margin-bottom:14px}
  html.mcx .mcs-tgrid > button.mcs-hcard{min-height:64px;padding:10px 14px}
  html.mcx .mcs-pane-head{margin:0 0 10px}
  @media (max-width:700px) and (orientation:portrait), (max-width:479px){
    html.mcx .mcs-head h2,html.mcx .mcs-pane-head h2{font-size:22px}
    html.mcx .mcs-head p,html.mcx .mcs-tgroup > p,html.mcx .mcs-pane-lead{display:none}
    html.mcx .mcs-tgrid > button.mcs-hcard .mcs-hdesc{display:-webkit-box;-webkit-line-clamp:1;-webkit-box-orient:vertical;overflow:hidden}
    html.mcx .mcs-tgrid > button.mcs-hcard{grid-template-columns:36px minmax(0,1fr) 16px;column-gap:10px;min-height:58px}
    html.mcx .mcs-tgrid > button.mcs-hcard .mcs-hico{width:36px;height:36px}
  }
  /* iPad portrait: 설정 list in two columns, 함께 already two */
  @media (min-width:701px) and (max-width:900px){
    html.mcx #s-settings:not(.mcs-inpane) .mcs-setnav{columns:2;column-gap:14px}
    html.mcx #s-settings .mcs-sgroup{break-inside:avoid}
  }
  @media (min-width:1100px){html.mcx .mcs-tgrid{grid-template-columns:repeat(3,minmax(0,1fr))}}
  /* 프레임 tab (list view): one line of text, the two "new" buttons side by side, smaller cards */
  html.mcx .ft-ghead{margin-bottom:10px;gap:8px}
  html.mcx .ft-cards{grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:10px}
  html.mcx .ft-thumb{height:150px;padding:8px}
  html.mcx .ft-newbtn{min-height:64px;padding:10px 12px}
  html.mcx .ft-meta{padding:8px 10px 0}
  html.mcx .ft-acts{padding:8px 10px 10px}
  @media (max-width:700px) and (orientation:portrait), (max-width:479px){
    html.mcx .ft-gtitle h2{font-size:22px}
    html.mcx .ft-gtitle p{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-size:var(--mc-fs-xs)}
    html.mcx .ft-gact{width:100%}
    html.mcx .ft-gact .ft-lay{min-width:0;flex:1 1 auto}
    html.mcx .ft-cards{grid-template-columns:repeat(2,minmax(0,1fr));gap:8px}
    html.mcx .ft-new{grid-column:1/-1;flex-direction:row;gap:8px}
    html.mcx .ft-newbtn{min-height:52px}
    html.mcx .ft-newbtn small{display:none}
    html.mcx .ft-thumb{height:130px}
  }
  /* dialogs: less padding, always inside the screen */
  html.mcx .modal-card{max-height:calc(var(--mcx-h) - 24px - env(safe-area-inset-top,0px) - env(safe-area-inset-bottom,0px));overflow:auto;overscroll-behavior:contain}
  @media (max-width:700px) and (orientation:portrait), (max-width:479px){html.mcx .modal-card{padding:20px 16px 16px}html.mcx .modal-card h2{font-size:20px}}
  /* 갤러리 */
  html.mcx .mcs-note{padding:9px 12px;margin-bottom:10px;font-size:var(--mc-fs-xs)}
  @media (min-width:701px), (orientation:landscape) and (min-width:480px){html.mcx .mcs-lib{grid-template-columns:repeat(auto-fill,minmax(140px,1fr));gap:10px}}
  `;

  /* ---------- metrics ---------- */
  let raf = 0;
  function visBar() {
    const bar = $('.mc-tabbar');
    if (!bar || bar.hidden) return 0;
    const cs = getComputedStyle(bar);
    if (cs.display === 'none' || cs.visibility === 'hidden') return 0;
    const r = bar.getBoundingClientRect();
    if (!r.height || r.top >= innerHeight) return 0;
    return Math.max(0, Math.round(innerHeight - r.top));   // floating pill on wide screens: its top edge counts
  }
  function measure() {
    raf = 0;
    const H = Math.round((window.visualViewport && visualViewport.height && Math.abs(visualViewport.scale - 1) < 0.01) ? visualViewport.height : innerHeight) || innerHeight;
    const hd = $('header');
    const hdr = hd ? Math.round(hd.getBoundingClientRect().height) : 0;
    root.style.setProperty('--mcx-h', H + 'px');
    root.style.setProperty('--mcx-hdr', hdr + 'px');
    root.style.setProperty('--mcx-bar', visBar() + 'px');
    const act = $('main > .screen.active');
    const fit = !!(act && FIT[act.id]);
    root.classList.toggle('mcx-fit', fit);
    root.dataset.mcxScreen = act ? act.id : '';
    if (act && act.id === 's-select') sizeGrid();
  }
  function refresh() { if (!raf) raf = (window.requestAnimationFrame || setTimeout)(measure); }

  /* ---------- 사진 고르기: the biggest grid that fits ---------- */
  function sizeGrid() {
    const g = $('#pickGrid'); if (!g) return;
    const n = g.children.length; if (!n) return;
    g.classList.remove('mcx-sized');
    const r = g.getBoundingClientRect();
    const W = r.width, H = r.height, gap = 8;
    if (W < 40 || H < 40) return;
    let best = { c: Math.min(4, n), w: 0 };
    for (let c = 1; c <= n; c++) {
      const rows = Math.ceil(n / c);
      const wByW = (W - gap * (c - 1)) / c;
      const wByH = ((H - gap * (rows - 1)) / rows - 6) * 4 / 3;   // 4:3 photos + the 3 px border
      const w = Math.floor(Math.min(wByW, wByH));
      if (w > best.w) best = { c, w };
    }
    g.style.setProperty('--mcx-pc', best.c);
    g.style.setProperty('--mcx-pw', Math.max(60, best.w) + 'px');
    g.classList.add('mcx-sized');
    g.classList.toggle('mcx-tiny', best.w < 140);
  }

  /* ---------- DOM: small regroupings (ids and handlers untouched) ---------- */
  const ic = (d) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">${d}</svg>`;
  const I_OPTS = ic('<path d="M4 7h10M18 7h2M4 17h4M12 17h8"/><circle cx="16" cy="7" r="2"/><circle cx="10" cy="17" r="2"/>');
  const I_MORE = ic('<circle cx="5.6" cy="12.2" r="1.4" fill="currentColor"/><circle cx="12" cy="11.9" r="1.4" fill="currentColor"/><circle cx="18.4" cy="12.1" r="1.4" fill="currentColor"/>');
  function el(tag, attrs, kids) {
    const e = document.createElement(tag);
    Object.entries(attrs || {}).forEach(([k, v]) => { if (k === 'html') e.innerHTML = v; else if (k === 'text') e.textContent = v; else if (v != null) e.setAttribute(k, v); });
    (kids || []).forEach((k) => k && e.appendChild(k));
    return e;
  }
  const narrow = () => { try { return matchMedia('(max-width:700px) and (orientation:portrait), (max-width:479px)').matches; } catch (e) { return false; } };

  function frameScreen() {
    const side = $('#s-frame .side'); if (!side || side.querySelector('.mcx-pairs')) return;
    const cH = $('#preCountH'), cS = $('#preCountSeg'), hint = $('#preCountHint'), lS = $('#preLayoutSeg');
    if (!cH || !cS || !lS) return;
    const lH = lS.previousElementSibling && lS.previousElementSibling.tagName === 'H3' ? lS.previousElementSibling : null;
    const pairs = el('div', { class: 'mcx-pairs' });
    side.insertBefore(pairs, cH);
    pairs.appendChild(el('div', { class: 'mcx-pair' }, [cH, cS]));
    pairs.appendChild(el('div', { class: 'mcx-pair' }, [lH, lS]));
    if (hint) pairs.appendChild(hint);
  }

  let optsBtn = null, opts = null;
  function setOpts(open) {
    if (!opts || !optsBtn) return;
    opts.hidden = !open;
    optsBtn.setAttribute('aria-expanded', String(open));
    if (open && narrow()) { try { opts.focus({ preventScroll: true }); } catch (e) { /* ignore */ } }
  }
  function camScreen() {
    const side = $('#s-cam .side'); if (!side || side.querySelector('.mcx-camopts')) return;
    const timer = $('#timerSeg'), sb = $('#shootBtn'); if (!timer || !sb) return;
    const tH = timer.previousElementSibling && timer.previousElementSibling.tagName === 'H3' ? timer.previousElementSibling : null;
    const tw = el('div', { class: 'mcx-timer' }, [tH, timer]);
    const cfw = side.querySelector(':scope > .camframe');
    side.insertBefore(tw, cfw ? cfw.nextSibling : side.firstChild);   // after .camframe
    opts = el('div', { class: 'mcx-camopts', id: 'mcxCamOpts', role: 'group', 'aria-label': '촬영 옵션', tabindex: '-1' });
    const close = el('button', { type: 'button', 'aria-label': '촬영 옵션 닫기', text: '×' });
    close.addEventListener('click', () => { setOpts(false); try { optsBtn.focus(); } catch (e) { /* ignore */ } });
    opts.appendChild(el('div', { class: 'mcx-optshead' }, [el('b', { text: '촬영 옵션' }), close]));
    // everything between the timer and the shutter goes into the options group (filter, camera, checks, module options)
    const move = [];
    for (let n = tw.nextElementSibling; n; n = n.nextElementSibling) { if (n !== sb) move.push(n); }
    move.forEach((n) => opts.appendChild(n));
    side.appendChild(opts);
    side.insertBefore(sb, opts);
    optsBtn = el('button', { type: 'button', class: 'mcx-optbtn', id: 'mcxOptBtn', 'aria-controls': 'mcxCamOpts', 'aria-expanded': 'false', html: I_OPTS + '<span>옵션</span>' });
    optsBtn.addEventListener('click', () => setOpts(opts.hidden));
    side.insertBefore(optsBtn, opts);
    opts.hidden = true;
    // modules that add to the camera panel later (duo, event) land after the shutter: keep the shutter row together
    try {
      new MutationObserver(() => {
        if (sb.parentNode === side && optsBtn.parentNode === side && sb.nextElementSibling !== optsBtn) side.insertBefore(optsBtn, sb.nextElementSibling);
      }).observe(side, { childList: true });
    } catch (e) { /* ignore */ }
    const cf = $('#camFrame'), ch = $('#changeFrameBtn');
    if (cf && ch) { cf.setAttribute('aria-hidden', 'true'); cf.addEventListener('click', () => { if (!ch.disabled) ch.click(); }); }
    document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && opts && !opts.hidden && narrow()) { setOpts(false); e.stopPropagation(); } }, true);
    document.addEventListener('pointerdown', (e) => { if (opts && !opts.hidden && narrow() && !opts.contains(e.target) && !optsBtn.contains(e.target)) setOpts(false); }, true);
    if (MC.hooks && Array.isArray(MC.hooks.onShow)) MC.hooks.onShow.push(() => setOpts(false));
    const obs = new MutationObserver(() => { if (document.body.classList.contains('mc-shooting')) setOpts(false); });
    try { obs.observe(document.body, { attributes: true, attributeFilter: ['class'] }); } catch (e) { /* ignore */ }
  }

  let moreBtn = null, more = null;
  function editScreen() {
    const bottom = $('#s-edit .bottom'); if (!bottom || bottom.querySelector('.mcx-more')) return;
    const qr = $('#qrBtn'), save = $('#saveBtn'); if (!qr || !save) return;
    more = el('div', { class: 'mcx-more', id: 'mcxEditMore', role: 'group', 'aria-label': '저장 · 공유 더 보기' });
    Array.from(bottom.children).forEach((n) => { if (n !== qr && n !== save) more.appendChild(n); });
    moreBtn = el('button', { type: 'button', class: 'mcx-morebtn', id: 'mcxMoreBtn', 'aria-controls': 'mcxEditMore', 'aria-expanded': 'false', 'aria-label': '저장 · 공유 더 보기', title: '더 보기', html: I_MORE });
    moreBtn.addEventListener('click', () => { const open = more.hidden; more.hidden = !open; moreBtn.setAttribute('aria-expanded', String(open)); });
    bottom.appendChild(moreBtn);
    bottom.appendChild(more);
    more.hidden = true;
    if (MC.hooks && Array.isArray(MC.hooks.onShow)) MC.hooks.onShow.push(() => { if (more && !more.hidden) { more.hidden = true; moreBtn.setAttribute('aria-expanded', 'false'); } });
    // a module button added straight to .bottom later goes to the same group
    try { new MutationObserver(() => { Array.from(bottom.children).forEach((n) => { if (n !== qr && n !== save && n !== moreBtn && n !== more) more.appendChild(n); }); }).observe(bottom, { childList: true }); } catch (e) { /* ignore */ }
  }

  function injectCSS() {
    let st = document.getElementById('mcx-css');
    if (!st) { st = document.createElement('style'); st.id = 'mcx-css'; st.textContent = CSS; }
    (document.head || document.documentElement).appendChild(st);   // last, so it follows the modules' own styles
  }

  function boot() {
    root.classList.add('mcx');
    injectCSS();
    frameScreen(); camScreen(); editScreen();
    measure();
    addEventListener('resize', refresh);
    addEventListener('orientationchange', () => setTimeout(refresh, 250));
    if (window.visualViewport) visualViewport.addEventListener('resize', refresh);
    if (MC.hooks && Array.isArray(MC.hooks.onShow)) MC.hooks.onShow.push(() => { refresh(); setTimeout(refresh, 60); });
    try {
      const mo = new MutationObserver(refresh);
      mo.observe(document.body, { attributes: true, attributeFilter: ['class'] });
      const bar = $('.mc-tabbar'); if (bar) mo.observe(bar, { attributes: true, attributeFilter: ['hidden', 'class', 'style'] });
      const main = $('main'); if (main) mo.observe(main, { subtree: true, attributes: true, attributeFilter: ['class'] });
      const g = $('#pickGrid'); if (g) mo.observe(g, { childList: true });
      if (window.ResizeObserver) { const ro = new ResizeObserver(refresh); const hd = $('header'); if (hd) ro.observe(hd); }
    } catch (e) { /* ignore */ }
    // modules add their own <style> later: stay last
    setTimeout(injectCSS, 0); setTimeout(() => { injectCSS(); refresh(); }, 400);
    try { new MutationObserver((ms) => { if (ms.some((m) => Array.from(m.addedNodes).some((n) => n.tagName === 'STYLE' && n.id !== 'mcx-css'))) injectCSS(); }).observe(document.head, { childList: true }); } catch (e) { /* ignore */ }
  }

  MC.compact = { refresh, avail: () => { const cs = getComputedStyle(root); return parseFloat(cs.getPropertyValue('--mcx-h')) - parseFloat(cs.getPropertyValue('--mcx-hdr')) - parseFloat(cs.getPropertyValue('--mcx-bar')); }, _t: { sizeGrid, measure, setOpts } };
  if (typeof MC.onReady === 'function') MC.onReady(() => { try { boot(); } catch (e) { console.warn('[compact]', e); } });
  else document.addEventListener('DOMContentLoaded', () => { try { boot(); } catch (e) { console.warn('[compact]', e); } });
})();
