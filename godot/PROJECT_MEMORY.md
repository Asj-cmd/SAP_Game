# Project memory

Written to close a two-session split: design review happened in one place and
building in another, and a person had to carry context between them. This is
that context.

Read it alongside the other docs. It carries what none of them do — the working
method, the mistakes and what they cost, and where things actually stand.

---

## 1. Document map

| Document | What it is | Trust |
|---|---|---|
| `ARCHITECTURE.md` | How the code is structured, and why. §3 contract, §6 decisions, §9 extension points | Current |
| `WORLD_AUTHORING.md` | Collision, validator, thresholds, the authoring pipeline | Current |
| `DESIGN_DIRECTION.md` | What the game is trying to be. Settled decisions, verbs, distribution | Current |
| `CLAUDE.md` | Testing policy, looking-at-the-screen rule, conventions | Current — binding |
| `HOUSE_LAYOUT.md` | The buildable house spec — floors, vertical stacking, connections, lot | Current. Rewritten; §5 records what it replaced |
| `PROJECT_MEMORY.md` | This file | Current |

## 2. Where things stand

Target team sizes are 2v2 to 4v4 (DECISIONS.md D8). Since P0-5d the game starts 3v3 with bots in empty seats; the menu picks 1v1-4v4 for solo and hosting (`--team-size=N` on the command line), and a guest plays at the host's size. 1v1 is a test setup only.

**Pace (P0-11).** `move_speed` is 540 (was 440) after the first human playtest
found the game slow; crouch and carry are scales of it. To compare a number
against another, sweep it as an argument: `node autobuild/side_sweep.mjs
--tuning.move_speed=440` or `--mode.capture_seconds=24`. The summary says how
rounds ended, which a winner count alone hides.

**Complete and working.** The simulation layer — core, capture, movement,
scoring, match flow, carry — all deterministic, all content-driven. Collision
with swept segment tests and a broadphase. A walkable surface, nav graph and
bot director. Networking end to end: command codec, ENet transport behind a
session-shaped interface, prediction with rollback, snapshot reconciliation,
lobby with seats that outlive their occupants, reconnect by token. A grey-box
playable with a third-person camera, and capture tooling that can look anywhere.

**v1 task list done (2026-11-17).** Every PLAN task is done or deferred by the
user (bot balance, P3-3d/e/f). Verbs, family art, house and exterior, HUD, menus,
lobby, audio, feedback, first-run guide, loss/lag tests, Steam transport (against
a fake), Windows export (`node autobuild/build.mjs`, 118.5 MB) and docs are in.
Release candidate `v0.1.0-rc1` is tagged locally. **Still waits on the user:**
GodotSteam and a Steamworks app (BLOCKED.md), a human playtest, the REVIEW items
in DECISIONS.md, and pushing the tag.

**Verbs built since.** Crouch (a smaller collision body, slower, fits gaps a
standing body cannot), jump (an impulse, capped to the headroom the VISIBLE
body has), and throw (a deterministic ballistic arc, not a physics body).
Vault was built and then removed: jump does the same traversal and cannot clip
by construction, which the vault could and did. The three of them are
simulation state that presentation reads, per ARCHITECTURE §9; all are drawn
since P2-3/P4-2. Slide and drop-from-height are not in v1 (D9).

**Known constraint.** The development machine is a GeForce GT 730M, which cannot
run Godot's Forward+ renderer — it crashes during shader-cache load. Compatibility
only, which rules out the ambient occlusion and post-processing the Three.js MVP
had. This will matter at the art phase and is not a bug to fix.

## 3. The working method

These were learned expensively. Each is a rule because ignoring it cost a
session.

**Measure before changing.** Three times a plausible theory was overturned by
measurement, and each time acting on the theory would have masked the real cause:

- The doorway stall looked like a steering problem. Implementing the fix moved
  the number from 558 to 582. The real cause was a constant bias re-rolled per
  errand rather than per tick.
- Zero captures looked like the houses being too far apart. Teams met eighteen
  times — all of them on neutral ground where capture is illegal.
- A behaviour change from an indexed predicate looked like a broadphase bug. The
  index was exact; the *old hand-copy* was wrong.

**Build the instrument before the investigation.** The validator before the
level, the stall metric before the doorway fix, the encounter counter before the
layout argument, look-anywhere capture before the wall joins, the audit harness
before the predicate swap. Every one found something the direct approach missed.

**A check that can't fail is indistinguishable from one that passes.** The desync
trigger read zero for weeks because packet loss leaves a guest *behind*, not
*wrong*. Prove a scanner can see by planting an offender. Pin expected check
counts, because a smaller green number is not a passing one. A validator row that
silently skips is not a validator row.

