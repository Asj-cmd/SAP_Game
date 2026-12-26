"""The suburban map's inside door: one six-panel leaf with brass knobs (PT29-3), in the
frame DoorSwinger expects of its leaf (cm: hinge edge at x -41.5, faces to 39.3, 200 high).

    python3 tools/rooms/door.py <poly haven folder> <work folder>

Its light is worked out once, in an even white room, and kept in its vertices, so it sits
with the finished rooms. Writes <work>/leaf.bin + .json for godot/tools/pack_room.gd.
"""
from kit import *
X = lambda x: x + 1655; Z = lambda z: 680 + z
def b_(x0, y0, z0, x1, y1, z1, bev=.5, cut=100, **k): box(X(x0), y0, Z(z0), X(x1), y1, Z(z1), bev=bev, cut=cut, **k)
W = (.90, .89, .86); xs = [(-41.5, -29.5), (-6.5, 4.3), (27.3, 39.3)]; ys = [(0, 22), (78, 92), (150, 162), (187, 200)]
for a, b in xs: b_(a, 0, -4, b, 200, 4, bev=0, c=W)
for (a, b), (c, d) in (((-29.5, -6.5), (0, 0)), ((4.3, 27.3), (0, 0))):
    for lo, hi in ys: b_(a, lo, -4, b, hi, 4, bev=0, c=W)
    for (l0, l1), (h0, h1) in zip(ys, ys[1:]): b_(a, l1, -1.6, b, h0, 1.6, bev=0, cut=40, c=W); b_(a + 3.5, l1 + 3.5, -2.9, b - 3.5, h0 - 3.5, 2.9, bev=1.1, c=W)
for s in (-1, 1): cyl((X(33.5), 97, Z(s * 4)), (X(33.5), 97, Z(s * 5.2)), 3.4, c=BRASS, seg=8); cyl((X(33.5), 97, Z(s * 5)), (X(33.5), 97, Z(s * 9)), 1.2, c=BRASS, seg=5); cyl((X(33.5), 97, Z(s * 8)), (X(33.5), 97, Z(s * 12)), 2.4, c=BRASS, seg=8, r2=3); cyl((X(33.5), 97, Z(s * 12)), (X(33.5), 97, Z(s * 13)), 3, c=BRASS, seg=8, r2=1.8)
light('AREA', P(X(0), 260, Z(180)), 60, (1, .94, .86), to=P(X(0), 90, Z(0)), size=2.5); light('AREA', P(X(0), 260, Z(-180)), 60, (1, .94, .86), to=P(X(0), 90, Z(0)), size=2.5)
helper(X(-400), -20, Z(-400), X(400), -2, Z(400), c=(.4, .33, .26))
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.95, .96, 1, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .8
for o in OBJ['helper']: o.data.materials[0] = mat('helper')
o = join(OBJ['V'], 'leaf'); sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 400; sel([o]); ca = o.data.color_attributes.new('lit', 'FLOAT_COLOR', 'CORNER'); o.data.color_attributes.active_color = ca
bpy.ops.object.bake(type='DIFFUSE', pass_filter={'DIRECT', 'INDIRECT'}, target='VERTEX_COLORS')
z = corners(o); lit = z['lit'] / z['lit'].mean() * .95; vmax = float(lit.max()); a = np.concatenate([z['pos'] - [1655, 300, 680], z['nor'], np.zeros((len(lit), 2)), SRGB(z['col']), lit / vmax], 1).astype('f4')
a = a.reshape(-1, 3, a.shape[1])[:, ::-1].reshape(-1, a.shape[1]); u, inv = np.unique(np.round(a, 4), axis=0, return_inverse=True); one = np.ones((len(u), 1)); r = {'kind': 'V', 'name': 'paint', 'tex': '', 'verts': len(u), 'tris': len(a) // 3}; blob = b''
for k, v in (('pos', u[:, :3]), ('nor', u[:, 3:6]), ('uv', u[:, 6:8]), ('col', np.concatenate([u[:, 8:11], one], 1)), ('lit', np.concatenate([u[:, 11:], one], 1)), ('idx', inv.reshape(-1))):
    v = np.ascontiguousarray(v.astype('<i4' if k == 'idx' else '<f4')); r[k] = [len(blob), v.nbytes]; blob += v.tobytes()
open(f'{WORK}/leaf.bin', 'wb').write(blob); json.dump({'lmax': 1, 'vmax': vmax, 'groups': [r]}, open(f'{WORK}/leaf.json', 'w')); print('leaf', r['tris'], 'triangles', u[:, :3].min(0), u[:, :3].max(0))
