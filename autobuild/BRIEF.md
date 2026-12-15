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
<!-- Planner 2026-12-15: top PROGRESS entry is PT15-17 (not a PT17 task): no REDO step. Briefed PT17-1..3. -->

## PT17-1 — Stuck after the front page in fullscreen

**Approach**
1. Reproduce first, windowed then fullscreen, through `node autobuild/run_game.mjs` with
   `--capture-screen=end` (the ending with a pretend winner) and a capture after the page opens (~11.5 s).
   Print, at `_open_page` and in `FrontPage._layout`: `size`, `get_viewport_rect().size`, the window's
   `size` and `content_scale_factor`, `DisplayServer.screen_get_scale()`, and the photo image size.
2. Find the cause from those numbers. Read first: `FrontPage._layout` takes `size if size.x > 0 else
   get_viewport_rect().size`. The page is a Control in a CanvasLayer (`EndSequence._ready`, layer 7) that
   may never get full-rect anchors, so `size` can keep a stale or unscaled value after a fullscreen
   switch or a `content_scale_factor` change (`MatchHudDriver._apply_ui_scale`, every resize). Also check
   whether the black box in the top-left is the `_status` label, the photo, or an unsized Control.
3. Fix it at the root. Use full-rect anchors (`set_anchors_preset(PRESET_FULL_RECT)`) and lay out again on
   `resized` / the viewport's `size_changed`. Take the view from the viewport's *visible rect* (the canvas
   size after content scale), not from the window's pixel size.
4. Split the layout into a pure static function, e.g. `FrontPage.layout_for(view: Vector2,
   buttons_min: Vector2) -> Dictionary` (paper rect, buttons rect), and have `_layout` apply it. If the
   view is too narrow for SIDE_ROOM on the right, put the buttons under the sheet or over its lower
   right corner instead. The buttons must always be inside the view.
