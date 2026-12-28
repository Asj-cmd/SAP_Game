"""The suburban map's other rooms (PT29-2), in the living room's style.

    python3 tools/rooms/rooms.py <poly haven folder> <work folder> <room>

<room>: kitchen laundry garage study playroom bedroom kids basement. Then finish.py and
godot/tools/pack_room.gd with the same name. Every solid piece here has its box in
build_suburban.gd's `_draw_cover`: move both.
"""
from kit import *
ROOM = sys.argv[3]
def checker(n): image(n, R('floor_tiles_06'), (1024, 1024), (1.5, 1.5, 1.5), .25)
def concrete(n): image(n, R('painted_plaster_wall'), (512, 512), (.62, .62, .61), .2)
def block(n): image(n, R('concrete_block_wall'), (1024, 1024), (4.2, 4.2, 4.1), .25)
surface('tile', 'tile', checker, 1.6); surface('concrete', 'concrete', concrete, 3.0); surface('block', 'block', block, 1.6)
STONE = (.72, .71, .68); WHITE = (.86, .85, .82); CREAM = (.76, .72, .62)
HONEY = (.70, .57, .36); SAGE = (.50, .565, .57); STEEL = (.45, .46, .47)
BOOKS = [(.40, .13, .10), (.10, .16, .22), (.66, .52, .28), (.16, .26, .18), (.70, .64, .52), (.24, .12, .16)]
TOYS = [(.62, .16, .12), (.10, .26, .46), (.74, .52, .12), (.20, .38, .22), (.72, .36, .16)]

def drape(axis, at, s, a, b, y0, y1, c=(.72, .66, .54), w=30):
    """A pair of curtains beside a window (a..b) on a wall, and their rod."""
    def one(p, q):
        n = 12; bm = bmesh.new(); rows = []
        for i in range(n + 1):
            u = p + (q - p) * i / n; d = 11 + 2.3 * math.sin(i * 1.7) + .6 * math.sin(i * .6)
            rows.append([bm.verts.new(P(*((u, y, at + s * d * k) if axis == 'x' else (at + s * d * k, y, u)))) for y, k in ((y1, .8), ((y0 + y1) / 2, 1), (y0, 1.15))])
        for r0, r1 in zip(rows, rows[1:]):
            for j in range(2): bm.faces.new((r0[j], r1[j], r1[j + 1], r0[j + 1]))
        n_ = Vector((0, -s, 0)) if axis == 'x' else Vector((s, 0, 0)); bm.normal_update()
        if sum(f.normal.dot(n_) for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        for f in bm.faces: f.smooth = True
        finish(mesh('curtain', bm), 'paint', c, 'V')
    one(a - w, a - 2); one(b + 2, b + w)
    p, q = a - w - 6, b + w + 6; k = at + s * 11
    cyl(*(((p, y1 + 2, k), (q, y1 + 2, k)) if axis == 'x' else ((k, y1 + 2, p), (k, y1 + 2, q))), 1.4, c=BRASS, seg=8, cuts=2)
def books(x0, z0, x1, z1, y, along, high=24, seed=1, fill=.9):
    random.seed(seed); u, end = (x0, x1) if along == 'x' else (z0, z1); end = u + (end - u) * fill
    while u < end - 3:
        w = random.uniform(2.6, 5.5); h = high * random.uniform(.72, 1); c = random.choice(BOOKS)
        box(*((u, y, z0, u + w, y + h, z1) if along == 'x' else (x0, y, u, x1, y + h, u + w)), c=c, bev=0, drop='y-', cut=0); u += w + .2
def cubby(plane, x0, z0, x1, z1, high, cols, rows, seed, c=WHITE):
    """An open shelf unit with books, bins and toys in it. plane: which way it is open."""
    ax = 'z' if plane[0] == 'x' else 'x'; t = 3; a0, a1 = (z0, z1) if ax == 'z' else (x0, x1); random.seed(seed)
    def slab(p, q, lo, hi, back=False):
        if ax == 'z': box(x0, lo, p, x1, hi, q, c=c, bev=.4)
        else: box(p, lo, z0, q, hi, z1, c=c, bev=.4)
    for i in range(cols + 1): u = a0 + (a1 - a0 - t) * i / cols; slab(u, u + t, 0, high)
    for j in range(rows + 1): y = (high - t) * j / rows; slab(a0 + .2, a1 - .2, y, y + t)
    b = {'x+': (x0, 1, z0 + 1, x0 + 1.5, high - 1, z1 - 1), 'x-': (x1 - 1.5, 1, z0 + 1, x1, high - 1, z1 - 1), 'z+': (x0 + 1, 1, z0, x1 - 1, high - 1, z0 + 1.5), 'z-': (x0 + 1, 1, z1 - 1.5, x1 - 1, high - 1, z1)}[plane]; box(*b, c=tuple(v * .8 for v in c), bev=0)
    for i in range(cols):
        for j in range(rows):
            u0 = a0 + (a1 - a0 - t) * i / cols + t + 1; u1 = a0 + (a1 - a0 - t) * (i + 1) / cols - 1; y = (high - t) * j / rows + t; h = (high - t) / rows - t - 3
            q = ((x0 + 6, x1 - 6) if ax == 'z' else (z0 + 6, z1 - 6)); k = .6 if getattr(cubby, 'books', False) else random.random(); B = lambda *v: v if ax == 'x' else (v[2], v[1], v[0], v[5], v[4], v[3])
            if k < .45: box(*B(u0 + 2, y, q[0], u1 - 2, y + h * .8, q[1]), c=random.choice(TOYS), bev=1.2, drop='y-')
            elif k < .85: books(*((u0, q[0], u1, q[1]) if ax == 'x' else (q[0], u0, q[1], u1)), y, ax, min(h, 30), seed * 31 + i * 7 + j, .92 if getattr(cubby, 'books', False) else .8)
            else: r = min(h, u1 - u0) * .38; ball(*((((u0 + u1) / 2, y + r, (q[0] + q[1]) / 2) if ax == 'x' else ((q[0] + q[1]) / 2, y + r, (u0 + u1) / 2))), r, random.choice(TOYS))
def ball(x, y, z, r, c, group='paint', seg=12):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2 + 1, radius=r / 100); bmesh.ops.translate(bm, vec=P(x, y, z), verts=bm.verts)
    for f in bm.faces: f.smooth = True
    finish(mesh('ball', bm), group, c, 'V')
