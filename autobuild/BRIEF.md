# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-17: top PROGRESS entry is PT18-1 (not a PT18 picture task), so no frames judged and
no REDO. Briefed PT18-2, PT18-3, PT18-4. Earlier planner notes are in git history. -->

## PT18-2 — Automated clipping audit

**Approach**
1. Write `godot/tools/clip_audit.gd` (a headless `SceneTree` tool like `tools/end_pose_probe.gd`, run with
   `node autobuild/run_tool.mjs clip_audit`), and `autobuild/clip_audit.mjs` that runs it, parses its lines
   and exits non-zero on any finding. Output: one line per finding, `CLIP <check> <file or node> <x,y,z> <what> hit <what>`,
   then a `CLIP_SUMMARY` line with counts per check.
2. **Props**: build the house as the game does (the baked `content/levels/house.tres` plus
   `FurnitureDresser.build`), take each placed prop's drawn AABB (from its mesh AABBs, not MultiMesh transforms,
   which headless cannot read back) and check: inside the room, not into walls/floor/ceiling past a 1 cm
   tolerance, not into another prop, resting on a floor or top (nothing floats > 1 cm), and every blocking
   prop has its blocker box from `build_house.gd`'s table (rugs and wall dressing exempt).
3. **Characters**: CPU-skin each member (slots 0-3, as `end_pose_probe.gd` does) in every clip of
   `art/characters/figure_anims.json` at ~10 samples per clip; sweep the posed box against the collision boxes
   (`content/collision/world_collision_def.gd`) at sample stances next to walls, door frames, under shelves
   and on climbable props (headroom). Report only drawn-mesh penetration deeper than 2 cm.
4. **Thrown bundles**: replay throws (several aims from stances near doors and walls) through the sim's own
   flight (`sim/systems/carry_system.gd` `_advance_flight`) and sweep the DRAWN bundle box along each tick's
   segment; the sim treats the bundle as a point, so a drawn half-size can poke through a wall edge.
5. **Lineup and ending**: build `FamilyLineup` and each `EndSet` with its cast; sample at 10 Hz over the whole
   scene; check body vs body, body vs held prop (cup, tag, piggy bank, fan), prop vs set pieces.
6. **Green strings in doorways**: find what draws them (likely lawn showing through a seam between a door frame
   and the wall or floor slab, as the PT4-1 stair gap was; look in `game/art/shell_builder.gd`), measure the
   seam gaps in every doorway in both houses and report any > 0.
7. Fix every finding (art placement first). Re-run until `CLIP_SUMMARY` is 0, or list the leftovers in
   PROGRESS.md with why. Time the run: if under ~60 s add it to `verify.mjs` (full run only, not `--quick`),
   else leave it as its own command like the PT16-7 network test and write the last result in PROGRESS.md.

**Already decided**
- Tolerances: 1 cm for props, 2 cm for skinned bodies (skinning and decimation noise). Log in DECISIONS.
- The audit is a tool, not a test file; no new `tests/*_test.gd`.
- Fixes move or resize DRAWN things. If a bundle fix needs the sim (a drawn-size margin in the flight sweep),
  that changes the bot match: log it as REVIEW in DECISIONS, and expect the bot-match numbers to move once.
- The ending/lineup parts of the audit must also run on PT18-3, PT18-4 and PT18-5's results later: give
  the tool `--only=props,bodies,bundles,ending,lineup,doors` so those tasks can run just their part.

**Files likely touched**
- `godot/tools/clip_audit.gd` (new), `autobuild/clip_audit.mjs` (new)
- `godot/tools/build_house.gd`, `godot/game/art/furniture_dresser.gd`, `godot/game/art/shell_builder.gd` (fixes)
- `godot/game/match/end_set.gd`, `godot/game/match/end_flow.gd`, `godot/game/match/family_lineup.gd` (fixes)
- `godot/sim/systems/carry_system.gd` (only if the bundle sweep needs it)
- `autobuild/verify.mjs` (if fast enough), `PROGRESS.md`, `DECISIONS.md`

**Done means**
- `node autobuild/clip_audit.mjs` exits 0 (or every leftover is listed in PROGRESS.md with its reason).
- After a fix that rebakes the house: `match_level_test` blockers/zones unchanged unless the fix needs it;
  symmetry probe 190/190.
- Full `node autobuild/verify.mjs` once at the end, healthy. No frames.

