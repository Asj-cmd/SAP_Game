# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT10-4 — Standing on props

**Approach**
1. Read `CaptureSystem.capture` (sim/systems/capture_system.gd ~l.55-93). Today reach is the 3D distance from
   feet to feet (`_capture_range_squared`, house value 80 from `GreyboxLevel.build_tuning`), and the wall test
   `_reach_blocked` runs at both bodies' feet + `REACH_LIFT` (60). A body on the yard table or bin (top 120,
   `tools/build_house.gd` `_yard`) is ~144 away in 3D from a defender beside it, and the reach segment hits
   the table top. So it can never be seized.
2. Add one reach rule, a static `CaptureSystem.within_reach(world, captor_pos, target_pos) -> bool`. Use it in
   `capture`, in `contextual_verb` (same file) and in the bot's `_within` for DEFEND.
3. The rule: let `dy = abs(target.y - captor.y)`. If `dy <= tuning.capture_reach_up`, compare the FLAT (x/z)
   distance with `capture_range`; otherwise use the 3D distance, as today.
4. The wall test when `dy > 0`: run the segment at the HIGHER body's chest height (both ends at
   `max(y) + REACH_LIFT`, at each body's x/z). Then the prop's own top does not block, but walls (300 tall)
   still do. Equal heights: unchanged.
5. Bots: today a DEFEND task's destination is `other.position`. The stance nearest it is the prop top, which
   nothing reaches on foot, so the route comes back empty. Add a NavGraph helper, for example
   `foot_spot_near(world, point, reach)`: the on-foot stance (`_on_foot`) nearest the point on the flat, within
   `capture_range`. Break ties by nearest to the asker, then by lower index, as `zone_point` does, so the two
   houses stay twins. Use it for DEFEND when the target's own stance is not on foot.
6. Table tests, then the full verify once.

**Already decided**
- `capture_reach_up: float` goes in `TuningDef` with a default of 130, and the house's tuning uses 130 too: a
  120 top plus a margin, well short of a floor (300). It is data, not code. Log it in DECISIONS.md as REVIEW.
- Same rule for players and bots. Stance (Low catch), safe rooms, territory and the pen are unchanged.
- Stairs and steps also get the flat reach (dy < 130). Accept that, and say so in PROGRESS.md. The bot match
  may move; that is fine as long as the gates hold.
- The bot never jumps onto props (no new verb). It routes to the prop's side.

**Files likely touched**
- `godot/sim/systems/capture_system.gd`, `godot/content/tuning/tuning_def.gd`,
  `godot/game/greybox/greybox_level.gd` (`build_tuning`, only if the house value must be set there)
- `godot/sim/ai/bot_director.gd` (the DEFEND destination in `_candidates` ~l.324; `_act` / `_within` ~l.850),
  `godot/sim/ai/nav_graph.gd`
- `godot/game/greybox/local_player_input.gd` (~l.241: its `_nearest(..., capture_range)` must use the same reach)
- Tests: `godot/tests/capture_system_test.gd` and `godot/tests/bot_director_test.gd` (add rows, no new files)

**Done means**
- capture_system table rows, all in both houses (twins):
  - target on the yard table top, defender on the ground beside the long side: in reach, seized;
  - defender beside the far end: out of flat reach, not seized;
  - defender beside the table but behind a wall or fence: not seized;
  - dy just over `capture_reach_up`: the 3D rule applies, not seized.
  
  Raise the pins.
- bot_director row: a DEFEND on a target on the table gets a non-empty route. The route ends on the ground,
  within `capture_range` (flat) of the target, in both houses.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing. It must show:
  - every suite at its pin;
  - symmetry 190/190;
  - bot match 3v3 and 1v1 within their stall budgets;
  - tick budget ≤5 at 1v1 and at 3v3;
  - net_smoke agrees.
  
  Put the numbers in PROGRESS.md, and say whether the bot match moved.

**Do NOT**
- Do NOT change collision, prop heights or `build_house.gd`, and do not re-bake.
- Do NOT give bots a jump. Do not tune bot balance, profiles or stall numbers.
- Do NOT raise `capture_range` itself: that changes every seizure in the game.
- No frames, sweeps or probes. No new test files.

## PT10-5 — Lineup blank before raids 2 and 3

**Approach**
1. The lineup is `_update_lineup` in `greybox_main.gd` (~l.1565) plus `game/greybox/family_lineup.gd`. Raid 1's
   long countdown is "staged" (both families at the main gate). A later raid's short countdown (`staged` false,
   see `MatchFlowSystem.countdown_seconds`) aims at the local family's row "where it stands". That is the dark
   blank shot.
2. Take the second option the task offers: **no lineup after raid 1.** On a countdown that is not the first
   (`countdown_seconds(truth) == mode.pre_round_seconds`, i.e. not staged), keep the chase camera and show a
   short centred **"RAID N"** card over the live view for the countdown. N = `truth.round_number`.
3. Put the choice in one static function, so it can be table-tested. For example
   `FamilyLineup.kind_for(first_countdown: bool, team_count: int) -> StringName`, returning `&"lineup"` or
   `&"raid_card"`. Call it from `_update_lineup`.
4. The card is presentation only, in the HUD layer: `match_hud.gd`, or a Label owned by greybox_main. Its text
   comes from `words.cfg` ("RAID %d"). Use the STYLE.md HUD font and colours, with no animation beyond a fade.
5. Keep the warm-up working. `_warm_during_lineup` keys on `_lineup.active`. Raid 1 still warms; later raids
   already have the chase view warm.
6. Say in PROGRESS.md which option you took and why.

**Already decided**
- The option: skip the lineup after raid 1 and show the "RAID N" card. Do not try to fix the later-raid camera.
  Log it in DECISIONS.md (not REVIEW: the task allowed either option).
- The card shows for the whole short countdown, near the top centre, over the live view. Bodies stand where the
  round reset put them.
- A drawn raid 1 that is replayed still gets the full lineup (`countdown_seconds` already says so).
- Split screen and captures are unchanged (they have no lineup today).

**Files likely touched**
- `godot/game/greybox/greybox_main.gd`, `godot/game/greybox/family_lineup.gd`, `godot/game/greybox/match_hud.gd`
- `words.cfg` (find it with `Grep "SAFE FROM STANDERS"`) and the `words.gd` fallback
- Test: `godot/tests/family_names_test.gd`, which already tests FamilyLineup statics. Add rows there, no new file.

**Done means**
- Table rows: raid 1's first countdown → lineup; raid 2 → raid_card; raid 3 → raid_card; a drawn raid 1
  replayed → lineup; raid 1 of a rematch → lineup. Raise the pin.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing. All gates healthy.
- **Frames (ONE set, at the end):**
  - What: a solo match at 3v3, one frame at the start of raid 2 and one at the start of raid 3, during the
    countdown, through the real view. Not `--capture-clean`: the card must show.
  - How: `--capture-lineup` or a timed capture. If neither reaches raid 2, add a debug flag that jumps to raid N.
  - Each frame must show: the house and the bodies in the live chase view; "RAID 2" or "RAID 3" readable; no dark
    blank screen.
  - Open each frame with Read and describe it in PROGRESS.md. At most ONE redo.

**Do NOT**
- Do NOT change countdown lengths, the sim's match flow or the round reset.
- Do NOT add confetti, motion graphics or VFX (D2). Do not redesign raid 1's lineup.
- No sweeps, no extra capture sets, no new test files.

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
