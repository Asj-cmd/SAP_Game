class_name BotProfileDef
extends Resource
## Everything a bot's behaviour is made of. See ARCHITECTURE.md §4.
##
## A difficulty tier is a .tres, never a code path. BotDirector contains no
## tuned number at all: every value it weighs, waits for, or aims with is read
## from here, so "make the bots harder" is an inspector edit and "add a rookie
## tier" is a new file. The moment a constant appears in the director, the tier
## it belongs to stops being swappable and starts being a build.
##
## These fields used to live in TuningDef, which was the wrong home. TuningDef
## is what the WORLD is like - speeds, ranges, gravity - and every player shares
## it. A profile is what one OPPONENT is like, and two bots in the same match
## may reasonably differ. Keeping them apart is what lets a lobby mix tiers
## without touching the physics everyone plays by.

@export var id: StringName = &"standard"
@export var display_name: String = "Standard"

@export_group("Reaction")
## How often the bot re-scores every candidate action. This IS its reaction
## speed: nothing it has not yet noticed can affect what it does.
@export var decide_seconds: float = 0.4
## De-syncs teammates' decide ticks so a squad does not think in lockstep and
## turn in unison, which reads as scripted more than any single behaviour does.
@export var decide_jitter_seconds: float = 0.15
## Pause between choosing something and acting on it. Human hesitation: without
## it a bot's interactions land on the exact frame the conditions become true,
## which is the single most obviously inhuman thing a bot does.
@export var reaction_delay_seconds: float = 0.18

@export_group("What it wants")
## Score for each kind of task before distance, risk and coordination apply.
## Their RATIOS are the personality - a defender is one whose defend value
## outweighs its steal value, not one with a different code path.
@export var value_deposit: float = 100000.0
@export var value_rescue: float = 6000.0
@export var value_defend: float = 4000.0
@export var value_steal: float = 3000.0
@export var value_patrol: float = 150.0

@export_group("Judgement")
## Score lost per world-unit of navigation path. Higher means lazier: it takes
## the near thing over the valuable thing.
##
## Calibrated AFTER the world was rescaled to 1 unit = 1 cm, and it had to be:
## at the old value a journey across the map cost more than the raid at the end
## of it was worth, so a bot that had banked its cash scored standing still
## higher than robbing anybody and simply stopped. Distance should discriminate
## between errands, not veto the far ones.
@export var cost_per_unit: float = 0.15
## Score lost per enemy within vision of the target. Higher means more cautious.
##
## 800 since P3-3d (was 1400). At 1400 two defenders near a bundle already
## outweighed the steal (3000), so at 3v3 and 4v4 both teams stood at their
## patrol posts watching each other: up to half of all body time in a match,
## and rounds ran out level. Measured with `side_sweep.mjs --bot.risk_weight=`.
@export var risk_weight: float = 800.0
## How far away an enemy registers as a threat at all.
@export var vision_radius: float = 840.0
## Stickiness: the task already held wins ties and near-ties. Without it a bot
## standing between two equal options dithers between them forever.
@export var commit_bonus: float = 700.0
## A teammate is already on it - usually go elsewhere. This is the whole of the
## squad coordination; there is no assignment authority anywhere.
@export var coord_penalty: float = 2600.0
## Imperfection: +/- jitter per candidate per re-score. Zero makes a bot
## flawlessly consistent, which is both harder to beat and duller to play.
@export var choice_noise: float = 250.0

@export_group("Skill")
## Fraction of an interaction's true range the bot will act at. Below 1.0 it
## closes further than it strictly must, which loses it the marginal grabs a
## confident player takes.
@export var action_range_scale: float = 0.85
## How close a waypoint counts as reached. Larger cuts corners more loosely.
##
## Must stay WELL UNDER a cell (40), because a waypoint that counts as reached
## from a cell away can be counted as reached from the wrong side of a doorway.
## At 55 a bot standing beside a door ticked off the waypoint inside it, aimed
## at the next one - which was through the wall - and walked into that wall for
## the rest of the match. Harmless on a flat plane where the following waypoint
## was usually in open view; fatal in a house, where it is usually not.
@export var arrive_radius: float = 30.0
## Jitter applied to the travel direction, in radians. Steering imprecision -
## it does not walk perfect lines.
@export var steer_wobble: float = 0.05
## How far a bot walks before it recomputes its sense of what is near.
##
## Scoring errands needs distances from where the bot is standing, and getting
## them means flooding the whole stance graph - 14,000 of them in the house, and
## once per decision per bot. That flood was most of a stutter: the median tick
## was 1.6 ms and the 99th over 100.
##
## Reusing it while the bot is still roughly where it was costs almost nothing
## in quality, because moving a few cells adds roughly the same error to EVERY
## candidate and the choice between them is what the numbers are for. Larger is
## cheaper and staler.
@export var distance_refresh: float = 400.0
## How many stances of that refresh flood are walked per tick. Zero walks the
## whole graph on the tick the refresh is due.
##
## A whole flood is 12-20 ms, and with six or eight bots two of them landing on
## one tick is a tick that misses its 33 ms budget. Spread out, the bot decides
## on its previous distances for the few ticks the new ones take to arrive -
## the same kind of staleness distance_refresh already accepts, a few ticks
## more of it. Decisions and routes are never deferred, only this table: a bot
## told to wait for its ROUTE keeps walking a stale one and sticks (see
## PROJECT_MEMORY §6b-ii). Smaller is smoother per tick and staler.
@export var flood_stances_per_tick: int = 2000
## How many waypoints ahead to look for a clear line when steering.
##
## The route is a sequence of standing places and the nearest one is often just
## inside a doorway, so walking straight at it means walking straight at the
## frame. Looking further ahead pulls the line taut through the gap. Larger is
## smoother and costs a clearance test per waypoint per tick; smaller hugs the
## route more literally.
@export var path_lookahead: int = 8

