class_name CaptureSystem
extends SimSystem
## An actor may be captured, held for a duration, and released early by an
## ally. See ARCHITECTURE.md §5.
##
## Named for the MECHANIC, not the fiction. "Jail" and "rescue" are one
## configuration of this: the holding pen is whichever zone content marks
## Role.JAIL, and its content name happens to be 'basement'. Nothing here
## knows that word, so a mode that locks you in a van, a cage or the boot of a
## car is content, not code.
##
## Ported from the rules in autoload/match_state.gd (handle_lock,
## handle_rescue, and the per-tick jail countdown), re-expressed against
## roles and ownership instead of hardcoded room names.

func phase() -> SimSystem.Phase:
	return SimSystem.Phase.INTERACTION

func system_name() -> StringName:
	return &"CaptureSystem"

func handles(kind: StringName) -> bool:
	return kind == CaptureCommand.KIND_CAPTURE or kind == CaptureCommand.KIND_RELEASE

func handle(world: SimWorld, command: SimCommand) -> void:
	var capture_command: CaptureCommand = command as CaptureCommand
	if capture_command == null:
		return
	if capture_command.kind == CaptureCommand.KIND_CAPTURE:
		_try_capture(world, capture_command)
	else:
		_try_release(world, capture_command)

## Per-tick: run the lockup clock down, then refresh safe-room protection.
##
## Captivity is resolved before protection so that an actor released this tick
## re-evaluates its safety from where it now stands, rather than spending a
## tick holding a grant it earned before being seized.
func step(world: SimWorld) -> void:
	for entity_id: int in world.sorted_entity_ids():
		var entity: SimEntity = world.entities[entity_id]
		if entity.is_actor():
			_tick_captivity(world, entity)
	for entity_id: int in world.sorted_entity_ids():
		var entity: SimEntity = world.entities[entity_id]
		if entity.is_actor():
			_tick_safety(world, entity)

# ---- capture ----

## Every condition below is a rule from the original handle_lock, in order.
## Each returns silently: a rejected attempt is not an error, it is simply an
## action that did not meet its conditions.
func _try_capture(world: SimWorld, command: CaptureCommand) -> void:
	var captor: SimEntity = world.get_entity(command.actor_id)
	var target: SimEntity = world.get_entity(command.target_id)
	if captor == null or target == null:
		return
	if not captor.is_actor() or not target.is_actor():
		return
	if captor.team == target.team:
		return
	# A held actor can neither seize nor be seized again.
	if captor.is_captured or target.is_captured:
		return

	var captor_zone: ZoneDef = world.zone_at(captor.position)
	var target_zone: ZoneDef = world.zone_at(target.position)
	if captor_zone == null or target_zone == null:
		return
	# The territory line (P3-8): both stand on the captor's own side - any of
	# its rooms or its yard, which reaches the boundary fence. Not the same
	# ROOM: a defender in the doorway may seize a raider in the yard outside.
	if not _may_capture_on(captor_zone, captor.team):
		return
	if not _may_capture_on(target_zone, captor.team):
		return
	# In reach, and not through a wall. The wall test used to be "both in the
	# same zone", which also forbade the doorway seizure above.
	if not within_reach(world, captor.position, target.position):
		return
	if not may_seize_stance(world, captor, target):
		return
	# The safe room's whole purpose. The grant is refreshed first: commands are
	# resolved before per-tick updates, so an actor that reached the room this
	# tick would otherwise stand unprotected for one tick after arriving.
	_refresh_safety_grant(world, target)
	if target.is_protected():
		return

	_seize(world, captor, target)

## The crouch rule's part in a seizure (PT6-5). Under LOW_CATCH a crouched
## target is out of reach of a standing captor; a crouched captor seizes either.
## Under SNEAK stance never matters here.
static func may_seize_stance(world: SimWorld, captor: SimEntity, target: SimEntity) -> bool:
	if GameModeDef.rule_of(world.mode) != GameModeDef.CrouchRule.LOW_CATCH:
		return true
	if not is_low_this_tick(world, target):
		return true
	return is_low_this_tick(world, captor)