def bed(x0, z0, x1, z1, head, top, c, sheet=(.84, .82, .76), wood='dark_wood'):
    """A made bed along x. head: 'x+' or 'x-', the end with the headboard; top: how high the cover is."""
    h0, h1 = (x1 - 6, x1) if head == 'x+' else (x0, x0 + 6); b0, b1 = (x0, x1 - 6) if head == 'x+' else (x0 + 6, x1)
    box(h0, 0, z0, h1, 136, z1, wood, bev=2, seg=2); box(h0 - 1 if head == 'x+' else h0, 134, z0 - 2, h1 if head == 'x+' else h1 + 1, 141, z1 + 2, wood, bev=1.5)
    box(b0, 8, z0, b1, 32, z1, wood, bev=1.5); box(b0 + 3, 30, z0 + 3, b1, top - 6, z1 - 3, 'cloth', sheet, bev=4, seg=2)
    p, q = (b0 - 1, b1 - 58) if head == 'x+' else (b0 + 58, b1 + 1); box(p, 24, z0 - 2, q, top, z1 + 2, 'cloth', c, bev=5, seg=2)
    e = (q - 2, q + 16) if head == 'x+' else (p - 16, p + 2); box(e[0], 34, z0 - 2.5, e[1], top + 1, z1 + 2.5, 'cloth', sheet, bev=4, seg=2)
    n = 2 if z1 - z0 > 130 else 1; w = (z1 - z0 - 10) / n; m = (b1 - 24) if head == 'x+' else (b0 + 24)
    for i in range(n): cushion(m - 20, top - 8, z0 + 5 + i * w + 2, m + 20, top + 10, z0 + 5 + (i + 1) * w - 2, 'cloth', sheet, .5)
    for x in (x0 + 5, x1 - 5):
        for z in (z0 + 5, z1 - 5): box(x - 4, 0, z - 4, x + 4, 9, z + 4, wood, bev=.5)
def striped_rug(x0, z0, x1, z1, colours, edge=(.78, .74, .64)):
    """A woven rug in stripes along z, with a plain border."""
    flat(x0, z0, x1, z1, 1.05, True, 'cloth', edge); n = len(colours); w = (x1 - x0 - 16) / n
    for i, c in enumerate(colours): flat(x0 + 8 + i * w, z0 + 8, x0 + 8 + (i + 1) * w, z1 - 8, 1.25, True, 'cloth', c)
def beanbag(x, z, r, h, c):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=12, radius=1)
    for v in bm.verts:
        k = max(0, v.co.z); g = 1 - .45 * k ** 1.4; v.co = Vector((v.co.x * r * g / 100, v.co.y * r * g / 100, max(0, (v.co.z + .55) / 1.55) * h / 100))
    bmesh.ops.translate(bm, vec=P(x, 0, z), verts=bm.verts)
    for f in bm.faces: f.smooth = True
    finish(mesh('beanbag', bm), 'cloth', c, 'V')
def library(plane, x0, z0, x1, z1, high, cols, rows, seed, c):
    """A dark bookcase filled with books."""
    cubby.books = True; cubby(plane, x0, z0, x1, z1, high, cols, rows, seed, c); cubby.books = False
def teddy(x, y, z, k=1.0, dx=.6, c=(.40, .24, .11)):
    """Sitting, looking along (dx, -) in x; no face, like everyone here."""
    for u, v, w, q in ((0, 13, 0, 13), (0, 32, 0, 10.5), (0, 41, -7.5, 4), (0, 41, 7.5, 4), (12, 5, -7, 6), (12, 5, 7, 6), (5, 18, -12, 5), (5, 18, 12, 5)): ball(x + u * k * dx, y + v * k, z + w * k, q * k, c, 'cloth', 10)
    ball(x + 8.5 * k * dx, y + 30 * k, z, 4.4 * k, (.62, .48, .32), 'cloth', 8)
def safe(x, z, turn):
    box(x - 33, 15, z - 34, x + 33, 97, z + 34, c=(.040, .043, .047), bev=1)  # the model has no sides of its own
    prop('sketchfab/antique_iron_safe', x, z, turn, size=(76, 107, 80), tris=1500, albedo='sketchfab/antique_iron_safe_M_SafeFrontPanel_albedo_graded.png')
def bowl(x, y, z):
    vase(x, y, z, ((0, 5), (2, 7), (6, 13), (9, 16)), (.66, .64, .58))
    for a, b, c in ((-6, -3, (.60, .26, .06)), (5, -4, (.55, .10, .06)), (0, 6, (.62, .44, .08)), (1, -1, (.30, .40, .10))): ball(x + a, y + 9, z + b, 5, c, seg=10)