**Sample the workload, not a model of it.** Random segments missed the real
query distribution. Lattice-aligned segments — a considered second attempt —
missed it too. Running both implementations on live match traffic found it in
one match.

**Watch for one field doing two jobs.** It only becomes visible when the two jobs
disagree. Zones inferring "outdoors" from neutrality. `AABB.intersects` used as
both containment and overlap. A periodic re-plan that was also the stuck-recovery
mechanism — cache it away and every bot pins at a french window for 662 seconds
with a green suite.

**When the symptom is invisible to the instrument, measure the cause.** A
screenshot cannot show z-fighting. Counting shared blocker volumes can: 42 pairs
to 0.

**The mean is the wrong statistic for feel.** Median tick 1.6 ms, p99 113 ms.
Not slow — hitching several times a second.

**Read the log before theorising.** A blank game window produced two plausible
theories, both real bugs, neither the cause. Godot had printed the exact error at
startup: a camera reparented into a viewport it already had a parent in.

**Never put the safest place on the busiest route.** The neutral strip between
the houses was both the crossroads and the only place capture was illegal, so
every encounter happened where nothing could come of it.

## 4. Review errors, and what they cost

Recorded so the next reviewer is calibrated, and so these aren't repeated.

**Min-cut 3 as a hard gate was the expensive one.** Requiring three independent
routes into every room was pushed as a design rule and made a load-bearing check.
It was flagged at the time — *"that's the rule shaping the architecture, a
pressure toward compartmented houses"* — and waved through. A generator
satisfying a graph inequality builds whatever satisfies the inequality: eighteen
compartmented rooms across three floors, light wells, two staircases, and a house
nobody had designed. The floor is now 2. Three was an aspiration that ended up
commissioning a maze.

**A\* was recommended and lost on measurement.** Three implementations, all
slower than the flood they replaced. At 13,778 nodes GDScript's constant factors
beat the asymptotics — the flood's inner loop is an append and a cursor bump.
Caching, the other half of the suggestion, is what worked.

**Smaller misses.** "Humans self-heal from latched intent" — they don't; a player
holding one direction had the identical bug. The headless hang attributed to an
autoload — it was a full best-of-three running inside `_initialize()`. Two
candidate causes for the blank window — both real defects, neither responsible.

The pattern: reviewer hypotheses about *mechanism* have been wrong more often
than right. Reviewer suggestions about *method* — measure this, build that
instrument first, separate those concerns — have held up. Weight them
accordingly.

## 5. The house, and why it was rebuilt twice

**First rebuild.** The generated house - eighteen rooms, three storeys, built to
satisfy the routing gate - was replaced by a hand-drawn one. Coordinates chosen
and commented rather than solved for.

**Second rebuild, after playing it.** That house was three rooms in a line, one
room deep: 24 m by 8 m, which is a terrace. Every door was on the front, because
the front was the only long face - so there was no way to come round the back of
anything. And a flight of eleven treads is 704 long in a 755 room, so the
staircase filled the room, started hard against a wall, and had to be approached
by walking into a corner.

It is now **two rooms by two, sixteen metres square**, over two floors:

    hall / landing   full depth down one side, holds a staircase
    jail / bedroom   at the BACK, away from the enemy house
    kitchen / vault  at the front

Doors on three of the four faces; the fourth is left blank so the house has a
back to it. Two staircases, one in the hall and one in the jail, so no single
body holds the upstairs - a staircase is a single edge in the route graph, and
with one of them the vault has exactly one way in however the upper floor is
arranged.

**The storey came down from 330 to 240** - eight steps rather than eleven. That
is what makes a flight fit a room with floor to spare, and 2.4 m is what a real
ceiling is. Still a whole number of steps, which §12 requires.

Placement stays generated - two hand-written copies would drift. Rooms are
drawn.

**Two sampling rules were learned here and are in `WORLD_AUTHORING` §11.** The
world must be a whole number of fill cells or a turned copy is sampled at a
different phase and silently differs from its twin. And a floor tint must follow
the walkable footprint rather than the room rectangle, or it paints over the
stairwell and the player climbs through what looks like a solid floor.

**The principle:** scale a level after it plays well, not before. Eighteen rooms
existed before ten seconds of fun did.

`HOUSE_LAYOUT.md` describes the first one and should not be built from.

**Next: the layout is being specified by the player.** The house so far has been
drawn by whoever was building it, which is why it has been rebuilt twice. A
described plan is coming; treat this one as scaffolding to be replaced rather
than something to defend.

