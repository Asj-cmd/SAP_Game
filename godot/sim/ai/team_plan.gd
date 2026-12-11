class_name TeamPlan
extends RefCounted
## A bot family's plan for the match (PT14-8). See BotCrew.drain.
##
## The directors still decide everything themselves, one task at a time, with
## the same scorer. A plan only gives each bot of the family a ROLE, and a role
## is a set of multipliers on the task values the bot already weighs (and, for
## the posted roles, a place worth standing). Nothing here emits a command or
## reads input; a family with no plan (BotProfileDef.team_plans off, Easy) plays
## exactly as before, every bot FLEX.
##
## Randomness only from this plan's own stream, hashed from the match seed and
## the family's id (PT14-1): never world.rng, so a crew with plans perturbs no
## other draw, and the same seed gives the same plans on every machine.
##
## The tables are constants here (the brief allows it); the per-difficulty knobs
## that switch the layer on and say how often it is reviewed are BotProfileDef
## fields.

enum Plan {
	RUSH, ## Everyone raids.
	SPLIT, ## Half raid, half defend.
	TURTLE, ## Defend; one body goes for cash.
	DECOY, ## One raids recklessly, drawing the defence; the others raid carefully.
	GATE_AMBUSH, ## Two wait just inside the main gate; the rest raid.
}

enum Role {
	FLEX, ## Today's bot: every value as the profile has it.
	RAIDER, ## Wants cash, cares a little less about danger.
	DEFENDER, ## Stays home: its own cash room is worth standing in.
	DECOY, ## Raids and ignores danger entirely.
	AMBUSHER, ## Defends from a post just inside the main gate.
}

const PLAN_NAMES: Array[String] = ["rush", "split", "turtle", "decoy", "gate_ambush"]
const ROLE_NAMES: Array[String] = ["flex", "raider", "defender", "decoy", "ambusher"]

## Plans a family switches to when it needs cash, and when it has some to keep.
const AGGRESSIVE: Array[int] = [Plan.RUSH, Plan.SPLIT, Plan.DECOY]
const DEFENSIVE: Array[int] = [Plan.TURTLE, Plan.GATE_AMBUSH]

## Switch rule (REVIEW): behind by this many bundles ...
const BEHIND_BY: int = 2
## ... or with less than this share of the round left. Each reason switches at
## most once a raid.
const LATE_SHARE: float = 0.4

## What a DEFENDER's own cash room, or an AMBUSHER's post, adds to patrolling
## it. 150 + 2500 beats a defender's halved steal (1500) and loses to any
## intruder it is offered (4000 x 1.3, more near or carrying).
const POST_BONUS: float = 2500.0
## How far back from the middle of the two families' cash rooms (on the
## shipped lot: the main gate) the ambush post stands, toward its own house.
const AMBUSH_BACK: float = 250.0

enum Reason { NONE, BEHIND, LATE }

var team: StringName = &""
var plan: int = Plan.RUSH
## How many times this family has switched, for logs and tests.
var switches: int = 0
var _rng: SimRandom = null
var _round: int = -1
var _switched_behind: bool = false
var _switched_late: bool = false

## The family's plan for a match on `match_seed`, picked from its own stream.
static func for_team(match_seed: int, team_id: StringName) -> TeamPlan:
	var made: TeamPlan = TeamPlan.new()
	made.team = team_id
	made._rng = SimRandom.new(SimWorld.hash_string("plan|%d|%s" % [match_seed, team_id]))
	made.plan = made._rng.next_int(PLAN_NAMES.size())
	return made

## The role of the family's `index`-th bot (actor order) under `which` plan.
## Four entries per plan: the largest family.
static func roles_of(which: int) -> Array[int]:
	match which:
		Plan.RUSH:
			return [Role.RAIDER, Role.RAIDER, Role.RAIDER, Role.FLEX]
		Plan.SPLIT:
			return [Role.RAIDER, Role.DEFENDER, Role.RAIDER, Role.DEFENDER]
		Plan.TURTLE:
			return [Role.FLEX, Role.DEFENDER, Role.DEFENDER, Role.DEFENDER]
		Plan.DECOY:
			return [Role.DECOY, Role.RAIDER, Role.DEFENDER, Role.RAIDER]
		Plan.GATE_AMBUSH:
			return [Role.RAIDER, Role.AMBUSHER, Role.RAIDER, Role.AMBUSHER]
	return [Role.FLEX, Role.FLEX, Role.FLEX, Role.FLEX]

static func role_for(which: int, index: int) -> int:
	var roles: Array[int] = roles_of(which)
	return roles[index % roles.size()]

## A role's multipliers: x on value_steal, y on value_defend, z on
## value_rescue, w on risk (threats x risk_weight). FLEX is all ones.
static func weights(role: int) -> Vector4:
	match role:
		Role.RAIDER:
			return Vector4(1.35, 0.75, 1.0, 0.8)
		Role.DEFENDER:
			return Vector4(0.5, 1.3, 1.1, 1.0)
		Role.DECOY:
			return Vector4(1.4, 0.6, 0.8, 0.0)
		Role.AMBUSHER:
			return Vector4(0.5, 1.3, 1.0, 1.0)
	return Vector4(1.0, 1.0, 1.0, 1.0)

## Why a family with `mine` bundles, against the best other family's `theirs`,
## with `ticks_left` of a `round_ticks` raid, would rethink: BEHIND first.
static func reason_for(mine: int, theirs: int, ticks_left: int, round_ticks: int) -> Reason:
	if theirs - mine >= BEHIND_BY:
		return Reason.BEHIND
	if round_ticks > 0 and float(ticks_left) < float(round_ticks) * LATE_SHARE:
		return Reason.LATE
	return Reason.NONE

## The plan to switch to: a defensive one when ahead, else an aggressive one,
## never the current plan, drawn from `rng`.
static func next_plan(current: int, ahead: bool, rng: SimRandom) -> int:
	var pool: Array[int] = []
	for which: int in (DEFENSIVE if ahead else AGGRESSIVE):
		if which != current:
			pool.append(which)
	return pool[rng.next_int(pool.size())]

## Looks at the score and the clock (BotCrew.drain, every few seconds of play)
## and switches when a reason first holds this raid. True when it switched.
func review(world: SimWorld) -> bool:
	if world.round_number != _round:
		_round = world.round_number
		_switched_behind = false
		_switched_late = false
	var mine: int = world.score_for(team)
	var theirs: int = 0
	for other: StringName in world.sorted_team_ids():
		if other != team:
			theirs = maxi(theirs, world.score_for(other))
	var round_ticks: int = SimWorld.seconds_to_ticks(world.mode.round_seconds) if world.mode != null else 0
	var why: Reason = reason_for(mine, theirs, world.phase_ticks_remaining, round_ticks)
	if why == Reason.BEHIND and not _switched_behind:
		_switched_behind = true
	elif why == Reason.LATE and not _switched_late:
		_switched_late = true
	else:
		return false
	plan = next_plan(plan, mine > theirs, _rng)
	switches += 1
	return true
