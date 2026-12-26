class_name BotDirector
extends RefCounted
## Drives one actor by emitting the commands a player's input would. See
## ARCHITECTURE.md §2 and §3.
##
## NOT A SYSTEM, and that is the load-bearing decision in this file. A system
## would run inside step() with the rules and could reach into world state
## directly; this sits exactly where LocalPlayerInput sits, reads the world, and
## returns commands. Every consequence follows from that:
##
##   - A bot cannot cheat, because there is no path into the world that skips
##     the rules. Every command it emits is validated exactly as a player's is,
##     and a bad guess is refused rather than trusted (§3).
##   - No rule branches on is_bot, because no rule can tell. The flag exists for
##     presentation and for the lobby; the simulation never reads it.
##   - Removing bots removes nothing else. A match with none behaves precisely
##     as it would if this file did not exist - no system consults it, and
##     nothing in the tick changes shape when the crew is empty.
##
## It lives in sim/ despite not being a system because it must be deterministic
## and headless: bots have to behave identically on every machine and inside the
## test harness, which rules out the presentation layer LocalPlayerInput is in.

var actor_id: int = SimEntity.NO_ENTITY
var profile: BotProfileDef = null
var nav: NavGraph = null

## Private randomness, seeded from the match seed and the actor id and drawn
## from nowhere else.
##
## Explicitly NOT world.rng.fork(), which would advance the world's stream. The
## requirement is that a match with zero bots runs identically to one where bots
## were never implemented, and a director that consumed a single draw at
## construction would shift every subsequent roll in the match. Deriving the
## seed by hashing instead touches nothing, so adding, removing or taking over a
## bot cannot perturb anything else in the world.
var _rng: SimRandom = null

## The key in the crew's claim table that says a route search has already run
## this tick (see _plan). Task keys are "kind:target:zone", so it cannot clash.
const ROUTE_SLOT: String = "#route"
## The same for the countdown's distance-table walk (see _warm_distances).
const FLOOD_SLOT: String = "#flood"

## Debug timing (PT13-3, `--frame-log`): while `timing` is on, each drain adds
## the wall-clock cost of its parts (ms) to `costs`, which the caller reads and
## clears. Nothing a bot decides ever reads either; off, it costs one branch.
static var timing: bool = false
static var costs: Dictionary[String, float] = {}

static func _cost(tag: String, since_usec: int) -> int:
	var now_usec: int = Time.get_ticks_usec()
	costs[tag] = costs.get(tag, 0.0) + float(now_usec - since_usec) / 1000.0
	return now_usec

var _task: BotTask = null
var _route: PackedVector3Array = PackedVector3Array()
var _leg: int = 0
var _next_decide_tick: int = 0
var _next_repath_tick: int = 0
## What the current route was built to reach. A route is only worth rebuilding
## when the thing it leads to has moved - see _plan.
var _planned_for: Vector3 = Vector3.ZERO
var _planned_kind: int = -1
var _planned_target: int = SimEntity.NO_ENTITY
## Walking distances from roughly where the bot is standing, kept between
## decisions. See BotProfileDef.distance_refresh.
var _hops: PackedInt32Array = PackedInt32Array()
var _hops_measured_at: Vector3 = Vector3.ZERO
var _has_hops: bool = false
## A refresh of _hops under way, spread over ticks; null when there is none.
## See BotProfileDef.flood_stances_per_tick.
var _pending_hops: HopFlood = null
## Where the bot was when its route was last examined, to tell a route being
## walked from a route being failed at.
var _checked_at: Vector3 = Vector3.ZERO
## Chosen, but not yet acted on. Human hesitation, in ticks.
var _act_after_tick: int = 0
var _last_intent: Vector3 = Vector3.ZERO
var _has_sent_intent: bool = false
## The world's intent epoch as of the last command sent. A mismatch means what
## was last said no longer stands.
var _intent_epoch: int = -1
## Steering error for the current decision. Re-rolled per decision rather than
## per tick: fresh noise every tick would cancel itself out into a straight line
## and emit a new command each time on the way.
var _wobble: float = 0.0
## Where the body was when progress was last checked, and how long it has been
## going nowhere. See the give-way rule in _steer.
var _progress_mark: Vector3 = Vector3.ZERO
var _stuck_ticks: int = 0
## PT27-2: ticks in a row without progress, crowded or not (see _crowded).
var _pressed_ticks: int = 0
## Ticks left of backing away to let somebody else through.
var _yield_ticks: int = 0
## PT21-4: ticks a grounded body has hovered over a waypoint far below it
## without dropping (see _steer).
var _hover_ticks: int = 0
## PT26-3: where a body last lost sight of its whole route, and for how many ticks
## there (see _is_astray).
var _astray_at: Vector3 = Vector3.INF
var _astray_ticks: int = 0
var _astray_last: int = 0
## PT15-8: the match seed (for the emote hash) and the capture an emote was
## last considered for, so each bust is decided once.
var _match_seed: int = 0
var _emote_capture: int = -1

## Set by the crew before every drain (PT14-8, BotCrew._organise): this bot's
## role in its family's plan (TeamPlan.Role), whether it is the one staying by
## the banked cash, the rooms its family remembers raiders coming in by, and an
## ambusher's post. A director nobody organises plays FLEX, as before.
var role: int = TeamPlan.Role.FLEX
var guard: bool = false
var remembered: Array[StringName] = []
var post: Vector3 = Vector3.ZERO
## The route in hand goes by way of another room first (route_variety); when it
## runs out, the real route is asked for at once.
var _via: bool = false

static func for_actor(
	actor: int,
	bot_profile: BotProfileDef,
	graph: NavGraph,
	match_seed: int
) -> BotDirector:
	var director: BotDirector = BotDirector.new()
	director.actor_id = actor
	director.profile = bot_profile
	director.nav = graph
	director._rng = SimRandom.new(SimWorld.hash_string("bot|%d|%d" % [match_seed, actor]))
	director._match_seed = match_seed
	director._task = BotTask.none()
	return director

func current_task() -> BotTask:
	return _task

## The route being followed, for a debug overlay to draw.
##
## Behaviour that cannot be seen gets diagnosed by staring at capsules and
## guessing, which is how "the bot is stuck" becomes an argument about
## pathfinding when it is really about following.
func route() -> PackedVector3Array:
	return _route

## Index of the waypoint currently being steered towards.
func leg() -> int:
	return _leg