**P3-8 (2026-11-17): the boundary fence is the territory line.** Every point in
the lot has an owning team: `yard_a` is the half of the lot west of the fence
(x < 3640), `yard_b` the half east of it, and the rooms win inside the houses.
There is no neutral zone in the level any more (`ZoneDef.Role.NEUTRAL` stays for
test rigs). "Am I on my own side?" is `world.zone_at(p).is_owned_by(team)`,
which is what P4-8's home-side speed reads. A seizure needs both bodies on the
captor's ground and nothing solid between them (`CaptureSystem`), so a doorway
seizure from house to yard works. The houses are 2400 apart wall to wall (was
520), with a 400 gate in the middle of the fence and two 160 crossings near its
ends, and each house has an outside back staircase to Landing B.

**One rule that is NOT a bug, and was measured to check.** A team can seize an
intruder anywhere on ground it owns - and cannot in the other house or yard, in
its own pen, or in its own vault while the intruder's 5 s
safe-room grant is running. That last one bites hardest: the raider is protected
in the very room the defender most wants to catch them in. It is Variant B
working as specified (`DESIGN_DIRECTION` §4) and it reads from the chair as "I
cannot put the opponent in jail". Worth revisiting as a design question; it is
not a fault.

## 6. Live queue

Items 1-3 are done - see `55e0b9e` and the commit that added this line.

1. ~~Replace the trellis with a balcony drop.~~ **Done.** Both upstairs rooms
   have a one-way window onto the garden instead; no structure. Cutting the
   trellis outright would have left one staircase as the only vertical link, and
   a staircase is a single edge in the route graph - so with one of them the
   vault has exactly one way in however the upper floor is arranged. Upstairs
   vault, two ways in, one stair: any two of the three. There are two flights
   now, at opposite ends, and the vault sits between them.
2. ~~Check whether the trellis stall survives.~~ **It did not.** 232 stalls
   became 69 and the cluster of 201 at that one point ceased to exist. Nothing
   was debugged.
3. ~~Re-measure before the amortised flooding.~~ **Not needed.** p99 113 -> 41 ms
   and 80 -> 18 over-budget ticks in 600, from the smaller world alone.
3b. ~~Routing floods most of the house.~~ **Halved.** The search runs from both
   ends now, meeting in the middle: 59% of the nodes settled, p99 93 -> 73 ms,
   over-budget ticks 58 -> 44. Note that the ROUTES CHANGED - same length,
   different tie-breaks on 2,908 of 6,599 pairs - which is documented in
   `NavGraph._trace` and means a replay saved before it will not reproduce.

3c. ~~Routing costs more than a tick.~~ **Cut by a third.** 38 -> 25 ms a
   route, p99 68 -> 57 ms, from two changes that turned out to be the only ones
   that mattered: the surface now keeps its adjacency FLAT (the baked format was
   already compressed-sparse-row; it was being unpacked into a Dictionary on
   load and re-packed on save), and the router's queues are PackedInt32Array
   rather than Array[int].

   **The profile is the useful part, because it contradicts the obvious
   guesses.** Of a 38 ms route: full-graph allocations 0.02 ms, smoothing 0.9,
   neighbour lookups 11, and the rest the loop body. The Dictionary lookup was
   the single biggest line - `Dictionary.get` with a default allocates a fresh
   array on every miss, once per settled node.

   **Three cleverer things were built, measured and thrown away**, all recorded
   in `NavGraph` so they are not rebuilt:
   - accessor methods over the flat arrays - 48 ms, WORSE than the dictionary,
     because three GDScript dispatches beat one hash lookup;
   - A* with a bucketed frontier - halves the nodes settled, 10,354 -> 5,414,
     and is still slower at 35.6 ms because rescanning lanes costs more than the
     expansions it saves. An admissible heuristic does exist: horizontal cell
     distance, floored, zero overestimates over 380 pairs. Adding height
     overestimates by 50% - a stair gains height WHILE moving horizontally;
   - stopping the distance flood once it reaches a bot's candidates - 30%
     SLOWER, because the errands are scattered across both houses and reaching
     them all means visiting 15,839 of 15,987 stances anyway.

   At this size the per-node BOOKKEEPING is the cost, not the node count.
   Anything clever has to be nearly free to be worth it.

   **What is left.** A route is ~25 ms against a 33 ms tick and a bot decision
   also floods distances (~14 ms), so a tick doing both still goes over - 43-47
   of 600. The remaining fix is not a faster search: it is not doing both in one
   tick, by spreading a decision across several. That is a scheduling change to
   BotDirector, not an algorithm change to NavGraph.
