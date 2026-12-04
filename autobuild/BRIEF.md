# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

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