## Whether a body counts as crouched for a seizure resolved this tick (PT7-2).
##
## Seizures are resolved with the commands, before movement decides stances, so
## the stance alone is LAST tick's: a player who pressed crouch on the very tick
## a standing defender reached them was seized standing. Going down is always
## granted (MovementSystem._resolve_stance), so a body whose crouch counts this
## tick WILL be crouched when the tick ends: it counts now. The request is read
## from this tick's commands whatever their order in the batch, else the intent
## it already holds; a carrier's request does not count under LOW_CATCH
## (MovementSystem.wants_crouch). A body already crouched stays crouched for the
## rest of the tick even if it asked to stand: standing waits for movement and
## headroom.
static func is_low_this_tick(world: SimWorld, actor: SimEntity) -> bool:
	if actor.stance == SimEntity.Stance.CROUCHED:
		return true
	var intent: bool = actor.crouch_intent
	for command: SimCommand in world.commands_this_tick():
		var stance: StanceCommand = command as StanceCommand
		if stance != null and stance.actor_id == actor.id:
			intent = stance.wants_crouch
	if not intent:
		return false
	if GameModeDef.rule_of(world.mode) == GameModeDef.CrouchRule.LOW_CATCH and actor.is_carrying():
		return false
	return true

## What the one interact key (E) means for `actor_id` right now (PT10-3):
## `&"free"`, `&"seize"` or `&""`. The rule: standing in the pen that holds your
## team-mates with a held team-mate in rescue range, it frees; otherwise, on
## ground your team may seize on with an intruder there in capture range, it
## seizes; otherwise nothing. Free is tested first, so it wins if both were ever
## possible (today they cannot be: the pen is the other team's ground). Only the
## choice of verb: walls, stance and safe rooms are left to the command, which
## re-checks everything and may still refuse.
static func contextual_verb(world: SimWorld, actor_id: int) -> StringName:
	var me: SimEntity = world.get_entity(actor_id)
	if me == null or not me.is_actor() or me.is_captured:
		return &""
	var here: ZoneDef = world.zone_at(me.position)
	if here == null:
		return &""
	var jail: ZoneDef = _jail_for(world, me.team)
	var rescue: float = _release_range_squared(world)
	var may_seize: bool = _may_capture_on(here, me.team)
	var seize_possible: bool = false
	for entity_id: int in world.sorted_entity_ids():
		var other: SimEntity = world.entities[entity_id]
		if entity_id == actor_id or not other.is_actor():
			continue
		var gap: float = me.position.distance_squared_to(other.position)
		if other.team == me.team:
			if other.is_captured and jail != null and here.id == jail.id and gap <= rescue:
				return &"free"
		elif may_seize and not other.is_captured \
				and reach_gap_squared(world, me.position, other.position) <= _capture_range_squared(world):
			var there: ZoneDef = world.zone_at(other.position)
			if there != null and _may_capture_on(there, me.team):
				seize_possible = true
	return &"seize" if seize_possible else &""

## Where a team is entitled to seize intruders: ground its own team owns.
##
## Role.JAIL is excluded even when owned. Guards camping the holding pen would
## make rescue impossible by design, and the original drew exactly this line -
## its isOwnHome covered living room, bedroom and yard, never the basement.
static func _may_capture_on(zone: ZoneDef, team: StringName) -> bool:
	if not zone.is_owned_by(team):
		return false
	return zone.role != ZoneDef.Role.JAIL

## How far above an actor's position (its body sphere's centre, a body radius
## off the floor) the reach is tested: about chest height. Tested at the
## position itself, the line between a body on a stair tread and one on the
## floor grazes the tread's own edge.
const REACH_LIFT: float = 60.0

## The one reach rule for a seizure (PT10-4), for players, bots and the E key
## alike: within capture_range, and not through a wall. Static and public for
## the bot director, the input and the tests.
static func within_reach(world: SimWorld, captor_pos: Vector3, target_pos: Vector3) -> bool:
	if reach_gap_squared(world, captor_pos, target_pos) > _capture_range_squared(world):
		return false
	return not reach_blocked(world, captor_pos, target_pos)

