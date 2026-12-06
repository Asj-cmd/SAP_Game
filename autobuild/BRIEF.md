# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT10-6 — Rug flicker

**Approach**
1. Rugs and mats are drawn by `FurnitureDresser._rug` (`game/art/furniture_dresser.gd` ~l.284). They are placed
   from `level.level.props`: models `rug/N`, `doormat`, and `rug` with variant `family`. Today the layers sit
   this high above the prop base:
   - border box: 0.2 to 1.2;
   - field: 0.4 to 1.6;
   - family stripe: 0.7 to 1.9.
   
   So the bottoms are 2 to 7 mm over the base, and the base may sit below the top of the drawn floor.
2. Find the drawn floor top under each rug. It is the shell floor (`ShellBuilder`, when `theme.shell`) or the
   FloorTint patch (`ShellBuilder.floor_mesh(..., PATCH_THICKNESS)`, greybox_main ~l.3354). Check for any
   contact-shadow quad (`ContactShadows`) near the floor too. Measure the rug's gap from THAT top, not from the slab.
3. Lift every rug layer so that:
   - its bottom is at least `RUG_GAP` = 1.5 above the drawn floor top;
   - its top is at least 0.6 above the layer under it;
   - no two faces are coplanar.
   
   Keep the total height under ~3.5 so the rug still reads flat.
4. Put the layer heights in one static, for example `FurnitureDresser.rug_layers(variant) -> Array` of
   [bottom, top], used by both `_rug` and the test.
5. Add rows to an existing suite listing every rug and mat prop in both houses, each with its id, floor top,
   lowest layer bottom and gap. Every gap ≥ 1.5.
6. Only if a frame still shows flicker after the lift, try a depth offset on the rug material. Lifting comes first.

**Already decided**
- Fix it by lifting the drawn rug's geometry only. Art never feeds collision: rug props stay non-blocking, and
  the walkable surface, the zones and `house.tres` collision are untouched. Log the gap value in DECISIONS.md
  (not REVIEW).
- Doormats count as rugs. Kenney `rug.source.json` / `doormat.source.json` only matter if a theme draws them.
  Check `default_theme.tres`, and lift those too if they are used.

**Files likely touched**
- `godot/game/art/furniture_dresser.gd`
- `godot/game/art/shell_builder.gd` and `godot/game/greybox/floor_tint.gd`, probably read only, to find the floor top
- Test: `godot/tests/greybox_level_test.gd` (add rows, no new file)

**Done means**
- The rug-gap rows pass for every rug and mat in both houses. Raise the pin.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing. All gates healthy, and render draws
  no higher than 428 / 379 / 330.
- **Frames (ONE set, at the end):**
  - What: the `room_*` views in `autobuild/views.json` for the rooms that have rugs, in both houses
    (`node autobuild/verify.mjs --frames-only --views=room_` covers all 16). Add one low chase view across a
    rug, for example `cam_kitchen_look_down`.
  - Each frame must show:
    - the rugs solid, flat and an even colour, sitting on the floor;
    - no stripes or speckles of floor showing through;
    - no visible float or gap under them;
    - no shadow showing through.
  - Open the frames with Read and describe what you see in PROGRESS.md. At most ONE redo.

**Do NOT**
- Do NOT touch collision, the props' boxes in `build_house.gd`, or `house.tres`, and do not re-bake.
- Do NOT restyle the rugs (colours, sizes, new rugs) or change how the floors look. Fix only the flicker.
- No sweeps or probes, no new test files, no bot or sim work.
