# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-17: top PROGRESS entry is PT18-4 (a picture task): its final frames in
autobuild/slice/pt18/PT18-4/ were judged and the REDO items are at the top of PT18-5. Only PT18-5 and
PT18-6 are open, so only those are briefed. Earlier planner notes are in git history. -->

## PT18-6 — Newspaper edges

**Approach**
1. Read `godot/game/match/front_page.gd`. `_build_sheet` (about line 226) makes the `SubViewport` at `DESIGN`,
   stretched. `_ready` (about lines 167-189) makes `_sheet`, a holder spun and scaled by `TILT_DEG` -1.2 and the
   spin. Inside it are a `shadow` Panel (StyleBoxFlat in NEWSPRINT with a shadow) and `_view` (a TextureRect of the
   viewport, LINEAR filter). Also read `_layout` (about line 495), `layout_for` (about line 533) and
   `save_picture` (about line 607, re-rendered at `SAVE_WIDTH` 2400).
2. The jagged edge is where the paper's opaque texture ends. Fix it in the texture: render the paper inset by a
   transparent margin of `EDGE_PX` = 2 real pixels inside the SubViewport (`transparent_bg = true`, the paper
   PanelContainer offset by the margin on all sides). The linear filter then feathers the rotated edge.
   Size the margin in **real pixels at the drawn size** (computed in `_layout` from the drawn sheet size), so it holds at 1366x768,
   1920x1080, 2560x1440 and `--ui-scale=2`.
3. Make the shadow Panel's fill match: inset it by the same margin, and keep `StyleBoxFlat.anti_aliasing` on, so no hard
   NEWSPRINT edge shows under the feathered one.
4. `save_picture`: the saved PNG stays opaque, with straight edges and no transparent border. Render it
   without the margin (or crop the margin off) and with `transparent_bg = false`.
5. Check the spin-in (scale 0.08 to 1): no flicker of the margin. The RICH! stamp and the photo stay inside the paper.
6. The capture set, look at it, then at most two redo rounds, then verify and commit.

**Already decided**
- Texture-level feathering via a transparent margin. **No** 2D MSAA or project-wide anti-aliasing setting: it
  costs on the GT 730M (PT18-9), and `project.godot` must not change.
- `EDGE_PX` = 2 real pixels. If it still steps at 1366x768, go to 3, not more.
- Log as REVIEW in `DECISIONS.md`: the margin approach and its size.

**Files likely touched**
- `godot/game/match/front_page.gd`
- `godot/tests/match_status_test.gd`: only if `layout_for` gains a margin field. Then add it to the existing
  per-window layout rows (about line 1009) and update `EXPECTED_CHECKS`.
- `DECISIONS.md`, `PROGRESS.md`

**Done means**
- `match_status_test` passes. Any count change is logged.
- **One capture set at the end**: the front page at 1366x768, 1920x1080 fullscreen (`--capture-go-fullscreen`),
  and 1920x1080 at `--ui-scale=2`, using the PT18-4 page shot's way of reaching the page
  (`autobuild/logs/shoot_pt18_4.mjs`). Add one edge close-up: crop a sheet corner with `tools/crop_frame.gd`.
  Also check the saved picture (`--capture-front-save=`).
  Each frame must show clean, smooth sheet edges with no stair-steps and no hard light line along the edge. The saved PNG must be opaque to its edges.
  Open each with Read and write what it actually shows in PROGRESS.md. At most **two redo rounds**.
  Final pictures in `autobuild/slice/pt18/PT18-6/`, listed in PROGRESS.md.
- Full `node autobuild/verify.mjs` once at the end, healthy.

**Do NOT**
- Change `TILT_DEG`, the spin, the layout, the type or the page's content.
- Turn on MSAA or FXAA, or edit `project.godot`.
- Touch the ending's 3D shots (those are PT18-5's REDO).
- Add new test files.