## One tick's worth of commands, exactly as LocalPlayerInput.drain produces.
##
## `claims` is the squad's shared table of what has been spoken for this tick.
## It is the entire coordination mechanism: no bot is assigned anything, each
## simply prefers not to duplicate what a team-mate already picked.
func drain(world: SimWorld, tick: int, claims: Dictionary[String, int]) -> Array[SimCommand]:
	var commands: Array[SimCommand] = []
	if profile == null or nav == null:
		return commands
	var me: SimEntity = world.get_entity(actor_id)
	if me == null or not me.is_actor():
		return commands

	# Nothing to say while play is stopped; the commands would be discarded.
	# The countdown is used to walk the distance table, though (PT6-3).
	if not world.is_live():
		if world.match_phase == SimWorld.MatchPhase.COUNTDOWN and not me.is_captured:
			_warm_distances(me, claims)
		return commands

	# Intent is latched - an unchanged heading is not re-sent, because emitting
	# the same vector thirty times a second is noise. The world says when that
	# latch has gone stale rather than each sender guessing (§ invalidate_intent).
	if _intent_epoch != world.intent_epoch:
		_intent_epoch = world.intent_epoch
		_has_sent_intent = false

	# Held actors decide nothing. Intent is cleared rather than left standing,
	# so a released actor does not resume walking into whatever it was pushing
	# against when it was seized.
	if me.is_captured:
		_task = BotTask.none()
		_route = PackedVector3Array()
		commands.append_array(_crouch_if_wanted(world, me, tick))
		commands.append_array(_stop_if_moving(tick))
		if me.captured_on_tick != _emote_capture:
			_emote_capture = me.captured_on_tick
			var which: int = jail_emote(_match_seed, actor_id, me.captured_on_tick)
			if which != SimEntity.NO_EMOTE:
				commands.append(EmoteCommand.make(actor_id, which, tick))
		return commands

	var stamp: int = Time.get_ticks_usec() if timing else 0
	_refresh_distances(me)
	if timing:
		stamp = _cost("flood", stamp)
	if tick >= _next_decide_tick:
		_decide(world, me, tick, claims)
		if timing:
			stamp = _cost("decide", stamp)
	elif tick >= _next_repath_tick and not _task.is_none():
		# The world moves under a held task: cash gets picked up, prisoners get
		# moved to a pen. A route to where the target used to be is worse than
		# no route, because the bot walks it confidently.
		_plan(world, me, tick, false, claims, true)
		if timing:
			stamp = _cost("repath", stamp)

	commands.append_array(_crouch_if_wanted(world, me, tick))
	commands.append_array(_steer(world, me, tick, claims))
	commands.append_array(_act(world, me, tick))
	if timing:
		_cost("steer", stamp)
	return commands

## PT15-8, REVIEW: now and then a bot that has just been busted does one emote
## in the pen (a shrug, a slow clap...). About 1 in 3 busts, decided by a hash of
## (match seed, actor, capture tick), never by `_rng` or `world.rng`, so no other
## draw moves; a jailed body is already standing still and the emote moves
## nothing, so the bot match plays out exactly as without it. NO_EMOTE for no.
static func jail_emote(match_seed: int, actor: int, captured_on_tick: int) -> int:
	if captured_on_tick < 0:
		return SimEntity.NO_EMOTE
	var roll: int = SimWorld.hash_string("emote|%d|%d|%d" % [match_seed, actor, captured_on_tick])
	if posmod(roll, 3) != 0:
		return SimEntity.NO_EMOTE
	return 1 + posmod(roll / 3, EmoteCommand.COUNT)

## Crouch (PT10-1): said only when the body's crouch differs from what the rule
## wants, so nothing is sent in a SNEAK match unless a body was left crouched (a
## player's old body, now a bot), which this stands back up.
func _crouch_if_wanted(world: SimWorld, me: SimEntity, tick: int) -> Array[SimCommand]:
	var low: bool = wants_crouch(world, me, _task, profile.low_catch_crouch_distance)
	if low == me.crouch_intent:
		return []
	return [StanceCommand.new(actor_id, low, tick)] as Array[SimCommand]

## Whether a bot body should be crouched (PT10-1, REVIEW). Only under LOW_CATCH,
## only on a DEFEND task whose target is crouched within `distance` (flat), and
## never while carrying: only a crouched captor may seize a crouched body there.
## Under SNEAK a crouch only slows a bot, so it never crouches.
static func wants_crouch(world: SimWorld, me: SimEntity, task: BotTask, distance: float) -> bool:
	if GameModeDef.rule_of(world.mode) != GameModeDef.CrouchRule.LOW_CATCH:
		return false
	if me.is_carrying() or task == null or task.kind != BotTask.Kind.DEFEND:
		return false
	var target: SimEntity = world.get_entity(task.target_id)
	if target == null or target.stance != SimEntity.Stance.CROUCHED:
		return false
	var flat: Vector2 = Vector2(target.position.x - me.position.x, target.position.z - me.position.z)
	return flat.length_squared() <= distance * distance

# ---- deciding ----

## Keeps the walking-distance table roughly centred on the bot.
##
## Checked every tick rather than only when deciding, so a refresh that takes a
## few ticks to walk starts as soon as it is due instead of a decision later.
## The very first table is walked whole: a bot with no distances cannot decide.
func _refresh_distances(me: SimEntity) -> void:
	if _pending_hops == null:
		var refresh: float = profile.distance_refresh
		if _has_hops and me.position.distance_squared_to(_hops_measured_at) <= refresh * refresh:
			return
		_pending_hops = nav.start_hops(nav.node_at(me.position), me.position)
		if _pending_hops == null:
			return
	var budget: int = profile.flood_stances_per_tick if _has_hops else 0
	if not _pending_hops.advance(budget):
		return
	_hops = _pending_hops.hops()
	_hops_measured_at = _pending_hops.origin_point
	_has_hops = true
	_pending_hops = null

## The countdown's share of the distance table (PT6-3): while everyone stands
## at their spawn, the table for that spot is walked flood_stances_per_tick at a
## time, by one bot per tick (FLOOD_SLOT, in crew order), so it is ready when
## play starts. Before this every bot walked its first table whole on the first
## live tick: 5-7 floods of 12-20 ms in one tick, the 80-130 ms hitch the frame
## log measured just after the lineup. The table is the same one the first live
## tick would have walked (same spot, same graph); only when it is walked moves.
func _warm_distances(me: SimEntity, claims: Dictionary[String, int]) -> void:
	if claims.has(FLOOD_SLOT):
		return
	if _pending_hops == null:
		var refresh: float = profile.distance_refresh
		if _has_hops and me.position.distance_squared_to(_hops_measured_at) <= refresh * refresh:
			return
		_pending_hops = nav.start_hops(nav.node_at(me.position), me.position)
		if _pending_hops == null:
			return
	claims[FLOOD_SLOT] = actor_id
	if not _pending_hops.advance(maxi(1, profile.flood_stances_per_tick)):
		return
	_hops = _pending_hops.hops()
	_hops_measured_at = _pending_hops.origin_point
	_has_hops = true
	_pending_hops = null

