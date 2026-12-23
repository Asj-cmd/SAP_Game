# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-23: the top PROGRESS entry is PT22-9 (not a picture task), so no REDO step.
PT23-1 is the only open task in PLAN.md; briefed it. Earlier notes are in git history. -->

## PT23-1 — Join through playit.gg or ZeroTier

**Approach**
1. **Found while planning (fix it, it is the core of (a)):** a typed "1.2.3.4:41234" is broken today.
   `MatchLink.guest` (`match_link.gd` ~357) sends any code that contains ":" to `SessionHandle.parse`, which
   splits at the FIRST ":". So "1.2.3.4:41234" becomes backend "1.2.3.4", token "41234", and the ENet
   transport refuses it ("handle is not an enet session"). Only a full handle like "enet:1.2.3.4:24545" works.
2. Add a pure static `NetworkAddress.parse_typed(text: String) -> Dictionary` returning
   `{host, port, error}`. Trim the text. If it contains a space or the host is empty, set error. If
   there is no ":", the port is 24545. Otherwise split at the LAST ":" and require a whole number from 1
   to 65535. Leave codes and handles to the caller (see step 3).
3. In `_join_pressed` (`main_menu.gd` 779), in this order:
   - A text starting with `steam:`, `enet:` or `loopback:` passes through unchanged, as today.
   - Else a valid `LobbyCode.looks_valid` code passes through unchanged.
   - Else run `parse_typed`. On an error, show `join_problem(MatchLink.NOT_A_CODE)`.
   - Else get the IPv4 address: a numeric IPv4 (`NetworkAddress._is_ipv4`) is used as it is; otherwise call
     `IP.resolve_hostname(host, IP.TYPE_IPV4)`. If that gives "", show "Couldn't find that address. Check it
     with the host." (new Words key `join_no_such_address`) and return.
   - Then emit `join_chosen` with `"enet:%s:%d" % [ip, port]`. `MatchLink.guest` and the transport then need
     no change. `joins_this_computer` reads `token.get_slice(":", 0)`, which is the resolved IP, so
     "localhost" becomes 127.0.0.1 and still counts as this computer.
   Put the resolve in a small static `NetworkAddress.resolve(host) -> String` so a test can call it.
4. Join card: change the `_code` placeholder and the card's note in `_build_join` (499) to say that a code
   or an address both work. In `join_problem`, after `join_unreachable_tailscale`, add one line (key
   `join_unreachable_other`): "On playit.gg or ZeroTier, check the address with the host, and that their
   playit agent or ZeroTier is running."
5. Add `NetworkAddress.best_of_interfaces(interfaces: Array) -> Dictionary`, using the dictionaries that
   `IP.get_local_interfaces()` returns. It also returns `"all"`: an Array of `{address, label}`. Rank:
   Tailscale, then ZeroTier (the name or friendly name contains "zerotier", or the name starts with "zt" or
   "feth"; all case-insensitive), then home network, then 127.0.0.1. Point `best()` at it. Keep `best_of`,
   its notes and its tests exactly as they are. The ZeroTier note: "ZeroTier address - friends on your
   ZeroTier network can join."
6. Host card (`_build_multi` 439, pre-filled from `NetworkAddress.best()` at 451): under the Advanced
   address field, one note line per entry in `all`, like "100.101.2.3 (Tailscale)". Leave loopback out
   unless it is the only entry. Then the line, word for word: "Using playit.gg? Give friends your playit
   address instead." Use `_note_label` styling.
7. `godot/PLAYTEST.md`:
   - In section 1's opening, say Tailscale is one of three ways.
   - After section 1, add a playit.gg section (host only) and a ZeroTier section (everyone, with the Mac
     Privacy & Security > Allow step and the restart), with the steps as the PLAN lists them.
   - Look up the real button names with a quick fetch of the playit.gg and ZeroTier pages. Do not guess them.
   - Add rows for the new failures to "If it goes wrong".
8. Tests (step 9), then the two-window join (step 10), then verify once, then commit.

**Already decided**
- The parser, the resolver and the interface picker are static functions in `NetworkAddress`. No new
  `class_name`, so there is no class-list refresh or `--import` (if you add one anyway, see memory
  new-class-name-needs-import).
