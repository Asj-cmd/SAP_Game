# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT6-12 — Characters

**Approach**
1. Read STYLE §2 (figures, P2-6 hair) and `godot/game/art/art_theme.gd` around the outfit / `hair` palette (lines ~430–540). Then read `godot/tools/rerig_character.gd` (`--hair=` styles, `_build_hair`, `PAINT`) and `autobuild/rerig_family.mjs` (per-body `args`: mom = `--hair=beehive` today).
2. **Mom's hair:** add a `bob` style to `_build_hair`. It is a short, chin-length helmet: blunt straight bangs across the brow, the sides at chin height, and the crown at the back raised into 4–6 stacked spiky wedges. Blond highlights are a second paint region `hair_hi`, a few streaks painted on top. Switch mom's line in `rerig_family.mjs` from `--hair=beehive` to `--hair=bob`, re-run it for mom only (`--only=dress`), and import.
3. **Accessories** are plain painted shapes added by `rerig_character.gd`, the same way as hair: geometry weighted to one bone, painted with a new region, coloured from the theme. One new flag, `--accessory=glasses_mustache|apron|cap_back|backpack`:
   - **Dad:** thick rectangular glasses frames on the blank face (a frame ring plus a bridge; no lenses, no eyes behind), and a broad push-broom mustache under them (Head bone).
   - **Mom:** an apron on the front of the dress (a thin shell offset from the torso / skirt front, Spine/Hips bones, with a neck strap).
   - **Sons:** a cap worn backwards (a dome plus a brim pointing back, Head bone). The younger son gets a headband instead if the cap fights his mohawk.
   - **Daughters:** a small backpack (a rounded box on the back, two straps, Spine2 bone).
   - The same accessory for the elder and younger variants of a role.
4. Theme: add colours for `glasses`, `mustache`, `apron`, `cap`, `backpack` and `hair_hi` in `art_theme.gd` defaults and `default_theme.tres`. The apron, cap and backpack are tinted toward the family colour scheme, the way outfits are (D3). Glasses and mustache are near-black / dark brown and the same for both families.
5. **Outline:** new `godot/game/art/figure_outline.gdshader`, an inverted hull. Set it as the `next_pass` of the per-body figure material in `dress_whole`:
   - `cull_front`, `unshaded`, vertices pushed out along NORMAL.
   - Width scaled by view distance and clamped: about 0.6 cm at 3 m, up to 2.5 cm at 40 m.
   - Colour a dark warm charcoal, per family a slight tint, from the theme `figure_outline_colour` / `figure_outline_width`.
   - Check that the P0-6 fade copies (`_fade_material` in `greybox_main.gd`) either fade the outline too or drop it while faded. No black shell over a faded body.
   - Turn the outline off in the theme with width 0.
6. Re-bake / re-rig through the existing node tools (`node autobuild/rerig_family.mjs --only=...`, then import). Commit the regenerated `.gltf` / `.bin` and any new `.uid`.
7. Update STYLE §1 and §2 (outline and accessories) and D2 in `DECISIONS.md` (outline on figures only, never on the house; accessories allowed, faces still blank).

