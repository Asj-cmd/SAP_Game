"""The suburban map's living room (PT29-1), style "Classic American suburb".

    python3 tools/rooms/living_room.py <poly haven folder> <work folder> [lightmap px] [samples]

Needs pip bpy, oidn, opencv-python-headless, scipy, pillow. The Poly Haven folder holds
<name>/<name>.gltf for the models named in put(), tex/<name>_diff.jpg and meadow_2.hdr; the
work folder holds rug.png (rug.py).
Builds the room in House A's lot coordinates (cm; y over the ground), works out its light
with Cycles, and writes <work>/room.bin + room.json for godot/tools/pack_room.gd, and the
images straight into godot/art/rooms/. Two kinds of surface: 'L' has its light in one image
(walls, floor, ceiling, stairs), 'V' in its vertices (furniture, trim).
Sizes that bodies meet (steps, sofa, chest, banister) are build_suburban.gd's: move both.
"""
import bpy, bmesh, sys, os, math, json, random, time
import numpy as np
from mathutils import Vector, Matrix
PH, WORK = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
LM = int(sys.argv[3]) if len(sys.argv) > 3 else 1024
SPP = int(sys.argv[4]) if len(sys.argv) > 4 else 200
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/art/rooms')
os.makedirs(WORK, exist_ok=True); os.makedirs(ART, exist_ok=True)
H, SKIN = 320, .7   # ceiling; how far the drawn surfaces stand in front of the map's grey boxes

# ---------------------------------------------------------------- images
from PIL import Image, ImageFilter
import cv2
LIN = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
SRGB = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 0) ** (1 / 2.4) - .055)
def image(name, src, size, tint=(1, 1, 1), sat=1.0, gain=1.0):
    im = LIN(np.asarray(Image.open(src).convert('RGB').resize(size, Image.LANCZOS), 'f8') / 255)
    grey = im.mean(2, keepdims=True); im = (grey + (im - grey) * sat) * gain * np.array(tint)
    Image.fromarray((np.clip(SRGB(np.clip(im, 0, 1)), 0, 1) * 255 + .5).astype('u1')).save(f'{ART}/{name}.png')
    return im.reshape(-1, 3).mean(0)
T = lambda n: f'{PH}/tex/{n}_diff.jpg'
M = lambda n: f'{PH}/{n}/textures/{n}_diff_1k.jpg'
MEAN = {
    'floor': image('living_floor', T('wood_floor'), (1024, 1024), (.50, .43, .39), .80),
    'dark_wood': image('living_dark_wood', T('dark_wood'), (512, 512), (.60, .54, .50), .62, 1.0),
    'cloth': image('living_cloth', T('rough_linen'), (512, 512), (1, 1, 1), .0, 1.6),
    'rug': image('living_rug', f'{WORK}/rug.png', (1024, 724)),
    'chest': image('living_chest', M('GothicCommode_01'), (1024, 1024)),
    'armchair': image('living_armchair', f'{PH}/ArmChair_01/textures/Armchair_01_diff_1k.jpg', (1024, 1024)),
    'chandelier': image('living_chandelier', M('Chandelier_02'), (512, 512)),
    'plant': image('living_plant', f'{PH}/potted_plant_04/textures/potted_plant_04_diff_1k.jpg', (512, 512)),
}
def view_image():
    # what shows in the windows: a soft daylight garden out of the CC0 HDRI, sky to hedge
    hdr = cv2.imread(f'{PH}/meadow_2.hdr', cv2.IMREAD_UNCHANGED)[:, :, ::-1]; h = hdr.shape[0]
    a = hdr[int(h * .32):int(h * .535), int(h * .625):int(h * 1.055)] / np.percentile(hdr[int(h * .25):int(h * .62)], 85)
    a = cv2.GaussianBlur(cv2.resize(1 - np.exp(-a * 2.4), (512, 256), interpolation=cv2.INTER_CUBIC), (0, 0), 2.2)
    Image.fromarray((SRGB(np.clip(.06 + .94 * a, 0, 1)) * 255).astype('u1')).save(f'{ART}/living_view.png')
view_image()

