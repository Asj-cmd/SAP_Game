# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->
<!-- Planner 2026-12-12: top PROGRESS entry is PA-7 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13: top PROGRESS entry is PT15-3 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13 (2): top PROGRESS entry is PT15-6 (no frames task): no REDO step. -->

## PT15-9 — Cash bundle model

**Approach**
1. Today's model: `godot/art/models/cash.glb` from `godot/art/blender/build_cash.py` (six boxes, a
   three-box band, a seal). Material names `NotePale`, `NoteDeep`, `Band`, `Seal` are mapped to theme
   materials in `godot/art/theme/default_theme.tres` (about line 567) through `ArtTheme.dress`
   (`game/art/art_theme.gd` line 968): KEEP these four names so the theme dresses the new mesh.
2. Check whether Blender is on this machine (`where blender` via node). If yes, rewrite
   `build_cash.py` and export. If not, write a Godot tool script `godot/tools/build_cash.gd` (new; run with
   `autobuild/run_tool.mjs`) that builds the mesh with SurfaceTool and saves `cash.glb` with
   `GLTFDocument` (append_from_scene + write_to_filesystem), then headless `--import`.
3. Shape: a stack of ~7 note slabs, each a low-poly rounded-corner slab (corners bevelled with 2-3 segments,
   ~40-60 tris a slab), offset by 0.3-1.0 cm and rotated ≤ 1.5° each (slightly uneven, NOT a splayed
   deck — the old script's note: fanning read as cards from across a room); a paper band (`Band`) wrapping
   the middle; on top 2-3 notes fanned a little more (≤ 6°, overhang ≤ 2 cm) at one end only, so the
   silhouette stays a crisp block from 10 m. Seal stays as a small accent on the band.
4. Keep the bounding box: origin at the bottom, size within ±1 cm of today's (`get_aabb()`: about
   44 x 17.1 x 26.4, the numbers `EndSet.BUNDLE_SIZE` and `carry_pose_test.BUNDLE` (44, 17, 26) use).
   Under 600 triangles total.
5. Colours: STYLE §5 cash green `(0.1, 0.62, 0.44)` with a pale band. The `cash_note`, `cash_note_deep`,
   `cash_band` theme materials hold them; change only those values if they need it.
6. Everything already reads the one model: match bundles (`MatchRender._cash_model`, `match_render.gd`
   line 977), carry, throw, the end piles and rain (`EndFlow._end_bundle_mesh` bakes it into one mesh for
   `EndSet`'s multimeshes). Nothing else to wire; check that the greybox fallback box (`CASH_SIZE`) is
   untouched.

**Already decided**
- Material names unchanged; one shared mesh; no texture (flat theme materials, like every prop).
- Bevel and fan limits above; band colour: the theme's `cash_band`. REVIEW (the look).
- If built in Godot, the tool replaces `build_cash.py` as the source: note it in `godot/art/README.md`
  and leave the .py with a one-line "superseded by tools/build_cash.gd" header.

**Files likely touched**
`godot/art/models/cash.glb` (+ `.import`), `godot/art/blender/build_cash.py` or `godot/tools/build_cash.gd`
(new), `godot/art/theme/default_theme.tres` (only if colours change), `godot/art/README.md`, `ASSETS.md`
(own model row), `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `carry_pose_test` still passes untouched (same bundle size). Triangle count printed by the build tool
  < 600; AABB printed within ±1 cm of today's.
- Full `node autobuild/verify.mjs` ONCE at the end: healthy, render counters ok (approach view draws
  ~426, unchanged: one mesh, same surfaces), bot match identical.
- **Frames (one set, at the end, at most one redo):** (a) a close-up of a bundle lying in a cash room
  (`--capture-at` near a cash marker, or `--capture-figure` with a carry clip); (b) a carried bundle,
  `--capture-figure=...,dad,,carry_jog@0.3` (the PT11-1 capture path puts the bundle on the palms). They
  must show: rounded slab edges, the band, the few fanned top notes, cash green; the bundle sits on the
  floor (no gap, no sinking) and on the palms (no hands through it).

**Do NOT**
- Change the sim's bundle size, collision, pickup range or `CASH_SIZE`; touch `sim/`.
- Add per-bundle unique meshes, textures, outlines or particles.
- Shoot the ending piles or a sweep; no other capture sets.