func _decide(world: SimWorld, me: SimEntity, tick: int, claims: Dictionary[String, int]) -> void:
	_next_decide_tick = tick + profile.decide_ticks() + _jitter_ticks()
	var hops: PackedInt32Array = _hops

	var best: BotTask = BotTask.none()
	var best_score: float = -INF
	var second: BotTask = null
	var second_score: float = -INF
	var weights: Vector4 = TeamPlan.weights(role)
	for task: BotTask in _candidates(world, me):
		var node: int = nav.stance_near(task.destination)
		var distance: float = nav.distance_by_hops(hops, node)
		var claimed: bool = claims.has(task.key()) and claims[task.key()] != actor_id
		var score: float = UtilityScorer.score(
			profile,
			task.kind,
			distance,
			_threats(world, me, task),
			task.matches(_task),
			claimed,
			_rng.next_signed(profile.choice_noise),
			_bonus(world, me, task),
			role_scale(weights, task.kind),
			weights.w
		)
		if score > best_score:
			second = best
			second_score = best_score
			best_score = score
			best = task
		elif score > second_score:
			second = task
			second_score = score

	# A mistake (PT14-8, Easy): now and then a NEW choice is the second best
	# instead. Never while carrying (banking is the errand), never to keep a
	# task, so it does not dither; drawn only by a profile that makes them.
	if profile.mistake_rate > 0.0 and not me.is_carrying() and not best.matches(_task) \
			and second != null and second_score > -INF:
		if _rng.next_float() < profile.mistake_rate:
			best = second

	var changed: bool = not best.matches(_task)
	_task = best
	if changed:
		# Only a NEW decision costs reaction time. Re-confirming what it was
		# already doing must not make a bot hesitate every time it thinks.
		_act_after_tick = tick + profile.reaction_ticks()
	if not _task.is_none():
		claims[_task.key()] = actor_id
	_plan(world, me, tick, false, claims, true)

## A role's multiplier (TeamPlan.weights) on a task kind's value: steal,
## defend, rescue; 1 for the rest (banking and patrols are nobody's speciality).
static func role_scale(weights: Vector4, kind: BotTask.Kind) -> float:
	match kind:
		BotTask.Kind.STEAL:
			return weights.x
		BotTask.Kind.DEFEND:
			return weights.y
		BotTask.Kind.RESCUE:
			return weights.z
	return 1.0

## Does this bot perceive an opponent at `point` at all (PT14-8)? Everyone on
## the map, unless the profile has a perception_radius (Easy): then only within
## it, flat.
func perceives(me: SimEntity, point: Vector3) -> bool:
	var reach: float = profile.perception_radius
	if reach <= 0.0:
		return true
	return Vector2(point.x - me.position.x, point.z - me.position.z).length_squared() <= reach * reach

## Everything worth considering, before any of it is judged.
##
## Enumeration is role-based throughout: no room is named, no team is named, and
## the same code produces sensible errands on a level with three houses or a
## central shared vault (§4, principle 4).
func _candidates(world: SimWorld, me: SimEntity) -> Array[BotTask]:
	var tasks: Array[BotTask] = []

	if me.is_carrying():
		# Holding something: banking it is the errand. The one exception is an
		# intruder close by (below, and _bonus).
		for zone_id: StringName in world.zone_ids_in_resolution_order():
			var zone: ZoneDef = world.zones[zone_id]
			if zone.role == ZoneDef.Role.CASH_ROOM and zone.is_owned_by(me.team):
				# A point that can be walked to (NavGraph.zone_point), which is the
				# room's centre unless the stance nearest that is a furniture top. On
				# the suburban map it is (a desk, a bed): no route led to either cash
				# room, so a carrier never took its cash home (PT26-3).
				tasks.append(BotTask.make(
					BotTask.Kind.DEPOSIT, me.carrying_id, nav.zone_point(world, zone, me.position), zone.id
				))
	else:
		for entity_id: int in world.sorted_entity_ids():
			var loot: SimEntity = world.entities[entity_id]
			if not loot.is_carriable() or loot.is_held():
				continue
			# Already banked with us. Carrying our own cash around our own vault
			# is motion without profit, and it looks exactly as silly as it is.
			if loot.scored_for_team == me.team:
				continue
			tasks.append(BotTask.make(
				BotTask.Kind.STEAL, entity_id, loot.position, loot.zone_id
			))

	for entity_id: int in world.sorted_entity_ids():
		var other: SimEntity = world.entities[entity_id]
		if not other.is_actor() or entity_id == actor_id:
			continue

		if other.team == me.team and other.is_captured:
			tasks.append(BotTask.make(
				BotTask.Kind.RESCUE, entity_id, other.position, other.zone_id
			))
			continue

		if other.team != me.team and not other.is_captured:
			# Sneaking (PT6-5): a crouched opponent goes unnoticed beyond the
			# notice distance, thief or not.
			if not notices(world, me, other) or not perceives(me, other.position):
				continue
			# An intruder is only seizable on ground we own that is not a pen -
			# the same condition CaptureSystem enforces. Proposing it anywhere
			# else would have the bot charge across the map to bounce off a rule.
			var standing: ZoneDef = world.zone_at(other.position)
			# Carrying, only the intruder close by (PT4-8): one across the house
			# is not worth turning round for with cash in hand.
			if me.is_carrying() and _flat_distance(me.position, other.position) > profile.alert_radius:
				continue
			if standing != null and standing.is_owned_by(me.team) and standing.role != ZoneDef.Role.JAIL:
				tasks.append(BotTask.make(
					BotTask.Kind.DEFEND, entity_id, _defend_spot(world, me, other.position), standing.id
				))

	# A point IN the zone that can be walked to, not its box's centre: a yard's
	# centre is inside the house it wraps (NavGraph.zone_point).
	# An ambusher's own post stands in for the patrol of the room it is in.
	var post_zone: StringName = &""
	if role == TeamPlan.Role.AMBUSHER:
		var at_post: ZoneDef = world.zone_at(post)
		if at_post != null:
			post_zone = at_post.id
	for zone_id: StringName in world.zone_ids_in_resolution_order():
		var spot: Vector3 = post if zone_id == post_zone \
			else nav.zone_point(world, world.zones[zone_id], me.position)
		tasks.append(BotTask.make(BotTask.Kind.PATROL, SimEntity.NO_ENTITY, spot, zone_id))
	return tasks

## Does a bot at `me` notice opponent `other` at all (PT6-5)? Always, except
## under the SNEAK crouch rule, where a CROUCHED body is noticed only within
## TuningDef.sneak_notice_distance across the floor. Under LOW_CATCH a crouched
## body is seen as usual (the rule there is about who may seize it). Static and
## public for the table test.
static func notices(world: SimWorld, me: SimEntity, other: SimEntity) -> bool:
	if other.stance != SimEntity.Stance.CROUCHED:
		return true
	if GameModeDef.rule_of(world.mode) != GameModeDef.CrouchRule.SNEAK or world.tuning == null:
		return true
	var reach: float = world.tuning.sneak_notice_distance
	return Vector2(other.position.x - me.position.x, other.position.z - me.position.z) \
		.length_squared() <= reach * reach

## What this task's particular target adds to its kind's value (PT4-8).
##
## Only DEFEND has any: a thief carrying our family's cash gets thief_bonus, and
## an intruder within alert_radius gets alert_bonus. A carrier only ever sees
## DEFENDs inside alert_radius (_candidates), and those get value_deposit on
## top, so dealing with the intruder beats banking; DEPOSIT comes straight back
## on the next decision. Whose cash it is: a carriable's `team` is the team it
## belongs to (SimEntity), which is exactly what a player sees on the bundle.
func _bonus(world: SimWorld, me: SimEntity, task: BotTask) -> float:
	if task.kind == BotTask.Kind.PATROL:
		return _post_bonus(world, me, task)
	if task.kind != BotTask.Kind.DEFEND:
		return 0.0
	var target: SimEntity = world.get_entity(task.target_id)
	if target == null:
		return 0.0
	var bonus: float = 0.0
	if target.is_carrying():
		var loot: SimEntity = world.get_entity(target.carrying_id)
		if loot != null and loot.team == me.team:
			bonus += profile.thief_bonus
	if _flat_distance(me.position, target.position) <= profile.alert_radius:
		bonus += profile.alert_bonus
		if me.is_carrying():
			bonus += profile.value_deposit
	return bonus

