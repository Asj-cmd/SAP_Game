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

## PT16-3 — Remove the yellow ball

**Approach**
1. Delete the reach marker: `_reach_marker` var (`game_main.gd:124`), its build (`match_render.gd` ~1059-1067),
   `_show_reach` (~772) and its caller, and the hide in `menu_flow.gd:251`.
2. Delete the "REACHING..." part of the guest's network line (`match_hud_driver.gd:404`). Update the
   matching expected string in `tests/match_status_test.gd` if that test reads it (~1351 is the CONNECTING one).
3. Feedback instead: when `link.awaiting()` gains an action on the guest, start that body's reach/grab one-shot
   at once through the existing figure animator path (the same call the confirmed grab uses); do not add a
   new animation. If that path is not reachable in a few lines, leave the feedback out; removing the ball is
   the task.
4. Make waiting always clear in `net/predicted_session.gd`: an entry in `_pending` the host has refused or
   dropped (its tick is at or below `confirmed.tick` and no confirmed batch carried it) leaves `_pending`.
   Also clear `_pending` when this guest's seat/actor changes (TAG_SEAT) and when the match ends.
5. Test in `tests/prediction_test.gd` (table rows): an action clears once confirmed; once refused/dropped by
   the host; after a seat change; at match end.

**Already decided**: no marker of any kind replaces the ball (no pip, no icon, no HUD word). Plain decision,
log it in `DECISIONS.md` (not REVIEW).

**Files likely touched**: `godot/game/match/game_main.gd`, `godot/game/match/match_render.gd`,
`godot/game/match/menu_flow.gd`, `godot/game/match/match_hud_driver.gd`, `godot/net/predicted_session.gd`,
`godot/game/match/match_link.gd` (`awaiting` ~434, seat change), `godot/tests/prediction_test.gd`,
maybe `godot/tests/match_status_test.gd`.

**Done means**: `grep _reach_marker` and `REACHING` find nothing in `godot/game`; the new `prediction_test`
rows pass and the baseline is raised; changed scripts parse with `--check-only`; full
`node autobuild/verify.mjs` ONCE at the end, green (net_smoke hashes agree). **Frames (one set, one redo
at most):** one guest view: host and guest through `autobuild/run_game.mjs` (host+guest timing pattern),
the guest's own chase view mid-match about 20 s after the start while it grabs or reaches (`--capture-press`
`LMB`); it must show the guest's body with nothing yellow over its head and no REACHING text. Describe it in
`PROGRESS.md`.

**Do NOT**: touch the bot fill (PT16-1 is done); change prediction policy beyond clearing `_pending`; add a
new animation or VFX; new test files; more captures than the one view.

## PT16-4 — Connecting screen

**Approach**
1. Add a "connecting" card to `MainMenu` (`main_menu.gd`), built like the Join card: title
   "Connecting to the host...", the code in large letters, a small busy dots animation, a Cancel button.
2. In `menu_flow.gd` `_on_join` / `_launch` for `Role.GUEST`: keep the menu up with the backdrop
   (`_show_menu_backdrop(true)`, the orbiting houses) and show the connecting card instead of closing the menu.
   The 3D match view (seat viewports, match HUD) stays hidden until `link.is_ready()`; then close the menu
   and go on as today (lobby panel / match).
3. Cancel (mouse, Esc, pad B / `ui_cancel`) tears the session down and returns to the Join card with the
   code kept: `_return_to_menu("")` then `main._menu.show_join_problem("", code)` (same as `_return_to_join`
   without a problem). F10 keeps working too.
4. After the deadline (`MatchLink.JOIN_DEADLINE_MS`, 10 s, unchanged) the existing failure path
   (`_return_to_join(UNREACHABLE)`) shows the Join card with the red `join_unreachable` line; that is the
   "Couldn't reach the host" card. Put a short "what to check" second line under it (code right, host still in
   the lobby, same network/Tailscale). PT16-5 rewrites the Tailscale wording; leave a placeholder sentence.
5. Remove the debug "CONNECTING to the host... [F10] cancel" from `match_hud_driver.gd:403` (return "" or the
   card's state) and update `tests/match_status_test.gd` ~1351 to match.

**Already decided**
- Words in `content/words.cfg`: `join_connecting = Connecting to the host...`, `join_cancel = Cancel`, and
  `join_unreachable_check = Check the code with the host, that they are still in the lobby, and that you are
  on the same network or tailnet.` Style the card like the Join card (same panel, fonts, button styles);
  no new theme. Log the card look as REVIEW in `DECISIONS.md`.
- No new timeout and no change to the transport's own timeout.

**Files likely touched**: `godot/game/match/main_menu.gd`, `godot/game/match/menu_flow.gd`,
`godot/game/match/match_hud_driver.gd`, `godot/game/match/game_main.gd` (only if the seat views must stay
hidden), `godot/content/words.cfg`, `godot/tests/match_status_test.gd` (expected line), `DECISIONS.md`.

**Done means**: changed scripts parse with `--check-only`; the full `node autobuild/verify.mjs` ONCE at the
end, green (net_lobby / net_smoke still join). **Frames (one set, one redo at most):** two shots with no
host running, `node autobuild/run_game.mjs -- --join=<a code that passes LobbyCode.looks_valid>
--capture-path=...`: (a) `--capture-delay=3`: the connecting card over the orbiting houses, the code shown,
Cancel visible, no under-ground view, no debug text; (b) `--capture-delay=13`: the Join card with the code
kept and the red "Couldn't reach the host" line plus the check line, nothing clipped. If `--join` with
`--capture` skips the menu (`menu_flow.gd:31`), make the capture path show the card rather than adding a new
tool. Describe both in `PROGRESS.md`.

**Do NOT**: write PT16-5's Tailscale/macOS text beyond the placeholder line; change `JOIN_DEADLINE_MS` or the
ENet/Steam timeouts; restyle the other menu cards; new test files; more than the two shots.
