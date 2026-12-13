# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->
<!-- Planner 2026-12-12: top PROGRESS entry is PA-7 (no frames task): no REDO step. -->

## PT15-2 — Kid Swap and words

**Approach**
1. One source of truth: a static `TeamTell.active_kid_swap() -> bool` that returns the match's value
   while a match or lobby is live (a static `match_kid_swap: int = -1` override; -1 = none) and the saved
   `TeamTell.current().kid_swap` otherwise. Add `ArtTheme.member_of(team, slot) -> FamilyMember` that
   calls `member_for(team, slot, TeamTell.active_kid_swap())`.
2. Replace every naming / drawing / icon call: the `false` callers (`family_lineup.gd:309`,
   `game_main.gd:901` and `:967`, `lobby_panel.gd:439`, `main_menu.gd:501`, `menu_backdrop.gd:117`) and
   the `TeamTell.current().kid_swap` callers (`match_hud.gd:276`, `match_render.gd:398`, `:606`, `:884`).
   `match_hud.strip_states` may keep its `kid_swap` parameter (testable); feed it the active value.
   Grep `member_for(` afterwards: only `member_of` and tests should call it.
3. Sync: `LobbyState` gains `kid_swap` (one byte, 0/1) after `bot_difficulty`; `VERSION` 11 -> 12; update
   the layout comment (around line 61) and `lobby_test`'s hand-built frames. `MatchLink.lobby_view()`
   (line 978) sets it like `bot_difficulty`: a guest returns `_lobby_heard.kid_swap`, a host / solo its
   own saved setting. The link sets `TeamTell.match_kid_swap` when a lobby or match starts and when a
   lobby frame is heard; `MenuFlow` resets it to -1 on return to the title.
4. Guest: F8 (`game_main.gd` about line 1367) and the Settings checkbox write only the saved setting.
   The Settings note for Kid Swap: "Host's choice in multiplayer." (a `words.cfg` key).
5. Words: `play_again` "Another raid" -> "Another feud" and the lowercase "another raid" in `way_on_host`
   (`godot/content/words.cfg`); `HOW_TO_PLAY.md` and `godot/PLAYTEST.md` where the button is named
   (grep "Another raid" / "another raid").
6. `DECISIONS.md`: new rows superseding P2-4 (team tell never synced: Kid Swap now is), PT4-2 / PT4-3
   (names without kid swap) and PT6-7 ("Another raid").

**Already decided**
- Kid Swap is presentation only: nothing in `sim/`, no `GameModeDef`, no digest, no symmetry impact.
- The saved key in `[team_tell_2]` is kept. Identical + wristband stays per machine, never synced.
- The ending's roles stay by slot (`end_set.gd`); only its names line follows the swap.
- Log the sync as REVIEW ("Kid Swap is the host's choice in multiplayer").

**Files likely touched**: `godot/game/art/team_tell.gd`, `godot/game/art/art_theme.gd`,
`godot/game/match/family_lineup.gd`, `game_main.gd`, `lobby_panel.gd`, `main_menu.gd`,
`menu_backdrop.gd`, `match_hud.gd`, `match_render.gd`, `menu_flow.gd`, `match_link.gd`,
`settings_panel.gd`, `godot/net/lobby_state.gd`, `godot/content/words.cfg`, `HOW_TO_PLAY.md`,
`godot/PLAYTEST.md`, `DECISIONS.md`, tests `lobby_test.gd`, `match_status_test.gd`,
`player_settings_test.gd`, `autobuild/test_baseline.json`.

**Done means**
- Tests (tables, existing files): for kid swap on and off, family A and B, slots 0-3 at 2v2/3v3/4v4, the
  name `FamilyLineup.slot_words` / roster gives equals the member the body uses (`match_status_test`);
  the lobby frame round-trips `kid_swap`, a v11 frame is refused, a guest's `lobby_view` reports the
  host's value whatever its own setting (`lobby_test`); the saved setting is untouched by the match
  value and the override clears back to the saved one (`player_settings_test`). Counts raised in each
  file's `EXPECTED_CHECKS` and in `test_baseline.json`.
- `grep -n "member_for(" godot/game` shows only `art_theme.gd`; `grep -rn "Another raid"` finds nothing
  in `words.cfg` or the docs (history in PROGRESS / DECISIONS rows excepted).
- Every changed script parsed with `--check-only`. Full `verify.mjs` once at the end: healthy, symmetry
  190/190, bot match identical, net all ok.

**Do NOT**: change who plays which slot in the sim; change `end_set.gd`'s roles; sync wristband or the
other team-tell options; rename the saved settings section; capture frames; touch the receipt layout
(PT15-4).

## PT15-3 — Hide the HUD after the match

**Approach**
1. Today `MatchHudDriver._update_hud` (`game/match/match_hud_driver.gd` lines 85-145) hides the match HUD
   only while `main._end.running`; between MATCH_END and the sequence start, and on the receipt (where
   `_match_hud.compact` keeps the score bar, line 120), it shows. Also check the banner, the event lines
   (`main.feedback`), the guide, `_tell_overlay` (minimap / markers), the reach ring and route pips.
2. Add one pure rule: `static func hud_hidden_after_match(phase: SimWorld.MatchPhase, sequence: bool,
   results_visible: bool) -> bool` (true from MATCH_END, through the sequence, the front page PT15-15 will
   add, and the receipt; false once the rematch leaves MATCH_END). Use it in `_update_hud` for
   `_match_hud`, `_headline` (but leave the pilot's headline text set), `_banner`, the event lines,
   `_guide` and `_tell_overlay.in_match`. Drop the receipt's `compact` mode use (the HUD is simply off).
3. The 3D match tells drawn by `MatchRender` (reach indicator, route pips, team-tell markers) hide on the
   same rule; the end set is its own scene, so only check nothing from the house shows over it.
4. Solo, host and guest all read the same confirmed `outcome_world()` phase, so one rule serves all.

**Already decided**
- Hidden from the first MATCH_END frame (not only once the sequence starts). Back as soon as the phase
  leaves MATCH_END (rematch countdown / lineup). This replaces PT6-11 REDO's compact HUD over the receipt:
  log a `DECISIONS.md` row (plain, not REVIEW).
- The debug HUD (F1) is unaffected; the results panel and its button are of course still shown.

**Files likely touched**: `godot/game/match/match_hud_driver.gd`, maybe `godot/game/match/match_render.gd`
(reach / pips), `godot/game/match/match_hud.gd` (if `compact` becomes dead, leave it or remove cleanly),
`godot/tests/match_status_test.gd`, `autobuild/test_baseline.json`, `DECISIONS.md`.

**Done means**
- `match_status_test` table on `hud_hidden_after_match`: PLAYING -> shown; ROUND_END -> shown;
  MATCH_END before the sequence -> hidden; sequence running -> hidden; receipt visible -> hidden;
  WAITING / COUNTDOWN after a rematch -> shown. `EXPECTED_CHECKS` and baseline raised.
- Changed scripts parsed with `--check-only`. Full `verify.mjs` once at the end: healthy, bot match
  identical.

**Do NOT**: redesign the receipt or move its content (PT15-4); add a front page (PT15-15); add fades
(PT15-6); change any phase timing in `sim/`; capture frames.