# ---------------------------------------------------------------- scene helpers
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; col = sc.collection
def P(x, y, z): return Vector(((x - 1655) / 100, (680 - z) / 100, y / 100))
GROUPS = ['paint', 'floor', 'dark_wood', 'cloth', 'rug', 'chest', 'armchair', 'chandelier', 'plant', 'art', 'view', 'glow']
TEXOF = {'floor': 'living_floor', 'dark_wood': 'living_dark_wood', 'cloth': 'living_cloth', 'rug': 'living_rug', 'chest': 'living_chest',
         'armchair': 'living_armchair', 'chandelier': 'living_chandelier', 'plant': 'living_plant', 'view': 'living_view',
         'art': 'res://art/props/dressing/dressing_atlas_graded.png'}
MAT = {}
for g in GROUPS + ['helper']:
    m = bpy.data.materials.new(g); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    b.inputs['Roughness'].default_value = .85; b.inputs['Specular IOR Level'].default_value = .15
    v = nt.nodes.new('ShaderNodeVertexColor'); v.layer_name = 'Col'; x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1
    x.inputs[6].default_value = (*np.clip(MEAN.get(g, [1, 1, 1]), 0, .9), 1); nt.links.new(v.outputs[0], x.inputs[7]); nt.links.new(x.outputs[2], b.inputs['Base Color']); MAT[g] = m
OBJ = {'L': [], 'V': [], 'helper': []}   # objects by where their light goes
TILE = {'floor': 1.5, 'dark_wood': 1.2, 'cloth': .5}
def finish(o, group, colour, kind, uv='box', rot=False):
    """Vertex colour, box-projected UVs and a home for one object."""
    me = o.data; me.materials.clear(); me.materials.append(MAT[group])
    a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); a.data.foreach_set('color', np.tile([*colour, 1.0], len(me.loops)))
    if uv == 'box' and group in TILE or not me.uv_layers:
        while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
        l = me.uv_layers.new(name='UVMap'); s = TILE.get(group, 1.0); M_ = o.matrix_world
        for p in me.polygons:
            n = (M_.to_3x3() @ p.normal); ax = max(range(3), key=lambda i: abs(n[i]))
            for i in p.loop_indices:
                q = M_ @ me.vertices[me.loops[i].vertex_index].co
                u, w = [(q.y, q.z), (q.x, q.z), (q.x, q.y)][ax]
                if rot: u, w = w, u
                l.data[i].uv = (u / s, w / s)
    me.uv_layers[0].name = 'UVMap'; OBJ[kind].append(o); return o
def mesh(name, bm):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me); col.objects.link(o); return o
def bake_mods(o):
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    o.modifiers.clear(); o.data = me; return o
def box(x0, y0, z0, x1, y1, z1, group='paint', c=(1, 1, 1), bev=.5, kind='V', drop='', seg=1, rot=False, cut=70, name='box'):
    """A box in game coordinates. drop: faces never seen, of 'x-','x+','y-','y+','z-','z+'."""
    a = P(x0, y0, z0); b = P(x1, y1, z1); lo = Vector(map(min, a, b)); hi = Vector(map(max, a, b)); s = hi - lo
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=s, verts=bm.verts); bmesh.ops.translate(bm, vec=(lo + hi) / 2, verts=bm.verts)
    if kind == 'V' and cut:
        for i in range(3):
            for k in range(1, math.ceil(s[i] * 100 / cut)):
                at = Vector((0, 0, 0)); at[i] = lo[i] + s[i] * k / math.ceil(s[i] * 100 / cut); n = Vector((0, 0, 0)); n[i] = 1
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=n)
    o = mesh(name, bm)
    bev = min(bev / 100, min(s) * .3)
    if bev > .002:
        m = o.modifiers.new('b', 'BEVEL'); m.width = bev; m.segments = seg; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(50)
        o.data.polygons.foreach_set('use_smooth', [True] * len(o.data.polygons)); w = o.modifiers.new('w', 'WEIGHTED_NORMAL'); w.keep_sharp = False; bake_mods(o)
    if drop:
        bm = bmesh.new(); bm.from_mesh(o.data); want = {'x-': (0, -1), 'x+': (0, 1), 'z-': (1, 1), 'z+': (1, -1), 'y-': (2, -1), 'y+': (2, 1)}
        gone = [f for f in bm.faces for d in drop.split() if f.normal[want[d][0]] * want[d][1] > .9]
        bmesh.ops.delete(bm, geom=list(set(gone)), context='FACES'); bm.to_mesh(o.data); bm.free()
    return finish(o, group, c, kind, rot=rot)
