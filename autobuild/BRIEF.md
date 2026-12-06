# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

(PT10-6 frames checked by the planner 2026-12-06: kitchen runner, house A front hall rug and doormat,
house B study rug are solid with crisp edges, no speckle or float. No REDO.)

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
