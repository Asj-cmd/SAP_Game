# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT11-7 — Lobby for hosts

**Approach**
1. Model first, in `net/lobby.gd` (pure, no transport): add `locked: bool`, `kicked: PackedStringArray`
   (identities), and three host-only calls that return "" or a refusal text like `choose` does:
   - `host_move(identity, team, slot)`: put that player on an empty or filler-bot seat of EITHER family
     (the host may cross families; players still may not, PT8-4); the old seat empties; `chosen = true`.
   - `host_swap(identity_a, identity_b)`: two people's seats exchange (any families); both `chosen = true`.
   - `kick(identity)`: clear their seat, add them to `kicked`; `admit` of a kicked identity returns no seat.
   - `set_locked(on)`: while locked, `choose`, `host_move` and `host_swap` all refuse with
     "the host has locked the teams". GATHERING only for all four (else "the match has started").
2. `net/lobby_state.gd` → version 7: one `locked` byte after the title seed. Bump `VERSION`, update the
   layout comment, decode rejects other versions as today.
3. Join name at once: `MatchChannel.frame_hello(token, player)` carries the typed player name
   (layout: one length byte, the token, then the name as UTF-8); add `player_of(body)`; `token_of` reads
   the new layout. `MatchLink._admit` takes the name and calls `lobby.rename(token, name)` instead of
   `DEFAULT_PLAYER`, so the host's card shows it in the same frame the guest is seated. Keep the
   `introduce` frame after TAG_SEAT (harmless, covers reconnects).
4. Kick on the wire: new `MatchChannel.TAG_KICK = 7` (empty body). Host: `lobby.kick`, send TAG_KICK to
   that peer, release/refill as `_after_seats_moved` does, `publish_lobby()`, then ignore that peer's
   frames. A kicked identity that says HELLO again gets TAG_KICK again. Guest on TAG_KICK:
   `failure = KICKED` ("the host removed you from the lobby"), which already returns it to the menu.
   No new transport method (no per-peer disconnect on SessionTransport; the guest closes itself).
5. `MatchLink`: `host_move`, `host_swap`, `kick`, `set_locked` wrappers (host only, lobby only), each
   followed by `_after_seats_moved()` / `publish_lobby()` like `request_member`.
6. UI, `game/greybox/lobby_panel.gd` (host mode only): clicking a card held by ANOTHER player selects it
   (mustard edge). With a card selected: click an empty/bot card = move, a person's card = swap, the same
   card = deselect. With nothing selected, clicking an empty/bot card is the host's own pick as today.
   Under the columns: a "Kick <name>" button shown only while another player's card is selected, and a
   "Lock teams" checkbox. A guest's panel shows "Teams locked by the host" and its cards are disabled
   while `view.locked`. New signals → handlers in `greybox_main.gd` next to `_on_member_chosen`.
7. Clipboard: `LobbyCode.looks_valid(text) -> bool` (strip, uppercase, `decode(text) != null`).
   `MainMenu.show_join()`: if the code box is empty and `DisplayServer.clipboard_get()` passes, fill it.
   `_join_pressed` checks `looks_valid` first and shows the bad-code message on the card, without launching.
8. Clear failures: when a join fails after launch (`link.failure` = "that is not a session code",
   `UNREACHABLE`, kicked), `greybox_main` reopens the menu ON THE JOIN CARD with the message in
   `_join_error` and the code kept (today `_menu.open(problem)` shows it on the title card).
9. Table cases in `tests/lobby_test.gd`, `HOW_TO_PLAY.md` lobby section, words, verify, commit.

**Already decided**
- Lock also marks every seated person `chosen = true`, so Start's Random draw moves nobody: "seats stop
  changing" means exactly that. Unlocking does not undo it. A new player may still JOIN while locked
  (an open seat is still filled), so a locked lobby is not a closed one. Log as **REVIEW**.
- The host cannot kick itself; kicking is lobby-only (GATHERING), not mid-match. A kick lasts until the
  host leaves the lobby (the `kicked` list lives in the Lobby, not saved). Log as **REVIEW**.
- Host move/swap may cross families (the host is arranging the teams); player picks keep PT8-4's rule.
  Log as **REVIEW**.
- Clipboard fill only when the box is empty, only on opening the Join card, never overwrites typing.
- Words (in `content/words.cfg`, with fallbacks in code): `lobby_lock` "Lock teams", `lobby_locked`
  "Teams locked by the host", `lobby_kick` "Kick %s", `join_bad_code` "That code doesn't look right.
  Check it with the host and try again.", `join_unreachable` "Couldn't reach the host. Check the code,
  and that the host is still in the lobby.", `join_kicked` "The host removed you from the lobby."
- No balance, bot or sim change. Nothing here enters the snapshot, input stream or world hash.

**Files likely touched**
- `godot/net/lobby.gd`, `godot/net/lobby_state.gd`, `godot/net/match_channel.gd`, `godot/net/lobby_code.gd`
- `godot/game/greybox/match_link.gd`, `godot/game/greybox/lobby_panel.gd`,
  `godot/game/greybox/main_menu.gd`, `godot/game/greybox/greybox_main.gd`
- `godot/content/words.cfg`, `godot/tests/lobby_test.gd`, `autobuild/test_baseline.json` (lobby_test 187 → new count)
- `HOW_TO_PLAY.md` (repo root), `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- `lobby_test` gains one table-driven function (or cases in `_test_seat_taking`) covering: move to an
  empty seat, move to a bot seat, move across families, swap two players, kick (seat empties, re-admit
  refused), lock (`chosen` set), `choose` / `host_move` / `host_swap` refused while locked, unlock lets
  them through, all four refused after `begin()`. `_test_lobby_state` round-trips `locked`, and a
  version-6 body decodes to null. Clipboard cases for `looks_valid`: a real encoded code, the same with
  dashes/spaces/lowercase, "", "hello", a code with one bad character. Baseline 187 → the new count.
- `node autobuild/mp_walkthrough.mjs` runs host + guest to the end: both reports present, exits 0,
  the host's log shows the guest's typed name on its seat before the first lobby round trip. Report
  the numbers in `PROGRESS.md`.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: tests ok (lobby_test at the
  new count), symmetry, bot match, tick budget, net_smoke all ticks agree.
- No frames, sheets, sweeps or probes for this task.

**Do NOT**
- Add a disconnect/kick method to `SessionTransport`, `EnetTransport`, `SteamTransport` or the loopback.
- Touch `sim/`, bots, tuning, the snapshot or the command codec.
- Write tests for `lobby_panel` / `main_menu` (UI is not tested); no new test files.
- Capture frames or run the pilot solo; no second verify "to be sure".
- Rebuild the lobby panel's look; add only the selection edge, the Kick button and the Lock checkbox.