def quad(cs, facing, group='paint', c=(1, 1, 1), kind='L', uvs=None, rot=False):
    ps = [P(*q) for q in cs]; f = Vector((facing[0], -facing[2], facing[1]))
    if (ps[1] - ps[0]).cross(ps[2] - ps[0]).dot(f) < 0: ps.reverse(); uvs = uvs[::-1] if uvs else None
    bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in ps]); o = mesh('quad', bm)
    if uvs:
        l = o.data.uv_layers.new(name='UVMap')
        for i, u in enumerate(uvs): l.data[i].uv = u
        return finish(o, group, c, kind, uv='own')
    return finish(o, group, c, kind, rot=rot)
def cyl(p0, p1, r, group='paint', c=(1, 1, 1), seg=8, r2=None, caps=True, cuts=0):
    p0 = P(*p0); p1 = P(*p1); d = p1 - p0; bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=caps, segments=seg, radius1=r / 100, radius2=(r if r2 is None else r2) / 100, depth=d.length)
    for f in bm.faces: f.smooth = len(f.verts) == 4
    for k in range(cuts): bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, d.length * ((k + 1) / (cuts + 1) - .5)), plane_no=(0, 0, 1))
    o = mesh('cyl', bm); o.data.transform(Matrix.Translation((p0 + p1) / 2) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4())
    return finish(o, group, c, 'V')
def cushion(x0, y0, z0, x1, y1, z1, group, c, puff=.35, rx=0, ry=0, rz=0, n=5):
    a = P(x0, y0, z0); b = P(x1, y1, z1); lo = Vector(map(min, a, b)); hi = Vector(map(max, a, b)); s = (hi - lo) / 2
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2); bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=n, use_grid_fill=True)
    ax = min(range(3), key=lambda i: s[i]); o1, o2 = [i for i in range(3) if i != ax]
    for v in bm.verts:
        u, w = v.co[o1], v.co[o2]; k = (1 - abs(u) ** 4) * (1 - abs(w) ** 4); q = v.co.copy(); q[ax] *= (1 - puff) + puff * k
        f = 1 - .05 * (abs(u) ** 6 * abs(w) ** 6); q[o1] *= f; q[o2] *= f; v.co = Vector((q.x * s.x, q.y * s.y, q.z * s.z))
    # the sharp cube edges read as piping; ease them
    bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for f in bm.faces: f.smooth = True
    o = mesh('cushion', bm); o.data.transform(Matrix.Translation((lo + hi) / 2) @ Matrix.Rotation(math.radians(rz), 4, 'Z') @ Matrix.Rotation(math.radians(ry), 4, 'Y') @ Matrix.Rotation(math.radians(rx), 4, 'X'))
    return finish(o, group, c, 'V')
def put(n, group, gx, gz, rot, scale, gy=0, fit=None, tris=None, c=(1, 1, 1), squash=None):
    """A Poly Haven model, turned, sized (fit = height) and cut down to `tris`."""
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{PH}/{n}/{n}.gltf'); new = [o for o in bpy.data.objects if o not in before]
    bpy.context.view_layer.update(); ms = [o for o in new if o.type == 'MESH']
    for o in ms:
        w = o.matrix_world.copy(); o.parent = None; o.matrix_world = Matrix(); o.data = o.data.copy(); o.data.transform(w)
    for o in new:
        if o.type != 'MESH': bpy.data.objects.remove(o)
    pts = [v.co for o in ms for v in o.data.vertices]; lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
    if fit: scale = fit / (hi.z - lo.z) / 100
    X = Matrix.Translation(P(gx, gy, gz)) @ Matrix.Rotation(math.radians(rot), 4, 'Z') @ Matrix.Diagonal((*(squash or (1, 1, 1)), 1)) @ Matrix.Scale(scale, 4) @ Matrix.Translation(-Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z)))
    have = sum(len(p.vertices) - 2 for o in ms for p in o.data.polygons)
    for o in ms:
        o.data.transform(X)
        if tris and have > tris: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = tris / have; bake_mods(o)
        finish(o, group, c, 'V', uv='own')
    print(n, 'size', [round(v * 100 * scale) for v in hi - lo], 'tris', have, '->', sum(len(p.vertices) - 2 for o in ms for p in o.data.polygons)); return ms

