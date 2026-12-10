# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT14-1 — Random seed per match

**Approach**
1. Read how a match starts today. `godot/game/greybox/greybox_main.gd` `_build_world()` (line ~1377) calls `SimWorld.new(20260802)`. `_begin_match()` (line ~1354) calls `link.start_from_lobby()`, the bot fill and then `world.step([MatchCommand.start()])` **directly on the host world**. `MatchLink._start_lobby` (`game/greybox/match_link.gd` ~238) creates the crew with `world.rng.state` before any seed is known.
2. Draw the seed. In `MatchLink.start_from_lobby()` and `redraw_members()` (~775 / ~786), the host and solo draw `match_seed` from `_member_draws()`, next to `title_seed`. If a `--seed=N` launch option is given, use N instead, for every match of that session.
3. Carry the seed **in the start and rematch commands**. `MatchCommand.start(tick)` / `rematch(tick)` gain a seed field, encoded by `net/command_codec.gd` (~161). `sim/systems/match_flow_system.gd` `_begin_match` (and the rematch path) reseeds `world.rng` from it when it is non-zero. Seed 0 = keep the current rng, so every tool and test that calls `MatchCommand.start()` stays bit-identical.
4. Also put `match_seed` in `LobbyState` (`net/lobby_state.gd`, `VERSION` 7 -> 8, encoded next to `title_seed`) so a guest and the debug HUD know it. Old-version peers are refused, as now.
5. Host only: when the seed is applied, also set the bots' seed: `crew.match_seed` (`sim/ai/bot_crew.gd:34`), or re-create the crew, and make sure existing directors are rebuilt with it (`BotDirector.for_actor(..., match_seed)` at ~189).
6. The start-timing bug: make `_begin_match()` send StartMatch through `MatchLink.advance(local_commands)` (~299), the path that batches TAG_COMMANDS to guests. Then a seated guest steps it on the same tick, not at the next keyframe. Check that the rematch (Enter at MATCH_END) already goes this way; if it doesn't, route it the same.
7. Tests (table rows in existing files only):
   - `command_codec_test` (start/rematch round-trip with a seed);
   - `lobby_test` (the v8 seed round-trip);
   - `scoring_flow_test` or `bot_director_test`: two seeds give different bot choices in the first N ticks, and the same seed twice gives identical digests.
   - The guest-gets-start-on-time check goes in `tools/net_lobby.gd` if its harness covers a menu-hosted start; otherwise in `lobby_test`.

**Already decided**
- The seed travels in the StartMatch/Rematch command. This is the authoritative place: it lands in the same tick batch as the start, whatever the channel ordering after PT14-2. It is mirrored in LobbyState v8 for display and replay. Log in `DECISIONS.md` (not REVIEW).
- `_build_world()` keeps `SimWorld.new(20260802)`: the pre-match lobby world stays fixed, and the start command reseeds it.
- Seed 0 in the command = no reseed. Every tool keeps its fixed seed (`bot_match --seed=`, `net_*`, `twin_probe`, `symmetry_probe`), so the verify gates "deterministic twice-run" and symmetry "exact" stay identical.
- `--seed=N` is a launch option read in `greybox_main.gd` with the other `--` args. It is printed in the debug HUD line, so a match can be replayed.
- Fresh seed per rematch too (`redraw_members` path).

**Files likely touched**
- `godot/game/greybox/greybox_main.gd`
- `godot/game/greybox/match_link.gd`
- `godot/sim/commands/match_command.gd`: check the real path with Glob `**/match_command.gd`.
- `godot/net/command_codec.gd`
- `godot/sim/systems/match_flow_system.gd`
- `godot/sim/ai/bot_crew.gd`
- `godot/net/lobby_state.gd`
- tests: `godot/tests/command_codec_test.gd`, `lobby_test.gd`, `scoring_flow_test.gd` or `bot_director_test.gd`
- `godot/tools/net_lobby.gd`, if the start-timing check goes there
- `autobuild/metrics_budget.json` (suite counts ratchet)

