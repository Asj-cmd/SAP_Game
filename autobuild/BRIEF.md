# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT6-14 — Title screen redo

REDO (from PT6-13): the planner opened the PT6-13 frames (`autobuild/frames/pt6_13/`). The pieces are there and in the right colours, but most rooms still read as empty: a large bare floor in the middle and long blank walls. Fix these first, in `build_house._dress_rooms` / `FurnitureDresser` only (same dressing mesh, so no new draws; nothing becomes a blocker or a zone; keep the two houses mirrored):
REDO: Kitchen, jail and both landings: the middle of the floor is bare. Add one large centre rug per room (kitchen about 240x160 under or beside the table, landing NW and SE about 260x170, jail a worn mat about 200x140 that stays clear of the pen). Keep each rug inside the walkable floor and flat (no height a player trips on).
REDO: Long blank walls: the kitchen's back wall left of the jar shelf, the landing NW east wall and the jail's east and west walls each show one small picture or none. Add a second piece to each (a picture about 1.5x the current size, or a wall shelf with clutter), hung at eye height (about 150 to the centre), not up at the colour band.
REDO: Bedroom cash rooms: the family banner is narrow and tucked into the corner above the safe, so it barely reads. Make it at least as wide as the safe, and as tall as in the study.
REDO: Check the REDO items in the same end capture set as this task, by adding three room views (`room_a_gf_kitchen`, `room_a_up_bedroom`, `room_b_up_landing_nw`). The render numbers must hold: approach draws at most 445 (it is 436 now), and triangles in room views no more than about 10k above today's numbers.

**Approach**
1. Read `main_menu.gd` (the current one-card form: name boxes, team size, Play as, solo / host / join buttons, small links) and the menu part of `greybox_main.gd` (`_orbit_menu_camera` at about line 1167, and the menu open and close).
2. Split the menu into cards: **Title** (logo, four big buttons, three small links), **Setup** (your name, the two family name boxes, Play as, team size, one big Go), and the existing Settings, How to play and Credits cards. Use the `_show(card)` switch already there.
3. "Start a raid" opens Setup in solo mode; "Start a feud" opens the same Setup in host mode (the host and advanced-host options stay inside it). Go runs what the old solo or host button ran. "Join a feud" keeps the current join flow (code box). Setup has a Back link to Title.
4. Put all the new words in `content/words.cfg` through `Words.say` / `Words.fill`, with the standard text as the fallback.
5. Backdrop: while the menu is open, stand both families on their own lawns facing each other across the fence, in the lineup poses (`FamilyLineup.pose_gesture` / `rig_for`, as the round-start lineup does). The camera keeps orbiting but slower, framed so both groups are seen.
6. Menu-only look: a warmer, lower sun and a warmer ambient light while the menu is open (back to normal at match start), a soft vignette (one full-screen `ColorRect` with a radial-gradient texture under the menu layer), slow clouds (a scroll offset on the daylight sky, or a few flat unshaded cloud quads moving slowly), and one car (boxes) driving along the street every 20 to 40 s.
7. Logo: the title letters in the display font with a banknote-green fill, a gold outline and a drop shadow (a Label with `LabelSettings`).
8. `[F1] debug HUD` hint: hide it while the menu is open, and in exported builds. Change the `OS.is_debug_build()` check at about line 3415 of `greybox_main.gd` to `not OS.has_feature("template")` (true only when the game runs from the editor binary, false in every export, debug or release).
9. Run the full verify once, then capture the end set.

**Already decided**
- Button order, top to bottom: Start a raid (primary, cash green, largest), Start a feud, Join a feud, Settings. Credits, How to play and Quit are small text links in one row at the bottom. Log as REVIEW.
- Setup is one card shared by solo and host; its title says which ("Start a raid" / "Start a feud"). The Go button reads "Go". Log as REVIEW.
- The menu light and the clouds are presentation only: a menu flag in `greybox_main.gd`, put back when the match starts. Never in the sim. The car is only built while the menu is open.
- The vignette is a texture made in code (`GradientTexture2D`, radial fill). No shader is needed.
- The figures on the lawns are the drawn figures and rigs (`_actor_views` / lineup rigs), not sim entities. Default colours and names.
- Hide the hint with the `"template"` feature check. Log it.