# ---------------------------------------------------------------- colours (linear)
WALL = (.50, .565, .57); TRIM = (.90, .89, .86); CEIL = (.90, .89, .86); BRASS = (.50, .34, .14); BLACK = (.022, .022, .024); NAVY = (.040, .058, .095)
LAMP = (1, .80, .52)

# ---------------------------------------------------------------- the shell: helper walls for the light, thin skins for the eye
FD = (1740, 1980, 0, 240); GD = (1030, 1270, 0, 240); KO = (1730, 2130, 0, 240)
LW = (2150, 2390, 185, 295); SW = (720, 890, 185, 295)
def pieces(a0, a1, b0, b1, holes):
    """The rectangle (a0..a1, b0..b1) without the holes (a, a, b, b)."""
    out = []; a = a0
    for h in sorted(holes):
        if h[0] > a: out.append((a, h[0], b0, b1))
        if h[2] > b0: out.append((h[0], h[1], b0, h[2]))
        if h[3] < b1: out.append((h[0], h[1], h[3], b1))
        a = h[1]
    if a < a1: out.append((a, a1, b0, b1))
    return out
def helper(*a, c=(.6, .6, .58)): return box(*a, 'helper', c, 0, 'helper')
def wall(axis, at, out, side, a0, a1, top, holes, c=WALL, skirt=True):
    """axis 'x': the wall runs along x at z = `at`. side: +1 when the room is on the + side."""
    for a, b, lo, hi in pieces(a0 - 30, a1 + 30, 0, 760, holes):
        helper(*((a, lo, min(at, out), b, hi, max(at, out)) if axis == 'x' else (min(at, out), lo, a, max(at, out), hi, b)))
    s = at + side * SKIN
    for a, b, lo, hi in pieces(a0, a1, 0, top, holes):
        if axis == 'x': quad([(a, lo, s), (b, lo, s), (b, hi, s), (a, hi, s)], (0, 0, side), c=c)
        else: quad([(s, lo, a), (s, lo, b), (s, hi, b), (s, hi, a)], (side, 0, 0), c=c)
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
def reveal(axis, a, b, z0, z1, top):
    for at, s in ((a, 1), (b, -1)):
        v = at + s * SKIN
        if axis == 'x': quad([(v, 0, z0), (v, 0, z1), (v, top, z1), (v, top, z0)], (s, 0, 0), c=TRIM)
        else: quad([(z0, 0, v), (z1, 0, v), (z1, top, v), (z0, top, v)], (0, 0, s), c=TRIM)
    t = top - SKIN
    quad([(a, t, z0), (b, t, z0), (b, t, z1), (a, t, z1)] if axis == 'x' else [(z0, t, a), (z1, t, a), (z1, t, b), (z0, t, b)], (0, -1, 0), c=TRIM)
reveal('x', 1740, 1980, 665, 695, 240); reveal('z', 1030, 1270, 1640, 1670, 240); reveal('x', 1730, 2130, 1515, 1545, 240)

# ---------------------------------------------------------------- stairs, exactly on the map's steps
def tread(x0, z0, x1, z1, y, nose):
    n = {'x': (-3, 0), 'z': (0, -3)}[nose]; box(x0 + n[0], y - 4, z0 + n[1], x1, y, z1, 'dark_wood', bev=.8, kind='L', rot=nose == 'z')
for i in range(3):
    x = 2046 + i * 48; y = 30 * (i + 1)
    quad([(x, y - 30, 695), (x, y - 30, 895), (x, y, 895), (x, y, 695)], (-1, 0, 0), c=TRIM); tread(x, 695, x + 48, 898, y, 'x')
    quad([(x, 0, 895), (x + 48, 0, 895), (x + 48, y - 1, 895), (x, y - 1, 895)], (0, 0, 1), c=TRIM)
