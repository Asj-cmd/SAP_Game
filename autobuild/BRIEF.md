# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->

## PA-3 — Host left, guest dropped, wrong version

**Approach**
1. (a) Host leaves. Every leave path ends in `greybox_main._tear_down()` (`link.close()`, `_lobby.close()`)
   -> `MatchLink.close()` (`match_link.gd` ~1220) -> `EnetTransport.close()` (`enet_transport.gd` 232),
   which `destroy()`s the host at once, so guests wait for ENet's timeout. In `close()`: for every peer
   `peer_disconnect()` (a guest: its server peer), then `_host.flush()`, then destroy. A guest already
   turns the host's disconnect into `NetEvent.peer_left(HOST_PEER, "host went away")` (line 200);
   in `MatchLink._pump` (PEER_LEFT ~627) a guest losing HOST_PEER sets `failure = HOST_LEFT`, and
   greybox_main shows it through the existing `_return_to_menu(problem)` (line 578) as "The host left."
   Do the same for `SteamTransport.close()` (close the sessions with each peer) and make
   `LoopbackTransport.close()` tell the other end, so the contract matches.
2. (b) Guest drops mid-match. Seats already go ABSENT then VACATED with a bot (`net/lobby.gd`,
   `net/lobby_seat.gd`, grace from `reconnect_grace_seconds`). Find where the host keeps applying the
   absent player's last intent and replace it with an empty (stopped) intent from the moment the seat
   goes ABSENT. Show a short HUD notice to everyone ("<name> dropped. A bot takes over in 8 s",
   then "<name> is back" / "A bot took <name>'s place") via the existing toast/feedback path
   (`game_feedback.gd` or `match_hud.gd`). Make the lobby/HUD seat label read the seat's occupancy
   so a VACATED seat shows as a bot (check whether `LobbyState` carries occupancy; if not, add it and
   bump `LobbyState.VERSION` 10 -> 11).