## What standing in a room is worth to this bot (PT14-8): a defender's own cash
## room, an ambusher's post (TeamPlan.POST_BONUS); the vault guard's cash room
## (vault_guard_bonus); a room raiders came in by, for anyone not raiding
## (route_memory_bonus). Zero for a bot with no plan and a plain profile.
func _post_bonus(world: SimWorld, me: SimEntity, task: BotTask) -> float:
	var zone: ZoneDef = world.zones.get(task.zone_id, null)
	if zone == null or not zone.is_owned_by(me.team):
		return 0.0
	var bonus: float = 0.0
	var vault: bool = zone.role == ZoneDef.Role.CASH_ROOM
	if vault and role == TeamPlan.Role.DEFENDER:
		bonus += TeamPlan.POST_BONUS
	if role == TeamPlan.Role.AMBUSHER and task.destination == post:
		bonus += TeamPlan.POST_BONUS
	if vault and guard:
		bonus += profile.vault_guard_bonus
	if profile.route_memory_bonus > 0.0 and role != TeamPlan.Role.RAIDER \
			and role != TeamPlan.Role.DECOY and remembered.has(task.zone_id):
		bonus += profile.route_memory_bonus
	return bonus

## Enemies near enough to the destination to make going there expensive.
##
## The task's own target does not count against it. Otherwise every DEFEND is
## penalised for the presence of the very intruder it exists to deal with, and a
## cautious profile would never defend anything.
func _threats(world: SimWorld, me: SimEntity, task: BotTask) -> int:
	var seen: int = 0
	var reach: float = profile.vision_radius * profile.vision_radius
	for entity_id: int in world.sorted_entity_ids():
		if entity_id == task.target_id:
			continue
		var other: SimEntity = world.entities[entity_id]
		if not other.is_actor() or other.team == me.team or other.is_captured:
			continue
		if not perceives(me, other.position):
			continue
		if other.position.distance_squared_to(task.destination) <= reach:
			seen += 1
	return seen

## Builds a route for the current task, or keeps the one already in hand.
##
## `force` is for the one caller that must not be talked out of it: the recovery
## when a bot has drifted off its line and can see none of its own waypoints.
## Everything else asks, and usually gets told the route it has is still the
## route it wants.
##
## Re-routing on a timer was costing a 21 ms flood of a fourteen-thousand-stance
## graph, several times a second, for a route that had not changed. That is the
## stutter: the median tick was 1.6 ms and the 99th over 100. Searching faster
## turned out not to be the lever - A* settles a quarter of the nodes and still
## lost to the flood in GDScript, three different queues deep. Searching LESS
## OFTEN is.
##
## A `gated` plan shares the crew's one route search per tick (ROUTE_SLOT in
## `claims`). If somebody already searched this tick, it waits a tick and asks
## again (the timed re-plan in drain picks it up); a decision that waits walks
## its old route for that tick. Every caller in a match is gated; ungated is for
## a lone director driven by a test. PT4-8's 0.3 s
## chase re-plan made searches land on the same tick often enough to spike the
## 3v3 tick past its budget; staggering them is the P0-2 lever (search less AT
## ONCE), not a cheaper search. Every machine drains the crew in the same
## order, so who waits is the same everywhere.
func _plan(
	world: SimWorld,
	me: SimEntity,
	tick: int,
	force: bool = false,
	claims: Dictionary[String, int] = {},
	gated: bool = false
) -> void:
	# A chase re-aims more often (PT4-8): the target is a running body.
	var chasing: bool = _task.kind == BotTask.Kind.DEFEND
	_next_repath_tick = tick + (profile.chase_repath_ticks() if chasing else profile.repath_ticks())
	# Re-rolled on every route, not only when the errand changes.
	#
	# Wobble is a CONSTANT angular error, and held for a whole journey it stops
	# being imprecision and becomes a bias. Threading a doorway needs a heading
	# correction of a fraction of a unit per tick; a fifth of a radian is worth
	# rather more than that, so a bot whose wobble happened to point into the
	# jamb was pinned against it for as long as it kept the errand - which is a
	# lone bot stalling two hundred times at one door, and never at any other.
	#
	# Still re-rolled on the TIMER even when the route is kept, because that is
	# what the fix was for: a constant angular error held for a whole journey
	# stops being imprecision and becomes a bias into the door frame.
	_wobble = _rng.next_signed(profile.steer_wobble)
	if _task.is_none():
		_route = PackedVector3Array()
		_planned_kind = -1
		return

	var destination: Vector3 = _destination_of(world, me)
	# The world moves under a held task: cash gets picked up, prisoners get
	# moved to a pen. A route to where the target used to be is worse than no
	# route, because the bot walks it confidently. So the question is not "has
	# time passed" but "has the thing I am walking to moved" - and one arrival
	# radius is the distance at which the answer stops mattering.
	# Keep the route only while it is being WALKED.
	#
	# The periodic re-plan was not only a re-plan. It was the recovery for a bot
	# that cannot follow the line it has - jammed on a door frame, sliding along
	# a wall - because it threw the route away and asked again from wherever the
	# body had actually got to. Cache that away and the bot keeps confidently
	# re-aiming at a waypoint it will never reach: measured, every bot in the
	# match pinned at a french window, nought carries, nought encounters, and 662
	# seconds of a six-minute match trying to move and failing.
	#
	# So the test is progress, not time. A bot that has covered ground since the
	# last look is following its route and does not need a new one; a bot that
	# has not is stuck, whatever it believes it is doing.
	var reach: float = profile.arrive_radius * profile.arrive_radius
	var moved: bool = me.position.distance_squared_to(_checked_at) > reach
	var checked_before: Vector3 = _checked_at
	_checked_at = me.position
	if not force and moved and _leg < _route.size() 		and _planned_kind == _task.kind and _planned_target == _task.target_id 		and destination.distance_squared_to(_planned_for) <= reach:
		return
	if not force and moved and _retarget(me, destination):
		return

	if gated and claims.has(ROUTE_SLOT):
		# Not looked at after all: the next tick's look still measures
		# progress from the last real one.
		_checked_at = checked_before
		_next_repath_tick = tick + 1
		return
	claims[ROUTE_SLOT] = actor_id
	# A new raid may go by way of another room first (route_variety); a raid
	# already under way, whose via route ran out, now goes straight on.
	var fresh: bool = _planned_kind != _task.kind or _planned_target != _task.target_id
	var aim: Vector3 = destination
	_via = false
	if fresh:
		aim = _via_point(world, destination)
		_via = aim != destination
	_leg = 0
	_planned_for = destination
	_planned_kind = _task.kind
	_planned_target = _task.target_id
	var stamp: int = Time.get_ticks_usec() if timing else 0
	_route = nav.route(me.position, aim)
	if timing:
		_cost("route search", stamp)

