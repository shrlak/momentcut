# Puts pictures side by side to look at them: python3 look.py <out.png> <height> <per row> <area/screen/device> …
import sys
from PIL import Image
out, h, per, names = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4:]
ims = [Image.open(f'{__file__.rsplit("/", 1)[0]}/../app/{n}.webp').convert('RGBA') for n in names]
ims = [i.resize((int(i.width * h / i.height), h)) for i in ims]
lines = [ims[i:i + per] for i in range(0, len(ims), per)]
page = Image.new('RGB', (max(sum(i.width for i in l) + 12 * (len(l) + 1) for l in lines), (h + 12) * len(lines) + 12), (205, 206, 210))
y = 12
for l in lines:
    x = 12
    for i in l: page.paste(i, (x, y), i); x += i.width + 12
    y += h + 12
page.save(out)