**Already decided**
- Figures only get the outline; the house, props and cash do not. REVIEW (it overrides D2's "no toon outlines" and STYLE §1 line 20 for figures only; write that into both).
- The outline is a material `next_pass` (one extra draw per figure surface), not a post-process edge pass. Post-process costs a full-screen pass on the GT 730M.
- Accessory and hair geometry is painted vertex colour in the one figure material: no new materials, no textures. Each body stays ≤ 6k triangles (STYLE budget). Print the triangle count from the rerig log.
- Mom's bob is short enough that her drawn box stays under 180. The hair box is excluded from the height anyway (`_box_without_hair` logic). Make sure `hair_hi` counts as hair there.
- Accessories never change the sim body, height, collision or the animation set.
- Colours, the outline on/off switch and the width live in the theme. REVIEW for the look: log one REVIEW line covering the bob, the accessories and the outline.

**Files likely touched**
- `godot/tools/rerig_character.gd`
- `autobuild/rerig_family.mjs`
- `godot/art/characters/figure_lp_*.gltf` / `*0.bin` (regenerated)
- `godot/game/art/art_theme.gd`
- `godot/art/theme/default_theme.tres`
- `godot/game/art/figure_outline.gdshader` (new) + `.uid`
- `godot/game/greybox/greybox_main.gd` (fade copies)
- `STYLE.md`, `DECISIONS.md`, `ASSETS.md` (if any new source), `PROGRESS.md`

**Done means**
- Each body ≤ 6k triangles (rerig log). Every suite at its pin.
- The full `node autobuild/verify.mjs` run ONCE at the end, just before committing: healthy, including the render gates: approach ≤ 1000 draws (416 now), railing and kitchen within their `render_budget.json` numbers.
- **One capture set** at the end: `node autobuild/family_teams.mjs` (both families side by side in their outfits at 9 m / 20 m / 40 m). Open the sheets with Read and say in PROGRESS:
  - At 9 m: dad's glasses and mustache, mom's bob with bangs and blond streaks (no tall column), mom's apron, the backwards cap, the backpack.
  - At 20 m: every member still tells apart and the outline reads as a thin line, not a cartoon stroke.
  - At 40 m: the outline does not swallow a small figure, and the two families still read by colour.
  - At most one redo of the set.

**Do NOT**
- Add eyes, mouths, noses or any face detail (the glasses are frames on a blank face).
- Outline the house or props, or add a full-screen edge shader.
- Change heights, proportions (STYLE §2.2), collision, the sim or the animation set.
- Copy another game's characters or a named person.
- Do bot or balance work, sweeps, or new test files.
- Re-bake bodies whose looks are not changing beyond what the accessory needs.

## PT6-13 — House dressing 2

**Approach**
1. Read STYLE §3.2 (rooms, "As built in P3-3") and §3.3, and the budgets (dressing ≤ 40k triangles and ≤ 60 draw calls a room). Then read `godot/tools/build_house.gd` `_furnish()` (line ~339) and `_decor()`, and `godot/game/art/furniture_dresser.gd`. Furniture is merged per 1200-unit cell (`MERGE_CELL`, P3-6), which keeps draw calls down.
2. Fetch the Kenney Furniture Kit (CC0, `autobuild/fetch_kenney.mjs`) pieces you need and import each through `tools/import_asset.gd`, the way the existing `art/props/kenney/*.glb` were (one `.source.json` each). Candidates: more plants (potted, large floor plant), round and rectangular rugs, books, a floor lamp, a radio, a trash can, pillows, a bathroom-free set.
3. Build from primitives in `FurnitureDresser`, following the same pattern as `_safe` / pen, the pieces Kenney lacks:
   - **Wall art:** a thin frame box plus a canvas quad with a flat colour block or simple stripes from the theme.
   - **Curtains:** two hanging panels with a few vertical folds as a zig-zag strip, either side of each window, plus a rod.
   - **Shelves:** a wall shelf board with books (boxes) on it.
4. Add `_decor` calls in `_furnish()` for EVERY room, both floors: jail/laundry, front hall, kitchen, back hall, both landings, study, bedroom. Aim for 4–8 dressing pieces per room: at least one wall art or shelf per room, curtains on every window, a rug in every carpeted or boarded room, and one plant or clutter group per room.
5. Wall pieces sit flush to a wall above 130 or are flat. No dressing piece may hide the safe, a cash marker, the jail pen or a doorway (STYLE §3.4).
6. **Cash rooms:** give the study and the bedroom the SAME richer look, a "family vault" treatment:
   - a rug in the family colour under the safe's area (not covering the cash markers),
   - a framed family-colour banner or art over the safe,
   - curtains in the family colour,
   - a wall stripe or wainscot band in the family colour.
   The family colour comes from the theme per house: `furniture_dresser` gets the family the room belongs to, the way yard props do (`placement.family` / `theme.yard_kind`).
7. Re-bake through `bake_blockout_headless` (the existing flow after `build_house.gd` changes). Dressing goes to `LevelDef.props` only, never to blockers or zones. Confirm with the symmetry gate and a collision diff: the blocker count is unchanged.
8. Mirroring comes free: both houses are the same house turned. Check the props of house B come out turned, as today.
9. Update STYLE §3.2 "As built" with a short paragraph, and log in `ASSETS.md`.

**Already decided**
- Dressing is presentation only, with no blocker. Use `_decor` (or a new `_decor_box` for fitted wall pieces with `fit = true` and NO `_furniture.append`). Never `_piece` / `_run`.
- The cash-room family colour is used for the rug, curtains, the art over the safe and the wall band. Both cash rooms in a house get it, and each house gets its own family's colour. The floor carpet stays the shared beige from PT6-6. REVIEW.
- Wall art is abstract: colour fields, stripes or a simple landscape silhouette. No copied paintings and no text.
- Curtains are static, with no cloth sim and no animation.
- If a room goes over 60 dressing draws, fold small items into the merged cell mesh (they already merge) or cut items. Prefer fewer, well-placed pieces (DECISIONS: one coherent look over more content).

**Files likely touched**
- `godot/tools/build_house.gd` (`_furnish`, maybe `_decor_box`)
- `godot/game/art/furniture_dresser.gd`
- `godot/game/art/art_theme.gd` + `godot/art/theme/default_theme.tres` (`furniture_models` ids, colours)
- `godot/content/levels/*.tres` (re-baked level)
- `godot/art/props/kenney/*.glb` / `.source.json` (new pieces)
- `ASSETS.md`, `STYLE.md`, `DECISIONS.md`, `PROGRESS.md`

**Done means**
- Blocker count and zones unchanged (diff the baked level). Symmetry 190/190 or as pinned.
- The full `node autobuild/verify.mjs` run ONCE at the end, just before committing: healthy, including the render gates (approach / railing / kitchen draws and triangles within `render_budget.json`).
- **One capture set** at the end: `node autobuild/verify.mjs --frames-only --views=room_a_,room_b_` (the 16 room views). Open each and write in PROGRESS what dressing each room shows. Every room must show:
  - wall art or a shelf,
  - curtains at its windows,
  - a rug or mat,
  - one plant or clutter group.
  Both studies and both bedrooms must show the family-colour treatment: green in house A, terracotta in house B, the same layout turned. The safe, the cash and the pen must still be plainly visible. At most one redo of the set.

**Do NOT**
- Feed collision, zones, cash markers or tuning, or move existing furniture.
- Add lamps or lights (`interior_lamps` stays off, P1-4 cost).
- Use paid, non-CC0 or AI assets, or copy another game's interiors.
- Put dressing in front of doorways, the safe or the pen.
- Do bot or balance work, sweeps, or a new test file.
- Restyle floors or walls beyond the cash-room wall band.
