"""The toolkit the suburban map's finished rooms are built with (PT29).

Everything is in House A's lot coordinates (cm; y over the ground: the basement's floor is
-360, upstairs is 360). Two kinds of surface: 'L' has its light in one image (walls, floors,
ceilings, stairs), 'V' in its vertices (furniture, trim). `bake(name)` works the light out with
Cycles and writes <work>/<name>.npz; finish.py cleans it, godot/tools/pack_room.gd packs it.
Needs pip bpy, oidn, opencv-python-headless, scipy, pillow.
"""
import bpy, bmesh, sys, os, re, math, json, random, time, struct, glob
import numpy as np
from mathutils import Vector, Matrix
PH, WORK = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
LM = int(os.environ.get('LM', 1024)); SPP = int(os.environ.get('SPP', 64))
GODOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot'))
ART = f'{GODOT}/art/rooms'
os.makedirs(WORK, exist_ok=True); os.makedirs(ART, exist_ok=True)
H = float(os.environ.get('CEILING', 320))   # every room's ceiling, over its own floor
SKIN = .7                                   # how far the drawn surfaces stand in front of the walls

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
R = lambda n: glob.glob(f'{GODOT}/art/textures/{n}/*diff*')[0]
M = lambda n: f'{PH}/{n}/textures/{n}_diff_1k.jpg'
MEAN, TEXOF, TILE = {}, {}, {}
def surface(group, name, make=None, tile=None):
    """A tiling or model colour image, art/rooms/<name>.png (made by `make` when it is not there yet)."""
    path = f'{ART}/{name}.png'
    if make and (not os.path.exists(path) or os.environ.get('IMAGES')): make(name)
    im = np.asarray(Image.open(path).convert('RGB').resize((64, 64)), 'f8') / 255
    MEAN[group] = LIN(im).reshape(-1, 3).mean(0); TEXOF[group] = name
    if tile: TILE[group] = tile
def view_image():
    # what shows in the windows: a soft daylight garden out of the CC0 HDRI, sky to hedge
    hdr = cv2.imread(f'{PH}/meadow_2.hdr', cv2.IMREAD_UNCHANGED)[:, :, ::-1]; h = hdr.shape[0]
    a = hdr[int(h * .32):int(h * .535), int(h * .625):int(h * 1.055)] / np.percentile(hdr[int(h * .25):int(h * .62)], 85)
    a = cv2.GaussianBlur(cv2.resize(1 - np.exp(-a * 2.4), (512, 256), interpolation=cv2.INTER_CUBIC), (0, 0), 2.2)
    Image.fromarray((SRGB(np.clip(.06 + .94 * a, 0, 1)) * 255).astype('u1')).save(f'{ART}/living_view.png')
if not os.path.exists(f'{ART}/living_view.png'): view_image()

# ---------------------------------------------------------------- scene helpers
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; col = sc.collection
BASE = 0.0  # the floor every y is over; `floor_at(360)` for upstairs
def floor_at(y):
    global BASE
    BASE = y
TURNED = False  # the back stairs are the front stairs turned half round
def turned(on):
    global TURNED
    TURNED = on
def P(x, y, z):
    if TURNED: x, z = 3470 - x, 3060 - z
    return Vector(((x - 1655) / 100, (680 - z) / 100, (y + BASE) / 100))
MAT = {}
def mat(g):
    if g in MAT: return MAT[g]
    m = bpy.data.materials.new(g); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    b.inputs['Roughness'].default_value = .85; b.inputs['Specular IOR Level'].default_value = .15
    v = nt.nodes.new('ShaderNodeVertexColor'); v.layer_name = 'Col'; x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1
    x.inputs[6].default_value = (*np.clip(MEAN.get(g, [1, 1, 1]), 0, .9), 1); nt.links.new(v.outputs[0], x.inputs[7]); nt.links.new(x.outputs[2], b.inputs['Base Color']); MAT[g] = m; return m
