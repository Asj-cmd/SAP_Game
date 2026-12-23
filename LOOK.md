# Look — rules every 3D asset follows (PT24-1)

One page. Every model, material and code-built piece in the houses, garden, street, menu and ending
follows these rules. Each rule has a number (L1..L8) that the style gate (PT24-4) cites; where a rule has
a figure, the gate tests that figure. 1 unit = 1 cm.

**Precedence.** For 3D assets (materials, texture density, edges, budgets, placement) LOOK.md wins over
`STYLE.md`. STYLE.md keeps the figures, motion, lighting, the threshold heights, readability and the UI.
STYLE §3.3's "about 2 texels per unit" is replaced by L5 for 3D assets.

## Rules

**L1 Believable, not photoreal.** Real proportions and real materials, tidy and simplified: the shape of a
thing and what it is made of read at chase distance; fine detail (screws, seams, labels, clutter) is left
out. Furniture is built to STYLE §3.1's thresholds (about 1.3x real), never toy-chunky or stylised.
*Judged by eye.*

**L2 One wear level: lived-in but tidy.** Clean surfaces, nothing broken. No grime, stains, rust, peeling
paint, scratches or dirt in any texture. *Judged by eye; PT24-4 does not test it.*

**L3 Soft edges.** Any corner a player can see has a bevel or rounded corner of at least **0.5 units**
(0.5 cm), or smooth shading across it (shared normals). Code-built boxes come from a bevelled-box helper;
an imported mesh fails when a large share of its edges are hard 90° corners with split normals (PT24-4
sets the share).

**L4 One palette.** Every albedo (texture after grading, or flat colour) sits near a palette colour below.
HSL saturation is **at most 0.35** for every surface except the family items and the cash.

| Name | sRGB hex | Use |
|---|---|---|
| warm white | `#E6DFD2` | ceilings, trim, ceramic, white paint |
| wall paint | `#DBD4C4` | plaster walls (STYLE's wall) |
| oak | `#8C6645` | oak floors, stair treads (STYLE's oak floor) |
| light oak | `#B08F6A` | furniture, worktop edges, doors |
| walnut | `#5C4232` | dark furniture, frames, leather |
| charcoal | `#3A3A3C` | painted wood, rubber, black metal, screens |
| brushed steel | `#9A9C9E` | appliances, handles, the safe's trim (metallic) |
| sage | `#A3AD9A` | fabric, plants' pots, a grey sage paler and greyer than family A's green |
| dusty blue | `#8494A2` | accent: fabric, pictures, crockery |
| ochre | `#B49F78` | accent: fabric, rugs, pictures |
| dusty rose | `#B39A94` | accent: fabric, rugs, pictures |
| slate | `#5E6670` | accent: tiles, roof, paving joints |

Reserved, **family items only** (doors, window frames, roofs, fascia, the family vault dressing, the
outfits; values from `godot/art/theme/default_theme.tres`, never changed here): family A door `#7A9473`
(`family_colours`), main `#458054`, roof `#709975`; family B door `#B3664D`, main `#C75433`, roof
`#EB805C`; the other `family_palettes` entries likewise. The cash green `#1A9E70` is also exempt: it must
stay the most saturated small object in any room (STYLE §3.4).

**L5 Texture density.** One grain size everywhere, in texels per metre of world surface:
- **props: 512 px/m, allowed 256-768**;
- **big surfaces: 256 px/m, allowed 128-384**. Big = walls, floors, ceilings, worktops, fences, paving,
  roofs, lawn, garden soil. Big surfaces are world-projected (triplanar), so the grain never stretches.

Untextured (flat colour) materials have no density and pass L5.

**L6 No light in textures.** No lighting, shadows, ambient occlusion or highlights painted into any
texture; the renderer lights the scene. Kept textures (books, screens, pictures) are graded copies with
the shadows lifted. *Judged by eye; PT24-4 does not test it.*

**L7 Budgets** (copied from STYLE "Budgets (P1-1)"):

| Asset | Triangles | Materials | Textures |
|---|---|---|---|
| Furniture / prop | **≤ 2,000**; **≤ 6,000** for hero pieces (safe/vault, jail pen and door, and any piece named hero in the PT24-3 table) | 1, **at most 2** | ≤ 512², ≤ 1024² for big surfaces |
| Cash bundle | **≤ 500** | 1 | ≤ 256² |
| Family member | **≤ 6,000** | 1 (theme) | ≤ 512², or none |

Materials come from the shared library (`godot/art/materials/`, PT24-2) unless the PT24-3 table names a
kept texture and why.

**L8 Not floating.** Every piece rests within **0.5 units** (0.5 cm) of what it stands on or hangs from:
no gap under a foot or behind a hanging back (pieces sunk into each other are the clip audit's job, not
L8's). Hanging pieces (pictures,
clocks, lamps, curtains, shelves) are measured against the wall or ceiling they hang from.
