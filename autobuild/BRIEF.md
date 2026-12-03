# Briefs for the next open tasks

Written by the planner from a quick read. If a fact here is wrong, the code and `DECISIONS.md` win.

## PT6-8 — Replace the minimap

**Approach**
1. Read `game/greybox/team_tell_overlay.gd` (map card: `card_rect`, `MAP_*`, the held/big path, `pointer`)
   and `game/greybox/match_hud.gd` (cash bar, `bar_layout`, `top_block_bottom`).
2. Stop drawing the small always-on map card. Keep the big map exactly as it is, drawn only while the
   map key (Tab, already rebindable) is held. The world-space teammate marks are not touched.
3. Add the **family strip** to `MatchHud`: under each half of the cash bar, one icon per seated member
   (team_size icons, so 2-4) in seat order, left family under the left half, right family under the right.
   Each icon is that member's minimap shape (`TeamTellOverlay.pointer`: dad square, mom diamond, son
   triangle, daughter circle) in its family colour, ~14 px, 6 px apart.
4. Icon states: FREE = filled shape; CARRYING = filled shape plus a small banknote badge (the HUD's
   existing banknote icon) above it; JAILED = shape at 35 % alpha with the whole seconds left under it
   ("12"). Your own icon gets the cream outline the map pointer already uses for "mine".
5. Put the decision in one static func, e.g. `MatchHud.strip_states(world, team_id) -> Array[Dictionary]`
   ({member, state, seconds_left}), reading the confirmed world only. Jail time left comes from the
   entity's capture timer in `sim/core/sim_entity.gd` (read the field name there; do not add sim state).
6. Add **edge arrows**: a static func, e.g. `TeamTellOverlay.arrow_targets(world, mine) -> Array[int]`,
   returns (a) every jailed teammate of the local player and (b) every opponent carrying a bundle of the
   local family. Draw an arrow only for a target that is off screen or behind the camera, clamped to the
   screen edge with a 40 px margin, pointing at it.
7. Raise `top_block_bottom()` by the strip height so the PT6-2 headline still sits clear under it.
8. Update `HOW_TO_PLAY.md` (no corner map; Tab shows the map; what the strip and arrows mean) and
   `godot/PLAYTEST.md` if it mentions the minimap.

**Already decided**
- Arrows: 18 px chevrons at alpha 0.45. Jailed teammate = own family colour; own cash carried away =
  the carrier's family colour. Arrows hide during the lineup, end sequence and results, the same as the
  marks (PT6-2 b). REVIEW.
- Strip icons ~14 px, jailed at 35 % alpha with seconds under them, banknote badge for carrying. REVIEW.
- The D3 (b) "minimap" team-tell option now means the Tab map only. Log in `DECISIONS.md` (REVIEW),
  with a note on the PT5-2 row that the always-on card is gone.
- Tab map unchanged: it already shows both families (`MAP_SHOWS_ENEMIES`); no redesign.
- Presentation only: no sim, snapshot or network change.

**Files likely touched**
- `godot/game/greybox/match_hud.gd`, `godot/game/greybox/team_tell_overlay.gd`,
  `godot/game/greybox/greybox_main.gd` (wiring, hide rules)
- `godot/tests/match_status_test.gd` (table cases; ratchet its pin in `autobuild/test_baseline.json`)
- `HOW_TO_PLAY.md`, `godot/PLAYTEST.md`, `DECISIONS.md`, `PLAN.md`, `PROGRESS.md`

**Done means**
- Table cases in `match_status_test.gd` (no new test file): strip state for free / carrying / jailed with
  seconds left, for 2v2 and 4v4 rosters; arrow targets for no event, a teammate jailed, an opponent
  carrying our cash, an opponent carrying their own cash (no arrow), and our own carrier (no arrow).
- The small map card is not drawn in a match unless the map key is held (check the draw path).
- Full `node autobuild/verify.mjs` run ONCE at the end, just before the commit: `VERIFY: healthy`.
- **One capture set at the end** (HUD on, the way PT5-2 shot `autobuild/frames/pt5_2/`), into
  `autobuild/frames/pt6_8/`:
  1. normal play: cash bar with both strips under it, all free, no corner map;
  2. a teammate jailed: a greyed icon with seconds, and a faint edge arrow pointing toward the jail;
  3. an opponent carrying our cash: a banknote badge on that opponent's icon and an arrow toward them;
  4. Tab held: the big map, as it was.
  Open each with Read and say in `PROGRESS.md` what it actually shows. At most ONE redo.

**Do NOT**
- Redesign the Tab map, change the marks over heads, or add new team-tell options.
- Touch the sim, the snapshot or `LobbyState`.
- Write new test files, run sweeps or probes, or work on bot balance.
- Copy another game's HUD layout or icons; use the shapes and icons the HUD already has.

## PT6-9 — Longer lineup

**Approach**
1. The lineup is drawn during the sim's COUNTDOWN (`greybox_main.gd` `_update_lineup`, `FamilyLineup`),
   which lasts `GameModeDef.pre_round_seconds` (3.0 in `content/modes/house_*.tres`).
