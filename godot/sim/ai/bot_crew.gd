class_name BotCrew
extends RefCounted
## Which actors are driven by bots, and why. See ARCHITECTURE.md §2.
##
## The two reasons are different in kind and are kept apart deliberately, from
## the first commit rather than after the second one turns up:
##
##   LOBBY_FILL is OPT-IN. Nobody has to play against bots, and a lobby that
##   wants a full house asks for one. Because it is optional it must also be
##   FAIR - see fill_lobby, which will decline to add any bot at all rather than
##   hand one team an extra body.
##
##   TAKEOVER is NOT optional, and cannot be. A player dropping out of a 3v3
##   leaves four other people in a match that is no longer worth finishing, and
##   "would you like a replacement" is not a question with a useful answer at
##   that moment.
##
## The takeover PATH is not built here: noticing that somebody has gone is the
## network layer's job, and there is no network layer yet. What is built is the
## capability it needs - attaching a director to an actor that is already alive,
## mid-match, at any tick. See take_over().
##
## Nothing in this file is a system, and nothing in it can be reached from
## inside step(). An empty crew emits no commands and is indistinguishable, from
## the simulation's side, from bots not existing.

enum Seat {
	LOBBY_FILL, ## Opt-in. Filled a slot nobody claimed, before the match began.
	TAKEOVER, ## Mandatory. Picked up a player who left mid-match.
}

var profile: BotProfileDef = null
var nav: NavGraph = null
var match_seed: int = 0

var _directors: Dictionary[int, BotDirector] = {}
var _seats: Dictionary[int, Seat] = {}
## Why the last fill_lobby() placed fewer bots than asked for. Empty when it
## did what was requested.
var declined_reason: String = ""
## PT16-1: actors a person holds (on a host, every human seat of the lobby, guests
## included). fill_lobby counts them as seated whatever list its caller hands it, so
## no fill ever puts a bot on a person's body. Kept up to date by MatchLink.
var reserved: Array[int] = []

static func create(bot_profile: BotProfileDef, graph: NavGraph, seed_value: int) -> BotCrew:
	var crew: BotCrew = BotCrew.new()
	crew.profile = bot_profile
	crew.nav = graph
	crew.match_seed = seed_value
	return crew

func is_empty() -> bool:
	return _directors.is_empty()

func count() -> int:
	return _directors.size()

func drives(actor_id: int) -> bool:
	return _directors.has(actor_id)

func seat_of(actor_id: int) -> Seat:
	return _seats.get(actor_id, Seat.LOBBY_FILL)

func actor_ids() -> Array[int]:
	var ids: Array[int] = _directors.keys()
	ids.sort()
	return ids

func director_for(actor_id: int) -> BotDirector:
	return _directors.get(actor_id, null)

# ---- filling a lobby ----

## Fills unclaimed slots with bots, and keeps the sides even.
##
## The rule is that a bot must never be the reason one team is bigger. So this
## does not fill greedily: it finds the largest occupancy every team can be
## brought up to within the budget, and fills to exactly that. Given three
## humans in a 2v2 and one bot allowed, it makes 2v2. Given three humans and NO
## bots allowed, it places none and says why - an uneven match is the lobby's
## problem to solve, and quietly making it 2v1-plus-a-bot is not solving it.
##
## Returns the actor ids now driven by bots.
func fill_lobby(world: SimWorld, human_actor_ids: Array[int], max_bots: int) -> Array[int]:
	declined_reason = ""
	var added: Array[int] = []
	if profile == null or nav == null or max_bots <= 0:
		return added

	var team_ids: Array[StringName] = world.sorted_team_ids()
	var seats_per_team: int = world.mode.team_size if world.mode != null else 0
	if team_ids.is_empty() or seats_per_team <= 0:
		return added

	# Who is already sitting down, per team.
	var occupied: Dictionary[StringName, int] = {}
	for team_id: StringName in team_ids:
		occupied[team_id] = 0
	var taken: Dictionary[int, bool] = {}
	for actor_id: int in human_actor_ids + reserved:
		var actor: SimEntity = world.get_entity(actor_id)
		if actor == null or not actor.is_actor() or taken.has(actor_id):
			continue
		taken[actor_id] = true
		if occupied.has(actor.team):
			occupied[actor.team] = occupied[actor.team] + 1

	var fullest: int = 0
	for team_id: StringName in team_ids:
		fullest = maxi(fullest, occupied[team_id])

	# Largest even occupancy the budget can reach. Counting down from a full
	# house means a generous budget fills every seat and a tight one still ends
	# level, just with smaller teams.
	var target: int = -1
	for candidate: int in range(seats_per_team, fullest - 1, -1):
		var needed: int = 0
		for team_id: StringName in team_ids:
			needed += maxi(0, candidate - occupied[team_id])
		if needed <= max_bots:
			target = candidate
			break

	if target < 0:
		declined_reason = (
			"no even line-up fits within %d bot(s) - one team already has %d player(s)"
			% [max_bots, fullest]
		)
		return added

	for team_id: StringName in team_ids:
		var wanted: int = target - occupied[team_id]
		if wanted <= 0:
			continue
		for actor_id: int in _free_slots_for(world, team_id, taken):
			if wanted <= 0:
				break
			_attach(world, actor_id, Seat.LOBBY_FILL)
			taken[actor_id] = true
			added.append(actor_id)
			wanted -= 1
	return added