## The squared distance a reach is measured over (PT10-4). Within
## TuningDef.capture_reach_up of each other's height it is FLAT (x/z): a raider
## standing on the yard table (top 120) is as near as the floor beside it, so a
## defender there can seize them. Further apart in height it is the 3D distance,
## as it always was. Stairs and steps fall under the flat rule too.
static func reach_gap_squared(world: SimWorld, from: Vector3, to: Vector3) -> float:
	var up: float = world.tuning.capture_reach_up if world.tuning != null else 0.0
	if absf(to.y - from.y) <= up:
		return Vector2(to.x - from.x, to.z - from.z).length_squared()
	return from.distance_squared_to(to)

## Is there a blocker between the two bodies at chest height? No collision
## authored (a rule rig) means nothing is in the way. Bodies at different
## heights are tested at the HIGHER one's chest, at each body's x/z (PT10-4):
## the top of the prop a raider stands on is then under the line, while walls
## (300) and the fence (230) still cut it. Equal heights: as before.
static func reach_blocked(world: SimWorld, from: Vector3, to: Vector3) -> bool:
	if world.collision == null:
		return false
	var chest: float = maxf(from.y, to.y) + REACH_LIFT
	return world.collision.blocks_segment(Vector3(from.x, chest, from.z), Vector3(to.x, chest, to.z))

func _seize(world: SimWorld, captor: SimEntity, target: SimEntity) -> void:
	# A held actor cannot keep hold of anything. Capture states only that the
	# grip was broken; where the carriable then goes belongs to the carry
	# system, which reads this event.
	if target.is_carrying():
		var carriable: SimEntity = world.get_entity(target.carrying_id)
		if carriable != null:
			carriable.carried_by = SimEntity.NO_ENTITY
			carriable.position = target.position
		world.emit(CaptureEvent.carriable_released(world.tick, target.id, target.carrying_id))
		target.carrying_id = SimEntity.NO_ENTITY

	target.is_captured = true
	# Computed BEFORE the tally is bumped, so a first capture serves the base
	# sentence and only a repeat costs more.
	target.capture_ticks_remaining = _capture_hold_ticks(world, target)
	target.captures_this_round += 1
	target.captured_on_tick = world.tick
	target.velocity = Vector3.ZERO
	# Protection does not survive being seized, so a released actor cannot walk
	# out still shielded by a grant it earned before capture.
	target.clear_safety()

	var jail: ZoneDef = _jail_for(world, target.team)
	if jail != null:
		target.position = _free_holding_spot(world, jail, target.id)
		target.zone_id = jail.id

	world.emit(CaptureEvent.captured(
		world.tick, target.id, captor.id, jail.id if jail != null else &""
	))

# ---- release ----

## Conditions from the original handle_rescue.
func _try_release(world: SimWorld, command: CaptureCommand) -> void:
	var rescuer: SimEntity = world.get_entity(command.actor_id)
	var target: SimEntity = world.get_entity(command.target_id)
	if rescuer == null or target == null:
		return
	if not rescuer.is_actor() or not target.is_actor():
		return
	# A held actor cannot free anyone, including itself.
	if rescuer.is_captured:
		return
	if rescuer.team != target.team:
		return
	if not target.is_captured:
		return

	# The rescuer must physically be in the pen holding their own team.
	var jail: ZoneDef = _jail_for(world, rescuer.team)
	if jail == null:
		return
	var rescuer_zone: ZoneDef = world.zone_at(rescuer.position)
	if rescuer_zone == null or rescuer_zone.id != jail.id:
		return
	if rescuer.position.distance_squared_to(target.position) > _release_range_squared(world):
		return

	_free(world, target, rescuer.id, CaptureEvent.REASON_RESCUE)

func _tick_captivity(world: SimWorld, entity: SimEntity) -> void:
	if not entity.is_captured:
		return
	# Seized this very tick. Commands resolve before per-tick updates, so
	# serving time now would shorten every sentence by one tick - a mode
	# authored for 2.0s would actually run 1.967s.
	if entity.captured_on_tick == world.tick:
		return
	if entity.capture_ticks_remaining <= 0:
		# Held with no clock left: an unlimited hold, released only by an ally.
		return
	entity.capture_ticks_remaining -= 1
	if entity.capture_ticks_remaining <= 0:
		entity.capture_ticks_remaining = 0
		_free(world, entity, SimEntity.NO_ENTITY, CaptureEvent.REASON_TIMEOUT)

