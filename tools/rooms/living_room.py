"""The suburban map's living room (PT29-1), style "Classic American suburb".

    python3 tools/rooms/living_room.py <poly haven folder> <work folder>

The Poly Haven folder holds <name>/<name>.gltf for the models named in put(). Built with kit.py;
the other rooms are in rooms.py. Sizes that bodies meet (steps, sofa, chest, banister) are
build_suburban.gd's: move both.
"""
from kit import *
surface('rug', 'living_rug'); surface('chest', 'living_chest'); surface('armchair', 'living_armchair'); surface('chandelier', 'living_chandelier'); surface('plant', 'living_plant')

# ---------------------------------------------------------------- the shell: helper walls for the light, thin skins for the eye
FD = (1740, 1980, 0, 240); GD = (1030, 1270, 0, 240); KO = (1730, 2130, 0, 240)
LW = (2150, 2390, 185, 295); SW = (720, 890, 185, 295)
wall('x', 695, 665, 1, 1670, 2410, H, [FD, LW])
wall('z', 1670, 1640, 1, 695, 1515, H, [GD])
wall('x', 1515, 1545, -1, 1670, 2190, H, [KO])
wall('z', 2410, 2440, -1, 695, 1279, H, [SW])
quad([(2410 - SKIN, H, 835), (2410 - SKIN, H, 1279), (2410 - SKIN, 360, 1279), (2410 - SKIN, 360, 835)], (-1, 0, 0), c=WALL)
# floor, ceiling and the way out of the stair hole
helper(1000, -40, 100, 2440, -1, 2395, c=(.30, .22, .17)); FY = SKIN
quad([(1670, FY, 695), (2190, FY, 695), (2190, FY, 1515), (1670, FY, 1515)], (0, 1, 0), 'floor', rot=True)
for a in ((1740, 665, 1980, 695), (1640, 1030, 1670, 1270), (1730, 1515, 2130, 1545)):
    quad([(a[0], FY, a[1]), (a[2], FY, a[1]), (a[2], FY, a[3]), (a[0], FY, a[3])], (0, 1, 0), 'floor', rot=True)
helper(1640, H, 665, 2190, 360, 2395); helper(2190, H, 665, 2440, 360, 835); helper(2190, H, 1279, 2440, 360, 2395); helper(1640, 680, 665, 2440, 700, 1700)
helper(1825, 360, 665, 1830, 680, 1700)
CY = H - SKIN
for a in ((1670, 695, 2190, 1515), (2190, 695, 2410, 835)): quad([(a[0], CY, a[1]), (a[2], CY, a[1]), (a[2], CY, a[3]), (a[0], CY, a[3])], (0, -1, 0), c=CEIL)
quad([(2190 + SKIN, H - 1, 835), (2190 + SKIN, H - 1, 1279), (2190 + SKIN, 360, 1279), (2190 + SKIN, 360, 835)], (1, 0, 0), c=TRIM)
quad([(2190, H - 1, 835 + SKIN), (2410, H - 1, 835 + SKIN), (2410, 360, 835 + SKIN), (2190, 360, 835 + SKIN)], (0, 0, 1), c=TRIM)
box(2404, 352, 836, 2410, 361, 1279, c=TRIM)
# openings: white boards on their sides and heads
reveal('x', 1740, 1980, 665, 695, 240); reveal('z', 1030, 1270, 1640, 1670, 240); reveal('x', 1730, 2130, 1515, 1545, 240)

# the stairs, exactly on the map's steps, and the closed box behind them
stairs()
quad([(2190, 0, 1279), (2190, 0, 1515), (2190, H, 1515), (2190, H, 1279)], (-1, 0, 0), c=WALL)
helper(2194, 0, 899, 2410, 110, 1515); helper(2194, 110, 1290, 2410, 360, 1515)