OBJ = {'L': [], 'V': [], 'helper': []}   # objects by where their light goes
def finish(o, group, colour, kind, uv='box', rot=False):
    """Vertex colour, box-projected UVs and a home for one object."""
    me = o.data; me.materials.clear(); me.materials.append(mat(group))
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
        if TURNED: want = {k: (i, v if i == 2 else -v) for k, (i, v) in want.items()}
        gone = [f for f in bm.faces for d in drop.split() if f.normal[want[d][0]] * want[d][1] > .9]
        bmesh.ops.delete(bm, geom=list(set(gone)), context='FACES'); bm.to_mesh(o.data); bm.free()
    return finish(o, group, c, kind, rot=rot)
def quad(cs, facing, group='paint', c=(1, 1, 1), kind='L', uvs=None, rot=False):
    ps = [P(*q) for q in cs]; m = -1 if TURNED else 1; f = Vector((facing[0] * m, -facing[2] * m, facing[1]))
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
TEXOF.update(view='living_view', art='res://art/props/dressing/dressing_atlas_graded.png')
surface('floor', 'living_floor', tile=1.5); surface('dark_wood', 'living_dark_wood', tile=1.2); surface('cloth', 'living_cloth', tile=.5)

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
def reveal(axis, a, b, z0, z1, top):
    for at, s in ((a, 1), (b, -1)):
        v = at + s * SKIN
        if axis == 'x': quad([(v, 0, z0), (v, 0, z1), (v, top, z1), (v, top, z0)], (s, 0, 0), c=TRIM)
        else: quad([(z0, 0, v), (z1, 0, v), (z1, top, v), (z0, top, v)], (0, 0, s), c=TRIM)
    t = top - SKIN
    quad([(a, t, z0), (b, t, z0), (b, t, z1), (a, t, z1)] if axis == 'x' else [(z0, t, a), (z1, t, a), (z1, t, b), (z0, t, b)], (0, -1, 0), c=TRIM)
def panel(plane, at, a0, a1, y0, y1, w, d, c=TRIM):
    """A raised frame on a wall: plane 'x-' stands on x = at towards -x, and so on."""
    if a1 - a0 < 2 * w + 8 or y1 - y0 < 2 * w + 8: return
    ax, s = plane[0], 1 if plane[1] == '+' else -1; back = ax + ('-' if s > 0 else '+')
    for a, b, lo, hi in ((a0, a0 + w, y0, y1), (a1 - w, a1, y0, y1), (a0 + w, a1 - w, y0, y0 + w), (a0 + w, a1 - w, y1 - w, y1)):
        lo_, hi_ = min(at, at + s * d), max(at, at + s * d)
        box(*((lo_, lo, a, hi_, hi, b) if ax == 'x' else (a, lo, lo_, b, hi, hi_)), c=c, drop=back, bev=.6)
def casing(axis, at, s, a, b, top, w=11, sill=None):
    d = s * 2.8; lo = 0 if sill is None else sill; back = {('x', 1): 'z-', ('x', -1): 'z+', ('z', 1): 'x-', ('z', -1): 'x+'}[(axis, s)]
    def bar(a0, y0, a1, y1, dd):
        n, f = sorted((at, at + dd)); box(*((a0, y0, n, a1, y1, f) if axis == 'x' else (n, y0, a0, f, y1, a1)), c=TRIM, drop=back, bev=.7)
    bar(a - w, lo, a, top, d); bar(b, lo, b + w, top, d); bar(a - w - 2, top, b + w + 2, top + w + 2, d * 1.25)
    if sill is not None: bar(a - w - 4, sill - 5, b + w + 4, sill, s * 7)
def window(axis, at, s, a, b, lo, hi, n):
    v = at + s * 1.2; uv = [(0, 0), (1, 0), (1, 1), (0, 1)]
    quad([(a, lo, v), (b, lo, v), (b, hi, v), (a, hi, v)] if axis == 'x' else [(v, lo, a), (v, lo, b), (v, hi, b), (v, hi, a)], (0, 0, s) if axis == 'x' else (s, 0, 0), 'view', kind='V', uvs=uv)
    def bar(a0, y0, a1, y1):
        p, q = sorted((at + s * 1, at + s * 3)); box(*((a0, y0, p, a1, y1, q) if axis == 'x' else (p, y0, a0, q, y1, a1)), c=TRIM, bev=.4)
    for i in range(1, n): bar(a + (b - a) * i / n - 1.5, lo, a + (b - a) * i / n + 1.5, hi)
    bar(a, (lo + hi) / 2 - 2, b, (lo + hi) / 2 + 2); bar(a, lo, b, lo + 3.5); bar(a, hi - 3.5, b, hi); bar(a, lo, a + 3.5, hi); bar(b - 3.5, lo, b, hi)
