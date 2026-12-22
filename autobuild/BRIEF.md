# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-22 (playtest 22): top PROGRESS entry is PT22-3 (a picture task). Judged its four
frames in autobuild/slice/pt22/PT22-3/: receipt_1280 (whole paper and both buttons on screen, airy rows,
blank line at each rule, the WINNER stamp alone in a wide band), receipt_1920 (same, larger, calm),
receipt_long (three raids, names cut with "…", stamp "WINNER · FEATHERSTONEHAUG FAMILY" on one line
in its box; the stamp's name is the stored name, which FamilyNames caps at MAX_TYPED when typed, so not
a missing "…"). Nothing wrong: no REDO. Briefed PT22-4, PT22-5, PT22-6. Earlier notes are in git history. -->

## PT22-6 — Doors fit their frames

**Approach**
1. Read `ShellBuilder`'s casing code (`shell_builder.gd` ~436-500: `casing_width`, `casing_depth` from
   the theme; the jambs are drawn OUTSIDE the opening, `o0 - width .. o0`), and `door_swinger.gd`
   (`FLOOR_GAP` 1.5, `HEAD_GAP` 1.0, `EDGE_GAP` 1.0, `MEET_OVERLAP` 2.0, `MEET_OFFSET` 0.6,
   `FRONT_JAMB_X` 93.2 / `FRONT_JAMB_FACE` 92.8, `_door` at ~213), and the sliding frame models.
2. Measure before changing: in the audit tool, for every doorway (interior, front, outer, sliding),
   closed, both houses, both sides: the gaps leaf-to-casing at each jamb, at the head, at the floor, at a
   meeting edge, and casing-to-wall-opening (including any see-through reveal where the casing depth or
   leaf thickness is less than the wall). Write the table in `PROGRESS.md`.
3. Fix by construction: casing inner edge = wall opening edge exactly; leaf = casing inner size minus
   at most 0.5 cm per side (e.g. `HEAD_GAP`/`EDGE_GAP` 0.4); meeting edges of double doors ≤ 0.5; the
   floor gap may stay 1.5 only if the floor gap is excluded by the task's "leaf, frame and wall" (it is a
   leaf-to-floor gap; keep it, say so). Fix any reveal by making the casing/lining cover the wall's full
   depth. The front door model's jamb cut must line up with the casing too.
4. Check the leaf still swings without clipping the casing or floor (PT20-1's swing/rest areas; the
   doors section of the clip audit must stay at 0).
5. Add the check `gaps` to `godot/tools/clip_audit.gd` (as a section next to `doors`, ~818-910) and to
   `autobuild/clip_audit.mjs`'s `toolSections`; run `--only=doors,gaps` (one run, under 10 min).
6. Shoot the one capture set, judge, up to two redo rounds, verify once, commit.

**Already decided**
- Tolerance 0.5 cm, measured closed, from both sides, every doorway, both houses; the floor gap
  (leaf-to-floor) is not part of the rule.
- Fix in the drawn geometry only: wall openings, blockers, zones and doorway sizes in the level are
  NOT changed (no rebuild/rebake of `house.tres`); the casing and leaf adapt to the opening.
- New audit section name: `gaps` (`--only=gaps`), report lines `GAP <door> <where> <cm>`, ends at
  `total=0`.
- Log in DECISIONS: the new gap constants (plain row).

**Files likely touched**
- `godot/game/art/door_swinger.gd`
- `godot/game/art/shell_builder.gd`, `godot/art/theme/default_theme.tres` (`casing_width`/`casing_depth`,
  only if needed)
- `godot/tools/clip_audit.gd`, `autobuild/clip_audit.mjs`
- `DECISIONS.md`, `PROGRESS.md`

**Done means**
- `PROGRESS.md` has the before table and the after numbers; `node autobuild/clip_audit.mjs
  --only=doors,gaps` ends `total=0`.
- Full `node autobuild/verify.mjs` once at the end, just before commit; every suite at its count,
  symmetry 191/191.
- **Capture (one set, 1600x900, High, clean):** each kind of door (interior single, interior double if
  any, front, outer/back, sliding frame) shut, from both sides, in both houses, plus close-ups at a jamb,
  the head and a meeting edge. Each must show the leaf meeting its frame with no visible light or wall
  showing through, and the frame sitting tight to the wall opening. Describe each in `PROGRESS.md`. At
  most two redo rounds. Final pictures in `autobuild/slice/pt22/PT22-6/`.

**Do NOT**
- Change the level's openings, blockers, zones or `content/` (no rebake); doors stay drawn-only, no
  collision.
- Replace the sliding doors or add hinged outside doors (that is PT22-7).
- Add a new test file; the check lives in the clip audit.