# ================================================================ rooms
def kitchen():
    room(1670, 1545, 2410, 2365, (.70, .69, .62), ('tile', (1, 1, 1), False), crown=8,
         doors=[('z-', 1730, 2130, 240, False, 45), ('x-', 1780, 2020, 240, True, 20), ('z+', 2160, 2400, 240, True, 70)],
         windows=[('x+', 1760, 1930, 150, 270, 2), ('z+', 1730, 1990, 130, 260, 3)], sun=1, fill=1.05)
    # counter, x 2330..2410, z 1645..2005, 120 high; sink under the window, hob beside the fridge
    X = 2336; box(X + 8, 0, 1646, 2410, 10, 2004, c=(.10, .10, .10), bev=0); box(X, 10, 1645, 2410, 112, 2004, c=WHITE, bev=.4, drop='x+')
    n = 5; w = 359 / n
    for i in range(n):
        a = 1645 + i * w
        if i == 1: box(X - 2, 16, a + 3, X, 106, a + w - 3, c=(.05, .05, .055), bev=1); box(X - 2.6, 26, a + 9, X - 2, 78, a + w - 9, c=(.012, .012, .014), bev=0); cyl((X - 7, 92, a + 9), (X - 7, 92, a + w - 9), 1.3, c=STEEL, seg=8)
        elif i in (0, 4):
            for y0, y1 in ((12, 44), (46, 78), (80, 110)): shaker('x-', X, a, a + w, y0, y1, WHITE, 'm')
        else: shaker('x-', X, a, a + w, 12, 110, WHITE, 'b' if i == 2 else 'a')
    S0, S1 = 1802, 1888; F, B = 2348, 2392  # the sink's hole
    for q in ((2330, 1645, 2410, S0), (2330, S1, 2410, 2007), (2330, S0, F, S1), (B, S0, 2410, S1)): box(q[0], 112, q[1], q[2], 120, q[3], c=STONE, bev=.5)
    for q in ((F, S0, F + 1.5, S1), (B - 1.5, S0, B, S1), (F, S0, B, S0 + 1.5), (F, S1 - 1.5, B, S1)): box(q[0], 98, q[1], q[2], 119, q[3], c=STEEL, bev=0)
    box(F, 97, S0, B, 98.5, S1, c=STEEL, bev=0)
    cyl((2400, 120, 1845), (2400, 146, 1845), 1.6, c=BRASS, seg=8); cyl((2400, 146, 1845), (2380, 150, 1845), 1.4, c=BRASS, seg=8); cyl((2380, 150, 1845), (2378, 141, 1845), 1.3, c=BRASS, seg=8)
    prop('sketchfab/kitchen_hob', 2370, 1645 + 1.5 * w, -90, y=120, size=(68, 1.2, 50))
    a = 1645 + 1.5 * w  # hood over the hob
    box(2368, 214, a - 36, 2410, 226, a + 36, c=WHITE, bev=.6); box(2380, 226, a - 16, 2410, 312, a + 16, c=WHITE, bev=.6, drop='x+')
    quad([(2409, 120, 1645), (2409, 120, 2007), (2409, 150, 2007), (2409, 150, 1645)], (-1, 0, 0), c=(.82, .82, .79))
    prop('sketchfab/fridge', 2371, 1596, -90, size=(97, 228, 76), tris=1500)
    prop('sketchfab/microwave_sf', 2376, 1956, -90, y=120, size=(58, 34, 44), tris=700); prop('sketchfab/toaster_sf', 2384, 1905, -70, y=120, size=(30, 20, 17), tris=600)
    vase(2388, 120, 1668, ((0, 7), (8, 8), (20, 8), (22, 7)), (.62, .60, .54))
    for i, (dx, dz) in enumerate(((-2, 1), (2, -2), (0, 3))): cyl((2388 + dx, 138, 1668 + dz), (2388 + dx * 4, 156, 1668 + dz * 3), .8, 'dark_wood', seg=5)
    # island 1990..2150 x 1860..1940
    box(1998, 0, 1866, 2142, 10, 1934, c=(.10, .10, .10), bev=0); box(1995, 10, 1865, 2145, 112, 1935, c=WHITE, bev=.4); box(1988, 112, 1858, 2152, 120, 1942, c=STONE, bev=.8)
    for i in range(3):
        for pl, z in (('z-', 1865), ('z+', 1935)): shaker(pl, z, 1996 + i * 49.4, 1996 + (i + 1) * 49.4, 12, 110, WHITE, 'a' if i else 'b')
    for pl, x in (('x-', 1995), ('x+', 2145)): shaker(pl, x, 1866, 1934, 12, 110, WHITE)
    bowl(2050, 120, 1900); pendant(2030, 1900, 236); pendant(2112, 1900, 236)
    # breakfast corner
    box(1670, 10, 2316, 2060, 46, 2365, c=WHITE, bev=.6); box(1670, 0, 2322, 2056, 10, 2365, c=(.12, .12, .12), bev=0)
    for i in range(5): shaker('z-', 2316, 1672 + i * 77.2, 1672 + (i + 1) * 77.2, 12, 45, WHITE)
    for i in range(3): cushion(1671 + i * 130, 45, 2313, 1799 + i * 130, 56, 2362, 'cloth', NAVY, .25)
    for x, c in ((1700, (.72, .53, .28)), (2020, (.78, .74, .66))): cushion(x - 19, 55, 2346, x + 19, 92, 2358, 'cloth', c, .8, rx=12)
    prop('polyhaven/dining_table', 1880, 2258, 0, size=(214, 90, 104), tris=700, albedo='polyhaven/dining_table_dining_table_albedo.png', c=(.72, .55, .45))
    for x, t in ((1828, 6), (1932, -5)): prop('polyhaven/dining_chair_02', x, 2192, t, fit=112, tris=1100, c=(.8, .66, .56))
    vase(1880, 90, 2254, ((0, 4), (4, 7), (10, 7.6), (16, 4), (20, 4.6)), (.18, .26, .34))
    prop('polyhaven/wall_clock', 1673, 1660, 90, y=190, fit=42, tris=900, plain=False)
    picture('x+', 1670, 2110, 150, 84, 64, (3, 0)); drape('x', 2365, -1, 1730, 1990, 120, 278, (.70, .60, .44)); ceiling_light(2040, 2120)
