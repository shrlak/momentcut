import Foundation

/// 파일로 보내기: one HTML file with the photo inside that anyone can open and scratch, without the app, a server or the internet.
public enum GiftFile {
    /// The file. `english` is the sender's language; width and height are those of the JPEG.
    public static func html(jpeg: Data, width: Int, height: Int, cover: GiftCover, note: String, from: String, english: Bool) -> Data {
        let from = KeepsakeText.clean(from, max: Gift.fromLength), note = KeepsakeText.clean(note, max: Gift.noteLength)
        func x(_ ko: String, _ en: String) -> String { english ? en : ko }
        let values = [
            "LANG": x("ko", "en"),
            "TITLE": escaped(from.isEmpty ? x("선물이 도착했어요", "A gift has arrived") : x(from + "님이 보낸 선물", "A gift from " + from)),
            "HEAD": x("선물이 도착했어요", "A gift has arrived"),
            "HINT": x("손가락이나 마우스로 카드를 문질러 주세요.", "Rub the card with your finger or mouse."),
            "ALL": x("한 번에 열기", "Open all at once"),
            "SAVE": x("사진 저장", "Save photo"),
            "FOOT": x("Moment Cut으로 만든 선물이에요. 이 파일은 인터넷 없이도 열려요.", "A gift made with Moment Cut. This file opens even without internet."),
            "SRC": quoted("data:image/jpeg;base64," + jpeg.base64EncodedString()), "FROM": quoted(from), "NOTE": quoted(note),
            "EN": english ? "true" : "false", "W": "\(width)", "H": "\(height)", "COVER": quoted(cover.rawValue), "PC": "%",
        ]
        // One pass over the template, so that a note that looks like a placeholder stays a note.
        var out = Data()
        for (i, part) in page.components(separatedBy: "%").enumerated() { out.append(contentsOf: (i % 2 == 0 ? part : values[part] ?? "").utf8) }
        return out
    }

