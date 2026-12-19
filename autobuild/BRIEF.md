# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-19: top PROGRESS entry is PT19-9 (sound, not a picture task): no frames judged, no REDO.
Briefed PT19-10, PT19-11, PT19-12. Earlier planner notes are in git history. -->

## PT19-10 — Polished boot splash

**Approach**
1. Read `godot/tools/make_icon.gd` (`_splash_viewport`, `SPLASH` 1920x1080, `SPLASH_SCALE` 1.5: it draws `MainMenu._build_title()` on a flat `MainMenu.LOGO_GREEN` ColorRect) and `godot/tools/make_cash_textures.gd` (`_rosette`, `_rope`, `_engrave`, `_line`, `_hash`: PT17-2's banknote engraving maths).
2. Add a background generator to `make_icon.gd` (a `_splash_background(size) -> Image` function, per pixel, like `_note_pixel`): LOGO_GREEN base; 2-4 large faint epitrochoid rosettes (copy or share the `_rosette` maths) behind the logo; wavy guilloché bands (`_rope`-style) as a border frame inset from the edges; a subtle low-frequency paper grain; a soft radial vignette. Engraving lines a little lighter/darker than the green (about ±6-10 % value), never competing with the logo.
3. Put that image as a TextureRect under the logo in the splash SubViewport in place of the flat ColorRect; give the logo sign a soft drop shadow (a blurred darker copy offset a few px, or a dark radial blob behind it) and the tagline under the logo (the menu title already has one; reuse its words from `content/words.cfg`, do not invent a new tagline if one exists).
4. Render the splash at **2560x1440** (raise `SPLASH`, scale `SPLASH_SCALE` with it so the logo keeps its on-screen size) so it is downscaled, never upscaled, at 1080p and 1440p. Save `res://art/icon/splash.png`; keep it under 1 MB (paper grain low-frequency and few levels so PNG compresses; if still over, drop to RGB8 with quantised grain before dropping resolution).
5. In `project.godot`, set the boot splash stretch so it fills a 16:9 window without bars (in Godot 4.7 the setting is `application/boot_splash/stretch_mode`; check the name in the engine's docs/`--help`, do not guess). Keep `boot_splash/bg_color` = LOGO_GREEN so any bars match. Keep the frame inset ≥ 5 % so a 16:10 crop does not cut it. Restore `project.godot` after any `--import` (memory: `--import adds MCP autoloads`).
6. "Same background for any loading screen right after it": run the game once and look at what is shown between the boot splash and the menu. If there is a flat green/blank frame or card there, draw the same `splash` background texture (TextureRect, `STRETCH_KEEP_ASPECT_COVERED`) in it. The match lineup (`game_main.gd` `_warm_during_lineup`, PT6-3) is NOT this loading screen; leave it alone. If nothing shows between the splash and the menu, say so in PROGRESS and change nothing there.
7. Regenerate the icons too only if the tool forces it; check the icon PNGs are byte-unchanged or visually identical.

**Already decided**
- Engraving drawn in code (no image downloads, no real currency, no portrait, no numerals or "legal tender" text); same green as `MainMenu.LOGO_GREEN` Color(0.16, 0.38, 0.25).
- Single PNG at 2560x1440 for every resolution; stretch mode "cover"-style fill, bg_color as the fallback. Log in `DECISIONS.md` as REVIEW: "boot splash background: guilloché/paper/vignette, drawn by make_icon.gd".
- The menu's own backdrop (`main_menu.gd` vignette around line 290) stays as it is unless step 6 finds a loading card.

**Files likely touched**
- `godot/tools/make_icon.gd`
- `godot/art/icon/splash.png` (+ `splash.png.import` if the import changes)
- `godot/project.godot` (boot splash stretch setting only)
- maybe `godot/game/match/main_menu.gd` or `godot/game/match/game_main.gd` (only if step 6 finds a loading card)
- `DECISIONS.md`, `PROGRESS.md`, `ASSETS.md` (one line: splash background is our own, generated)

**Done means**
- `splash.png` exists, 2560x1440, file size < 1,048,576 bytes (print it).
- `--check-only` passes on every changed `.gd`.
- No sim, content or test change, so no new tests; suites at their counts.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: healthy (the known `carry_pose_test` exit crash, rerun alone, is not this task).
- **Capture set (one set at the end, at most two redo rounds):** saved in `autobuild/slice/pt19/PT19-10/`:
  - `splash_full.png`: the generated splash itself (copy). Must show: the logo centred with a visible soft shadow, the tagline under it, the rosettes and wavy border frame faint but readable, a paper grain, a darker vignette at the corners, nothing that looks like a real banknote.
  - `splash_1366.png`, `splash_1920.png`, `splash_2560.png`: the splash scaled as the engine's stretch mode would show it in a 1366x768 / 1920x1080 / 2560x1440 window (make them with Image.resize in the tool, because the screen clamps windows to about 1920x1055). Must show: the frame whole on all four sides, the logo not cut, no blur at 1920 and 2560.
  - `splash_zoom_corner.png` and `splash_zoom_logo.png` (`tools/crop_frame.gd`, 100 % pixels): fine lines crisp, no banding or jaggies.
  - `menu_1366.png` (`--capture-screen=menu` at 1366x768): the menu right after the splash; say if the hand-off looks continuous (same green family) and, if step 6 changed a loading card, a frame of that card too.
  Open each with the Read tool and write what it actually shows in `PROGRESS.md`.

**Do NOT**
- Do not change the logo, its letters or the menu layout; do not touch the match lineup / loading of matches, `sim/`, `content/` numbers, or the icons' design.
- No downloaded textures, no real bill images, and nothing copied from real currency (no portraits, seals, serial numbers).
- No new test files, no sweeps, no render-budget work.

## PT19-11 — Credits for the new models

**Approach**
1. All 20 Sketchfab models already have rows in `ASSETS.md` (lines ~49-68), and the Poly Haven items Shrub 03, Shrub Sorrel 01 and Planter Pot Clay are at rows ~69-71 (both from PT19-1/PT19-2). `CREDITS.md` has none of them yet. Check each row against the list in `PLAN.md` PT19-11 (title, author, link exactly as the plan gives them) and fix any mismatch in `ASSETS.md`.
2. In `CREDITS.md`, under the existing `## Models under CC BY 4.0` heading, append the 20 lines in the same format as the PT18-10 lines: `"Title" by Author - link - Licensed under CC BY 4.0`. For each model whose ASSETS row shows a change beyond scaling, decimation, atlasing or texture size, add `(modified: <few words>)`. Known ones: the doors pack (split into separate doors), the mailbox (text removed/changed), the car (badges and plates). Read each ASSETS row for others (a lifted/cut/recoloured piece, a coin or piggy bank reshaped, a tree's leaves changed).
3. Add the three Poly Haven items to the existing Poly Haven CC0 line(s) (credit "Poly Haven"). Any other PT19 CC0 asset in ASSETS.md dated 2026-12-18/19 that is not in CREDITS.md: add it to the matching CC0 line too.
4. Copy `CREDITS.md` to `godot/content/credits.md` (what `build.mjs` does: `copyFileSync`; do it with node fs) so the in-game screen shows it before the next build.
5. Check the credits screen: `node autobuild/layout_check.mjs --screens=credits` at 1366x768 (and its default sizes): 0 off-screen/overlap problems; the RichTextLabel scrolls (it already does for PT18-10; only fix if the new length breaks it).

**Already decided**
- One line per Sketchfab model, the PT18-10 format, alphabetical order is NOT needed: keep the plan's 1-20 order after the existing ten.
- "(modified: ...)" goes inside the line, before " - Licensed under CC BY 4.0". Log one `DECISIONS.md` row (not REVIEW): which models were marked modified and why.
- No new heading levels or BBCode beyond what `MainMenu.credits_bbcode` already handles.

**Files likely touched**
- `CREDITS.md`, `godot/content/credits.md`, `ASSETS.md` (only fixes), `DECISIONS.md`, `PROGRESS.md`
- `godot/game/match/main_menu.gd` (`_build_credits` / `credits_bbcode`, about lines 752-770) ONLY if the screen stops fitting or scrolling.

**Done means**
- `CREDITS.md` and `godot/content/credits.md` identical (byte compare with node) and contain all 20 titles, authors and links (grep each link: 20 of 20) and the three Poly Haven names.
- `layout_check --screens=credits`: 0 problems at 1366x768.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: healthy. No frames, sheets or captures for this task.

**Do NOT**
- Do not re-import, rename or touch any model, theme or level file; do not change licences or remove existing credits.
- No new tests, no captures, no screenshots of the credits (layout_check numbers are the check).

## PT19-12 — Speed check and full audit

**Approach**
1. FPS, windowed (counters are zero headless), with `node autobuild/render_stats.mjs --views=room_b_gf_kitchen,room_a_gf_kitchen,room_a_up_bedroom,approach_from_south,ext_street_along --args="--quality=high"` and again with `--quality=low` (check the flag name the PT18-9 run used; it measured both presets with render_stats). Two runs each; take the median frame ms, GPU ms, draws, tris.
2. Compare Low against PT18-9's "after" table in `PROGRESS.md` (the PT18-9 entry, ~line 262: kitchen A Low 9.0-9.2 ms, bedroom 8.8, kitchen B 9.1, approach 8.1). PT19-2 did not write a street "before" number (no `ext_street_along` timing in its entry); use the newest earlier `ext_street_along` timing in `PROGRESS.md` (~line 509) as the street reference and say so. "Not below" = Low frame ms no more than 0.5 ms over the reference (PT18-9's noise line).
3. Only if Low is worse: in this order, (a) add the new PT19 small props (table lamps, floor lamp, toaster, microwave, laundry basket, monstera, mirror if small) to `FurnitureDresser`'s `SMALL_DECOR` so Low leaves them out; (b) LOD bias / visibility range on the new street pieces (car is already its own instance, not drawn past 30 m); (c) share materials. Re-measure after each; stop when Low is back. High is not gated (record its numbers).
4. Clip audit, in three runs (memory: whole audit ~12 min > the 10-min rule): `node autobuild/clip_audit.mjs --only=props`, then `--only=doors,bundles,bodies,lineup`, then `--only=ending --sizes=4,2`. Record findings per section.
5. Fix each finding at its source (the theme fit, the dresser placement, the end-set pose); re-run only the section that had it. Anything not fixable in two attempts: list it in `PROGRESS.md` for the user (what, where, depth in cm, what you tried).
6. Write a table in `PROGRESS.md` like PT18-9's: view / preset / reference / now.

**Already decided**
- Measure the 5 views above, at both presets, 120 timed frames (render_stats default). No new views, no new probe tool.
- Low-only cuts go through `PlayerSettings.QUALITY["low"]` / `SMALL_DECOR`, never by removing a piece from High. Log any new Low cut in `DECISIONS.md` as REVIEW (the user has not seen Low without it).
- The render gate in `render_budget.json` is not raised by this task; if a fix lowers counts, leave the budget alone.

**Files likely touched**
- `PROGRESS.md`, `DECISIONS.md`
- Only if Low regressed: `godot/game/art/furniture_dresser.gd` (SMALL_DECOR; find it with Grep), `godot/game/settings/player_settings.gd` or wherever `QUALITY` lives, the street/foliage builder.
- Only for audit fixes: the piece's theme row (`godot/art/theme/*.tres`), `godot/game/match/end_set.gd`, `godot/tools/build_house.gd` (+ rebake) as the finding demands.

**Done means**
- The PROGRESS table filled for 5 views x 2 presets; every Low row within 0.5 ms of its reference (or the cuts that brought it back, re-measured).
- Clip audit: **0 findings** in all three runs (props, the tool sections, ending at 4v4 and 2v2), or an explicit user list in `PROGRESS.md` for what is left.
- Full `node autobuild/verify.mjs` ONCE at the end, just before committing: healthy (bot match identical; a 3v3 tick-budget miss with an unchanged sim is load: rerun the probe once, per memory). No frames, sheets, sweeps or probes beyond render_stats and the clip audit.

**Do NOT**
- No bot balance, no tick-budget work, no new test files, no new probes.
- Do not change collision, blockers, zones or `content/` numbers to fix a visual clip (move/fit the drawn piece instead).
- Do not cut models from High, do not re-import the Sketchfab models to deeper decimation (memory: deep decimation deletes parts), do not raise any budget.
- No captures or contact sheets.