func _free(world: SimWorld, target: SimEntity, agent_id: int, reason: StringName) -> void:
	target.is_captured = false
	target.capture_ticks_remaining = 0
	target.captured_on_tick = -1
	world.emit(CaptureEvent.released(world.tick, target.id, agent_id, reason))

# ---- safe rooms ----

## Maintains the two content-driven protection conditions.
##
## Protection is keyed to the zone the actor is standing in, so leaving and
## returning starts a fresh grant - a timed safe room is a repeatable tactic,
## not a once-per-round consumable.
func _tick_safety(world: SimWorld, entity: SimEntity) -> void:
	var zone: ZoneDef = _refresh_safety_grant(world, entity)
	if zone == null:
		return

	# Condition two: the clock. Untouched when the grant is unlimited.
	if entity.safe_ticks_remaining > 0:
		entity.safe_ticks_remaining -= 1
		if entity.safe_ticks_remaining == 0:
			world.emit(CaptureEvent.safety_lapsed(
				world.tick, entity.id, CaptureEvent.REASON_EXPIRED, zone.id
			))

## Brings an actor's grant in line with the room it is standing in, and
## applies the pickup condition. Advances no clock, so it is safe to call both
## from the per-tick update and from a capture attempt mid-tick.
##
## Returns the protecting zone, or null when this actor has none.
func _refresh_safety_grant(world: SimWorld, entity: SimEntity) -> ZoneDef:
	if entity.is_captured:
		entity.clear_safety()
		return null

	var zone: ZoneDef = world.zone_at(entity.position)
	if zone == null or not zone.grants_safety():
		entity.clear_safety()
		return null

	# A different room (or a re-entry) starts a fresh grant.
	if entity.safe_zone_id != zone.id:
		entity.safe_zone_id = zone.id
		entity.safe_forfeited = false
		entity.safe_ticks_remaining = (
			SimWorld.seconds_to_ticks(zone.safe_duration_seconds)
			if zone.safety_is_timed()
			else SimEntity.SAFE_UNLIMITED
		)

	# Condition one: the grab. Sticky for this visit - "ends on pickup" means
	# ended, not suspended, so dropping the loot does not restore the shield.
	if zone.safe_ends_on_pickup and entity.is_carrying() and not entity.safe_forfeited:
		entity.safe_forfeited = true
		world.emit(CaptureEvent.safety_lapsed(
			world.tick, entity.id, CaptureEvent.REASON_PICKUP, zone.id
		))

	return zone

# ---- content lookups ----

## The pen holding `team`'s captured members.
##
## Prefers the team's authored jail_zone, and otherwise finds the zone by ROLE:
## a holding pen that some other team owns. Neither path names a room, so the
## content is free to call it a basement, a van or a broom cupboard.
static func _jail_for(world: SimWorld, team: StringName) -> ZoneDef:
	var team_def: TeamDef = world.get_team(team)
	if team_def != null and team_def.jail_zone != &"":
		var authored: ZoneDef = world.get_zone(team_def.jail_zone)
		if authored != null:
			return authored
	for zone_id: StringName in world.zone_ids_in_resolution_order():
		var zone: ZoneDef = world.zones[zone_id]
		if zone.role == ZoneDef.Role.JAIL and zone.owner_team != team:
			return zone
	return null

## Ranges are compared SQUARED, against squared distances.
##
## Identical results, and it keeps the comparison inside the exactly
## representable subset (§6) - multiplication and comparison only, no sqrt.
## A range check has no reason to reach for a square root: the only thing it
## ever does with the distance is compare it.
static func _capture_range_squared(world: SimWorld) -> float:
	if world.tuning == null:
		return 0.0
	return world.tuning.capture_range * world.tuning.capture_range

static func _release_range_squared(world: SimWorld) -> float:
	if world.tuning == null:
		return 0.0
	return world.tuning.rescue_range * world.tuning.rescue_range

