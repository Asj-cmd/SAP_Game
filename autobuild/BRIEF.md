# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-22 (playtest 21): top PROGRESS entry is PT21-6 (a picture task): judged its after
frames in autobuild/slice/pt21/PT21-6/ (after_fronthall_shut_a/b, after_fronthall_open_a/b,
after_backhall_shut_a/b). The shut front doors show no patch and the leaves fill the opening; the open
doorway's patch is back (pale in A, warm in B); the floor lamp's glow in B's back hall reads. REDO items
from PT21-6 go at the top of PT21-7. Briefed PT21-7, PT21-8, PT21-9. Earlier planner notes are in git history. -->

## PT21-8 — Stamp sound

**Approach**
1. In `results_panel.gd`, the stamp step is added about line 847 (`_step(t, STEP_STAMP, 0, STAMP_SECONDS)`). `_process` (about line 1143) emits `sound.emit(&"stamp")` when the step's START `at` is crossed. The stamp lands at `at + STAMP_SECONDS` (0.2 s later). Find where `state_at` (about line 869, and the land read about line 926) turns on the ink and the shake.
2. Pull the cue choice out of `_process` into a static helper, for example `static func cues_between(before: float, now: float, steps) -> Array[StringName]`, that gives `&"till"` for bell steps at `at` and `&"stamp"` at the stamp's LAND time (`at + duration`). `_process` emits what it returns.
3. Make sure `state_at` starts the ink and the shake at the same instant, the land time: ink 0 before it, ink shown and the shake non-zero from the first frame at or after it. Use the same comparison (`> before and <= now`) for both, so they can never be a frame apart.
4. Pick the new sound from Kenney Impact Sounds (CC0), already in the git-ignored `autobuild/Incoming/kenney/impact-sounds/Audio/`. Copy the chosen file into `godot/art/audio/sfx/` (or wherever `seize_thump` lives; follow that folder), then run headless `--import` and restore `project.godot` afterwards (see memory: `headless-import-adds-mcp-autoloads`).
5. Point the `stamp` entry in `game/audio/game_audio.gd` (about line 121, now `seize_thump` at -1 dB, pitch 0.85) at the new file. Match its loudest 100 ms to the old stamp's level as played (-10.4 dBFS, comment about line 98) by setting `db`.
6. Add the sync cases to the existing `tests/match_status_test.gd` (table-driven, no new file). Step a built timeline at 1/30 s and at 1/60 s from 0 to the finish. The frame where `cues_between` gives `&"stamp"` must be the same frame where `state_at` first shows the ink and the shake, and no frame may give the stamp before the land time. Ratchet the pinned count.
7. Log the file in `ASSETS.md` (CC0, Kenney, the file name, what it is used for).

**Already decided**
- Sound: one Kenney file, no layering. Sessions can't hear, so pick by its numbers: short attack, low and dull (a soft heavy thud). First choice is an `impactSoft_heavy_00x` file if the pack has it, otherwise `impactPunch_heavy_00x`. Read peak and length with the tools already used for audio levels (`tools/` audio probes / the GameAudio comments' method). Log the choice in DECISIONS as **REVIEW** (tone of a sound), saying which file and that the user should listen.
- The `till` bell keeps its timing.
- If Space (`skip`) jumps past the land, no stamp sound plays. Keep it that way.
- Keep the class `fixed` (never stolen).

**Files likely touched**
`godot/game/match/results_panel.gd`, `godot/game/audio/game_audio.gd`, `godot/art/audio/...` (new: the stamp .ogg and its .import), `godot/tests/match_status_test.gd`, `ASSETS.md`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- The new sync cases pass at 1/30 and at 1/60: the stamp sound, the ink and the shake fall on the same frame, and no earlier frame has the sound.
- Full `node autobuild/verify.mjs` run ONCE at the end, before committing, all green (with the ratcheted count).
- The game loads the new file with no import error: check the game log line for the sound's load, or a headless `--check-only` run.
- No frames, no sheets (a sound task).

**Do NOT**
- Shoot receipt frames. Do not touch the receipt's rows (PT21-7) or the front page's `page_stamp`.
- Synthesise a sound, or use anything that is not CC0.
- Change `STAMP_SECONDS` or the stamp's look.

## PT21-9 — Credits

**Approach**
1. In `ASSETS.md`, the 13 Sketchfab rows from PT21-1 are already there, marked "(credit: PT21-9)". Find each one and the game file it became, and check whether it is placed (Grep the GLB name in `godot/game` and `godot/content`). The filing cabinet ("File Cabinets-Freepoly.org") is unused, so it is not credited unless something places it.
2. Add one line per credited model to `CREDITS.md` (repo root) under "Models under CC BY 4.0", in the exact format of the existing lines: `"Title" by Author - link - Licensed under CC BY 4.0`. Add " (modified)" after the title for the desktop computer (new screen), the bookcase pack (split), the safe if PT21-2 added its plaque, and the sliding door (cut to fit). Check any other PT21 change in ASSETS.md's "Yes, by ..." column. Plain scale, decimation and atlasing are already covered by the section's "Changes made" sentence.
3. Copy `CREDITS.md` to `godot/content/credits.md` byte for byte. `autobuild/build.mjs` does this copy at build time, and the in-game credits screen (`game/match/main_menu.gd`, `CREDITS_PATH`) reads the copy. Copy with node fs, not a shell redirect.
4. In `ASSETS.md`, change each row's "(credit: PT21-9)" to "(credited: CREDITS.md)".
5. Run verify once, commit.

**Already decided**
- "CC0 - Coat Hanger" is CC0 1.0, not CC BY. Credit it anyway (the user asked) with its true licence: put it on its own line after the CC BY list as `"CC0 - Coat Hanger" by plaggy - link - CC0 1.0`. Never write a licence that is not the model's. Log this in DECISIONS (not REVIEW).
- Kenney's Impact Sounds (PT21-8) are CC0. Add them to the existing Kenney / CC0 thank-you part of CREDITS.md if there is one. Otherwise ASSETS.md is enough.
- No new credits screen layout. If the screen scrolls, the added lines just make it longer.

**Files likely touched**
`CREDITS.md`, `godot/content/credits.md`, `ASSETS.md`, `DECISIONS.md`, `PROGRESS.md`.

**Done means**
- Every placed model from the 13 has a line in `CREDITS.md` with its title, author, link and licence, and "(modified)" where it applies. The filing cabinet is absent unless it is placed.
- `godot/content/credits.md` is identical to `CREDITS.md` (compare bytes with node).
- Full `node autobuild/verify.mjs` run ONCE at the end, before committing, all green.
- No frames.

**Do NOT**
- Capture the credits screen, restyle it, or add a test file for it.
- Reword or reorder the existing credit lines.
- Touch any model file, or place the filing cabinet just to credit it.
