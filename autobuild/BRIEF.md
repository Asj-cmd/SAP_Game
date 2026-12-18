# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-17: top PROGRESS entry is PT18-4 (a picture task): its final frames in
autobuild/slice/pt18/PT18-4/ were judged and the REDO items are at the top of PT18-5. Only PT18-5 and
PT18-6 are open, so only those are briefed. Earlier planner notes are in git history. -->

## PT18-5 — Lineup taunts

REDO (from PT18-4):
REDO: W-A (`green_4v4_wa.png`, `green_4v4_dad_close.png`): the dad's big shades stand straight up off his forehead like a raised visor, because his head is tipped back in the money angel; they must lie flat over his eyes. Either attach them along the Head bone's face direction so they follow the tipped head, or bring his chin down in `money_angel` (head level, face up to the sky) in `build_figure_anims.gd`. Check it in a W-A close-up.
REDO: W-B (`green_4v4_wb.png`): the son's held bundle reads as a white box held at his belly. Turn it so the camera sees the note face and the tan band (or fan a few notes on his palm the way mom's fan is), so it reads as cash at W-B's distance.
REDO: W-B: a falling note crosses the son's right shin (about x 530, y 490 in `green_4v4_wb.png`). Start each note's flight outward from the right palm, away from his body, so none passes through him.
REDO: PHOTO (`green_4v4_photo.png`, `green_2v2_photo.png`, `green_4v4_page.png`): bundle piles cut off by the frame at the left and right edges (other shots' piles, for example the angel's bed pile) clutter the shot and crowd the pyramid. Hide them while the photo row is shown, so only the 4-3-2-1 pyramid stands beside the family. Check the page too.
These REDO items are ending work in `game/match/end_set.gd` / `end_flow.gd` / `build_figure_anims.gd`. Do them first. Rerun `node autobuild/clip_audit.mjs --only=ending --sizes=4,2` (must stay 0). Add W-A close, W-B and PHOTO at 4v4 to this task's one capture set, saved in `autobuild/slice/pt18/PT18-4/redo/`.

**Approach**
1. Read `godot/game/match/family_lineup.gd`: `GESTURE_*` / `OTHER_LAG` (about lines 65-68), `gesture_kind`,
   `arm_targets`, `gesture_progress`, `gesture_weight`, `pose_gesture` (about line 469, dad seeks the
   `interact` clip by progress), `rig_for`. Callers: `game_main.gd`, `menu_backdrop.gd`, `tools/clip_audit.gd`.
2. Make the eight taunts as **clips** in `godot/tools/build_figure_anims.gd`, the way PT18-4 added
   `photo_*`: `taunt_watch` (raised hand to the eyes, then a point at the other family), `taunt_clap` (slow
   mocking claps, 3 beats), `taunt_head_shake`, `taunt_dust` (brushing one shoulder with the other hand),
   `taunt_wag` (forearm up, hand wagging side to side), `taunt_beckon` (palm up, the forearm curling in twice),
   `taunt_flex` (both arms up in a double biceps), `taunt_yawn` (both arms stretched up, then one hand at the
   mouth). Each starts and ends at the lineup's held idle pose, so a cut between taunts never jumps.
   Rebuild `art/characters/figure_anims.json`.
3. Replace the per-role `gesture_kind` / `arm_targets` gestures with one pure rule:
   `static func taunt_at(slot: int, own: bool, into: float) -> Dictionary` returning `{kind, progress}`.
   `TAUNTS` is the list of 8 clip names. Cycle index `k = floor((into - GESTURE_START - GESTURE_STEP*slot) / TAUNT_CYCLE)`.
   The kind is `TAUNTS[(k + 3*slot + (0 if own else 4)) % 8]`. Neighbours are then always 3 (or 5) apart, at any moment, even with the stagger.
4. `pose_gesture` plays and seeks the member's taunt clip by progress for every member, dad included. The
   procedural arm aims and head turns can go if nothing else uses them; check `menu_backdrop.gd` first.
5. Replace the gesture rows in `godot/tests/match_status_test.gd` (about lines 1595-1640) with a table:
   at 2v2, 3v3 and 4v4, sample `into` every 0.05 s over the whole lineup, for each family and across the fence.
   Check that no two neighbouring slots share a kind, and that every kind appears at 4v4. Update `EXPECTED_CHECKS` and its comment.
6. `node autobuild/clip_audit.mjs --only=lineup` must be 0. A raised hand into the head, or a clap into the body, is the likely finding.
7. The capture set, look at it, then at most two redo rounds, then verify and commit.

**Already decided**
- Timing: `TAUNT_TIME` 1.8 s for a taunt, `TAUNT_CYCLE` 2.2 s (a 0.4 s held idle between taunts). `GESTURE_STEP` stays 0.45 s and `OTHER_LAG` stays as is.
  The taunts loop for the whole lineup, not just once.
- Hands are mittens (no fingers): "two fingers to the eyes" is the hand's tip at the eyes, then the arm straight
  out at the other family. Big arm moves that read at the wide shot's distance beat small hand detail.
- Faces stay blank. The taunts are body acting in the lineup only: log as a D2 amendment, REVIEW
  ("lineup ONLY: hostile taunts, played as clips, still straight-faced").
- Any member may do any taunt. No role-specific sets.
- Log as REVIEW in `DECISIONS.md`: the cycle rule, the timings, and dropping the per-role gestures.

**Files likely touched**
- `godot/game/match/family_lineup.gd`, `godot/tools/build_figure_anims.gd`, `godot/art/characters/figure_anims.json`
- `godot/game/match/menu_backdrop.gd`, `godot/game/match/game_main.gd`, `godot/tools/clip_audit.gd` (if the gesture API changes)
- `godot/tests/match_status_test.gd`
- REDO: `godot/game/match/end_set.gd`, `godot/game/match/end_flow.gd`, `autobuild/ENDING_STORYBOARD.md`
- `DECISIONS.md`, `PROGRESS.md`, `godot/PLAYTEST.md` (a line on what to look for)

**Done means**
- `match_status_test` passes at its new count (the change logged in `EXPECTED_CHECKS`' comment).
- `clip_audit --only=lineup` reports 0, and `--only=ending --sizes=4,2` reports 0 after the REDO.
- **One capture set at the end**: raid 1's lineup at 4v4 at three moments of the taunt cycle, for example
  `--solo --team-size=4 --capture-lineup=1.2,2.6,4.0 --lineup-path=C:/abs/.../lineup.png` (flags in
  `game/debug/capture_posing.gd`). Add the REDO frames: W-A dad close, W-B and PHOTO at 4v4.
  In each lineup frame, every member is mid-taunt in a big, clearly readable pose, and no two neighbours do the same one.
  The REDO frames must show what the REDO lines ask for. Open each with Read and write what it actually shows in PROGRESS.md.
  At most **two redo rounds**. Final pictures in `autobuild/slice/pt18/PT18-5/` (lineup) and
  `autobuild/slice/pt18/PT18-4/redo/` (ending), each path listed in PROGRESS.md.
- Full `node autobuild/verify.mjs` once at the end, healthy.

**Do NOT**
- Add faces, eyes, particles, speech bubbles, emotes or text pop-ups.
- Copy another game's emotes or dances by name or look.
- Touch the sim, bots, collision or the lineup's camera and timing of shots.
- Add new test files. Run sweeps.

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
