extends RefCounted
## PT26-3: what bot_match.gd counts to compare two maps. It only watches: nothing
## here reaches the world, the bots or their random streams.
##
##   raid      from a body walking onto the other family's ground to it leaving
##             again or being seized (cut off by the end of a round: not counted).
##             A freed prisoner's walk home is not a raid.
##   rescue    from a seizure to the release by a team-mate. Sentences served to
##             the end are counted apart.
##   stuck     one bot, STUCK_SECONDS or more within STUCK_RADIUS, all that time
##             trying to move or standing with cash in its hands. A bot at its
##             patrol post is neither.
##   one guard while someone sits in a jail with two or more ways in: the share of
##             samples when the same free defender is the nearest, by walking
##             distance, to every way in.
##   ways      crossings between zones on foot, both families and both directions,
##             the houses added together.
##   robbed    (PT27-2) pick-ups made standing in the other family's cash room,
##             per room, the houses added together.

const STUCK_SECONDS: int = 10
const STUCK_RADIUS: float = 120.0
const GUARD_SAMPLE: int = 10
## A body that moved further than this in a tick was put somewhere, not walking.
const TELEPORT: float = 80.0
## Two ways into a jail from the same zone are apart when no stance of one is this
## near a stance of the other.
const SAME_WAY: float = 60.0
## Body heights that only a flight outdoors has: above the yard props (120 high on
## ground 300), below the upper floor (660).
const OUTDOOR_STAIR_LOW: float = 500.0
const OUTDOOR_STAIR_HIGH: float = 660.0

var _on_enemy_ground: Dictionary[int, bool] = {}
var _raid_began: Dictionary[int, int] = {}
var _raids: PackedFloat32Array = PackedFloat32Array()
var _raids_seized: int = 0
var _seized_at: Dictionary[int, int] = {}
var _rescues: PackedFloat32Array = PackedFloat32Array()
var _served: int = 0
var _rounds: Dictionary[StringName, int] = {}
var _still_at: Dictionary[int, Vector3] = {}
var _still_for: Dictionary[int, int] = {}
var _stuck: Array[String] = []
var _zone_of: Dictionary[int, StringName] = {}
var _was_at: Dictionary[int, Vector3] = {}
var _on_outdoor_stairs: Dictionary[int, bool] = {}
var _ways: Dictionary[String, int] = {}
var _robbed: Dictionary[String, int] = {}
## Per jail zone id: one walking-distance table (in hops, to that way in) per way in.
var _entrances: Dictionary[StringName, Array] = {}
var _entrance_names: Dictionary[StringName, PackedStringArray] = {}
var _guard_samples: int = 0
var _guard_alone: int = 0

func begin(world: SimWorld) -> void:
	for zone_id: StringName in world.zone_ids_in_resolution_order():
		if world.zones[zone_id].role == ZoneDef.Role.JAIL:
			_find_entrances(world, world.zones[zone_id])

func watch(world: SimWorld, crew: BotCrew, events: Array[SimEvent]) -> void:
	for event: SimEvent in events:
		_note(world, event)
	if not world.is_live():
		_on_enemy_ground.clear()
		_raid_began.clear()
		_seized_at.clear()
		_zone_of.clear()
		_still_at.clear()
		return
	for actor_id: int in world.actor_ids():
		_follow(world, world.get_entity(actor_id))
	if world.tick % SimWorld.TICKS_PER_SECOND == 0:
		for actor_id: int in crew.actor_ids():
			_look_for_stuck(world, crew, world.get_entity(actor_id))
	if world.tick % GUARD_SAMPLE == 0:
		_sample_guards(world)