def wainscot(plane, at, a, b):
    ax, s = plane[0], 1 if plane[1] == '+' else -1; back = ax + ('-' if s > 0 else '+'); f = at + s * 1.1
    c4 = [(a, 0), (b, 0), (b, 104), (a, 104)]; quad([((f, y, q) if ax == 'x' else (q, y, f)) for q, y in c4], (s, 0, 0) if ax == 'x' else (0, 0, s), c=TRIM)
    for y0, y1, d in ((0, 16, 2.6), (104, 110, 4.6)):
        n, m = sorted((at, at + s * d)); box(*((n, y0, a, m, y1, b) if ax == 'x' else (a, y0, n, b, y1, m)), c=TRIM, drop=back, bev=1)
    n = max(1, round((b - a) / 80)); w = (b - a) / n
    for i in range(n): panel(plane, f, a + i * w + 7, a + (i + 1) * w - 7, 27, 96, 5, 1.8)
def vase(x, y, z, rings, c, seg=16):
    bm = bmesh.new(); R = [[bm.verts.new(P(x + r * math.cos(2 * math.pi * k / seg), y + h, z + r * math.sin(2 * math.pi * k / seg))) for k in range(seg)] for h, r in rings]
    for a, b in zip(R, R[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.dot(f.calc_center_median() - P(x, y + 10, z)) for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    for f in bm.faces: f.smooth = True
    finish(mesh('vase', bm), 'paint', c, 'V')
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
def light(kind, loc, e, c, to=None, **k):
    l = bpy.data.lights.new('l', kind); l.energy = e; l.color = c
    for a, v in k.items(): setattr(l, a, v)
    o = bpy.data.objects.new('l', l); o.location = loc
    if to is not None: o.rotation_euler = (to - loc).to_track_quat('-Z', 'Y').to_euler()
    col.objects.link(o)
SKYC = (.80, .90, 1)


# ---------------------------------------------------------------- stairs, exactly on the map's steps
def stairs():
    """The L-shaped stairs in their own front place (`turned(True)` first for the back ones)."""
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
    for i in range(8): helper(2194, 100, 899 + i * 48, 2410, 140 + 30 * i, 899 + (i + 1) * 48)
    helper(2050, 0, 697, 2410, 25, 891); helper(2098, 25, 697, 2410, 55, 891); helper(2146, 55, 697, 2410, 85, 891); helper(2194, 85, 697, 2410, 115, 891)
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
def stair_rail():
    """Upstairs, round the front stairs' hole (`turned(True)` for the back ones)."""
    for x0, z0, x1, z1 in ((2188, 833, 2188, 1183), (2188, 833, 2410, 833)):
        n = round(max(x1 - x0, z1 - z0) / 15); cyl((x0, 96, z0), (x1, 96, z1), 3.4, 'dark_wood', seg=8, cuts=4); box(min(x0, x1) - 2, 0, min(z0, z1) - 2, max(x0, x1) + 2, 5, max(z0, z1) + 2, c=TRIM)
        for i in range(1, n): t = i / n; cyl((x0 + (x1 - x0) * t, 4, z0 + (z1 - z0) * t), (x0 + (x1 - x0) * t, 95, z0 + (z1 - z0) * t), 1.4, c=TRIM, seg=6, caps=False, cuts=1)
    for x, z in ((2188, 833), (2188, 1183)): box(x - 5, 0, z - 5, x + 5, 102, z + 5, c=TRIM, cut=50); box(x - 7, 102, z - 7, x + 7, 106, z + 7, c=TRIM); cyl((x, 106, z), (x, 114, z), 5, 'dark_wood', seg=8, r2=1.5)

# ---------------------------------------------------------------- the game's own furniture (godot/art/props, cm, front +z)
def prop(path, x, z, turn=0, y=0, fit=None, size=None, tris=None, c=(1, 1, 1), albedo=None, paint=None, drop=None, plain=True):
    """turn: degrees; 0 faces +z, 90 faces +x, 180 -z, -90 -x. fit: its height. size: (wide, high, deep).
    paint: draw it in one plain colour. plain=False: leave out its surfaces without a picture (glass). drop: leave out triangles whose middle (in its own cm) this says."""
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{GODOT}/art/props/{path}.glb'); new = [o for o in bpy.data.objects if o not in before]
    bpy.context.view_layer.update(); ms = [o for o in new if o.type == 'MESH']; stem = path.split('/')[-1]
    for o in ms:
        w = o.matrix_world.copy(); o.parent = None; o.matrix_world = Matrix(); o.data = o.data.copy(); o.data.transform(w)
    for o in new:
        if o.type != 'MESH': bpy.data.objects.remove(o)
    if drop:
        for o in ms:
            bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if drop(*(lambda q: (q.x, q.z, -q.y))(f.calc_center_median()))], context='FACES'); bm.to_mesh(o.data); bm.free()
    pts = np.array([v.co[:] for o in ms for v in o.data.vertices]); lo, hi = pts.min(0), pts.max(0); d = hi - lo
    s = np.array([size[0] / d[0], size[2] / d[1], size[1] / d[2]]) if size else np.full(3, fit / d[2] if fit else 1.0)
    X = Matrix.Translation(P(x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, 'Z') @ Matrix.Diagonal((*(s / 100), 1)) @ Matrix.Translation(-Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2])))
    have = sum(len(p.vertices) - 2 for o in ms for p in o.data.polygons); left = 0
    if not paint and albedo is None:
        near = [f for f in sorted(glob.glob(f'{GODOT}/art/props/{path}_*albedo*.png')) if '_graded' not in f]; albedo = near[0] if near else None
    elif albedo: albedo = f'{GODOT}/art/props/{albedo}'
    for o in ms:
        o.data.transform(X); o.data.update()
        if tris and have > tris: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = tris / have; bake_mods(o)
        left += sum(len(p.vertices) - 2 for p in o.data.polygons)
        own = {re.sub(r'[^A-Za-z0-9_]', '_', m.name.split('.')[0]): i for i, m in enumerate(o.data.materials) if m}
        files = {n: f'{GODOT}/art/props/{path}_{n}_albedo.png' for n in own}; files = {n: f for n, f in files.items() if os.path.exists(f)}
        if not paint and len(o.data.materials) > 1 and files and o.data.uv_layers:
            idx = [p.material_index for p in o.data.polygons]
            cs = [tuple(m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value[:3]) if m and 'Principled BSDF' in m.node_tree.nodes else (.6, .6, .6) for m in o.data.materials]
            parts = [(n, own[n]) for n in files] + [] if not plain else [(n, own[n]) for n in files] + [(None, i) for i in range(len(o.data.materials)) if i not in [own[n] for n in files]]
            for n, i in parts:
                q = o.copy(); q.data = o.data.copy(); col.objects.link(q); bm = bmesh.new(); bm.from_mesh(q.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index != i], context='FACES'); bm.to_mesh(q.data); bm.free()
                if not len(q.data.polygons): bpy.data.objects.remove(q); continue
                while len(q.data.uv_layers) > 1: q.data.uv_layers.remove(q.data.uv_layers[-1])
                if n: g = f'{stem}_{n}'; MEAN[g] = LIN(np.asarray(Image.open(files[n]).convert('RGB').resize((64, 64)), 'f8') / 255).reshape(-1, 3).mean(0); TEXOF[g] = 'res://' + os.path.relpath(files[n], GODOT); finish(q, g, c, 'V', uv='own')
                else: finish(q, 'paint', cs[i], 'V')
            bpy.data.objects.remove(o); continue
        if albedo and o.data.uv_layers:
            if stem not in MEAN:
                MEAN[stem] = LIN(np.asarray(Image.open(albedo).convert('RGB').resize((64, 64)), 'f8') / 255).reshape(-1, 3).mean(0); TEXOF[stem] = 'res://' + os.path.relpath(albedo, GODOT)
            while len(o.data.uv_layers) > 1: o.data.uv_layers.remove(o.data.uv_layers[-1])
            finish(o, stem, c, 'V', uv='own')
        elif paint or not o.data.materials: finish(o, 'paint', paint or c, 'V')
        else:  # no picture: each of its materials' own plain colour
            cs = [tuple(m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value[:3]) if m and m.use_nodes and 'Principled BSDF' in m.node_tree.nodes else (.6, .6, .6) for m in o.data.materials]
            which = [cs[p.material_index] for p in o.data.polygons for _ in p.loop_indices]; finish(o, 'paint', (1, 1, 1), 'V')
            o.data.color_attributes['Col'].data.foreach_set('color', np.array([[*q, 1] for q in which], 'f4').reshape(-1))
    print(stem, 'size', [round(v) for v in d * s], 'tris', have, '->', left); return ms

