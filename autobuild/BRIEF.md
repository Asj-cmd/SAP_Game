# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT6-5 — Crouch rule setting

**Approach**
1. Add the rule to the sim as data: `GameModeDef` gets `crouch_rule: int` (0 = SNEAK, the default; 1 = LOW_CATCH)
   as an enum on the class. The per-size mode files need no edit (default applies). `build_mode()` in
   `greybox_level.gd` already duplicates the mode per match, so the match's copy is where the rule is set.
2. Add `sneak_notice_distance: float = 300.0` to `TuningDef` (half of today's `SPOTTED_DISTANCE` 600 in
   `greybox_main.gd`). Set it in `GreyBoxLevel.build_tuning()` like the other tuning numbers.
3. LOW_CATCH in the sim:
   - `CaptureSystem._try_capture`: if the target is CROUCHED (`stance`, not `crouch_intent`) and the captor
     is not, return without seizing.
   - `MovementSystem` crouch decision (around line 451-480): a carrier may not START crouching. If it is
     already crouched under something overhead (a vent, a crouch gap), it stays crouched until it can
     stand, by the same rule that exists today. Never force a body up into a ceiling.
4. SNEAK in the sim: in `BotDirector`, a crouched opponent is not a candidate target, or an alert/thief
   reason, unless it is within `sneak_notice_distance` (flat distance). This includes a crouched thief
   carrying the bot's cash. Look at `_candidates` and the `alert_radius` uses near lines 256-330.
5. Bots under LOW_CATCH: a bot never crouches on cue. Check whether a carrying bot's route can use
   crouch-only stances (grep `crouch_gap` / stance in `sim/ai/nav_graph.gd` and the walkable surface). If it
   can, a carrier must not be routed through them under LOW_CATCH. If routes never use crouch stances,
   just say so in PROGRESS.md.
6. Presentation, read from `world.mode.crouch_rule`:
   - SNEAK: `_spot_carriers` uses `sneak_notice_distance` instead of `SPOTTED_DISTANCE` when the carrier is crouched.
   - SNEAK: `GameAudio` skips the `step` sound for a crouched body (the footstep call near line 213 of `game_audio.gd`).
7. Setting: `PlayerSettings.crouch_rule` saved as `[match] crouch_rule`, plus a "Crouch rule" option row in
   `settings_panel.gd` with the items "Sneak" and "Low catch". The Settings screen keeps standard wording.
8. Network: add `crouch_rule` to `LobbyState` (VERSION 3 -> 4), host's value only, sent the same way as the
   family names. A guest writes it into its world's mode copy when the lobby state arrives and before play
   starts. Solo uses the player's own setting. Only if net_smoke shows a mismatch, also carry it in the
   keyframe (`world_snapshot.gd` FORMAT 5 -> 6).
9. Docs: rewrite D9's crouch wording in `DECISIONS.md` (add an italic note, like the earlier ones). Update the
   controls help line wherever crouch is described, `HOW_TO_PLAY.md` (a short "Crouch rule" section) and
   `godot/PLAYTEST.md`.

**Already decided**
- Default SNEAK. Values: 300 cm notice distance, footsteps fully silent (not quieter). Log both in
  `DECISIONS.md` as REVIEW.
- "Noticed" means bot targeting plus the spotted startle. Human defenders get no other effect (they see what they see).
- Under LOW_CATCH a defender who is crouched may seize a crouched OR a standing target. Crouching never stops
  you from seizing.
- Under LOW_CATCH, picking up cash while crouched is allowed. The carrier stands as soon as nothing is
  overhead. Log as REVIEW.
- The vent crawl must still work for everyone not carrying under both rules. A carrier under LOW_CATCH
  cannot enter a crouch-only gap. That is the rule working, not a bug: say so in `HOW_TO_PLAY.md`.
- Host's rule wins. A guest's own setting is ignored online.

**Files likely touched**
- `godot/content/modes/game_mode_def.gd`, `godot/content/tuning/tuning_def.gd`
- `godot/game/greybox/greybox_level.gd`
- `godot/sim/systems/capture_system.gd`, `godot/sim/systems/movement_system.gd`, `godot/sim/ai/bot_director.gd`
  (maybe `godot/sim/ai/nav_graph.gd`)
- `godot/game/greybox/greybox_main.gd`, `godot/game/audio/game_audio.gd`
- `godot/game/greybox/player_settings.gd`, `godot/game/greybox/settings_panel.gd`
- `godot/net/lobby_state.gd`, `godot/net/lobby.gd`, `godot/game/greybox/match_link.gd` (maybe `godot/net/world_snapshot.gd`)
- Tests (extend, no new file): `godot/tests/capture_system_test.gd`, `godot/tests/movement_system_test.gd`,
  `godot/tests/bot_director_test.gd`, `godot/tests/lobby_test.gd`, `godot/tests/player_settings_test.gd`