func _note(world: SimWorld, event: SimEvent) -> void:
	if event.kind == MatchEvent.KIND_ROUND_ENDED:
		var winner: StringName = (event as MatchEvent).winner
		_rounds[winner] = _rounds.get(winner, 0) + 1
	elif event.kind == CarryEvent.KIND_PICKED_UP:
		var thief: SimEntity = world.get_entity(event.actor_id)
		var room: ZoneDef = world.zone_at(thief.position) if thief != null else null
		if room != null and room.role == ZoneDef.Role.CASH_ROOM and room.is_enemy_of(thief.team):
			_robbed[_kind(room.id)] = _robbed.get(_kind(room.id), 0) + 1
	elif event.kind == CaptureEvent.KIND_CAPTURED:
		_seized_at[event.actor_id] = event.tick
		if _raid_began.has(event.actor_id):
			_raids.append(_seconds(event.tick - _raid_began[event.actor_id]))
			_raids_seized += 1
			_raid_began.erase(event.actor_id)
	elif event.kind == CaptureEvent.KIND_RELEASED:
		# Free in the enemy's jail, and so already on the enemy's ground.
		_on_enemy_ground[event.actor_id] = true
		if (event as CaptureEvent).reason != CaptureEvent.REASON_RESCUE:
			_served += 1
		elif _seized_at.has(event.actor_id):
			_rescues.append(_seconds(event.tick - _seized_at[event.actor_id]))
		_seized_at.erase(event.actor_id)

func _follow(world: SimWorld, body: SimEntity) -> void:
	if body.is_captured:
		_zone_of.erase(body.id)
		return
	var zone: ZoneDef = world.zone_at(body.position)
	var here: StringName = zone.id if zone != null else &""
	if _zone_of.has(body.id) and _zone_of[body.id] != here and here != &"" and _zone_of[body.id] != &"" \
			and _was_at[body.id].distance_to(body.position) < TELEPORT:
		var pair: Array[String] = [_kind(_zone_of[body.id]), _kind(here)]
		pair.sort()
		var way: String = "%s-%s" % pair
		_ways[way] = _ways.get(way, 0) + 1
	_zone_of[body.id] = here
	_was_at[body.id] = body.position
	# Half way up between the lawn and the upper floor, under the sky.
	var on_outdoor_stairs: bool = zone != null and zone.outdoor and body.is_grounded \
		and body.position.y > OUTDOOR_STAIR_LOW and body.position.y < OUTDOOR_STAIR_HIGH
	if on_outdoor_stairs and not _on_outdoor_stairs.get(body.id, false):
		_ways["outdoor stairs"] = _ways.get("outdoor stairs", 0) + 1
	_on_outdoor_stairs[body.id] = on_outdoor_stairs

	var theirs: bool = zone != null and zone.owner_team != &"" and zone.owner_team != body.team
	var before: bool = _on_enemy_ground.get(body.id, false)
	_on_enemy_ground[body.id] = theirs
	if theirs and not before:
		_raid_began[body.id] = world.tick
	elif before and not theirs and _raid_began.has(body.id):
		_raids.append(_seconds(world.tick - _raid_began[body.id]))
		_raid_began.erase(body.id)

func _look_for_stuck(world: SimWorld, crew: BotCrew, body: SimEntity) -> void:
	var task: BotTask = crew.director_for(body.id).current_task()
	var wanting: bool = not body.is_captured and task != null and not task.is_none() \
		and (body.motion_state != SimEntity.MotionState.IDLE or body.is_carrying())
	if not wanting or not _still_at.has(body.id) \
			or _still_at[body.id].distance_to(body.position) > STUCK_RADIUS:
		_still_at[body.id] = body.position
		_still_for[body.id] = 0
		return
	_still_for[body.id] += 1
	if _still_for[body.id] == STUCK_SECONDS:
		_stuck.append("t%d #%d %s %s %s" % [world.tick, body.id, body.position.round(),
			BotTask.Kind.keys()[task.kind], task.zone_id])

# ---- one guard, every way in ----

## The stances just outside `jail` that a step leads in from, grouped into ways in,
## and how far every stance is from each group by walking.
func _find_entrances(world: SimWorld, jail: ZoneDef) -> void:
	var walk: WalkableSurface = world.surface
	var groups: Array[PackedInt32Array] = []
	var names: PackedStringArray = PackedStringArray()
	for node: int in walk.size():
		if not jail.contains_point(walk.nodes[node]):
			continue
		for slot: int in range(walk.in_at[node], walk.in_at[node + 1]):
			var outside: int = walk.in_to[slot]
			var zone: ZoneDef = world.zone_at(walk.nodes[outside])
			if zone == null or zone == jail:
				continue
			var joined: int = -1
			for g: int in groups.size():
				if names[g] != _kind(zone.id):
					continue
				for member: int in groups[g]:
					if walk.nodes[member].distance_to(walk.nodes[outside]) <= SAME_WAY:
						joined = g
						break
			if joined < 0:
				groups.append(PackedInt32Array([outside]))
				names.append(_kind(zone.id))
			elif not groups[joined].has(outside):
				groups[joined].append(outside)
	var tables: Array = []
	for group: PackedInt32Array in groups:
		tables.append(_hops_to(walk, group))
	_entrances[jail.id] = tables
	_entrance_names[jail.id] = names