# ---------------------------------------------------------------- a whole room
def flat(x0, z0, x1, z1, y, up, group, c=(1, 1, 1), rot=False): return quad([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], (0, 1 if up else -1, 0), group, c, rot=rot)
def minus(area, holes):
    """The rectangle (x0, z0, x1, z1) without the holes, in rectangles."""
    xs = sorted({area[0], area[2], *[v for h in holes for v in (h[0], h[2]) if area[0] < v < area[2]]}); out = []
    for a, b in zip(xs, xs[1:]):
        z = area[1]
        for h in sorted([h for h in holes if h[0] <= a and h[2] >= b], key=lambda h: h[1]):
            if h[1] > z: out.append((a, z, b, h[1]))
            z = max(z, h[3])
        if z < area[3]: out.append((a, z, b, area[3]))
    return out
SIDE = {'x-': ('z', 1), 'x+': ('z', -1), 'z-': ('x', 1), 'z+': ('x', -1)}
def room(x0, z0, x1, z1, c, floor=('floor', (1, 1, 1), False), doors=(), windows=(), floor_holes=(), ceiling_holes=(), ceiling=CEIL, skirt=TRIM, crown=6, walls='paint', blank=(), gaps=(), fill=1.0, warm=(1, .88, .72), sun=None, trim=TRIM, high=None):
    """Walls, floor, ceiling, trim and light. doors: (side, a, b, top, mine, light) - `mine` when this room
    draws the boards and floor inside the opening. windows: (side, a, b, low, high, panes). sun: which window it shines in by.
    blank: (side, a, b, low, high) - stretches of wall something else stands on (a stair box, another opening)."""
    top = high or H; at = {'x-': x0, 'x+': x1, 'z-': z0, 'z+': z1}; ends = {'x-': (z0, z1), 'x+': (z0, z1), 'z-': (x0, x1), 'z+': (x0, x1)}
    for side, (axis, s) in SIDE.items():
        a0, a1 = ends[side]; w = at[side]; out = w - s * 30
        holes = [(a, b, 0, t) for sd, a, b, t, *_ in doors if sd == side] + [(a, b, l, h) for sd, a, b, l, h, _ in windows if sd == side] + [(a, b, l, h) for sd, a, b, l, h in gaps if sd == side]
        for a, b, lo, hi in pieces(a0 - 30, a1 + 30, -40, top + 40, holes): helper(*((a, lo, min(w, out), b, hi, max(w, out)) if axis == 'x' else (min(w, out), lo, a, max(w, out), hi, b)), c=(.62, .60, .56))
        q = w + s * SKIN
        for a, b, lo, hi in pieces(a0, a1, 0, top, holes + [(a, b, l, h) for sd, a, b, l, h in blank if sd == side]):
            quad([(a, lo, q), (b, lo, q), (b, hi, q), (a, hi, q)] if axis == 'x' else [(q, lo, a), (q, lo, b), (q, hi, b), (q, hi, a)], (0, 0, s) if axis == 'x' else (s, 0, 0), walls, c)
        back = {('x', 1): 'z-', ('x', -1): 'z+', ('z', 1): 'x-', ('z', -1): 'x+'}[(axis, s)]
        def bar(a, b, lo, hi, d, bev=.6):
            n, f = sorted((w, w + s * d)); box(*((a, lo, n, b, hi, f) if axis == 'x' else (n, lo, a, f, hi, b)), c=trim, drop=back, bev=bev)
        low = [(a - 11, b + 11, 0, 9) for sd, a, b, t, *_ in doors if sd == side] + [(a, b, 0, 9) for sd, a, b, l, h in blank if sd == side and l < 5]
        if skirt:
            for a, b, _, _ in pieces(a0, a1, 0, 9, low):
                if b - a > 1: bar(a, b, 0, 14, 2.4, .8)
        if crown:
            for a, b, _, _ in pieces(a0, a1, 0, 9, [(a, b, 0, 9) for sd, a, b, l, h in blank if sd == side and h > top - 5]): bar(a, b, top - crown, top, crown, 1.6)
        for sd, a, b, t, mine, e in doors:
            if sd != side: continue
            if trim: casing(axis, w, s, a, b, t)
            if mine:
                reveal(axis, a, b, *sorted((out, w)), t); g, gc, gr = floor
                flat(*((a, min(out, w), b, max(out, w)) if axis == 'x' else (min(out, w), a, max(out, w), b)), SKIN, True, g, gc, gr)
            if e:
                m, d = (a + b) / 2, w - s * 45; far = w + s * 300
                light('AREA', P(*((m, t * .55, d) if axis == 'x' else (d, t * .55, m))), e, SKYC, to=P(*((m, t * .4, far) if axis == 'x' else (far, t * .4, m))), shape='RECTANGLE', size=(b - a) / 100, size_y=t / 110)
        for sd, a, b, l, h in gaps:
            if sd != side: continue
            casing(axis, w, s, a, b, h, sill=l); n, f = sorted((out, w))
            for v, m in ((a, 1), (b, -1)):
                v += m * SKIN; quad([(v, l, n), (v, l, f), (v, h, f), (v, h, n)] if axis == 'x' else [(n, l, v), (f, l, v), (f, h, v), (n, h, v)], (m, 0, 0) if axis == 'x' else (0, 0, m), c=trim)
            for v, m in ((l + SKIN, 1), (h - SKIN, -1)):
                quad([(a, v, n), (b, v, n), (b, v, f), (a, v, f)] if axis == 'x' else [(n, v, a), (f, v, a), (f, v, b), (n, v, b)], (0, m, 0), c=trim)
            m, d = (a + b) / 2, w - s * 45; far = w + s * 300
            light('AREA', P(*((m, (l + h) / 2, d) if axis == 'x' else (d, (l + h) / 2, m))), 60, SKYC, to=P(*((m, 60, far) if axis == 'x' else (far, 60, m))), shape='RECTANGLE', size=(b - a) / 100, size_y=(h - l) / 100)
        for sd, a, b, l, h, n in windows:
            if sd != side: continue
            casing(axis, w, s, a, b, h, sill=l); window(axis, w, s, a, b, l, h, n)
            m, d = (a + b) / 2, w - s * 40; far = w + s * 260
            light('AREA', P(*((m, (l + h) / 2, d) if axis == 'x' else (d, (l + h) / 2, m))), 26 * (b - a) * (h - l) / 26400, SKYC, to=P(*((m, 60, far) if axis == 'x' else (far, 60, m))), shape='RECTANGLE', size=(b - a) / 100, size_y=(h - l) / 100)
    helper(x0 - 40, -40, z0 - 40, x1 + 40, -1, z1 + 40, c=(.35, .30, .25)) if not floor_holes else [helper(a, -40, b, c_, -1, d, c=(.35, .30, .25)) for a, b, c_, d in minus((x0 - 40, z0 - 40, x1 + 40, z1 + 40), floor_holes)]
    for a, b, c_, d in minus((x0 - 40, z0 - 40, x1 + 40, z1 + 40), ceiling_holes): helper(a, top, b, c_, top + 40, d, c=(.8, .8, .77))
    for q in minus((x0, z0, x1, z1), floor_holes): flat(*q, SKIN, True, *floor)
    for q in minus((x0, z0, x1, z1), ceiling_holes): flat(*q, top - SKIN, False, 'paint', ceiling)
    area = (x1 - x0) * (z1 - z0) / 1e4
    light('AREA', P((x0 + x1) / 2, top - 8, (z0 + z1) / 2), area * 1.05 * fill, warm, to=P((x0 + x1) / 2, 0, (z0 + z1) / 2), shape='RECTANGLE', size=(x1 - x0) / 185, size_y=(z1 - z0) / 140)
    if sun is not None:
        sd, a, b, l, h, _ = windows[sun]; axis, s = SIDE[sd]; w = at[sd]; m = (a + b) / 2
        p, q = (P(m - 90, h + 230, w - s * 320), P(m + 40, (l + h) / 2, w)) if axis == 'x' else (P(w - s * 320, h + 230, m - 90), P(w, (l + h) / 2, m + 40))
        light('SUN', p, 4.6, (1, .90, .76), to=q, angle=math.radians(1.6))
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.75, .87, 1, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .6
def rug(x0, z0, x1, z1, group='rug', turned=False, y=1.05):
    uv = [(0, 0), (1, 0), (1, 1), (0, 1)]; quad([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], (0, 1, 0), group, uvs=uv[1:] + uv[:1] if turned else uv)