**Done means**
- New rows pass: different seeds give different bot choices, the same seed replays identically, and the v8 lobby seed and command seed round-trip.
- A guest steps StartMatch on the host's tick (asserted, not just eyeballed).
- Full `node autobuild/verify.mjs` once at the end, just before committing. It must show:
  - every suite at or above its count (ratchet the new counts);
  - symmetry 190/190;
  - bot match deterministic and **identical to before** (3v3 team_a 34 captures, 1v1 team_b 9), because the tools pass no seed;
  - tick budget within gate;
  - net_smoke ticks agree.
- PROGRESS.md says whether the `_begin_match` late-start bug was real, and what it measured.

**Do NOT**
- Change `_build_world`'s seed or any tool's default seed. That moves every gate number.
- Do any bot-balance or strategy work: that is PT14-8.
- Touch the channels or reliability: that is PT14-2.
- Capture frames, run sweeps, or add new test files.
- Use `randomize()` anywhere inside `sim/`. The seed comes in through the command.

## PT14-2 — Network smoothness

**Approach**
1. Measure first.
   - Add runtime counters to `MatchLink` (`game/greybox/match_link.gd`): stalls (ticks the guest waited for host commands), corrections (count, plus the largest and mean correction distance in cm), and prediction lead (ticks).
   - Show them in the F1 debug HUD and dump them with `--frame-log`.
   - Run `tools/net_loopback.gd` with `LinkConditions` (`net/link_conditions.gd`, already wired at net_loopback.gd:68) at **100 ms + 2 % loss** and **150 ms + 5 % loss**, and record the numbers BEFORE any change.
2. Channels. In `net/enet_transport.gd` (`send` ~112) RELIABLE already goes on channel 0 and UNRELIABLE on channel 1, but nothing sends UNRELIABLE. Keep lobby / seat / hello / kick / snapshot (keyframe) RELIABLE on channel 0.
3. TAG_COMMANDS (`match_link.gd` ~339, host broadcast): send UNRELIABLE.
   - Each packet carries the last K ticks' batches (K = 4) with their tick numbers.
   - The guest buffers by tick, drops duplicates and stale ticks, and steps strictly in tick order. A gap waits for the next packet; if a tick is missing longer than ~0.5 s, the next reliable keyframe covers it.
4. TAG_INPUT (~416, guest -> host): send UNRELIABLE every tick, the current intent plus the last K stamped intents. The host dedupes by stamp.
5. Codec: extend `net/command_codec.gd` with a multi-tick batch encoding (tick + batch list). Bump the match message format so old peers are refused cleanly.
6. Corrections: if the counters show visible rubber-banding, smooth the **drawn** body toward the corrected position over ~100 ms when the error is < 30 cm, and snap when it is larger. Presentation only; the sim position is still corrected instantly.
7. Loss for measurement: measure through `net_loopback` (LoopbackTransport already applies loss to UNRELIABLE). Optional: a `--net-loss=` debug flag on ENetTransport that drops outgoing UNRELIABLE packets at random. Add a lossy case to `autobuild/net_smoke.mjs` (e.g. 3 % loss on the guest) that must still end with all ticks agreeing.
8. Measure AFTER at the same two link settings. Write before/after tables in PROGRESS.md: stalls, corrections, largest rubber-band, mean lead.
9. Drift: run the existing `# ---- 6. different CPUs (PT12-0)` cases in `tests/prediction_test.gd` (~258) and report their correction counts and sizes. They are already measured there; just read them out.
10. Fix `godot/ARCHITECTURE.md` around line 57, which says `net_prediction` uses LinkConditions; only `net_loopback` and `transport_test` do.

