"""The living room's rug: our own drawing (PT29-1). python3 tools/rooms/rug.py <out.png>
375 x 265 cm at 5 px a cm; living_room.py scales it down."""
import random, sys
from PIL import Image, ImageDraw
W, H = 1875, 1325; RED = (120, 52, 44); NAVY = (44, 54, 74); CREAM = (206, 190, 160); GOLD = (168, 128, 78); SAGE = (112, 122, 100)
im = Image.new('RGB', (W, H), RED); d = ImageDraw.Draw(im)
def dia(x, y, r, c, k=1.0): d.polygon([(x, y - r), (x + r * k, y), (x, y + r), (x - r * k, y)], fill=c)
def flower(x, y, r, a, b):
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)): d.ellipse((x + dx * r * .6 - r * .45, y + dy * r * .6 - r * .45, x + dx * r * .6 + r * .45, y + dy * r * .6 + r * .45), fill=a)
    d.ellipse((x - r * .35, y - r * .35, x + r * .35, y + r * .35), fill=b)
for j, y in enumerate(range(0, H + 90, 90)):
    for i, x in enumerate(range(0, W + 130, 130)):
        X = x + (65 if j % 2 else 0); dia(X, y, 40, NAVY if (i + j) % 2 else SAGE, 1.2); dia(X, y, 32, RED, 1.2); flower(X, y, 18, CREAM if (i + j) % 2 else GOLD, NAVY)
cx, cy = W // 2, H // 2
for r, c in ((400, CREAM), (386, NAVY), (330, GOLD), (318, RED), (210, CREAM), (200, NAVY), (120, GOLD), (110, RED)): dia(cx, cy, r, c, 1.35)
for t in range(-5, 6):
    for s in (-1, 1): flower(cx + t * 62, cy + s * (355 - abs(t) * 46), 16, CREAM, GOLD)
flower(cx, cy, 60, CREAM, GOLD); b = 170
for q in ((0, 0, W, b), (0, H - b, W, H), (0, 0, b, H), (W - b, 0, W, H)): d.rectangle(q, fill=NAVY)
for o, w, c in ((0, 14, CREAM), (26, 8, GOLD), (138, 12, CREAM), (156, 8, RED)): d.rectangle((o, o, W - o - 1, H - o - 1), outline=c, width=w)
for i in range(20):
    for y in (85, H - 85): flower(85 + (W - 170) * i / 19, y, 30, RED if i % 2 else CREAM, GOLD)
for i in range(1, 14):
    for x in (85, W - 85): flower(x, 85 + (H - 170) * i / 14, 30, RED if i % 2 else CREAM, GOLD)
px = im.load(); random.seed(2)
for y in range(H):
    k = random.uniform(.92, 1.05)
    for x in range(W): q = k * random.uniform(.9, 1.08); px[x, y] = tuple(min(255, int(v * q)) for v in px[x, y])
im.save(sys.argv[1])