def shade(x, y, z, r0, r1, h, c=LAMP, seg=18):
    cyl((x, y, z), (x, y + h, z), r0, 'glow', c, seg=seg, r2=r1, caps=False); cyl((x, y + h - .5, z), (x, y + h, z), r1, 'glow', (1, .9, .7), seg=seg)
def table_lamp(x, y, z, e=5):
    cyl((x, y, z), (x, y + 3, z), 7, c=BRASS, seg=12); cyl((x, y + 3, z), (x, y + 11, z), 3, c=BRASS, seg=10, r2=6.4); cyl((x, y + 11, z), (x, y + 22, z), 6.4, c=BRASS, seg=10, r2=1.5); cyl((x, y + 22, z), (x, y + 29, z), 1.3, c=BRASS, seg=6)
    shade(x, y + 27, z, 16, 10, 23); light('POINT', P(x, y + 38, z), e, (1, .72, .42), shadow_soft_size=.08)
def ceiling_light(x, z, r=24, e=22, c=(1, .92, .78)):
    """A flush glass dish on a brass ring."""
    cyl((x, H, z), (x, H - 5, z), r * .62, c=BRASS, seg=18); cyl((x, H - 5, z), (x, H - 12, z), r, 'glow', c, seg=20, r2=r * .86); cyl((x, H - 12, z), (x, H - 16, z), r * .86, 'glow', c, seg=20, r2=r * .45)
    light('POINT', P(x, H - 34, z), e, (1, .82, .60), shadow_soft_size=.2)