## A team's unoccupied actor ids, in slot order, so which seat a bot takes is a
## property of the roster rather than of dictionary iteration.
func _free_slots_for(
	world: SimWorld,
	team_id: StringName,
	taken: Dictionary[int, bool]
) -> Array[int]:
	var free: Array[int] = []
	for actor_id: int in world.actor_ids():
		var actor: SimEntity = world.get_entity(actor_id)
		if actor.team != team_id or taken.has(actor_id) or _directors.has(actor_id):
			continue
		free.append(actor_id)
	return free

# ---- taking over from a player ----

## Puts a bot behind an actor that is already in play.
##
## Nothing calls this yet, because noticing a dropout belongs to the network
## layer. It exists now so that layer finds the capability waiting rather than
## an architecture that has to be re-cut to allow it, and the property that
## makes it safe is worth stating while it is still cheap to preserve:
##
## attaching mid-match perturbs NOTHING. The director's randomness is derived by
## hashing rather than drawn from the world, so no other stream shifts; it emits
## ordinary commands, so no rule behaves differently; and is_bot is absent from
## the state digest, so a client that swapped a player for a bot and one that
## has not yet heard still agree on the state of the match. A takeover is a
## change of who is holding the controller, and the simulation is not entitled
## to an opinion about that.
func take_over(world: SimWorld, actor_id: int) -> BotDirector:
	return _attach(world, actor_id, Seat.TAKEOVER)

## Hands an actor back, for a player reconnecting or a lobby removing bots.
func release(world: SimWorld, actor_id: int) -> void:
	if not _directors.has(actor_id):
		return
	_directors.erase(actor_id)
	_seats.erase(actor_id)
	var actor: SimEntity = world.get_entity(actor_id)
	if actor != null:
		actor.is_bot = false

func _attach(world: SimWorld, actor_id: int, seat: Seat) -> BotDirector:
	var actor: SimEntity = world.get_entity(actor_id)
	if actor == null or not actor.is_actor():
		return null
	var director: BotDirector = BotDirector.for_actor(actor_id, profile, nav, match_seed)
	# Every zone's patrol point now, while seating, so the stance scan behind a
	# wrapping zone's point never lands inside a tick. Remembered, so only the
	# first bot pays.
	for zone_id: StringName in world.zone_ids_in_resolution_order():
		nav.zone_point(world, world.zones[zone_id], Vector3.ZERO)
	_directors[actor_id] = director
	_seats[actor_id] = seat
	# A LABEL, not simulation state. No rule reads it and the digest omits it,
	# which is what lets a takeover happen mid-match without a desync. It is set
	# for presentation and for the lobby, both of which have a legitimate reason
	# to know, and neither of which the rules consult.
	actor.is_bot = true
	return director

## A new match seed (PT14-1): every bot starts again from a fresh director whose
## private stream is hashed from `seed_value`, keeping its seat. Called by the
## host when a seeded start or rematch has taken effect, between ticks, so the
## same seed always gives the same bots. 0 changes nothing.
func reseed(seed_value: int) -> void:
	if seed_value == 0:
		return
	match_seed = seed_value
	# New plans from the new seed; the remembered ways in are kept (the same
	# players, the same habits).
	_plans.clear()
	_next_review_tick = 0
	for actor_id: int in actor_ids():
		_directors[actor_id] = BotDirector.for_actor(actor_id, profile, nav, match_seed)

