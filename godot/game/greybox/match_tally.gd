class_name MatchTally
extends RefCounted
## Per-player counters for the results receipt (PT6-10), and the award picks.
##
## Counted by diffing the CONFIRMED world from one observation to the next, the
## same way the event lines are (greybox_main `_feedback_*`): nothing is added to
## the sim, the snapshot or the network, and every machine sees the same confirmed
## world, so every machine prints the same receipt. Presentation only.
##
## Per actor:
##   stolen   picked up a bundle of the other family that it was not itself the
##            last to hold (a throw and catch back is one theft, not two)
##   stashed  a bundle of the other family came to rest in a cash room of the
##            actor's family, and the actor was the last to hold it
##   caught   seized (is_captured false -> true)
##   rescues  a teammate was let out of jail before their time ran out; credited to
##            the nearest free teammate standing in the same jail (ties: lower
##            entity id). A timeout credits nobody. The sim's CaptureEvent knows
##            the real rescuer, but a guest never sees the host's events, so the
##            confirmed world is the one source every machine shares.
##   metres   horizontal distance walked while a raid is being played, in metres;
##            a move longer than a body could walk in the time (a seizure or a
##            round reset teleport) is not counted
##
## Reset when a feud starts: the first observation, a world whose tick went back,
## or leaving WAITING or MATCH_END (a rematch). Kept through MATCH_END.

const STATS: Array[StringName] = [&"stolen", &"stashed", &"caught", &"rescues", &"metres"]
## A move per tick longer than this (units) is a teleport, not a walk. Walking is
## 18 per tick (540 / 30); a jump or a fall adds little horizontally.
const TELEPORT_PER_TICK: float = 40.0
## ...and never less than this per observation.
const TELEPORT_MIN: float = 100.0
const UNITS_PER_METRE: float = 100.0

const AWARDS_PATH: String = "res://content/awards.cfg"
const RULES: Array[StringName] = [&"most", &"least", &"zero", &"fallback"]
## The built-in set, used when awards.cfg is missing or has no usable award. Same
## as the shipped file.
const BUILT_IN: Array[Dictionary] = [
	{&"id": &"sticky_fingers", &"name": "Sticky Fingers", &"line": "Took what wasn't nailed down.",
		&"stat": &"stolen", &"rule": &"most", &"min": 1, &"runner_up": true},
	{&"id": &"bank_run", &"name": "Bank Run", &"line": "Made more deposits than the bank.",
		&"stat": &"stashed", &"rule": &"most", &"min": 1, &"runner_up": true},
	{&"id": &"good_samaritan", &"name": "Good Samaritan", &"line": "Has a key to every cell.",
		&"stat": &"rescues", &"rule": &"most", &"min": 1, &"runner_up": true},
	{&"id": &"jailbird", &"name": "Jailbird", &"line": "Knows the cell by heart.",
		&"stat": &"caught", &"rule": &"most", &"min": 1, &"runner_up": true},
	{&"id": &"untouchable", &"name": "Untouchable", &"line": "Came, took, was never seen.",
		&"stat": &"caught", &"rule": &"zero", &"and_stat": &"stolen", &"and_min": 1},
	{&"id": &"mall_walker", &"name": "Mall Walker", &"line": "Got their steps in.",
		&"stat": &"metres", &"rule": &"most", &"min": 1},
	{&"id": &"couch_potato", &"name": "Couch Potato", &"line": "Stayed close to the snacks.",
		&"stat": &"metres", &"rule": &"least"},
	{&"id": &"homebody", &"name": "Homebody", &"line": "Kept their hands to themselves.",
		&"stat": &"stolen", &"rule": &"zero"},
	{&"id": &"present", &"name": "Present", &"line": "Was there.", &"rule": &"fallback"},
]

## entity id -> {stat: int}; metres is kept as a float in `_metres` and rounded here.
var _counts: Dictionary[int, Dictionary] = {}
var _metres: Dictionary[int, float] = {}
var _seen: bool = false
var _last_tick: int = -1
var _last_phase: SimWorld.MatchPhase = SimWorld.MatchPhase.WAITING
var _carrying: Dictionary[int, int] = {}
var _captured: Dictionary[int, bool] = {}
var _sentence: Dictionary[int, int] = {}
var _position: Dictionary[int, Vector3] = {}
## bundle id -> the actor that last held it (cleared when it comes to rest in a cash room).
var _last_holder: Dictionary[int, int] = {}
## bundle id -> the team it counts for (the ScoringSystem rule, worked out here).
var _rests_for: Dictionary[int, StringName] = {}
var _round_of_last: int = 0

