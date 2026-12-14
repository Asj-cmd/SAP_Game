# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-11: PA-1's frames (autobuild/frames/pa_1/) judged: lineup_1/2, hud_map and
results show the blue/orange pair, the team_b hatch on the HUD bar, Tab map house and receipt chip,
nothing clipped; no REDO. -->
<!-- Planner 2026-12-12: top PROGRESS entry is PA-7 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13: top PROGRESS entry is PT15-3 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13 (2): top PROGRESS entry is PT15-6 (no frames task): no REDO step. -->
<!-- Planner 2026-12-13 (3): top PROGRESS entry is PT15-9. Judged autobuild/frames/pt15_9/closeup_redo.png
and turnaround_dad.png: the bundle reads as a stack of notes with rounded corners, small uneven ledges and a
cream band; the middle and far bundles sit on the carpet with a soft shadow; dad holds it flat above his head
in all four views, band facing front/back, no hand through it. The fanned top notes are barely visible at
this distance, which is fine. No REDO. -->

## PT15-11 — Ambience

**Approach**
1. Sounds first. Look on OpenGameArt for CC0 (only CC0) birds, a distant dog bark, a distant car pass; fetch
   with `autobuild/fetch_url.mjs`. Generate wind and room tone in a new `godot/tools/make_ambience.gd`
   (filtered noise, fixed seed, seamless loop, written as WAV; encode with `autobuild/encode_ogg.mjs`).
   If no CC0 dog, car or birds can be had without a login, write it in `BLOCKED.md` and ship wind + room tone only.
2. Put the shipped files in `godot/content/ambience/` and alternates in `godot/content/ambience/candidates/`
   (with a `.gdignore`; add `content/ambience/candidates/*` to BOTH `exclude_filter` lines in `export_presets.cfg`).
   Measure levels with `tools/audio_probe.gd` / `decode_audio.gd`; record each file in `ASSETS.md`.