5. `EndSequence`: add `PAGE_LIMIT := 30.0`. Once `elapsed >= PAGE_AT + PAGE_LIMIT` it finishes even while
   held. Space, Enter and KP Enter (and a pad's A) always continue on the page, including when a page
   button has focus: check that `_input` still gets the key before the GUI does. Enter already skips on
   the page (`skips`, about line 417); keep that rule.
6. Add tests to `godot/tests/match_status_test.gd`, in the table style (none of this is sim, but this is
   the existing home of the FrontPage/EndSequence checks and the task asks for them). Cover views 1366x768,
   1600x900, 1920x1080, 2560x1440, each at scale 1 and 2 (view = pixels / scale). Paper and buttons
   inside the view, nothing overlapping, paper height ≈ 0.88 of the view. Also: the 30 s limit ends a
   held page, and Space and Enter skip on the page. Raise `match_status_test` in
   `autobuild/test_baseline.json` to the new count.
7. Capture the frames (below), then run verify once, then commit.

**Already decided**
- No change to PAPER_HEIGHT_SHARE, PAPER_ASPECT, TILT_DEG or the words.
- Log in `DECISIONS.md`: the root cause and the fix (plain log row). The 30 s cap and the buttons'
  fallback position for narrow views get a row marked REVIEW.
- PT17-6 will later rebuild the page (spin-in, stamp, SubViewport save). Keep this fix small and in
  `_layout` / anchoring so PT17-6 can build on it. Don't start PT17-6's work here.

**Files likely touched**
`godot/game/match/front_page.gd`, `godot/game/match/end_sequence.gd`, possibly
`godot/game/match/match_hud_driver.gd` (only if the scale handling itself is wrong),
`godot/tests/match_status_test.gd`, `autobuild/test_baseline.json`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- The new layout and limit checks pass, and `match_status_test` matches its raised baseline.
- In a real fullscreen run at 1920x1080 the whole sheet is centred and "Save picture" and "Continue" are
  visible and clickable. Space and Enter continue. Left alone and held, the page continues by itself
  after 30 s.
- Full `node autobuild/verify.mjs` once at the end, healthy, just before the commit.
- **Capture set (one, at the end):** the front page at 1366x768, 1600x900 and 1920x1080, each windowed
  and fullscreen, at 2560x1440, and at 2x scale (`--ui-scale=2`). The screen clamps `--resolution` to
  about 1920x1055, so for 2560x1440 use a larger hidden window or `--layout-size` if the capture path
  supports it. If it can't, say so in PROGRESS and rely on the pure-layout test for that size.
- Each frame must show the whole tilted sheet centred, with nothing cut off; both buttons fully on
  screen, to the right of the sheet or the fallback spot; no black box anywhere; the photo sharp, not
  stretched.
- At most two redo rounds.

**Do NOT**
- Rebuild the page's look or start the newspaper spin-in or the save-to-SubViewport (PT17-6).
- Touch the shot table or the end sets (PT17-5).
- Add new test files, a layout sweep, or a new `layout_check` screen.
- Change the HUD's general UI scale rule unless the numbers prove it wrong.

## PT17-2 — Realistic cash

**Approach**
1. Make the textures in a new tool, `godot/tools/make_cash_textures.gd`, with a node runner
   `autobuild/make_cash_textures.mjs` modelled on `autobuild/make_icon.mjs`. Run it windowed, because
   the lettering needs a real render. It writes PNGs to `godot/art/textures/cash/` (new):
   - `note.png`, 512x256: muted grey-green paper, a fine guilloche/engraved line pattern drawn in code,
     an oval frame holding a blank-faced mannequin bust (egg head and shoulders, no features), "100" in
     all four corners, and "BANK OF THE FEUD" across the top.
   - `note_edge.png`, 64x64: the paper edge as thin pale lines with darker gaps between the notes.
   - `band.png`, 256x64: tan paper printed in dark ink with "$ 10,000"-style text. Use no real currency
     symbol: write "10,000" with a made-up "FEUD" unit, or "100 x 100".
2. Change `godot/tools/build_cash.gd`. Give every surface UVs: the top and bottom faces map the note, the
   sides map the edge strip, the band maps the band texture. Keep the four material names (NotePale = note
   face, NoteDeep = note sides, Band, Seal). Keep the footprint, height, origin at the bottom centre and
   the ≤ 500 triangles. Make the slabs thinner and more of them only if the triangle count allows; the
   edge texture can carry the individual notes. Rebuild with `node autobuild/run_tool.mjs build_cash`,
   then run a headless `--import` (memory: the rebake needs an import before frames).
3. In `godot/art/theme/default_theme.tres`, change the `cash_note`, `cash_note_deep` and `cash_band`
   materials (and the Seal mapping). Set the albedo textures to the new PNGs and the colour to white or
   a very light tint, roughness about 0.85, mipmaps on, filter linear-mipmap. The mint green goes. Leave
   `slice_a/b/c.tres` alone.
4. The ending's piles and rain are built from the same glb and theme (`EndFlow._end_bundle_mesh`,
   `end_set.gd` BUNDLE_SIZE 44 x 17.1 x 26.4). Check that the new glb's AABB still matches BUNDLE_SIZE, or
   update the constant to the measured size. The size must not change.
5. In the HUD icon (`UiTheme.cash_icon()`, `ui_theme.gd` about line 124), draw a small version of the
   same note in code: grey-green, an oval, a "100" if legible at 72x44. Change only the icon, not the
   `CASH_GREEN` / `CASH_PALE` brand constants if other UI uses them (grep first). Grep `cash_icon`,
   `CASH_`, `bundle` in `results_panel.gd`, `front_page.gd` and the menus for any other drawn bundle,
   and switch those too.
6. Log the files in `ASSETS.md` (our own, generated) and write PROGRESS. Capture the frames, then run
   verify once, then commit.