quad([(2190, 90, 695), (2190, 90, 895), (2190, 120, 895), (2190, 120, 695)], (-1, 0, 0), c=TRIM); tread(2190, 695, 2410, 895, 120, 'x')
for i in range(8):
    z = 895 + i * 48; y = 150 + 30 * i
    quad([(2190, y - 30, z), (2410, y - 30, z), (2410, y, z), (2190, y, z)], (0, 0, -1), c=TRIM); tread(2187, z, 2410, z + 48, y, 'z')
    quad([(2190, 0, z), (2190, 0, z + 48), (2190, min(y - 1, H), z + 48), (2190, min(y - 1, H), z)], (-1, 0, 0), c=TRIM)
quad([(2190, 0, 1279), (2190, 0, 1515), (2190, H, 1515), (2190, H, 1279)], (-1, 0, 0), c=WALL)
helper(2194, 0, 899, 2410, 110, 1515); helper(2194, 110, 1290, 2410, 360, 1515)
for i in range(8): helper(2194, 100, 899 + i * 48, 2410, 140 + 30 * i, 899 + (i + 1) * 48)
helper(2050, 0, 697, 2410, 25, 891); helper(2098, 25, 697, 2410, 55, 891); helper(2146, 55, 697, 2410, 85, 891); helper(2194, 85, 697, 2410, 115, 891)
def panel(plane, at, a0, a1, y0, y1, w, d, c=TRIM):
    """A raised frame on a wall: plane 'x-' stands on x = at towards -x, and so on."""
    if a1 - a0 < 2 * w + 8 or y1 - y0 < 2 * w + 8: return
    ax, s = plane[0], 1 if plane[1] == '+' else -1; back = ax + ('-' if s > 0 else '+')
    for a, b, lo, hi in ((a0, a0 + w, y0, y1), (a1 - w, a1, y0, y1), (a0 + w, a1 - w, y0, y0 + w), (a0 + w, a1 - w, y1 - w, y1)):
        lo_, hi_ = min(at, at + s * d), max(at, at + s * d)
        box(*((lo_, lo, a, hi_, hi, b) if ax == 'x' else (a, lo, lo_, b, hi, hi_)), c=c, drop=back, bev=.6)
for a, b, y in ((900, 990, 150), (995, 1085, 205), (1090, 1180, 262), (1185, 1276, 306)): panel('x-', 2190, a, b, 20, y - 14, 9, 2)
box(2187.4, 0, 898, 2190, 16, 1279, c=TRIM, drop='x+ y-')
# banister: thin white spindles, dark rail, square posts with a small cap
RY = lambda z: 227 + (z - 895) * .625
for i in range(8):
    for f in (8, 24, 40):
        z = 895 + i * 48 + f; y = 150 + 30 * i
        if RY(z) > y + 6 and z < 1112: cyl((2197, y, z), (2197, min(RY(z), 359), z), 1.5, c=TRIM, seg=6, caps=False, cuts=1)
        elif z >= 1112 and y < 316: cyl((2197, y, z), (2197, 359, z), 1.5, c=TRIM, seg=6, caps=False, cuts=1)
cyl((2197, 227, 895), (2197, 359, 895 + 132 / .625), 3.4, 'dark_wood', seg=8, cuts=4)
for i in range(3):
    for f in (12, 34):
        x = 2046 + i * 48 + f; y = 30 * (i + 1); cyl((x, y, 889), (x, 122 + (x - 2052) * .593, 889), 1.5, c=TRIM, seg=6, caps=False, cuts=1)
cyl((2052, 122, 889), (2197, 208, 889), 3.4, 'dark_wood', seg=8, cuts=2)
for x, z, y0, y1 in ((2197, 888, 120, 234), (2053, 888, 30, 134)):
    box(x - 6, y0, z - 6, x + 6, y1, z + 6, c=TRIM, cut=45); box(x - 8, y1, z - 8, x + 8, y1 + 4, z + 8, c=TRIM); cyl((x, y1 + 4, z), (x, y1 + 13, z), 5.5, 'dark_wood', seg=8, r2=1.5)

