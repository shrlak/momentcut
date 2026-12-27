"""Moment Cut app mark: a hand-inked four-cut photo strip, tilted, with three little faces and a claret heart
(ink #1f1c2b on cream #f4ebdc, claret #8a2433, champagne hairline #b99560). Original artwork.

Usage:  python3 draw_icon.py <mobile/resources dir> [<web icons dir>]      (needs: pip install cairosvg pillow)
  mobile: icon.png (1024, no alpha), icon-foreground.png / icon-background.png (Android adaptive),
          splash.png (cream) and splash-dark.png (ink), 2732 x 2732, and icon.svg (the master)
  web:    icon-192/512, maskable-192/512, apple-touch-icon (180), favicon-32, favicon-48, favicon.svg
  python3 draw_icon.py --svg small|full   prints the bare <g> (viewBox 0 0 1024 1024) used by index.html's #mcMark symbols.
Two optical sizes: 'full' (faces, label) for 64 px and up, 'small' (bold windows + heart) for 16-48 px.
"""
import math, random

CREAM = '#f4ebdc'
IVORY = '#fbf6ec'
INK = '#1f1c2b'
CLARET = '#8a2433'
BLUSH = '#d9868b'
CHAMP = '#b99560'


def _cr(points, closed=True):
    """Catmull-Rom through points -> cubic bezier path."""
    n = len(points); d = []
    rng = range(n) if closed else range(n - 1)
    d.append('M%.1f %.1f' % points[0])
    for i in rng:
        p0 = points[(i - 1) % n] if closed or i > 0 else points[i]
        p1 = points[i]; p2 = points[(i + 1) % n]
        p3 = points[(i + 2) % n] if closed or i + 2 < n else p2
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d.append('C%.1f %.1f %.1f %.1f %.1f %.1f' % (c1 + c2 + p2))
    if closed: d.append('Z')
    return ' '.join(d)


def wobbly_rrect(x, y, w, h, r, amp, rnd, per_side=3):
    """Rounded rectangle drawn as if by hand: corner arcs + a few points per side, each nudged a little."""
    pts = []
    def j(p): return (p[0] + rnd.uniform(-amp, amp), p[1] + rnd.uniform(-amp, amp))
    corners = [(x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)]
    sides = [((x + r, y), (x + w - r, y)), ((x + w, y + r), (x + w, y + h - r)), ((x + w - r, y + h), (x + r, y + h)), ((x, y + h - r), (x, y + r))]
    for k in range(4):
        a, b = sides[k]
        for t in [i / (per_side + 1) for i in range(1, per_side + 1)]:
            pts.append(j((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)))
        cx, cy, a0 = corners[k]
        for s in (0, 45, 90):
            ang = math.radians(a0 + s)
            pts.append(j((cx + r * math.cos(ang), cy + r * math.sin(ang))))
    return _cr(pts)


def heart(cx, cy, s):
    return ('M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f Z' %
            (cx, cy + s * 0.95,
             cx - s * 1.35, cy + s * 0.05, cx - s * 0.95, cy - s * 1.05, cx, cy - s * 0.42,
             cx + s * 0.95, cy - s * 1.05, cx + s * 1.35, cy + s * 0.05, cx, cy + s * 0.95))


