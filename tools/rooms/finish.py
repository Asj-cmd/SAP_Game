"""Cleans the baked light and writes what godot/tools/pack_room.gd reads (PT29-1).

    python3 tools/rooms/finish.py <work folder> <name>      (after living_room.py or rooms.py)
"""
import numpy as np, sys, json, os, cv2, oidn
from scipy import ndimage
from PIL import Image
WORK, NAME = sys.argv[1], sys.argv[2]
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../godot/art/rooms')
z = np.load(f'{WORK}/{NAME}.npz'); px = z['px'].astype('f4'); H = px.shape[0]; tex = json.loads(str(z['tex']))
cov = np.zeros((H, H), 'u1')
for t in z['L_lm'].reshape(-1, 3, 2) * [H, -H] + [0, H]: cv2.fillPoly(cov, [np.round((t - .5) * 16).astype('i4')], 1, shift=4)
cov = (cov > 0) & (px.sum(2) > 0); K = np.ones((3, 3))
def fill(im, m, rings=6):
    im = np.where(m[..., None], im, 0).astype('f4').copy(); m = m.copy()
    for _ in range(rings):
        w = cv2.filter2D(m.astype('f4'), -1, K, borderType=cv2.BORDER_CONSTANT); s = cv2.filter2D(im, -1, K, borderType=cv2.BORDER_CONSTANT)
        new = (~m) & (w > 0); im[new] = s[new] / w[new][:, None]; m |= new
    i = ndimage.distance_transform_edt(~m, return_distances=False, return_indices=True); return im[i[0], i[1]]
# texels under a skirting or a panel are black and would bleed over its edge
lum = px.mean(2); bl = cv2.blur(lum * cov, (3, 3)) / np.maximum(cv2.blur(cov.astype('f4'), (3, 3)), 1e-3)
buried = cov & (bl < .05); good = cov & ~ndimage.binary_dilation(buried, K)
lab, n = ndimage.label(cov); has = np.zeros(n + 1, bool); has[np.unique(lab[good])] = 1; good = np.where(has[lab], good, cov) & cov
im = np.ascontiguousarray(fill(px, good)); out = np.zeros_like(im)
dv = oidn.NewDevice(); oidn.CommitDevice(dv); f = oidn.NewFilter(dv, 'RTLightmap')
oidn.SetSharedFilterImage(f, 'color', im, oidn.FORMAT_FLOAT3, H, H); oidn.SetSharedFilterImage(f, 'output', out, oidn.FORMAT_FLOAT3, H, H); oidn.CommitFilter(f); oidn.ExecuteFilter(f)
im = fill(out, good); lmax = float(np.percentile(im, 99.95)); enc = np.sqrt(np.clip(im / lmax, 0, 1))
Image.fromarray(np.clip(enc * 255 + np.random.default_rng(1).random(enc.shape), 0, 255).astype('u1')).save(f'{ART}/{NAME}_light.png')
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 0) ** (1 / 2.4) - .055)
# vertex light: one value per shared corner
lit = z['V_lit']; k = np.concatenate([np.round(z['V_pos'] * 10), np.round(z['V_nor'] * 4)], 1).astype('i8')
_, inv = np.unique(k, axis=0, return_inverse=True); inv = inv.reshape(-1); c = np.bincount(inv); lit = np.stack([np.bincount(inv, lit[:, i]) / c for i in range(3)], 1)[inv]
# a corner sunk into another piece is black and would darken all of its face: take the neighbours' light
ids = inv.reshape(-1, 3); nv = len(c); val = np.stack([np.bincount(inv, lit[:, i]) / c for i in range(3)], 1); dark = val.mean(1) < .03
for _ in range(3):
    s = np.zeros((nv, 3)); w = np.zeros(nv)
    for a in range(3):
        for b in range(3):
            ok = ~dark[ids[:, b]]; np.add.at(s, ids[ok, a], val[ids[ok, b]]); np.add.at(w, ids[ok, a], 1)
    new = dark & (w > 0); val[new] = s[new] / w[new][:, None] * .8; dark &= ~new
lit = val[inv]
vmax = float(np.percentile(lit, 99.9)); G = []; blob = b''
for kind in 'LVG':
    grp = z[f'{kind}_grp']
    for g in dict.fromkeys(grp):
        m = grp == g; extra = z['L_lm'][m] if kind == 'L' else (np.clip(lit[m] / vmax, 0, 1) if kind == 'V' else np.ones((m.sum(), 3)))
        uv = z[f'{kind}_uv'][m].copy(); uv[:, 1] = 1 - uv[:, 1]
        a = np.concatenate([z[f'{kind}_pos'][m], z[f'{kind}_nor'][m], uv, srgb(np.clip(z[f'{kind}_col'][m], 0, 1)), extra], 1).astype('f4')
        a = a.reshape(-1, 3, a.shape[1])[:, ::-1].reshape(-1, a.shape[1])  # Godot winds clockwise
        u, inv = np.unique(np.round(a, 4), axis=0, return_inverse=True); one = np.ones((len(u), 1), 'f4')
        r = {'kind': kind, 'name': g, 'tex': tex.get(g, ''), 'verts': len(u), 'tris': len(a) // 3}
        def add(key, v):
            global blob
            v = np.ascontiguousarray(v); r[key] = [len(blob), v.nbytes]; blob += v.tobytes()
        add('pos', u[:, :3].astype('<f4')); add('nor', u[:, 3:6].astype('<f4')); add('uv', u[:, 6:8].astype('<f4')); blue = np.abs(u[:, 8:11] - srgb(np.array([.50, .565, .57]))).max(1) < .004  # the wall paint the other family has in its own colour
        add('col', np.concatenate([u[:, 8:11], np.where(blue[:, None], 0, one)], 1).astype('<f4'))
        if kind == 'L': add('uv2', np.stack([u[:, 11], 1 - u[:, 12]], 1).astype('<f4'))
        else: add('lit', np.concatenate([u[:, 11:14], one], 1).astype('<f4'))
        add('idx', inv.reshape(-1).astype('<i4')); G.append(r); print(kind, g, r['tris'], 'triangles')
open(f'{WORK}/{NAME}.bin', 'wb').write(blob); json.dump({'lmax': lmax, 'vmax': vmax, 'groups': G}, open(f'{WORK}/{NAME}.json', 'w'))
print('all', sum(r['tris'] for r in G), 'triangles in', len(G), 'pieces; light up to', round(lmax, 2), round(vmax, 2))
