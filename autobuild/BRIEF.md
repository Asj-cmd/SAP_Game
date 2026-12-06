# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

(PT10-6 frames checked by the planner 2026-12-06: kitchen runner, house A front hall rug and doormat,
house B study rug are solid with crisp edges, no speckle or float. No REDO.)

## PT10-10 — Improve the current characters

**Approach**
1. Look first, cheaply: open the existing `autobuild/slice/characters_compare.png` (CURRENT column) and the
   latest family lineup / turnaround frames already in `autobuild/slice/` with Read. Do not shoot new ones yet.
   List per member what clips or reads badly (daughter bag straps through the chest, mom's dress breaking,
   mohawk, carry hands).
2. Accessories are generated in `godot/tools/rerig_character.gd` (`--accessory=backpack|apron|headband`,
   hair `--hair=...`), driven per body by `autobuild/rerig_family.mjs`. Fix the straps by placing them on the
   body's surface plus an offset measured from the rest mesh (not a fixed radius), weighted to the
   chest/shoulder bones the torso uses, so they ride the skin in every clip.
3. Mom's dress (`figure_lp_dress`, from `Female_Dress.fbx`): find where it breaks (skinning across the
   legs in walk/jog, or the apron fighting the skirt). Fix in the rerig step (weights or a smoothed skirt
   ring), not by hiding it.
4. Mohawk (both boys, `_crest_at` / the `mohawk` branch): short, chunky, a little messy: a few tufts of
   uneven height and tilt along the ridge instead of one smooth strip, still under the sweatband.
5. Carry pose (`godot/tools/build_figure_anims.gd`, `carry` / `carry_crouch` targets near line 315 and
   `_carry_hand_aim`): both palms up under the bundle, fingers/hands closed round its sides, elbows a bit out,
   so the bundle (drawn by `_hold_carried` in `greybox_main.gd`) sits ON the hands. Rebuild
   `art/characters/figure_anims.res`.
6. Then refine per member (silhouette, proportions, painted regions) through the theme
   (`godot/art/theme/default_theme.tres`, `figure_bone_scales`, outfit colours) and the rerig args; elder/
   younger variants get the same change.
7. If hair shapes change, update `MatchHud.HEAD_SHAPES` in `godot/game/greybox/match_hud.gd` to match.
8. Rebake with `node autobuild/rerig_family.mjs`, then a headless `--import` BEFORE any capture (the old
   mesh is drawn until then). Commit the regenerated gltf/bin.
9. Write per member in `PROGRESS.md` what changed.

**Already decided**
- Keep the current bodies, rig, animation set and the deadpan tone (D2): blank faces, plain painted shapes
  in the figure material, colours from the theme. No Quaternius Ultimate Modular / Kenney swap (pick 2026-12-06).
- Accessories stay one per member (dad glasses + mustache, mom apron + bob, boys sweatband, girls backpack).
- Budgets: body ≤ 5,000 triangles, hair ≤ 400 (STYLE.md). No outline (PT8-1), no MSAA.
- Carried bundle position (`CARRY_GAP`) may move a few cm to meet the hands; it is presentation only.
- Log as REVIEW in `DECISIONS.md`: the new mohawk shape, the carry hand pose, any proportion change per member.

**Files likely touched**
- `godot/tools/rerig_character.gd`, `autobuild/rerig_family.mjs`
- `godot/tools/build_figure_anims.gd`, `godot/art/characters/figure_anims.res`
- `godot/art/characters/figure_lp_*.gltf` / `*0.bin` (regenerated)
- `godot/art/theme/default_theme.tres`, maybe `godot/game/art/art_theme.gd`
- `godot/game/greybox/match_hud.gd` (only if hair changes), `godot/game/greybox/greybox_main.gd` (`_hold_carried`, only if needed)
- `STYLE.md` (figure section numbers), `DECISIONS.md`, `PROGRESS.md`

**Done means**
- Every suite at its pinned count (no sim change expected); full `node autobuild/verify.mjs` ONCE at the end,
  just before committing: green, symmetry 190/190, bot match identical to the last run.
- Each figure ≤ 5,000 triangles, hair ≤ 400 (print counts from the rerig output into PROGRESS.md).
- **Frames: ONE set at the end**, after `--import`: (a) the family lineup, `node autobuild/family_lineup.mjs`
  (front/side/back plus 20 m and 40 m), must show no strap through a chest, mom's dress whole, a mohawk that
  reads as short messy hair, each member told apart at 20 m and 40 m; (b) one carry close-up via the pilot
  (`--pilot=carry` with `--capture-follow=on:grab:me,...`, see `godot/CLAUDE.md`), must show both hands
  under the bundle, bundle resting on them. Open each with Read and describe it. **At most one redo.**