4. **Bot route variety** - it takes the same approach every time, which is
   solvable after two rounds. **Attempted twice, reverted twice. Do not try a
   third time without a different idea.**

   The mechanism works and is three lines: the search settles ties by neighbour
   visiting order, so rotating that order per bot varies the line without
   lengthening it. Measured 1 -> 3 distinct approaches into each cash room from
   eight seats, every seat perfectly repeatable, routes staying 19-21 legs.

   It costs more than it is worth. The rotation lands in the innermost loop of
   the router - once per settled node, twelve thousand times per route - and
   every way of writing it made the tick worse than not having it:

   | version | p99 | worst |
   |---|---|---|
   | no variety (current) | 73-78 ms | ~120 ms |
   | rotated copy per node | 130 ms | 748 ms |
   | index with a modulo | 86 ms | 129 ms |
   | branch hoisted, two loops | 117 ms | 198 ms |

   Against a 33 ms budget, where the baseline is already over 44 ticks in 600.
   The next real move is making routing cheap enough that this is affordable -
   see below - not another way to write the rotation.
5. **Encounter to seizure conversion.** Held until a human has played: 14% may
   be a bot deficiency rather than a game problem, and tuning the game to fix the
   bots would make it worse for people.

Also closed: the two houses were measurably different despite one being an exact
turn of the other. The world was not a whole number of sampling cells, so the
turned copy landed at a different phase against the grid - 4,072 stances against
3,986, different route counts, and raiding at 89% against 28%. Fixed by sizing
the world in whole cells; the builder now refuses to write a scene that breaks
it. See `WORLD_AUTHORING.md` §11.

## 6a. The storey is 360, and the house is proportional

Raised from 300 (ten steps) to **360 (twelve)**, before the Blender work, because
it is a constant here and would be a re-model there.

**It was too MEAN, not too tall.** A 1000-unit room with the old 260 clear
height was 3.85 wide for every 1 tall, against about 1.67 for a real room - the
house read as a wide flat box. No horizontal change was needed or made: raising
the storey moved the room to 3.12 and the whole house to 2.90 : 1, which is
still generously wide for the camera (§8) without being a corridor with a lid.

**It also fixed the verbs.** 320 of clear height over a 180 body is 140 of
headroom, and landing on a `vault_height` ledge needs 300 of clear. The indoor
jump went 71 -> 128 and now gets on top of waist-high things; it could not
before, and the jump's ceiling cap still holds at zero clipped ticks.

**Three numbers stopped being hand-written.** `UPPER` and `ROOF` were hardcoded
at 600/900 while `STOREY` said 300 - three values agreeing by hand, which is the
drift that let `carry_speed_scale` sit wrong for months. They derive now, as does
`FLIGHT_STEPS` (was a literal `10` in the loop and a `RUN * 10.0` constant).

**Checked, because the point was to break nothing:** both houses still bake to
4481 stances each (difference 0, so the turned copy still samples in phase);
raid distances 21 vs 20 legs; escape drop 360 against a max_drop of 480, so the
one-way balcony still works; the flight is 696 of a 1000 room, leaving 304 of
floor; lot, margins and corridor untouched; `sim/` and tuning have zero diff.
458 tests, bot_match DETERMINISTIC with a winner, netcode digests identical.

**One real cost.** Over-budget ticks went 43-47 -> 67-71 of 600, measured three
times. p99 is about the same (57 -> 65 ms) but more ticks cross the line: taller
storeys mean longer flights and more stances per column, so bots decide more
often. Routing is the same speed per route. This does not change the conclusion
in §6b - the fix is scheduling, not a faster search - but the pressure is higher
than it was.

## 6b. What is actually left before Blender

Asked directly, and answered by measuring rather than from memory.

**Nothing BLOCKS the art work.** The export convention WORLD_AUTHORING §6
specifies is already implemented in `blockout_baker.gd` - it reads `blocker_*`,
`shell`, `spawn_<team>_<slot>`, `cash_<team>_<index>` and zone nodes out of any
scene, and nothing in it cares whether that scene came from Godot or a `.glb`.
Swapping the source changes where the boxes come from and nothing about what
they mean. Art and collision stay separate by naming, so scenery can never
silently change what a player walks through.

**One thing gets WORSE after art, not better, and is the strongest candidate
for doing first.** Routing: p99 68 ms against a 33 ms budget, 48 of 600 ticks
over, one re-route settling 12,052 of 15,987 stances at 35 ms. The frame has no
art in it yet. Every prop, light and material lands on top of that, and a
stutter that is currently "the bots think too hard" becomes indistinguishable
from "the art is too heavy" once both are true. Diagnosing it now is cheap;
diagnosing it through a renderer is not.

**Three things that are genuinely optional first**, in the order I would do
them:

1. Make routing affordable (above). Unblocks queue item 4 as a side effect.
2. Draw the verbs. Jump and throw are simulation-correct and read as nothing -
   a thrown bundle moves, but no arc is legible. Cheap, and it makes a
   playtest worth more.