    private static func escaped(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
    /// A JavaScript string that is safe inside <script>.
    private static func quoted(_ s: String) -> String {
        var out = "\""
        for u in s.unicodeScalars {
            switch u {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "<": out += "\\u003c"
            case "\u{2028}": out += "\\u2028"
            case "\u{2029}": out += "\\u2029"
            default: out.unicodeScalars.append(u)
            }
        }
        return out + "\""
    }

    /// The page of js/gift.js (`htmlFile`) with its scratch card (`mountScratch`), unchanged; %NAME% marks what is filled in.
    /// A percent sign of the page itself is written %PC%.
    private static let page = ##"""
<!doctype html>
<html lang="%LANG%"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="referrer" content="no-referrer"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'; script-src 'unsafe-inline'">
<title>%TITLE% · Moment Cut</title>
<style>
html,body{margin:0;min-height:100%PC%;background:radial-gradient(120%PC% 80%PC% at 50%PC% 0%PC%,#2b2a5c,#15142e 70%PC%);color:#f7f3ec;font-family:'IBM Plex Sans KR','Apple SD Gothic Neo','Malgun Gothic',system-ui,sans-serif}
main{max-width:520px;margin:0 auto;padding:28px 16px 40px;text-align:center}
.wm{font-family:'Playfair Display',Georgia,serif;font-style:italic;font-size:20px;letter-spacing:.02em;opacity:.85}
h1{font-family:'Playfair Display',Georgia,serif;font-style:italic;font-weight:normal;font-size:30px;margin:14px 0 4px}
p{color:#b6bdd5;line-height:1.6;margin:0 0 16px}
button,a.btn{display:inline-flex;align-items:center;justify-content:center;min-height:44px;padding:10px 18px;border-radius:999px;border:1px solid rgba(255,255,255,.25);background:rgba(255,255,255,.06);color:#f7f3ec;font:inherit;text-decoration:none;cursor:pointer;margin:6px}
a.btn.gold{background:#f2c14e;color:#2a1d00;border-color:#f2c14e;font-weight:600}
.note{margin:18px auto 0;max-width:420px;padding:14px 16px;border-radius:14px;background:rgba(255,255,255,.07);border:1px solid rgba(255,255,255,.14);color:#f7f3ec;font-size:17px;line-height:1.6;white-space:pre-wrap}
.fine{font-size:12px;color:#949db9;margin-top:22px}
@media (prefers-reduced-motion:reduce){*{transition:none!important;animation:none!important}}
</style></head><body><main>
<div class="wm">Moment Cut</div>
<h1>%HEAD% 🎁</h1>
<p id="from"></p>
<div id="card"></div>
<p id="hint" style="margin-top:14px">%HINT%</p>
<button type="button" id="all">%ALL%</button>
<div id="after" hidden><div class="note" id="note" hidden></div><a class="btn gold" id="dl" download="momentcut-gift.jpg">%SAVE%</a></div>
<p class="fine">%FOOT%</p>
</main>
<script>
(function(){
var SRC=%SRC%,FROM=%FROM%,NOTE=%NOTE%,EN=%EN%;
var mount=function mountScratch(box, o) {
    var doc = box.ownerDocument, win = doc.defaultView || window;
    var W = +o.w || 600, H = +o.h || 1800, thr = o.threshold || 0.55, done = false, last = null, n = 0;
    var wrap = doc.createElement('div'), img = doc.createElement('img'), cv = doc.createElement('canvas');
    wrap.className = 'mcsc'; wrap.style.cssText = 'position:relative;margin:0 auto;border-radius:10px;overflow:hidden;box-shadow:0 12px 40px rgba(0,0,0,.45);background:#fff;touch-action:none;user-select:none;-webkit-user-select:none';
    img.alt = o.alt || '선물 사진'; img.src = o.src; img.draggable = false;
    img.style.cssText = 'display:block;width:100%PC%;height:100%PC%;object-fit:cover;pointer-events:none;visibility:hidden';
    cv.setAttribute('role', 'img'); cv.setAttribute('aria-label', o.label || '긁는 카드예요. 손가락이나 마우스로 문질러 주세요.');
    cv.style.cssText = 'position:absolute;inset:0;width:100%PC%;height:100%PC%;touch-action:none;cursor:grab;transition:opacity .6s ease';
    wrap.appendChild(img); wrap.appendChild(cv); box.appendChild(wrap);
    var cols = 16, rows = Math.max(4, Math.round(cols * H / W)), cells = new Uint8Array(cols * rows), cleared = 0;
    var cw = 0, ch = 0, dpr = 1, ctx = null;
    function size() {
      var vw = Math.min(win.innerWidth || 400, 1200), vh = win.innerHeight || 700;
      var maxW = Math.min(vw * 0.92, 440), maxH = vh * 0.66, ww = Math.min(maxW, maxH * W / H);
      wrap.style.width = Math.round(ww) + 'px'; wrap.style.height = Math.round(ww * H / W) + 'px';
      cw = Math.round(ww); ch = Math.round(ww * H / W); dpr = Math.min(2, win.devicePixelRatio || 1);
      cv.width = Math.max(1, Math.round(cw * dpr)); cv.height = Math.max(1, Math.round(ch * dpr));
      ctx = cv.getContext('2d'); paint(); img.style.visibility = 'visible';
    }
    function rnd(seed) { return function () { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; }; }
    function paint() {
      if (!ctx) return;
      var c = ctx, w = cv.width, hh = cv.height, R = rnd(7), g, i;
      c.save(); c.globalCompositeOperation = 'source-over';
      var kind = o.cover || 'gold';
      if (kind === 'snow') { g = c.createLinearGradient(0, 0, 0, hh); g.addColorStop(0, '#cfe0f3'); g.addColorStop(1, '#f7fbff'); }
      else if (kind === 'hanji') { g = c.createLinearGradient(0, 0, w, hh); g.addColorStop(0, '#efe2c4'); g.addColorStop(1, '#e4d2ab'); }
      else if (kind === 'rose') { g = c.createLinearGradient(0, 0, w, hh); g.addColorStop(0, '#f4b6c4'); g.addColorStop(1, '#fbe4ea'); }
      else { g = c.createLinearGradient(0, 0, w, hh); g.addColorStop(0, '#a77a22'); g.addColorStop(0.45, '#f3d27a'); g.addColorStop(0.55, '#fbe7a6'); g.addColorStop(1, '#b8892b'); }
      c.fillStyle = g; c.fillRect(0, 0, w, hh);
      var k = w / 400;
      for (i = 0; i < 70; i++) {
        var x = R() * w, y = R() * hh, s = (2 + R() * 6) * k;
        c.globalAlpha = 0.25 + R() * 0.35;
        if (kind === 'snow') { c.fillStyle = '#ffffff'; c.beginPath(); c.arc(x, y, s, 0, 7); c.fill(); }
        else if (kind === 'hanji') { c.strokeStyle = 'rgba(140,110,60,.5)'; c.lineWidth = k; c.beginPath(); c.moveTo(x, y); c.quadraticCurveTo(x + s * 3, y + s, x + s * 6, y - s); c.stroke(); }
        else if (kind === 'rose') { c.fillStyle = '#e37791'; c.beginPath(); c.ellipse(x, y, s * 1.6, s, R() * 3, 0, 7); c.fill(); }
        else { c.strokeStyle = 'rgba(255,255,255,.7)'; c.lineWidth = k * 1.2; c.beginPath(); c.moveTo(x - s * 2, y + s * 2); c.lineTo(x + s * 2, y - s * 2); c.stroke(); }
      }
      c.globalAlpha = 1;
      var dark = kind === 'gold' ? '#5a3d07' : kind === 'hanji' ? '#6b4a1e' : kind === 'rose' ? '#7a2a3f' : '#24406a';
      c.fillStyle = dark; c.textAlign = 'center'; c.textBaseline = 'middle';
      var fs = Math.max(14, Math.min(w / 11, 34 * dpr));
      c.font = '600 ' + fs + "px 'IBM Plex Sans KR','Apple SD Gothic Neo','Malgun Gothic',sans-serif";
      c.fillText(o.title || '긁어서 열어 보세요', w / 2, hh / 2 - fs * 0.7);
      c.font = fs * 1.6 + 'px serif'; c.fillText('✨', w / 2, hh / 2 + fs * 1.1);
      c.font = 'italic ' + fs * 0.7 + "px 'Playfair Display',Georgia,serif"; c.globalAlpha = 0.7;
      c.fillText('Moment Cut', w / 2, hh - fs * 1.2);
      c.restore();
    }
    function mark(px, py) {           // CSS px → coarse grid of cleared cells
      var r = cw * 0.075, cx0 = Math.max(0, Math.floor((px - r) / cw * cols)), cx1 = Math.min(cols - 1, Math.floor((px + r) / cw * cols));
      var cy0 = Math.max(0, Math.floor((py - r) / ch * rows)), cy1 = Math.min(rows - 1, Math.floor((py + r) / ch * rows));
      for (var yy = cy0; yy <= cy1; yy++) for (var xx = cx0; xx <= cx1; xx++) {
        var ccx = (xx + 0.5) * cw / cols, ccy = (yy + 0.5) * ch / rows, dx = ccx - px, dy = ccy - py;
        if (dx * dx + dy * dy <= r * r) { var id = yy * cols + xx; if (!cells[id]) { cells[id] = 1; cleared++; } }
      }
    }
    function stroke(a, b) {
      if (!ctx || done) return;
      ctx.save(); ctx.globalCompositeOperation = 'destination-out'; ctx.lineCap = 'round'; ctx.lineJoin = 'round';
      ctx.lineWidth = cw * 0.15 * dpr; ctx.beginPath(); ctx.moveTo(a.x * dpr, a.y * dpr); ctx.lineTo(b.x * dpr + 0.01, b.y * dpr); ctx.stroke(); ctx.restore();
      var d = Math.hypot(b.x - a.x, b.y - a.y), steps = Math.max(1, Math.ceil(d / (cw * 0.03)));
      for (var i = 0; i <= steps; i++) mark(a.x + (b.x - a.x) * i / steps, a.y + (b.y - a.y) * i / steps);
      if (o.onProgress) o.onProgress(cleared / cells.length);
      if (++n %PC% 4 === 0 || cleared / cells.length >= thr) check();
    }
    function check() { if (!done && cleared / cells.length >= thr) reveal(); }
    function pt(e) { var r = cv.getBoundingClientRect(); return { x: e.clientX - r.left, y: e.clientY - r.top }; }
    function move(e) {
      if (done) return;
      if (!(e.buttons & 1) && e.pointerType === 'mouse') { last = null; return; }
      if (e.pointerType !== 'mouse' && e.pressure === 0 && !(e.buttons & 1)) { last = null; return; }
      e.preventDefault();
      var p = pt(e); stroke(last || p, p); last = p;
    }
    function up() { last = null; check(); }
    cv.addEventListener('pointermove', move);
    cv.addEventListener('pointerdown', function (e) { if (done) return; var p = pt(e); stroke(p, p); last = p; try { cv.setPointerCapture(e.pointerId); } catch (x) { /* ignore */ } });
    cv.addEventListener('pointerup', up); cv.addEventListener('pointercancel', up); cv.addEventListener('pointerleave', function () { last = null; });
    cv.addEventListener('touchmove', function (e) { if (!done) e.preventDefault(); }, { passive: false });
    function chime() {
      try {
        var AC = win.AudioContext || win.webkitAudioContext; if (!AC) return;
        var a = new AC(), t0 = a.currentTime + 0.02;
        [1046.5, 1318.5, 1568, 2093].forEach(function (f, i) {
          var os = a.createOscillator(), gn = a.createGain(); os.type = 'sine'; os.frequency.value = f;
          gn.gain.setValueAtTime(0.0001, t0 + i * 0.09); gn.gain.exponentialRampToValueAtTime(0.18, t0 + i * 0.09 + 0.02); gn.gain.exponentialRampToValueAtTime(0.0001, t0 + i * 0.09 + 0.7);
          os.connect(gn); gn.connect(a.destination); os.start(t0 + i * 0.09); os.stop(t0 + i * 0.09 + 0.75);
        });
        setTimeout(function () { try { a.close(); } catch (x) { /* ignore */ } }, 1800);
      } catch (x) { /* no sound */ }
    }
    function confetti() {
      var fc = doc.createElement('canvas'); fc.setAttribute('aria-hidden', 'true');
      fc.style.cssText = 'position:fixed;inset:0;width:100%PC%;height:100%PC%;pointer-events:none;z-index:70';
      var vw = win.innerWidth || 400, vh = win.innerHeight || 700; fc.width = vw; fc.height = vh; doc.body.appendChild(fc);
      var c = fc.getContext('2d'), R = rnd(99), cols2 = ['#f2c14e', '#ff8fa3', '#9ad0ff', '#b6f0c2', '#ffffff'], ps = [], i, t0 = Date.now();
      var r0 = wrap.getBoundingClientRect(), ox = r0.left + r0.width / 2, oy = r0.top + Math.min(r0.height, vh) / 3;
      for (i = 0; i < 90; i++) ps.push({ x: ox, y: oy, vx: (R() - 0.5) * 12, vy: -4 - R() * 9, s: 4 + R() * 5, r: R() * 6, vr: (R() - 0.5) * 0.4, c: cols2[i %PC% cols2.length] });
      (function step() {
        var t = Date.now() - t0; c.clearRect(0, 0, vw, vh);
        ps.forEach(function (p) { p.vy += 0.35; p.x += p.vx; p.y += p.vy; p.r += p.vr; c.save(); c.translate(p.x, p.y); c.rotate(p.r); c.globalAlpha = Math.max(0, 1 - t / 1800); c.fillStyle = p.c; c.fillRect(-p.s / 2, -p.s / 4, p.s, p.s / 2); c.restore(); });
        if (t < 1800 && win.requestAnimationFrame) win.requestAnimationFrame(step); else fc.remove();
      })();
    }
    function reveal() {
      if (done) return; done = true;
      cv.style.pointerEvents = 'none';
      if (o.reduced) cv.remove(); else { cv.style.opacity = '0'; setTimeout(function () { cv.remove(); }, 700); confetti(); }
      if (o.sound) chime();
      if (o.onReveal) o.onReveal();
    }
    size();
    var onResize = function () { if (!done) { cells.fill(0); cleared = 0; size(); } };
    win.addEventListener('resize', onResize);
    return { reveal: reveal, progress: function () { return cleared / cells.length; }, scratch: function (a, b) { stroke(a, b); }, destroy: function () { win.removeEventListener('resize', onResize); wrap.remove(); }, get done() { return done; } };
  };
document.getElementById('from').textContent=EN?(FROM?'A 4-cut from '+FROM:'Someone sent you a 4-cut'):(FROM?FROM+'님이 보낸 네컷이에요':'누군가 네컷을 보냈어요');
var reduced=false;try{reduced=matchMedia('(prefers-reduced-motion: reduce)').matches}catch(e){}
var sc=mount(document.getElementById('card'),{title:EN?'Scratch to open':'',src:SRC,w:%W%,h:%H%,cover:%COVER%,reduced:reduced,sound:true,onReveal:function(){
document.getElementById('hint').hidden=true;document.getElementById('all').hidden=true;document.getElementById('after').hidden=false;
var n=document.getElementById('note');if(NOTE){n.textContent=NOTE;n.hidden=false}document.getElementById('dl').href=SRC;}});
document.getElementById('all').onclick=function(){sc.reveal()};
})();
</script></body></html>
"""##
}