func reset() -> void:
	_counts.clear()
	_metres.clear()
	_carrying.clear()
	_captured.clear()
	_sentence.clear()
	_position.clear()
	_last_holder.clear()
	_rests_for.clear()
	_seen = false
	_last_tick = -1

## The counts for `entity_id`: every STATS key, ints (metres rounded).
func stats_of(entity_id: int) -> Dictionary:
	var out: Dictionary = {}
	var counted: Dictionary = _counts.get(entity_id, {})
	for stat: StringName in STATS:
		out[stat] = int(counted.get(stat, 0))
	out[&"metres"] = roundi(_metres.get(entity_id, 0.0) / UNITS_PER_METRE)
	return out

## Every actor's counts, entity id -> stats_of.
func all_stats() -> Dictionary:
	var out: Dictionary = {}
	for entity_id: int in _position:
		out[entity_id] = stats_of(entity_id)
	return out

func _add(entity_id: int, stat: StringName, amount: int = 1) -> void:
	var counted: Dictionary = _counts.get(entity_id, {})
	counted[stat] = int(counted.get(stat, 0)) + amount
	_counts[entity_id] = counted

## Takes one look at the confirmed world. Call it every frame; a tick already
## seen is skipped, and ticks skipped in between are covered by the diff.
func observe(world: SimWorld) -> void:
	if world == null:
		return
	if _seen and world.tick == _last_tick:
		return
	var phase: SimWorld.MatchPhase = world.match_phase
	if not _seen or world.tick < _last_tick or (phase != _last_phase
			and (_last_phase == SimWorld.MatchPhase.MATCH_END or _last_phase == SimWorld.MatchPhase.WAITING)):
		reset()
		_remember(world)
		_seen = true
		_last_tick = world.tick
		_last_phase = phase
		return
	var ticks: int = maxi(1, world.tick - _last_tick)
	var walking: bool = phase == SimWorld.MatchPhase.PLAYING and _last_phase == SimWorld.MatchPhase.PLAYING
	var limit: float = maxf(TELEPORT_MIN, TELEPORT_PER_TICK * ticks)
	var actors: Array[int] = world.actor_ids()
	var freed: Array[int] = []
	for actor_id: int in actors:
		var actor: SimEntity = world.get_entity(actor_id)
		# Picked up: another family's bundle it was not the last to hold.
		var held_before: int = _carrying.get(actor_id, SimEntity.NO_ENTITY)
		if actor.carrying_id != SimEntity.NO_ENTITY and actor.carrying_id != held_before:
			var bundle: SimEntity = world.get_entity(actor.carrying_id)
			# Not a theft: lifting it again out of your own family's cash room.
			if bundle != null and bundle.team != &"" and bundle.team != actor.team \
					and _last_holder.get(bundle.id, SimEntity.NO_ENTITY) != actor_id \
					and _rests_for.get(bundle.id, &"") != actor.team:
				_add(actor_id, &"stolen")
		if actor.carrying_id != SimEntity.NO_ENTITY:
			_last_holder[actor.carrying_id] = actor_id
		# Seized, or let out early.
		var was_captured: bool = _captured.get(actor_id, actor.is_captured)
		if actor.is_captured and not was_captured:
			_add(actor_id, &"caught")
		elif was_captured and not actor.is_captured and _sentence.get(actor_id, 0) > 1:
			freed.append(actor_id)
		# Walked.
		if walking and _position.has(actor_id):
			var step: Vector3 = actor.position - _position[actor_id]
			var flat: float = Vector2(step.x, step.z).length()
			if flat <= limit:
				_metres[actor_id] = _metres.get(actor_id, 0.0) + flat
		if not _counts.has(actor_id):
			_counts[actor_id] = {}
	for victim_id: int in freed:
		var rescuer: int = _rescuer_of(world, victim_id)
		if rescuer != SimEntity.NO_ENTITY:
			_add(rescuer, &"rescues")
	# Stashed: another family's bundle comes to rest in one of the holder's cash rooms.
	for bundle_id: int in world.sorted_entity_ids():
		var bundle: SimEntity = world.get_entity(bundle_id)
		if not bundle.is_carriable():
			continue
		var rests: StringName = _rest_team(world, bundle)
		var before: StringName = _rests_for.get(bundle_id, rests)
		if rests != &"" and rests != before:
			var holder_id: int = _last_holder.get(bundle_id, SimEntity.NO_ENTITY)
			var holder: SimEntity = world.get_entity(holder_id) if holder_id != SimEntity.NO_ENTITY else null
			if holder != null and holder.team == rests and bundle.team != rests:
				_add(holder_id, &"stashed")
		if rests != &"":
			_last_holder.erase(bundle_id)
	if world.round_number != _round_of_last:
		# A new raid puts every bundle back home: no one is still its holder.
		_last_holder.clear()
	_remember(world)
	_last_tick = world.tick
	_last_phase = phase