**Already decided**
- Redundancy K = 4 ticks per packet for both commands and input. Log in DECISIONS.md (not REVIEW).
- Reliable traffic stays on ENet channel 0, unreliable on channel 1. Steam transport: map UNRELIABLE to its existing `_SEND_UNRELIABLE` (`steam_transport.gd:24`); no other Steam changes.
- Smoothing is presentation-only and limited to small errors (< 30 cm). Log it as REVIEW, because it changes feel.
- The counters are debug-only and never sent over the wire.
- Lockstep determinism is unchanged: the guest still steps every tick with the host's exact commands, in order. Only the delivery changes.

**Files likely touched**
- `godot/game/greybox/match_link.gd`
- `godot/net/enet_transport.gd`
- `godot/net/command_codec.gd`
- `godot/net/match_channel.gd`
- `godot/net/steam_transport.gd` (one-line delivery check)
- `godot/net/loopback_transport.gd` (only if needed)
- `godot/tools/net_loopback.gd` (reports the counters)
- `autobuild/net_smoke.mjs` (lossy case)
- `godot/ARCHITECTURE.md`
- tests: rows in `godot/tests/transport_test.gd` / `command_codec_test.gd` (multi-tick decode, duplicates dropped, out-of-order stepped in order)
- `autobuild/metrics_budget.json`

**Done means**
- At 100 ms + 2 % and 150 ms + 5 %, stalls and largest rubber-band are lower after than before. The numbers are in PROGRESS.md (both settings, before and after), and the drift numbers from prediction_test are reported.
- The lossy net_smoke case agrees on every tick.
- Full `node autobuild/verify.mjs` once at the end, just before committing:
  - all suites at their counts (ratcheted);
  - symmetry 190/190;
  - bot match unchanged;
  - tick budget in gate;
  - net_smoke (old and lossy) agree.

**Do NOT**
- Change the sim, the tick rate, the snapshot format (unless strictly needed), or prediction rules.
- Send keyframes or lobby messages unreliable.
- Touch the seed/start work (PT14-1), bots, or art.
- Capture frames or run sweeps beyond the two link settings, before and after.
- Write new test files; use table rows in existing ones.
- Install anything for Steam.

## PT14-3 — Ending glitches

**Approach**
1. Read `godot/game/greybox/end_set.gd`:
   - roles and `pose_at` / `clip_at` (~417-465);
   - `_angel_pose` (~476);
   - `lap_point` (~505);
   - `LUXURY_PILES` (~235) and the pile builder that gives each bundle a small random turn;
   - the SOLD sign `_sign` (~1022, ~1244) and sledge (~1054);
   - footprints (~663).

   Also read the end tests in `godot/tests/match_status_test.gd`: `_test_end_set_clearance` (~1190) and `_test_end_paths` (~1315).
2. (a) Dive. Replace the tipped tuck slide with a real arc:
   - takeoff from the run, rising ~60 cm, body pitching forward from upright to face-down over the flight;
   - landing with his chest on the top of the "bed" pile (`LUXURY_PILES[0]`, top = `BUNDLE_SIZE.y * layers`), then `angel`.

   Keep it a pure function of t (`_angel_pose`), using the existing `jump_air` clip or a held pose for the flight (no sine/cycle; the clip rule test allows keyed holds).