def laundry():
    HX = 1280
    room(1060, 1545, 1640, 2365, SAGE, ('tile', (.96, .98, 1), False),
         doors=[('z-', 1380, 1620, 240, False, 25), ('x+', 1780, 2020, 240, False, 35)], windows=[('z+', 1080, 1320, 185, 295, 3), ('x-', 2170, 2340, 185, 295, 2)], sun=0,
         floor_holes=[(1060, 1545, HX, 2365)], ceiling_holes=[(1060, 1545, HX, 2225)], blank=[('x-', 1545, 1781, 0, H), ('z-', 1060, HX, 0, H)] + [('x-', 2165 - 48 * (i + 1), 2165 - 48 * i, 0, 120 + 30 * i) for i in range(8)])
    q = HX + SKIN  # the wall the basement door is in
    for a, b, lo, hi in pieces(1545, 1781, 0, H, [(1563, 1763, 0, 240)]): quad([(q, lo, a), (q, lo, b), (q, hi, b), (q, hi, a)], (1, 0, 0), c=SAGE); helper(1262, lo, a, HX - 1, hi, b)
    casing('z', HX, 1, 1563, 1763, 240, w=10); helper(1060, 0, 1540, 1262, 320, 1560); light('AREA', P(1200, 150, 1663), 10, (1, .85, .65), to=P(1500, 100, 1663), shape='RECTANGLE', size=1.8, size_y=2)
    turned(True); stairs(); hole_trim(); turned(False)
    for i in range(8): z = 2165 - 48 * (i + 1); helper(1060, 0, z, 1276, 140 + 30 * i, z + 44)
    for z, k in ((2060, 0), (2130, 1)):  # a washer and a dryer, fronts to -x
        box(1573, 3, z - 33.5, 1639, 119, z + 33.5, c=WHITE, bev=2, seg=2); box(1571.5, 98, z - 32, 1573, 115, z + 32, c=(.60, .62, .64), bev=.4)
        cyl((1573, 55, z), (1570, 55, z), 25, c=(.60, .62, .64), seg=28); cyl((1571, 55, z), (1568.5, 55, z), 19.5, c=(.05, .07, .09) if k == 0 else (.16, .17, .18), seg=24, r2=17)
        cyl((1572, 106.5, z + 18), (1568.5, 106.5, z + 18), 5, c=(.84, .84, .82), seg=14); [cyl((1572, 106.5, z - 8 - i * 7), (1570.5, 106.5, z - 8 - i * 7), 1.6, c=(.10, .12, .14), seg=8) for i in range(3)]; box(1571, 101, z + 0, 1571.6, 112, z + 10, c=(.02, .05, .05), bev=0)
    box(1608, 176, 2018, 1640, 180, 2172, 'dark_wood', bev=.6); [box(1612, 160, z, 1640, 176, z + 3, c=BRASS, bev=0) for z in (2034, 2153)]
    prop('sketchfab/laundry_basket', 1604, 2131, 10, y=119, fit=44, tris=800)
    for i, c in enumerate(((.78, .74, .66), (.30, .40, .48), (.62, .30, .24))): box(1611, 180 + i * 7, 2030 + i, 1638, 186.6 + i * 7, 2066 - i, 'cloth', c, bev=2)
    for z, c in ((2092, (.16, .30, .46)), (2110, (.70, .68, .62)), (2130, (.70, .42, .14))): cyl((1624, 180, z), (1624, 204, z), 7, c=c, seg=12); cyl((1624, 204, z), (1624, 209, z), 3, c=WHITE, seg=8)
    prop('sketchfab/hook_rack', 1637, 1650, -90, y=172, size=(130, 20, 11), tris=700)
    cushion(1624, 104, 1622, 1636, 180, 1660, 'cloth', (.30, .36, .28), .5); cushion(1624, 116, 1668, 1636, 180, 1698, 'cloth', (.62, .50, .30), .5)
    striped_rug(1420, 1830, 1590, 1970, [(.20, .27, .33), (.62, .58, .48)] * 4)
    ceiling_light(1460, 1960)
def hole_trim():
    """The front stair hole's edges, and the wall beside it up to the floor above."""
    quad([(2410 - SKIN, H, 835), (2410 - SKIN, H, 1279), (2410 - SKIN, 360, 1279), (2410 - SKIN, 360, 835)], (-1, 0, 0), c=SAGE)
    quad([(2190 + SKIN, H - 1, 835), (2190 + SKIN, H - 1, 1279), (2190 + SKIN, 360, 1279), (2190 + SKIN, 360, 835)], (1, 0, 0), c=TRIM)
    quad([(2190, H - 1, 835 + SKIN), (2410, H - 1, 835 + SKIN), (2410, 360, 835 + SKIN), (2190, 360, 835 + SKIN)], (0, 0, 1), c=TRIM); box(2404, 352, 836, 2410, 361, 1279, c=TRIM)