**Do NOT**
- Capture frames, sheets or sweeps (not a picture task).
- Use Godot physics bodies or the editor; read the project's own collision boxes and meshes.
- Retune bots, rooms or furniture choices; only move what clips.
- Run the clip audit in `--quick`.
- Remember: a tool script error never quits (memory: scratch tools hang); give `run_tool` a timeout.

## PT18-3 — Losers' ending scene fixes

**Approach**
1. Read `autobuild/ENDING_STORYBOARD.md` and the losers' roles: `noodle_sob` (dad, slot 0), `yard_sale`,
   `piggy_shake`, `toast_noodle` in `game/match/end_set.gd`; what each holds is attached in
   `game/match/end_flow.gd` `_cast_end_figure` (about line 411).
2. **Sign**: the "DAD - OFFERS" tag is `_end_attach_front(cast, &"spine_01", ...)` (about line 424): it rides
   the belly and passes through the thighs when he sits bent. Hang it on a string from his neck: attach it to
   the `neck_01` (or upper spine) bone, front of the chest, a thin dark string (two thin boxes in a V from the
   card's top corners to the neck) and the card hanging below the collarbones, clear of the thighs in every
   frame of `noodle_sob`.
3. **Crying**: replace the face-rubbing with a clear sob in `tools/build_figure_anims.gd` (`noodle_sob`, about
   line 106 and the `sob` / `sob_up` poses about line 537): head bowed, right hand pressed over the eyes, LEFT
   hand holding the cup in his lap, shoulders heaving in two quick jerks then a pause (not a steady rub).
   Rebuild the anims as that tool does.
4. **Tear drops**: small pale-blue teardrop meshes falling from under his right hand to the ground, each a pure
   function of scene time (like EndSet's flyers), a few at a time, from `end_set.gd`.
5. **Cup**: move the noodle cup from the box (`sob_cup_at`, about line 420 of end_flow) into his left palm,
   riding `hand_l` with `_end_attach_at`, its base on the palm.
6. **Piggy bank**: whoever holds it (`piggy_shake`), the palms touch its sides; size the grip from the bank's
   width (`PIGGY_LENGTH`) so no palm vertex is inside the body. If the playtest meant the dad (Kid Swap or a
   small team), check `roles_for` at 2v2/3v3 too.
7. **Everyone visible**: check each losers' shot in `end_sequence.gd` frames every losing member whole (no one
   cut by the frame, hidden behind a prop or another body); move cameras or spots if not.
8. Run `clip_audit` on the ending only, update `ENDING_STORYBOARD.md`, then the picture set.

**Already decided**
- Tear drops are allowed in the end sequence only, no particles: a D2 amendment, log REVIEW in DECISIONS.
- The sob reads as: head down, one hand over the eyes, shoulders heaving; no visible face, still blank (D2).
- The sign card keeps its text, font and width (`END_TAG_WIDTH` 36).

**Files likely touched**
- `godot/game/match/end_flow.gd`, `godot/game/match/end_set.gd`, `godot/game/match/end_sequence.gd`
- `godot/tools/build_figure_anims.gd`, `godot/art/characters/figure_anims.json` (rebuilt)
- `autobuild/ENDING_STORYBOARD.md`, `godot/tests/match_status_test.gd` (only if an ending row there pins
  the cup or tag spot), `DECISIONS.md`, `PROGRESS.md`

**Done means**
- `clip_audit --only=ending` (from PT18-2) reports nothing for the losers' set.
- `match_status_test` passes at its count (or the new count, logged).
- **One capture set at the end**: the losers' shots as the player sees them (L-A, L-B, and the newspaper's
  Classifieds photo), at 4v4 and 2v2: dad sitting with the tag hanging from his neck on a string (in front of
  his chest, not through his legs), the cup in his left hand, his right hand over his eyes, tear drops visible;
  the piggy bank held between two palms with no hand through it; every losing member whole and recognisable.
  Open each with Read and write what it actually shows in PROGRESS.md. At most **two redo rounds**. Final
  pictures in `autobuild/slice/pt18/PT18-3/`, listed in PROGRESS.md.
- Full `node autobuild/verify.mjs` once at the end, healthy.

**Do NOT**
- Touch the winners' set (PT18-4) or the lineup (PT18-5).
- Add faces, eyes or a mouth; add particles, toon effects or confetti.
- Change match rules, the sim or the results panel.

## PT18-4 — Winners' ending scene redo

**Approach**
1. Read the winners' roles in `game/match/end_set.gd`: `money_angel` (dad), `fan_dance` (mom), `tub_lounge`
   (daughter), `blower_fence` (son), and `PHOTO_ROLE` / `PHOTO_SPOTS` (about line 57).