## Where a new STEAL route should lead first (PT14-8, route_variety): the
## destination itself, or the patrol point of another room of the house the
## cash is in, when going that way is estimated at most route_variety longer
## (walking distance to the room from this bot's distance table, plus the
## straight line on). Picked by weighted random on this bot's own stream: the
## direct way weighs 1, a room's weight falls from 1 to 0 as its extra length
## grows to the limit. No extra route search: the second leg is searched when
## the first runs out, like any repath.
func _via_point(world: SimWorld, destination: Vector3) -> Vector3:
	if profile.route_variety <= 0.0 or _task.kind != BotTask.Kind.STEAL or not _has_hops:
		return destination
	# In a match cash never carries its room (MovementSystem sets zone_id on actors
	# only), so this found no zone and no raid ever took another room's way. Turning
	# that on would replay every match on the house, so a task without a room goes
	# direct (PT26-3, REVIEW).
	if _task.zone_id == &"":
		return destination
	var target_zone: ZoneDef = world.zones.get(_task.zone_id, null)
	if target_zone == null or target_zone.owner_team == &"":
		return destination
	var direct: float = nav.distance_by_hops(_hops, nav.stance_near(destination))
	if direct <= 0.0:
		return destination
	var limit: float = direct * profile.route_variety
	var spots: Array[Vector3] = [destination]
	var weights: Array[float] = [1.0]
	var total: float = 1.0
	for zone_id: StringName in world.zone_ids_in_resolution_order():
		var zone: ZoneDef = world.zones[zone_id]
		if zone_id == target_zone.id or zone.owner_team != target_zone.owner_team \
				or zone.role == ZoneDef.Role.JAIL:
			continue
		var spot: Vector3 = nav.zone_point(world, zone, destination)
		var to_room: float = nav.distance_by_hops(_hops, nav.stance_near(spot))
		if to_room < 0.0:
			continue
		var extra: float = maxf(0.0, to_room + spot.distance_to(destination) - direct)
		if extra > limit:
			continue
		var weight: float = 1.0 - extra / limit
		if weight <= 0.0:
			continue
		spots.append(spot)
		weights.append(weight)
		total += weight
	if spots.size() == 1:
		return destination
	var pick: float = _rng.next_float() * total
	for i: int in spots.size():
		pick -= weights[i]
		if pick < 0.0:
			return spots[i]
	return destination

## Keeps a chase route by moving its last point onto the target's new lead
## point, instead of searching again (PT4-8 tick cost). True when it did.
##
## One route search costs 20-26 ms of a 33 ms tick on the house graph, and a
## chase asked for one at every decision (0.4 s) and every chase re-plan
## (0.3 s), because a running target always moves more than arrive_radius in
## between. Measured, that put a search on most ticks of a 3v3 once three or
## four bots were chasing, and any second search or distance flood on the same
## tick went over budget. A route already ends at the true destination
## (NavGraph.route), so following a target that moved a little is only a
## different last point: kept while the same chase is being walked, the new
## point is within chase_retarget_radius of the old one, and the last leg to it
## is still a straight walk. Anything else searches, as before.
func _retarget(me: SimEntity, destination: Vector3) -> bool:
	if _task.kind != BotTask.Kind.DEFEND or _route.is_empty():
		return false
	if _planned_kind != _task.kind or _planned_target != _task.target_id or _leg >= _route.size():
		return false
	var limit: float = profile.chase_retarget_radius
	if destination.distance_squared_to(_planned_for) > limit * limit:
		return false
	var last: int = _route.size() - 1
	var from_point: Vector3 = _route[last - 1] if _leg < last else me.position
	if not nav.surface.is_reachable_between(from_point, destination):
		return false
	_route[last] = destination
	_planned_for = destination
	return true

## Where the bot should physically go for its current task.
##
## Read fresh from the world rather than from the task, because the task was
## chosen up to a second ago and the thing it is about may have moved. A rescue
## is the clearest case: the prisoner was seized in a doorway and is now in a
## pen on the other side of the map.
func _destination_of(world: SimWorld, me: SimEntity) -> Vector3:
	if _task.target_id != SimEntity.NO_ENTITY:
		var target: SimEntity = world.get_entity(_task.target_id)
		if target != null and _task.kind == BotTask.Kind.DEFEND:
			return _defend_spot(world, me, _lead_point(me, target, world.tuning.move_speed))
		if target != null and _task.kind != BotTask.Kind.DEPOSIT:
			return target.position
	return _task.destination

## Where to go to seize a body at `point` (PT10-4): the point itself, unless it
## stands on something no walk reaches (a table, a counter); then the floor beside
## it, within seizing reach (NavGraph.foot_spot_near). Bots never jump up.
func _defend_spot(world: SimWorld, me: SimEntity, point: Vector3) -> Vector3:
	if world.tuning == null:
		return point
	return nav.foot_spot_near(world, point, world.tuning.capture_range,
		world.tuning.capture_reach_up, me.position)

## Where to run to catch `target` (PT4-8): where it will be by the time this
## body covers the gap, not where it is. Aiming at the body itself is a pursuit
## that only ever arrives where the thief USED to be: at equal-ish speeds it
## trails behind to the fence. Leading it cuts across its way home instead.
##
## Lead time is the flat gap over `speed`, capped at lead_max_seconds, using the
## target's velocity - what anyone watching it run can see. The point is snapped
## to the nearest stance and kept only if the target could walk straight there;
## a lead through a wall or off a floor is no lead, and the body itself is.
## A target standing still is its own lead point.
func _lead_point(me: SimEntity, target: SimEntity, speed: float) -> Vector3:
	var run: Vector3 = Vector3(target.velocity.x, 0.0, target.velocity.z)
	if run.length_squared() <= 0.0 or speed <= 0.0:
		return target.position
	var ahead: float = clampf(_flat_distance(me.position, target.position) / speed, 0.0, profile.lead_max_seconds)
	var lead: Vector3 = target.position + run * ahead
	var node: int = nav.node_at(lead)
	if node < 0:
		return target.position
	var spot: Vector3 = nav.surface.nodes[node]
	if not nav.surface.is_reachable_between(target.position, spot):
		return target.position
	return spot

# ---- doing ----

