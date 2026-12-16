# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

<!-- Planner 2026-12-16: top PROGRESS entry is PT17-6. Judged autobuild/frames/pt17_6/redo/win_1366, spin_1366,
full_1920, x2_full and redo/saved/cash-grab-2026-12-16-055411.png. Good: whole tilted sheet on screen at every size,
masthead, date line, headline, the family photo sharp, worn red RICH! stamp inside the photo's top right, Classifieds
with the yard-sale photo, buttons right of the sheet and on screen; mid-spin frame turned ~90 deg; the 2400 px save
is crisp and the note fans read there. Wrong: (1) the Pictured line reads "Dad - Player (you), Mom - Bot and
Daughter - Bot": HUD labels, not newspaper names; (2) at 1366 the "Saved to C:/Users/…" path wraps mid-word
("cashgr / ab-auto", "2026-12-1 / 6-055411") over four lines; (3) in the photo the brick wall ends about 12 % from
the right edge, showing sky, a fence and lawn behind the stamp, and a wooden stair rail pokes in at the left: it
reads as a set, not "in front of their house", and the family fills under half the photo's height. REDO items at
the top of PT17-7 (the only open task). -->
<!-- Earlier planner notes (2026-12-11 .. 2026-12-15) are in git history (autobuild/BRIEF.md before this commit). -->

## PT17-7 — Ending check, until clean

