# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

(PT10-6 frames checked by the planner 2026-12-06: kitchen runner, house A front hall rug and doormat,
house B study rug are solid with crisp edges, no speckle or float. No REDO.)

## PT10-9 — Character art choice (the user decides)

**Approach**
1. Option A: unzip `autobuild/Incoming/Quaternius Ultimate Modular Men.zip` and `...Women.zip`
   (`autobuild/unzip_pack.mjs`, out of git). Pick per member: dad (heavier body, comb-over-like
   short hair), mom (bob or nearest), son (mohawk-like hair if the pack has one, else closest short
   hair), daughter (pigtails or nearest). Convert with `godot/tools/convert_character.gd` into
   `res://art/characters/candidates/` (gitignored), painted in the family outfit colours, faces
   blank (drop eyes/brows/mouth meshes), hair kept as modelled.
2. Option B: KayKit Adventurers / Character pack (CC0) or similar CC0 humanoid set. Try
   `autobuild/fetch_url.mjs` for the itch/GitHub release zip. If it cannot be fetched unattended,
   write its exact URL and target folder (`autobuild/Incoming/kaykit/`) in `BLOCKED.md` and make the
   sheet with A only, column B marked "not fetched".
3. Render one sheet with `autobuild/character_compare.mjs` (`--figures=` current four members, then
   A's four, then B's four; `--out=autobuild/slice --name=characters_compare`), close (6 m) and 20 m,
   combined into `autobuild/slice/characters_compare.png` (one image, labelled rows/columns if the
   tool supports it; otherwise two files `_close` / `_20m` plus a note).
4. Log both packs in `ASSETS.md` (licence checked from the zip's licence file).
5. Add a `BLOCKED.md` entry: "Pick the character set: A (Ultimate Modular), B (<pack>), or keep
   current", pointing to the sheet, saying PT10-10 and PT10-11 wait on it and the pick goes in
   `DECISIONS.md`.

**Already decided**
- Nothing in the game switches: the theme's members stay as they are. Candidates live only under
  the gitignored candidates folder.
- Faces blank (D2), no outline (PT8-1). Static idle pose is enough for the sheet.
- Free CC0 only (D10); no paid packs, no AI generators.
- Log in `DECISIONS.md` (REVIEW) which body/hair each member got in A and B.

**Files likely touched**
- `godot/tools/convert_character.gd`, `autobuild/character_compare.mjs`, `autobuild/unzip_pack.mjs`,
  `autobuild/fetch_url.mjs` (use, change only if needed), `ASSETS.md`, `BLOCKED.md`, `DECISIONS.md`,
  `autobuild/slice/characters_compare.png` (new)

**Done means**
- The sheet exists and shows three columns/groups (current, A, B or "not fetched") of four members,
  close and at 20 m, same light. Open it with Read and describe in `PROGRESS.md` what each group
  actually looks like (hair shapes, clipping, read at 20 m). **At most one redo.**
- `BLOCKED.md` entry present; `ASSETS.md` rows present; PT10-9 ticked; PT10-10 stays `[B]`.
- Full `node autobuild/verify.mjs` healthy, run ONCE at the end before committing (nothing in the
  game changed, so it must match the previous numbers).

**Do NOT**
- Swap the game's figures, re-rig, rebake (`rerig_family.mjs`), or touch animations (that is PT10-10).
- Commit the unzipped packs or candidate .glb files; add test files; sweeps or turnarounds.
- Copy another game's characters; use non-CC0 or paid assets.
