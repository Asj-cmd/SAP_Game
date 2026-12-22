# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-22 (playtest 21): top PROGRESS entry is PT21-6 (a picture task): judged its after
frames in autobuild/slice/pt21/PT21-6/ (after_fronthall_shut_a/b, after_fronthall_open_a/b,
after_backhall_shut_a/b). The shut front doors show no patch and the leaves fill the opening; the open
doorway's patch is back (pale in A, warm in B); the floor lamp's glow in B's back hall reads. REDO items
from PT21-6 go at the top of PT21-7. Briefed PT21-7, PT21-8, PT21-9. Earlier planner notes are in git history. -->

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