3. The scale rule in WORLD_AUTHORING §8 - rooms 7-8 m, doorways 2.4 m, "when
   the camera and realism disagree, the camera wins". The current house already
   obeys it. Worth re-reading before modelling, because rebuilding a modelled
   house costs considerably more than rebuilding a blockout did.

## 6b-ii. The tick budget is met in 1v1 - and the cause was not routing

**0 of 600 ticks over budget**, from 66, measured three times; p99 about 70 ms
-> about 25; average bot thinking 7.6 -> 3.4 ms. Behaviour unchanged: bot_match
returns exactly the numbers it did before (12 pick-ups, 8 deposits, same
winner, 42 s of stalls).

**The cause was `WalkableSurface.nearest()`, which nobody suspected because one
call is cheap.** It scanned every stance - 1.4 ms - and a bot asks it once per
candidate errand, 23 of them, so every DECISION spent 33 ms on it: more than the
distance flood, and by itself the whole tick. Found by attributing the worst
ticks to what each bot did on them, which showed a single flood-plus-decide
costing 55-63 ms when the flood alone measured 14.

It is now bucketed by horizontal cell and searched ring by ring, and it is EXACT
- it returns the same node the scan did, including the lower-index tie-break.
Checked over 42,000 queries (ties, bucket edges, far outside the shell, with
limits) and pinned by a navigation test that was mutation-checked: drop the
tie-break and it reports 8,032 mismatches. 61x faster for the points the game
actually asks about.

**Tried and REVERTED: rationing heavy work to one flood-or-route per tick.**
It looked like the obvious fix and the per-tick attribution even showed it
working. It still had to go: it took bot_match from 12 pick-ups to 4, stalls
from 42 s to 182 s, and no winner, because a bot told to wait kept its stale
route and stuck. One targeted fix (not freezing a deferred bot) changed nothing,
and 1v1 does not need rationing once nearest() is fast - lifting the cap scored
0 over budget too. Do not re-add it without a different answer to deferral.

**3v3 is still over** on about 5-6% of ticks (45-54 of 900 with six bots). The
cost there is the distance flood: ~14 ms to visit 16,000 stances in GDScript,
and with six bots deciding, those ticks land at a median of ~30 ms. Already on
the flat adjacency and a packed queue, so there is no cheap exact win left. The
real options are fewer floods (a coarser per-room distance table) or moving the
flood to native code. This matters when team_size goes above 1, not before.

**Re-measured (autobuild P0-2): the flood is NOT the main 3v3 cost.** Timed per
phase over ~690 ticks with six bots: steering 5.9 s, of which the look-ahead's
`is_reachable_between` was 4.1 s (23,265 checks, ~178 us each, ~6 per bot per
tick); decisions 3.0 s; routes 0.5 s. The median 3v3 tick is ~13 ms of steady
steering before any decision lands. Splitting a decision over two ticks did
nothing for 3v3 and took bot_match stalls 42 -> 178 s (reverted). An exact
bounding-box reject in `blocks_segment` is in (bit-identical match, -14%); the
rest is the broadphase gathering every cell in a long segment's bounding box.
`perf_probe.gd -- --team-size=3` reproduces it.

**Fixed (autobuild P0-2b): 3v3 at 0-1 of 600 over, gated in verify.mjs; 4v4
at 0 in most runs (up to 5) with worst ticks at 31-34 ms, printed but not gated. Four changes, in the order the measurements found them. (1) The
broadphase returned each blocker once PER CELL: 36.7 candidates a test, 6.1
distinct, so it now keeps a deduplicated list per query box. Exact. (2) The
decision flood was the spike, so `HopFlood` walks it 2000 stances a tick and the
bot decides on its previous table until the new one is done. That is the
"different answer to deferral" asked for above: only the DISTANCE TABLE waits,
never the decision or the route, and 1v1 bot_match gives the same numbers as
before. (3) The look-ahead tests the step-up lift once per tick, not once per
waypoint. Exact. (4) `nearest()` cost 147 us for decision destinations (room
centres are mid-air), so `NavGraph.stance_near` remembers them. Exact.
A long route (12-19 ms) is now the biggest single cost on a bad tick.

## 6c. Teams are built but not switched on

