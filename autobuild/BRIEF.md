# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT6-1 — Random pick

**Approach**
1. Trace the solo path end to end by reading the code, before writing anything:
   `main_menu.gd` `_chosen_member()` (index 0 = "Random" → `Lobby.RANDOM` = -1) → `greybox_main.gd`
   `_on_solo` → `_launch` → `link.seat_local(name, _wanted_member)` (line ~1123) → `Lobby.admit(..., wanted)`
   → `_begin_match` → `MatchLink.start_from_lobby()` → `Lobby.resolve_random(_member_rng)` →
   `_after_seats_moved()` → `_follow_seat()`.
2. Suspects, in the order to check them: (a) `admit` ignores or misuses `wanted`, or sets `chosen = true`
   for a Random player, so `resolve_random` skips them; (b) bots already sit on the family when
   `resolve_random` runs (in solo, is the bot fill before or after it? any `is_persons()` bot seat would
   become a "drawer" and shuffle with the human); (c) the body moves in the lobby but the camera / local
   actor keeps the old actor id, or the draw happens and is then undone by a second `_after_seats_moved`
   or a rematch path where `phase != GATHERING` so nothing is drawn; (d) the menu saves the last
   resolved member as the "kept" choice; (e) slot→member words (`FamilyLineup.slot_words`) disagree with
   the actor's real member, so "mom" is shown for what is really slot 0. Mom = slot 1, so "always the
   second seat" is a strong hint (e.g. the human is admitted to slot 0, cleared, and lands on the next
   place every time because `places` loses an entry before the draw).
3. Write the table test FIRST in `godot/tests/lobby_test.gd` so it fails on the bug: build a 4-member
   lobby (team size 4, both families), seat one human on Random through the same calls the game makes
   (`admit` with `Lobby.RANDOM`, then the bot fill if the game does it before the draw, then
   `resolve_random`), 400 times, each with a fresh `RandomNumberGenerator` seeded `1..400` (deterministic,
   no flake), and count which slot the human ends on. Second case: two humans on one family, both Random,
   400 seeded draws, check each human's spread and that they never share a slot. Third: 2v2 and 3v3
   offer only their own members.
4. Fix the cause at its source (lobby or match_link, whichever it is). If the cause is in `game/`
   (camera/actor follow), fix it there and keep the test at the lobby/link level.
5. Ratchet `lobby_test`'s pin in `autobuild/test_baseline.json`.

**Already decided**
- Fair band: each member 20 %–30 % of 400 draws (80–120) with 4 members; for 3 members 26.7 %–40 %
  (≈107–160); for 2 members 40 %–60 %. Log the band in `DECISIONS.md` (plain log line, not REVIEW).
- The RNG stays the host's own `_member_rng` (never the sim's); randomize once per link is fine unless it
  is the cause.
- Say in `PROGRESS.md` exactly what the cause was (file, line, why it always gave mom).

**Files likely touched**
- `godot/net/lobby.gd` (`admit`, `resolve_random`, `_next_open_seat`)
- `godot/game/greybox/match_link.gd` (`seat_local`, `start_from_lobby`, `_after_seats_moved`)
- `godot/game/greybox/greybox_main.gd` (`_begin_match`, `_follow_seat`) — only if the cause is there
- `godot/game/greybox/main_menu.gd` — only if the saved choice is the cause
- `godot/tests/lobby_test.gd`, `autobuild/test_baseline.json`

**Done means**
- The new `lobby_test` cases fail on the old code (say so) and pass after the fix; every member in band.
- Full `node autobuild/verify.mjs` run ONCE at the end, just before committing: `VERIFY: healthy`
  (all suites at their pins, symmetry, bot match, tick budget, network).

**Do NOT**
- No repeated game launches, probes or sweeps to "see" the distribution; the table test is the instrument.
- Do not move the draw into the sim or use the match seed; do not change the lobby message format
  unless the cause demands it (then keep net smoke green).
- No other lobby features, no menu restyling, no bot work.

## PT6-2 — Small bugs from the screenshots

**Approach**
1. (a) Jail spots, in the sim: `godot/sim/systems/capture_system.gd`. Today every prisoner gets the same
   `_holding_spot(world, jail)` (line ~142). Replace with `_holding_spot(world, jail, index)`: build an
   ordered list of distinct spots on the pen's lowest floor (same candidate rule as now: surface stances
   inside the jail zone at the lowest height), sorted by distance to the pen centre, ties toward the
   world's middle, then node index (the existing turn-invariant tie-break, so both houses mirror).
   Greedily keep a spot only if it is at least `jail_spot_spacing` from every kept spot; stop at 4.
2. The index for a new prisoner is the lowest spot index not held by a body currently captured in that
   jail (loop actors in id order). Freed prisoners leave their spot empty; nobody shuffles.
3. If the pen yields fewer spots than needed, reuse from the start (never crash) and say so in PROGRESS.
4. Table test in `godot/tests/capture_system_test.gd`: 1, 2, 3, 4 prisoners in each jail → all spots
   distinct, pairwise ≥ spacing, inside the jail zone, on its floor, the team_b spots are the half-turn
   twins of team_a's, same result on a second run; plus one free-then-recapture case (lowest free index).
5. (b) Markers: in `greybox_main.gd` where `_tell_overlay` is fed (~line 1986–2030), stop drawing team
   marks while `_lineup.active` is true (e.g. `_tell_overlay.marks_hidden = _lineup.active`, checked at
   the top of `TeamTellOverlay._draw_marks`). They "follow the mouse" because the chase camera turns
   with the mouse while the lineup camera shows the frame.