**Already decided**
- Note: 512x256 (over STYLE's 256² cash line). Edge: 64x64. Band: 256x64. All VRAM-compressed with
  mipmaps. Log a REVIEW row in `DECISIONS.md` ("cash note texture 512x256 for legibility up close; about
  130 KB compressed").
- Name and lettering: "BANK OF THE FEUD", "100", a blank mannequin portrait. No real currency, no
  real-banknote layout, no "$". Pick the font from the project's existing fonts (Lilita One or the UI
  serif). REVIEW.
- Colours: paper about `Color(0.70, 0.74, 0.66)`, ink about `Color(0.28, 0.34, 0.30)`, band tan about
  `Color(0.80, 0.68, 0.50)`. REVIEW.
- The app icon (PT15-17) stays as it is.

**Files likely touched**
`godot/tools/make_cash_textures.gd` (new), `autobuild/make_cash_textures.mjs` (new),
`godot/art/textures/cash/*.png` (new, plus `.import`), `godot/tools/build_cash.gd`,
`godot/art/models/cash.glb`, `godot/art/theme/default_theme.tres`, `godot/game/match/ui_theme.gd`,
possibly `godot/game/match/end_set.gd` (BUNDLE_SIZE only if the measured size moved), `ASSETS.md`,
`DECISIONS.md`, `PROGRESS.md`.

**Done means**
- `run_tool build_cash -- --measure` gives the same footprint and height as before (± 0.5 cm), the origin
  at the bottom centre, and ≤ 500 triangles.
- `carry_pose_test` and `match_status_test` pass unchanged (they read the bundle size).
- Full `node autobuild/verify.mjs` once at the end, healthy, with the render counts for the approach,
  railing and kitchen views inside their gates.
- **Capture set (one, at the end):** a close-up of one bundle on a floor (about 60 cm away), a figure
  carrying one over its head (chase distance), and a pile (the ending's money-angel pile, or a vault's
  cash).
  - Close-up: reads as paper money: the grey-green note with engraving, the oval portrait, "100" in the
    corners, "BANK OF THE FEUD", the edges of individual notes on the sides, and a tan band with the
    amount.
  - Carried: no mint green; it reads as a bundle of notes; no shimmer or moiré.
  - Pile: the bundles read as money from a distance; the notes look slightly uneven.
- At most two redo rounds.

**Do NOT**
- Change the bundle's size, collision, origin or carry offsets, or anything in `sim/` or `content/`
  numbers.
- Copy any real banknote's design, portrait or lettering. Write no "$", "USD", "€" and so on.
- Add more materials or surfaces than the four, add a shader, or animate the notes.
- Start PT17-5's ending props.
- Touch the app icon.

## PT17-3 — Above the vaults

**Approach**
1. Read `FurnitureDresser._dress` (`godot/game/art/furniture_dresser.gd` about lines 152-270). The code-built
   kinds are `art` (abstract framed pictures, about 178), `clock` (223), `curtains` (234), `banner` (252,
   over both safes) and `shelf` (264). They are placed by `tools/build_house.gd`: `_vault` (about line
   522) hangs `banner` + `curtains/main` + `rug/family` + `band`; the room `_hang` calls are at about lines
   431-517. Check `build(...)`'s callers to learn which house (family) a placement belongs to.
2. **Family portraits.** Write a new tool, `godot/tools/make_portraits.gd`, and a runner
   `autobuild/make_portraits.mjs` modelled on `make_icon.mjs` (windowed). It stands the four real family
   members in each family's outfit (as they are, blank faces; `ArtTheme.member_for`, the
   `--capture-figure` code path) in front of a plain studio backdrop, lights them and renders a
   512x640 PNG per family into `godot/art/props/portraits/` (new): `portrait_team_a.png` and
   `portrait_team_b.png`.
3. Replace `banner` with a portrait over each safe. House A: a classic gilt oval frame with a moulded
   profile built in code (a ring of bevelled segments, gold theme material), the portrait on an oval
   canvas inside it. House B: a modern canvas print, a box canvas about 4 cm deep, the image on the
   front and the sides in the image's edge colour, with no frame. Drop the drapes around it, and the
   `band` strip too if it reads as fake (frames decide). Keep `rug/family`.