3. New `godot/game/audio/ambience.gd` (own players, never PT15-1's pool), owned by `GameAudio` or `GameMain`:
   an outdoor wind loop and a room-tone loop, plus outdoor one-shots (birds / dog / car) at random gaps.
4. Indoor fraction: each frame ask `SimWorld.zone_at(point)` (`sim/core/sim_world.gd` about 298) and `ZoneDef.outdoor`
   for the followed body (the same centre as PT15-10). A changed answer must hold 0.5 s before it counts;
   then the fraction moves toward it over 1.5 s. Crossfade: outdoor bed = 1 - f, room tone = f, and the
   outdoor bed's low-pass cutoff goes from 20 kHz (out) to 800 Hz (in) so indoors hears it muffled.
5. Buses: add `AmbOutdoor` (with `AudioEffectLowPassFilter`, send SFX) in code at runtime, like PT15-10's
   voice buses; room tone and one-shots play on `AmbOutdoor` or `SFX` so the Effects slider governs all of it.
6. Only during the `match` screen (raids, countdown, jail); fade out over 0.5 s to the end sequence, results and
   menus. Off in `--capture*` / `--pilot*` runs and headless.
7. Setting: `PlayerSettings.ambience: bool = true`, saved as `audio/ambience`, old file without it -> true;
   a "Background ambience" checkbox in `settings_panel.gd`'s audio section. Rows in `player_settings_test`
   (default, save/load round trip, missing key -> on). Raise the count and baseline.
8. `node autobuild/layout_check.mjs --screens=settings`: 0 off-screen / overlap at 900 px high.

**Already decided** (log levels, hold/fade times and the one-shot gaps in DECISIONS as REVIEW)
- Levels (on the SFX bus at full slider): outdoor wind bed about -34 dBFS RMS, room tone -44, one-shots
  peaking at -30 and heard as far off; every bed at least 18 dB under a footstep's RMS (`audio_probe`).
- One-shots: outdoors only (muffled when indoors via the same bus), one every 12-30 s, birds most often, dog
  and car rarer; never two at once. Random from the audio's own `RandomNumberGenerator`, never `world.rng`.
- Doorway gaps read as yard: handled by the 0.5 s hold, not by changing zones.
- No music in matches (already so); no new Settings slider, just the checkbox.

**Files likely touched**: new `godot/game/audio/ambience.gd`, new `godot/tools/make_ambience.gd`, new
`godot/content/ambience/` (+ `candidates/.gdignore`), `godot/game/audio/game_audio.gd`,
`godot/game/match/game_main.gd` or `match_render.gd` (the per-frame call), `godot/game/match/player_settings.gd`,
`godot/game/match/settings_panel.gd`, `godot/export_presets.cfg`, `godot/tests/player_settings_test.gd`,
`ASSETS.md`, `godot/content/credits.md` (if a credited source), `autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**: `player_settings_test` passes at its new count; new class needs headless `--import` (memory
note); changed scripts parse with `--check-only`; layout check 0 problems; full `node autobuild/verify.mjs`
ONCE at the end: suites at counts, symmetry 190/190, bot match identical, network ok. No frames.

**Do NOT**: use Freesound or any non-CC0 or login-only source; put ambience through the PT15-1 pool; add music
to matches; touch `sim/` (only read `zone_at`); change zones or collision; make it loud enough to mask steps;
sweeps or new test files.

## PT15-12 — Realistic interior

**Approach**
1. FIRST, before any change: shoot the "before" set `node autobuild/verify.mjs --frames-only --views=room_a_`
   (8 rooms: jail, fronthall, kitchen, backhall, study, landing_se, bedroom, landing_nw) and copy the PNGs
   into `autobuild/frames/pt15_12/before/`. Also note `node autobuild/render_stats.mjs --views=room_` numbers.
2. Inventory what the house places: the Kenney ids in `art/theme/default_theme.tres` (27 `props/kenney/` paths),
   placed by `game/art/furniture_dresser.gd` (`_model` about 468, each blocking piece scaled per axis to its
   collision box) from `content/levels/house.tres`.
3. Sources: Poly Haven models (`autobuild/fetch_polyhaven.mjs`) where a modern piece fits (sofa, armchair,
   coffee/side tables, shelves, cabinets, TV, plants, lamps, books, boxes); for pieces Poly Haven lacks
   (kitchen units, fridge, stove, washer/dryer, modern bed, wardrobe: see ASSETS.md "Not used" P3-1), keep the
   Kenney shape and give it realistic CC0 PBR textures (Poly Haven / ambientCG wood grain, laminate, brushed
   steel, fabric, enamel) through the theme materials.
4. `tools/import_asset.gd` drops textures today; add a `--keep-textures` flag (diffuse, and normal if cheap,
   1k max, VRAM-compressed with mipmaps) and use `--max-tris` to decimate; turn on import LODs for these glbs.
5. Swap per id in the theme so FurnitureDresser keeps placing and scaling them; collision boxes untouched.
6. Rooms dressed believably with the dressing already in `furniture_dresser.gd` (rugs, books, art); swap
   its flat-colour boxes for textured versions only where cheap.
7. Low quality (`PlayerSettings.quality`, `QUALITY` table) uses the decimated LOD / no normal maps.
8. Measure `render_stats.mjs --views=room_` and the gated views after; then the "after" frames and the gate.

**Already decided** (log the source per piece, scale and the texture rule in DECISIONS as REVIEW)
- Scale stays STYLE §3.1's 1.3x furniture scale; every visual still fits its collision box (FurnitureDresser
  stretches per axis; pick models whose proportions survive that, so no visibly squashed pieces).
- Per piece ≤ 3,000 triangles (hero sofa/bed ≤ 5,000); textures 1k, shared between pieces where possible
  (one wood, one fabric, one steel set) to keep draws and texture memory down.
- Deadpan STYLE palette holds: realistic textures tinted toward the theme colours, not bright stock colours.
- Both houses use the same pieces (symmetry); characters untouched.
- Keep every Kenney glb in the repo (end sequence uses some); only the theme's interior mapping changes.

**Files likely touched**: `godot/art/theme/default_theme.tres`, `godot/game/art/art_theme.gd`,
`godot/game/art/furniture_dresser.gd`, `godot/tools/import_asset.gd`, `autobuild/fetch_polyhaven.mjs`,
`autobuild/import_asset.mjs`, `autobuild/fetch_texture.mjs`, new `godot/art/props/polyhaven/*.glb` (+ `.source.json`),
new `godot/art/textures/<name>/`, `ASSETS.md`, `godot/content/credits.md`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**: full `node autobuild/verify.mjs` ONCE at the end: suites at counts, symmetry 190/190, bot match
**identical** (same winner, captures, length as before: 3v3 team_b 49 / 433 s; 1v1 team_b 9 / 382 s), render
gate ok: `room_b_gf_kitchen` ≤ 371 draws / 194,000 tris, `approach_from_south` ≤ 445 / 262,000 (only ~226 tris
of headroom: interior pieces seen through windows must LOD down), `cam_railing_backed` ≤ 436 / 252,000; every
room view ≤ 1000 draws / 300,000 tris, texture memory ≤ 256 MB.
**Frames**: ONE set, the "after" half: `--frames-only --views=room_a_` again, copied to
`autobuild/frames/pt15_12/after/`, judged against `before/`. Each must show textured, believable furniture
(wood grain, fabric, steel read at that distance), nothing floating, sunk or clipping through walls/doors,
doorways clear, no squashed/stretched pieces, scale consistent with the figures. At most one redo (re-shoot
only the rooms fixed).

**Do NOT**: change any collision shape, zone, door, route, `house.tres` placement or sim value; touch characters;
use non-CC0 or another game's assets; import 5-60k-triangle models undecimated; put furniture outside room
boxes; run render sweeps beyond the two `render_stats` runs; new test files; bot-balance work.

<!-- Planner 2026-12-13 (4): top PROGRESS entry is PT16-1 (no frames task): no REDO step. Briefed PT16-2..4,
the first three open tasks in file order (PT16-* sit above PT15-11/12 in PLAN.md). -->
<!-- Planner 2026-12-14: top PROGRESS entry is PT16-4. Judged autobuild/frames/pt16_4/connecting.png and
unreachable.png: the backdrop yard (orange family on the path, green dad on the right, fence, van) with the logo
top left; the cream card on the right reads "CONNECTING TO THE HOST...", "Code from the host", the code large,
three dots and a full-width dark Cancel; no under-ground view, no debug text. The unreachable shot is the JOIN A
FEUD card with the code still in the box, the red two-part message over three lines, green Join and Back;
nothing clipped. No REDO. Briefed PT16-5..7. -->

## PT16-5 — Joining a Mac host

**Approach**
1. `godot/game/match/network_address.gd`: split `best()` into a pure `static func best_of(addresses:
   PackedStringArray) -> Dictionary`; `best()` just calls it with `IP.get_local_addresses()`. Keep the
   preference (Tailscale 100.64/10 > private LAN > 127.0.0.1). Make sure IPv6 (`fd7a:115c:a1e0::...`,
   `fe80::...%utun3`, `::1`) and link-local 169.254.x.x are never picked, and that a `%scope` suffix or an
   odd string never crashes `_octets` (guard: 4 numeric parts, else skip).
2. Add a table-driven block to `godot/tests/transport_test.gd` (no new file): a Mac-like list
   (`::1`, `127.0.0.1`, `fe80::1%lo0`, `fe80::aede:48ff:fe00:1122%en0`, `169.254.12.7`, `192.168.1.20`,
   `fd7a:115c:a1e0::9a01:2b3c`, `fe80::..%utun3`, `100.101.102.103`) -> the 100.x; the same with the
   Tailscale entry LAST -> still the 100.x; no Tailscale -> 192.168.1.20; only loopback + link-local ->
   127.0.0.1; edges 100.63.0.1 / 100.128.0.1 not Tailscale, 100.64.0.1 / 100.127.255.254 are; a garbage
   entry ("", "abc", "1.2.3") skipped. Raise the count in `autobuild/test_baseline.json`.
3. Words: rewrite `join_unreachable_check` in `godot/content/words.cfg` (line 43) AND the fallback string in
   `main_menu.gd` (about line 178) to the text decided below. `join_unreachable` stays.
4. `HOW_TO_PLAY.md`: in "Which network" (lines 60-69) add that Tailscale **machine sharing is one-way**: a
   computer shared TO you can be joined by you, but cannot join you, so the person who received the share
   must host, or the other must share their machine back, or both join the same tailnet. In "Mac players"
   (lines 137-138) replace the one-liner with the firewall steps: the Allow prompt; if it was refused or never
   showed, System Settings > Network > Firewall > Options, add Cash Grab (+) and set "Allow incoming
   connections"; and Multiplayer > Advanced must show a 100.x address when hosting for another house.
5. `godot/PLAYTEST.md`: section 1 (Tailscale) gets the one-way sharing note; section 6's
   `could not reach the host` row (line 211) gets "shared machine: the one it was shared to hosts" and the
   macOS firewall step. Root `PLAYTEST.md` "Mac checklist" (line 94): add "host from the Mac: does Advanced show
   100.x? does the Windows friend get in?".
6. Check the unreachable card still fits with the new words: `node autobuild/layout_check.mjs` on the screen
   that shows the Join card (pick the matching `--screens=` name from the tool): 0 off-screen / overlap.

**Already decided** (log the message wording as REVIEW in `DECISIONS.md`)
- Message, two lines under "Couldn't reach the host.": "Check the code, and that the host is still in the
  lobby." / "On Tailscale, the host's computer must be shared with you, or you must be on the same tailnet."
  (one `join_unreachable_check` value with a `\n`, or two keys if words.cfg can't hold a newline; the worker picks).
- No address-picker behaviour change beyond the guards: IPv4 only, Tailscale first. No IPv6 hosting.
- No in-game detection of which way a share goes (impossible from the game); it is words only.

**Files likely touched**: `godot/game/match/network_address.gd`, `godot/tests/transport_test.gd`,
`godot/content/words.cfg`, `godot/game/match/main_menu.gd`, `HOW_TO_PLAY.md`, `godot/PLAYTEST.md`, `PLAYTEST.md`,
`autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**: `transport_test` passes at its new count; `network_address.gd` and `main_menu.gd` parse with
`--check-only`; layout check 0 problems; full `node autobuild/verify.mjs` ONCE at the end: suites at counts,
symmetry 190/190, bot match identical (3v3 team_b 49 / 433 s; 1v1 team_b 9 / 382 s), network ok. No frames.

**Do NOT**: add a new test file; touch `ENetTransport`, the port, timeouts or the 10 s join deadline; add
STUN/relay/UPnP; promise in the docs that Tailscale sharing works both ways; make the in-game message longer
than two lines; anything in `sim/`.

## PT16-6 — Mac performance

**Approach**
1. High-DPI: `PlayerSettings.apply_render_scale` multiplies in a new static `dpi_factor` = `1 / clamp(screen
   scale, 1, 2)` (set beside `render_fit` in `MatchHudDriver._apply_ui_scale`, `match_hud_driver.gd` line 24,
   from the same `screen` value; `--ui-scale=2` is the stand-in to try it on Windows). The 2D keeps
   `content_scale_factor` as now, so text stays sharp. Make the factor a pure static func with table rows.
2. 3D resolution: new `render_resolution: float = 1.0` (0.5..1.0, step 0.05), saved `[video] render_resolution`,
   multiplied in too. Final scale = preset scale x render_fit x dpi_factor x render_resolution, clamped >= 0.35.
3. First-launch preset: pure `static func preset_for_adapter(name: String, vendor: String) -> String`. Used only
   when `load_from(PATH)` returns false (no settings file), then saved so it never re-picks. Adapter strings from
   `RenderingServer.get_video_adapter_name()` / `_vendor()` (as `error_log.gd` line 97).
4. FPS counter: `show_fps: bool = false`, saved `[video] show_fps`. A small Label (top-right, UiTheme,
   under any HUD block it would overlap) that updates twice a second from `Engine.get_frames_per_second()`.
   When off the node does not exist (create on toggle on, free on off): zero cost.
5. Mac renderer: `mac_renderer: String = "opengl3"` ("opengl3" | "opengl3_angle"), saved `[video] mac_renderer`.
   Apply at next start through Godot's `application/config/project_settings_override` pointed at a user file
   (e.g. `user://renderer_override.cfg` holding `rendering/gl_compatibility/driver.macos`); if that setting
   cannot read a `user://` path in 4.7, instead relaunch once at boot with `--rendering-driver <choice>` via
   `OS.create_process(OS.get_executable_path(), ...)` when the saved choice differs from
   `RenderingServer.get_current_rendering_driver_name()` and the flag is not already on the command line (no
   loop). Check the mechanism on Windows with a harmless value; the Mac itself is the user's.
6. Settings (`settings_panel.gd`, Graphics column near "Graphics quality", line 76): "Show FPS" checkbox,
   "3D resolution" slider (50-100 %), and on macOS only (`OS.get_name() == "macOS"`, or a debug
   `--show-mac-settings` so layout_check can see it) "Renderer (next start)" OpenGL / ANGLE with the current
   driver named, e.g. "Running: OpenGL".
7. `PLAYTEST.md` (root) "Mac checklist": what a Mac player reports: Mac model (Apple menu > About This Mac),
   chip, screen, FPS on Low / Medium / High with OpenGL and with ANGLE (Show FPS on, standing in the kitchen and
   in the yard), and whether text looks sharp.
8. Rows in `tests/player_settings_test.gd`: round trip of the three new values; old file without them -> defaults;
   out-of-range values clamped / unknown renderer -> opengl3; preset table; dpi table (1 -> 1, 2 -> 0.5,
   1.5 -> 0.667, 3 -> 0.5, 0.5 -> 1). Raise the count and baseline.
9. `node autobuild/layout_check.mjs --screens=settings` (with `--show-mac-settings` if the tool passes args, else
   by eye in the size matrix): 0 off-screen / overlap at 900 px high.

**Already decided** (log the adapter table, the dpi rule and the override mechanism in DECISIONS as REVIEW)
- Adapter table, first match wins on name+vendor lowercased: "apple" -> medium; "intel" (Iris, UHD, HD
  Graphics) -> low; "llvmpipe" / "swiftshader" / "software" -> low; anything else (NVIDIA, AMD/Radeon,
  unknown, empty) -> high (today's default, so Windows players with a discrete chip see no change).
- The dpi factor halves linear resolution on Retina (3D at the screen's point count); Windows screen scale 1
  -> factor 1, so the GT 730M budgets and every render gate number are unchanged.
- The renderer row is Mac only; Windows keeps its driver untouched.
- No new graphics preset; Low / Medium / High values unchanged.

**Files likely touched**: `godot/game/match/player_settings.gd`, `godot/game/match/match_hud_driver.gd`,
`godot/game/match/settings_panel.gd`, `godot/game/match/game_main.gd` (boot: first-launch pick, renderer
override/relaunch, FPS label owner), `godot/project.godot` (only if the override setting is used),
`godot/content/words.cfg` (labels), `godot/tests/player_settings_test.gd`, `PLAYTEST.md`, `HOW_TO_PLAY.md`
(one line in "Mac players"), `autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**: `player_settings_test` passes at its new count; changed scripts parse with `--check-only`;
layout check 0 problems; full `node autobuild/verify.mjs` ONCE at the end: suites at counts, symmetry 190/190,
bot match identical, network ok, **render gate unchanged** (approach_from_south <= 445 draws / 262,000 tris;
kitchen <= 371 / 194,000), tick budget within limit. No frames.

**Do NOT**: change the Windows rendering driver or `renderer/rendering_method`; change QUALITY presets; re-pick
the preset when a settings file exists; leave an FPS node running when off; make a relaunch that can loop;
render-scale the 2D/UI; render sweeps; new test files; anything in `sim/`.

## PT16-7 — A real multiplayer test

**Approach**
1. Latency on ENet: give `ENetTransport` an opt-in `--net-latency-ms=N` (debug builds only, beside
   `--net-loss=`, `enet_transport.gd` lines 46-61): outgoing packets go into a queue with a due time from a
   `LinkConditions` (`net/link_conditions.gd`, `due_for` keeps per-peer order) and `poll()` flushes the due ones
   before servicing. Off (0) = today's code path exactly.
2. Extend the existing two-process harness rather than the windowed pilot: `godot/game/debug/net_smoke.gd`
   gets `--net-case=<name>` that goes through the LOBBY (host hosts, guest joins with the code, seats set per
   case, bots switch per case, the host starts through the same call the Start button uses
   (`MenuFlow._lobby_start` / `MatchLink.start_from_lobby`), so the PT16-1/2 paths are what is tested.
3. Each side holds scripted moves for its own body (e.g. W plus a turn every few seconds, as `_walk_guest`
   does). Checks on the host every tick: for every human seat's actor `crew.drives(actor)` is false
   (`sim/ai/bot_crew.gd` line 59); each human's actor moved when its owner was moving (per raid, outside
   countdown/lineup/jail); no body that exists stands still > 20 s while free (frozen); the match reaches
   MATCH_END and the results. The guest checks its own seated actor is the one it moves.
4. Cases (names used on the command line and in failures): `opposite_bots`, `same_bots`, `opposite_nobots`,
   `same_nobots` (Start refused with `start_empty_family`; nothing starts; pass = refused on both sides),
   `reseat_after_fill` (guest moves to a bot seat after bots filled, then plays), `rematch` (Another feud after
   results, then 60 s of play with the same checks), `guest_rejoin` (guest process killed mid-raid, a bot
   takes the seat after 8 s, a new guest process joins with the same code and gets it back, bot lets go),
   `host_leaves` (host process ends mid-raid; guest returns to the title with "The host left.").
5. New `autobuild/mp_cases.mjs` (modelled on `net_smoke.mjs`: spawn host, wait for its listen line, spawn
   guest; `--case=` to run one, default all, `--json`); runs every case at 100 ms + 2 % loss, speed as fast as
   stays agreeing (start at `--net-smoke-speed=3`, the whole-match setting net_smoke documents). One line per
   case: ok / FAIL `<case>` at tick N: what. Cases run one after another (one port).
6. Run it once; write a "Two-instance cases (PT16-7)" table in `godot/PLAYTEST.md`: case, result, ticks,
   wall time, the command to repeat it.
7. If a case fails on a real bug: fix it (two attempts per bug, `godot/CLAUDE.md`); otherwise record it in
   PROGRESS/BLOCKED with the case and tick and move on.

**Already decided** (log in DECISIONS as REVIEW: own script not in verify; headless counts as "two instances")
- Headless two-process ENet on localhost is the "real transport" test; no windowed run.
- Not added to `verify.mjs` (8 cases with full matches take ~15 min); verify keeps net_smoke as it is.
  Mention the command in `autobuild/README.md`'s tool list.
- Latency is on all packets, loss only on unreliable ones (as `--net-loss` today). 2 % = `--net-loss=0.02`.
- Randomness for latency/loss from the transport's own RNG, never `world.rng`.

**Files likely touched**: `godot/net/enet_transport.gd`, `godot/net/link_conditions.gd` (only if it needs a
small helper), `godot/game/debug/net_smoke.gd`, `godot/game/match/game_main.gd` / `menu_flow.gd` (only hooks
the harness needs, no behaviour change), new `autobuild/mp_cases.mjs`, `godot/PLAYTEST.md`,
`autobuild/README.md`, `DECISIONS.md`, `PROGRESS.md` (and `BLOCKED.md` only for an unfixed failure).

**Done means**: `node autobuild/mp_cases.mjs` runs all 8 cases and prints one line each; every case ok (or
each failure written up as above); `net_smoke` still passes unchanged without the new flags; changed scripts
parse with `--check-only`; full `node autobuild/verify.mjs` ONCE at the end: suites at counts, symmetry 190/190,
bot match identical, network all ok (net_smoke ticks agree, 3 % loss run ok). No frames.

**Do NOT**: run two harnesses or a verify at the same time (they share the port); change the sim to make a case
pass without understanding why; change real-play network behaviour (latency only with the flag, debug only);
build a windowed pilot run; add GDScript test files; bot-balance work; change timeouts or the 8 s takeover.

