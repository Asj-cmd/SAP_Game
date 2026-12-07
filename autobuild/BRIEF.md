# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT12-3 — Results screen as a printing bill

**Approach**
1. `ResultsPanel` (`godot/game/greybox/results_panel.gd`) today is one centred paper column, built by
   the pure `bill_lines()` (~l.271) with row kinds shop / header / item / mvp / rule / raid / total /
   winner. `show_for` (~l.371) is called from `greybox_main.gd` with the world, `_tally` and the lineup
   seed.
2. Split the screen in two:
   - **Right: the receipt.** CASH GRAB shop header and the date line (`meta_text`), a rule, one row per
     raid ("Raid 1 · <family>" with the winner's banked bundles at that raid's end on the right; a drawn
     raid "Raid 2 · Drawn" with "3–3"), a rule, one bold TOTAL row per family, then the red WINNER stamp
     (`UiTheme.stamp`, still in the code) at an angle over the bottom of the paper. Keep the paper,
     zigzag edges and barcode.
   - **Left: one stats card per family.** Family header in its colour, then busts made, times busted,
     rescues and MVP: the existing bill items and the `mvp_note` row, moved off the receipt.
3. Make the rows two pure statics: `receipt_rows(...)` and `stat_cards(...)`. They replace
   `bill_lines` for this screen.
4. Animation as a pure timeline. Add `static func print_steps(raid_count: int, family_count: int)
   -> Array[Dictionary]` (each `{at, kind, index}`) and `static func state_at(t, steps) -> Dictionary`
   (rows visible, each number's shown value, stamp shown, cards alpha). The panel's `_process` only
   applies `state_at(elapsed)`.
5. Order of the steps:
   - the paper slides up from below (0.5 s);
   - each raid row prints in turn (0.6 s apart), its number counting 0 → value over 0.4 s, with a
     ka-ching on each;
   - each TOTAL row counts up (0.8 s each);
   - a 0.3 s pause, then the stamp thumps down (scale 1.6 → 1.0 over 0.2 s, about -12°) with the stamp
     sound;
   - the stat cards fade in over 0.4 s.
6. Space (a fresh press, not an echo) jumps to the finished state at any time before the end. Do not
   give the buttons focus until the timeline is finished, so the first Space can never press "Another
   raid". After the finish, Space does nothing new; the buttons and Enter keep their current behaviour.
7. Sounds through `GameAudio`'s placeless sound path (`game/audio/game_audio.gd`, "a sound with no
   place", ~l.189).
8. Words: new keys in `godot/content/words.cfg`, each with a fallback in code (as PT11-6 did).
   Update the results section of `HOW_TO_PLAY.md`.

**Already decided**
- The stamp comes back: it replaces PT11-6's "WINNER: <family>" last row. The winner shows once, as
  the stamp. "DRAWN" stamp if a feud ever ends level. Log in `DECISIONS.md` as **REVIEW** (replaces
  PT11-6's no-stamp choice).
- The raid row's number is the raid winner's banked bundles at that raid's end (`banked[winner]` from
  `MatchTally.raids()`); TOTAL is the summed `banked`, as now (use PT12-1's shared
  `MatchTally.total_banked` if it exists by then).
- The date line keeps PT11-6's rule (each machine's own clock, never sent). The raids-won and MVP
  numbers come from the tally as now, so they are the same on every machine.
- Layout at 1600x900: receipt column 520 px wide, its centre about 62 % across the screen; stat cards
  360 px wide, stacked, centred about 26 % across; buttons under the receipt as now.
- Timings: constants in `results_panel.gd` (presentation, not content data).
- Sounds: first try one CC0 cash-register / till sound from OpenGameArt or a Kenney audio pack (no
  login). If that fails after two attempts, use the shipped Kenney `art/audio/sfx/cash_2.ogg` at pitch
  1.3 for the ka-ching. The stamp is `art/audio/sfx/seize_thump.ogg`. Log in `ASSETS.md` and
  `CREDITS.md`, and the choice in `DECISIONS.md`.
- Unused leftovers (`closing_line`, `receipt_lines.cfg`, `title_for`) stay in place. Note them in
  `PROGRESS.md`.

**Files likely touched**
- `godot/game/greybox/results_panel.gd`
- `godot/game/greybox/ui_theme.gd` (stamp, only if needed)
- `godot/game/audio/game_audio.gd`
- `godot/game/greybox/greybox_main.gd` (only the Space / focus handling and capture hooks)
- `godot/game/greybox/match_tally.gd` (only if the shared sum is missing)
- `godot/content/words.cfg`
- `godot/art/audio/sfx/` (new sound, if fetched)
- `godot/tests/match_status_test.gd`
- `HOW_TO_PLAY.md`, `ASSETS.md`, `CREDITS.md`, `DECISIONS.md`, `PROGRESS.md`, `PLAN.md`

**Done means**
- A table in `match_status_test` (count ratcheted) covers:
  - receipt row order for 2 and 3 raids and for a drawn raid: shop, date, raids, TOTALs, then the
    stamp, and no stats on the receipt;
  - card contents per family (4 rows);
  - the `print_steps` order and strictly rising times;
  - `state_at` at 0, mid-raid-row (number between 0 and its value), just before and after the stamp,
    and the end;
  - the skip: after Space, `state_at` equals the finished state, with every number at its value, the
    stamp shown and the cards' alpha at 1.
- `node autobuild/verify.mjs` (full, once, at the end, just before committing) is green.
- **Frames, ONE set at the end**, through `godot --path godot -- --capture-screen=results` (add a
  `--capture-results-at=<s>` like `--capture-end-at` if the pose cannot hold mid-print):
  1. The finished screen at 1600x900. It must show:
     - the receipt on the right with the header, the raid rows, the TOTALs and the angled red stamp;
     - the two stat cards on the left, fully visible;
     - nothing overlapping or cut off, and the buttons visible.
  2. One mid-print frame, during the second raid row. It must show the paper up, the first raid row
     done, the second partly counted, and no TOTAL, stamp or cards yet.
- Open both with Read and write what you see in `PROGRESS.md`. **At most one redo.**

**Do NOT**
- Do not touch the end sequence (PT12-1 / PT12-2).
- Do not add awards, jokes or extra sentences to the receipt.
- Do not send anything new over the network.
- No new test file.
- No sweeps, and no frames beyond the two above.
- Do not change the sim or `MatchTally`'s counting rules.
- No paid or login-only sound sites.