## Follows the route, and reports travel as intent - never as a position.
func _steer(world: SimWorld, me: SimEntity, tick: int, claims: Dictionary[String, int]) -> Array[SimCommand]:
	# Closing in on a thief (PT4-8): near, on its floor, and a straight walk
	# away, the route has nothing more to say - run at where it is going.
	var straight: Vector3 = _close_in_heading(world, me)
	if straight != Vector3.ZERO:
		return _send_intent(straight, tick)
	while _leg < _route.size() and _has_reached(me, _route[_leg]):
		_leg += 1
	if _leg >= _route.size() and _via:
		# Through the other room: on to the real destination, next tick.
		_via = false
		_next_repath_tick = tick + 1
	if _leg >= _route.size():
		var lean: Vector3 = _lean_in_heading(world, me)
		if lean != Vector3.ZERO:
			return _send_intent(lean, tick)
		return _stop_if_moving(tick)

	# A drop still to make: keep walking the way it was going until it has fallen.
	#
	# The landing spot of a drop is one cell out from the lip and a long way
	# down. Re-aiming at it every tick, as for any other waypoint, turns the
	# body round the moment it has stepped past it: measured at the top of a
	# stairwell, it stepped off, fell 2 units, turned, stepped back UP onto the
	# landing (the fall was still inside the step-up allowance), and did that
	# every other tick for as long as it held the errand. The heading it arrived
	# with is the one that leads off the edge, and intent is latched, so saying
	# nothing keeps it.
	#
	# PT21-4: but a body that stays on its feet over the waypoint is not at a lip.
	# Measured in the 1v1 gate match: a carrier meant to step off the side of the
	# stair walked back UP the flight instead and paced to and fro on the upper
	# landing over the ground-floor waypoint, in and out of arrival of it, until
	# the match ended - this branch kept its heading and no repath came. Grounded
	# and hovering within two arrivals of a waypoint far below for the unstick
	# time, it re-plans from where it is.
	if me.is_grounded and _is_above(me, _route[_leg]) \
			and _flat_distance(me.position, _route[_leg]) <= profile.arrive_radius * 2.0:
		_hover_ticks += 1
		if _hover_ticks >= profile.unstick_ticks():
			_hover_ticks = 0
			_plan(world, me, tick, true, claims, true)
			return _stop_if_moving(tick)
	else:
		_hover_ticks = 0
	if _has_sent_intent and _last_intent != Vector3.ZERO and _drop_pending(me, _route[_leg]):
		return []

	# Aim at the FURTHEST waypoint the body could actually reach, not the next one.
	#
	# This is where "the bot is stuck in the doorway" actually lived. The route
	# was fine - it threaded the gap - but the follow walked at the nearest
	# waypoint, which sits just inside the opening. Walking at a point inside a
	# doorway means walking at its frame: the body clips the jamb, slides, re-
	# aims at the same point, and clips it again.
	#
	# Steering at the furthest visible point pulls the line taut through the
	# gap. It is the same funnel the route was smoothed with, applied
	# continuously as the body moves rather than once when the path was built -
	# which is what makes it work from wherever the bot has actually ended up
	# rather than from where the path assumed it would be.
	# Give way if nothing is working.
	#
	# Two bodies meeting in a doorway jam: neither can pass and neither can
	# slide, because the frame is exactly where the sidestep would go. The route
	# is not wrong and re-routing does not help - the obstruction is a person,
	# and the nav graph has never heard of people.
	#
	# So a bot that has stopped making progress backs off for a moment. Only the
	# HIGHER id yields, or both would retreat in step and meet again on the way
	# back in. Arbitrary, and arbitrary identically on every machine.
	if _yield_ticks > 0:
		_yield_ticks -= 1
		var retreat: Vector3 = me.position - _route[mini(_leg, _route.size() - 1)]
		retreat.y = 0.0
		if retreat.length_squared() > 0.0:
			return _send_intent(retreat.normalized(), tick)
	elif _crowded(world, me):
		_stuck_ticks += 1
		if _stuck_ticks >= profile.unstick_ticks():
			_stuck_ticks = 0
			_yield_ticks = profile.unstick_ticks()
	else:
		_stuck_ticks = 0

	# REACHABLE, not merely in clear sight. is_clear_between has no step-up
	# allowance by design - right for smoothing a route between two waypoints
	# already known to be standable, wrong for a body deciding where to walk.
	#
	# On a staircase the two disagree about everything. The line from a body
	# mid-flight to any waypoint above it passes through the treads in between,
	# so the sight test rejects the whole climb: measured on the main stair,
	# nine of the twelve positions on a thirteen-waypoint route had NO visible
	# waypoint ahead. That drops straight through to the "drifted off the line"
	# branch below on nearly every tick - the bot force-repaths, gets the same
	# good route back, stops, and on the ticks between repaths walks at _leg,
	# which by then is behind it. That is the bot stuck on the stairs.
	var horizon: int = mini(_route.size() - 1, _leg + maxi(1, profile.path_lookahead))
	var target: int = nav.surface.furthest_reachable(me.position, _route, _leg, horizon)

	if target < 0:
		# NOTHING on the route is in sight, including the waypoint it was
		# already heading for. The body has drifted off the line - shoved by
		# another actor, or slid along a wall - and every remaining waypoint is
		# now behind geometry.
		#
		# This is where the doorway stall actually lived, and it is why looking
		# further AHEAD alone did not fix it: the bot was walking at a waypoint
		# it could no longer reach in a straight line, so it walked into the
		# wall in between, slid, and arrived nowhere while reporting MOVING.
		# A route is only worth following from a place it can be followed from,
		# so re-route from where the body actually is - but NO MORE OFTEN than
		# an ordinary repath. Re-routing on every stranded tick floods the whole
		# walkable surface per bot per tick, which is not a recovery: it is a
		# stall of a different kind, and it stopped a six-minute match from
		# finishing at all.
		if tick >= _next_repath_tick:
			# Forced: the route in hand is exactly what is not working.
			_plan(world, me, tick, true, claims, true)
			return _stop_if_moving(tick)

		# Re-routed recently and still boxed in. Walking at the waypoint it
		# already had is the usual recovery: something else - gravity, a slide,
		# the other body moving on - frees it before the next repath comes due.
		#
		# That reasoning assumes the obstruction MOVES. On a staircase it does
		# not. A body a riser below the top tread has the stairwell wall exactly
		# where its next waypoint lies, so it pushes into masonry, reports
		# BLOCKED, and is in precisely the same place when the repath arrives -
		# which returns the same route, because the route was never wrong. In a
		# lone-bot match that one spot held 100% of the stalls.
		#
		# So take the way the stance graph already knows about. The body is
		# standing on a stance; that stance has neighbours the fill certified a
		# body can reach; and heading for whichever of them leads onward is a
		# step the geometry guarantees. It is a worse line than the route - one
		# cell at a time, no smoothing - and it only has to last until the body
		# is somewhere its route works from.
		#
		# PT26-3: unless it keeps ending up here. A waypoint counts as reached an
		# arrival radius early, and beside a wall's end the next one may only be in
		# reach from the waypoint itself. Measured at the foot of the suburban jail
		# stairs: the step toward the goal led back UP the flight, the re-route led
		# down again, and a rescuer paced there for the rest of the round. So a body
		# astray in one place for a while finishes the leg it cut short.
		if _is_astray(me, tick) and _leg > 0 and _flat_distance(me.position, _route[_leg - 1]) > ASTRAY_ARRIVE \
				and nav.surface.is_reachable_between(me.position, _route[_leg - 1]):
			var back: Vector3 = _route[_leg - 1] - me.position
			back.y = 0.0
			return _send_intent(back.normalized(), tick)
		var detour: int = _stance_step_toward(me, _route[_leg])
		# PT27-2: no step leads on either, and it is still here. Measured at the
		# suburban kitchen island: a carrier 10 off the line caught the island's end
		# and pushed at it for 10 s, only its wobble moving it sideways. The middle
		# of the stance it stands on is on the line, so it goes there first.
		if _astray_ticks > JAMMED_TICKS and detour < 0:
			var own: int = nav.surface.stance_under(me.position, nav.surface.cell_size)
			if own >= 0 and _flat_distance(me.position, nav.surface.nodes[own]) > ASTRAY_ARRIVE \
					and nav.surface.is_reachable_between(me.position, nav.surface.nodes[own]):
				var centre: Vector3 = nav.surface.nodes[own] - me.position
				centre.y = 0.0
				return _send_intent(centre.normalized(), tick)
		if detour >= 0:
			var step: Vector3 = nav.surface.nodes[detour] - me.position
			step.y = 0.0
			if step.length_squared() > 0.0:
				return _send_intent(step.normalized(), tick)
		target = _leg
	_leg = target

	var heading: Vector3 = _route[target] - me.position
	heading.y = 0.0
	if heading.length_squared() <= 0.0:
		return _stop_if_moving(tick)

	return _send_intent(heading.normalized().rotated(Vector3.UP, _wobble), tick)

