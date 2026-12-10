# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT14-3 — Ending glitches

**Approach**
1. Read `godot/game/greybox/end_set.gd`:
   - roles and `pose_at` / `clip_at` (~417-465);
   - `_angel_pose` (~476);
   - `lap_point` (~505);
   - `LUXURY_PILES` (~235) and the pile builder that gives each bundle a small random turn;
   - the SOLD sign `_sign` (~1022, ~1244) and sledge (~1054);
   - footprints (~663).

   Also read the end tests in `godot/tests/match_status_test.gd`: `_test_end_set_clearance` (~1190) and `_test_end_paths` (~1315).
2. (a) Dive. Replace the tipped tuck slide with a real arc:
   - takeoff from the run, rising ~60 cm, body pitching forward from upright to face-down over the flight;
   - landing with his chest on the top of the "bed" pile (`LUXURY_PILES[0]`, top = `BUNDLE_SIZE.y * layers`), then `angel`.

   Keep it a pure function of t (`_angel_pose`), using the existing `jump_air` clip or a held pose for the flight (no sine/cycle; the clip rule test allows keyed holds).
3. (b) Mom's lap. Build the list of everything placed in the luxury scene: props, both piles, pool and coping, every other role's body over time (the dad lying on the pile = his whole body box, not a point), the cannon daughter and her sweep, the skim son on the coping. Route `lap_point` (or its centre, half-size and corner radius) so that her body (radius 24 cm plus her arm reach while flinging) clears all of them at every sample. The cash rain needs no avoidance (it falls through), but no rain bundle may come to rest inside her lap path.
4. (c) Piles. Lay bundles on a grid with gaps of at least 1 cm between neighbours. Each layer's bottom sits 0.5 cm above the layer below. Drop the random turn, or clamp it to an angle that the gap provably absorbs (a 44 x 23 cm footprint turned by θ grows by about 44·sinθ; with a 1 cm gap, |θ| ≤ 1°). Keep the piles' outer size about the same so the dad's bed still fits his body.
5. (d) Sledge. At 4v4 remove the post as well as the board: no empty post anywhere. The son sits on the board (the `sledge` clip as a sit/crouch, on the board's top) and the board slides along the road with him; the board and his body move together through `pose_at`. Below 4v4 the sign stays on its post as now.
6. Tests: extend the existing `match_status_test` functions (no new file) with:
   - drawn-body boxes per role and pose (tipped or lying dad as a box along his body, arms out for the angel);
   - the dad's air path: above every prop until it lands, and landing contact with the pile top within 3 cm;
   - bundle-to-bundle overlap: zero intersections across every pile at 2v2, 3v3 and 4v4;
   - the mom's lap at 30+ samples against every placed object and body;
   - no `sold_post` footprint at 4v4.
7. Shoot frames once at the end (below). Fix what they show, with at most one redo, then run verify.

**Already decided**
- Dive shape: run, a jump about 60 cm up, a forward pitch to face-down in flight, a belly landing on top of the bed pile, then the angel. No bounce or squash (D2: plain, straight-faced). Log as REVIEW.
- The sledge is the son sitting on the board, sliding, with the post gone at 4v4. Log as REVIEW. Being dragged is the fallback only if sitting clips.
- Pile gap ≥ 1 cm and layer gap 0.5 cm; turns clamped to ≤ 1° or removed. Log (not REVIEW).
- Positions stay a pure function of scene time (D2 PT13-5 note).
- Keep: one caption per scene, the slow push-in, the jingles, the Space-only skip after 3 s.
- Leave the PT13-5 parked-sedan REVIEW item alone unless a fix is free.
- If the lap can't clear everything at the current radius, shrink or shift the lap. Don't remove the lap or the joke.

**Files likely touched**
- `godot/game/greybox/end_set.gd`
- `godot/game/art/build_figure_anims.gd`: only if the flight/sit pose needs a held key. Check the path with Glob `**/build_figure_anims.gd`.
- `godot/game/greybox/greybox_main.gd`: `_animate_end_cast`, only if the son and board attachment lives there.
- `godot/tests/match_status_test.gd`
- `autobuild/metrics_budget.json` (match_status count)
- `autobuild/frames/pt14_3/` (new): copy `autobuild/frames/pt13_5/shoot.mjs` there and adjust its times.

**Capture set (the only one; at most one redo)** — `autobuild/frames/pt14_3/` via the copied `shoot.mjs`, 4v4 unless named:
- `pool_dive_up`: the dad mid-arc, clearly in the air, rising, body pitching. Not sideways-flat and sliding.
- `pool_dive_land`: the dad face down ON TOP of the bed pile, nothing of him inside the bundles.
- `pool_lap_a` and `pool_lap_b`: two moments where the mom passes nearest the dad and the props. She is visibly clear of the lying dad, the piles, the plants and the daughter, with a gap.
- `pool_piles_close`: a close shot of both piles. Bundles in neat stacks, no faces cutting into each other.
- `kerb_sledge_1` and `kerb_sledge_3`: the son sitting on the SOLD board on the road at two times. No empty post or arm anywhere in shot.
- `kerb_3v3`: the SOLD board on its post, as before.

Describe in PROGRESS.md what each frame actually shows.

**Done means**
- `match_status_test` passes with the new checks: drawn bodies, air path and landing within 3 cm, 0 bundle overlaps, the lap clear of every placed object and body, no post at 4v4. The count is ratcheted up from 767.
- The frames above are shot and described.
- Full `node autobuild/verify.mjs` once at the end, just before committing:
  - every suite at its count;
  - symmetry 190/190;
  - bot match unchanged (presentation only);
  - tick budget in gate;
  - net_smoke agrees.

**Do NOT**
- Touch the sim, collision, zones, `content/` numbers or the match flow.
- Add particles, confetti, toon effects or cartoon squash (D2).
- Redesign the scenes or replace the jokes; fix only (a) to (d).
- Shoot more than the one set plus one redo, or make sheets or sweeps.
- Add a new test file.
- Copy another game's ending or poses.
