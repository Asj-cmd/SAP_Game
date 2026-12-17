# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-17: top PROGRESS entry is PT18-1 (not a PT18 picture task), so no frames judged and
no REDO. Briefed PT18-2, PT18-3, PT18-4. Earlier planner notes are in git history. -->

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