3. (b) Mom's lap. Build the list of everything placed in the luxury scene: props, both piles, pool and coping, every other role's body over time (the dad lying on the pile = his whole body box, not a point), the cannon daughter and her sweep, the skim son on the coping. Route `lap_point` (or its centre, half-size and corner radius) so that her body (radius 24 cm plus her arm reach while flinging) clears all of them at every sample. The cash rain needs no avoidance (it falls through), but no rain bundle may come to rest inside her lap path.
4. (c) Piles. Lay bundles on a grid with gaps of at least 1 cm between neighbours. Each layer's bottom sits 0.5 cm above the layer below. Drop the random turn, or clamp it to an angle that the gap provably absorbs (a 44 x 23 cm footprint turned by θ grows by about 44·sinθ; with a 1 cm gap, |θ| ≤ 1°). Keep the piles' outer size about the same so the dad's bed still fits his body.
5. (d) Sledge. At 4v4 remove the post as well as the board: no empty post anywhere. The son sits on the board (the `sledge` clip as a sit/crouch, on the board's top) and the board slides along the road with him; the board and his body move together through `pose_at`. Below 4v4 the sign stays on its post as now.
6. Tests: extend the existing `match_status_test` functions (no new file) with:
   - drawn-body boxes per role and pose (tipped or lying dad as a box along his body, arms out for the angel);
   - the dad's air path: above every prop until it lands, and landing contact with the pile top within 3 cm;
   - bundle-to-bundle overlap: zero intersections across every pile at 2v2, 3v3 and 4v4;
   - the mom's lap at 30+ samples against every placed object and body;
   - no `sold_post` footprint at 4v4.
7. Shoot frames once at the end (below). Fix what they show, with at most one redo, then run verify.

**Already decided**
- Dive shape: run, a jump about 60 cm up, a forward pitch to face-down in flight, a belly landing on top of the bed pile, then the angel. No bounce or squash (D2: plain, straight-faced). Log as REVIEW.
- The sledge is the son sitting on the board, sliding, with the post gone at 4v4. Log as REVIEW. Being dragged is the fallback only if sitting clips.
- Pile gap ≥ 1 cm and layer gap 0.5 cm; turns clamped to ≤ 1° or removed. Log (not REVIEW).
- Positions stay a pure function of scene time (D2 PT13-5 note).
- Keep: one caption per scene, the slow push-in, the jingles, the Space-only skip after 3 s.
- Leave the PT13-5 parked-sedan REVIEW item alone unless a fix is free.
- If the lap can't clear everything at the current radius, shrink or shift the lap. Don't remove the lap or the joke.

**Files likely touched**
- `godot/game/greybox/end_set.gd`
- `godot/game/art/build_figure_anims.gd`: only if the flight/sit pose needs a held key. Check the path with Glob `**/build_figure_anims.gd`.
- `godot/game/greybox/greybox_main.gd`: `_animate_end_cast`, only if the son and board attachment lives there.
- `godot/tests/match_status_test.gd`
- `autobuild/metrics_budget.json` (match_status count)
- `autobuild/frames/pt14_3/` (new): copy `autobuild/frames/pt13_5/shoot.mjs` there and adjust its times.

**Capture set (the only one; at most one redo)** — `autobuild/frames/pt14_3/` via the copied `shoot.mjs`, 4v4 unless named:
- `pool_dive_up`: the dad mid-arc, clearly in the air, rising, body pitching. Not sideways-flat and sliding.
- `pool_dive_land`: the dad face down ON TOP of the bed pile, nothing of him inside the bundles.
- `pool_lap_a` and `pool_lap_b`: two moments where the mom passes nearest the dad and the props. She is visibly clear of the lying dad, the piles, the plants and the daughter, with a gap.
- `pool_piles_close`: a close shot of both piles. Bundles in neat stacks, no faces cutting into each other.
- `kerb_sledge_1` and `kerb_sledge_3`: the son sitting on the SOLD board on the road at two times. No empty post or arm anywhere in shot.
- `kerb_3v3`: the SOLD board on its post, as before.

Describe in PROGRESS.md what each frame actually shows.

**Done means**
- `match_status_test` passes with the new checks: drawn bodies, air path and landing within 3 cm, 0 bundle overlaps, the lap clear of every placed object and body, no post at 4v4. The count is ratcheted up from 767.
- The frames above are shot and described.
- Full `node autobuild/verify.mjs` once at the end, just before committing:
  - every suite at its count;
  - symmetry 190/190;
  - bot match unchanged (presentation only);
  - tick budget in gate;
  - net_smoke agrees.

**Do NOT**
- Touch the sim, collision, zones, `content/` numbers or the match flow.
- Add particles, confetti, toon effects or cartoon squash (D2).
- Redesign the scenes or replace the jokes; fix only (a) to (d).
- Shoot more than the one set plus one redo, or make sheets or sweeps.
- Add a new test file.
- Copy another game's ending or poses.