6. (c) Banner: `_headline` is anchored top-wide at `offset_top = 180` (`greybox_main.gd` ~2846), which
   lands over the lineup / end figures. Move it into the top band: `offset_top` ≈ 6 % of viewport height,
   under the cash bar and clear of the map card / family strip area, computed from the viewport (not a
   fixed 180). Check against the cash bar's bottom so it never overlaps the bar.
7. Ratchet the `capture_system_test` pin.

**Already decided**
- `jail_spot_spacing` = 70 (cm, drawn figure width plus a gap; the sim body radius is 20) in content
  data: add it to `godot/content/tuning/tuning_def.gd` (default 70) rather than a code constant. Log it
  in `DECISIONS.md` as REVIEW (looks).
- Spots are sim state only through the prisoner's `position`; no new field, so no snapshot format bump
  unless you find you need one (then bump and keep net smoke green).
- Banner position is a plain log line, not REVIEW.

**Files likely touched**
- `godot/sim/systems/capture_system.gd`, `godot/content/tuning/tuning_def.gd`
- `godot/tests/capture_system_test.gd`, `autobuild/test_baseline.json`
- `godot/game/greybox/greybox_main.gd`, `godot/game/greybox/team_tell_overlay.gd`

**Done means**
- `capture_system_test` new cases pass; symmetry probe still 190/190 (or whatever its full count is).
- Bot match still deterministic with a winner (moving prisoners can shift rescues; that is fine as long
  as the gates hold).
- Full `node autobuild/verify.mjs` ONCE at the end, before committing: `VERIFY: healthy`.
- (b) and (c) checked by reading what the code draws and when; describe it in PROGRESS. No frames.

**Do NOT**
- No frames, sheets or probes.
- Do not change jail length, rescue range, capture rules or the pen's collision/geometry; no re-bake.
- Do not restyle the markers or the headline beyond moving / hiding them (PT6-8 replaces the map later).

## PT6-3 — Start-of-match hitch

**Approach**
1. Build the instrument first: a debug-only frame-time log, e.g. `--frame-log=15` handled in
   `game/debug/render_stats.gd` (or a new small `game/debug/frame_log.gd`): from the moment the lineup
   starts, record every real frame's `delta` (process time) for 15 s, and per frame which named things ran
   that frame (first-time material/mesh shown, audio stream loaded, sim ticks run and their cost, bot
   route searches). At exit print the 15 worst frames with their tags and the count over 33 / 50 ms.
   Works in the exported build too (flag read from the user args after `--`).
2. Measure once windowed in a debug run (`node autobuild/run_game.mjs -- --solo --frame-log=15`) and once
   in `build/CashGrab.exe` (rebuild it first with `node autobuild/build.mjs` so it has the flag). Write
   both worst-frame lists in PROGRESS.md before changing anything.
3. Fix the biggest causes in this order, re-measuring after the batch, not after each:
   - Shader/material compile: during the lineup, draw each distinct material once (every figure outfit
     material, cash, prop/house materials, VFX) on a tiny off-screen quad/mesh in front of the active
     camera at near-zero scale, or a 1×1 SubViewport, over the first frames of the lineup; then free it.
   - Resources: load audio streams, figure models and the end-sequence/results scenes during the lineup
     with `ResourceLoader.load_threaded_request`, not on first use.
   - Bot route caches / distance floods: start them during the lineup (the sim is frozen in COUNTDOWN;
     the director may still warm its tables), and make sure the first play tick does not run every bot's
     first plan: offset each bot's first decision by its index (one per tick), using the existing
     `ROUTE_SLOT` one-search-per-tick rule in `sim/ai/bot_director.gd`.
4. Measure again, both builds. Target: no frame over 50 ms in the first 10 s of play.
5. In PROGRESS.md: before/after worst frames, cause of each spike, and how much was only the debug build.

**Already decided**
- Warming happens during the existing lineup (3 s today; PT6-9 makes it 6 s). Do not lengthen it here.
- Bot first-decision stagger is deterministic (by actor order), identical on host and guest; log it as a
  plain line in `DECISIONS.md`. If it changes bot_match numbers, that is expected; the gates must hold.
- The frame log is a debug tool, not a verify gate (wall-clock on a laptop is noisy).
- If 50 ms cannot be reached for a cause outside the game (driver first-use, Windows), log it in
  PROGRESS.md with the measured numbers and mark `[~]` only if the remaining spike is ours.

**Files likely touched**
- `godot/game/debug/render_stats.gd` or new `godot/game/debug/frame_log.gd`
- `godot/game/greybox/greybox_main.gd` (`_launch`, `_begin_match`, `_update_lineup`)
- `godot/game/greybox/family_lineup.gd`, `godot/game/audio/game_audio.gd`
- `godot/sim/ai/bot_director.gd`, `godot/content/ai/bot_profile_def.gd` (only for the first-plan stagger)
- `autobuild/build.mjs` (run, not changed)

**Done means**
- Frame log numbers in PROGRESS.md, debug and exported, before and after; worst frame in the first 10 s of
  play ≤ 50 ms on this PC, or the remaining cause named and measured.
- Full `node autobuild/verify.mjs` ONCE at the end, before committing: `VERIFY: healthy`, including 3v3
  tick budget ≤ 5 of 600 and net smoke agreeing (the stagger must not desync host and guest).

**Do NOT**
- No frames, contact sheets, sweeps or perf_probe series; the frame log runs are the measurement (two
  before, two after, one extra if a fix needs checking).
- Do not change route search algorithms, bot behaviour, tuning or the PT4-8 chase numbers.
- Do not change the renderer, quality presets or art to save time; do not lower the lineup length.
- Do not add a loading screen; the lineup is the loading screen.