# ---------------------------------------------------------------- trim
def casing(axis, at, s, a, b, top, w=11, sill=None):
    d = s * 2.8; lo = 0 if sill is None else sill; back = {('x', 1): 'z-', ('x', -1): 'z+', ('z', 1): 'x-', ('z', -1): 'x+'}[(axis, s)]
    def bar(a0, y0, a1, y1, dd):
        n, f = sorted((at, at + dd)); box(*((a0, y0, n, a1, y1, f) if axis == 'x' else (n, y0, a0, f, y1, a1)), c=TRIM, drop=back, bev=.7)
    bar(a - w, lo, a, top, d); bar(b, lo, b + w, top, d); bar(a - w - 2, top, b + w + 2, top + w + 2, d * 1.25)
    if sill is not None: bar(a - w - 4, sill - 5, b + w + 4, sill, s * 7)
casing('x', 695, 1, 1740, 1980, 240); casing('z', 1670, 1, 1030, 1270, 240); casing('x', 1515, -1, 1730, 2130, 240)
casing('x', 695, 1, 2150, 2390, 295, sill=185); casing('z', 2410, -1, 720, 890, 295, sill=185)
def window(axis, at, s, a, b, lo, hi, n):
    v = at + s * 1.2; uv = [(0, 0), (1, 0), (1, 1), (0, 1)]
    quad([(a, lo, v), (b, lo, v), (b, hi, v), (a, hi, v)] if axis == 'x' else [(v, lo, a), (v, lo, b), (v, hi, b), (v, hi, a)], (0, 0, s) if axis == 'x' else (s, 0, 0), 'view', kind='V', uvs=uv)
    def bar(a0, y0, a1, y1):
        p, q = sorted((at + s * 1, at + s * 3)); box(*((a0, y0, p, a1, y1, q) if axis == 'x' else (p, y0, a0, q, y1, a1)), c=TRIM, bev=.4)
    for i in range(1, n): bar(a + (b - a) * i / n - 1.5, lo, a + (b - a) * i / n + 1.5, hi)
    bar(a, (lo + hi) / 2 - 2, b, (lo + hi) / 2 + 2); bar(a, lo, b, lo + 3.5); bar(a, hi - 3.5, b, hi); bar(a, lo, a + 3.5, hi); bar(b - 3.5, lo, b, hi)
