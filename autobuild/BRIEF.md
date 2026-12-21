# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-20 (playtest 21): top PROGRESS entry is PT20-6 (not a PT21 picture task): no frames
judged, no REDO. Briefed PT21-1, PT21-2, PT21-3. Earlier planner notes are in git history. -->

## PT21-3 — Real doors everywhere, nothing on the outside

**Approach**
1. `godot/game/art/shell_builder.gd` `_dress_opening` (lines 491-498): stop calling `_leaves` (the green
   casements against the outside wall). Keep the sill and the casing. Delete `_leaves` if nothing else uses it.
2. `godot/game/art/door_swinger.gd`: kinds `window` (line 118, now skipped) and `outer` become a static
   sliding glass door; `interior` keeps swinging; `front` unchanged.
3. Sliding door placement: the frame centred on the opening, on the INSIDE face of the wall, its width =
   opening + one panel width each side; the two panels slid fully aside, one over the wall on each side
   of the opening, so the walkable gap is the opening's full width. Scale the model's height to the
   opening's head. Which face is inside: the room side (reuse `_outside_sign`, line 165).
4. If a panel's place on the inside face clashes with a blocker (a corner, stair, furniture box), put both
   panels on the other side (stacked, 1 cm apart); if both sides clash, drop the panels and keep only the
   frame, and list that opening in `PROGRESS.md`.
5. Interior doors open into one room only: per doorway pick the swing side (see below), set
   `door.allowed` to that side only, and make the open leaf rest flat against the inside wall of that room.
   Keep the PT20-1 swing and rest areas clear on that side (the clip audit's doors section).
6. Use `ModelLod.reduced` for the sliding door with a triangle cap like `LEAF_TRIS` (start about 400 per
   door; there are many openings), and `OUTSIDE_RANGE` for visibility.
7. Check the guest builds the same doors: `door_swinger` is built from the level on both machines; confirm
   no host-only path (`grep` its caller in `game/`).
8. Run the clip audit's doors section once (under 10 min), shoot the set, judge, at most two redo rounds,
   verify once, commit.

**Already decided**
- The sliding door is static (no animation, no collision, no sim state): presentation only. REVIEW.
- Swing side for an interior door: the side that is not a hall or landing; if both sides are rooms, the side
  whose swing and rest areas are clear; if both are clear, the larger room. REVIEW.
- Back and side doors (`outer`) and all climb-through (`window`) openings get the same sliding door; the
  front door keeps `doors_front_double.glb` unchanged.
- Nothing is drawn on the outside face of any wall except the casing and the sill nose that are there now.
- Glass uses the theme's `glass` material if the model's glass looks opaque or black on this GPU.

**Files likely touched**
- `godot/game/art/shell_builder.gd`
- `godot/game/art/door_swinger.gd`
- `godot/tools/clip_audit.gd` only if its door checks assume two-way swings
- `godot/art/props/sketchfab/sliding_glass_door*.glb` (from PT21-1; re-import only if the panels are merged)
- `PROGRESS.md`, `DECISIONS.md`

**Done means**
- `door_swinger` prints no "cannot swing either way" line; every interior door reports one-way.
- Clip audit doors section 0 lines.
- The full verify once at the end: healthy; routes gate, symmetry 190/190, network ok (collision unchanged,
  so the bot match should be identical to PT21-2's).
- Capture set (ONE, at the end), both houses at mirrored spots: from inside and from outside, a
  climb-through opening, the back door, the side door, the front door, and an interior door open; plus one
  from the street showing no panel on any outside wall. Each must show: sliding panels over the inside wall
  with the full gap clear, nothing green standing against an outside wall, the interior door resting on the
  room side against the wall. Open each with Read and describe it in `PROGRESS.md`. At most two redo
  rounds. Final pictures in `autobuild/slice/pt21/PT21-3/`, every path listed in `PROGRESS.md`.

**Do NOT**
- Change any blocker, doorway box, zone or route. Panels carry no collision.
- Narrow any opening or let a frame or panel cross the walkable gap.
- Animate the sliding doors or add a door sim state.
- Touch furniture (PT21-2), the balcony (PT21-4), light leaks (PT21-6).
- Bot work, sweeps, new test files.