Superseded in part by DECISIONS.md D8 (target 2v2 to 4v4). **Since P0-2c each team
size has its own mode file, `content/modes/house_NvN.tres`** (round length, jail time,
escalation; the cash count still comes from the level's markers), `GreyBoxLevel` loads
the one for its size, and `verify.mjs` gates the bot match at 3v3 with 1v1 kept as a
second check. What the sweep found is in PROGRESS.md (2026-11-12, P0-2c).

`team_size` was 1 in the grey box until P0-5d (now 3) and the whole roster machinery already handles
more: `SimWorld.populate_roster` spawns a body per slot, `TeamDef` carries a
spawn point for each, and the house bakes FOUR spawns per team (three until
P0-5c; a missing marker clamps onto the last one). 3v3 is one
line, not a feature.

Tried it, to see rather than guess. It is dramatically livelier - 47 pick-ups
against 12, 24 seizures against 6, 53 encounters against 12 - and still
deterministic. It also ran the full six minutes without a winner, where 1v1
finishes in four, because more bodies means more rescues and cash changing
hands faster than either side can bank it.

So it is a TUNING job, not a plumbing one: round length, capture sentence and
cash-per-team all assume a single raider. Left at 1 until somebody has played
it, since those numbers are a feel judgement and the bots cannot make it.

## 6c-ii. The side bias was the router's tie-break, not the house (P0-5b)

**Whoever lived in House A won.** Team_a won 20 of 24 sweep matches at 2v2-4v4
(P0-2c). `bot_match --swap-houses` gives each team the other's house while the
seating order stays by name: at 2v2 the team in House A then won 8 of 8 as
`team_b`, after 7 of 8 as `team_a` (3v3 swapped: 3 of 3). So it was not seating,
spawn order or entity ids. The House B side spent about twice as long on enemy
ground and lost anyway: picked cash up in House A and got seized carrying it
(2v2 seed 1: 16 pick-ups, 6 deposits, seized 10 times), with 15 of 33
encounters at one spot by House A's front stair against 7 at its twin.

**The content was exact** - `tools/symmetry_probe.gd`: all 189 blockers, 19
rooms and 15,921 stances with identical neighbours turn onto twins. (It did
find every House B marker one unit off its twin - placed as a one-unit box's
corner - fixed in `build_house.gd`, re-baked. Too small to matter, but real.)

**The routes were not.** BFS breaks ties between equal shortest paths by
neighbour visiting order, and every stance stored its edges in one world-axis
order, +x -x +z -z. In the turned house that is the mirror-image order, so the
same trip went round the other side of every stairwell and doorway: 161 of 200
random trips took a different line from their twin. Reversing the order moved
the result (2v2: team_a 7-1 became 2-5). Fixed - `NavGraph` keeps the edges in
two orders and `_trace` picks by direction of travel; 200 of 200 now match.

**It was not the only one, and fixing it alone changed nothing** (team_a still
8 of 8 at 2v2, House A still 4 of 4 swapped). The lesson: one confirmed cause
is not THE cause. What found the rest was `tools/twin_probe.gd`: play a match
and its house-swapped twin side by side - same ids, same random streams - and
stop at the first tick a body stops being the turned copy of its twin. Every
stop was the same bug in a different place: **a tie broken by index or by
neighbour order, both of which are world scan order**, so House B got the
mirror-image answer:

1. `WalkableSurface.stance_under` - among stances at one height, "the stance I
   am standing on" was the first by index, i.e. the one furthest toward -x/-z,
   not the one under the body. A bot's escape step leaned one way in House A,
   the other in House B. Now nearest wins.
2. `WorldCollisionDef.segment_hits_box` - a sight line ENDING exactly on a wall
   face (a waypoint flush against a doorway jamb) entered at t = 1 +/- a float32
   hair, so a doorway was see-through in one house only. Now the step is a
   double difference and the entry a quotient: exactly 1, exactly contact.
3. `CaptureSystem._holding_spot` - the pen's middle falls between four stances;
   index chose a different corner per house. Now nearer the world's middle wins.
   (PT6-2: the pen now has up to four spots; the later ones also tie on that,
   and break by which side of the pen-to-middle line they are on, a cross
   product that survives the half turn.)
4. `BotDirector._stance_step_toward` - two neighbours equally close to the goal
   went by neighbour order. Now the shorter step wins.

With those, a 2v2 match stays the exact turned copy of its twin for 28 s (it
was 3.5 s), until float drift (positions at x and 5400-x round differently)
changes a re-route - noise, not direction. Results: PROGRESS.md P0-5b.

**Rule for new code:** a tie in `sim/` must break on something that turns with
the house (distance to the body, to the goal, to the world's middle), and only
then on index. `twin_probe --no-noise` finds the ones that don't.

**Known residuals:** bots' choice noise is drawn per candidate in room-name
order, so after a swap the draws land on the other house's rooms (unbiased,
but it ends the twin - hence `--no-noise`); points exactly on the yard_a/yard_b
midline resolve to yard_a; a route with start and goal in one column uses the
"ahead" order in both houses; `nearest()` breaks exact distance ties by index.
Entity ids still order movement, the head-on sidestep side and the capture
loop, which follows the SEAT, not the house. Measured after the fixes with
`node autobuild/side_sweep.mjs` (bot_match `--once`, seeds 1-8 at 2v2/3v3/4v4,
each seed also `--swap-houses`; 48 matches): by seat name team_a 24, team_b 20;
by house A 24, B 20; 4 undecided. Swapped alone: team_a 11, team_b 11 of 24.
Within noise (one standard deviation over 44 decided is about 3), so the
seat-ordered loops were left alone. If a later sweep leans by NAME but not by
house, they are where to look.

## 6c-iii. A zone's centre is not a place in the zone (P3-3b)

The 4v4 "study corner" stall that appeared with the furniture was not about
furniture. Bots PATROL to a zone's box centre, and three of those centres were
wrong places: a yard wraps its house, so its centre is inside the house, in
the upstairs study / landing B wall (the stance nearest it is the study's NE
corner: 35 past the wall face, against a 30 arrival radius, so the bot pushed
there for the whole errand); the lot's centre is nearest a stance in House A's
bedroom (both teams "patrolling neutral ground" guarded team_a's cash room,
a side bias); and since P3-3 the jail's and kitchen's centres are nearest a
furniture TOP, which no walk reaches, so the route was empty. Furniture only
made the match visit them differently.

`NavGraph.zone_point` now answers "a place in this zone a body can walk to":
the centre where its nearest stance is in the zone and on foot, else the
on-foot stance in the zone nearest the centre, ties (the lot is its own twin)
going to the one nearest the asking bot. 4v4 seed 8: 626 -> 169 stall seconds,
idle 1560 -> 45, undecided -> decided.

**Rule:** a destination handed to a bot must be a stance it can walk to, not a
box's centre. Bots do not jump, so anything only a jump reaches (furniture
tops) is invisible to them - including cash on a counter, which no one can
pick up from the floor anyway (pickup range 70; a top is 100 above a standing
body's centre).

## 6c-iv. The "stairwell congestion" was one bot failing to step off a ledge (P3-3c)

The 4v4 stalls at the two stairwells were filed as bodies jamming each other,
with the give-way rule as the suspect. Asking each stalled body what it was up
against (`bot_match` now prints it) said otherwise: in the worst match (seed 5,
283 s) **247 stall seconds were a bot on its own**, 198 of them on PATROL.

The route graph has DROP edges: off a landing into the stairwell, onto the
flight that runs back underneath. Two things in the follower were wrong for
them, and the second only showed once the first was fixed:

1. **Arrival was judged flat.** At the lip, the landing spot (one cell out, a
   long way down) and the waypoint after it (on the floor under the landing)
   are both within the arrival radius, so both were ticked off before the body
   had stepped off. It then turned for a waypoint on the floor below, could
   not walk to it, re-planned from where it stood, got the same route, and
   paced the landing for 70 s at a time. Now a waypoint more than two steps
   BELOW the body is not reached (`_has_reached`). A waypoint above still
   counts at any height: room centres are in mid-air.
2. **Re-aiming at the landing spot every tick turns the body round.** With (1)
   alone the stalls got WORSE (283 → 465 s): the body stepped past the spot,
   fell 2 units, turned back for it, stepped back UP onto the landing (inside
   the step-up allowance), every other tick. Now a body with a drop pending -
   at the lip, or already in the air - says nothing, which keeps its latched
   heading until it has fallen (`_drop_pending`).

Seed 5 after both: 283 → 67 s of stalls, 800 → 23 s idle, undecided → decided.
Sweep after both (seeds 1-8, as-is and swapped): 4v4 stalls 16-69 s, median 56
(was median 125, up to 374); 3v3 14-88 s, median 42. But 6 of those 32 matches
ended level inside regulation, against 1 before: bots that no longer get stuck
rescue more (91 % of seizures) and more rounds run to the clock. That is
PLAN.md P3-3d, a tuning question, not a routing one.

**What it cost to find, and the rule.** A first fix went in on a theory (the
hall's patrol point is a stair tread) that a five-minute run then showed
changed nothing; it was reverted. What found the cause was a per-tick trace of
ONE stuck bot (position, velocity, intent, leg): the orbit is obvious in ten
lines and invisible in any total. **A stall is a single body's story; read
one before counting many.** (The trace probe is in `git stash`, message
"P3-3c throwaway per-tick bot trace probe"; this session could not delete files.)

Every one of House A's 332 drop edges was walked by a real body from the
stance centre and all 332 land, so the edges themselves are sound.

## 6c-v. Bots stood watching each other: risk per threat was too high (P3-3d)

After P3-3c, 6 of 32 sweep matches ended level. One suspect was idling at
patrol posts. It was a standoff: a STEAL is worth 3000 and each enemy within
840 of the bundle cost `risk_weight` 1400, so two defenders near their own cash
made every steal score below a patrol post - for both teams at once, since
both were at home. One 4v4 match spent 3023 of about 5900 body-seconds
standing. `risk_weight` is 800 now: idle 10-24 s a match, drawn rounds 11 -> 6,
houses A 13 / B 14 (the 3v3 lean to House B went with it).

It did NOT settle the level matches (5 of 32): about 35 of 88 rounds still run
to the clock and one in five of those is level, with 91 % of seizures rescued.
Longer rounds helped on a half sample (PLAN P3-3e). Sweep any of it as an
argument: `side_sweep.mjs --bot.risk_weight=` / `--mode.round_seconds=`; the
summary prints idle seconds.

## 6c-vi. Rounds are 240 s at 3v3/4v4, and a slide gets the step-up (P3-3e)

Longer rounds did settle the level matches: 5 of 32 at 180 s, 1 at 210, 0 at
240 (1 after the fix below). `house_3v3.tres` / `house_4v4.tres` are at 240.

The one 756 s stall in those sweeps was a MOVEMENT fault, found again by
tracing one body: flush against a stair's side wall with an intent 0.000008
into it, the whole move was refused by the wall (flat and lifted), and the
axis-by-axis slide had no step-up, so the riser refused the rest. The slide
now tries the step for a horizontal axis that is refused flat.

**Open (PLAN P3-3f):** the sweep after that fix went team_a 23, team_b 8 by
seat NAME (17-15 and 13-18 in the two sweeps before it). Unconfirmed: one
sample. If it repeats on other seeds, the fix interacts with the id-ordered
movement loop, and §6c-ii's twin probe is the tool.

## 6d. Multiplayer is reachable from a menu

It was complete and unusable: hosting meant `CashGrab.exe -- --host
--advertise=<ip>` from a command prompt, joining meant typing a code onto a
command line. The game now opens on a menu - Play solo / Host / Join - and the
flags still work and skip it, which keeps every tool and capture unchanged
(`--menu` forces it, for photographing it).

  - The host's address is picked for them: Tailscale (100.64/10) first, then a
    home-network address, with a note saying who can reach it. The join code
    CONTAINS the address, so a wrong one makes a code nobody can use - the
    commonest way a first session fails.
  - The code is copied to the clipboard on hosting.
  - A guest that cannot reach the host is told so in 10 s and put back on the
    menu with the code still typed. It used to wait ~31 s and then say "the
    host left" about a host that was never there. The deadline is in MatchLink,
    NOT the transport: ENet's timeout also decides when an established player
    is dropped, and the reconnect grace depends on that staying generous.
  - F10 leaves a match and closes the session; hosting again afterwards works,
    so the port is released.
  - A failure mid-match is shown, with the way out. It used to be silent.

ONE REAL BUG FIXED: two copies of the game on one machine share
user://player.cfg, so the guest arrived with the HOST'S identity and the lobby
treated it as the host reconnecting - handing the guest the host's own body.
The host is the server and can never be reconnecting, so a guest presenting the
host's identity is now seated as somebody new.

Verified with two real processes over ENet, the exported .exe, and the lobby,
loopback, reconcile and prediction harnesses.

**Gated since P0-9: `autobuild/net_smoke.mjs`.** A headless host and a headless
guest of the REAL game scene (lobby, bots in empty seats, ENet on localhost);
the guest walks by injected keys, and each end hashes the world it treats as
true on every tick. Every tick both saw must agree. It found a real
bug the one-process tools could not: the snapshot did not carry stance,
crouch/jump intent or a bundle's `in_flight`, so a guest that adopted a
keyframe mid-throw diverged until the round reset (snapshot FORMAT 2 now).
`--ticks=20000 --speed=3` plays a whole match; `--digests --keep` writes full
per-tick digests to find WHAT differs.

STILL OPEN: internet play needs Tailscale on both machines until the Steam
backend exists. (One human per team ended with P0-5d: the host picks 1v1-4v4,
bots fill empty seats, and the seat message tells a guest the host's size; a
guest that built its world at another size rejoins at the host's, under the
same identity, so it gets the same seat back.)

## 7. Two things still owed to the user

**A real two-machine playtest.** Everything network has been proven headless and
in two windows on one desk. Nobody has played this over a wire with a friend.
`PLAYTEST.md` covers Tailscale and the build; ENet cannot traverse home routers,
which is what the Steam backend eventually fixes.

**A house that is fun for ten seconds.** That has not happened yet, and it is the
only measure that matters. Everything in §2 is scaffolding for it.
