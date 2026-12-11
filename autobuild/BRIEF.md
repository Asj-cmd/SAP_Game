# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT14-7 — Tab map icons

**Approach**
1. In `team_tell_overlay.gd`, replace the shape pointers (square / diamond / triangle / circle) with the
   HUD's head icons: call `MatchHud.draw_head(self, at, radius, body.member, family_colour, alpha, mine)`
   (it is already `static` and takes any canvas and size; the menu and lobby cards use it the same way).
2. Rewrite the static `pointer(member, mine, heading, up)` so it returns the head data instead of a polygon:
   `{kind (MatchHud.head_kind_of(member)), radius, mine, facing, tick ([from, to]), tip}`. Drop `points`,
   `notch` and the `shape` names; `turn()` and the facing maths stay as they are.
3. Facing tick: a short charcoal line (cream on your own) from just outside the head's egg out along
   `facing`, about `NOTCH_LENGTH` long, drawn after the head so it sits on top. Heads have no facing of
   their own, so the tick is the only facing cue.
4. Size: the head radius on the small map about 6 px (your own about 7.5 px), times `body_scale` as today
   (so the big held map is bigger), times `OTHER_FLOOR_SCALE` and `OTHER_FLOOR_ALPHA` for a body on the
   other floor, exactly as `_draw_pointer` does now.
5. Your own: keep the dark halo behind it, pass `mine = true` to `draw_head` (cream edge), drawn last.
6. Update `_test_map_pointers` in `tests/match_status_test.gd`: per member the kind (`dad`, `mom`, `girl`,
   `boy`), the radius (mine / not), and for headings 0 and 90 degrees the tip points the expected way and
   the tick is non-empty. Ratchet the count in `autobuild/test_baseline.json` if it changes.
7. Shoot the frames (below), then run the full verify once, commit.

**Already decided**
- Same heads, same hair tone, family colour as the egg fill, younger members drawn smaller by
  `draw_head` itself (`YOUNGER_SCALE`). No new icon art, no textures.
- Enemies stay on the map when `MAP_SHOWS_ENEMIES` and the minimap tell rule allow it, as today.
- Vault, jail and loose-cash icons are not touched.
- Log in DECISIONS.md (REVIEW): "Tab map shows the HUD head icons with a facing tick, sizes ~6 / 7.5 px".

**Files likely touched**
- `godot/game/greybox/team_tell_overlay.gd` (exists: `pointer()` ~line 444, `_draw_pointer` ~408, the body loop ~371-385)
- `godot/game/greybox/match_hud.gd` (exists; only if a small public helper is needed, e.g. the egg radius for the tick start)
- `godot/tests/match_status_test.gd` (exists, `_test_map_pointers` ~line 81)
- `autobuild/test_baseline.json` (exists, if the match_status count changes)
- `autobuild/frames/pt14_7/shoot.mjs` (new, copy the pattern of `autobuild/frames/pt14_6/shoot.mjs`)

**Done means**
- `match_status_test` passes at its new pinned count; the old shape names are gone from the code and test.
- Full `node autobuild/verify.mjs`, ONCE at the end just before committing: healthy (bot match identical
  to before, this is presentation only; symmetry 190/190; tick budget 3v3 at most 5 of 600).
- **Capture set (one set, at the end):** `autobuild/frames/pt14_7/`, 1600x900, `--team-size=3`, in a
  match ~20-30 s in (`--capture-delay`), with `--capture-map` (the held, big map) and `--capture-hud`.
  Views: (1) `map_big`: the whole frame; (2) `map_big_crop`: a zoom on the map card (`tools/crop_frame.gd`).
  Each must show: six heads on the lots, each with its hair shape, in its family colour, readable at the
  map's size; your own head with a cream edge and a dark halo, on top; a facing tick on every head pointing
  where that body walks; bodies on the other floor faded and smaller; no squares, diamonds or triangles left.
  **One redo at most.** Describe in PROGRESS.md what the frames actually show.

**Do NOT**
- Do not change the HUD family strip, the teammate marks over heads (`mark_points`), the edge arrows or
  the map layout / card size.
- No new test files, no sweeps, no other capture sets, no bot or sim changes.

## PT14-8 — Bot strategies and difficulty

**Approach**
1. Read `sim/ai/bot_crew.gd` (`drain`, `reseed`, `match_seed`), `sim/ai/bot_director.gd` (`for_actor`, the
   private `_rng` hashed from `bot|seed|actor`, task scoring with `choice_noise`), `content/ai/bot_profile_def.gd`
   and `tools/symmetry_probe.gd` (find out what the symmetry gate requires before designing the plan pick).
2. **Team plan (a).** New `sim/ai/team_plan.gd` (class `TeamPlan`): the plans RUSH, SPLIT (two raid, rest
   defend), TURTLE (defend, counter when an enemy carrier is seen), DECOY (one raids loudly one way, the
   others another), GATE_AMBUSH (wait near the fence gates). Each plan is data: per-role multipliers on the
   existing task values (`value_steal`, `value_defend`, `value_patrol`, ...) and a role per bot slot.