REDO (from PT17-6):
REDO: Pictured line: stop using `FamilyLineup.player_text` for the newspaper. Name members as `Dad (Sam)` for a named human, the bare role (`Mom`) for a bot or an unnamed player, no "(you)" and no "Bot" (the saved picture is shared). Example: "Pictured: the Green Family (Dad (Sam), Mom and Daughter)." Build the list in `end_flow.gd` about line 170-182; `FrontPage.pictured_line` keeps its signature.
REDO: Saved path: show `Saved to Pictures/Cash Grab/` on one line and the file name on the next (`picture_folder()` shortened to its last two parts; the full path stays in the Open folder button's action). No mid-word wraps at 1366x768.
REDO: Family photo framing: the wall must fill the photo behind the family edge to edge (no sky, fence, lawn beyond the wall's end, no stair rail): either widen / move the photo backdrop wall in `end_set.gd`, or move and narrow the PHOTO camera; then push in so the tallest member's head sits about 15 % below the photo's top and their feet about 15 % above its bottom. The stamp stays in the top right over plain wall. 2v2, 3v3 and 4v4 must all fit (4v4 is the widest row).

**Approach**
1. Fix the three REDO lines first (presentation only: `end_flow.gd`, `front_page.gd`, `end_set.gd` / `end_sequence.gd`).
2. Read `autobuild/ENDING_STORYBOARD.md` and the PT17-5 / PT17-6 "Left" notes in `PROGRESS.md`: they are the starting problem list (coin hard to see in a still, the angel dad's feet past the pile, a bundle passing through the son's head in W-B 4v4, the spin already ~0.9 size at 0.5 s).
3. Round 1: shoot the round's set (below), open every frame, and write in `PROGRESS.md` one line per problem actually seen (case, shot, what is wrong), using the task's words: clipping, floating, wrong speed, unreadable gag, missing member, text overflow, wrong names, stuck screen.
4. Fix them, smallest change first. Reshoot only the cases a fix touched, then start the next round with the full set. Stop when a round finds nothing, or after round 4.
5. Anything left after round 4: a numbered list for the user.
6. Write the user note (what to look at, what is REVIEW, anything left) at the TOP of `PROGRESS.md` and in `godot/PLAYTEST.md`.
7. If a session runs out mid-way, leave the task `[~]` with the round number and the open problem list in `PROGRESS.md`; the next session continues from there.

**Already decided**
- The round's set (one capture set per round, `--solo --capture-screen=end`, with the existing `--capture-end-view=win|lose`, `--capture-end-at=` and `--capture-front-save=` flags; read `frame_capture.gd` / `game_main.gd` for exact names): 6 base cases = Green wins and Orange wins x 2v2 / 3v3 / 4v4, windowed 1600x900, Kid Swap off. Per case: one frame mid each live shot (1.6 / 4.6 / 7.6 / 10.6 s, 2v2 per its dropped plan), the photo at 12.45 s (2v2 6.45 s), the page after the stamp (15 s; 2v2 9 s), and the receipt with its buttons. Plus Kid Swap ON for 4v4 (both winners): the live shots and the page (names must follow the swap). Plus fullscreen 1920x1080 for 3v3 Green: page, page after Save picture, receipt. Plus `--ui-scale=2` fullscreen: page and receipt once. Put each round in `autobuild/frames/pt17_7/r1/`, `r2/` ... and name files `<winner>_<size>[_ks|_fs|_x2]_<shot>.png`. A board via the existing `ending_board` tool is fine; no new tool.
- "Stuck screen" check: for the windowed and fullscreen 3v3 cases, confirm the log reaches the receipt with no input after the 30 s page limit, and that Space / Enter continue (one run each; read the END_SEQUENCE log lines, no frames needed).
- Up to four check rounds (PROMPT.md). Fixes inside a round count as part of that round.
- Fix scope: presentation only (`game/match/end_*.gd`, `front_page.gd`, `results_panel.gd`, `tools/build_figure_anims.gd` poses, `content/words.cfg`). The sim, bots, collision and tuning are not touched.
- The newspaper name rule (REDO 1) and the photo framing are REVIEW rows in `DECISIONS.md`. Any caption rewrite to fix overflow is REVIEW too; keep the words' tone.
- Spin: leave the 1 s cubic ease-out unless a frame shows a real problem; "mostly grown at 0.5 s" is already a REVIEW note for the user, not a defect.
- The coin (piggy shake): make it read in a still: a bigger coin (about 1.5x) with a bright rim, falling in front of her body, not behind; the angel dad: lay him so his heels stay on the pile (shift him or grow the pile, not stretch him).

**Files likely touched**
- `godot/game/match/end_flow.gd`, `godot/game/match/front_page.gd`, `godot/game/match/end_sequence.gd`, `godot/game/match/end_set.gd`, `godot/game/match/results_panel.gd` (the receipt), `godot/game/match/family_lineup.gd` (read only: `player_text`).
- `godot/tools/build_figure_anims.gd` (poses, if a gag needs it), `godot/content/words.cfg` (captions).
- `godot/tests/match_status_test.gd` + `autobuild/test_baseline.json` only if a pure function changes (the Pictured line rule: add its cases to the existing table and raise the count).
- `PROGRESS.md`, `godot/PLAYTEST.md`, `DECISIONS.md`, `PLAN.md` (tick).

**Done means**
- Two consecutive views of the same full set are not needed: the LAST round's full set shows none of the problem kinds above, in every case listed, or round 4 is done and the leftovers are listed for the user.
- The three REDO items are visibly fixed in that set: Pictured line with names in the new form (and Kid Swap names right), saved path on two clean lines at 1366 and 1600, photo with wall edge to edge and the family filling ~70 % of its height at 2v2, 3v3 and 4v4.
- `match_status_test` count unchanged or raised in the baseline, never lower.
- The full `node autobuild/verify.mjs`, ONCE at the very end just before the commit: healthy (suites at their counts, symmetry 190/190, bot match identical to the last run, 3v3 tick budget within limit, network ok, render views inside budget).
- User note at the top of `PROGRESS.md` and in `godot/PLAYTEST.md`.

**Do NOT**
- Shoot more than one set per round, or more than four rounds; no sweeps, probes, timing runs or new capture tools.
- Touch `sim/`, bots, collision, zones, tuning, or the match flow before the ending.
- Change the five-shot plan, timings (PAGE_AT 13, SKIP_AFTER 3) or drop rule in the storyboard; fix how shots look, not what they are.
- Redesign the masthead, the stamp, the jingles or the cash; add new gags; copy any real newspaper, film or game ending.
- Write new test files; add new tests for presentation beyond a pure-function case already in `match_status_test`.
- Run verify at the start or more than once.