## Another profile (PT14-8: the host changed the difficulty in the lobby): every
## bot starts again from a fresh director on it, keeping its seat; plans are
## picked again (a profile may have none).
func use_profile(bot_profile: BotProfileDef) -> void:
	if bot_profile == null:
		return
	profile = bot_profile
	_plans.clear()
	_next_review_tick = 0
	for actor_id: int in actor_ids():
		_directors[actor_id] = BotDirector.for_actor(actor_id, profile, nav, match_seed)

# ---- the tick ----

## Every bot's commands for this tick, in ascending actor order.
##
## Order is fixed rather than incidental because the claim table is built up as
## the crew is drained: a bot deciding later in the same tick sees what an
## earlier one just took. Iterating a dictionary's insertion order instead would
## make two machines coordinate differently from identical state.
func drain(world: SimWorld, tick: int) -> Array[SimCommand]:
	_organise(world, tick)
	var commands: Array[SimCommand] = []
	var claims: Dictionary[String, int] = _claims()
	for actor_id: int in actor_ids():
		commands.append_array(_directors[actor_id].drain(world, tick, claims))
	return commands

# ---- the family layer (PT14-8) ----

## The plan of each bot family, by team id. Empty when the profile has no plans.
var _plans: Dictionary[StringName, TeamPlan] = {}
## The tick the plans are next looked at.
var _next_review_tick: int = 0
## Per team: where its ambushers stand (TeamPlan.AMBUSH_BACK), worked out once.
var _ambush_posts: Dictionary[StringName, Vector3] = {}
## Per team: the indoor rooms of its house human raiders last came in by, newest
## first, at most MEMORY_SIZE (BotProfileDef.route_memory_bonus).
var _entries: Dictionary[StringName, Array] = {}
## Per human actor: whether it stood outdoors (or nowhere) last tick.
var _was_outside: Dictionary[int, bool] = {}
const MEMORY_SIZE: int = 3

## The plan a bot family plays, or null (no plans, or no bots in it).
func plan_of(team_id: StringName) -> TeamPlan:
	return _plans.get(team_id, null)

