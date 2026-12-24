# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-23 (2): the top PROGRESS entry is PT24-3, so its after frames were judged
(kitchen A, study A, jail A, back hall A, bedroom B, street). REDO items are at the top of PT24-4,
the first open task. Only two tasks are open in PLAN.md: PT24-4 and PT24-5. -->

## PT24-5 — One colour grade

**Approach**
1. Take the "before" pictures first (see Done means), and the before FPS on Low.
2. Find every place an `Environment` is made: today only `WorldBackdrop` (`godot/game/match/world_backdrop.gd` about line 155, values from `ArtTheme` about line 302); the menu reuses it through `WorldBackdrop.apply_mood` (`menu_flow.gd` about line 372). Confirm the ending (`end_set.gd`, `end_flow.gd`) has no Environment of its own (a quick grep found none) and so inherits the match's; the front page (`front_page.gd`) is 2D UI.
3. Put the grade in one place: the theme's tonemap fields plus new adjustment fields in `ArtTheme`, applied by one static function (for example `WorldBackdrop.apply_grade(env, theme)`) that every Environment goes through, the mood overrides included.
4. Test each setting alone on this renderer before relying on it: tonemap mode, white point, exposure, then `adjustment_enabled` with brightness/contrast/saturation. A setting that does not change the frame on Compatibility is dropped (frame_diff.gd on two frames, memory note).
5. Tune indoor and outdoor light energies only as far as needed for both to sit under the one grade; list every value that moved.
6. UI: bring `UiTheme` colours toward LOOK.md's palette (warm white, charcoal, ochre, dusty blue, sage), keeping text contrast (≥ 4.5:1 for body text) and the family colours as they are.
7. After pictures and after FPS, docs, verify once, commit.

**Already decided**
- Tonemap: **Filmic**, white point **6.0**; exposure tuned so the kitchen wall's mean brightness in the frame stays within ±5% of today's. If Filmic flattens the whites badly on this GPU, AgX if available on 4.7 Compatibility, else stay Linear and use adjustments only. Log the choice as REVIEW.
- Adjustments if they work on Compatibility: contrast **1.05**, saturation **0.95**, brightness 1.0. No colour-correction texture unless the two above are not enough (it costs a texture lookup; check FPS).
- One grade for match, menu and ending. The menu's mood may change sky/fog/light, never the grade values.
- No glow, SSAO, SSR, or anything not on the Low preset; Low must cost the same.
- FPS rule: per view, Low median frame ms after ≤ before + 0.3 ms (the run-to-run spread in PT22-9's table). Same tool and settings as PT22-9: `node autobuild/render_stats.mjs --args="--quality=low"`, windowed, 3v3 default, its 120 timed frames, views `approach_from_south`, `room_a_gf_kitchen`, `room_a_up_bedroom`, `room_b_gf_kitchen`, `ext_street_along`. Report both numbers per view.
- Log in DECISIONS.md: the tonemap/exposure/white/adjustment values, any light energies moved, the UI colour changes (REVIEW).

**Files likely touched**
- `godot/game/art/art_theme.gd`, `godot/art/theme/default_theme.tres`
- `godot/game/match/world_backdrop.gd`, `godot/game/match/menu_flow.gd`
- `godot/game/match/end_set.gd` / `godot/game/match/end_flow.gd` (only if they light their own set)
- `godot/game/match/ui_theme.gd`, `godot/game/match/front_page.gd` (its `BACKDROP` colour)
- `PROGRESS.md`, `DECISIONS.md`, `PLAN.md` (tick)

**Done means**
- One function sets the grade; grep shows no other place assigning `tonemap_*` or `adjustment_*`.
- FPS on Low as above: no view slower than before + 0.3 ms; both numbers in PROGRESS.md.
- Full `node autobuild/verify.mjs` ONCE at the end, before committing: healthy; the sim is untouched, so the bot match matches PT24-4's numbers; render counters do not rise; the style gate still at 0.
- **Capture set (one, before and after):** before (taken first, before any change) and after, from the same spots: front hall, kitchen, bedroom, study (house A, PT18-8's `room_a_gf_fronthall`, `room_a_gf_kitchen`, `room_a_up_bedroom`, `room_a_up_study`), garden (`ext_gravel_a`), street (`ext_street_south`), the menu (`--capture-screen` of the main menu), and the ending's front page (`--capture-screen=results` route, memory note "ending capture checks"). Each after must show: walls and ceilings keep their warm-white/wall-paint look (no grey or yellow cast), whites not blown, darks not crushed (charcoal units still show their handles), the outdoor sky and lawn not oversaturated against the rooms, the menu's UI colours sitting with the 3D behind it, text readable. At most **two redo rounds**. Save as `before_<view>.png` / `after_<view>.png` in `autobuild/slice/pt24/PT24-5/` and say in PROGRESS.md what each shows.

**Do NOT**
- Re-texture or re-grade materials or textures (that was PT24-2/3/4); this task is the camera grade, light energies and UI colours only.
- Add post effects the Low preset does not have, or a per-room grade.
- Change family colours, the cash green, or HUD layout/sizes.
- Run sweeps, extra probes or new tests; no bot or sim work.