def strip_svg(detail='full', seed=11, tilt=-9.0):
    """detail: 'full' (faces, heart), 'small' (bold windows + heart only, for 16-48px)."""
    rnd = random.Random(seed)
    W, H = (420, 830) if detail == 'full' else (470, 840)
    x0, y0 = 512 - W / 2, 512 - H / 2
    g = []
    amp = 3.2 if detail == 'full' else 0
    # soft paper shadow (offset ink at low alpha), then the strip
    g.append('<path d="%s" fill="%s" opacity=".14" transform="translate(14 18)"/>' % (wobbly_rrect(x0, y0, W, H, 30, amp, random.Random(seed)), INK))
    g.append('<path d="%s" fill="%s"/>' % (wobbly_rrect(x0, y0, W, H, 30, amp, rnd), INK))
    m = 38 if detail == 'full' else 46
    gap = 26 if detail == 'full' else 36
    label = 116 if detail == 'full' else 120
    wh = (H - m - label - gap * 3) / 4
    ww = W - 2 * m
    wins = []
    for i in range(4):
        wx, wy = x0 + m, y0 + m + i * (wh + gap)
        wins.append((wx, wy))
        g.append('<path d="%s" fill="%s"/>' % (wobbly_rrect(wx, wy, ww, wh, 16, amp * 0.8, rnd, 2), IVORY))
    sw = 12
    st = 'fill="none" stroke="%s" stroke-width="%d" stroke-linecap="round" stroke-linejoin="round"' % (INK, sw)
    cxs = [wx + ww / 2 for wx, wy in wins]; cys = [wy + wh / 2 for wx, wy in wins]
    if detail == 'full':
        # 1 · a plain little smile
        cx, cy = cxs[0], cys[0]
        g.append('<circle cx="%.1f" cy="%.1f" r="9" fill="%s"/><circle cx="%.1f" cy="%.1f" r="9" fill="%s"/>' % (cx - 36, cy - 14, INK, cx + 34, cy - 16, INK))
        g.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" %s/>' % (cx - 40, cy + 14, cx, cy + 46, cx + 40, cy + 12, st))
        # 2 · the claret heart
        g.append('<path d="%s" fill="%s" transform="rotate(6 %.1f %.1f)"/>' % (heart(cxs[1], cys[1] + 2, 44), CLARET, cxs[1], cys[1]))
        # 3 · happy closed eyes + open smile + blush
        cx, cy = cxs[2], cys[2]
        g.append('<path d="M%.1f %.1f q14 -18 28 0 M%.1f %.1f q14 -18 28 0" %s/>' % (cx - 58, cy - 8, cx + 28, cy - 10, st))
        g.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f Z" fill="%s" stroke="%s" stroke-width="8" stroke-linejoin="round"/>' % (cx - 30, cy + 8, cx, cy + 58, cx + 30, cy + 8, INK, INK))
        g.append('<circle cx="%.1f" cy="%.1f" r="12" fill="%s" opacity=".9"/><circle cx="%.1f" cy="%.1f" r="12" fill="%s" opacity=".9"/>' % (cx - 76, cy + 16, BLUSH, cx + 76, cy + 14, BLUSH))
        # 4 · a wink
        cx, cy = cxs[3], cys[3]
        g.append('<circle cx="%.1f" cy="%.1f" r="9" fill="%s"/>' % (cx - 34, cy - 14, INK))
        g.append('<path d="M%.1f %.1f q14 6 28 -2" %s/>' % (cx + 22, cy - 12, st))
        g.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" %s/>' % (cx - 30, cy + 18, cx + 6, cy + 40, cx + 34, cy + 12, st))
        # label: a hand-set claret dot and two champagne hairlines
        ly = y0 + H - label / 2 - 4
        g.append('<circle cx="%.1f" cy="%.1f" r="17" fill="%s"/>' % (512, ly, CLARET))
        g.append('<path d="M%.1f %.1f h70 M%.1f %.1f h70" stroke="%s" stroke-width="5" stroke-linecap="round"/>' % (512 - 112, ly, 512 + 42, ly, CHAMP))
    else:
        g.append('<path d="%s" fill="%s"/>' % (heart(cxs[1], cys[1] + 6, 62), CLARET))
        ly = y0 + H - label / 2 - 4
        g.append('<circle cx="%.1f" cy="%.1f" r="26" fill="%s"/>' % (512, ly, CLARET))
    return '<g transform="rotate(%.1f 512 512)">%s</g>' % (tilt, ''.join(g))


def icon_svg(detail='full', scale=0.86, bg=CREAM, rule=True, radius=0, transparent=False):
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">']
    if not transparent:
        parts.append('<rect width="1024" height="1024" rx="%d" fill="%s"/>' % (radius, bg))
        if rule:
            parts.append('<rect x="62" y="62" width="900" height="900" rx="64" fill="none" stroke="%s" stroke-width="5"/>' % CHAMP)
    parts.append('<g transform="translate(512 512) scale(%.3f) translate(-512 -512)">%s</g>' % (scale, strip_svg(detail)))
    parts.append('</svg>')
    return ''.join(parts)


def _png(svg, n):
    import io, cairosvg
    from PIL import Image
    return Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(), output_width=n, output_height=n))).convert('RGBA')


def _hex(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def main(out, web=None):
    from PIL import Image
    full = icon_svg('full', 0.86)
    with open(f'{out}/icon.svg', 'w') as fh:
        fh.write(full + '\n')
    _png(full, 1024).convert('RGB').save(f'{out}/icon.png')                       # App Store / Play: square, no alpha
    Image.new('RGB', (1024, 1024), _hex(CREAM)).save(f'{out}/icon-background.png')
    _png(icon_svg('full', 0.56, transparent=True), 1024).save(f'{out}/icon-foreground.png')   # inside the adaptive safe zone
    tile = _png(icon_svg('full', 0.86, radius=230), 620)
    for name, bg in (('splash', CREAM), ('splash-dark', INK)):
        sp = Image.new('RGB', (2732, 2732), _hex(bg))
        sp.paste(tile, ((2732 - 620) // 2, (2732 - 620) // 2), tile)
        sp.save(f'{out}/{name}.png')
    if web:
        _png(full, 192).save(f'{web}/icon-192.png')
        _png(full, 512).save(f'{web}/icon-512.png')
        mask = icon_svg('full', 0.68, rule=False)                                   # mark inside the 80 % safe circle
        _png(mask, 192).save(f'{web}/maskable-192.png')
        _png(mask, 512).save(f'{web}/maskable-512.png')
        _png(icon_svg('full', 0.84, rule=False), 180).convert('RGB').save(f'{web}/apple-touch-icon.png')
        small = icon_svg('small', 1.06, rule=False, radius=230)
        _png(small, 32).save(f'{web}/favicon-32.png')
        _png(icon_svg('small', 1.04, rule=False, radius=230), 48).save(f'{web}/favicon-48.png')
        with open(f'{web}/favicon.svg', 'w') as fh:
            fh.write(small + '\n')


if __name__ == '__main__':
    import sys
    if len(sys.argv) > 2 and sys.argv[1] == '--svg':
        print(strip_svg(sys.argv[2]))
    else:
        main(sys.argv[1] if len(sys.argv) > 1 else '.', sys.argv[2] if len(sys.argv) > 2 else None)
