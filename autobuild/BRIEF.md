# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT14-4 — Characters

REDO (from PT14-3):
REDO: The dad's legs stick straight out past the bed pile's left end into mid-air (`pool_dive_land`, `pool_lap_a`): only his chest and belly are on the 4x4 pile, his thighs and shins float over the lawn like a plank. Make the bed long enough to carry him from chest to knees (more bundles along his length in `LUXURY_PILES` / the bed spec in `EndSet`, same layers, same 1 cm / 0.5 cm gaps), or shift his landing spot so pelvis to knees lie on it; only the shins may pass the end. Keep the belly 0-3 cm over the top layer and the existing pile/dive clearance checks green.
REDO: The son on the SOLD board does not read as sledging (`kerb_sledge_1`, `kerb_sledge_3`): his torso pitches forward head-down past the board's front edge, one foot on the edge and one behind, as if falling off it. Put his pelvis over the board's middle, torso upright enough that the head stays over the board (offset/turn the `sledge` crouch hold, or hold an earlier moment of the clip), facing the way the board travels. The board moves only ~2.5 m in 2 s and reads parked: double its distance over the scene if the existing clearance checks (props, family, kerb) stay green; otherwise keep the speed.
REDO: The mom still crosses in front of the lying dad on screen (`pool_lap_a`, `pool_lap_b`; logged REVIEW in PT14-3). Do PT14-3's own named fix: move the bed pile and the dad's run/dive lane beside the pool, past x 480 (to the pool's right, clear of the daughter and cannon), so her lap round the pool never passes between the camera and him. Camera unchanged. Re-place the second pile and rain keep-outs with it; the PT14-3 lap / dive / rain checks in `match_status_test.gd` must stay green with the new spots (update their constants, not their thresholds).

**Approach**
1. REDO items first (presentation only: `end_set.gd` / `end_sequence.gd` numbers and holds).
2. Collars (a): open `godot/tools/rerig_character.gd` `_round_neckline` / `_neck_ring_y` (about lines 477 and 1207-1330). Find where the peaks come from: run `godot/tools/neck_probe.gd` once on dad and the elder boy (probes are allowed for this task) and list any clothing vertex above the ring.
3. Fix it in the tool: the ring is one smooth closed curve (cosine blend from front to back, no corner at the sides), and every triangle that crosses the ring is split along it, so no clothing vertex is ever above the ring and no skin vertex below it in the cut zone. Re-bake all six with `node autobuild/rerig_family.mjs` (packs in `autobuild/Incoming`), then a headless `--import` before any frame (memory: rebake needs --import).
4. Mom's arms (b): in `godot/art/theme/default_theme.tres` (mom block, about line 428) `spine_03` is (1.2, 1, 1.04) and `upperarm_l/r` (1.1, 1, 1.22): non-uniform scales on bones with rotating children, so the arms shear when they turn. Move that shape into her mesh at bake time: a bone-weighted vertex scale in `rerig_character.gd` (new option, e.g. `--shape=spine_03:1.2,1,1.04;upperarm:1.1,1,1.22`, passed for her body only by `rerig_family.mjs`), and set those bones to Vector3.ONE in the theme.
5. Same rule for every member: a bone that has children and whose x/y/z scales differ by more than 5 % goes into the mesh the same way; near-uniform ones (<= 5 %) stay. Leaf/near-leaf bones (hands, head) may stay as they are.
6. Check the carry with `godot/tools/arm_probe.gd` (all six) and run `godot/tests/carry_pose_test.gd`. If the mom's palms move, the CarryIK arm-length note (`godot/game/art/carry_ik.gd`) should now hold a constant length: confirm, don't retune IK.
7. Triangles per body, frames, one verify, commit.

**Already decided**
- The neckline stays round, the same ring heights as PT13-4 (front 4.5 cm under the neck joint, back level with the jaw), only made smooth and split-exact. Log in DECISIONS (plain).
- Mom's silhouette and bob stay as they look today; only where the scale lives changes (mesh, not bones). Log as **REVIEW** (character looks).
- REDO decisions to log as **REVIEW**: the longer bed / landing shift; the son's sledge hold and speed; the bed moved beside the pool past x 480.
- No new clips, no anim rebake (`build_figure_anims.gd` untouched).

**Files likely touched**
- `godot/tools/rerig_character.gd`, `autobuild/rerig_family.mjs`
- `godot/art/characters/*.gltf` (re-baked; mom = `figure_lp_dress.gltf`) and their imports
- `godot/art/theme/default_theme.tres`
- `godot/game/greybox/end_set.gd` (`LUXURY_PILES` about line 292), `godot/game/greybox/end_sequence.gd` (REDO)
- `godot/tests/match_status_test.gd` (constants of the REDO checks only)
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`, `STYLE.md` (one line if mom's arm numbers are described there)

**Done means**
- Every body <= 5,000 triangles (PT13-4: 4,005-4,775); hair inside 400.
- `arm_probe`: palms 0.9-2.2 cm under the bundle base and palms up >= 0.99 on all six, as PT13-4; `carry_pose_test` passes at its count.
- `match_status_test` passes at its count (778, or more if a REDO check gains a row).
- Full `node autobuild/verify.mjs` once, at the end, just before the final commit: every suite at its count, symmetry 190/190, bot match identical, network ok. (Tick budget 3v3: see the memory note; rerun perf_probe once if over and the sim diff is empty.)
- **Frames: ONE capture set at the end, at most one redo.** Into `autobuild/frames/pt14_4/`:
  - `turnaround.mjs --clip=idle@0.5` (all six), cropped with `tools/crop_frame.gd` to the neck: every collar a smooth round edge, no peak, no stray skin/cloth triangle.
  - `turnaround.mjs --members=mom --clip=idle@0.5` and `--clip=carry_idle@0.5`, front and side: shoulders and upper arms smooth, no twisted or sheared arm, bundle on both palms.
  - The REDO shots with `autobuild/frames/pt14_3/shoot.mjs` (copy it to `pt14_4/`): `pool_dive_land` (dad on the bed chest to knees), `pool_lap_a` (mom not in front of the dad), `kerb_sledge_3` (son seated over the board's middle).
  Describe in PROGRESS.md what each actually shows.

**Do NOT**
- Retune `CarryIK` or the carry clips; change the rig, skeleton or bone names; add clips.
- Change collision, sim, `content/` numbers, or the camera of the end shots.
- Shoot 20 m / 40 m lineups, sweeps or extra sets; more than one redo.
- Write a new test file; bot work.

## PT14-5 — Winners' jingle

**Approach**
1. Listen-check the current pair by features first: `godot/art/audio/music/jingle_winners.ogg` (Kenney `jingles_SAX07`, PT13-2) and `jingle_lose.ogg` (`jingles_PIZZI07`, falling semitones). Use `godot/tools/decode_audio.gd` / `audio_probe.gd` (whichever gives pitch over time) once each.
2. Shortlist at most 6 candidates from the Kenney Music Jingles pack already on disk (`autobuild/Incoming/kenney/music-jingles/`, CC0, sha256 in its SOURCE.txt): 1.2-3 s, brass/sax/steel, ending on a held major chord or a high "ta-da" stab. No download needed; only if none qualifies, fetch another CC0 jingle with `autobuild/fetch_url.mjs` and log its source.
3. Measure each candidate the same way: overall pitch direction (first vs last third), final note vs the start (should end higher), major third present in the final chord, brightness (spectral centroid) vs the loser jingle.
4. Pick the one that is clearly major, rising, bright, and short with a cocky final stab. Encode with `autobuild/encode_ogg.mjs` (if needed) over the same path `godot/art/audio/music/jingle_winners.ogg`, so `game_audio.gd`'s `win_scene` entry needs no code change. Keep -3 dB on the Music bus unless it is clearly louder than `lose`; then match their peak levels.
5. Update `ASSETS.md` (the row at about line 137), `CREDITS.md`, and write in PROGRESS.md the features of both jingles side by side and why the new one reads as a win.

**Already decided**
- Event and timing unchanged: `lose` as the losers' scene starts, `win_scene` at the cut (EndSequence.jingle_between). `jingle_win.ogg` (viewer-based fallback, PIZZI02) stays.
- Not a pizzicato jingle (same timbre as the loser one, no contrast). Log the pick as **REVIEW** (tone of sounds).

**Files likely touched**
- `godot/art/audio/music/jingle_winners.ogg` (+ `.import` refreshed by a headless --import)
- `ASSETS.md`, `CREDITS.md`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`
- `godot/game/audio/game_audio.gd` only if the dB must change.

**Done means**
- The new file is CC0, logged in ASSETS.md and CREDITS.md with source and sha256.
- PROGRESS.md gives measured features for both (key/third, direction, start vs end pitch, centroid, length).
- `match_status_test` jingle rows unchanged and passing.
- Full `node autobuild/verify.mjs` once at the end, healthy. No frames.

**Do NOT**
- Compose music in code, use paid/AI tools, or anything not CC0.
- Rename the file or change the end-sequence timeline; touch other sounds.
- Run more than the shortlist's measurements; no frames.

## PT14-6 — Receipt like a real one, different every match

**Approach**
1. Tally (presentation side, `godot/game/greybox/match_tally.gd`): in `observe`, when a bundle's holder goes from none to a member (it already tracks `_carrying` / `_last_holder`), record the **first** lift of each bundle per raid: `world.zone_at(bundle position)` at that tick, keyed by the lifting family. Strip a trailing `_a` / `_b` from the zone id for the room key (`bedroom_a` -> `bedroom`). Later re-pickups of the same bundle in that raid are not counted again. A lift outside any named room counts as `elsewhere`. Expose `lifts_by_room(team) -> Dictionary[StringName, int]` summed over raids. Counts of rescues and times busted already exist in `stats_of` (sum per family with `_sum_stat`).
2. Words: in `godot/content/words.cfg` add `room_<key>` names for every zone id the level has (Grep the zone ids in `godot/content/levels` / `build_house.gd`: bedroom, study, kitchen, cash_room, ...), e.g. `room_bedroom = master bedroom`, `room_elsewhere = the hallway`, and the line templates: `receipt_lift = Bundle lifted · %s`, `receipt_bail = Bail paid (rescues)`, `receipt_fines = Fines (times busted)`, `receipt_subtotal = SUBTOTAL`, `receipt_change = Change due: 0`, `receipt_cashier = Cashier: %s`, `receipt_number = No. %06d`.
3. Content: `godot/content/receipt_lines.cfg` gets a new `[charges]` section (12+ silly charges, e.g. "Dad's sunglasses tax", "Ladder rental (unreturned)") next to the existing `[lines]`, which become the sign-off lines again (update the file's header comment; it says "NOT SHOWN since PT8-3").
4. Rows (`ResultsPanel.receipt_rows`, `godot/game/greybox/results_panel.gd`): header (CASH GRAB, date line with `No. NNNNNN`), then one block per family in `order`: the family name in its colour, its room lines `Bundle lifted · <room> ×N` (largest first, at most 4, the rest summed into `elsewhere`), `Bail paid (rescues) ×R`, `Fines (times busted) ×B` (lines with 0 left out), `SUBTOTAL` = that family's banked total; a dashed rule; the one silly charge `×1`; bold `TOTAL · <family>` per family (same numbers as today's `MatchTally.total_banked`, which the captions also use); `Change due: 0`; `Cashier: <MVP name>` (`MatchTally.pick_mvp`); the WINNER stamp as today; the sign-off line last.
5. Picks: one `RandomNumberGenerator` seeded `match_seed ^ RECEIPT_MIX` (`MatchLink.match_seed`, PT14-1, in LobbyState so every machine has it; fall back to the title seed when 0). Draw in this fixed order: receipt number (1..999999), charge index, sign-off index. Pass the seed through `show_for` (its unused `_seed_value` parameter).
6. Printing (`print_steps`): keep the PT12-3 paper slide, count-ups, till bell and stamp; it now steps by rows, not raids: item lines 0.3 s apart counting 0.25 s (bell only on SUBTOTAL and TOTAL rows), TOTALs 0.8 s as today, then stamp, then the sign-off line fades with the cards. Whole print <= 7 s for a 4v4 three-raid match. `state_at` / `row_alphas` / `button_alpha` keep working off the step list.
7. Fit at 1600x900: the receipt column (520 px) must fit the worst case (two families x (4 rooms + elsewhere + bail + fines + subtotal) + header + totals + footer); if not, shrink the item font one step, not the TOTAL / stamp.
8. Update `capture_raids` (the `--capture-screen=results` sample when the tally is empty) to also give sample room lifts, rescues and busts so the capture shows a full receipt.
9. Table tests in `godot/tests/match_status_test.gd` (the receipt rows are tested there today; no new file): rows from a hand-made tally (room order, cap at 4 + elsewhere, zero lines dropped, SUBTOTAL/TOTAL = total_banked), the same seed gives the same number/charge/sign-off and two seeds differ, and the step list ends <= 7 s.

**Already decided**
- PLAN's PT14-6 unfreezes the receipt (Playtest 13 froze it until the multiplayer playtest; Playtest 14 asked for this). Note it in the DECISIONS log row.
- Lifts counted once per bundle per raid at its first pickup, room by zone at pickup; room names in `words.cfg`. Log as plain.
- Layout (blocks per family, SUBTOTAL = banked, TOTAL rows as today, the charge after the blocks, stamp then sign-off) — log as **REVIEW** (replaces PT12-3's per-raid lines).
- Seed: the match seed, fixed draw order. Log as plain.
- Per-raid lines are dropped from the receipt (the raid scores remain on the stats cards / captions as today).

**Files likely touched**
- `godot/game/greybox/match_tally.gd`, `godot/game/greybox/results_panel.gd`, `godot/game/greybox/greybox_main.gd` (passing the seed into `show_for`)
- `godot/content/words.cfg`, `godot/content/receipt_lines.cfg`
- `godot/tests/match_status_test.gd`
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`, `HOW_TO_PLAY.md` (if it describes receipt_lines.cfg)

**Done means**
- `match_status_test` passes with the new receipt rows (count ratcheted up in the baseline).
- Host and guest would print the same receipt: everything comes from the confirmed-tick tally and the match seed (no local clock except the existing date line).
- Full `node autobuild/verify.mjs` once at the end: every suite at its count, symmetry 190/190, bot match identical (the tally is presentation, so the sim digests must not move), network ok.
- **Frames: ONE capture set at the end, at most one redo.** `--capture-screen=results` at 1600x900: (1) the finished receipt: header with receipt number, both family blocks with room lines, bail and fines, SUBTOTALs, the silly charge, TOTALs, Change due: 0, Cashier, the WINNER stamp, the sign-off line, all inside the paper, nothing clipped or overlapping the stats cards; (2) one mid-print frame with `--capture-results-at=<about half the print>`: paper partly printed, later rows hidden, a count-up mid-way. Describe what each actually shows.

**Do NOT**
- Write anything into the sim or add sim state for rooms (presentation reads `world.zone_at` only).
- Change the end sequence, captions' close/easy maths (`total_banked`), MVP weights or awards.
- Use `randi()` / the system clock for the picks; add a new test file; shoot more than the two frames plus one redo.