## How far a body may wander and still be astray in the same place, and how near
## the last waypoint it goes back to (PT26-3).
const ASTRAY_RADIUS: float = 120.0
const ASTRAY_ARRIVE: float = 2.0

## So many ticks astray in one place, none more than a second after the last, is
## pacing. Ordinary slips past a corner are over long before, and are left alone:
## on the house nothing gets here in the gate's matches.
const ASTRAY_TICKS: int = 60
const ASTRAY_GAP: int = 30
## And so many is a jam nothing else is going to free (PT27-2). At 60 and at 120 some of
## the house's 3v3 matches, whose bots get out by themselves, played out differently.
const JAMMED_TICKS: int = 200
## PT28-3: how long a bot presses against a body a step above or below it before the
## step between them is left out of the reach (see _crowded). 2 s; 200 ticks showed
## as pairs standing 7 s on the cellar steps and the front stairs.
const STEP_PRESS_TICKS: int = 60

## Counts a tick with no waypoint in reach; true once it is pacing. Kept across
## re-routes: the pacing this catches re-routes every time round.
func _is_astray(me: SimEntity, tick: int) -> bool:
	if tick - _astray_last > ASTRAY_GAP \
			or me.position.distance_squared_to(_astray_at) > ASTRAY_RADIUS * ASTRAY_RADIUS:
		_astray_at = me.position
		_astray_ticks = 0
	_astray_last = tick
	_astray_ticks += 1
	return _astray_ticks > ASTRAY_TICKS

## The heading straight at a DEFEND target's lead point, or zero when the route
## should steer: the target is further than close_in_radius (flat), on another
## floor, or the line to the lead point is not a walk. Reachable rather than in
## sight, for the same reason as the route-follow below: a sight line has no
## step-up allowance and a walk does.
func _close_in_heading(world: SimWorld, me: SimEntity) -> Vector3:
	if _task.kind != BotTask.Kind.DEFEND:
		return Vector3.ZERO
	var target: SimEntity = world.get_entity(_task.target_id)
	if target == null or target.is_captured:
		return Vector3.ZERO
	if _flat_distance(me.position, target.position) > profile.close_in_radius:
		return Vector3.ZERO
	if absf(me.position.y - target.position.y) > nav.surface.step_up_height * 2.0:
		return Vector3.ZERO
	var aim: Vector3 = _lead_point(me, target, world.tuning.move_speed)
	if not nav.surface.is_reachable_between(me.position, aim):
		return Vector3.ZERO
	var heading: Vector3 = aim - me.position
	heading.y = 0.0
	if heading.length_squared() <= 0.0:
		return Vector3.ZERO
	return heading.normalized()

## At the end of a route to the floor beside a DEFEND target standing on a prop
## (PT10-4), still short of seizing reach: the flat heading straight at the
## target, so the body walks up against the prop's side instead of stopping an
## arrival radius short of the spot. Zero otherwise (an ordinary chase ends at
## the target itself and stops as before).
func _lean_in_heading(world: SimWorld, me: SimEntity) -> Vector3:
	if _task.kind != BotTask.Kind.DEFEND or world.tuning == null:
		return Vector3.ZERO
	var target: SimEntity = world.get_entity(_task.target_id)
	if target == null or target.is_captured:
		return Vector3.ZERO
	var flat: float = _flat_distance(me.position, target.position)
	# The route ends within arrive_radius of a spot up to a grid cell beyond reach
	# (NavGraph.foot_spot_near).
	if flat > world.tuning.capture_range + nav.surface.cell_size + profile.arrive_radius:
		return Vector3.ZERO
	if _within(world, me, world.tuning.capture_range, true) or nav.is_on_foot(world, target.position):
		return Vector3.ZERO
	var heading: Vector3 = target.position - me.position
	heading.y = 0.0
	if heading.length_squared() <= 0.0:
		return Vector3.ZERO
	# Only as much of a step as the gap needs (PT21-4). A whole step that would
	# end inside the prop is refused outright, and nothing tries a shorter one:
	# along the yard table's side a bot stood 81 from the raider, the next whole
	# step 3.5 past touching it, and leaned there for good against a reach of 80.
	var stride: float = maxf(world.tuning.move_speed, Vector2(me.velocity.x, me.velocity.z).length()) \
		/ float(SimWorld.TICKS_PER_SECOND)
	var short: float = flat - (world.tuning.capture_range - LEAN_MARGIN)
	var scale: float = clampf(short / stride, LEAN_MIN_SCALE, 1.0) if stride > 0.0 else 1.0
	return heading.normalized() * scale

## How far inside seizing reach the lean aims, and the least of a step it takes.
const LEAN_MARGIN: float = 1.0
const LEAN_MIN_SCALE: float = 0.05

## The neighbouring stance that gets closest to `goal`, or -1.
##
## The escape hatch for a body whose route is fine but whose straight line to it
## is not. Only stances the body can actually reach are considered - the fill
## certified the edge, and is_reachable_between re-checks it from where the body
## has really ended up, which is not the stance centre the edge was built from.
##
## Two neighbours equally close to the goal - one each side of a straight line
## to it, which a grid makes common - break toward the SHORTER STEP from where
## the body actually is, then neighbour order. That used to be neighbour order
## alone, which is world-axis order: the same corner was left by the right in
## House A and by the left in its half-turned twin (P0-5b, tools/twin_probe.gd).
## Deterministic either way; the short step is also the one that turns with the
## house.
func _stance_step_toward(me: SimEntity, goal: Vector3) -> int:
	var surface: WalkableSurface = nav.surface
	var standing: int = surface.stance_under(me.position, surface.cell_size)
	if standing < 0:
		return -1
	var best: int = -1
	var best_gap: float = _flat_distance(me.position, goal)
	var best_step: float = INF
	for other: int in surface.neighbours(standing):
		var gap: float = _flat_distance(surface.nodes[other], goal)
		var step: float = _flat_distance(me.position, surface.nodes[other])
		if gap > best_gap or (gap == best_gap and step >= best_step):
			continue
		if best < 0 and gap >= best_gap:
			continue # no better than standing still
		if not surface.is_reachable_between(me.position, surface.nodes[other]):
			continue
		best = other
		best_gap = gap
		best_step = step
	return best