2. Add `first_pre_round_seconds: float = 6.0` to `content/modes/game_mode_def.gd`, set in all four
   `house_*.tres`. `MatchFlowSystem._pre_round_seconds` uses it when entering raid 1 of a match and
   `pre_round_seconds` (3.0) for later raids. Update `bot_match.gd` `_regulation_ticks` for the extra 3 s.
3. Raid 1 (6 s) shot list, both families drawn, every body turned to face the other family's row across
   the fence: 0-1.5 s wide side-on shot along the fence showing both rows; 1.5-3.75 s the local player's
   family close (the current lineup camera); 3.75-6 s the other family close (same framing, mirrored).
   Hard cuts. Later raids (3 s): the current single-family shot, with titles.
4. Each member plays one idle gesture from the animation set already imported (pick from the clips
   the FigureAnimator already knows; a small shrug, glance or weight shift). If no fitting clip exists,
   a short procedural bone nudge in the animator. No new mocap downloads.
5. New `godot/content/lineup_titles.cfg`: one section per member id (dad, mom, elder_boy, younger_boy,
   elder_girl, younger_girl; the kid ids are whatever `ArtTheme` / `FamilyMember` use), at least 8 lines
   each. Loader in `FamilyLineup` (static parse, like `EndSequence.parse_titles`), with a built-in line
   per member if the file is missing. Add the file to the export `include_filter`.
6. The title shows as a smaller second line under the existing "<ROLE> - <name>" label.
7. Pick titles deterministically on every machine: clone the confirmed world's RNG (`world.rng.clone()`,
   never draw from `world.rng` itself) at raid 1's COUNTDOWN and draw one index per seat, no repeat within
   a family. First check whether the world seed differs per match: if every session starts with the same
   seed, the first match would always show the same titles; in that case add a host-drawn
   `title_seed: int` to `LobbyState` (version bump, cleaned and ignored if malformed) and seed from it.
8. Marker triangles stay hidden (PT6-2 b); check the hide rule still covers the new shots.

**Already decided**
- 6 s for raid 1 only; later raids keep 3 s. REVIEW (log in `DECISIONS.md`).
- Families face each other across the fence during the lineup (replaces "face out of own house"). REVIEW.
- Titles: dry, adult, deadpan; about the character's household habits, not the player. No insults about
  bodies, no pop-culture quotes, no catchphrases from other games. Starting set (write the rest in the
  same voice, at least 8 per member):
  - Dad: "Calls it 'my thermostat'", "Owns a label maker. Uses it.", "Has a favourite ladder",
    "Reads the manual for fun", "Still mad about the electricity bill".
  - Mom: "Has the HOA president on speed dial", "Keeps receipts. All of them.", "Returns things without
    a receipt anyway", "Knows what you did to the lawn".
  - Son: "Has never closed a cupboard", "Eats cereal at 4 pm", "Believes the dishwasher is a cupboard".
  - Daughter: "Will tell your secrets for $5", "Charges interest on borrowed pens", "Has a spreadsheet
    of grudges".
  REVIEW (the user reads these).
- Titles are presentation: no sim change beyond the countdown length field.

**Files likely touched**
- `godot/game/greybox/family_lineup.gd`, `godot/game/greybox/greybox_main.gd`
- `godot/content/modes/game_mode_def.gd`, `godot/content/modes/house_{1v1,2v2,3v3,4v4}.tres`
- `godot/sim/systems/match_flow_system.gd`, `godot/tools/bot_match.gd`
- `godot/content/lineup_titles.cfg` (new), `godot/export_presets.cfg` (include filter)
- possibly the lobby state file (`grep -rn "class_name LobbyState" godot`) if a seed is needed
- `godot/tests/scoring_flow_test.gd` (countdown length cases), `godot/tests/family_names_test.gd` (title
  parse cases); ratchet pins in `autobuild/test_baseline.json`

**Done means**
- `scoring_flow_test`: raid 1 countdown is 6 s, raid 2 countdown is 3 s, rematch raid 1 is 6 s again.
- Title parse cases (in an existing suite): comments, missing member, fewer than 8 lines falls back,
  same seed gives the same picks, no repeat within a family.
- Full `node autobuild/verify.mjs` ONCE at the end, just before the commit: healthy, symmetry 190/190,
  net_smoke ticks agree. Expect bot_match times to grow by 3 s; stall budget must still hold.
- **One capture set at the end**, solo 3v3 raid 1, into `autobuild/frames/pt6_9/`: the wide shot at
  ~0.8 s (both rows facing each other over the fence), own family at ~2.5 s, other family at ~5 s.
  Each must show readable "<ROLE> - <name>" plus a title line, no marker triangles, no HUD clutter
  over faces. Open each with Read and describe in `PROGRESS.md`. At most ONE redo.

**Do NOT**
- Lengthen every raid's countdown, or change round, jail or score numbers.
- Draw from `world.rng` itself (it would change the match) or put titles in the snapshot.
- Write cringe one-liners, puns about money, or lines lifted from other games or shows.
- Add new test files, sweeps or bot work.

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