def garage():
    room(1060, 455, 1640, 1515, (.70, .69, .66), ('concrete', (1, 1, 1), False), crown=0, warm=(.97, .97, 1), fill=.65,
         doors=[('z-', 1110, 1590, 260, True, 150), ('x+', 1030, 1270, 240, False, 30), ('z+', 1380, 1620, 240, True, 20)], windows=[('x-', 1130, 1280, 165, 265, 2)])
    # the garage door, rolled up under the ceiling
    for i in range(5): box(1114, 288, 474 + i * 52, 1586, 293, 524 + i * 52, c=WHITE, bev=1)
    for x in (1108, 1590): box(x, 284, 460, x + 3, 290, 760, c=STEEL, bev=0); box(x, 0, 458, x + 3, 288, 462, c=STEEL, bev=0)
    box(1335, 294, 500, 1365, 306, 900, c=STEEL, bev=0); box(1322, 288, 880, 1378, 312, 950, c=(.30, .31, .32), bev=2)
    prop('sketchfab/car_silver', 1350, 870, 180, size=(166, 119, 420), tris=3200, c=(.36, .44, .54))
    for z in (755, 865): prop('polyhaven/steel_frame_shelves_01', 1086, z, 90, size=(109, 229, 50), tris=700)
    random.seed(8)
    for z, y, s, t in ((735, 168, 44, 8), (782, 170, 36, -6), (850, 116, 46, 4), (896, 170, 40, 12), (742, 62, 48, -4), (886, 62, 44, 6)): prop('sketchfab/cardboard_box', 1086, z, t, y=y, size=(s, s * .8, s * .86), albedo='sketchfab/cardboard_box_Cardboard_Box_Mat_albedo.png')
    for z, y, c in ((790, 62, (.70, .68, .62)), (808, 62, (.16, .30, .46)), (846, 62, (.62, .16, .12)), (735, 116, (.20, .38, .22)), (756, 116, (.70, .68, .62)), (776, 116, (.74, .52, .12))): cyl((1086, y, z), (1086, y + 20, z), 8.5, c=c, seg=12); cyl((1086, y + 20, z), (1086, y + 21.5, z), 9, c=STEEL, seg=12)
    # workbench 1060..1122 x 1110..1300, 108 high
    box(1060, 100, 1110, 1122, 108, 1300, 'floor', (1, .92, .84), bev=1, rot=True)
    for x in (1065, 1110):
        for z in (1114, 1288): box(x, 0, z, x + 8, 100, z + 8, 'floor', (1, .92, .84), bev=.6)
    box(1064, 26, 1116, 1118, 30, 1294, 'floor', (1, .92, .84), bev=.4, rot=True)
    for z, s in ((1145, 42), (1192, 36), (1250, 46)): prop('sketchfab/cardboard_box', 1092, z, z % 9 - 4, y=30, size=(s, s * .8, s), albedo='sketchfab/cardboard_box_Cardboard_Box_Mat_albedo.png')
    box(1068, 108, 1240, 1112, 130, 1286, c=(.50, .08, .06), bev=2); box(1084, 130, 1254, 1096, 135, 1272, c=BLACK, bev=1)  # a toolbox
    cyl((1088, 108, 1150), (1088, 122, 1150), 6, c=(.70, .52, .12), seg=10)
    box(1060, 176, 1310, 1062.5, 268, 1480, c=(.50, .38, .24), bev=.3, drop='x-')  # pegboard and tools
    for i, z in enumerate((1330, 1352, 1374)): box(1063, 200, z, 1066, 250, z + 4, c=(.42, .26, .12), bev=.5); box(1063, 246, z - 7, 1068, 254, z + 11, c=STEEL, bev=.6)
    for i, z in enumerate((1400, 1412, 1424, 1436)): cyl((1064.5, 206, z), (1064.5, 236 + i * 4, z), 1.5, c=STEEL, seg=6); cyl((1064.5, 236 + i * 4, z), (1064.5, 252 + i * 3, z), 2.4, c=TOYS[i], seg=8)
    prop('sketchfab/hook_rack', 1637, 880, -90, y=168, size=(140, 20, 11), tris=600); cushion(1622, 100, 840, 1635, 176, 880, 'cloth', (.16, .20, .26), .5)
    for z in (760, 1180): box(1290, H - 9, z - 6, 1410, H - 2, z + 6, 'glow', (1, 1, .97), bev=0); light('AREA', P(1350, H - 14, z), 26, (.95, .97, 1), to=P(1350, 0, z), shape='RECTANGLE', size=1.2, size_y=.2)
def study():
    surface('rug', 'living_rug'); floor_at(360)
    room(1060, 695, 1800, 1515, HONEY, ('floor', (.86, .82, .80), True), crown=9,
         doors=[('x+', 1030, 1270, 240, True, 25), ('z+', 1080, 1320, 240, True, 20)], gaps=[('z-', 1230, 1470, 60, 280)], windows=[('x-', 1080, 1260, 110, 240, 2)], sun=0, fill=1.1)
    rug(1230, 940, 1590, 1230)
    # the desk 1240..1380 x 1000..1100, 100 high, drawers to the chair (z+)
    box(1238, 95, 998, 1382, 100, 1102, 'dark_wood', bev=1.2, seg=2)
    for x in (1242, 1334):
        box(x, 4, 1004, x + 44, 95, 1096, 'dark_wood', bev=.6)
        for y0, y1 in ((8, 36), (39, 65), (68, 93)): box(x + 3, y0, 1096, x + 41, y1, 1097.6, 'dark_wood', (1, 1, 1), bev=.5); cyl((x + 22, (y0 + y1) / 2, 1097), (x + 22, (y0 + y1) / 2, 1101), 1.6, c=BRASS, seg=8)
    box(1286, 20, 1006, 1334, 95, 1009, 'dark_wood', bev=.3)
    prop('sketchfab/desktop_computer', 1316, 1036, 0, y=100, fit=50, tris=600); table_lamp(1258, 100, 1026, 5)
    for i, c in enumerate(BOOKS[:3]): box(1346, 100 + i * 4, 1066 + i, 1374 - i, 103.8 + i * 4, 1088, c=c, bev=.3)
    prop('sketchfab/office_chair', 1310, 1131, 180, fit=114, tris=900)
    OAK = (.20, .095, .05); library('z+', 1610, 695, 1800, 735, 230, 2, 6, 21, OAK); library('x+', 1060, 760, 1100, 954, 119, 2, 3, 22, OAK)
    vase(1080, 119, 806, ((0, 6), (4, 9), (14, 11), (22, 7), (28, 4.5), (32, 6)), (.12, .20, .28)); ball(1080, 142, 900, 13, (.20, .32, .42)); cyl((1080, 119, 900), (1080, 130, 900), 7, c=BRASS, seg=10, r2=2)
    safe(1757, 1474, 180)
    picture('z-', 1515, 1400, 140, 130, 98, (2, 0)); picture('x-', 1800, 780, 150, 96, 72, (0, 0)); picture('x+', 1060, 1330, 150, 84, 64, (3, 1))
    drape('x', 695, 1, 1230, 1470, 6, 298, (.34, .12, .10)); drape('z', 1060, 1, 1080, 1260, 96, 258, (.34, .12, .10)); ceiling_light(1400, 1100, 28, 26)