**Do NOT**
- Switch to or borrow from the PT10-9 candidate packs; add faces, eyes or an outline.
- Touch the sim body (radius, height 180, headroom) or collision; change bot logic or balance.
- Shoot turnaround / anim sheets / team-tell sweeps beyond the one set; add test files.
- Start on the end sequence (PT10-11).

## PT10-11 — Ending redo

**Approach**
1. Read `godot/game/greybox/end_sequence.gd` (timing, shots, captions, `_input` skip) and
   `godot/game/greybox/end_set.gd` (props, roles, spots); GreyBoxMain stands the drawn-only figures there.
2. Move the LOSERS' set from their back lawn to the front: the family sits on the street kerb in front of
   their own house (kerb/pavement from `ExteriorBuilder`, `exterior_builder.gd` ~506-517; `STREET_EXIT`,
   `PAVEMENT_WIDTH`), with their belongings beside them (Kenney cardboard boxes, a lamp/chair/plant from the
   imported kit, the shopping cart) and a **SOLD** sign on a post in their front lawn, readable in shot 1.
   Camera stands on the road looking at the kerb and the house behind them.
3. WINNERS stay by their pool on the back lawn. Cash piles sit on the paving/lawn and on the pool rim TOP,
   never intersecting the rim boxes or the water; the cash rain lands outside the water or stops on
   the rim. Compute pile spots from the rim box extents.
4. Replace primitive props where a CC0 model exists (Kenney Furniture Kit / other Kenney CC0 packs via
   `autobuild/fetch_kenney.mjs` + `tools/import_asset.gd`); log each in `ASSETS.md`. One look: theme
   materials, no pack textures.
5. Figures: the PT10-10 bodies, the real animated clips (sit on the kerb = the `sit` clip PT7-5 baked, or
   crouch_idle if it tips over again).
6. Skip: change `SKIP_AFTER` 0.5 → 3.0 and accept ONLY Space (`KEY_SPACE`, plus keep joypad A if trivial);
   other keys/mouse are swallowed but do not skip.
7. Captions unchanged in content (PT6-11/PT7-5 placement). Update the header comment and HOW_TO_PLAY if it
   mentions skipping.

**Already decided**
- Loser set: front kerb, SOLD sign (replaces FOR SALE; text through the existing `for_sale` parameter /
  words, so it can be changed in data). Keep the 10 s length and the 4 s split.
- Bin fire and cash rain stay (D2's end-sequence exception); no particles, no light.
- Skip: Space only, after 3 s. Log as REVIEW in `DECISIONS.md`: the kerb set, the SOLD sign, the skip rule.
- Presentation only: nothing in `sim/`, LevelDef, collision or network.

**Files likely touched**
- `godot/game/greybox/end_set.gd`, `godot/game/greybox/end_sequence.gd`
- `godot/game/greybox/greybox_main.gd` (where the sets are placed / figures stood)
- `godot/art/props/kenney/*` (new imports, with `.source.json`), `ASSETS.md`, `CREDITS.md` if needed
- `godot/content/words.cfg` / `game/ui/words.gd` if the sign text lives there (check)
- `DECISIONS.md`, `PROGRESS.md`, `HOW_TO_PLAY.md`

**Done means**
- `match_status_test` and `family_names_test` still at their pins (captions unchanged). No new test file;
  if a skip-rule helper is pure, one row in an existing table is fine.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: green, numbers unchanged.
- **Frames: ONE set at the end** through the capture path (`--capture --capture-screen=end --capture-end-view=lose|win
  --capture-end-at=` s, see `greybox_main.gd` ~822): shot 1 at ~2 s (losers on the kerb, belongings,
  SOLD sign readable, house behind) and shot 2 at ~7 s (winners by the pool, cash on the rim top, no bundle
  sunk into the rim or water). Open each with Read and describe what is actually there. **At most one redo.**

**Do NOT**
- Rework captions, the results panel or the receipt; change the sequence length.
- Touch `sim/`, collision, the street/exterior builder geometry itself, or bot logic.
- Copy another game's ending; add particles, lights or cartoon VFX beyond D2's exception.
- Re-tune figures (that is PT10-10); run sweeps or extra capture sets.