window('x', 695, 1, 2150, 2390, 185, 295, 3); window('z', 2410, -1, 720, 890, 185, 295, 2)
def wainscot(plane, at, a, b):
    ax, s = plane[0], 1 if plane[1] == '+' else -1; back = ax + ('-' if s > 0 else '+'); f = at + s * 1.1
    c4 = [(a, 0), (b, 0), (b, 104), (a, 104)]; quad([((f, y, q) if ax == 'x' else (q, y, f)) for q, y in c4], (s, 0, 0) if ax == 'x' else (0, 0, s), c=TRIM)
    for y0, y1, d in ((0, 16, 2.6), (104, 110, 4.6)):
        n, m = sorted((at, at + s * d)); box(*((n, y0, a, m, y1, b) if ax == 'x' else (a, y0, n, b, y1, m)), c=TRIM, drop=back, bev=1)
    n = max(1, round((b - a) / 80)); w = (b - a) / n
    for i in range(n): panel(plane, f, a + i * w + 7, a + (i + 1) * w - 7, 27, 96, 5, 1.8)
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
def vase(x, y, z, rings, c, seg=16):
    bm = bmesh.new(); R = [[bm.verts.new(P(x + r * math.cos(2 * math.pi * k / seg), y + h, z + r * math.sin(2 * math.pi * k / seg))) for k in range(seg)] for h, r in rings]
    for a, b in zip(R, R[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.dot(f.calc_center_median() - P(x, y + 10, z)) for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    for f in bm.faces: f.smooth = True
    finish(mesh('vase', bm), 'paint', c, 'V')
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
def picture(plane, at, a, y, w, h, art, seg=5):
    ax, s = plane[0], 1 if plane[1] == '+' else -1; back = ax + ('-' if s > 0 else '+')
    def slab(a0, y0, a1, y1, d0, d1, c, b=0):
        n, m = sorted((at + s * d0, at + s * d1)); box(*((n, y0, a0, m, y1, a1) if ax == 'x' else (a0, y0, n, a1, y1, m)), c=c, bev=b, drop=back, cut=0)
    f = 4
    for q in ((a, y, a + f, y + h), (a + w - f, y, a + w, y + h), (a + f, y, a + w - f, y + f), (a + f, y + h - f, a + w - f, y + h)): slab(*q, 0, 3.2, (.42, .29, .12), .6)
    # a painted landscape from the game's own picture sheet: 512 x 384 cells from 640 down
    u0, v0 = art[0] * .25, (640 + art[1] * 384) / 2048; e = 3 / 2048; pw, ph = w - 2 * f, h - 2 * f
    du = min(.25, .1875 * pw / ph) / 2 - e; dv = min(.1875, .25 * ph / pw) / 2 - e; mu, mv = u0 + .125, v0 + .09375
    cs = [(a + f, y + f), (a + w - f, y + f), (a + w - f, y + h - f), (a + f, y + h - f)]; k = at + s * 1.2; m = -1 if plane in ('x+', 'z-') else 1
    quad([((k, v, q) if ax == 'x' else (q, v, k)) for q, v in cs], (s, 0, 0) if ax == 'x' else (0, 0, s), 'art', kind='V',
         uvs=[(mu - du * m, 1 - mv - dv), (mu + du * m, 1 - mv - dv), (mu + du * m, 1 - mv + dv), (mu - du * m, 1 - mv + dv)])
picture('x+', 1670, 1306, 150, 86, 66, (0, 0)); picture('x+', 1670, 1404, 150, 86, 66, (2, 0)); picture('x+', 1670, 905, 150, 92, 70, (2, 1))
picture('x-', 2410, 912, 230, 64, 50, (3, 1)); picture('x-', 2410, 990, 268, 62, 48, (1, 0))
def curtain(x, z0, z1, y0, y1, c):
    n = 18; bm = bmesh.new(); R = []
    for i in range(n + 1):
        z = z0 + (z1 - z0) * i / n; d = 2.4 * math.sin(i * 1.55) + .7 * math.sin(i * .6); R.append([bm.verts.new(P(x + d * k, y, z)) for y, k in ((y1, .5), ((y0 + y1) / 2, 1), (y0, 1.25))])
    for a, b in zip(R, R[1:]):
        for j in range(2): bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.x for f in bm.faces) > 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    for f in bm.faces: f.smooth = True
    finish(mesh('curtain', bm), 'paint', c, 'V')
for z in ((699, 727), (883, 911)): curtain(2402, *z, 150, 310, (.70, .60, .44))
cyl((2402, 311, 697), (2402, 311, 915), 1.4, c=BRASS, seg=8)

# ---------------------------------------------------------------- light
def light(kind, loc, e, c, to=None, **k):
    l = bpy.data.lights.new('l', kind); l.energy = e; l.color = c
    for a, v in k.items(): setattr(l, a, v)
    o = bpy.data.objects.new('l', l); o.location = loc
    if to is not None: o.rotation_euler = (to - loc).to_track_quat('-Z', 'Y').to_euler()
    col.objects.link(o)
SKYC = (.80, .90, 1)
light('SUN', P(1700, 900, 0), 5.0, (1, .90, .76), to=P(2010, 0, 1010), angle=math.radians(1.6))
for a, b, sx, sy, e in ((P(1860, 125, 655), P(1860, 100, 900), 2.3, 2.2, 70), (P(2270, 240, 655), P(2250, 150, 900), 2.3, 1.0, 26), (P(2450, 240, 805), P(2000, 120, 900), 1.6, 1.0, 22),
                        (P(1930, 160, 2300), P(1930, 110, 1500), 4.5, 2.4, 130), (P(1500, 160, 1150), P(1700, 110, 1150), 2.4, 2.2, 40), (P(2300, 670, 1050), P(2300, 200, 1050), 2.0, 4.0, 50)):
    light('AREA', a, e, SKYC, to=b, shape='RECTANGLE', size=sx, size_y=sy)
light('AREA', P(1920, 312, 1110), 62, (1, .86, .68), to=P(1920, 0, 1110), shape='RECTANGLE', size=4, size_y=6)
light('POINT', P(1900, H - 74, 1130), 30, (1, .80, .55), shadow_soft_size=.18)
light('POINT', P(2160, 110, 1205), 7, (1, .72, .42), shadow_soft_size=.08)
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.75, .87, 1, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .9

# ---------------------------------------------------------------- join, unwrap, bake
def sel(obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
glow = [o for o in OBJ['V'] if o.data.materials[0].name in ('glow', 'view')]; OBJ['V'] = [o for o in OBJ['V'] if o not in glow]
def join(obs, name):
    sel(obs); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = name
    m = o.modifiers.new('t', 'TRIANGULATE'); m.keep_custom_normals = True; bake_mods(o); return o
for o in OBJ['helper']: o.data.materials[0] = MAT['helper']
Lo = join(OBJ['L'], 'L'); Vo = join(OBJ['V'], 'V'); Go = join(glow, 'G'); Go.hide_render = True
print('triangles  L', len(Lo.data.polygons), ' V', len(Vo.data.polygons), ' glow', len(Go.data.polygons))
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.use_denoising = False; sc.cycles.max_bounces = 7; sc.cycles.diffuse_bounces = 6; sc.cycles.sample_clamp_indirect = 8
sel([Lo]); Lo.data.uv_layers.new(name='lm'); Lo.data.uv_layers.active = Lo.data.uv_layers['lm']
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=4 / LM, area_weight=0, correct_aspect=True, scale_to_bounds=False)
bpy.ops.object.mode_set(mode='OBJECT')
im = bpy.data.images.new('lm', LM, LM, alpha=False, float_buffer=True); im.colorspace_settings.name = 'Non-Color'
for m in Lo.data.materials: n = m.node_tree.nodes.new('ShaderNodeTexImage'); n.image = im; m.node_tree.nodes.active = n
sc.cycles.samples = SPP; t = time.time()
bpy.ops.object.bake(type='DIFFUSE', pass_filter={'DIRECT', 'INDIRECT'}, margin=0, use_clear=True); print('image bake', round(time.time() - t), 's')
px = np.array(im.pixels[:], 'f4').reshape(LM, LM, 4)[:, :, :3][::-1].copy()
sel([Vo]); ca = Vo.data.color_attributes.new('lit', 'FLOAT_COLOR', 'CORNER'); Vo.data.color_attributes.active_color = ca; sc.cycles.samples = max(128, SPP); t = time.time()
bpy.ops.object.bake(type='DIFFUSE', pass_filter={'DIRECT', 'INDIRECT'}, target='VERTEX_COLORS'); print('vertex bake', round(time.time() - t), 's')
def corners(o):
    me = o.data; n = len(me.loops); g = lambda src, k, a, w: (lambda b: (src.foreach_get(a, b), b.reshape(-1, w))[1])(np.zeros(k * w, 'f4'))
    vi = np.zeros(n, 'i4'); me.loops.foreach_get('vertex_index', vi); p = g(me.vertices, len(me.vertices), 'co', 3)[vi]
    nr = np.array([v.vector[:] for v in me.corner_normals], 'f4'); mi = np.zeros(len(me.polygons), 'i4'); me.polygons.foreach_get('material_index', mi)
    r = dict(pos=np.stack([p[:, 0] * 100 + 1655, p[:, 2] * 100 + 300, 680 - p[:, 1] * 100], 1), nor=np.stack([nr[:, 0], nr[:, 2], -nr[:, 1]], 1),
             uv=g(me.uv_layers['UVMap'].data, n, 'uv', 2), col=g(me.color_attributes['Col'].data, n, 'color', 4)[:, :3], grp=np.repeat(np.array([m.name.split('.')[0] for m in me.materials])[mi], 3))
    if 'lm' in me.uv_layers: r['lm'] = g(me.uv_layers['lm'].data, n, 'uv', 2)
    if 'lit' in me.color_attributes: r['lit'] = g(me.color_attributes['lit'].data, n, 'color', 4)[:, :3]
    return r
np.savez(f'{WORK}/bake.npz', px=px, **{f'{k}_{a}': v for k, o in (('L', Lo), ('V', Vo), ('G', Go)) for a, v in corners(o).items()}, tex=json.dumps(TEXOF))
print('light', np.percentile(px, [50, 90, 99, 99.9]))