4. **Study (the other vault room).** Put a trophy shelf or a framed certificate on the wall beside the safe:
   gold in House A, silver in House B. Prefer real CC0 models (`autobuild/fetch_polyhaven.mjs`, then
   `tools/import_asset.gd`, kept unmerged like `display_shelves`). Search Poly Haven's model list for
   frames, clocks, trophies and books first. If nothing fits, use a framed certificate: a texture
   generated by the same portrait tool ("CERTIFICATE OF EXCELLENCE", a seal, lines of small text) in a
   code-built frame.
5. Replace the other fake pieces the same way, as far as time allows, in this order: the abstract `art/N`
   pictures, with landscape or still-life textures made by the tool or CC0 Poly Haven/ambientCG images
   (each house its own set); `clock`, with a CC0 wall clock model or a textured face; `curtains`, with
   the existing `rough_linen` texture and real folds. Both houses get the same set of objects, each in
   its own style.
6. Tell the houses apart by the placement's `family` (`&"team_a"` / `&"team_b"` style, whatever the code
   uses). For unflagged pieces, pass the house's family into `build` from its caller. Don't re-bake
   `content/levels/house.tres` unless you must. If you do, re-bake only dressing entries and check that
   `symmetry_probe` stays 190/190.
7. Log ASSETS / CREDITS, DECISIONS (REVIEW) and PROGRESS. Capture the frames, then run verify once,
   then commit. A task that needs more than one session stays `[~]` with a note.

**Already decided**
- House A = classic (gilt oval portrait, gold trophy or certificate), House B = modern (canvas print,
  silver). Mark it REVIEW.
- The portraits are rendered once by the tool and the PNGs committed, at 512x640, VRAM-compressed, with
  mipmaps.
- Every dressing piece stays non-colliding ("blocks nothing"), and per-room dressing stays inside the
  STYLE budgets (≤ 40k triangles and ≤ 60 dressing draws a room).
- The family `band` round the cash rooms may be removed if it looks fake. Log a plain row if it is.

**Files likely touched**
`godot/game/art/furniture_dresser.gd`, `godot/tools/make_portraits.gd` (new),
`autobuild/make_portraits.mjs` (new), `godot/art/props/portraits/` (new), `godot/art/props/polyhaven/`
(new models via `autobuild/fetch_polyhaven.mjs` + `godot/tools/import_asset.gd`),
`godot/art/theme/default_theme.tres` (frame and gold/silver materials), possibly `godot/tools/build_house.gd`
+ `godot/content/levels/house.tres` (only if placements must change), `ASSETS.md`, `CREDITS.md`,
`godot/content/credits.md`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- Full `node autobuild/verify.mjs` once at the end, healthy: symmetry 190/190, bot match identical to the
  last run (the art feeds nothing to the sim), and render approach / railing / kitchen inside their
  gates.
- **Capture set (one, at the end):** every vault room in both houses, the study and the master bedroom of
  House A and House B (4 views, from each room's door, facing the safe).
  - Bedroom: the family portrait over the safe reads as a photo of the four blank-faced members, gilt
    oval in A and canvas print in B.
  - Study: the trophy shelf or certificate reads as a real object, gold in A and silver in B.
  - Both: no cloth banner, emblem disc or fringe anywhere; nothing floats or sinks into the wall; the
    safe is still clear and readable.
- At most two redo rounds.

**Do NOT**
- Touch collision, zones, cash markers, safes or the sim.
- Change the characters' models.
- Make abstract or "emblem" art again.
- Merge Poly Haven pieces into the dressing mesh (they keep their LODs, as in the PT15-12 note).
- Use any brand, logo or real person's likeness.
- Run render_stats sweeps.
- Work on the jingle (PT17-4) or the ending sets.
