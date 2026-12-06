# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT10-2 — Low catch logic

**Approach**
1. Read `CaptureSystem.may_seize_stance` / `is_low_this_tick` (`godot/sim/systems/capture_system.gd` ~95-130) and the existing PT6-5/PT7-2 rows in `godot/tests/capture_system_test.gd` (~250-290; the 4×4 captor/target table already covers standing/crouched under both rules).
2. Check whether the table already has, under LOW_CATCH: crouched target + crouched captor = seized; crouched target + standing captor = not seized; standing target + crouched captor = seized. Add whichever row is missing, and one row with the captor being a bot-controlled entity (the sim does not know who is a bot; the row states that the answer does not change).
3. If any row fails, fix the rule (two attempts max, per policy).
4. Change the label: `godot/content/words.cfg` `stance_protected = CROUCHED · SAFE FROM STANDERS`; the fallback string in `godot/game/greybox/words.gd` (~93); the expected string in `godot/tests/match_status_test.gd` (~623); the wording in `godot/content/rules.txt` (line 9) and `HOW_TO_PLAY.md` where they quote the mark.
5. Make sure the HUD chip (`MatchHud.stance_mark_text`, `godot/game/greybox/match_hud.gd` ~334) sizes to its text and does not clip the longer label (read the code; no frame).
6. Full `node autobuild/verify.mjs` once, commit.

**Already decided**
- The rule itself is unchanged (D9 / PT6-5 / PT7-2): under LOW_CATCH a crouched body can only be seized by a crouched captor; a crouched captor seizes anyone; a carrier cannot crouch.
- Label text exactly `CROUCHED · SAFE FROM STANDERS` (middle dot U+00B7 as today). Sneak's `CROUCHED` stays.
- Nothing new for REVIEW unless the rule had to be fixed.

**Files likely touched**
- `godot/tests/capture_system_test.gd`, `godot/tests/match_status_test.gd`, `autobuild/test_baseline.json`
- `godot/content/words.cfg`, `godot/game/greybox/words.gd`, `godot/content/rules.txt`, `HOW_TO_PLAY.md`
- maybe `godot/game/greybox/match_hud.gd`
- `PROGRESS.md`, `PLAN.md`

**Done means**
- capture_system_test passes with the rows above; match_status_test passes with the new label; pins raised only by the added rows.
- `grep "PROTECTED"` finds nothing in `godot/content`, `godot/game` or `HOW_TO_PLAY.md` except history.
- Full `node autobuild/verify.mjs` healthy once at the end; bot match identical to the previous run (no sim change expected).

**Do NOT**
- No frames. No change to seize range, territory or the crouch rule numbers.
- Do not add bot crouch logic here (that is PT10-1 (c)); if PT10-1 is not done yet, say so in `PROGRESS.md` instead of duplicating it.
- Do not reword other `words.cfg` lines.

## PT10-3 — Controls: E only

**Approach**
1. Today E already sends BOTH a capture and a release intent (`godot/game/greybox/local_player_input.gd` ~102-116, commands built ~230-243) and R adds a release only. Make the choice explicit and testable in the sim.
2. Add a static `CaptureSystem.contextual_verb(world, actor_id) -> StringName` (`&"free"`, `&"seize"` or `&""`) in `godot/sim/systems/capture_system.gd`, with the rule below. `local_player_input.gd` calls it on an E press and sends only that command (nearest target as now, same `_nearest` predicates). Bots unchanged.
3. Remove the `free` action: `ACTIONS`, labels and defaults in `godot/game/greybox/player_settings.gd` (~18-26); the `_read_button(_key(&"free"), JOY_BUTTON_Y)` lines in `local_player_input.gd` (pad: B only); the rebind row in `settings_panel.gd` if it lists actions itself. A saved settings file that still has a `free` key must load without error and ignore it.
4. Make every on-screen hint name the seize key for freeing: `match_hud.gd` ~296 chip "[%s] FREE A TEAMMATE" must use the `seize` action's key; check `main_menu.gd` ~609, `first_run_guide.gd` ~96, `greybox_main.gd` ~3564, the pause menu's Rules/controls page (`pause_menu.gd`, `godot/content/rules.txt`) and `HOW_TO_PLAY.md`: no R anywhere.
5. Rename the settings label to "Seize / free (E)" style only if the label table needs it; keep the action id `seize`.
6. Table test of `contextual_verb` in `godot/tests/capture_system_test.gd`; update `godot/tests/player_settings_test.gd` for the removed action (including the old-save row). Ratchet pins.
7. Write the stated rule in `PROGRESS.md`. Full `node autobuild/verify.mjs` once, commit.

**Already decided**
- The rule (write it in `PROGRESS.md`): **standing in the pen that holds your team-mates with a held team-mate in rescue range, E frees the nearest one; otherwise E seizes the nearest seizable intruder; otherwise nothing.** Free wins if both were ever possible (today they cannot both be: a captor in a JAIL zone may not seize, and freeing needs the rescuer in that jail).
- Gamepad: B = seize/free; Y becomes unbound (do not reassign it).
- Bots keep issuing capture/release commands as they do now.
- Log in `DECISIONS.md` (not REVIEW: the user asked for it) the removal of the `free` action and the "free wins" tie rule.

**Files likely touched**
- `godot/sim/systems/capture_system.gd`, `godot/game/greybox/local_player_input.gd`, `godot/game/greybox/player_settings.gd`, `godot/game/greybox/settings_panel.gd`, `godot/game/greybox/match_hud.gd`, `godot/game/greybox/main_menu.gd`, `godot/game/greybox/first_run_guide.gd`, `godot/game/greybox/pause_menu.gd`, `godot/content/rules.txt`, `HOW_TO_PLAY.md`
- `godot/tests/capture_system_test.gd`, `godot/tests/player_settings_test.gd`, `autobuild/test_baseline.json`
- `PROGRESS.md`, `DECISIONS.md`, `PLAN.md`

**Done means**
- `contextual_verb` table rows: in own-team pen with a held ally in range → free; in pen, ally out of range → nothing; on own ground with an intruder in range → seize; on enemy ground → nothing; held actor → nothing.
- player_settings_test: no `free` action; an old save with `free = R` loads, other bindings intact.
- No `KEY_R` / `&"free"` binding left in `godot/game/greybox/` (the `free` sound and one-shot names stay).
- Full `node autobuild/verify.mjs` healthy once at the end; bot match identical (bots untouched); net_smoke agrees (the pilot's E press still frees).

**Do NOT**
- No frames. Do not change bot logic, rescue range, capture range or the jail rules.
- Do not rename the `seize` action id (saved settings depend on it).
- Do not remove the `free` audio event or animation one-shot: those are the verb, not the key.