## How long a bot tolerates making no progress before backing off, in seconds.
##
## Two bodies meeting in a doorway cannot both go through, and neither can slide
## sideways because the frame is right there. Somebody has to give way, and
## nothing in a shortest-path route ever will - the route is right and the
## bodies are simply in each other's way.
@export var unstick_seconds: float = 0.7

## How often the route is recomputed while a task is held, in seconds. The world
## moves; a path to where the cash used to be is worse than no path.
@export var repath_seconds: float = 0.9

@export_group("Catching thieves")
## PT4-8, the user's playtests: a human easily caught bots running off with
## cash, bot defenders could not catch the human, and a bot carrying cash home
## walked past an intruder on its own side. Tuned against the staged chases in
## `bot_match --chase`, not against people (REVIEW).
##
## Added to a DEFEND whose target is carrying this bot's family's cash. At 7000
## a thief (4000 + 7000) outranks a rescue (6000): the cash is leaving now, the
## prisoner will still be in the pen in a few seconds.
@export var thief_bonus: float = 7000.0
## An intruder this close (flat) is worth dealing with even while carrying: a
## carrier offers DEFEND for nobody further away, and one this close gets
## value_deposit on top so it beats banking. A carrier may seize (the rules
## allow it), so it never has to drop the cash first.
@export var alert_radius: float = 450.0
## Added to a DEFEND whose target is within alert_radius: the near intruder
## first, carrying or not.
@export var alert_bonus: float = 2500.0
## Pursuit aims where the target will be, up to this far ahead in time (its
## velocity times the time this bot needs to cover the gap), so a chase cuts the
## thief off instead of trailing behind it.
@export var lead_max_seconds: float = 0.8
## Inside this flat distance, with a clear line at chest height, a chaser stops
## following its route and runs straight at the lead point.
@export var close_in_radius: float = 350.0
## The route to a moving target is rebuilt this often while chasing, instead of
## repath_seconds. A human re-aims many times a second; 0.9 s left bots running
## at where the thief used to be.
@export var chase_repath_seconds: float = 0.3
## A chase whose target's lead point moved at most this far since the route was
## built keeps the route and only moves its last point, if the last leg is still
## a straight walk (BotDirector._retarget). A route search costs most of a tick;
## this is what keeps the 0.3 s re-aim inside the 3v3 tick budget.
@export var chase_retarget_radius: float = 400.0
## Under the LOW_CATCH crouch rule only (PT10-1, REVIEW): a defender whose
## target is crouched within this flat distance crouches too, since only a
## crouched captor may seize a crouched body. Never while carrying; under SNEAK
## bots never crouch (it would only slow them).
@export var low_catch_crouch_distance: float = 300.0

@export_group("Difficulty")
## PT14-8 (REVIEW). Difficulty changes how a bot THINKS, never its speed, reach,
## carry or rules. Every default below is "off", so a profile made with
## BotProfileDef.new() plays exactly as before these fields existed; the shipped
## easy / medium / hard files (tools/write_bot_profiles.gd) set them.
##
## A family plan (TeamPlan): roles per bot, switched when behind or late.
@export var team_plans: bool = false
## How often a family looks at the score and the clock to rethink its plan.
@export var plan_review_seconds: float = 5.0
## Chance per decision of taking the second-best task instead of the best.
@export var mistake_rate: float = 0.0
## An opponent further than this (flat) is not noticed at all, intruder or not.
## 0 = every opponent standing on the map, as before.
@export var perception_radius: float = 0.0
## Route variety: a raid may go by way of another of the target family's rooms
## when that is at most this share longer than the shortest walk (estimated),
## picked by weighted random. 0 = always the shortest.
@export var route_variety: float = 0.0
## Vault cover: one bot of the family (its first defender, else its last bot)
## gets this much for patrolling its own cash room while cash is banked there.
## 0 = nobody stays.
@export var vault_guard_bonus: float = 0.0
## Remembers the rooms of its own house through which human raiders last came
## in (3 at most) and adds this to patrolling them, for every bot that is not a
## raider. 0 = no memory.
@export var route_memory_bonus: float = 0.0

func decide_ticks() -> int:
	return maxi(1, SimWorld.seconds_to_ticks(decide_seconds))

func reaction_ticks() -> int:
	return maxi(0, SimWorld.seconds_to_ticks(reaction_delay_seconds))

func unstick_ticks() -> int:
	return maxi(1, SimWorld.seconds_to_ticks(unstick_seconds))

func repath_ticks() -> int:
	return maxi(1, SimWorld.seconds_to_ticks(repath_seconds))

func chase_repath_ticks() -> int:
	return maxi(1, SimWorld.seconds_to_ticks(chase_repath_seconds))

func plan_review_ticks() -> int:
	return maxi(1, SimWorld.seconds_to_ticks(plan_review_seconds))
