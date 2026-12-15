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

<!-- Planner 2026-12-13 (4): top PROGRESS entry is PT16-1 (no frames task): no REDO step. Briefed PT16-2..4,
the first three open tasks in file order (PT16-* sit above PT15-11/12 in PLAN.md). -->
<!-- Planner 2026-12-14: top PROGRESS entry is PT16-4. Judged autobuild/frames/pt16_4/connecting.png and
unreachable.png: the backdrop yard (orange family on the path, green dad on the right, fence, van) with the logo
top left; the cream card on the right reads "CONNECTING TO THE HOST...", "Code from the host", the code large,
three dots and a full-width dark Cancel; no under-ground view, no debug text. The unreachable shot is the JOIN A
FEUD card with the code still in the box, the red two-part message over three lines, green Join and Back;
nothing clipped. No REDO. Briefed PT16-5..7. -->
<!-- Planner 2026-12-14 (2): top PROGRESS entry is PT15-12. Judged autobuild/frames/pt15_12/after/room_a_gf_kitchen,
after/room_a_gf_backhall, redo/room_a_up_landing_se, redo/room_a_up_bedroom. Kitchen: Kenney units now in a fine oak
grain, but the worktops are flat navy, the fridge / microwave / hob flat white boxes, the rug a flat sage card with a
cream border. Back hall: oak sideboard fine; the runner rug a flat red card. Landing SE: the display shelves read as
real open oak cubbies with grey baskets (good); two flat-colour rug cards; the Kenney floor plant is a few flat green
blades in a white pot. Bedroom: oak wardrobes and bed frame fine; the duvet and pillows are one flat grey, no weave
visible. Walls, carpet, floors unchanged. Shapes are still Kenney boxes (the worker said no CC0 fit; accepted), but
the flat fabric and worktop surfaces are cheap to fix: REDO items at the top of PT15-13. Briefed PT15-13..15. -->
<!-- Planner 2026-12-14 (3): top PROGRESS entry is PT15-15. Judged autobuild/frames/pt15_15/l1.png and redo/l2,
redo/w1, redo/w2, redo/front_page. L1: the dad on a box, one hand at his mustache, cup by his knee: reads as
thinking or eating, not crying (no second hand, no tears). L2: textured flames and a grey smoke plume read well;
the daughter's stick ends in the flames with nothing visible on it (no noodle). W1: the dad face down on the pile
with arms straight forward and his legs raised off the top layer, shins and feet in the air: reads as a
superhero flying or diving over the pile, not lying on it, and not a money angel (the `angel` clip is
Swim_Fwd_Loop). W2: pool, coping, the daughter with the orange blower and bundles in the air read well; the dad at
the right edge is in the same flying pose; a stray foot at the far left edge. Front page: whole sheet on screen,
masthead, date, two-line headline, W2 photo, pictured line, classifieds, Save picture and Continue; nothing
clipped; fine. REDO items at the top of PT15-16 (only two open tasks left: PT15-16, PT15-17). -->

## PT15-17 — App icon and splash

**Approach**
1. New tool `godot/tools/make_icon.gd` (runs windowed through `run_tool`, renders a SubViewport to PNG): draws the
   icon and the splash from the menu logo's look (`godot/game/match/main_menu.gd:43-80`: LOGO_CREAM, LOGO_GREEN,
   LOGO_OUTLINE, LOGO_SHADER banknote lines; the display font in `godot/art/ui/fonts/`).
2. Icon: a banknote-green rounded square, a fat cream "CG" with the charcoal/green outline, a cream money band
   across it. Render it at 1024 and at each small size separately (16, 32, 48, 64, 128, 256), not only scaled
   down: at 16 and 32 drop the band and the banknote lines and thicken the outline so "CG" still reads.
3. Write `godot/art/icon/icon.png` (1024), `icon_256.png` etc., and an ICO (16/32/48/64/128/256 PNG entries)
   written by a small node script `autobuild/make_ico.mjs` (new; PNG-in-ICO, no dependency).
4. Mac: `application/icon` in the macOS preset takes the 1024 PNG (Godot builds the icns).
5. Splash: `godot/art/icon/splash.png` (1920x1080): the logo plate with the strap "Steal their cash. Keep yours."
   centred on a flat LOGO_GREEN background.
6. `godot/project.godot`: `config/icon="res://art/icon/icon.png"`, `config/windows_native_icon="res://art/icon/
   icon.ico"`, `config/macos_native_icon` only if an icns exists (else skip), `application/boot_splash/image`,
   `bg_color` = LOGO_GREEN, `show_image=true`, `fullsize=false`, `use_filter=true`.
7. `godot/export_presets.cfg`: Windows `application/icon="res://art/icon/icon.ico"`, Mac `application/icon=
   "res://art/icon/icon.png"`; make sure `art/icon/*` exports (resources load normally; the include_filter only
   adds non-resource files).
8. Headless `--import`, then `node autobuild/build.mjs`; check the exe's icon (PowerShell
   `[System.Drawing.Icon]::ExtractAssociatedIcon('build/CashGrab.exe').ToBitmap().Save(...)` to a PNG and look at
   it) and the Mac zip (list it: `Contents/Resources/icon.icns` present and not Godot's; extend
   `autobuild/mac_zip_check.mjs` to check the icns size differs from the template's only if cheap).
9. ASSETS.md / CREDITS.md: the icon and splash are the project's own; DECISIONS.md row.

**Already decided**
- Icon motif: "CG" on banknote green with the cream band, from the existing logo colours; no new palette.
- Splash background: flat LOGO_GREEN `Color(0.16, 0.38, 0.25)`, logo not full-screen.
- Godot 4.7 sets the Windows exe icon itself (no rcedit); if the exe still shows Godot's icon, look at the editor
  setting `export/windows/rcedit` and log what was found, do not install tools.
- Log in DECISIONS.md as REVIEW: the icon design and the splash look.

**Files likely touched**
`godot/tools/make_icon.gd` (new), `autobuild/make_ico.mjs` (new), `godot/art/icon/` (new: icon.png, icon_*.png,
icon.ico, splash.png), `godot/project.godot`, `godot/export_presets.cfg`, maybe `autobuild/mac_zip_check.mjs`,
`ASSETS.md`, `CREDITS.md`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `project.godot` points at files that exist (`res://icon.svg` gone); both presets have a non-empty
  `application/icon`.
- `node autobuild/build.mjs` succeeds; the exe's extracted icon is the CG icon; the Mac zip holds an icns that is
  not Godot's (say how that was checked).
- Frames (one set at the end, at most one redo): (a) an icon sheet `autobuild/frames/pt15_17/icon_sheet.png` with
  the icon at 16, 32, 64 and 256 px side by side on light and dark backgrounds: "CG" readable at 16 and 32, no
  muddy edges, the green square's corners clean; (b) `splash.png` as shown at 1600x900 (a windowed start with an
  early `--capture-delay` or the PNG itself scaled): the logo centred, crisp, on flat green, no Godot logo; (c) the
  extracted exe icon PNG. Describe what each shows in PROGRESS.md.
- Full `node autobuild/verify.mjs` once at the end, healthy.

**Do NOT**
- Change the menu logo, the UI theme or any menu layout.
- Use the Godot logo or any other game's icon style; no downloaded art.
- Add tests; no sweeps; no gameplay, sim or audio changes.
- Sign or notarise the Mac app, push tags or start the release workflow.