# ---------------------------------------------------------------- trim
casing('x', 695, 1, 1740, 1980, 240); casing('z', 1670, 1, 1030, 1270, 240); casing('x', 1515, -1, 1730, 2130, 240)
casing('x', 695, 1, 2150, 2390, 295, sill=185); casing('z', 2410, -1, 720, 890, 295, sill=185)
window('x', 695, 1, 2150, 2390, 185, 295, 3); window('z', 2410, -1, 720, 890, 185, 295, 2)
wainscot('x+', 1670, 695, 1019); wainscot('x+', 1670, 1281, 1515); wainscot('z+', 695, 1670, 1729); wainscot('z+', 695, 1991, 2046); wainscot('z-', 1515, 1670, 1719); wainscot('x-', 2190, 1279, 1515); wainscot('z-', 1515, 2141, 2190)
K = 9
for a, back in (((1670, H - K, 695, 1670 + K, H, 1515), 'x- y+'), ((1670, H - K, 695, 2410, H, 695 + K), 'z- y+'), ((1670, H - K, 1515 - K, 2190, H, 1515), 'z+ y+'), ((2190 - K, H - K, 1279, 2190, H, 1515), 'x+ y+')):
    box(*a, c=TRIM, bev=2.6, drop=back)

# ---------------------------------------------------------------- furniture
quad([(1692, 1.05, 1252), (2064, 1.05, 1252), (2064, 1.05, 1505), (1692, 1.05, 1505)], (0, 1, 0), 'rug', uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
def sofa(z0, z1, xb=1671, depth=102, seat=52, back=94, arm=25):
    x1 = xb + depth; c = NAVY
    box(xb, 14, z0 + 4, x1 - 5, 34, z1 - 4, 'cloth', c, bev=3, seg=2); box(xb, 14, z0 + 6, xb + 22, back - 12, z1 - 6, 'cloth', c, bev=5, seg=2)
    for a, b in ((z0, z0 + arm), (z1 - arm, z1)):
        box(xb, 14, a + 2, x1 - 3, 66, b - 2, 'cloth', c, bev=4, seg=2); m = (a + b) / 2
        cyl((xb + 1, 66, m), (x1, 66, m), arm * .54, 'cloth', c, seg=16, cuts=2)
    w = (z1 - z0 - 2 * arm) / 2
    for i in range(2):
        a = z0 + arm + i * w
        cushion(xb + 16, 32, a, x1 + 2, seat + 5, a + w, 'cloth', c, .22); cushion(xb + 14, seat - 1, a + 1, xb + 42, back + 5, a + w - 1, 'cloth', c, .4, ry=-9)
    for x in (xb + 8, x1 - 13):
        for z in (z0 + 10, z1 - 10): cyl((x, 14, z), (x, 0, z), 4, 'dark_wood', seg=8, r2=2.6)
sofa(1284, 1512)
def pillow(x, y, z, s, c, rx, ry, rz): cushion(x - 7, y, z - s / 2, x + 7, y + s, z + s / 2, 'cloth', c, .8, rx, ry, rz)
pillow(1721, 57, 1328, 42, (.72, .53, .28), 0, -22, 8); pillow(1722, 57, 1468, 42, (.78, .74, .66), 0, -22, -8); pillow(1733, 57, 1446, 32, (.42, .12, .10), 0, -28, -4)
# the coffee table: one step high, so it is walked over like a stair
box(1813, 25.5, 1333, 1907, 30, 1462, 'dark_wood', bev=1.2, seg=2, rot=True); box(1819, 18, 1339, 1901, 25.5, 1456, 'dark_wood', bev=.5)
for x in (1823, 1897):
    for z in (1343, 1452): cyl((x, 20, z), (x, 0, z), 4, 'dark_wood', seg=10, r2=2.4)
random.seed(4); y = 30
for i, c in enumerate(((.40, .13, .10), (.70, .64, .52), (.10, .16, .22))):
    h = random.uniform(2.6, 4); box(1848 + i * 1.5, y, 1408 - i, 1874 - i, y + h, 1430 + i * .5, c=c, bev=.4); y += h
vase(1862, 30, 1372, ((0, 4.6), (3, 6.8), (8, 8.6), (12, 8.4), (16, 6), (19, 4), (22, 4.2), (24, 5.2)), (.62, .60, .54))
cyl((1862, 52.5, 1372), (1862, 53, 1372), 4.4, c=(.03, .03, .03), seg=12)
put('GothicCommode_01', 'chest', 2160.5, 1398, -90, 1.0, fit=120, tris=2600)
box(2187, 134, 1330, 2190, 210, 1466, c=BLACK, bev=.6, drop='x+'); quad([(2186.6, 135.5, 1331.5), (2186.6, 135.5, 1464.5), (2186.6, 208.5, 1464.5), (2186.6, 208.5, 1331.5)], (-1, 0, 0), c=(.010, .011, .013), kind='V')
put('potted_plant_04', 'plant', 2161, 1488, 20, 1, fit=92, tris=2600)
put('ArmChair_01', 'armchair', 2124, 1110, -62, 1.12, tris=3000)
cyl((2160, 66, 1205), (2160, 69, 1205), 21, 'dark_wood', seg=20); cyl((2160, 66, 1205), (2160, 5, 1205), 3, 'dark_wood', seg=10, cuts=1); cyl((2160, 6, 1205), (2160, 0, 1205), 6, 'dark_wood', seg=16, r2=15)
cyl((2160, 69, 1205), (2160, 72, 1205), 8, c=BRASS, seg=14); cyl((2160, 72, 1205), (2160, 80, 1205), 3, c=BRASS, seg=12, r2=7); cyl((2160, 80, 1205), (2160, 92, 1205), 7, c=BRASS, seg=12, r2=1.6); cyl((2160, 92, 1205), (2160, 100, 1205), 1.4, c=BRASS, seg=8)
SHADES = [cyl((2160, 97, 1205), (2160, 124, 1205), 19, 'glow', LAMP, seg=20, r2=12, caps=False), cyl((2160, 123.5, 1205), (2160, 124, 1205), 12, 'glow', (1, .9, .7), seg=20)]
put('Chandelier_02', 'chandelier', 1900, 1130, 0, .9, gy=H - 78, tris=5200)
picture('x+', 1670, 1306, 150, 86, 66, (0, 0)); picture('x+', 1670, 1404, 150, 86, 66, (2, 0)); picture('x+', 1670, 905, 150, 92, 70, (2, 1))
picture('x-', 2410, 912, 230, 64, 50, (3, 1)); picture('x-', 2410, 990, 268, 62, 48, (1, 0))
for z in ((699, 727), (883, 911)): curtain(2398, *z, 150, 310, (.70, .60, .44))
cyl((2398, 311, 697), (2398, 311, 915), 1.4, c=BRASS, seg=8)

# ---------------------------------------------------------------- light
light('SUN', P(1700, 900, 0), 5.0, (1, .90, .76), to=P(2010, 0, 1010), angle=math.radians(1.6))
for a, b, sx, sy, e in ((P(1860, 125, 655), P(1860, 100, 900), 2.3, 2.2, 70), (P(2270, 240, 655), P(2250, 150, 900), 2.3, 1.0, 26), (P(2450, 240, 805), P(2000, 120, 900), 1.6, 1.0, 22),
                        (P(1930, 160, 2300), P(1930, 110, 1500), 4.5, 2.4, 130), (P(1500, 160, 1150), P(1700, 110, 1150), 2.4, 2.2, 40), (P(2300, 670, 1050), P(2300, 200, 1050), 2.0, 4.0, 50)):
    light('AREA', a, e, SKYC, to=b, shape='RECTANGLE', size=sx, size_y=sy)
light('AREA', P(1920, 312, 1110), 62, (1, .86, .68), to=P(1920, 0, 1110), shape='RECTANGLE', size=4, size_y=6)
light('POINT', P(1900, H - 74, 1130), 30, (1, .80, .55), shadow_soft_size=.18)
light('POINT', P(2160, 110, 1205), 7, (1, .72, .42), shadow_soft_size=.08)
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.75, .87, 1, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .9


bake('living')
