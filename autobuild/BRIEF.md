# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT6-10 — Results as a funny receipt

**Approach**
1. Add `MatchTally` (new, `godot/game/greybox/match_tally.gd`), owned by `greybox_main.gd`, fed once per
   confirmed tick with the confirmed world (the same place `_feedback_body` / `_feedback_scores` diff
   the world). Reset at match start (raid 1 COUNTDOWN), kept through MATCH_END.
2. Per actor it counts: **cash stolen** (carrying_id goes from none to a bundle of the other family),
   **stashed** (a team's score rises: credit the actor whose bundle it was when it last left a carrier's
   hands, else nobody), **times caught** (is_captured false -> true), **rescues** (a teammate's
   is_captured true -> false before their jail time ran out: credit the nearest free teammate inside
   that jail zone, ties by lower entity id; a timeout credits nobody), **distance walked** (sum of
   horizontal moves per tick in metres, ignoring any single-tick move over 100 units, which is a seize
   or reset teleport). Confirmed world only, so every machine gets the same numbers.
3. Awards from a content file, new `godot/content/awards.cfg`: one section per award with `name`,
   `line` (the dry sub-line), `stat` and `rule` (`most` / `least` / `zero`), a priority order, and
   `min` (a floor so "most rescues: 0" does not win). Pick in priority order, one award per player,
   no award given twice; ties by seat order. A fallback award ("Present", "Was there.") so everyone gets
   one.
4. Rebuild `ResultsPanel` as a receipt: a narrow cream paper card (~460 px), monospace-looking body
   (use the existing body font with tabular digits if no mono font is shipped; no new font needed),
   a header ("<WINNER> WINS THE FEUD" from words.cfg, raid score), then one block per family: each
   player line "<ROLE> - <name>" with stolen / stashed / caught / rescues / metres, the award in caps
   with its line, then the family TOTAL, then a dashed rule. Footer: "THANK YOU FOR RAIDING" style line
   from words.cfg, and the existing Another raid / Back to the street buttons below the card.
5. Keep the results card's trigger, buttons, signals and the PT3-1 music rule untouched.

**Already decided**
- Awards (REVIEW, names and rules in `awards.cfg`): "Sticky Fingers" most stolen; "Bank Run" most
  stashed; "Jailbird" most caught; "Good Samaritan" most rescues; "Mall Walker" most metres; "Couch
  Potato" least metres; "Untouchable" zero caught (with stolen >= 1); fallback "Present".
  Lines in the same dry voice ("Took what wasn't nailed down.", "Knows the cell by heart.").
- Receipt look: cream paper, charcoal ink, dashed rules, family names in their colours, no confetti.
  REVIEW.
- No sim events are added: counting is done by diffing the confirmed world. If `SimWorld` already exposes
  its emitted `CaptureEvent.released` (with `rescuer`) to the game side, use that rescuer instead of
  the nearest-teammate rule and say so in `PROGRESS.md`.

**Files likely touched**
- `godot/game/greybox/match_tally.gd` (new; commit its `.uid`, run the headless `--import` for a new
  class_name), `godot/game/greybox/results_panel.gd`, `godot/game/greybox/greybox_main.gd`
- `godot/content/awards.cfg` (new), `godot/content/words.cfg` (receipt header/footer keys),
  `godot/export_presets.cfg` (include filter)
- `godot/tests/match_status_test.gd` (award pick cases; ratchet pin in `autobuild/test_baseline.json`)
- `HOW_TO_PLAY.md` (how to edit awards.cfg), `DECISIONS.md`, `PLAN.md`, `PROGRESS.md`

**Done means**
- Award pick table cases (existing suite): clear winners per stat, a tie (seat order), a stat floor
  not met, nobody getting two awards, everyone getting one (fallback), the file missing (built-in set).
- Tally cases if cheap: a teleport tick not counted as distance, a timeout not counted as a rescue.
- Full `node autobuild/verify.mjs` ONCE at the end, just before the commit: healthy.
- **One capture set at the end** into `autobuild/frames/pt6_10/`: the receipt after a solo 3v3 match,
  and the receipt after a 4v4 match (longest list). Each must show both families' blocks, every player
  line with numbers that are not all zero, one award per player, totals, and nothing cut off at 1080p.
  Open each with Read and describe in `PROGRESS.md`. At most ONE redo.

**Do NOT**
- Add events, counters or fields to the sim, snapshot or network messages.
- Change the end sequence (PT6-11 does that) or the music rule.
- Add new test files, sweeps, or bot work; do not tune bots to make the receipt look busier.
- Copy another game's results screen or award names.