func _send_intent(intent: Vector3, tick: int) -> Array[SimCommand]:
	if _has_sent_intent and intent.is_equal_approx(_last_intent):
		return []
	_last_intent = intent
	_has_sent_intent = true
	return [MoveCommand.move(actor_id, intent, tick)] as Array[SimCommand]

## Is this body going nowhere with somebody else in the way?
##
## Both halves matter. No progress alone is an ordinary pause - waiting out a
## countdown, standing in a safe room. No progress WITH a body pressed against
## it is the jam worth breaking, and only the higher id breaks it.
func _crowded(world: SimWorld, me: SimEntity) -> bool:
	var moved: float = me.position.distance_to(_progress_mark)
	_progress_mark = me.position
	if moved > profile.arrive_radius * 0.25:
		_pressed_ticks = 0
		return false
	# PT27-2: two bodies a step apart on a flight touch, yet are further apart than
	# `reach` along the slope. Measured on the suburban basement stairs: 50.04 against
	# 50, and neither gave way for the rest of the round. After a long press the
	# step's height is left out.
	_pressed_ticks += 1
	var on_steps: bool = _pressed_ticks > STEP_PRESS_TICKS
	var reach: float = world.tuning.actor_radius * 2.5
	for entity_id: int in world.sorted_entity_ids():
		var other: SimEntity = world.entities[entity_id]
		if entity_id == actor_id or not other.is_actor() or other.is_captured:
			continue
		if actor_id < entity_id:
			continue # the lower id holds its ground
		if me.position.distance_to(other.position) <= reach:
			return true
		if on_steps and _flat_distance(me.position, other.position) <= reach \
				and absf(me.position.y - other.position.y) <= nav.surface.step_up_height * 2.0:
			return true
	return false

## Has the body got to this waypoint?
##
## Within the arrival radius horizontally (see _flat_distance for why height is
## not part of the distance) - unless the waypoint is a DROP below the body. A
## route may step off a ledge: off a landing into the stairwell, say, onto a
## flight that runs back underneath. Standing at the lip, the landing spot is
## within the radius and so is the waypoint after it, on the floor under the
## landing. Judged flat, both were ticked off before the body had stepped off;
## it then turned for the next waypoint, which is on the floor below and cannot
## be walked to from above, re-planned from where it stood, got the same route,
## and did it again. One bot paced a landing like that for 70 s at a time, on
## its own (P3-3c: 198 of the 283 stall seconds of 4v4 seed 5, which had been
## read as bodies jamming each other at the stairwells).
##
## More than two steps above a waypoint is not at it: the body has yet to
## fall. Two rather than one because a flight is walked a tread or two ahead of
## the body, and a tread is one step. A waypoint ABOVE the body still counts at
## any height - a room's centre is in mid-air, and nothing can rise to it.
func _has_reached(me: SimEntity, waypoint: Vector3) -> bool:
	if _flat_distance(me.position, waypoint) > profile.arrive_radius:
		return false
	return not _is_above(me, waypoint)

## More than two steps above the waypoint. Never on a surface without steps,
## which has no ledges worth the name.
func _is_above(me: SimEntity, waypoint: Vector3) -> bool:
	var step: float = nav.surface.step_up_height
	return step > 0.0 and me.position.y - waypoint.y > step * 2.0

## Is the body over a drop it has yet to finish: above the waypoint and either
## standing within arrival of it (at the lip) or already falling? Bots do not
## jump, so a bot in the air has walked off something.
func _drop_pending(me: SimEntity, waypoint: Vector3) -> bool:
	if not _is_above(me, waypoint):
		return false
	return not me.is_grounded or _flat_distance(me.position, waypoint) <= profile.arrive_radius

## Horizontal only. A waypoint on the floor below a bot standing on a sill is
## still the waypoint it is heading for, and counting the height would leave it
## circling underneath one forever.
func _flat_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(to.x - from.x, to.z - from.z).length()

func _stop_if_moving(tick: int) -> Array[SimCommand]:
	if _has_sent_intent and _last_intent == Vector3.ZERO:
		return []
	_last_intent = Vector3.ZERO
	_has_sent_intent = true
	return [MoveCommand.stop(actor_id, tick)] as Array[SimCommand]

## Fires the interaction the current task calls for, once close enough.
##
## Every condition tested here is also tested by the system that receives the
## command, and the system's answer is the one that counts. These checks exist
## to stop the bot emitting obviously hopeless commands every tick, not to
## decide anything - a bot that guesses wrong is refused, exactly as a player
## mashing a button in the wrong place is.
func _act(world: SimWorld, me: SimEntity, tick: int) -> Array[SimCommand]:
	if _task.is_none() or tick < _act_after_tick:
		return []

	var commands: Array[SimCommand] = []
	match _task.kind:
		BotTask.Kind.STEAL:
			if _within(world, me, world.tuning.pickup_range):
				commands.append(CarryCommand.pick_up(actor_id, _task.target_id, tick))
		BotTask.Kind.DEPOSIT:
			var here: ZoneDef = world.zone_at(me.position)
			if here != null and here.role == ZoneDef.Role.CASH_ROOM and here.is_owned_by(me.team):
				commands.append(CarryCommand.drop(actor_id, tick))
		BotTask.Kind.RESCUE:
			if _within(world, me, world.tuning.rescue_range):
				commands.append(CaptureCommand.release(actor_id, _task.target_id, tick))
		BotTask.Kind.DEFEND:
			if _within(world, me, world.tuning.capture_range, true):
				commands.append(CaptureCommand.capture(actor_id, _task.target_id, tick))
		_:
			pass

	if not commands.is_empty():
		# Back off for a think rather than retrying every tick. The attempt
		# either worked, in which case the next decision picks up the new
		# situation, or it did not, in which case hammering it will not help.
		_act_after_tick = tick + profile.decide_ticks()
	return commands

## Is the task's target close enough to act on, allowing for the profile's
## willingness to act at the edge of a range rather than well inside it?
## `seize_reach` measures as a seizure does (CaptureSystem.reach_gap_squared,
## PT10-4: flat for a body on a prop). A target standing where no walk reaches
## (on a prop) is seized at the full range: a bot pressed against the prop's
## side cannot come any closer, and the edge of reach is all there is.
func _within(world: SimWorld, me: SimEntity, full_range: float, seize_reach: bool = false) -> bool:
	var target: SimEntity = world.get_entity(_task.target_id)
	if target == null:
		return false
	var usable: float = full_range * profile.action_range_scale
	var gap: float = CaptureSystem.reach_gap_squared(world, me.position, target.position) \
		if seize_reach else me.position.distance_squared_to(target.position)
	if gap <= usable * usable:
		return true
	return seize_reach and gap <= full_range * full_range and not nav.is_on_foot(world, target.position)

func _jitter_ticks() -> int:
	var spread: int = SimWorld.seconds_to_ticks(profile.decide_jitter_seconds)
	if spread <= 0:
		return 0
	return _rng.next_int_range(0, spread)