2. **Remove the leaf blower everywhere**: `blower_fence`, `BLOWER_*` constants, `cash_cannon`, `blower_muzzle`,
   the `blower` colours, its flyer plan (about line 839), the attach in `end_flow.gd` (about line 463), its
   sound (grep the end sequence's sound events and `game/audio/`), its rows in
   `tests/match_status_test.gd` (about lines 1895 and 2014), its storyboard lines and `content/end_captions.cfg`.
3. **Make it rain**: a new role `make_rain` for the son: standing, a stack of notes in his left hand, his right
   hand flicking single notes up and out in a steady rhythm. New clip in `tools/build_figure_anims.gd`. Each
   note is a thin card that leaves the right palm, rises a little and flutters down (spin + sway), a pure
   function of scene time, reusing the flyer pattern; they land on open lawn as the blower's did.
4. **Tub**: the daughter fully visible in the gold tub: raise her (or lower the cash fill, `TUB_FILL`), recline
   less (`TUB_RECLINE`), so head, arms and shoulders show above the rim from W-B's camera, and turn the tub so
   the camera sees her side or front.
5. **Dad's bling**: gold chains (two loops of small gold boxes on the chest, riding `neck_01`/`spine_03`), big
   sunglasses (a larger `EndSet.sunglasses` for him), a gold watch on his left wrist (`hand_l`). Use the set's
   `gold` colour. On him in every winners' shot including the photo.
6. **Photo**: a cash pyramid (bundles stacked in a pyramid, `pile_bundles`-style, behind or between them) and
   swagger poses: per slot one pose (arms crossed, fan held high, hands on hips, a lean on the pyramid), new
   partial arm poses in `build_figure_anims.gd`. The photo is also the newspaper's photo (`front_page.gd`), so
   check the page.
7. **Held cash colour**: the note fan duplicates the cash material to disable culling (`note_fan`, about line
   1060), and other held cash may do the same; make held notes and bundles use the SAME material object as
   every other bundle (`ArtTheme.current().cash`): build two-sided geometry (a back face with its own normal)
   instead of duplicating. Add one test row that the held fan's and held bundle's material is the shared one.
8. Run `clip_audit --only=ending`, update `ENDING_STORYBOARD.md`, then the picture set.

**Already decided**
- Bills thrown are single notes (cards with the note face), not bundles; still no particles: positions are
  pure functions of scene time (D2's end-sequence rule). Log the role swap and the bling as REVIEW.
- The pyramid is 4-3-2-1 layers of bundles, real bundle mesh and material.
- Dad keeps lying in `money_angel` in W-A; the chains, glasses and watch ride his bones there too.

**Files likely touched**
- `godot/game/match/end_set.gd`, `godot/game/match/end_flow.gd`, `godot/game/match/end_sequence.gd`
- `godot/game/match/front_page.gd` (only if the photo crop needs it)
- `godot/tools/build_figure_anims.gd`, `godot/art/characters/figure_anims.json`
- `godot/content/end_captions.cfg`, `godot/tests/match_status_test.gd`
- `autobuild/ENDING_STORYBOARD.md`, `godot/PLAYTEST.md`, `DECISIONS.md`, `PROGRESS.md`

**Done means**
- `grep -i blower` finds nothing in `godot/game`, `godot/tests`, `godot/content`, `godot/tools/build_figure_anims.gd`.
- `match_status_test` passes, count changed only by the removed blower rows and the new material row (logged).
- `clip_audit --only=ending` reports nothing for the winners' set.
- **One capture set at the end**: W-A, W-B, the PHOTO shot and the newspaper front page, at 4v4 and 2v2: the son
  throwing single bills that flutter down; the daughter's head, shoulders and arms clearly above the tub rim;
  the dad with gold chains, big sunglasses and a gold watch; the photo with a cash pyramid and every winner in a
  distinct swagger pose; held cash the same green as the bundles on the ground. Open each with Read, write what
  it actually shows in PROGRESS.md. At most **two redo rounds**. Final pictures in
  `autobuild/slice/pt18/PT18-4/`, listed in PROGRESS.md.
- Full `node autobuild/verify.mjs` once at the end, healthy.

**Do NOT**
- Touch the losers' set (PT18-3) or the lineup (PT18-5).
- Add confetti, particles, glows or toon effects; add faces.
- Copy another game's victory scenes or poses; keep the deadpan, straight-faced bodies.
- Tune the cash material's colour itself; only make the held cash share it.