## Lockup length is a MODE property (a 3v3 may hold longer than a 2v2), with
## tuning as the fallback when no mode is installed.
##
## Grows with the number of times this actor has already been caught this round.
## Without that, the pen is a slow respawn and the cheapest strategy is to throw
## yourself at the vault until something sticks.
func _capture_hold_ticks(world: SimWorld, target: SimEntity) -> int:
	if world.mode != null:
		var repeat: float = (
			world.mode.capture_escalation_seconds * float(target.captures_this_round)
		)
		return SimWorld.seconds_to_ticks(world.mode.capture_seconds + repeat)
	if world.tuning != null:
		return SimWorld.seconds_to_ticks(world.tuning.capture_hold_seconds)
	return 0

## A squad at the largest size (4v4): the most prisoners one pen ever holds.
const MAX_HOLDING_SPOTS: int = 4

## Where a new prisoner goes (PT6-2): the lowest-numbered holding spot no
## other prisoner in this pen is standing on. Freed prisoners leave their spot
## empty and nobody shuffles up, so a body never jumps while it is held. A held
## body does not move, so the spot it holds is the one nearest its position
## (across the floor: a jailed player may still jump in place).
##
## Should the pen have fewer spots than prisoners, the spots are used again
## from the first rather than failing.
func _free_holding_spot(world: SimWorld, jail: ZoneDef, newcomer_id: int) -> Vector3:
	var spots: Array[Vector3] = holding_spots(world, jail)
	var held: Array[bool] = []
	held.resize(spots.size())
	held.fill(false)
	var prisoners: int = 0
	for entity_id: int in world.sorted_entity_ids():
		var entity: SimEntity = world.entities[entity_id]
		if entity_id == newcomer_id or not entity.is_actor() or not entity.is_captured:
			continue
		if not jail.contains_point(entity.position):
			continue
		prisoners += 1
		var nearest: int = -1
		var nearest_reach: float = INF
		for i: int in spots.size():
			var reach: float = Vector2(entity.position.x - spots[i].x,
				entity.position.z - spots[i].z).length_squared()
			if reach < nearest_reach:
				nearest = i
				nearest_reach = reach
		if nearest >= 0:
			held[nearest] = true
	for i: int in spots.size():
		if not held[i]:
			return spots[i]
	return spots[prisoners % spots.size()]

## The pen's holding spots, in the order they are handed out: up to
## MAX_HOLDING_SPOTS standing places on the pen's lowest floor, each at least
## TuningDef.jail_spot_spacing from every other. Taken greedily nearest the
## pen's middle first, ties broken toward the middle of the world (as in
## `_holding_spot`) and then by the side of the line to it, so the two houses'
## pens hand out mirrored spots in the same order.
##
## The first spot is exactly `_holding_spot`'s. Public for the tests; derived
## from static level data only, so every machine gets the same list.
##
## Cached per pen: the walkable surface has tens of thousands of stances, and
## scanning it for every spot on every seizure put 3v3 over its tick budget.
## One scan picks out the pen's own stances; the spots are chosen from those.
func holding_spots(world: SimWorld, jail: ZoneDef) -> Array[Vector3]:
	if _spots_surface != world.surface or _spots_tuning != world.tuning:
		_spots_cache.clear()
		_spots_surface = world.surface
		_spots_tuning = world.tuning
	if _spots_cache.has(jail.id):
		var kept: Array[Vector3] = []
		kept.assign(_spots_cache[jail.id])
		return kept
	var spots: Array[Vector3] = _choose_holding_spots(world, jail)
	_spots_cache[jail.id] = spots
	return spots

var _spots_cache: Dictionary[StringName, Array] = {}
var _spots_surface: WalkableSurface = null
var _spots_tuning: TuningDef = null

