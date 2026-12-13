# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->
<!-- Planner 2026-12-12: top PROGRESS entry is PA-7 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13: top PROGRESS entry is PT15-3 (no frames task): no REDO step. -->

## PT15-4 — One-bill receipt

**Approach**
1. Read `game/match/results_panel.gd` whole (receipt rows `receipt_rows`, `stat_cards`, `receipt_facts`,
   `print_steps`, `_build` / `_add_row` / `_add_card`) and `game/match/match_tally.gd`.
2. Tally first (presentation only, `MatchTally`): per raid also keep BOTH families' banked bundles (today
   `_raid_result` keeps winner + lead only). Per actor add `jail_ticks` (ticks spent captured while a raid
   is played), `dropped_busted` (bundles it was carrying on the look it turned captured; `_carrying` is
   there) and `best_getaway_ticks` (from the tick the stasher last picked that bundle up to the tick it
   came to rest in its family's cash room; smallest per actor). Reset as the other counters are.
3. Replace `receipt_rows` + `stat_cards` with one pure `bill_rows(...)` returning the row list, in order:
   SHOP (CASH GRAB, date · time · No. NNNNNN), rule, one RAID line per raid played, rule, a HEAD row with the
   two family names (in their colours), three TABLE rows (Busts made, Rescues, Time in jail mm:ss = family
   sum), rule, TOTAL BUNDLES row (both columns), STAMP (WINNER · <family>, once), MVP line, RECORD line,
   SIGNOFF, barcode.
4. Delete the room lines, bail, fines, the silly charge, "Change due", "Cashier", the stats cards and their
   steps/consts (`CARD_*`, `STATS_*`, `STEP_CARDS`, `MAX_ROOM_LINES`, `room_lines`, `charge_line`,
   `BUILT_IN_CHARGES`, the `[charges]` section of `content/receipt_lines.cfg`, unused `receipt_*` /
   `room_*` words). Keep `lifts_by_room` in the tally only if something else reads it; otherwise remove it.
5. One centred paper column (centre 0.5, width ~540), buttons under it. Keep `print_steps` / `state_at` /
   the counting / the stamp thump; numbers in the table and totals count up; the 7 s print limit stays.
6. Add a `results` screen to `--layout-report` (`game/debug/layout_report.gd`, using the same sample facts
   as `--capture-screen=results` / `capture_facts`) and run `node autobuild/layout_check.mjs
   --sizes=1366x768,1920x1080 --screens=results`.
7. Table test in `match_status_test`, DECISIONS rows, then the capture set, then verify once, commit.

**Already decided**
- Raid line: "Raid 1 · <winner family> 7 – 2", the scores in column order (left family first, as the
  table), not winner first; a drawn raid "Raid 2 · Draw 3 – 3". A drawn raid replayed under the same number
  still gets its own line (number = position in `raids()`).
- TOTAL BUNDLES per family = `MatchTally.total_banked(raids, team)` and must equal the sum of that family's
  per-raid scores on the raid lines; the test asserts it for every case.
- MVP line: "MVP · <role> <name> · <why>" (why from the counts, `mvp_note`); "MVP · nobody scored" when the
  MVP rule picks nobody. Names and roles via `ArtTheme.member_of` / `FamilyLineup.slot_words` (PT15-2).
- Record line: candidates that have a value: fastest getaway (seconds, 1 decimal), longest stay in jail
  (mm:ss, one player), most bundles dropped when busted (one player, count >= 2). Pick the most notable by
  ratio to a yardstick (getaway 20 s / seconds; jail seconds / 60; dropped count / 2), ties by
  `receipt_picks(seed)`; none -> line left out. Yardsticks are consts in `ResultsPanel`. REVIEW.
- Sign-off from `content/receipt_lines.cfg` `[lines]` via the existing seeded pick (not the ending caption).
- Button stays "Another feud". No new font, no confetti (D2). Paper / ink colours as now.
- Log in DECISIONS: one **REVIEW** row for the bill layout and record rule, superseding PT14-6's layout,
  picks and timing rows (606-609) and PT11-6 / PT12-3 where they conflict.

**Files likely touched**
`godot/game/match/results_panel.gd`, `godot/game/match/match_tally.gd`, `godot/content/receipt_lines.cfg`,
`godot/content/words.cfg`, `godot/game/debug/layout_report.gd`, `godot/game/debug/capture_posing.gd` /
`frame_capture.gd` (capture facts, only if they feed the removed rows), `godot/game/match/game_main.gd`
(only where it passes facts to `show_for`), `godot/tests/match_status_test.gd`, `autobuild/test_baseline.json`,
`autobuild/frames/pt15_4/shoot.mjs` (new, copy of `frames/pt14_6/shoot.mjs`), `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `match_status_test` table: at least a 2v2 win, a 3v3 with a drawn raid, a 4v4 where nobody scored; for
  each, the row list in order, every number once, TOTAL = sum of raid scores per family, table rows = sums
  of member stats, no room / bail / fine / charge / change / cashier text anywhere. The new tally counters
  (jail ticks, dropped when busted, getaway) on a small hand-built world. Baseline raised, never lowered.
- `layout_check --sizes=1366x768,1920x1080 --screens=results`: 0 off-screen / overlap.
- Changed scripts pass `--check-only`. Full `node autobuild/verify.mjs` ONCE at the end: healthy, bot
  match identical (presentation only).
- **Capture set (one, at the end):** `node autobuild/frames/pt15_4/shoot.mjs` -> `results_done_1366.png`
  (1366x768) and `results_done_1920.png` (1920x1080), finished screen, `--capture-screen=results`, 3v3.
  Each must show: one paper column with CASH GRAB header + date/No., the raid lines, the two-column table
  with both family names as heads, TOTAL BUNDLES, the WINNER stamp once and not over text, MVP and record
  lines, sign-off, barcode, buttons below the paper, nothing clipped, no stats cards on the left. Open both
  with Read and describe them in PROGRESS. **At most one redo.**

**Do NOT**
- Touch `sim/`, the snapshot, the net wire or `LobbyState` (counts come from the confirmed world).
- Add a new test file, run sweeps or extra capture sets, or shoot mid-print frames.
- Keep the stats cards "just in case", or add new jokes / charges.
- Change the end sequence, its caption, the HUD hiding (PT15-3) or the button words.

## PT15-5 — Ping

**Approach**
1. `SessionTransport` (`godot/net/session_transport.gd`) gets two methods with safe defaults:
   `round_trip_ms(peer: int) -> int` (-1 = unknown) and `packet_loss(peer: int) -> float` (0..1).
2. `ENetTransport`: from the peer's `ENetPacketPeer.get_statistic(PEER_ROUND_TRIP_TIME)` and
   `PEER_PACKET_LOSS / ENetPacketPeer.PACKET_LOSS_SCALE`. `LoopbackTransport`: settable
   `fake_round_trip_ms` / `fake_packet_loss` per peer (default 0 / 0). `SteamTransport`: -1 / 0 for now.
3. `LobbyState` v13: each `Seat` gets `ping_ms` (uint16; 0xFFFF = unknown; bots and the host's own seat
   unknown); the host fills it from `round_trip_ms` of that seat's peer in `lobby_view()`. Update the
   layout comment and `lobby_test`'s hand-built bodies; v12 bodies refused.
4. Lobby refresh: `publish_lobby` is called on events only today. Add a once-a-second host timer in the
   lobby phase that republishes ONLY when some seat's shown ping changed by >= 5 ms or changed band.
   Never during a match.
5. `lobby_panel.gd`: ping next to each human name: "42 ms" green < 80, yellow < 150, red >= 150; bots
   "BOT"; host's own seat shows nothing. A guest's own seat shows its own measured ping to the host.
6. In-match (multiplayer only, not solo / practice): a small dot by the clock plate in `match_hud.gd`
   (band colour), ms shown while Tab (map) is held. Guest: its RTT to the host. Host: the worst guest's.
   A short event line / notice "Slow connection (240 ms)" or "Losing packets" when ping > 200 ms or loss
   > 2 % held for 2 s, at most once per 10 s. Hidden after the match by PT15-3's rule.
7. Pure statics for the rules (band of ms, notice yes/no from ms, loss, seconds held, seconds since last),
   table-tested; then DECISIONS, verify once, commit.

**Already decided**
- Bands: green < 80, yellow 80-149, red >= 150; unknown shows "—" in grey. Notice thresholds 200 ms /
  2 % loss, 2 s hold, 10 s repeat gap. Colours from the existing `UiTheme` palette, not new hues.
  Colour-blind safe: the ms text is always next to the dot in the lobby. REVIEW (the in-match dot).
- Ping is presentation only: never in `GameModeDef`, any digest, the sim, or rules.
- Rules live as statics on `MatchLink` (no new class_name, avoiding the `--import` step).
- Log in DECISIONS: LobbyState v13 + refresh rule; the dot/notice as REVIEW.

**Files likely touched**
`godot/net/session_transport.gd`, `godot/net/enet_transport.gd`, `godot/net/loopback_transport.gd`,
`godot/net/steam_transport.gd`, `godot/net/lobby_state.gd`, `godot/game/match/match_link.gd`,
`godot/game/match/lobby_panel.gd`, `godot/game/match/match_hud.gd`, `godot/game/match/match_hud_driver.gd`,
`godot/content/words.cfg`, `godot/tests/lobby_test.gd`, `godot/tests/transport_test.gd`,
`godot/tests/match_status_test.gd` (or `player_settings_test.gd`) for the rule table,
`autobuild/test_baseline.json`, `DECISIONS.md`, `HOW_TO_PLAY.md` (one line), `PROGRESS.md`.

**Done means**
- `lobby_test`: ping round trip per seat, unknown, v13 minimal body decodes, v12 refused; the host's
  `lobby_view` reads the loopback's fake ping per seat. Rule table: bands at 0 / 79 / 80 / 149 / 150 / -1,
  notice at 199 vs 201 ms, 1.9 s vs 2.1 s held, loss 1 % vs 3 %, repeat gap; hidden for solo / practice.
  Republish rule: unchanged pings -> no frame, a band change -> a frame.
- `transport_test` still passes the contract on every backend (defaults hold).
- Full `node autobuild/verify.mjs` ONCE at the end: healthy; net_smoke ticks agree, bot match identical.
- No frames.

**Do NOT**
- Send lobby frames every tick or during a match; add ping to the per-tick channel.
- Write a custom ping packet (ENet already measures RTT).
- Touch `sim/`, prediction, reconcile or `NetStats` semantics (it stays debug only).
- Bot work, sweeps, a new test file, frames.

## PT15-6 — Transitions

**Approach**
1. One fade overlay owned by `GameMain`: a CanvasLayer above every UI layer with a full-screen black
   ColorRect, `mouse_filter = MOUSE_FILTER_IGNORE`, no focus. Script `game/match/screen_fade.gd`
   (`extends CanvasLayer`, NO class_name; preload it), with a pure static `alpha_at(elapsed) -> float`.
2. A screen change switches the screen AT ONCE; the overlay jumps to 0.85 and fades to 0 over 0.25 s on
   top of the new, already live screen (a fade-in, never a fade-out-then-switch). So input and the match's
   start tick never wait.
3. Call `cover()` where screens change: `MainMenu` card switches (title / setup / multi / join / settings
   / howto / credits), `MenuFlow._launch` / `_return_to_menu` / lobby open, lineup start, match start,
   end sequence start (`end_flow.gd`), results shown (`results_panel.show_for`).
4. Pause and settings: `UiTheme.open_layer` already fades + rises on open; add `UiTheme.close_layer`:
   the game gets input and unpauses immediately, the layer's content fades out over 0.15 s with its
   mouse_filter set to IGNORE, then hides. Use it in `pause_menu.gd` and the settings page.
5. Hover sound: in `GameAudio` (where buttons' `pressed` connect to `play_ui`, ~line 149) also connect
   `mouse_entered` and `focus_entered` (pad / keyboard focus only, not the focus a click gives) to a new
   `play_ui_hover`, on its own player so it never cuts a click.
6. Focus highlight: a `focus` StyleBox on the theme's buttons in `ui_theme.gd`: a plain 3 px outline in
   the ink/accent colour already used, corner radius as the button; plus the hover scale on
   `focus_entered` / `focus_exited` like the mouse.
7. Table test, `layout_check` default screens, verify once, commit.

**Already decided**
- Fade: 0.25 s, from 0.85 black, ease-out; pause/settings close 0.15 s; open as today. REVIEW (timings).
- Hover sound: the existing `ui_click.ogg` at pitch 1.5, -20 dB, Effects bus as the click (no new asset,
  no download). Not repeated within 0.06 s. REVIEW.
- No fades inside the match (round to round, jail, countdown) and none between a raid and the next.
- Log in DECISIONS: the fade-in-only rule (why: never delays input) and the REVIEW rows above.

**Files likely touched**
`godot/game/match/screen_fade.gd` (new), `godot/game/match/game_main.gd`, `godot/game/match/menu_flow.gd`,
`godot/game/match/main_menu.gd`, `godot/game/match/lobby_panel.gd`, `godot/game/match/pause_menu.gd`,
`godot/game/match/settings_panel.gd`, `godot/game/match/end_flow.gd`, `godot/game/match/results_panel.gd`,
`godot/game/match/ui_theme.gd`, `godot/game/audio/game_audio.gd`, `godot/tests/player_settings_test.gd`,
`autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `player_settings_test` table: `alpha_at` at 0 / 0.125 / 0.25 / 0.4 s (0.85 -> 0, never above 0.85);
  the overlay's mouse_filter is IGNORE and it never takes focus; a `cover()` during a fade restarts it;
  the match start tick / clock does not read the fade (state the start tick with and without a cover).
- `node autobuild/layout_check.mjs` (default screens): 0 off-screen / overlap.
- New script passes `--check-only`. Full `node autobuild/verify.mjs` ONCE at the end: healthy, bot match
  identical, tick budget within gate.
- No frames.

**Do NOT**
- Delay any screen switch, `start` press or the match countdown until a fade ends; pause the tree for it.
- Add a class_name (needs an import step), an autoload, shaders, or particle/confetti effects (D2).
- Fade in-match HUD events or the end sequence's own scenes.
- Download sounds, sweeps, new test files, frames.