3. (c) Wrong version. `MatchChannel.frame_hello(token, player)` gains the game version string
   (`application/config/version`) plus a protocol number. The host compares; on mismatch it sends a new
   reliable `TAG_REFUSE` (next free tag number; body: the host's version) and disconnects that peer.
   The guest shows "Different version: you have X, the host has Y. Both players need the same
   version." Also guest-side: a `TAG_LOBBY` whose version byte is not this build's `LobbyState.VERSION`
   (a newer guest meeting an older host that ignores the field) fails with the same message.
4. Words for all new texts in `godot/content/words.cfg`.

**Already decided**
- Host leaving = transport-level disconnect + flush (no extra "bye" message needed); the guest's
  screen is the existing return-to-menu problem screen with "The host left."; everyone goes back to
  the main menu, not the lobby.
- An absent guest's body stands still (empty intent) during the grace; jail and seizure rules for it
  are unchanged (it can still be seized; that is the sim's normal rule).
- Version check compares the full version string (exact match); protocol number = a new constant
  `MatchChannel.PROTOCOL` (start at 1). REVIEW in DECISIONS: the wording of the three messages and
  that a dropped body stands still.
- Hello stays backward-detectable: a hello with no version field = mismatch.

**Files likely touched**
`godot/net/enet_transport.gd`, `godot/net/steam_transport.gd`, `godot/net/loopback_transport.gd`,
`godot/net/session_transport.gd` (doc of `close()`), `godot/net/match_channel.gd`, `godot/net/lobby.gd`,
`godot/net/lobby_state.gd`, `godot/net/lobby_seat.gd`, `godot/game/greybox/match_link.gd`,
`godot/game/greybox/greybox_main.gd`, `godot/game/greybox/lobby_panel.gd`, `godot/game/greybox/match_hud.gd`
or `game_feedback.gd`, `godot/content/words.cfg`, `godot/tools/net_lobby.gd`, `godot/tests/transport_test.gd`,
`godot/tests/lobby_test.gd`, `autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`.

**Done means**
- Table cases in the existing `transport_test.gd` / `lobby_test.gd`: loopback close tells the other end;
  hello with same / different / missing version -> accepted / refused / refused; a LobbyState of another
  version -> "different version" failure; an ABSENT seat's intent is empty; a VACATED seat reads as bot.
  Counts ratcheted.
- Two instances, by logs and numbers: extend `godot/tools/net_lobby.gd` with a host-leaves case (guest sees
  PEER_LEFT within 2 s, not 30) and a version-mismatch case; keep its `SEAT KEPT` verdict line exactly
  (verify greps it). One `node autobuild/mp_walkthrough.mjs` run for the real-window host leave is enough
  (memory: it loads the machine; don't run verify at the same time).
- Full `node autobuild/verify.mjs` once at the end, healthy: net_smoke and 3 % loss ok, bot match
  identical (the sim is untouched). No frames.

**Do NOT**
- Add reconnect-after-host-loss, host migration, or matchmaking.
- Change the grace length, the bot takeover rule or anything in `sim/`.
- Run two verifies or verify + mp_walkthrough at once (net_smoke port collides).
- New test files, sweeps, frames.

## PA-4 — Split greybox_main.gd

**Approach**
1. Rename first, nothing else in that commit. Move files with node `fs.renameSync` (git rm/mv need
   approval), each with its `.uid` sidecar so `.tscn` uids stay valid:
   folder `godot/game/greybox/` -> `godot/game/match/`; `greybox_main.gd/.tscn` -> `game_main.gd/.tscn`
   (`class_name GreyBoxMain` -> `GameMain`, 29 uses); `greybox_level.gd` -> `match_level.gd`
   (`GreyBoxLevel` -> `MatchLevel`, 172 uses in ~50 files); `tests/greybox_level_test.gd` ->
   `tests/match_level_test.gd` and its key in `autobuild/test_baseline.json`. Update
   `run/main_scene` in `godot/project.godot` and the `res://` path in the `.tscn`. Replace class names
   with a node script (whole-word). Headless `--import`, then `node autobuild/verify.mjs --quick`.
2. Then split `game_main.gd` (4,064 lines, ~645 funcs) by moving functions verbatim into helpers that
   hold a back-reference `var main: GameMain` (composition; `game_main` keeps thin forwarding calls
   where other files call it):
   - `godot/game/match/match_render.gd` (the rendering block, about lines 2589-3548: actor views,
     animators, facings, opacity),
   - `godot/game/match/match_hud_driver.gd` (HUD refresh / strip / toasts wiring),
   - `godot/game/match/menu_flow.gd` (menus, lobby UI, settings open/close, leave paths),
   - `godot/game/match/end_flow.gd` (end sequence / results wiring),
   - `godot/game/debug/capture_posing.gd` (debug frame-capture posing, about 634-1208).
   One helper per step; after each, the game must parse (memory: a parse error stops the game while
   suites pass, so run `match_status` / a quick game run, not just suites).
3. Update living docs that name the old paths (`godot/CLAUDE.md`, `godot/PROJECT_MEMORY.md`,
   `godot/ARCHITECTURE.md`, `autobuild/README.md`, `CLAUDE.md` if any); leave PROGRESS.md and old
   DECISIONS entries as history.

**Already decided**
- Names: `game/match/`, `GameMain` / `game_main.tscn`, `MatchLevel` / `match_level.gd`,
  `match_level_test`. Log in DECISIONS (plain).
- No behaviour change: same signals, same order of calls in `_process` / `_physics_process` / input,
  same command-line flags. Helpers are RefCounted (or Node children only if they need `_process`);
  no autoloads added.
- Target: `game_main.gd` under ~1,500 lines; no new file over ~1,200.
- Commit after the rename and after each helper (part-commits; memory "concurrent workers").

**Files likely touched**
`godot/game/greybox/*` (all moved), `godot/game/greybox/greybox_main.gd` / `.tscn` / `greybox_level.gd`
(renamed), the ~50 files using `GreyBoxLevel`/`GreyBoxMain` (`godot/game/art/shell_builder.gd`,
`godot/tests/*`, `godot/tools/*`, `godot/game/debug/*`...), `godot/project.godot`,
`godot/tests/greybox_level_test.gd` (renamed), `autobuild/test_baseline.json`, new helpers listed above,
docs listed above, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`.

**Done means**
- `verify.mjs --quick` green after the rename and after the last helper; full
  `node autobuild/verify.mjs` once at the end, healthy, with every suite at its old count
  (`match_level_test` = old `greybox_level_test` 69), bot match **identical** (3v3 team_b 49 captures
  433 s; 1v1 team_b 9), symmetry 190/190, network ok, render counters unchanged (approach 426 draws).
- `grep -ri greybox godot --include=*.gd --include=*.tscn` finds nothing outside comments that explain
  history. Line counts of the files in PROGRESS.md. No frames.

**Do NOT**
- Change any logic, numbers, tuning, words or look while moving code; no "while I'm here" fixes.
- Rename the sim's classes or `sim/` files, or `MatchLink`, `MatchHud` and other non-greybox names.
- Delete `.uid` files or let Godot mint new uids (move them with their scripts).
- New tests, frames, sweeps.