def pendant(x, z, y=210, r=17, e=9, c=(.10, .12, .13)):
    cyl((x, H, z), (x, y + 26, z), .6, c=BLACK, seg=5); cyl((x, y, z), (x, y + 26, z), r, c=c, seg=18, r2=4); cyl((x, y + 1.5, z), (x, y + 1, z), r * .8, 'glow', (1, .88, .66), seg=16)
    light('POINT', P(x, y - 6, z), e, (1, .80, .55), shadow_soft_size=.12)
def shaker(plane, at, a, b, y0, y1, c, knob=None):
    """A cabinet door on a cabinet's front: a raised frame and a brass knob."""
    panel(plane, at, a + 1, b - 1, y0 + 1, y1 - 1, 7, 1.6, c)
    ax, s = plane[0], 1 if plane[1] == '+' else -1; k = {None: None, 'a': a + 5, 'b': b - 5, 'm': (a + b) / 2}[knob]
    if k is not None: h = y1 - 12 if knob != 'm' else (y0 + y1) / 2; p, q = (at + s * 1, at + s * 5); cyl(*(((p, h, k), (q, h, k)) if ax == 'x' else ((k, h, p), (k, h, q))), 1.6, c=BRASS, seg=8)

# ---------------------------------------------------------------- join, unwrap, bake
def sel(obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
def join(obs, name):
    sel(obs); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = name
    m = o.modifiers.new('t', 'TRIANGULATE'); m.keep_custom_normals = True; bake_mods(o); return o
def corners(o):
    me = o.data; n = len(me.loops); g = lambda src, k, a, w: (lambda b: (src.foreach_get(a, b), b.reshape(-1, w))[1])(np.zeros(k * w, 'f4'))
    vi = np.zeros(n, 'i4'); me.loops.foreach_get('vertex_index', vi); p = g(me.vertices, len(me.vertices), 'co', 3)[vi]
    nr = np.array([v.vector[:] for v in me.corner_normals], 'f4'); mi = np.zeros(len(me.polygons), 'i4'); me.polygons.foreach_get('material_index', mi)
    r = dict(pos=np.stack([p[:, 0] * 100 + 1655, p[:, 2] * 100 + 300, 680 - p[:, 1] * 100], 1), nor=np.stack([nr[:, 0], nr[:, 2], -nr[:, 1]], 1),
             uv=g(me.uv_layers['UVMap'].data, n, 'uv', 2), col=g(me.color_attributes['Col'].data, n, 'color', 4)[:, :3], grp=np.repeat(np.array([m.name.split('.')[0] for m in me.materials])[mi], 3))
    if 'lm' in me.uv_layers: r['lm'] = g(me.uv_layers['lm'].data, n, 'uv', 2)
    if 'lit' in me.color_attributes: r['lit'] = g(me.color_attributes['lit'].data, n, 'color', 4)[:, :3]
    return r
def bake(name):
    glow = [o for o in OBJ['V'] if o.data.materials[0].name in ('glow', 'view')]; OBJ['V'] = [o for o in OBJ['V'] if o not in glow]
    for o in OBJ['helper']: o.data.materials[0] = mat('helper')
    Lo = join(OBJ['L'], 'L'); Vo = join(OBJ['V'], 'V'); Go = join(glow, 'G'); Go.hide_render = True
    print('triangles  L', len(Lo.data.polygons), ' V', len(Vo.data.polygons), ' glow', len(Go.data.polygons))
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.use_denoising = False; sc.cycles.max_bounces = 7; sc.cycles.diffuse_bounces = 6; sc.cycles.sample_clamp_indirect = 8
    sel([Lo]); Lo.data.uv_layers.new(name='lm'); Lo.data.uv_layers.active = Lo.data.uv_layers['lm']
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=4 / LM, area_weight=0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    im = bpy.data.images.new('lm', LM, LM, alpha=False, float_buffer=True); im.colorspace_settings.name = 'Non-Color'
    for m in Lo.data.materials: n = m.node_tree.nodes.new('ShaderNodeTexImage'); n.image = im; m.node_tree.nodes.active = n
    old = f'{WORK}/{name}.npz'
    if os.environ.get('REUSE') and os.path.exists(old):  # only furniture moved: keep the walls' light
        px = np.load(old)['px']
    else:
        sc.cycles.samples = SPP; t = time.time()
        bpy.ops.object.bake(type='DIFFUSE', pass_filter={'DIRECT', 'INDIRECT'}, margin=0, use_clear=True); print('image bake', round(time.time() - t), 's')
        px = np.array(im.pixels[:], 'f4').reshape(LM, LM, 4)[:, :, :3][::-1].copy()
    sel([Vo]); ca = Vo.data.color_attributes.new('lit', 'FLOAT_COLOR', 'CORNER'); Vo.data.color_attributes.active_color = ca; sc.cycles.samples = max(128, SPP); t = time.time()
    bpy.ops.object.bake(type='DIFFUSE', pass_filter={'DIRECT', 'INDIRECT'}, target='VERTEX_COLORS'); print('vertex bake', round(time.time() - t), 's')
    np.savez(f'{WORK}/{name}.npz', px=px, **{f'{k}_{a}': v for k, o in (('L', Lo), ('V', Vo), ('G', Go)) for a, v in corners(o).items()}, tex=json.dumps(TEXOF))
    print('light', np.percentile(px, [50, 90, 99, 99.9]))