- `DECISIONS.md`, `HOW_TO_PLAY.md`, `godot/PLAYTEST.md`

**Done means**
- One table-driven case list per suite above. Cases:
  - Seize allowed or refused for each crouched/standing pair under each rule.
  - A carrier's crouch is refused under LOW_CATCH but allowed under SNEAK, and an already-crouched carrier
    under a ceiling stays crouched.
  - A bot ignores a crouched opponent at 400 cm but takes it at 250 cm under SNEAK, and takes it at 400 cm under LOW_CATCH.
  - The lobby round trip carries the rule, and an old version is refused.
  - The setting is saved and loaded, including an old file without the key.
- Ratchet the pins in `autobuild/test_baseline.json`.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: `VERIFY: healthy`. That covers
  bot match 3v3 deterministic with a winner, stalls within budget, the 3v3 tick budget ≤ 5 of 600,
  symmetry 190/190 and net_smoke agreeing.
- The default (SNEAK) must not change the bot-match numbers much. Bots never crouch, so the change only
  bites when a human crouches.

**Do NOT**
- Retune bots, run sweeps or seed sweeps, or add a new test file.
- Make crouch faster or slower.
- Put the rule in the match input stream.
- Read the player's settings from inside `sim/` (the sim reads `world.mode`).
- Change collision, zones or the vent geometry.
- Run verify at the start.

## PT6-6 — Rules clarity

**Approach**
1. Read `CaptureSystem._try_capture`, `_may_capture_on`, `_refresh_safety_grant` / `_tick_safety`
   (`godot/sim/systems/capture_system.gd`), `ZoneDef.grants_safety` / `safety_is_timed`
   (`godot/content/zones/zone_def.gd`), `GreyBoxLevel._apply_variant` and the safety cases in
   `godot/tests/capture_system_test.gd`.
2. What the planner read, which you must confirm:
   - The game always starts variant B, so every cash room (`role == CASH_ROOM`, two per house: the study
     and the bedroom, `tools/build_house.gd:764-766`) shelters ANY body standing in it.
   - The shelter lasts 5 s from entering and does not end on pickup.
   - Leaving and coming back starts a fresh 5 s.
   - Being seized clears it.
   - A defender cannot be seized on their own ground anyway, so in practice it protects a raider who has
     just walked into the other family's cash room.
   - Seizing works only when both bodies stand on the captor's side (house or yard, up to the fence),
     never in the captor's own jail, and never through a wall.

   Write what the code actually does.
3. Make `godot/content/rules.txt` (new, plain text, a few short paragraphs) the ONE source. It holds
   "Where you can be caught" (only on the other family's side of the fence, your own house and yard are
   safe), the cash-room shelter as it really works, and "Both cash rooms have the same rules."
4. `HOW_TO_PLAY.md`: add a "Where you can be caught" section containing that same text, with a line saying
   the game shows `godot/content/rules.txt` and that the file is the one to edit. The game reads only the file.
5. Pause menu (`godot/game/greybox/pause_menu.gd`): add a "Rules" button between Resume and Settings. It
   shows a card with the text loaded from `res://content/rules.txt` and a Back button, built like the
   settings card. The `UiTheme` NOTE/body style, with word-wrap and a max width of about 640 px.
6. Floor mismatch. The theme maps `&"study"` to `carpet_green` and `&"bedroom"` to `carpet_beige`
   (`godot/art/theme/default_theme.tres:586-587`). Make both cash rooms use the same finish:
   `carpet_beige` for both. Check whether anything else (`FloorTint`, the minimap footprint, a debug tint)
   draws a cash room differently, and remove that mismatch too. PT6-13 makes them richer later.
7. Check that the export preset includes `content/*.txt` (look at how `*.cfg` content is included in
   `godot/export_presets.cfg`). Add the filter if needed.

**Already decided**
- The source is `godot/content/rules.txt`, read at runtime. Log this in `DECISIONS.md` (not REVIEW).
- Both cash rooms use beige carpet. Log in `DECISIONS.md` as REVIEW.
- No rule changes at all: describe the sim, do not change it. If the code surprises you, write what it
  does and add a note to `BLOCKED.md` only if it looks like a bug the user must rule on.
- Wording is plain and short, second person, no jokes needed. PT6-7 may swap words later.

**Files likely touched**
- `godot/content/rules.txt` (new), `HOW_TO_PLAY.md`, `godot/game/greybox/pause_menu.gd`
- `godot/art/theme/default_theme.tres`, `godot/export_presets.cfg` (check it exists; adjust if needed)
- `DECISIONS.md`, `godot/PLAYTEST.md` (if it describes the safe room)

**Done means**
- Rules text matches the code, cross-checked against the existing `capture_system_test` safety cases.
- No new tests: this is presentation and docs, so the test policy forbids them.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: `VERIFY: healthy`, all suites
  at their pins. The render counters must be unchanged or lower.

