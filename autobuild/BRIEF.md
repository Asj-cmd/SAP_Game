# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-18: top PROGRESS entry is PT19-3 (a picture task): its final frames were judged
(front_doors_a, door_swing_a, door_swing_k_a, room_a_gf_fronthall, room_a_gf_jail, room_b_up_bedroom).
One REDO, carried into PT19-4. Briefed PT19-4, PT19-5, PT19-6. Earlier planner notes are in git history. -->

## PT19-6 — Winners' scene

**Approach**
1. Read `godot/game/match/end_set.gd`: `LUXURY_ROLES` (`money_angel`, `fan_dance`, `tub_lounge`, `make_rain`), `RAIN_*` (about lines 115-133), `TUB_*` (139-143), `tub_pose` / `tub_size` (about lines 709-730), the prop list entry `"tub"` (about line 316) and `GOLD_TUB`. Then read `end_flow.gd` `make_rain` (about line 526) and the clips in `godot/tools/build_figure_anims.gd`.
2. Make it rain: the son holds one fat bundle (a stack of the gameplay bundle model) in his LEFT hand at chest height. His right hand flicks a single note off it every `RAIN_EVERY` in a steady rhythm (rework the `make_rain` clip: the right hand moves from the bundle outward). Each note leaves the bundle top, spins, flutters (sway plus rock), and drifts down with per-note randomness from the match seed: a hash of seed and note index, never `randf`. The notes stay where they land and pile up around his feet, slightly overlapping, and the pile grows over the scene.
3. Throne: remove the gold tub (the prop entry, `GOLD_TUB`, the `TUB_*` constants and `tub_pose` once unused, and the tub's bundles). In its place (`TUB_AT`) build a throne of stacked cash bundles in code from the gameplay bundle model: a seat block about 50 cm high, a back about 110 cm, armrests. The daughter's role becomes `throne` (replacing `tub_lounge`): she sits legs crossed (a new `sit_cross` clip in build_figure_anims), with sunglasses on and a fan of notes in her right hand fanning her face.
4. Sunglasses: a code-built accessory riding the head bone (two dark lenses and a thin bridge, like the dad's glasses frames). The face stays blank.
5. Every held, flicked, piled or stacked note and bundle uses the shared gameplay cash material (PT18-4's test in `godot/tests/match_status_test.gd` about line 2071 checks it). Extend its existing list to cover the throne and the daughter's fan.
6. Check the family photo and the newspaper (PT17-6) still show the winners properly: the photo roles (`PHOTO_ROLES`) are separate, so no tub should leak in. Update `autobuild/ENDING_STORYBOARD.md` (W-B).

**Already decided**
- The throne is cash bundles only (no chair underneath), its footprint about the tub's, at `TUB_AT`, facing W-B's camera. REVIEW.
- The mom keeps her own `fan_dance`. The daughter's fan reuses the same fan-of-notes prop. Log as plain.
- Sunglasses are allowed as a plain accessory in the end sequence only (D2: frames on a blank face). Log as REVIEW.
- The note path uses a hash of match seed and index, so a replay is identical. The pile is the notes' own landing spots (no extra props).
- Roles go by slot: the daughter (slot 2) shows at 3v3 and 4v4, the son (slot 3) only at 4v4. Shoot at 4v4.

**Files likely touched**: `godot/game/match/end_set.gd`, `godot/game/match/end_flow.gd`, `godot/game/match/end_sequence.gd` (shot list text), `godot/tools/build_figure_anims.gd` + `godot/art/characters/figure_anims.json`, `godot/game/debug/end_clip_probe.gd` (if a held-prop list names the tub), `godot/tests/match_status_test.gd` (existing rows only), `autobuild/ENDING_STORYBOARD.md`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `clip_audit.mjs --only=ending` is 0 / 0: the daughter sits on the throne without sinking into it, and her fan and glasses don't clip her head.
- `match_status_test` is at its count or above. Rows that named the tub are replaced, not dropped, so the count does not shrink.
- The full `node autobuild/verify.mjs` is run ONCE at the end, just before committing, and comes back healthy.
- **One capture set** at the end (ending capture path, 4v4, 1600x900, high quality), each in both families' colours:
  - `winners_wa_*.png` and `winners_wb_*.png`: the whole winners' shots; no gold tub anywhere.
  - `rain_close_*.png` plus one frame 3 or more seconds later: the fat bundle in one hand, a note leaving the other mid-flick, notes spinning at different angles in the air, and a visible pile at his feet that is bigger in the later frame.
  - `throne_close_*.png`: the daughter cross-legged on a throne of stacked bundles (the same green banknote look as gameplay cash), sunglasses on, fan of notes at her face.
  - `photo_*.png` and `newspaper_*.png`: the winners still shown properly.
  - At most two redo rounds. Final pictures go in `autobuild/slice/pt19/PT19-6/`, each listed in PROGRESS.md with what it actually showed.

**Do NOT**: touch the losers' scene (PT19-5) beyond shared helpers; use `randf` or wall-clock time for the notes; add particles or confetti; add new cash materials or colours; give the face features; copy a specific film's or game's throne design; change the sim; run sweeps; add new test files.