func _choose_holding_spots(world: SimWorld, jail: ZoneDef) -> Array[Vector3]:
	var pen: PackedInt32Array = _pen_nodes(world, jail)
	var first: Vector3 = _holding_spot(world, jail, pen)
	var spots: Array[Vector3] = [first]
	if pen.is_empty():
		return spots
	var spacing: float = world.tuning.jail_spot_spacing if world.tuning != null else 0.0
	if spacing <= 0.0:
		return spots
	var spacing_squared: float = spacing * spacing
	var centre: Vector3 = jail.bounds.get_center()
	var middle: Vector3 = world.collision.bounds.get_center() if world.collision != null \
		else Vector3.ZERO
	while spots.size() < MAX_HOLDING_SPOTS:
		var best: int = -1
		var best_reach: float = INF
		var best_middle: float = INF
		var best_turn: float = -INF
		for node: int in pen:
			var stance: Vector3 = world.surface.nodes[node]
			# The pen's floor: the height of the first spot, which is the lowest.
			if absf(stance.y - first.y) > 0.01:
				continue
			var reach: float = Vector2(stance.x - centre.x, stance.z - centre.z).length_squared()
			if reach > best_reach:
				continue
			var to_middle: float = Vector2(stance.x - middle.x, stance.z - middle.z).length_squared()
			if reach == best_reach and to_middle > best_middle:
				continue
			# Two places mirrored about the line from the pen to the world's
			# middle tie on both. Which side of that line a place is on survives
			# the half turn between the houses (both arms turn, so the cross
			# product keeps its sign); node index would not.
			var turn: float = (stance.x - centre.x) * (middle.z - centre.z) \
				- (stance.z - centre.z) * (middle.x - centre.x)
			if reach == best_reach and to_middle == best_middle and turn <= best_turn:
				continue
			var apart: bool = true
			for kept: Vector3 in spots:
				if Vector2(stance.x - kept.x, stance.z - kept.z).length_squared() < spacing_squared:
					apart = false
					break
			if not apart:
				continue
			best = node
			best_reach = reach
			best_middle = to_middle
			best_turn = turn
		if best < 0:
			break
		spots.append(world.surface.nodes[best])
	return spots

## Where in the pen the first prisoner is put: on the FLOOR of it.
##
## It used to be `jail.bounds.get_center()`, and a zone is a VOLUME - a room's
## centre is halfway up the room. A held actor does not fall, because being held
## is not a state you move in, so the prisoner simply hung in mid-air for the
## whole sentence. It looked exactly like a bug and it was one.
##
## Taken from the walkable surface, which is the thing that knows where the
## floor is - the same question spawn points already ask (§9: derive, never
## restate). The volume centre remains the fallback for a fixture with no
## surface built.
func _holding_spot(world: SimWorld, jail: ZoneDef, pen: PackedInt32Array) -> Vector3:
	var centre: Vector3 = jail.bounds.get_center()
	if pen.is_empty():
		return centre

	# The LOWEST standing place in the pen, nearest its middle. Not the nearest
	# standing place to the middle: the pen has a staircase across one end, and
	# asking for "somewhere to stand near the centre" put the prisoner half way
	# up it. Being held is a floor, not a place.
	#
	# A pen whose middle falls between stances has several equally near - four,
	# on this house. They break toward the MIDDLE OF THE WORLD, then by lower node
	# index. Index alone is world scan order, which put House B's prisoners on the
	# opposite corner of the middle from House A's (P0-5b, tools/twin_probe.gd);
	# nearness to the world's middle turns with the house, so twins agree.
	var middle: Vector3 = world.collision.bounds.get_center() if world.collision != null 		else Vector3.ZERO
	var best: int = -1
	var best_height: float = INF
	var best_reach: float = INF
	var best_middle: float = INF
	for node: int in pen:
		var stance: Vector3 = world.surface.nodes[node]
		var reach: float = Vector2(stance.x - centre.x, stance.z - centre.z).length_squared()
		var to_middle: float = Vector2(stance.x - middle.x, stance.z - middle.z).length_squared()
		if stance.y > best_height + 0.01:
			continue
		if absf(stance.y - best_height) <= 0.01:
			if reach > best_reach or (reach == best_reach and to_middle >= best_middle):
				continue
		best = node
		best_height = stance.y
		best_reach = reach
		best_middle = to_middle
	return world.surface.nodes[best] if best >= 0 else centre

## The surface's stances inside the pen, in node order: the one scan of the
## whole surface a pen ever costs.
func _pen_nodes(world: SimWorld, jail: ZoneDef) -> PackedInt32Array:
	var pen: PackedInt32Array = PackedInt32Array()
	if world.surface == null or world.surface.is_empty():
		return pen
	for node: int in world.surface.size():
		if jail.contains_point(world.surface.nodes[node]):
			pen.append(node)
	return pen