- The menu turns a typed address into an `enet:<ip>:<port>` handle text. `MatchLink.guest`,
  `SessionHandle.parse`, `LobbyCode` and `enet_transport.gd` are not changed. The host still listens on
  UDP 24545.
- Only IPv4 is resolved and connected to. A name that resolves to IPv6 only counts as not found.
- The resolve blocks the menu for up to a few seconds. That is accepted: no thread, no "looking up..." state.
- A "zt" or "feth" prefix, not "contains", so unrelated names are not picked up. Say so in `PROGRESS.md`.
- A ZeroTier address in a private range (for example 10.147.x.x) is labelled ZeroTier by its interface,
  not home network. An interface that matches no rule falls back to the address rules of `best_of`.
- New player text goes through `Words.say`, and every new key is also added to `godot/content/words.cfg`
  beside its neighbours.
- Log in `DECISIONS.md` as REVIEW: (1) the enet-handle route and the parse bug it fixes; (2) the zt/feth
  prefix rule and ZeroTier above a home address; (3) the resolve blocks without a lookup state.

**Files likely touched**
- `godot/game/match/network_address.gd`
- `godot/game/match/main_menu.gd`
- `godot/content/words.cfg`
- `godot/PLAYTEST.md`
- `godot/tests/transport_test.gd`, adding cases (the `best_of` table is at ~231)
- `autobuild/test_baseline.json` (`transport_test` is 63 today; raise it to the new count)
- `godot/game/debug/net_case.gd` and `autobuild/mp_cases.mjs`, for the two-window case
- `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**9. Tests:** table-driven, added to `transport_test.gd`:
- The parser: hostname with port, IPv4 with port, no port (24545), port 0, port 70000, "abc", empty, and a
  text with a space.
- The resolver: "localhost" gives an address starting "127."; "cashgrab-no-such-host.invalid" gives "".
- The interface picker on three lists:
  - Windows: friendly "ZeroTier One [8056c2e21c000001]" plus a 192.168 Ethernet.
  - Mac: `feth1234` at 10.147.17.5 plus `en0` at 192.168.1.20.
  - Linux: `ztabcd1234` plus `eth0`.
  - Plus Tailscale beside ZeroTier (Tailscale wins), and a `ztunnel`-style trap if you can find a real one.

**10. The two-window join:** `net_case.gd` already plays host and guest through the real menu. Its guest
calls `_game.menus._on_join(_code)` directly at ~302, which skips the Join card.
- Add a case `typed_address`: the guest sets the menu's `_code.text` to "127.0.0.1:24545" and calls
  `_join_pressed()`.
- The case passes when the guest is seated in the host's lobby. End it there.
- Add the case to `ALL` in `mp_cases.mjs`, and give its guest `--net-smoke-code=127.0.0.1:24545` instead of
  the printed code.
- Run only `node autobuild/mp_cases.mjs --case=typed_address`, never beside verify (they share port 24545).

**Done means**
- `transport_test` passes at its new count, and `test_baseline.json` matches it. `lobby_test` stays at 371.
- `mp_cases.mjs --case=typed_address` prints `ok`.
- A short code and "steam:<id>" still join as before (the existing tests and `net_smoke` in verify cover this).
- PROGRESS.md holds the exact text of the Join card, the host card and the new PLAYTEST sections. No pictures.
- Full `node autobuild/verify.mjs`, run ONCE at the end just before the commit, is healthy. A 3v3 tick-budget
  fail with an unchanged sim is machine load: rerun it once (memory tick-budget-gate-machine-load).

**Do NOT**
- Change the `LobbyCode` packing, `SessionHandle.parse`, the ENet transport or the host port.
- Remove or reword the Tailscale paths and notes.
- Touch `sim/`, bots or tuning.
- Take frames, sheets or sweeps, or run checker agents or workflows (the task says so).
- Run the other mp_cases (each takes about 10 minutes).
- Add IPv6 support, a UPnP or port-forward helper, or code that talks to playit.gg or ZeroTier.
- Edit the repository-root `PLAYTEST.md`.
- Run two verifies or mp_cases at once.