**Files likely touched**
- `godot/game/greybox/main_menu.gd`
- `godot/game/greybox/greybox_main.gd` (menu orbit, menu backdrop, the hint at about line 3415)
- `godot/content/words.cfg`
- `godot/game/greybox/ui_theme.gd` (big-button and logo styles)
- `godot/game/greybox/family_lineup.gd` (read only, reuse the poses)
- `godot/game/greybox/world_backdrop.gd` / `godot/game/art/daylight_sky.gdshader` (clouds, if they go there)
- REDO: `godot/tools/build_house.gd`, and the `FurnitureDresser` code it uses (find it with Grep), then re-bake the level as PT6-13 did.

**Done means**
- Full `node autobuild/verify.mjs` once at the end, before the commit: every suite at its pin, symmetry 190/190, blockers 301 and zones 18 unchanged after the REDO re-bake, approach draws at most 445.
- The pilot's menu click still works: the solo path starts a match. If the pilot clicks a button by its text or path, update the pilot to the new "Start a raid" then "Go" path. That is the one tool change allowed.
- **Frames: ONE capture set at the end** (plus the three REDO room views above): title (four buttons, links, logo, both families on the lawns facing each other, warm light, vignette); setup (name boxes, Play as, team size, one big Go); settings; how to play; credits. Each must show no `[F1] debug HUD` text and no overlapping or clipped words at 1600x900. **One redo at most.** Describe what each frame shows in `PROGRESS.md`.

**Do NOT**
- Change the sim, lobby protocol or join flow beyond moving the boxes onto a different card.
- Add new menu features (profiles, server browser, animated logo).
- Use particles or post-process passes for the vignette or clouds, or anything else outside Compatibility.
- Copy another game's title screen layout or logo.
- Write tests for menu code (presentation is never tested). No sweeps, no bot-balance work.

## PT7-1 — Bugs from the screenshots

**Approach**
1. (a) The end captions get `FamilyNames.name_of(...)` (`greybox_main.gd` about line 1850), so "The Orange Family" means the typed names were empty on that machine when the sequence ran. Trace it: `FamilyNames.clear_typed()` is called at `greybox_main.gd` about lines 420, 427 and 434; `set_typed` is called from `main_menu.gd` line 187 and `match_link.gd` lines 605 and 611. Find which path loses the names before the match ends (a rematch, the solo start, results, or a guest that never got `state.names`) and fix it so the typed names live until a new setup.
2. Grep every display use of a family name: `FamilyNames.name_of`, `default_of`, `"Green Family"`, `"Orange Family"`, and colour words used as names. Files: `results_panel.gd`, `match_status.gd`, `match_hud.gd`, `greybox_main.gd` (feed lines at about 2711 and 2725, banners, headline), `end_sequence.gd`, `family_lineup.gd`, the receipt. Route them all through `FamilyNames.name_of`. List every place in `PROGRESS.md`.
3. (b) Exact case: find where the feed or name box changes case (`family_name_box.gd`, `LobbyState.clean_name` keeps case, `Words.fill`, `capitalize()` anywhere). Names stay exactly as typed. Only the all-caps headlines use `to_upper()`.
4. (c) Hide the `GameFeedback` feed while `_lineup.active` (`greybox_main.gd` about line 1464), and show it again after.
5. (d) Plural verbs: in `content/words.cfg` change `round_won = %s WINS RAID %d` to `%s WIN RAID %d`, `match_won` and `results_won` to `%s WIN THE FEUD`, and the code fallbacks (`results_panel.gd` line 195 "WINS THE MATCH", and any in `match_status.gd`) to match. Read all of `end_captions.cfg` / the `end_sequence.gd` fallbacks for "The {name} is/was/has" and fix them to plural.
6. Table test in the existing `tests/family_names_test.gd` (it already holds name cases): typed names in mixed case ("patel", "McKumar", "DE LA CRUZ") keep their case through `name_of`; the defaults; the filled headline strings say "WIN". Ratchet the pinned count in verify.

**Already decided**
- A family name is plural everywhere: "KUMAR FAMILY WIN THE FEUD", "The Kumar Family win". Keep the " Family" suffix rule as it is (`FamilyNames.display`). Log as REVIEW.
- "Exactly as typed" means after `clean_name` (which keeps case). No auto-capitalising.
- The feed is hidden for the whole lineup, not just moved.
- The headline is all caps by design; nothing else is.

**Files likely touched**
`godot/game/greybox/greybox_main.gd`, `family_names.gd`, `family_name_box.gd`, `results_panel.gd`, `match_status.gd`, `match_hud.gd`, `end_sequence.gd`, `game_feedback.gd`, `match_link.gd`, `main_menu.gd`; `godot/content/words.cfg`, `end_captions.cfg`; `godot/tests/family_names_test.gd`, `godot/tests/match_status_test.gd` (only if a pinned string there changes); `autobuild/metrics_budget.json` or wherever verify pins suite counts.