## The rooms remembered for `team_id` (newest first).
func entries_of(team_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for zone_id: StringName in _entries.get(team_id, []):
		out.append(zone_id)
	return out

## Before any bot thinks: plans picked and reviewed, roles, the vault guard and
## the remembered rooms handed to each director. Deterministic: sorted teams,
## actor order, the plans' own streams. Costs a few loops over the bots.
func _organise(world: SimWorld, tick: int) -> void:
	if profile == null:
		return
	var by_team: Dictionary[StringName, Array] = {}
	for actor_id: int in actor_ids():
		var actor: SimEntity = world.get_entity(actor_id)
		if actor == null:
			continue
		if not by_team.has(actor.team):
			by_team[actor.team] = []
		by_team[actor.team].append(actor_id)
	if profile.route_memory_bonus > 0.0:
		_remember_entries(world, by_team)
	var review: bool = world.is_live() and tick >= _next_review_tick
	if review:
		_next_review_tick = tick + profile.plan_review_ticks()
	for team_id: StringName in world.sorted_team_ids():
		if not by_team.has(team_id):
			continue
		var bots: Array = by_team[team_id]
		# A plan shares a family's work out; a lone bot (1v1, or one bot beside
		# humans) has nobody to share with and plays FLEX. Given a role alone it
		# played lopsided (a lone decoy ignores all danger): 1v1 drew its first
		# raid and was not decided in regulation.
		var plan: TeamPlan = null
		if profile.team_plans and bots.size() >= 2:
			plan = _plans.get(team_id, null)
			if plan == null:
				plan = TeamPlan.for_team(match_seed, team_id)
				_plans[team_id] = plan
			elif review:
				plan.review(world)
		var guard: int = _guard_of(world, team_id, bots, plan)
		var remembered: Array[StringName] = entries_of(team_id)
		for index: int in bots.size():
			var director: BotDirector = _directors[bots[index]]
			director.role = TeamPlan.role_for(plan.plan, index) if plan != null else TeamPlan.Role.FLEX
			director.guard = bots[index] == guard
			director.remembered = remembered
			if director.role == TeamPlan.Role.AMBUSHER:
				director.post = _ambush_post(world, team_id)

## The bot that stays by the family's banked cash, or NO_ENTITY: its first
## defender or ambusher, else its last bot, while anything is banked in its cash
## room. Only with BotProfileDef.vault_guard_bonus.
func _guard_of(world: SimWorld, team_id: StringName, bots: Array, plan: TeamPlan) -> int:
	if profile.vault_guard_bonus <= 0.0 or bots.is_empty():
		return SimEntity.NO_ENTITY
	var banked: bool = false
	for entity_id: int in world.sorted_entity_ids():
		var loot: SimEntity = world.entities[entity_id]
		if loot.is_carriable() and not loot.is_held() and loot.scored_for_team == team_id:
			banked = true
			break
	if not banked:
		return SimEntity.NO_ENTITY
	if plan != null:
		for index: int in bots.size():
			var role: int = TeamPlan.role_for(plan.plan, index)
			if role == TeamPlan.Role.DEFENDER or role == TeamPlan.Role.AMBUSHER:
				return bots[index]
	return bots[bots.size() - 1]

## Where `team_id`'s ambushers wait: AMBUSH_BACK from the middle of the two
## families' cash rooms toward its own, on a stance, on ground it owns (else its
## own cash room's patrol point). Worked out once per team.
func _ambush_post(world: SimWorld, team_id: StringName) -> Vector3:
	if _ambush_posts.has(team_id):
		return _ambush_posts[team_id]
	var own: ZoneDef = null
	var theirs: ZoneDef = null
	for zone_id: StringName in world.zone_ids_in_resolution_order():
		var zone: ZoneDef = world.zones[zone_id]
		if zone.role != ZoneDef.Role.CASH_ROOM:
			continue
		if zone.is_owned_by(team_id):
			own = zone if own == null else own
		elif zone.owner_team != &"" and theirs == null:
			theirs = zone
	var post: Vector3 = Vector3.ZERO
	if own != null:
		post = nav.zone_point(world, own, own.bounds.get_center())
	if own != null and theirs != null:
		var home: Vector3 = own.bounds.get_center()
		var middle: Vector3 = (home + theirs.bounds.get_center()) * 0.5
		var back: Vector3 = Vector3(home.x - middle.x, 0.0, home.z - middle.z)
		if back.length_squared() > 0.0:
			var aim: Vector3 = middle + back.normalized() * TeamPlan.AMBUSH_BACK
			aim.y = 0.0
			var node: int = nav.stance_near(aim)
			if node >= 0:
				var spot: Vector3 = nav.surface.nodes[node]
				var standing: ZoneDef = world.zone_at(spot)
				if standing != null and standing.is_owned_by(team_id) and standing.role != ZoneDef.Role.JAIL:
					post = spot
	_ambush_posts[team_id] = post
	return post

## Notes the indoor room of each bot family's house a human opponent steps into
## straight from outdoors (a door, a window): the way that player comes in.
## Humans only (`is_bot` is a host-side label, and the crew runs on the host).
func _remember_entries(world: SimWorld, by_team: Dictionary[StringName, Array]) -> void:
	for actor_id: int in world.actor_ids():
		var actor: SimEntity = world.get_entity(actor_id)
		if actor == null or actor.is_bot or actor.is_captured:
			continue
		var zone: ZoneDef = world.zone_at(actor.position)
		var outside: bool = zone == null or zone.outdoor
		var was_outside: bool = _was_outside.get(actor_id, true)
		_was_outside[actor_id] = outside
		if outside or not was_outside or zone.owner_team == actor.team:
			continue
		if not by_team.has(zone.owner_team) or zone.role == ZoneDef.Role.JAIL:
			continue
		var list: Array = _entries.get(zone.owner_team, [])
		list.erase(zone.id)
		list.push_front(zone.id)
		while list.size() > MEMORY_SIZE:
			list.pop_back()
		_entries[zone.owner_team] = list

## What each bot is currently on, rebuilt every tick from the directors
## themselves. Self-cleaning: a task that was abandoned or completed simply
## stops appearing, with nothing to expire and no stale claim to clear.
func _claims() -> Dictionary[String, int]:
	var claims: Dictionary[String, int] = {}
	for actor_id: int in actor_ids():
		var task: BotTask = _directors[actor_id].current_task()
		if task != null and not task.is_none():
			claims[task.key()] = actor_id
	return claims
