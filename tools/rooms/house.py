"""The outside of a suburban house (PT29-3): siding, roof, windows, trim, the garage climb and
the cellar pit. House A's place; the game draws House B as its half turn, in other colours.

    python3 tools/rooms/house.py <poly haven folder> <work folder>

Lit by the game's own sun, so nothing is baked: writes <work>/house.bin + .json for
godot/tools/pack_room.gd. Openings and solid shapes are build_suburban.gd's: move both.
"""
from kit import *
import cv2
def save(n, a): Image.fromarray((np.clip(SRGB(np.clip(a, 0, 1)), 0, 1) * 255 + .5).astype('u1')).save(f'{ART}/{n}.png')
def normals(n, h, k):
    """A tangent-space normal image out of a height field that tiles."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    v = np.stack([-dx, dy, np.ones_like(h)], 2); v /= np.linalg.norm(v, axis=2, keepdims=True); Image.fromarray(((v * .5 + .5) * 255).astype('u1')).save(f'{ART}/{n}.png')
def siding(n):
    # eight boards to 128 cm, each leaning out towards its lower edge
    N = 512; y = np.arange(N) / N * 8 % 1; rng = np.random.default_rng(3); g = cv2.GaussianBlur(rng.random((N, N)), (0, 0), 14, 1); g = (g - g.mean()) / g.std()
    lip = np.where(y > .93, .52, 1.0) * (1 - .10 * (y < .10)); a = (lip * (.93 + .07 * y))[:, None] * (1 + .012 * g); save(n, np.repeat(a[..., None], 3, 2) * .86)
    normals(n + '_n', np.repeat(np.where(y > .95, 0, y)[:, None], N, 1).astype('f4'), 2.2)
def shingle(n):
    N = 1024; rng = np.random.default_rng(5); a = np.zeros((N, N)); h = np.zeros((N, N)); R_ = 12
    for r in range(R_):
        y0, y1 = r * N // R_, (r + 1) * N // R_; x = int(rng.integers(0, 60))
        while x < N + 60:
            w = int(rng.integers(46, 104)); t = rng.uniform(.72, 1.18); k = rng.uniform(.3, 1); q = np.arange(x, x + w - 2) % N
            a[y0:y1, q] = t; h[y0:y1, q] = (np.linspace(0, 1, y1 - y0) * .6 + k * .4)[:, None]; x += w
        a[y1 - 7:y1] *= .45
    a = np.where(a == 0, .42, a) * (1 + .22 * (rng.random((N, N)) - .5)); save(n, np.stack([a * .088, a * .089, a * .096], 2)); normals(n + '_n', cv2.GaussianBlur(h.astype('f4'), (0, 0), 1), 1.6)
for n, f in (('siding', siding), ('shingle', shingle)):
    if not os.path.exists(f'{ART}/{n}.png') or os.environ.get('IMAGES'): f(n)
surface('siding', 'siding', tile=1.28); surface('shingle', 'shingle', tile=2.4); surface('concrete', 'concrete', tile=2.0)
MEAN['brick'] = np.array([.3, .15, .11]); TEXOF['brick'] = 'res://art/textures/generated/brick_soft_diff.jpg'; TILE['brick'] = 1.2
MEAN['planks'] = np.array([.2, .15, .1]); TEXOF['planks'] = 'res://art/textures/weathered_brown_planks/weathered_brown_planks_diff_1k.jpg'; TILE['planks'] = 1.6
W = (1, 1, 1); TR = (.84, .83, .80); GLASS = (.045, .060, .080); IRON = (.05, .05, .055)
V = lambda *a, **k: quad(*a, kind='V', **k)
def b_(*a, **k): k.setdefault('cut', 0); return box(*a, **k)
def face(axis, at, s, a0, a1, y0, y1, holes=(), group='siding', c=W):
    q = at + s * SKIN
    for a, b, lo, hi in pieces(a0, a1, y0, y1, [h for h in holes if h[2] < y1 and h[3] > y0]):
        lo, hi = max(lo, y0), min(hi, y1)
        if hi - lo > .5: V([(a, lo, q), (b, lo, q), (b, hi, q), (a, hi, q)] if axis == 'x' else [(q, lo, a), (q, lo, b), (q, hi, b), (q, hi, a)], (0, 0, s) if axis == 'x' else (s, 0, 0), group=group, c=c)
def on(axis, at, s, a0, y0, a1, y1, d0, d1, group='paint', c=TR, bev=.6):
    n, f = sorted((at + s * d0, at + s * d1)); return b_(*((a0, y0, n, a1, y1, f) if axis == 'x' else (n, y0, a0, f, y1, a1)), group, c, bev=bev)
def outside_window(axis, at, s, a, b, lo, hi, nx, shutters=False):
    # the glass a little lighter towards the top, as if the sky were in it
    q = at + s * .9; m = (lo + hi) / 2
    for y0, y1, c in ((lo, m, GLASS), (m, hi, tuple(v * 1.9 for v in GLASS))): V([(a, y0, q), (b, y0, q), (b, y1, q), (a, y1, q)] if axis == 'x' else [(q, y0, a), (q, y0, b), (q, y1, b), (q, y1, a)], (0, 0, s) if axis == 'x' else (s, 0, 0), group='glass', c=c)
    for k in (0, 1): e = (a + 1, a + (b - a) * .16) if k == 0 else (b - (b - a) * .16, b - 1); on(axis, at, s, e[0], lo + 2, e[1], hi - 2, .8, 1.1, c=(.42, .39, .33), bev=0)  # curtains behind it
    for i in range(1, nx): u = a + (b - a) * i / nx; on(axis, at, s, u - 1.4, lo, u + 1.4, hi, .5, 2.4, bev=0)
    on(axis, at, s, a, m - 2, b, m + 2, .5, 3, bev=0)
    for q0 in ((a - 11, lo, a, hi), (b, lo, b + 11, hi), (a - 14, hi, b + 14, hi + 13)): on(axis, at, s, q0[0], q0[1], q0[2], q0[3], 0, 3.6)
    on(axis, at, s, a - 15, lo - 7, b + 15, lo, 0, 7)
    if shutters:
        w = min(46, (b - a) * .3)
        for u in (a - 13 - w, b + 13):
            on(axis, at, s, u, lo - 4, u + w, hi + 8, .5, 3.4, 'door', W)
            n = int((hi - lo) / 9)
            for i in range(n): y = lo + 3 + i * (hi - lo - 2) / n; on(axis, at, s, u + 4, y, u + w - 4, y + 4.6, 3, 4.6, 'door', W, bev=0)
def opening(axis, at, s, a, b, lo, hi, w=13):
    for q in ((a - w, lo, a, hi), (b, lo, b + w, hi), (a - w - 3, hi, b + w + 3, hi + w + 3)): on(axis, at, s, *q, 0, 4)
    if lo > 5: on(axis, at, s, a - w - 4, lo - 8, b + w + 4, lo, 0, 8)
def lantern(x, y, z, s):
    b_(x - 4, y - 10, min(z, z + s * 2), x + 4, y + 12, max(z, z + s * 2), c=IRON); b_(x - 2, y + 10, min(z, z + s * 14), x + 2, y + 13, max(z, z + s * 14), c=IRON); m = z + s * 12
    b_(x - 7, y - 14, m - 7, x + 7, y + 8, m + 7, 'glow', (1, .80, .50)); b_(x - 8, y + 8, m - 8, x + 8, y + 11, m + 8, c=IRON); b_(x - 8, y - 16, m - 8, x + 8, y - 14, m + 8, c=IRON)
    for dx in (-7, 5.6):
        for dz in (-7, 5.6): b_(x + dx, y - 14, m + dz, x + dx + 1.4, y + 8, m + dz + 1.4, c=IRON, bev=0)

# ---------------------------------------------------------------- walls. The upstairs floor is at 360, the walls end at 720
X0, X1, XG, Z0, ZG, Z1, TOP = 1030, 2440, 1670, 665, 425, 2395, 720
south = [(2150, 2390, 185, 295), (2100, 2300, 470, 590)]; west = [(2170, 2340, 185, 295), (1130, 1280, 165, 265), (1080, 1260, 470, 600), (1620, 1770, 470, 590)]
east = [(720, 890, 185, 295), (1760, 1930, 150, 270), (960, 1160, 470, 590), (2030, 2220, 470, 600)]; north = [(1080, 1320, 185, 295), (1730, 1990, 130, 260), (1910, 2170, 470, 600), (1470, 1620, 480, 595)]
face('x', Z0, -1, XG, X1, 32, 360, [(1740, 1980, 0, 240)]); face('x', Z0, -1, X0, X1, 360, TOP, [(1230, 1470, 420, 640)])
face('x', ZG, -1, X0, XG, 32, 322, [(1110, 1590, 0, 260)]); face('z', X0, -1, ZG, Z1, 32, 322); face('z', X0, -1, ZG, Z0, 322, 330); face('z', X0, -1, Z0, Z1, 322, TOP); face('z', XG, 1, ZG, Z0, 32, 330)
face('z', X1, 1, Z0, Z1, 32, TOP); face('x', Z1, 1, X0, X1, 32, TOP, [(2160, 2400, 0, 240)])
# a brick foot all round
for ax, at, s, a, b, h in (('x', Z0, -1, XG, X1, [(1740, 1980, 0, 240)]), ('x', ZG, -1, X0, XG, [(1110, 1590, 0, 240)]), ('z', X0, -1, ZG, Z1, []), ('z', XG, 1, ZG, Z0, []), ('z', X1, 1, Z0, Z1, []), ('x', Z1, 1, X0, X1, [(2160, 2400, 0, 240)])):
    for p, q, lo, hi in pieces(a, b, 0, 32, h):
        if lo < 1: on(ax, at, s, p, -2, q, 32, 0, 2.2, 'brick', W, bev=0); on(ax, at, s, p, 30, q, 34, 0, 3.6, bev=.4)
for i, w in enumerate(south): outside_window('x', Z0, -1, *w, 3, True)
for w in north: outside_window('x', Z1, 1, *w, 3 if w[1] - w[0] > 180 else 2)
for w in west: outside_window('z', X0, -1, *w, 2)
for w in east: outside_window('z', X1, 1, *w, 2)
opening('x', Z0, -1, 1740, 1980, 0, 240); opening('x', ZG, -1, 1110, 1590, 0, 260, 15); opening('x', Z1, 1, 2160, 2400, 0, 240); opening('x', Z0, -1, 1230, 1470, 420, 640)
# corner boards and the board between the storeys
for x, z, y0, y1 in ((X0, ZG, 34, 322), (XG, ZG, 34, 322), (X1, Z0, 34, TOP), (X0, Z1, 34, TOP), (X1, Z1, 34, TOP), (X0, Z0, 366, TOP)):
    sx = -1 if x == X0 else 1; sz = 1 if z == Z1 else -1; on('x', z, sz, min(x, x - sx * 15), y0, max(x, x - sx * 15), y1, 0, 3); on('z', x, sx, min(z + sz * 3, z - sz * 15), y0, max(z + sz * 3, z - sz * 15), y1, 0, 3)
for ax, at, s, a, b in (('x', Z0, -1, XG, X1), ('x', Z1, 1, X0, X1), ('z', X0, -1, Z0, Z1), ('z', X1, 1, Z0, Z1)): on(ax, at, s, a, 346, b, 362, 0, 3)
for ax, at, s, a, b in (('x', Z0, -1, X0, X1), ('x', Z1, 1, X0, X1), ('z', X0, -1, Z0, Z1), ('z', X1, 1, Z0, Z1)): on(ax, at, s, a, 698, b, TOP, 0, 4)
# the garage's flat roof: the way up, so it looks like somewhere to stand
flat_ = lambda x0, z0, x1, z1, y, g, c=W, up=1: V([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], (0, up, 0), group=g, c=c)
flat_(X0 - 2, 420, 1674, Z0, 360 + SKIN, 'shingle', (1, 1, 1))
b_(X0 - 5, 324, 417, 1677, 359, 424, c=TR); b_(X0 - 5, 324, 424, X0, 359, Z0, c=TR); b_(XG, 324, 424, 1677, 359, Z0, c=TR)
for q in ((X0 - 7, 357, 415, 1679, 362, 420), (X0 - 7, 357, 420, X0 - 2, 362, Z0), (1674, 357, 420, 1679, 362, Z0)): b_(*q, c=(.22, .23, .24), bev=0)
for x in (1080, 1620): lantern(x, 200, ZG, -1)
for x in (1712, 2008): lantern(x, 190, Z0, -1)
prop('sketchfab/welcome_mat', 1860, 632, 180, y=.6, size=(150, 2.4, 62), tris=60)
# a little gabled hood over the front door
for s in (-1, 1): V([(1860, 344, 570), (1860, 344, 665), (1860 + s * 152, 276, 665), (1860 + s * 152, 276, 570)], (s * .4, .9, 0), group='shingle', rot=True); V([(1860, 336, 570), (1860, 336, 665), (1860 + s * 152, 268, 665), (1860 + s * 152, 268, 570)], (-s * .4, -.9, 0), c=TR); V([(1860, 344, 570), (1860 + s * 152, 276, 570), (1860 + s * 152, 264, 570), (1860, 332, 570)], (0, 0, -1), c=TR)
V([(1718, 268, 574), (2002, 268, 574), (1860, 334, 574), (1860, 334, 574.01)], (0, 0, -1), group='siding'); b_(1716, 262, 572, 2004, 270, 580, c=TR)
for x in (1722, 1990): b_(x, 262, 572, x + 8, 270, 665, c=TR); cyl((x + 4, 264, 582), (x + 4, 196, 662), 3.2, c=TR, seg=6); b_(x, 190, 657, x + 8, 268, 665, c=TR)
# the main roof, ridge along x, and a front gable over the right-hand rooms
E, G, EV, RZ = 45, 42, 716, 1530; P_ = 380 / (RZ - Z0 + E); RY = EV + 380
for s, ze in ((-1, Z0 - E), (1, Z1 + E)):
    V([(X0 - G, EV, ze), (X1 + G, EV, ze), (X1 + G, RY, RZ), (X0 - G, RY, RZ)], (0, .9, s * .4), group='shingle')
    V([(X0 - G, EV - 16, ze), (X1 + G, EV - 16, ze), (X1 + G, RY - 16, RZ), (X0 - G, RY - 16, RZ)], (0, -.9, -s * .4), c=TR)
    V([(X0 - G, EV - 18, ze), (X1 + G, EV - 18, ze), (X1 + G, EV + 2, ze), (X0 - G, EV + 2, ze)], (0, 0, s), c=TR); z = ze + s * 5; b_(X0 - G, EV - 12, min(ze, z), X1 + G, EV + 1, max(ze, z), c=TR)
    for x, sx in ((X0 - G, -1), (X1 + G, 1)): V([(x, EV - 18, ze), (x, EV + 2, ze), (x, RY + 2, RZ), (x, RY - 18, RZ)], (sx, 0, 0), c=TR)
for x, s in ((X0, -1), (X1, 1)):
    q = x + s * SKIN; V([(q, TOP - 2, Z0), (q, TOP - 2, Z1), (q, RY - 20, RZ + 5), (q, RY - 20, RZ - 5)], (s, 0, 0), group='siding')
    on('z', x, s, RZ - 40, 860, RZ + 40, 960, 0, 4); [on('z', x, s, RZ - 34, 868 + i * 11, RZ + 34, 875 + i * 11, 3, 6, c=(.60, .60, .58), bev=0) for i in range(8)]
b_(X0 - G, RY - 4, RZ - 9, X1 + G, RY + 4, RZ + 9, 'shingle', (.8, .8, .8), bev=0)
CX, CH = 2130, 345; CR = EV + CH * P_; back = Z0 - E + CH  # where its ridge meets the main slope
for s in (-1, 1):
    zf = Z0 - E - 14; V([(CX + s * CH, EV + 1, zf), (CX, CR + 1, zf), (CX, CR + 1, back + 20), (CX + s * CH, EV + 1, Z0 - E + 4)], (s * .4, .9, 0), group='shingle', rot=True)
    V([(CX + s * CH, EV - 15, zf), (CX, CR - 15, zf), (CX, CR - 15, Z0), (CX + s * CH, EV - 15, Z0)], (-s * .4, -.9, 0), c=TR); V([(CX + s * CH, EV + 3, zf), (CX, CR + 3, zf), (CX, CR - 19, zf), (CX + s * CH, EV - 19, zf)], (0, 0, -1), c=TR)
V([(CX - CH + 34, TOP - 4, Z0 - 1), (CX + CH - 34, TOP - 4, Z0 - 1), (CX + 3, CR - 16, Z0 - 1), (CX - 3, CR - 16, Z0 - 1)], (0, 0, -1), group='siding'); on('x', Z0 - 1, -1, CX - 26, 752, CX + 26, 806, 0, 4); [on('x', Z0 - 1, -1, CX - 21, 758 + i * 9, CX + 21, 764 + i * 9, 3, 6, c=(.60, .60, .58), bev=0) for i in range(5)]
b_(2262, 880, 1700, 2352, 1170, 1770, 'brick', W, bev=0); b_(2254, 1170, 1692, 2360, 1182, 1778, 'concrete', W, bev=.5); [cyl((x, 1182, 1735), (x, 1206, 1735), 13, c=(.35, .16, .10), seg=10, r2=11) for x in (2285, 2329)]
# downpipes
for x, z in ((X0 + 24, Z1 + 6), (X1 - 24, Z1 + 6), (X1 - 24, Z0 - 6)): b_(x - 4, 4, z - 4, x + 4, 700, z + 4, c=TR)

# ---------------------------------------------------------------- the climb: an air conditioner, then a garden shed
x, z = 892, 320; b_(x + 3, 0, z + 3, x + 117, 8, z + 117, 'concrete', W, bev=0); b_(x, 8, z, x + 120, 119, z + 120, c=(.50, .51, .50), bev=2)
for pl, at in (('x-', x), ('x+', x + 120), ('z-', z), ('z+', z + 120)):
    ax = 'z' if pl[0] == 'x' else 'x'; s = 1 if pl[1] == '+' else -1; o = (z if ax == 'z' else x)
    on(ax, at, s, o + 10, 20, o + 110, 104, .2, .8, c=(.05, .05, .055), bev=0); [on(ax, at, s, o + 10, 21 + i * 8.5, o + 110, 25 + i * 8.5, .5, 2.4, c=(.42, .43, .42), bev=0) for i in range(10)]
cyl((x + 60, 118.5, z + 60), (x + 60, 119.6, z + 60), 48, c=(.05, .05, .055), seg=24); [cyl((x + 60 + math.cos(t) * 8, 120, z + 60 + math.sin(t) * 8), (x + 60 + math.cos(t) * 48, 120, z + 60 + math.sin(t) * 48), 1, c=(.42, .43, .42), seg=4) for t in np.arange(16) * math.pi / 8]; cyl((x + 60, 119, z + 60), (x + 60, 121, z + 60), 10, c=(.42, .43, .42), seg=12)
x0, z0, x1, z1 = 867, 450, 1017, 690
for ax, at, s, a, b in (('x', z0, -1, x0, x1), ('x', z1, 1, x0, x1), ('z', x0, -1, z0, z1), ('z', x1, 1, z0, z1)):
    on(ax, at, s, a, 0, b, 228, -3, 0, 'planks', (1, 1, 1), bev=0); on(ax, at, s, a, 0, a + 9, 228, 0, 2.4, c=(.32, .24, .16)); on(ax, at, s, b - 9, 0, b, 228, 0, 2.4, c=(.32, .24, .16)); on(ax, at, s, a, 216, b, 228, 0, 2.6, c=(.32, .24, .16))
b_(x0 - 4, 228, z0 - 4, x1 + 4, 239, z1 + 4, c=(.24, .18, .12)); flat_(x0 - 5, z0 - 5, x1 + 5, z1 + 5, 240 + SKIN, 'shingle')
for a in (508, 570): on('z', x0, -1, a, 6, a + 60, 206, 0, 3, 'planks', (.82, .80, .78), bev=0); on('z', x0, -1, a + 2, 40, a + 58, 50, 3, 5, c=(.32, .24, .16)); on('z', x0, -1, a + 2, 160, a + 58, 170, 3, 5, c=(.32, .24, .16))
on('z', x0, -1, 562, 100, 567, 118, 3, 7, c=IRON)

# ---------------------------------------------------------------- the cellar pit
CB = (.92, .92, .90)
face('x', 2395, 1, 1304, 2120, -360, 0, [(1880, 2120, -361, -120)], 'concrete', CB); face('x', 2635, -1, 1304, 2120, -360, 0, (), 'concrete', CB); face('z', 2120, -1, 2395, 2635, -360, 0, (), 'concrete', CB)
flat_(1880, 2395, 2120, 2635, -360 + SKIN, 'concrete', (.8, .8, .78)); flat_(1880, 2365, 2120, 2395, -360 + SKIN * .5, 'concrete', (.8, .8, .78))
for i in range(12):
    x = 1880 - 48 * (i + 1); y = -360 + 30 * (i + 1); flat_(x, 2395, x + 48 + SKIN, 2635, y + SKIN, 'concrete', (.84, .84, .82)); V([(x + 48 + SKIN, y - 30, 2395), (x + 48 + SKIN, y - 30, 2635), (x + 48 + SKIN, y + SKIN, 2635), (x + 48 + SKIN, y + SKIN, 2395)], (1, 0, 0), group='concrete', c=(.62, .62, .60))
for q in ((1290, 2623, 1740, 2647), (1290, 2395, 1304, 2647)): flat_(*q, 1.4, 'concrete', (1, 1, 1))
for i in range(12): z = 2395 + i * 20; b_(1736, -4, z + .6, 2124, 1.6, z + 19.4, 'planks', (.95, .92, .88), bev=.4, rot=False)  # the wooden hatch over its far end
b_(1734, -40, 2395, 1742, 0, 2635, c=(.30, .22, .15)); flat_(1740, 2395, 2120, 2635, -40 - SKIN, 'planks', (.6, .6, .6), up=-1)
cyl((1310, 84, 2404), (1880, -270, 2404), 2.4, c=IRON, seg=8); [cyl((x_, 0 if x_ < 1400 else -(x_ - 1304) * .625 + 0, 2399), (x_, 84 - (x_ - 1310) * .621, 2404), 1.6, c=IRON, seg=6) for x_ in (1316, 1500, 1690, 1870)]

# ---------------------------------------------------------------- out
o = join(OBJ['V'], 'house'); z = corners(o); G_ = []; blob = b''
for g in dict.fromkeys(z['grp']):
    m = z['grp'] == g; uv = z['uv'][m].copy(); uv[:, 1] = 1 - uv[:, 1]; a = np.concatenate([z['pos'][m], z['nor'][m], uv, SRGB(np.clip(z['col'][m], 0, 1))], 1).astype('f4')
    a = a.reshape(-1, 3, 11)[:, ::-1].reshape(-1, 11); u, inv = np.unique(np.round(a, 4), axis=0, return_inverse=True); r = {'kind': 'X', 'name': g, 'tex': TEXOF.get(g, ''), 'verts': len(u), 'tris': len(a) // 3}
    for k, v in (('pos', u[:, :3]), ('nor', u[:, 3:6]), ('uv', u[:, 6:8]), ('col', np.concatenate([u[:, 8:11], np.ones((len(u), 1))], 1)), ('idx', inv.reshape(-1))):
        v = np.ascontiguousarray(v.astype('<i4' if k == 'idx' else '<f4')); r[k] = [len(blob), v.nbytes]; blob += v.tobytes()
    G_.append(r); print(g, r['tris'])
open(f'{WORK}/house.bin', 'wb').write(blob); json.dump({'lmax': 1, 'vmax': 1, 'groups': G_}, open(f'{WORK}/house.json', 'w')); print('all', sum(r['tris'] for r in G_))
