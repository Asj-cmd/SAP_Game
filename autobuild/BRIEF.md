# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-18: top PROGRESS entry is PT19-3 (a picture task): its final frames were judged
(front_doors_a, door_swing_a, door_swing_k_a, room_a_gf_fronthall, room_a_gf_jail, room_b_up_bedroom).
One REDO, carried into PT19-4. Briefed PT19-4, PT19-5, PT19-6. Earlier planner notes are in git history. -->

## PT19-5 — Losers' scene

**Approach**
1. Read `godot/game/match/end_set.gd` (roles `noodle_sob`, `piggy_shake`; `PIGGY_LENGTH`, `COIN_AT`, `COIN_RADIUS`, `COIN_GRAVITY` about lines 160-167, the coin's material about line 263), `godot/game/match/end_flow.gd` (the `piggy_shake` attach about lines 478-507, the coin about line 44, the sob), and the sob clip in `godot/tools/build_figure_anims.gd` / `godot/art/characters/figure_anims.json`.
2. Sob hands: change the dad's sob pose (the clip's arm keys or an IK-style offset in end_flow) so both palms sit 3 to 5 cm in front of the blank face, fingers never inside the head, shoulders still jerking.
3. Add a hands-to-face gap check to the ending audit (`godot/game/debug/end_clip_probe.gd`, run by `node autobuild/clip_audit.mjs --only=ending`, which samples at 10 per second). The dad's hand/finger points must stay at least 1 cm outside the head's drawn shell, reported as a finding otherwise.
4. Piggy bank: swap the current piggy for `res://art/props/sketchfab/piggy_bank.glb` (5,494 tris). Tint it pink if it reads too pale (PT19-1 noted pale pinkish-white). Keep `EndSet.piggy_fit_length` / `piggy_slot` so the daughter's two palms meet its flanks, upside down, slot down.
5. Coins: replace the yellow disc with `res://art/props/sketchfab/coin_gold.glb` (124 tris). Use a metallic gold material (metallic about 0.9, roughness about 0.3) so the rim reads. Drop 5 coins one after another from the slot during the shake. Each spins about its axis, falls under `COIN_GRAVITY`, bounces once or twice with lost height, and comes to rest flat on the lawn. All of it is a pure function of scene time (D2, PT13-5), so a replay matches.
6. Clink: add a `coin_clink` event to `EVENTS` in `godot/game/audio/game_audio.gd`, played at each coin's first ground contact (or one per shake if the audio rules limit it). Make the sound in code as a new mode of `godot/tools/make_jingles.gd`: a short bright metallic ping (two or three inharmonic partials around 3 to 6 kHz, about 150 ms decay). Write it to `godot/art/audio/sfx/coin_clink.ogg`. Record it in `ASSETS.md`.
7. Update `autobuild/ENDING_STORYBOARD.md` (L-A / L-B lines).

**Already decided**
- 5 coins, staggered about 0.35 s apart, timed by scene time. No physics engine and no particles. REVIEW.
- The clink is generated (no login-only sites), on the SFX bus, at about -10 dB. REVIEW.
- The sob gap is 3 to 5 cm. The audit's threshold is a gap of at least 1 cm. Log as plain.
- The new piggy keeps the current length (`PIGGY_LENGTH` 26), tinted to the old pink only if it reads white. Log as REVIEW if tinted.
- Family sizes: roles go by slot (`roles_for`), so the dad's sob shows at every size but the piggy (daughter, slot 2) only at 3v3 and 4v4. Shoot at 4v4, plus one 2v2 sob frame.

**Files likely touched**: `godot/game/match/end_set.gd`, `godot/game/match/end_flow.gd`, `godot/game/debug/end_clip_probe.gd`, `godot/tools/build_figure_anims.gd` + `godot/art/characters/figure_anims.json` (if the sob is fixed in the clip), `godot/game/audio/game_audio.gd`, `godot/tools/make_jingles.gd`, `godot/art/audio/sfx/coin_clink.ogg` (new), `ASSETS.md`, `autobuild/ENDING_STORYBOARD.md`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `clip_audit.mjs --only=ending` is 0 / 0 with the new hand gap check in it (state the sample count).
- `match_status_test` is at its count or above (1174). If a fixed ending constant changed, update its existing row; no new test file.
- The full `node autobuild/verify.mjs` is run ONCE at the end, just before committing, and comes back healthy (the bot match is unchanged: no sim change).
- **One capture set** at the end through the ending capture path (`--end-after`, `--fixed-fps 10` for exact moments), 1600x900, high quality:
  - `losers_<shot>_green.png` and `losers_<shot>_orange.png` for each losers' shot (L-A, L-B), each family losing. Every cast member is in place.
  - `sob_close_green.png` / `_orange.png`: the dad's hands just in front of his face with a visible gap of background or shadow, still reading as sobbing.
  - `coins_close.png` (plus one more frame mid-fall): the shiny gold coins with a visible edge rim, mid-spin and bouncing below the upturned piggy, which is held in both palms.
  - At most two redo rounds. Final pictures go in `autobuild/slice/pt19/PT19-5/`, each listed in PROGRESS.md with what it actually showed.

**Do NOT**: touch the winners' scene (PT19-6); add particles, confetti or a physics simulation; give the face any features; change the sim or the match flow timings; run bot sweeps; add new test files.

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