## Hops from every stance to the nearest of `goals`; -1 where no walk leads there.
func _hops_to(walk: WalkableSurface, goals: PackedInt32Array) -> PackedInt32Array:
	var hops: PackedInt32Array = PackedInt32Array()
	hops.resize(walk.size())
	hops.fill(-1)
	var queue: PackedInt32Array = goals.duplicate()
	for goal: int in goals:
		hops[goal] = 0
	var head: int = 0
	while head < queue.size():
		var node: int = queue[head]
		head += 1
		for slot: int in range(walk.in_at[node], walk.in_at[node + 1]):
			var from: int = walk.in_to[slot]
			if hops[from] < 0:
				hops[from] = hops[node] + 1
				queue.append(from)
	return hops

func _sample_guards(world: SimWorld) -> void:
	for jail_id: StringName in _entrances:
		var tables: Array = _entrances[jail_id]
		if tables.size() < 2:
			continue
		var jail: ZoneDef = world.zones[jail_id]
		var held: bool = false
		var defenders: Array[SimEntity] = []
		for actor_id: int in world.actor_ids():
			var body: SimEntity = world.get_entity(actor_id)
			if body.is_captured:
				held = held or jail.contains_point(body.position)
			elif body.team == jail.owner_team:
				defenders.append(body)
		if not held:
			continue
		_guard_samples += 1
		var nearest: Array[int] = []
		for table: PackedInt32Array in tables:
			var best: int = -1
			var best_hops: int = -1
			for body: SimEntity in defenders:
				var node: int = world.surface.nearest(body.position)
				var hops: int = table[node] if node >= 0 else -1
				if hops >= 0 and (best_hops < 0 or hops < best_hops):
					best = body.id
					best_hops = hops
			nearest.append(best)
		if nearest[0] >= 0 and nearest.count(nearest[0]) == nearest.size():
			_guard_alone += 1

# ---- the report ----

func report() -> Dictionary:
	return {
		"rounds": {"a": _rounds.get(&"team_a", 0), "b": _rounds.get(&"team_b", 0), "draw": _rounds.get(&"", 0)},
		"raids": _raids.size(),
		"raid_total": _sum(_raids),
		"raids_seized": _raids_seized,
		"rescues": _rescues.size(),
		"rescue_total": _sum(_rescues),
		"served": _served,
		"stuck": _stuck,
		"jail_ways": _entrance_names.values()[0] if not _entrance_names.is_empty() else PackedStringArray(),
		"guard_samples": _guard_samples,
		"guard_alone": _guard_alone,
		"ways": _ways,
		"robbed": _robbed,
	}

func print_report() -> void:
	var found: Dictionary = report()
	print("raids       %d, %.1f s each, %d ended in a seizure" % [found["raids"],
		found["raid_total"] / maxf(1.0, float(found["raids"])), found["raids_seized"]])
	print("freed       %d by a team-mate after %.1f s each, %d at the end of the sentence" % [found["rescues"],
		found["rescue_total"] / maxf(1.0, float(found["rescues"])), found["served"]])
	print("one guard   nearest to every way into the jail (%s) in %d of %d samples" % [
		", ".join(found["jail_ways"]), _guard_alone, _guard_samples])
	print("stuck bots  %d" % _stuck.size())
	for line: String in _stuck:
		print("              %s" % line)
	print("MAP_REPORT %s" % JSON.stringify(found))

## A zone's name without its house's suffix.
func _kind(zone_id: StringName) -> String:
	var text: String = String(zone_id)
	return text.left(-2) if text.ends_with("_a") or text.ends_with("_b") else text

func _seconds(ticks: int) -> float:
	return float(ticks) / float(SimWorld.TICKS_PER_SECOND)

func _sum(values: PackedFloat32Array) -> float:
	var total: float = 0.0
	for value: float in values:
		total += value
	return total