**Do NOT**
- Change `safe_duration_seconds`, the variant, zones or capture rules.
- Re-bake the house, or add furniture or dressing (that is PT6-13).
- Copy the text into GDScript as a string.
- Take frames.

## PT6-7 — Context words

**Approach**
1. New loader `godot/game/greybox/words.gd` (`class_name Words`, static), modelled on `FamilyNames`
   (`family_names.gd`):
   - `Words.say(key: StringName, fallback: String) -> String` reads `res://content/words.cfg` once and caches it.
   - Format: `key = text` lines, `#` and `;` comments, blank lines ignored, spaces around `=` and line ends
     trimmed, an empty value falls back.
   - Write a tiny line parser, not ConfigFile, so plain text with apostrophes and `%d` needs no quotes.
2. Create `godot/content/words.cfg` with every key below and a header comment on how to edit.
3. Replace the typed words in the in-game UI:
   - `match_hud.gd` ("ROUND %d", "FIRST TO %d")
   - `match_status.gd` (ROUND / WINS ROUND / WINS THE MATCH / DRAWN)
   - `results_panel.gd` ("Play again", "Main menu", "BANKED LAST ROUND", "ROUNDS", "… WINS THE MATCH", "THE MATCH IS DRAWN")
   - `pause_menu.gd` ("Resume", "Leave to menu", "The match keeps running.")
   - `greybox_main.gd:2276` ("caught" / "freed" round messages)
   - the countdown headline
   - `end_sequence.gd` / `family_lineup.gd` wherever they say round or match
   - the PT6-6 Rules button title if it is already there

   Keep `%s` / `%d` in the cfg values so word order can change.
4. `HOW_TO_PLAY.md`: a "Changing the game's words" section (file, format, comments, missing key = standard
   word, rebuild the exe).
5. Make sure `content/*.cfg` is exported (it already is for `family_names.cfg`; confirm).

**Already decided** (the words; log the list in `DECISIONS.md` as REVIEW)
- Round -> Raid; Match -> Feud.
- Countdown "RAID %d". HUD "RAID %d". Status "%s WIN RAID %d". Match result "%s WIN THE FEUD". Draw "RAID %d
  DRAWN - again" and "THE FEUD IS A DRAW". Plural "WIN" after a family name, as in PT2-6 ("THE MILLERS WIN"
  reads right, and so does "<Name> Family WIN"). Keep the existing result-line grammar if it already
  handles this: check `results_panel.gd:148-153`, where it is singular today. Pick one and make all lines agree.
- Banked -> Stashed ("STASHED LAST RAID"); "ROUNDS" -> "RAIDS".
- Caught -> Busted ("%s got busted"); "was freed" -> "%s busted out".
- Play again -> "Another raid"; Main menu -> "Back to the street"; Resume -> "Back to it"; Leave to menu ->
  "Back to the street"; "The match keeps running." -> "The feud goes on without you."
- "FIRST TO %d" -> "FIRST TO %d BUNDLES".
- The planner's improvements over the PLAN list: the pause note line and "Leave to menu" (not in the list,
  same tone). Mention both in PROGRESS.md.
- The Settings screen, main menu and lobby keep standard wording (PT6-14 moves the menu to words.cfg later).
  Family names still come only from the lobby / `family_names.cfg`.

**Files likely touched**
- `godot/game/greybox/words.gd` (new; run a headless `--import` after adding the class_name and commit the
  `.uid`), `godot/content/words.cfg` (new)
- `godot/game/greybox/match_hud.gd`, `match_status.gd`, `results_panel.gd`, `pause_menu.gd`, `greybox_main.gd`,
  `end_sequence.gd`, `family_lineup.gd`
- `HOW_TO_PLAY.md`, `godot/PLAYTEST.md`, `DECISIONS.md`
- Test: extend `godot/tests/family_names_test.gd` with a table for `Words` parsing (no new file; the task asks
  for a loader test). Make the parser a static function on text so it can be tested without the file.

**Done means**
- The table test covers:
  - a missing file
  - a missing key -> fallback
  - an empty value -> fallback
  - `#` and `;` comment lines
  - leading, trailing and around-`=` spaces
  - a value containing `=` and `'`
  - `%d` kept
  - duplicate key (last wins)
- Pin ratcheted.
- A Grep over `godot/game/**/*.gd` for `"ROUND`, `"Round`, `MATCH"`, `"Play again"`, `"Main menu"`,
  `"Resume"`, `BANKED`, `"caught"`, `"freed"` and `FIRST TO` shows each only as a fallback argument to
  `Words.say`, or in the Settings, menu or lobby screens. Paste the result summary in PROGRESS.md.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: `VERIFY: healthy`.

**Do NOT**
- Rename sim identifiers, events, `round_number` or log/print strings (tools and debug HUD stay standard).
- Touch the Settings or main menu wording.
- Translate the family names.
- Build a localisation system.
- Take frames.