def playroom():
    floor_at(360)
    room(1830, 695, 2410, 1515, (.50, .565, .57), ('cloth', (.46, .43, .36), False),
         doors=[('x-', 1030, 1270, 240, False, 25), ('z+', 2150, 2390, 240, True, 20)], windows=[('z-', 2100, 2300, 110, 230, 3), ('x+', 960, 1160, 110, 230, 2)], sun=0,
         floor_holes=[(2190, 835, 2410, 1279)])
    stair_rail(); light('AREA', P(2300, -40, 1060), 14, (1, .92, .80), to=P(2300, 200, 1060), shape='RECTANGLE', size=2, size_y=4)
    cubby('z+', 1830, 695, 2070, 735, 230, 5, 5, 5)
    striped_rug(1862, 840, 2150, 1060, [(.56, .22, .14), (.70, .50, .16), (.24, .36, .26), (.16, .28, .42), (.62, .58, .48)] * 2)
    # play table 1960..2038 x 902..980, 50 high, and what is on it
    cyl((1999, 46, 941), (1999, 50, 941), 39, c=(.74, .52, .12), seg=24); [cyl((1999 + a, 0, 941 + b), (1999 + a * .8, 46, 941 + b * .8), 2.6, c=WHITE, seg=8) for a in (-24, 24) for b in (-24, 24)]
    random.seed(3)
    for i in range(9): x, z, s = 1999 + random.uniform(-26, 26), 941 + random.uniform(-26, 26), random.uniform(6, 9); y = 50; box(x - s / 2, y, z - s / 2, x + s / 2, y + s, z + s / 2, c=TOYS[i % 5], bev=.7)
    beanbag(1886, 1459, 53, 62, (.56, .22, .14))
    teddy(1888, 50, 1452, 1.05)
    ball(2110, 15, 1400, 15, (.62, .16, .12)); [box(1870 + i * 17, 0, 1330 + (i % 2) * 12, 1884 + i * 17, 14, 1344 + (i % 2) * 12, c=TOYS[i], bev=1) for i in range(4)]
    N = 13  # bunting
    for i in range(N): z0 = 1290 + i * 16.5; y = 268 - 14 * math.sin(math.pi * (i + .5) / N); quad([(1832.5, y, z0), (1832.5, y, z0 + 15), (1832.5, y - 19, z0 + 7.6), (1832.5, y - 19, z0 + 7.4)], (1, 0, 0), 'paint', TOYS[i % 5], kind='V')
    picture('x+', 1830, 850, 140, 96, 72, (1, 2)); picture('z-', 1515, 1960, 140, 110, 82, (1, 1)); drape('x', 695, 1, 2100, 2300, 96, 248, (.66, .60, .46)); drape('z', 2410, -1, 960, 1160, 96, 248, (.66, .60, .46)); ceiling_light(2020, 1120)
def bedroom():
    surface('rug', 'living_rug'); floor_at(360)
    room(1670, 1545, 2410, 2365, HONEY, ('cloth', (.56, .49, .39), False), crown=9,
         doors=[('z-', 2150, 2390, 240, False, 20), ('x-', 1780, 2020, 240, True, 20)], windows=[('x+', 2030, 2220, 110, 240, 2), ('z+', 1910, 2170, 110, 240, 3)], sun=1, fill=1.1)
    bed(2200, 1752, 2410, 1928, 'x+', 62, (.10, .15, .24)); box(2212, 61, 1754, 2250, 66, 1926, 'cloth', (.50, .16, .12), bev=2.5, seg=2)
    prop('sketchfab/nightstand', 2385, 1954, -90, size=(50, 65, 46), tris=700, c=(.50, .33, .25)); table_lamp(2386, 65, 1954, 6)
    prop('sketchfab/chest_sifonyer', 1755, 2339, 180, size=(168, 107, 50), tris=900, c=(.50, .33, .25)); picture('z-', 2365, 1700, 150, 110, 84, (0, 0))
    vase(1700, 107, 2340, ((0, 5), (5, 8), (14, 9), (20, 5), (26, 3.6), (30, 5)), (.60, .56, .46)); box(1770, 107, 2330, 1800, 116, 2352, 'dark_wood', bev=1)
    rug(1900, 1900, 2186, 2106); safe(2367, 2324, 180)
    prop('sketchfab/wall_mirror', 1673, 2160, 90, y=70, size=(84, 170, 6), tris=700); picture('z+', 1545, 1840, 145, 130, 98, (2, 1)); picture('x+', 1670, 1630, 150, 92, 70, (1, 0))
    drape('z', 2410, -1, 2030, 2220, 96, 258, (.62, .54, .40)); drape('x', 2365, -1, 1910, 2170, 96, 258, (.62, .54, .40)); ceiling_light(2000, 1960, 28, 26)
def kids():
    floor_at(360)
    room(1060, 1545, 1640, 2365, (.50, .565, .57), ('cloth', (.26, .33, .41), False),
         doors=[('z-', 1080, 1320, 240, False, 20), ('x+', 1780, 2020, 240, False, 20)], windows=[('x-', 1620, 1770, 110, 230, 2), ('z+', 1470, 1620, 120, 235, 2)], sun=0, floor_holes=[(1060, 1781, 1280, 2225)])
    turned(True); stair_rail(); turned(False); light('AREA', P(1170, -40, 2000), 12, (1, .92, .80), to=P(1170, 200, 2000), shape='RECTANGLE', size=2, size_y=4)
    bed(1450, 2210, 1640, 2365, 'x+', 62, (.62, .44, .16), wood='paint'); box(1462, 61, 2212, 1492, 65, 2363, 'cloth', (.12, .26, .42), bev=2.5, seg=2)
    teddy(1560, 60, 2262, .85, -1)
    cubby('z+', 1456, 1545, 1640, 1589, 90, 4, 2, 11)
    for i, (x, h) in enumerate(((1480, 18), (1500, 26), (1520, 14))): box(x, 90, 1555, x + 15, 90 + h, 1570, c=TOYS[i], bev=.8)
    ball(1600, 101, 1566, 11, (.62, .16, .12)); striped_rug(1330, 1950, 1580, 2150, [(.66, .60, .46), (.16, .28, .42), (.66, .60, .46), (.56, .22, .14), (.66, .60, .46), (.70, .50, .16), (.66, .60, .46)])
    for x, y, r in ((1360, 200, 8), (1410, 236, 5.5), (1375, 262, 6.5), (1430, 186, 6)):  # stars on the wall
        for a in range(5):
            t = a * 2 * math.pi / 5 + math.pi / 2; p = [(x + math.cos(t) * r * 1.5, y + math.sin(t) * r * 1.5), (x + math.cos(t + .63) * r * .6, y + math.sin(t + .63) * r * .6), (x, y), (x + math.cos(t - .63) * r * .6, y + math.sin(t - .63) * r * .6)]
            quad([(u, v, 2362.8) for u, v in p], (0, 0, -1), 'paint', (.80, .62, .20), kind='V')
    picture('z+', 1545, 1500, 140, 100, 76, (1, 1)); picture('x-', 1640, 2060, 150, 80, 60, (2, 2)); drape('z', 1060, 1, 1620, 1770, 96, 248, (.66, .60, .46)); ceiling_light(1430, 1960)