**Done means**
- The new table cases pass. Full `node autobuild/verify.mjs` once at the end, before the commit: every suite at its (ratcheted) pin, symmetry 190/190, bot match and tick budget within their gates, net_smoke agrees.
- `PROGRESS.md` lists every display use of a family name that was found, says which path dropped the typed names, and how it was fixed.
- No frames.

**Do NOT**
- Capture frames or run the pilot to look at it. No sweeps.
- Change the sim, snapshot, or the lobby wire format (the names already travel in `LobbyState`).
- Rename `team_a` / `team_b` ids, or make the default names anything other than the cfg file.
- Rewrite the captions' jokes beyond the verb agreement.

## PT7-2 — Low catch clarity

**Approach**
1. Write the test first, in `godot/tests/capture_system_test.gd` (it already has crouch-rule cases): under LOW_CATCH, a standing bot is in seize range of a standing player; on tick N the player's command asks to crouch. Is the player seized on tick N? Read the system order in `sim/core/sim_world.gd` `step()` (about line 400), and when `movement_system.gd` (about line 484) sets `Stance.CROUCHED` compared with when `capture_system.gd` `_low_catch_protects` (about line 95) reads it.
2. If the seize happens on tick N: make the crouch count on the same tick. If movement already runs before capture, the stance is already set and the test passes as is. If capture runs first, have the protect check also treat a body as crouched when its command this tick asks to crouch and it is allowed to (not carrying cash). Do NOT reorder the systems. Only if that cannot be done cleanly, add `low_catch_grace_ticks` to `GameModeDef` (content data, default 3 ticks) instead. Say which in `PROGRESS.md`.
3. HUD: in `match_hud.gd`, a small stance mark near the bottom of the screen while the local player is crouched. Under LOW_CATCH it reads "CROUCHED · PROTECTED" with a small shield shape. Under SNEAK it shows a plain "CROUCHED" mark. Hidden when standing, jailed, or in the lineup, end sequence or results. Read the rule from `GameModeDef.rule_of(mode)` on the confirmed world's mode.
4. Pause Rules page (`pause_menu.gd`): add one line at the top, "Crouch rule: Sneak — ..." or "Crouch rule: Low catch — ...", from the same `GameModeDef.rule_of` plus one words key per rule in `content/words.cfg`. The same words feed the HUD mark, so there is a single source.
5. Table test (the cases in step 1 plus: a crouched captor seizes a crouched target; a carrier cannot crouch, so is seizable; SNEAK leaves seizure unchanged). Ratchet the pin.

**Already decided**
- Prefer "crouch on the same tick" over a grace window: no new tuning number, and deterministic. Log as REVIEW whichever is chosen.
- The HUD words: "CROUCHED · PROTECTED" (LOW_CATCH) and "CROUCHED" (SNEAK), in `words.cfg` keys `stance_protected` and `stance_crouched`. The rule names for the Rules page are `rule_sneak` and `rule_low_catch`. Log the words as REVIEW.
- A protected player who stands up loses the mark that same frame. The mark is presentation only.

**Files likely touched**
`godot/sim/systems/capture_system.gd`, possibly `godot/sim/systems/movement_system.gd`, `godot/content/modes/game_mode_def.gd` (only if the grace route is taken), `godot/game/greybox/match_hud.gd`, `godot/game/greybox/pause_menu.gd`, `godot/content/words.cfg`, `godot/tests/capture_system_test.gd`, plus the verify pins.

**Done means**
- The new table cases pass. The first-tick case gives "not seized" after the fix. Full `node autobuild/verify.mjs` once at the end, before the commit: every suite at its ratcheted pin, symmetry 190/190, bot match deterministic with stalls under budget (the default rule is SNEAK, so the bot match should not move; if it moves, explain why in `PROGRESS.md`), tick budget at most 5 of 600 over at 1v1 and 3v3, net_smoke agrees.
- `PROGRESS.md` says whether the first-tick seizure happened before the fix, and which fix was applied.
- No frames.

**Do NOT**
- Capture frames, run sweeps or bot-balance work, or retune seize range or crouch speed.
- Reorder sim systems or change the LOW_CATCH rule itself (D9 / PT6-5 settled it).
- Add a second copy of the rule text: the HUD, the Rules page and the lobby all read the same source.
- Touch `game/` code from `sim/` or the other way round, beyond reading the mode.