## The team a bundle counts for where it lies: at rest (not held) in a cash room,
## that room's family; else nobody. The ScoringSystem rule.
static func _rest_team(world: SimWorld, bundle: SimEntity) -> StringName:
	if bundle.is_held():
		return &""
	var zone: ZoneDef = world.zone_at(bundle.position)
	if zone == null or zone.role != ZoneDef.Role.CASH_ROOM:
		return &""
	return zone.owner_team

## The nearest free teammate of `victim_id` standing in the jail it was let out
## of (where it was last seen), ties by lower entity id; NO_ENTITY if none.
func _rescuer_of(world: SimWorld, victim_id: int) -> int:
	var victim: SimEntity = world.get_entity(victim_id)
	var at: Vector3 = _position.get(victim_id, victim.position)
	var jail: ZoneDef = world.zone_at(at)
	if jail == null:
		return SimEntity.NO_ENTITY
	var best: int = SimEntity.NO_ENTITY
	var best_gap: float = INF
	var ids: Array[int] = world.actor_ids()
	ids.sort()
	for other_id: int in ids:
		var other: SimEntity = world.get_entity(other_id)
		if other_id == victim_id or other.team != victim.team or other.is_captured:
			continue
		var zone: ZoneDef = world.zone_at(other.position)
		if zone == null or zone.id != jail.id:
			continue
		var gap: float = other.position.distance_to(at)
		if gap < best_gap:
			best_gap = gap
			best = other_id
	return best

func _remember(world: SimWorld) -> void:
	for actor_id: int in world.actor_ids():
		var actor: SimEntity = world.get_entity(actor_id)
		_carrying[actor_id] = actor.carrying_id
		_captured[actor_id] = actor.is_captured
		_sentence[actor_id] = actor.capture_ticks_remaining
		_position[actor_id] = actor.position
		if actor.carrying_id != SimEntity.NO_ENTITY:
			_last_holder[actor.carrying_id] = actor_id
	for bundle_id: int in world.entities:
		var bundle: SimEntity = world.entities[bundle_id]
		if bundle.is_carriable():
			_rests_for[bundle_id] = _rest_team(world, bundle)
	_round_of_last = world.round_number

## Every actor in seat order: the level's team order, then slot.
static func seat_order(world: SimWorld, team_order: Array[StringName]) -> Array[int]:
	var ids: Array[int] = world.actor_ids()
	ids.sort_custom(func(a: int, b: int) -> bool:
		var ea: SimEntity = world.get_entity(a)
		var eb: SimEntity = world.get_entity(b)
		var ta: int = team_order.find(ea.team)
		var tb: int = team_order.find(eb.team)
		if ta != tb:
			return ta < tb
		return ea.slot < eb.slot if ea.slot != eb.slot else a < b)
	return ids

# ---- awards ----

static var _awards: Array[Dictionary] = []
static var _awards_loaded: bool = false

## The awards from awards.cfg (BUILT_IN when it is missing or has none usable).
static func awards() -> Array[Dictionary]:
	if not _awards_loaded:
		_awards_loaded = true
		var text: String = ""
		if FileAccess.file_exists(AWARDS_PATH):
			text = FileAccess.get_file_as_string(AWARDS_PATH)
		_awards = parse_awards(text)
	return _awards

