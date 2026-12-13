# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->
<!-- Planner 2026-12-12: top PROGRESS entry is PA-7 (no frames task): no REDO step. -->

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