3. `BotCrew` holds one `TeamPlan` per bot family, picks it at match start from its own stream hashed from
   `("plan", match_seed, team id)`, never from `world.rng`. In `drain` (deterministic order) it re-checks the
   plan at most once every few seconds: **switch** when behind by 2+ bundles or with under 40 % of the round
   left (pick another plan from the same stream). Directors read their role and multipliers from the crew;
   the directors' own scoring stays where it is.
4. **Varied routes.** Where a director picks among goal stances or route options, choose by weighted random
   on its own `_rng` (weight falls with extra length, e.g. accept up to ~25 % longer), not always the
   shortest. Do not add extra route searches per tick (tick budget).
5. **Difficulty (b).** `BotProfileDef` gets the difficulty knobs; three profiles `bot_profile_easy/medium/hard.tres`
   written by `tools/write_bot_profiles.gd`. Easy: reaction 0.45 s, decide 0.7 s, more `choice_noise`, a
   mistake rate (picks a non-best task ~25 %), `vision_radius` ~600, no coordination penalty. Medium = today's
   `bot_profile_standard` numbers plus team plans. Hard: reaction 0.12 s, `vision_radius` ~1000, roles held,
   vault cover (one defender stays near the vault while cash is in it), rescue priority up, cut-off pursuit
   (aim at the thief's route home, using the existing lead/close-in fields), and a simple memory of a
   human's last 3 entry points (gate/window) that raises defend value there.
6. Host's choice: `PlayerSettings.bot_difficulty` (saved), a Settings row and a lobby row, sent in
   `LobbyState` like `crouch_rule` (bump `VERSION` 9 -> 10, clamp on read), applied through `MatchLink` /
   `greybox_level.gd` (which loads `BOT_PROFILE_PATH` today) to `BotCrew.create`. Solo: the player's own.
7. Short staged scenarios as table cases in `tests/bot_director_test.gd` (plan pick is the same for one seed
   and spread over seeds; switch rule fires when behind / late; Easy never sees past its radius; Hard keeps a
   vault guard) and `tests/lobby_test.gd` (round trip of the difficulty). Ratchet `test_baseline.json`.
8. Full verify once at the end; commit (part-commit earlier if the work is long).

**Already decided**
- Default difficulty **Medium**; `tools/bot_match.gd` and the gate run Medium (add `--bot-difficulty=` for
  manual checks only). Difficulty changes thinking only: no speed, reach, carry or rule numbers.
- Plans and difficulties live in data (`content/ai/*.tres`, plan table in `team_plan.gd` constants is OK).
- All randomness from hashed seeded streams (PT14-1); same seed -> same bots on every machine.
- If the symmetry probe needs both families to behave alike under a swap, key the plan stream on the
  family's roster order, not its id, so a swap swaps the plans.
- Log in DECISIONS.md: the five plans and switch rule (REVIEW), the three difficulty profiles (REVIEW),
  Medium as default, LobbyState VERSION 10.

**Files likely touched**
- `godot/sim/ai/bot_crew.gd`, `godot/sim/ai/bot_director.gd`, `godot/sim/ai/bot_task.gd` (exist)
- `godot/sim/ai/team_plan.gd` (new; then headless `--import` for the new class_name, commit the `.uid`)
- `godot/content/ai/bot_profile_def.gd`, `godot/content/ai/bot_profile_standard.tres` (exist);
  `bot_profile_easy.tres`, `bot_profile_medium.tres`, `bot_profile_hard.tres` (new, via `godot/tools/write_bot_profiles.gd`)
- `godot/game/greybox/greybox_level.gd` (`BOT_PROFILE_PATH`), `godot/game/greybox/match_link.gd`,
  `godot/game/greybox/player_settings.gd`, `godot/game/greybox/settings_panel.gd`, `godot/game/greybox/lobby_panel.gd`,
  `godot/game/greybox/words.gd` / `godot/content/words.cfg` for labels (exist)
- `godot/net/lobby_state.gd` (exists)
- `godot/tools/bot_match.gd` (exists)
- `godot/tests/bot_director_test.gd`, `godot/tests/lobby_test.gd`, `godot/tests/player_settings_test.gd` (exist),
  `autobuild/test_baseline.json`

**Done means**
- New table cases pass; counts ratcheted in `test_baseline.json`.
- Full `node autobuild/verify.mjs`, ONCE at the end: healthy. Bot match deterministic at 3v3 and 1v1 with a
  `team_*` winner and stalls inside `metrics_budget.json` (3v3 400 s, 1v1 42 s); symmetry 190/190; tick
  budget 3v3 at most 5 of 600 over; network all ok (the lobby state change must not break net_smoke).
- The bot match numbers will differ from before (that is expected); write the old and new numbers in PROGRESS.md.
- **No frames.**

**Do NOT**
- No long sweeps or many-seed balance runs; do not try to fix the team_a bias; do not raise stall or tick
  budgets to make the gate pass (if it fails twice, BLOCKED.md and `[~]`).
- No `world.rng` draws from bot code; nothing in `sim/` referencing `game/` or `net/`.
- No speed/reach/rule changes, no new verbs, no per-tick extra floods or route searches.
- No frames, sheets or probes.

## PA-1 — Colour-blind option

**Approach**
1. List every place a family colour is built and kept: `grep family_colour|family_colours|family_roof_colours`
   (art_theme.gd, shell_builder.gd, exterior door paint, figure outfits / wristband in figure code,
   match_hud.gd, team_tell_overlay.gd `colours`, lobby_panel.gd stripe, family_name_box.gd swatch,
   main_menu.gd, results_panel.gd, greybox_main.gd).
2. Put the safe palette in the theme data: new `ArtTheme` fields `safe_family_colours`, `safe_family_outfits`
   (same role keys as the outfits), `safe_family_roof_colours`, filled in `art/theme/default_theme.tres`.
   One function `ArtTheme.palette_for(safe: bool)` (or a duplicated theme with the safe sets swapped in)
   is the single pick every consumer goes through.
3. `PlayerSettings.colour_palette` ("standard" | "safe"), saved in `user://settings.cfg`, a Settings row
   "Colours: Standard / Colour-blind safe". Per machine, never sent in `LobbyState`.
4. Pattern tell in the 2D UI for the SECOND family (`team_b`) in both palettes: diagonal hatch on its HUD
   cash bar, its house footprint on the map, its lobby stripe and name-box swatch, its results headings
   (a small hatched chip). The heads keep the member shapes.
5. Switching: the 2D UI (HUD, Tab map, lobby, name box, results) updates **live** (redraw from the current
   palette on change); the 3D world (outfits, roofs, door paint, wristband) applies **on the next match**
   (built once at level build). Say this under the Settings row hint and in PROGRESS.md.
6. A capture flag `--colour-palette=safe` (capture runs ignore the saved choice, like the team tell).
7. Table test of the palette pick (standard/safe -> the two family colours, their luminance ratio >= 2.0
   in safe, unknown value -> standard) in `tests/player_settings_test.gd`. Ratchet the baseline.
8. Frames (below), full verify once, commit.

**Already decided**
- Safe pair: **blue `#0072B2` for team_a, orange `#E69F00` for team_b** (Okabe-Ito; luminance ratio about
  2.4:1, distinct for protan/deutan). Outfit shades derived from them the way the standard outfits derive
  from green/orange-red; roofs a muted tile tint of the same two.
- Family names stay "Green Family" / "Orange Family" in both palettes (names are words, not colours, for
  now). REVIEW: say so in DECISIONS.md so the user can ask for "Blue Family" in safe mode.
- Default palette Standard. Log in DECISIONS.md (REVIEW): the pair, the hatch on team_b, live 2D / next-match 3D.

**Files likely touched**
- `godot/game/art/art_theme.gd`, `godot/art/theme/default_theme.tres` (exist)
- `godot/game/art/shell_builder.gd`, `godot/game/art/exterior_builder.gd`, `godot/game/art/figure_animator.gd`
  or wherever outfits are tinted (exist; check with grep)
- `godot/game/greybox/match_hud.gd`, `team_tell_overlay.gd`, `lobby_panel.gd`, `family_name_box.gd`,
  `main_menu.gd`, `results_panel.gd`, `greybox_main.gd`, `ui_theme.gd`, `player_settings.gd`,
  `settings_panel.gd` (exist)
- `godot/game/debug/frame_capture.gd` (exists, the flag)
- `godot/tests/player_settings_test.gd` (exists), `autobuild/test_baseline.json`
- `autobuild/frames/pa_1/shoot.mjs` (new)

**Done means**
- `player_settings_test` passes at its new count; Standard palette looks and numbers unchanged.
- Full `node autobuild/verify.mjs`, ONCE at the end: healthy (bot match identical to before, symmetry
  190/190, tick budget 3v3 at most 5 of 600, render counters inside their gates).
- **Capture set (one set, at the end):** `autobuild/frames/pa_1/`, 1600x900, 3v3, all with
  `--colour-palette=safe`. Views: (1) `lineup`: `node autobuild/family_teams.mjs` (or `--capture-figure`
  shots) at 9 m: both families side by side, blue vs orange outfits, each member still recognisable;
  (2) `hud_map`: mid-match with `--capture-hud --capture-map`: the cash bar in blue/orange with team_b
  hatched, the family strip heads in the safe colours, the big map with blue and orange houses, team_b's
  footprint hatched; (3) `results`: `--capture-screen=results`: receipt family headings and the stats cards
  in the safe colours, team_b chip hatched. No green or orange-red left anywhere in these shots.
  **One redo at most.** Describe what the frames actually show.

**Do NOT**
- Do not send the palette over the network or put it in the sim; no change to collision, zones or `content/` numbers.
- Do not rename families, redesign the HUD, or change the Standard palette.
- No new test files beyond the table cases, no sweeps, no extra capture sets.