## `[section]` per award, in priority order, then `key = value` lines (name, line,
## stat, rule, min, and_stat, and_min); `#` / `;` comments. An award with no name,
## an unknown rule, or (other than a fallback) an unknown stat is left out. No
## usable award at all gives BUILT_IN; no fallback adds BUILT_IN's.
static func parse_awards(text: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var current: Dictionary = {}
	for raw: String in text.split("\n"):
		var line: String = raw.strip_edges()
		if line == "" or line.begins_with("#") or line.begins_with(";"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			if not current.is_empty():
				found.append(current)
			current = {&"id": StringName(line.substr(1, line.length() - 2).strip_edges().to_lower())}
			continue
		var at: int = line.find("=")
		if current.is_empty() or at <= 0:
			continue
		var key: StringName = StringName(line.substr(0, at).strip_edges().to_lower())
		var value: String = line.substr(at + 1).strip_edges()
		match key:
			&"name", &"line":
				current[key] = value
			&"stat", &"rule", &"and_stat":
				current[key] = StringName(value.to_lower())
			&"min", &"and_min":
				current[key] = int(value)
			&"runner_up":
				current[key] = value.to_lower() in ["yes", "true", "1"]
	if not current.is_empty():
		found.append(current)
	var usable: Array[Dictionary] = []
	var has_fallback: bool = false
	for award: Dictionary in found:
		var rule: StringName = award.get(&"rule", &"")
		if str(award.get(&"name", "")) == "" or not RULES.has(rule):
			continue
		if rule != &"fallback" and not STATS.has(award.get(&"stat", &"")):
			continue
		if award.has(&"and_stat") and not STATS.has(award[&"and_stat"]):
			continue
		has_fallback = has_fallback or rule == &"fallback"
		usable.append(award)
	if usable.is_empty():
		return BUILT_IN.duplicate(true)
	if not has_fallback:
		usable.append(BUILT_IN[BUILT_IN.size() - 1].duplicate(true))
	return usable

## One award per player (`players` in seat order; `stats` entity id -> stats_of).
## In priority order, each award goes to one player who has none yet:
##   most   the highest value over EVERYONE, if at least `min` (default 1); among
##          the players on that value, the first in seat order without an award.
##          If they all have one, nobody gets it, unless the award says
##          `runner_up = yes`: then the best of the players without one (first in
##          seat order on a tie), still at least `min`.
##   least  the lowest value over everyone, the same way.
##   zero   the stat is 0, and `and_stat` (if given) is at least `and_min`
##          (default 1): the first in seat order with the most `and_stat`.
## No award is given twice. Everyone left gets the fallback. Returns entity id ->
## the award's dictionary.
static func pick_awards(list: Array[Dictionary], players: Array[int], stats: Dictionary) -> Dictionary:
	var given: Dictionary = {}
	var fallback: Dictionary = {}
	for award: Dictionary in list:
		var rule: StringName = award.get(&"rule", &"")
		if rule == &"fallback":
			if fallback.is_empty():
				fallback = award
			continue
		var stat: StringName = award.get(&"stat", &"")
		var candidates: Array[int] = []
		if rule == &"most" or rule == &"least":
			if players.is_empty():
				continue
			var best: int = _value(stats, players[0], stat)
			for player: int in players:
				var value: int = _value(stats, player, stat)
				best = maxi(best, value) if rule == &"most" else mini(best, value)
			if rule == &"most" and best < int(award.get(&"min", 1)):
				continue
			for player: int in players:
				if _value(stats, player, stat) == best:
					candidates.append(player)
			# `runner_up`: if every leader already has an award, the best of the
			# players left gets it instead (still at least `min`).
			if bool(award.get(&"runner_up", false)) and candidates.all(func(p: int) -> bool: return given.has(p)):
				candidates.clear()
				var left_best: int = -1 if rule == &"most" else 0x7fffffff
				for player: int in players:
					if given.has(player):
						continue
					var value: int = _value(stats, player, stat)
					if (rule == &"most" and value > left_best) or (rule == &"least" and value < left_best):
						left_best = value
						candidates.clear()
						candidates.append(player)
				if rule == &"most" and left_best < int(award.get(&"min", 1)):
					candidates.clear()
		elif rule == &"zero":
			var also: StringName = award.get(&"and_stat", &"")
			var floor_value: int = int(award.get(&"and_min", 1))
			var top: int = -1
			for player: int in players:
				if given.has(player) or _value(stats, player, stat) != 0:
					continue
				if also != &"" and _value(stats, player, also) < floor_value:
					continue
				var score: int = _value(stats, player, also) if also != &"" else 0
				if score > top:
					top = score
					candidates.clear()
					candidates.append(player)
		for player: int in candidates:
			if not given.has(player):
				given[player] = award
				break
	if fallback.is_empty():
		fallback = BUILT_IN[BUILT_IN.size() - 1]
	for player: int in players:
		if not given.has(player):
			given[player] = fallback
	return given

static func _value(stats: Dictionary, player: int, stat: StringName) -> int:
	var row: Dictionary = stats.get(player, {})
	return int(row.get(stat, 0))