def basement():
    floor_at(-360); B = (.92, .92, .90); G = (.60, .60, .58)
    def sign(n):
        from PIL import ImageDraw, ImageFont
        im = Image.new('RGB', (512, 192), (126, 96, 62)); d = ImageDraw.Draw(im); random.seed(5)
        for y in range(192): k = random.uniform(.90, 1.08); d.line((0, y, 512, y), fill=tuple(int(v * k) for v in (126, 96, 62)))
        for y in (62, 128): d.line((0, y, 512, y), fill=(58, 42, 28), width=4)
        f = ImageFont.truetype(glob.glob(f'{GODOT}/art/ui/fonts/LilitaOne*.ttf')[0], 150); d.text((256, 92), 'JAIL', font=f, fill=(226, 216, 192), anchor='mm'); im.save(f'{ART}/{n}.png')
    surface('sign', 'jail_sign', sign)
    room(1060, 1545, 2130, 2365, B, ('concrete', (.80, .80, .78), False), crown=0, skirt=None, walls='block', ceiling=(.74, .70, .62), trim=None, warm=(1, .84, .64), fill=.95,
         doors=[('z+', 1880, 2120, 240, True, 90)], floor_holes=[(1060, 1545, 1280, 2365)], ceiling_holes=[(1060, 1545, 1280, 2165 - SKIN)], blank=[('x-', 1545, 2165, 0, H), ('z-', 1060, 1280, 0, H), ('x-', 2165, 2365, 0, 90), ('z+', 1060, 1260, 0, 90)])
    q = 1280 + SKIN; quad([(q, 0, 1545), (q, 0, 2165 + SKIN), (q, H, 2165 + SKIN), (q, H, 1545)], (1, 0, 0), 'block', B); quad([(1260 - SKIN, 0, 2165 + SKIN), (q, 0, 2165 + SKIN), (q, H, 2165 + SKIN), (1260 - SKIN, H, 2165 + SKIN)], (0, 0, 1), 'block', B)
    helper(1262, 0, 1545, 1278, 358, 2163); helper(1262, 602, 1545, 1278, 700, 2163); helper(1262, 358, 1545, 1278, 602, 1562); helper(1262, 358, 1764, 1278, 602, 2163)
    # the way down: a little hall behind the basement door, eight steps, a corner, two steps into the jail
    T = 360 + 320; helper(1030, 360 - 40, 1515, 1262, 358, 1781); helper(1030, T, 1515, 1290, T + 30, 2400); helper(1030, 0, 1515, 1058, T, 2400); helper(1030, 0, 1515, 1290, T, 1543); helper(1030, 0, 2367, 1290, T, 2395)
    flat(1060, 1545, 1260, 1781 + SKIN, 360 + SKIN, True, 'concrete', (.80, .80, .78)); flat(1060, 1545, 1260, 1781, T - SKIN, False, 'paint', CEIL); flat(1260, 1563, 1280, 1763, 360 + SKIN, True, 'concrete', (.80, .80, .78))
    HW = (.62, .62, .56); x0, x1 = 1060 + SKIN, 1260 - SKIN
    quad([(1060, 360, 1545 + SKIN), (1260, 360, 1545 + SKIN), (1260, T, 1545 + SKIN), (1060, T, 1545 + SKIN)], (0, 0, 1), c=HW); quad([(x0, 360, 1545), (x0, 360, 1781), (x0, T, 1781), (x0, T, 1545)], (1, 0, 0), c=HW)
    for a, b, lo, hi in pieces(1545, 1781, 360, T, [(1563 + SKIN, 1763 - SKIN, 360, 600 - SKIN)]): quad([(x1, lo, a), (x1, lo, b), (x1, hi, b), (x1, hi, a)], (-1, 0, 0), c=HW)
    reveal_at(1563, 1763, 1260 - SKIN, 1282.4, 360, 600)
    for i in range(8):
        z = 1781 + 48 * i; y = 360 - 30 * (i + 1); up = 360 + 360 - 30 * i - 60  # the floating tread of the back stairs over it
        quad([(1060, y, z + SKIN), (1260, y, z + SKIN), (1260, y + 30 + SKIN, z + SKIN), (1060, y + 30 + SKIN, z + SKIN)], (0, 0, 1), 'concrete', G); flat(1060, z, 1260, z + 48 + SKIN, y + SKIN, True, 'concrete', (.80, .80, .78))
        flat(1060, z - SKIN, 1280, z + 48, up - SKIN, False, 'paint', TRIM); helper(1060, up, z, 1262, up + 20, z + 48); helper(1060, 0, z, 1262, y - 3, z + 48)
        if i < 7: quad([(1060, up - 30 - SKIN, z + 48 - SKIN), (1260, up - 30 - SKIN, z + 48 - SKIN), (1260, up, z + 48 - SKIN), (1060, up, z + 48 - SKIN)], (0, 0, -1), 'paint', TRIM)
        e = z + 48 + (SKIN if i == 7 else 0)
        for x, s in ((x0, 1), (x1, -1)): quad([(x, y, z), (x, y, e), (x, up, e), (x, up, z)], (s, 0, 0), 'block', B)
    flat(1060, 2165, 1260 + SKIN, 2365, 90 + SKIN, True, 'concrete', (.80, .80, .78)); quad([(1060, 90, 2165 + SKIN), (1260, 90, 2165 + SKIN), (1260, 120 + SKIN, 2165 + SKIN), (1060, 120 + SKIN, 2165 + SKIN)], (0, 0, 1), 'concrete', G)
    quad([(1060, H - SKIN, 2165 - SKIN), (1280, H - SKIN, 2165 - SKIN), (1280, 452, 2165 - SKIN), (1060, 452, 2165 - SKIN)], (0, 0, -1), 'paint', TRIM); helper(1060, 0, 2165, 1258, 87, 2365)
    for i, y in enumerate((60, 30, 0)): x = 1260 + 48 * i + SKIN; quad([(x, y, 2165 - SKIN), (x, y, 2365), (x, y + 30 + SKIN, 2365), (x, y + 30 + SKIN, 2165 - SKIN)], (1, 0, 0), 'concrete', G)
    for i, y in enumerate((60, 30)):
        x = 1260 + 48 * i; flat(x, 2165 - SKIN, x + 48 + SKIN, 2365, y + SKIN, True, 'concrete', (.80, .80, .78)); quad([(max(x, 1280), 0, 2165 - SKIN), (x + 48 + SKIN, 0, 2165 - SKIN), (x + 48 + SKIN, y + SKIN, 2165 - SKIN), (max(x, 1280), y + SKIN, 2165 - SKIN)], (0, 0, -1), 'concrete', G)
        helper(x, 0, 2167, x + 48, y - 3, 2363)

    # handrail down the stairs
    cyl((1066, 455, 1781), (1066, 215, 2165), 2.6, 'dark_wood', seg=8, cuts=4); light('POINT', P(1160, T - 40, 1660), 30, (1, .82, .58), shadow_soft_size=.1); light('POINT', P(1160, 385, 1960), 14, (1, .82, .58), shadow_soft_size=.3); light('POINT', P(1160, 260, 2270), 24, (1, .80, .55), shadow_soft_size=.1)
    ceiling_dish(1160, 1660, T); bulb(1160, 2270, 320)
    # joists and bulbs
    for i in range(9): x = 1330 + i * 98; box(x, H - 16, 1546, x + 10, H - 1, 2364, 'floor', (1, .92, .84), bev=.6, cut=90)
    for x, z in ((1520, 1950), (1900, 1950)): bulb(x, z, H); light('POINT', P(x, H - 60, z), 44, (1, .78, .50), shadow_soft_size=.08)
    # what is kept down here
    prop('polyhaven/steel_frame_shelves_01', 2105, 1645, -90, size=(90, 229, 48), tris=700); prop('polyhaven/steel_frame_shelves_01', 2105, 1735, -90, size=(90, 229, 48), tris=700); random.seed(12)
    for z in range(1612, 1772, 14):
        for y in (62, 116, 170):
            if random.random() < .7: h = random.uniform(13, 20); cyl((2104, y, z), (2104, y + h, z), 5.4, c=random.choice(TOYS + BOOKS), seg=10); cyl((2104, y + h, z), (2104, y + h + 2, z), 5.6, c=STEEL, seg=10)
    cyl((1430, 12, 1587), (1430, 200, 1587), 34, c=(.74, .74, .72), seg=20, cuts=3); cyl((1430, 200, 1587), (1430, 210, 1587), 34, c=(.60, .60, .58), seg=20, r2=22); [cyl((1430 + a, 208, 1587), (1430 + a, 319, 1587), 2.6, c=(.52, .28, .14), seg=8, cuts=1) for a in (-14, 14)]; [cyl((1430 + a, 0, 1587 + b), (1430 + a, 13, 1587 + b), 3, c=BLACK, seg=6) for a in (-20, 20) for b in (-18, 18)]; box(1420, 40, 1620, 1440, 62, 1624, c=(.55, .12, .08), bev=1)
    box(1580, 0, 1546, 1770, 18, 1640, 'cloth', (.70, .68, .60), bev=4, seg=2); cushion(1586, 16, 1552, 1622, 30, 1634, 'cloth', (.74, .72, .66), .5); box(1660, 6, 1544, 1772, 21, 1643, 'cloth', (.30, .34, .30), bev=4, seg=2)
    for g, x in ((5, 1600), (5, 1632), (5, 1664), (3, 1696)):  # days counted on the wall
        for i in range(min(g, 4)): box(x + i * 5, 128, 1545.8, x + i * 5 + 1.3, 148, 1546.6, c=(.86, .86, .82), bev=0, cut=0)
        if g == 5: quad([(x - 3, 131, 1546.9), (x + 19, 143, 1546.9), (x + 19, 144.6, 1546.9), (x - 3, 132.6, 1546.9)], (0, 0, 1), 'paint', (.86, .86, .82), kind='V')
    box(1598, 196, 1545.7, 1782, 266, 1549, 'floor', (1, .92, .84), bev=.6); quad([(1601, 199, 1549.4), (1779, 199, 1549.4), (1779, 263, 1549.4), (1601, 263, 1549.4)], (0, 0, 1), 'sign', kind='V', uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
    # the cell gate, folded back flat against the wall beside the way out
    for x in (1752, 1870): box(x, 4, 2356, x + 5, 238, 2361, c=(.10, .10, .11), bev=.6)
    for y in (4, 118, 233): box(1752, y, 2356, 1875, y + 5, 2361, c=(.10, .10, .11), bev=.6)
    for i in range(8): cyl((1768 + i * 13.4, 8, 2358.5), (1768 + i * 13.4, 235, 2358.5), 1.3, c=(.10, .10, .11), seg=6, cuts=2)
def reveal_at(a, b, x0, x1, lo, hi):
    for v, m in ((a, 1), (b, -1)): v += m * SKIN; quad([(x0, lo, v), (x1, lo, v), (x1, hi, v), (x0, hi, v)], (0, 0, m), c=TRIM)
    quad([(x0, hi - SKIN, a), (x1, hi - SKIN, a), (x1, hi - SKIN, b), (x0, hi - SKIN, b)], (0, -1, 0), c=TRIM)
def ceiling_dish(x, z, top): cyl((x, top, z), (x, top - 5, z), 11, c=BRASS, seg=14); cyl((x, top - 5, z), (x, top - 12, z), 16, 'glow', (1, .90, .70), seg=16, r2=11)
def bulb(x, z, top): cyl((x, top, z), (x, top - 34, z), .5, c=BLACK, seg=5); cyl((x, top - 34, z), (x, top - 41, z), 2.4, c=BLACK, seg=8); ball_glow(x, top - 47, z, 6)
def ball_glow(x, y, z, r): ball(x, y, z, r, (1, .86, .58), 'glow', 10)

globals()[ROOM]()
bake(ROOM)
