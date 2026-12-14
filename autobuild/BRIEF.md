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
