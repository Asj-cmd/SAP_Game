# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

(PT10-6 frames checked by the planner 2026-12-06: kitchen runner, house A front hall rug and doormat,
house B study rug are solid with crisp edges, no speckle or float. No REDO.)

## PT10-8 — Receipt

**Approach**
1. In `results_panel.gd` drop the `ROW_WINNER` row ("WINNER: <family>" / "WINNER: NOBODY (DRAW)");
   the stamp headline stays the only winner. Delete `bill_winner` / `bill_draw` from `words.cfg` if
   nothing else uses them (a draw stamp already says draw via `title_for(&"")`; check).
2. Raid-by-raid tally: `MatchTally` records, on the tick `world.round_winner` turns non-empty in the
   CONFIRMED world, `{raid, winner, margin}` where margin = |score_for(team_a) − score_for(team_b)|
   (bundles). Presentation-side only, same on every machine (like PT6-10). Reset with the tally.
3. Print one line per raid under the family blocks: "RAID 1 · <Name> Family · by 3 bundles"
   (words.cfg keys `bill_raid_line`, `bill_raid_draw`, singular "1 bundle").
4. MVP: one line per family, "MVP: <player name> — <n> busts|rescues|bundles moved". Rule in content
   data: a new `[mvp]` section in `content/awards.cfg` with per-stat weights. Stats: `stashed`
   (= cash moved), `rescues`, and a NEW per-player `busts` stat. MatchTally's `caught` is per VICTIM
   (DECISIONS PT9-3), so add `busts`: on the tick a body turns captured, credit the nearest body of
   the other family within `CaptureSystem.within_reach` (ties: lower entity id), the same way
   `_rescuer_of` credits rescues. Highest weighted score wins, ties → lower seat order. No MVP line
   if the family's best score is 0.
5. Capitalise family names everywhere: `FamilyNames.display` (and `name_of`) uppercases the first
   letter of each word of the typed name; `LobbyState.clean_name` stays as is (the wire keeps what was
   typed). All-caps headlines unchanged.
6. Keep the paper short: at 1600x900 the whole receipt plus buttons fits without scrolling.

**Already decided**
- Tally and MVP are counted in `MatchTally` from the confirmed world; nothing added to the sim,
  snapshot or network.
- Capitalising is display-only, first letter of each space-separated word ("van der berg" →
  "Van Der Berg"). Log in `DECISIONS.md` as REVIEW, superseding the PT7-1 "exactly as typed" row.
- Receipt layout change (winner row gone, raid lines, MVP lines) logged as REVIEW.
- MVP weights: bust 2, rescue 2, bundle stashed 1 (in `awards.cfg`, REVIEW).

**Files likely touched**
- `godot/game/greybox/results_panel.gd`, `godot/game/greybox/match_tally.gd`,
  `godot/game/greybox/family_names.gd`, `godot/content/awards.cfg`, `godot/content/words.cfg`,
  `godot/tests/family_names_test.gd` (capitalising rows), the existing results/tally test if there is
  one (grep `match_tally` in `godot/tests/`), `HOW_TO_PLAY.md` ("The results bill"), `DECISIONS.md`

**Done means**
- Table rows added to existing test files: raid tally (A wins by 3, B by 1, a drawn raid), MVP pick
  (clear leader, tie → lower seat, all zero → none), capitalising ("patel", "van der berg", "O'neil",
  already "Kumar", empty → default name). Pins in `verify.mjs` ratcheted.
- Full `node autobuild/verify.mjs` healthy, run ONCE at the end before committing.
- **Capture set (the only one):** the results receipt at 1600x900 for a won feud (pilot `results`
  shot or `--capture-screen=end` path) from both families' view if cheap, else one. Must show: the
  stamp once, no "WINNER:" line, one line per raid with margins, one MVP line per family, family names
  capitalised, nothing cut off or overlapping. Describe in `PROGRESS.md`. **At most one redo.**

**Do NOT**
- Bring back the stat columns, totals or award descriptions PT7-3 / PT9-3 removed.
- Change the sim, snapshot format or `LobbyState`; touch bot logic; sweeps; new test files.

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
