class_name MovementSystem
extends SimSystem
## Turns travel intent into position, as an explicit state machine.
##
## The state machine is the point (§9): presentation READS SimEntity.
## motion_state to choose an animation and never decides it, and never infers
## it by differencing rendered positions either. Only this system writes it.
##
## Transitions, evaluated fresh every tick:
##
##   any    -> HELD     captured; inert until released
##   HELD   -> IDLE     released
##   *      -> IDLE     no intent, or intent below the deadzone
##   *      -> MOVING   intent, and somewhere to put the actor
##   *      -> BLOCKED  intent, but every axis is walled off
##
## Runs in Phase.MOVEMENT, so capture ranges and safe-room grants are judged
## on where actors ENDED the tick rather than where they started it. That
## ordering is declared, not left to the order someone registered systems in.

## Intent shorter than this counts as no intent. Stick drift and a
## near-stationary analog input should read as standing still, not as a
## permanent 0.01-speed creep.
const INTENT_DEADZONE: float = 0.05
const INTENT_DEADZONE_SQUARED: float = INTENT_DEADZONE * INTENT_DEADZONE

## Bisection steps used to find where a blocked move stops.
##
## Fixed rather than tolerance-driven, because a loop that runs until it is
## "close enough" runs a different number of times on different inputs, and
## the whole simulation is built on doing the same work every time.
const SWEEP_STEPS: int = 12

func phase() -> SimSystem.Phase:
	return SimSystem.Phase.MOVEMENT

func system_name() -> StringName:
	return &"MovementSystem"

func handles(kind: StringName) -> bool:
	return kind == MoveCommand.KIND_MOVE 		or kind == StanceCommand.KIND_STANCE 		or kind == JumpCommand.KIND_JUMP 		or kind == EmoteCommand.KIND_EMOTE

## Records intent only. Nothing moves until step(), so every actor in a tick
## is integrated against the same world rather than against whatever the
## actors ahead of it in the command list happened to do first.
func handle(world: SimWorld, command: SimCommand) -> void:
	var stance: StanceCommand = command as StanceCommand
	if stance != null:
		var who: SimEntity = world.get_entity(stance.actor_id)
		if who == null or not who.is_actor():
			return
		# Intent only. Whether the actor is ACTUALLY crouched is decided in
		# step(), where there is a world to ask about headroom.
		who.crouch_intent = stance.wants_crouch
		return

	if command.kind == JumpCommand.KIND_JUMP:
		var jumper: SimEntity = world.get_entity(command.actor_id)
		if jumper == null or not jumper.is_actor():
			return
		# Recorded, not acted on. Whether the jump HAPPENS is decided in step(),
		# where feet-on-the-ground can be asked about - and the flag is cleared
		# there too, so an unusable jump is dropped rather than queued up to
		# fire the moment the actor next lands.
		jumper.jump_intent = true
		return

	var emote: EmoteCommand = command as EmoteCommand
	if emote != null:
		var performer: SimEntity = world.get_entity(emote.actor_id)
		if performer != null and performer.is_actor() and emote_allowed(performer, emote.emote, world.tick):
			performer.emote_id = emote.emote
			performer.emote_tick = world.tick
		return

	var move: MoveCommand = command as MoveCommand
	if move == null:
		return
	var actor: SimEntity = world.get_entity(move.actor_id)
	if actor == null or not actor.is_actor():
		return
	# A held actor may keep sending intent - it simply does not get to use it.
	actor.move_intent = _clamp_intent(move.intent)

## Clamps to unit length, so an over-long vector buys no extra speed.
##
## The square root only happens on the over-long path. Legitimate input is
## already within the unit sphere, so the common case stays inside the exactly
## representable subset (§6) and the normalise is reserved for input that is
## either malicious or malformed.
func _clamp_intent(intent: Vector3) -> Vector3:
	if intent.length_squared() <= 1.0:
		return intent
	return intent.normalized()

## PT15-8: may `actor` start emote `which` on `tick`? A known id, not carrying,
## and at least EmoteCommand.COOLDOWN_TICKS since its last accepted emote (one
## refused does not restart the wait). Allowed in jail. A body that is moving
## may start one; the same tick's step cancels it (see `_settle_emote`).
static func emote_allowed(actor: SimEntity, which: int, tick: int) -> bool:
	if which < 1 or which > EmoteCommand.COUNT:
		return false
	if actor.carrying_id != SimEntity.NO_ENTITY:
		return false
	return actor.emote_tick < 0 or tick - actor.emote_tick >= EmoteCommand.COOLDOWN_TICKS

## PT15-8: ends a playing emote when its clip has run out, or the body moves
## (travel intent past the deadzone, in jail too), jumps, carries, or was seized
## after the emote began (one started in jail plays on). No rule reads the
## fields; this only keeps every machine agreeing on when presentation stops it.
func _settle_emote(world: SimWorld, actor: SimEntity) -> void:
	if actor.emote_id == SimEntity.NO_EMOTE:
		return
	var heading: Vector3 = Vector3(actor.move_intent.x, 0.0, actor.move_intent.z)
	var done: bool = world.tick - actor.emote_tick >= EmoteCommand.duration_of(actor.emote_id)
	if done or heading.length_squared() >= INTENT_DEADZONE_SQUARED or actor.jump_intent \
		or actor.carrying_id != SimEntity.NO_ENTITY \
		or (actor.is_captured and actor.emote_tick <= actor.captured_on_tick):
		actor.emote_id = SimEntity.NO_EMOTE

func step(world: SimWorld) -> void:
	for entity_id: int in world.sorted_entity_ids():
		var entity: SimEntity = world.entities[entity_id]
		if entity.is_actor():
			_advance(world, entity)

func _advance(world: SimWorld, actor: SimEntity) -> void:
	var previous_state: SimEntity.MotionState = actor.motion_state
	var previous_zone: StringName = actor.zone_id

	_settle_emote(world, actor)
	var next_state: SimEntity.MotionState = _resolve(world, actor)

	if next_state != previous_state:
		actor.motion_state = next_state
		world.emit(MovementEvent.motion_changed(world.tick, actor.id, previous_state, next_state))

	# Kept current here because this system is the one that moves actors, so
	# everything downstream can read the zone rather than re-resolving it.
	var zone: ZoneDef = world.zone_at(actor.position)
	actor.zone_id = zone.id if zone != null else &""
	if actor.zone_id != previous_zone:
		world.emit(MovementEvent.zone_changed(world.tick, actor.id, previous_zone, actor.zone_id))

## Runs one actor's transition and applies whatever displacement it earns.
## Bodies are solid to each other, resolved in ascending id order.
##
## Order matters and is the order everything else already uses: actors are
## advanced one at a time, so an actor meeting one that has already moved sees
## its NEW position and one that has not sees its old one. That is arbitrary but
## it is arbitrary in the same way on every machine, which is the only property
## required.
##
## A held actor neither blocks nor is blocked. Prisoners are all placed on the
## pen's single centre point, so making them solid would weld the whole pen into
## one lump and wall off the rescue they are waiting for.
##
## Tested at the DESTINATION rather than swept. Bodies move one at a time against
## the others' current positions, so passing through needs a SINGLE step of more
## than gap + diameter (over 80); the fastest step is a home-side walk's ~19.4
## a tick. Two runners close at about 39 a tick between them, which does not
## matter, and movement_system_test measures every head-on gap from 41 to 90
## (P4-4). A swept body-versus-body test would cost more than the case is worth.
## Revisit if a single step ever nears a body's width.
##
## Sideways moves meet a body as a cylinder of its drawn height, vertical moves
## as a sphere: see `_body_in_way`.
func _blocked_by_actor(
	world: SimWorld,
	mover: SimEntity,
	from: Vector3,
	to: Vector3
) -> bool:
	return _blocking_actor(world, mover, from, to) != null

## The first body in the way, or null. Same rule as above; the caller needs to
## know WHICH one so it can slide around it rather than merely stop.
func _blocking_actor(
	world: SimWorld,
	mover: SimEntity,
	from: Vector3,
	to: Vector3
) -> SimEntity:
	if world.tuning == null or mover.is_captured:
		return null
	var span: float = world.tuning.actor_radius * 2.0
	if span <= 0.0:
		return null
	var span_squared: float = span * span
	var sideways: bool = to.x != from.x or to.z != from.z

	for entity_id: int in world.sorted_entity_ids():
		var other: SimEntity = world.entities[entity_id]
		if entity_id == mover.id or not other.is_actor() or other.is_captured:
			continue
		if sideways:
			if _body_in_way(world, mover, other, from, to, span_squared):
				return other
			continue
		var closing: float = to.distance_squared_to(other.position)
		if closing >= span_squared:
			continue
		# Already overlapping: allow anything that opens the gap. Without this a
		# pair nudged together by a spawn, a round reset or a release would be
		# stuck against each other for the rest of the round - the same trap
		# WorldCollisionDef avoids for geometry.
		if from.distance_squared_to(other.position) < span_squared \
			and closing > from.distance_squared_to(other.position):
			continue
		return other
	return null

## A move with a sideways part meets `other` as an upright CYLINDER: blocked when
## the two are closer than two radii on the floor plan AND the bodies a player
## sees (feet to head) overlap in height. The sphere let a running jump sail
## through the chest of a standing body, because two 40-tall marbles miss each
## other once one has risen 40 (P4-4). Feet above the other's head pass, which is
## jumping over someone, not through them.
##
## Purely vertical moves (falling, the jump's rise, step-up lift and settle) keep
## the sphere in `_blocking_actor`: a cylinder there would stand a falling body
## on top of a head, a 180-high ledge the threshold set never allows.
##
## Already overlapping (a fall onto someone, a spawn): anything that opens the
## floor-plan gap is allowed, as for the sphere.
func _body_in_way(
	world: SimWorld,
	mover: SimEntity,
	other: SimEntity,
	from: Vector3,
	to: Vector3,
	span_squared: float
) -> bool:
	var closing: float = _flat_distance_squared(to, other.position)
	if closing >= span_squared:
		return false
	if not _heights_overlap(world, mover, to, other):
		return false
	var opening: float = _flat_distance_squared(from, other.position)
	if opening < span_squared and _heights_overlap(world, mover, from, other) and closing > opening:
		return false
	return true

static func _flat_distance_squared(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return dx * dx + dz * dz

## Do the drawn bodies overlap in height, with the mover's centre at `at`?
## Feet are one (stance) radius under the centre; a standing body is
## actor_height tall and a crouched one crouch_gap, the opening it fits under.
func _heights_overlap(world: SimWorld, mover: SimEntity, at: Vector3, other: SimEntity) -> bool:
	var mover_feet: float = at.y - _radius_for(world, mover)
	var other_feet: float = other.position.y - _radius_for(world, other)
	return mover_feet < other_feet + _drawn_height(world, other) \
		and other_feet < mover_feet + _drawn_height(world, mover)

func _drawn_height(world: SimWorld, body: SimEntity) -> float:
	if body.stance == SimEntity.Stance.CROUCHED:
		return world.tuning.crouch_gap
	return world.tuning.actor_height

func _resolve(world: SimWorld, actor: SimEntity) -> SimEntity.MotionState:
	if actor.is_captured:
		actor.velocity = Vector3.ZERO
		actor.stance = SimEntity.Stance.STANDING
		# A jump asked for in jail is spent here, never kept: left set, it fired
		# by itself on the tick of release. Counted instead, so every machine
		# agrees that a jailed body hopped in place (presentation only; D9).
		if actor.jump_intent:
			actor.jump_intent = false
			actor.held_jumps = (actor.held_jumps + 1) % 256
		return SimEntity.MotionState.HELD
	actor.held_jumps = 0

	_resolve_stance(world, actor)
	_resolve_jump(world, actor)

	# Travel intent is horizontal. Height is gravity's business, so an actor
	# cannot fly by aiming upward.
	var heading: Vector3 = Vector3(actor.move_intent.x, 0.0, actor.move_intent.z)
	var state: SimEntity.MotionState = SimEntity.MotionState.IDLE
	var travelling: bool = heading.length_squared() >= INTENT_DEADZONE_SQUARED

	if travelling:
		var speed: float = _speed_for(world, actor)
		actor.velocity.x = heading.x * speed
		actor.velocity.z = heading.z * speed
		var moved: bool = _apply_displacement(world, actor, heading * speed * SimWorld.SECONDS_PER_TICK)
		# Wanted to move and could not: distinct from standing still, and
		# presentation wants to show it differently.
		state = SimEntity.MotionState.MOVING if moved else SimEntity.MotionState.BLOCKED
		if not moved:
			actor.velocity.x = 0.0
			actor.velocity.z = 0.0
	else:
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0

	_apply_gravity(world, actor)

	# AIRBORNE outranks the horizontal states, and is decided AFTER gravity
	# because that is the only thing that knows whether the body found ground.
	# A player walking off a balcony is airborne without ever pressing jump, and
	# a jumping player is airborne while still steering - so this is a property
	# of where the body is, not of which button was pressed.
	#
	# BLOCKED survives it: pushing into a wall in mid-air is still the state
	# presentation needs to show, and it is the more specific of the two.
	if not actor.is_grounded and state != SimEntity.MotionState.BLOCKED:
		return SimEntity.MotionState.AIRBORNE
	return state

## Falls, and lands. See WORLD_AUTHORING.md §5.
##
## A minimal kinematic controller, not a physics engine and not a
## contradiction of §6: physics stays out of the rules, but standing on a
## floor IS a rule. Floors are ordinary blockers, so nothing here knows what a
## floor is - only that something solid stopped the fall.
func _apply_gravity(world: SimWorld, actor: SimEntity) -> void:
	var gravity: float = world.tuning.gravity if world.tuning != null else 0.0
	if gravity <= 0.0:
		# No gravity authored: a fixture testing horizontal rules. Everything
		# counts as standing, so nothing reads as permanently airborne.
		actor.velocity.y = 0.0
		actor.is_grounded = true
		return

	var terminal: float = world.tuning.terminal_fall_speed
	actor.velocity.y = maxf(actor.velocity.y - gravity * SimWorld.SECONDS_PER_TICK, -terminal)

	var fall: Vector3 = Vector3(0.0, actor.velocity.y * SimWorld.SECONDS_PER_TICK, 0.0)
	var landed: Vector3 = _sweep(world, actor, actor.position, fall)
	var stopped_short: bool = not landed.is_equal_approx(actor.position + fall)
	actor.position = landed

	# Only a fall that was cut short means ground underfoot. A rise that was
	# cut short is a ceiling, and leaves the actor airborne.
	if stopped_short and actor.velocity.y <= 0.0:
		actor.velocity.y = 0.0
		actor.is_grounded = true
	else:
		actor.is_grounded = false

## The furthest point along `delta` the actor may legally reach.
##
## Bisection rather than an exact solve: it works against whatever
## _can_traverse decides, so ground resolution stays correct when traversal
## grows locked doors or one-way edges (§9) without knowing about any of it.
func _sweep(world: SimWorld, mover: SimEntity, from: Vector3, delta: Vector3) -> Vector3:
	if delta == Vector3.ZERO:
		return from
	if _can_traverse(world, mover, from, from + delta):
		return from + delta
	var reachable: float = 0.0
	var blocked: float = 1.0
	for i: int in SWEEP_STEPS:
		var middle: float = (reachable + blocked) * 0.5
		if _can_traverse(world, mover, from, from + delta * middle):
			reachable = middle
		else:
			blocked = middle
	return from + delta * reachable

## Content decides pace. A laden actor is slower, which is the entire tension
## of carrying something valuable across open ground.
##
## Crouching and carrying MULTIPLY rather than taking the lower of the two. A
## player crawling through a hatch with the cash is doing two slow things at
## once and should feel it; picking the cheaper of the two penalties would make
## the second one free.
func _speed_for(world: SimWorld, actor: SimEntity) -> float:
	if world.tuning == null:
		return 0.0
	var speed: float = world.tuning.move_speed
	if actor.is_carrying():
		speed *= world.tuning.carry_speed_scale
	if actor.stance == SimEntity.Stance.CROUCHED:
		speed *= world.tuning.crouch_speed_scale
	# Defenders move faster at home (P4-8): the zone under the actor is its own
	# team's (house, yard on its side of the fence). Multiplies with the rest.
	var here: ZoneDef = world.zone_at(actor.position)
	if here != null and here.is_owned_by(actor.team):
		speed *= world.tuning.home_speed_scale
	return speed

## The collision radius this body presents right now.
##
## THE BODY IS A SPHERE, and that is the constraint this whole verb is built
## around. WorldCollisionDef grows blockers by one radius and tests a POINT -
## there is no height anywhere in the collision model, so "the same body, but
## shorter" is not something the predicate can express. A crouched actor is
## therefore a SMALLER actor: one radius, reduced.
##
## Which is the correct reading rather than a workaround. The radius is already
## documented as doubling for the body's half-height, so shrinking it lowers the
## body's top by exactly the amount it lowers the body's sides - and a gap that
## admits the smaller sphere is precisely a gap the standing sphere does not
## fit through. What it does NOT model is a crouched body being narrower than it
## is short; that costs a second axis in the collision def, and nothing in the
## house needs it yet (WORLD_AUTHORING §12 sizes crouch gaps by height alone).
func _radius_for(world: SimWorld, actor: SimEntity) -> float:
	if world.tuning == null:
		return 0.0
	var radius: float = world.tuning.actor_radius
	if actor != null and actor.stance == SimEntity.Stance.CROUCHED:
		return radius * _crouch_radius_scale(world)
	return radius

## Crouched radius as a fraction of standing.
##
## THE COLLISION BODY IS A SPHERE OF `actor_radius`, WITH NO HEIGHT. That is
## the fact this whole verb has to be built around, and it is worth stating
## plainly because it makes the obvious derivation wrong: crouch_gap (130) and
## the visual body height (180) describe a capsule the simulation does not
## have. A standing body here is 40 units tall, top to bottom - so a "130 clear
## opening" admits it standing, and sizing a crawl space to §12's number would
## produce a tunnel everybody walks through upright.
##
## So the ratio is authored against what collision actually is. Halving the
## radius halves the body's height AND its width, which is the shape a sphere
## can express - and it is enough to make a gap that admits one and refuses the
## other, which is the only property the verb needs.
##
## The cost of the sphere model is that a crouched body is also NARROWER, so it
## fits through a slot too tight to walk. Nothing in the house is built to
## exploit that, and a proper capsule with separate height and radius is the
## real fix if it ever matters (WORLD_AUTHORING §12's numbers assume one).
const CROUCH_RADIUS_SCALE: float = 0.5

func _crouch_radius_scale(_world: SimWorld) -> float:
	return CROUCH_RADIUS_SCALE

## Moves as far as the world allows, sliding along whatever it cannot pass.
##
## The whole step is tried first; failing that, each axis is tried alone, in a
## fixed X, Y, Z order. Sliding is why an actor pressing diagonally into a wall
## beside a doorway slips through the gap instead of sticking to the wall - the
## 1:1 port did the same thing, and it was the difference between doorways
## feeling generous and feeling broken (WORLD_AUTHORING.md §4 keeps it).
func _apply_displacement(world: SimWorld, actor: SimEntity, delta: Vector3) -> bool:
	if delta == Vector3.ZERO:
		return false

	if _can_traverse(world, actor, actor.position, actor.position + delta):
		actor.position += delta
		return true

	# Another body in the way: go AROUND it rather than stopping dead.
	#
	# The axis-aligned fallback below is useless here. Two actors crossing the
	# yard meet with the contact normal along their direction of travel, so the
	# only axis that would help carries almost none of their movement: they
	# shuffle, re-approach, and shuffle again. Left like that the pair simply
	# stops - a bot match went from twelve pick-ups to zero, both of them stalled
	# in open ground within sight of each other.
	var blocker: SimEntity = _blocking_actor(world, actor, actor.position, actor.position + delta)
	if blocker != null and _slide_past(world, actor, blocker, delta):
		return true

	# Blocked head-on: try stepping over it. A sill or a stair tread should
	# not need a jump - possibly a verb this game never has - and gravity
	# settles the actor back down onto whatever it climbed.
	if _try_step_up(world, actor, delta):
		return true

	var moved: bool = false
	for axis: int in 3:
		var single_axis: Vector3 = Vector3.ZERO
		single_axis[axis] = delta[axis]
		if single_axis == Vector3.ZERO:
			continue
		if _can_traverse(world, actor, actor.position, actor.position + single_axis):
			actor.position += single_axis
			moved = true
		elif axis != 1 and _try_step_up(world, actor, single_axis):
			# The slide gets the step too. A body flush against a stair's side
			# wall and leaning a hair into it has its whole move refused by the
			# wall, flat and lifted alike, and the part along the wall refused by
			# the riser: without this it stands on the tread for good (P3-3e: one
			# bot, 650 s, intent 0.000008 into the wall).
			moved = true
	return moved

## Whether the actor's crouch request counts this tick (PT6-5). Under the
## LOW_CATCH crouch rule a body carrying cash may not crouch: its request reads
## as "stand", so one already crouched (it picked the cash up crouched, or under
## a counter) stands by the ordinary headroom rule below - as soon as there is
## room, never up into a ceiling. Under SNEAK the request is the answer.
static func wants_crouch(mode: GameModeDef, actor: SimEntity) -> bool:
	if not actor.crouch_intent:
		return false
	if GameModeDef.rule_of(mode) == GameModeDef.CrouchRule.LOW_CATCH and actor.is_carrying():
		return false
	return true

## Decides whether the actor is crouched this tick.
##
## Two separate questions, and conflating them is the bug this is shaped to
## avoid. Going DOWN is always allowed: there is nothing to check, because a
## smaller body fits wherever the larger one did. Coming UP is not, because the
## thing the actor crouched to get under is still overhead - so standing is
## granted only when the standing body actually fits where it is.
##
## That asymmetry is the entire feel of the verb. Release the key under a
## counter and nothing happens until you have crawled out, which is what makes
## a crawl space a commitment rather than a corridor.
func _resolve_stance(world: SimWorld, actor: SimEntity) -> void:
	if wants_crouch(world.mode, actor):
		if actor.stance != SimEntity.Stance.CROUCHED:
			# Feet stay where they are and the centre drops, mirroring the way
			# standing raises it. Without this the body would keep a standing
			# body's centre height while claiming a crouched radius, and would
			# hover half a radius off the floor until gravity caught up.
			var standing: float = world.tuning.actor_radius if world.tuning != null else 0.0
			var feet: float = actor.position.y - standing
			actor.position.y = feet + standing * CROUCH_RADIUS_SCALE
		actor.stance = SimEntity.Stance.CROUCHED
		return
	if actor.stance != SimEntity.Stance.CROUCHED:
		return
	# Wants up. Only if there is HEADROOM - which is a question about the space
	# above the body, not about the space it currently occupies.
	#
	# Testing the standing body where it stands does not work, and the reason is
	# worth writing down: a crouched body rests with its centre half a radius
	# above the floor, so re-testing that same centre at full radius asks
	# whether a standing body could stand with its middle at ankle height. It
	# could not - the floor is in the way - and the actor would be unable to
	# stand up anywhere at all, including open ground.
	#
	# So the test is the position the body would MOVE TO: feet stay put, centre
	# rises to one standing radius above them. Standing up is a small upward
	# move, and asking whether that move is legal is exactly _can_traverse's
	# job.
	if world.collision == null or world.tuning == null:
		actor.stance = SimEntity.Stance.STANDING
		return
	var standing: float = world.tuning.actor_radius
	var feet: float = actor.position.y - standing * CROUCH_RADIUS_SCALE
	var upright: Vector3 = Vector3(actor.position.x, feet + standing, actor.position.z)
	var spot: Vector3 = stand_up_spot(world.collision, actor.position, upright, standing,
		standing * CROUCH_RADIUS_SCALE)
	if spot.is_finite():
		actor.stance = SimEntity.Stance.STANDING
		actor.position = spot

## Where a crouched body at `low` stands up to, or a non-finite vector when it
## cannot (PT10-1). `upright` is the standing centre straight above its feet.
##
## HEADROOM IS ONLY WHAT IS ABOVE THE BODY. A crouched body is half as wide, so it
## can rest closer to a wall or a fence post than a standing one: at full radius
## it is already inside that wall, and straight up is "sliding along at the same
## depth", which blocks_segment refuses. Asked that way, a player who crouched
## against the boundary fence stayed low until they backed away. So:
##   1. Straight up, when it fits (the old rule, unchanged in the open).
##   2. Otherwise, if the column above the CROUCHED body is clear (nothing
##      overhead: a counter or a ceiling keeps it down, as before), the refusal
##      came from something beside it: stand at the upright spot pushed out
##      sideways by at most standing - crouched radius per axis, first along the
##      push out of whatever it overlaps, then +x, -x, +z, -z. The first spot that
##      fits wins; none fits, it stays crouched. Fixed order, no randomness.
## A spot fits when the shell holds it and rising there from the floor crosses
## nothing (which also refuses a spot inside a wall or under a ceiling).
static func stand_up_spot(collision: WorldCollisionDef, low: Vector3, upright: Vector3,
		standing: float, crouched: float) -> Vector3:
	if collision.contains(upright, standing) and not collision.blocks_segment(low, upright, standing):
		return upright
	if collision.blocks_segment(low, upright, crouched):
		return Vector3.INF
	var push: float = standing - crouched
	var tries: Array[Vector3] = [_push_out(collision, upright, standing, push),
		Vector3(push, 0.0, 0.0), Vector3(-push, 0.0, 0.0), Vector3(0.0, 0.0, push), Vector3(0.0, 0.0, -push)]
	for shift: Vector3 in tries:
		if shift == Vector3.ZERO:
			continue
		var at: Vector3 = upright + shift
		if collision.contains(at, standing) \
				and not collision.blocks_segment(Vector3(at.x, low.y, at.z), at, standing):
			return at
	return Vector3.INF

## The sideways move that takes a standing sphere at `point` out of every blocker
## it is inside on a horizontal face, each axis clamped to `limit`; zero when it
## is inside none that way (a floor, which it leaves by rising, does not count).
static func _push_out(collision: WorldCollisionDef, point: Vector3, radius: float,
		limit: float) -> Vector3:
	var out: Vector3 = Vector3.ZERO
	for blocker: AABB in collision.blockers:
		var solid: AABB = blocker.grow(radius)
		var depth: float = WorldCollisionDef.penetration_depth(point, solid)
		if depth <= 0.0:
			continue
		var ups: Array[float] = [point.y - solid.position.y, solid.end.y - point.y]
		if minf(ups[0], ups[1]) <= depth:
			continue # left by rising or falling: a floor or a lid
		var sides: Array[float] = [point.x - solid.position.x, solid.end.x - point.x,
			point.z - solid.position.z, solid.end.z - point.z]
		var nearest: int = 0
		for i: int in range(1, 4):
			if sides[i] < sides[nearest]:
				nearest = i
		# A hundredth past the face, so the spot is not a float hair inside it.
		var move: float = sides[nearest] + 0.01
		match nearest:
			0: out.x = minf(out.x, -move)
			1: out.x = maxf(out.x, move)
			2: out.z = minf(out.z, -move)
			_: out.z = maxf(out.z, move)
	return Vector3(clampf(out.x, -limit, limit), 0.0, clampf(out.z, -limit, limit))

## Spends a jump request, if the actor is in a position to use one.
##
## WORLD_AUTHORING §5: "jump as an impulse". One shove at takeoff and the
## gravity integrator already in this file does everything after - no airborne
## accumulator, no hold-to-rise, nothing that needs a second integrator to stay
## in sync across two machines.
##
## The request is cleared whether or not it is granted. A jump pressed in
## mid-air is DROPPED, not remembered: queuing it would fire the moment the
## actor next touched down, which reads as the body jumping by itself a second
## after you asked.
##
## Crouched actors stand up first, and jump next tick if the button is still
## down. Springing from a crouch is a different verb with its own feel, and
## quietly granting it here would be that verb arriving by accident.
func _resolve_jump(world: SimWorld, actor: SimEntity) -> void:
	if not actor.jump_intent:
		return
	actor.jump_intent = false
	if not actor.is_grounded or actor.stance != SimEntity.Stance.STANDING:
		return
	if world.tuning == null or world.tuning.gravity <= 0.0:
		return # no gravity authored: a fixture, where jumping means nothing
	var speed: float = world.tuning.jump_speed
	if speed <= 0.0:
		return
	# CAPPED BY THE CEILING, and by the height of the body a player actually
	# sees rather than the sphere the rules collide with.
	#
	# Those are 180 and 40 units, and the gap is the whole bug: a 40-tall
	# sphere has headroom under a ceiling that a 180-tall character does not,
	# so an uncapped jump sent the visible body through the floor above while
	# every collision check reported clear. Reported from the chair as "the
	# jump makes the character go through the ceiling", and invisible to any
	# probe that measured the collider.
	#
	# The fix is a smaller impulse, not a blocked one. A jump refused outright
	# under a low ceiling is a control that silently stops working in half the
	# house; a jump that goes as high as the room allows still reads as a jump.
	actor.velocity.y = minf(speed, _jump_speed_under_ceiling(world, actor, speed))
	# Off the ground THIS tick, not next: gravity runs after this and would
	# otherwise see a grounded actor and cancel the impulse it was just given.
	actor.is_grounded = false

## The fastest an actor may leave the ground here without its head hitting
## something.
##
## Finds the ceiling by sweeping the BODY upward - the same _sweep every other
## movement uses, so it sees exactly the geometry the rules do, including any
## future one-way or locked traversal. What it measures is where the sphere
## stops; the head is actor_height above the feet rather than one radius, so
## the room available to rise is that ceiling minus the standing head.
##
## Returns `wanted` untouched when the sweep hits nothing, which is the common
## case outdoors and under a normal storey.
func _jump_speed_under_ceiling(world: SimWorld, actor: SimEntity, wanted: float) -> float:
	var gravity: float = world.tuning.gravity
	var peak: float = (wanted * wanted) / (2.0 * gravity)
	var radius: float = world.tuning.actor_radius
	var feet: float = actor.position.y - radius

	# Only look as far as the jump could actually reach. A sweep beyond that
	# would find ceilings this jump was never going to trouble.
	var probe: float = peak + world.tuning.actor_height
	var top: Vector3 = _sweep(world, actor, actor.position, Vector3(0.0, probe, 0.0))
	var blocked_at: float = top.y + radius
	if blocked_at >= actor.position.y + probe - 0.001:
		return wanted # open sky, or at least nothing within reach

	var room: float = world.tuning.headroom(blocked_at - feet)
	if room <= 0.0:
		return 0.0 # standing in a gap no taller than the body: no jump at all
	return sqrt(2.0 * gravity * room)

## Does the HEAD of an airborne body hit something on this sideways move (PT9-2)?
##
## The jump is capped once, at takeoff, by the ceiling straight above the feet
## (`_jump_speed_under_ceiling`). A body that jumps beside a doorway and drifts
## under the header in mid-air had no ceiling above its takeoff point, so its
## drawn head (actor_height tall, the sphere only 2 radii) went into the wall
## above the door. So while airborne a sideways move also sweeps a second sphere
## of the same radius at the top of the drawn body; the bisection in `_sweep` /
## the axis fallback then stop the body at the header's face like a wall, and it
## passes under once it has come down. The rise is checked the same way: a body
## that slipped under the header with its head just below it would otherwise
## keep rising into it (gravity's sweep then stops it like any ceiling).
##
## Airborne only. Grounded bodies stand under every header (≥ 210 > 180,
## WORLD_AUTHORING §12), so the check would cost grounded movement and change
## nothing; the takeoff cap runs while still grounded and does its own sum.
func _head_blocked(world: SimWorld, mover: SimEntity, from: Vector3, to: Vector3,
		radius: float) -> bool:
	if mover.is_grounded or world.tuning == null:
		return false
	# Falling only lowers the head. A rise IS checked: a body that drifted under
	# the header while its head was still below it keeps rising after it.
	if to.x == from.x and to.z == from.z and to.y <= from.y:
		return false
	# Feet are one radius below the centre; the head sphere's centre one radius
	# below the top of the drawn body.
	var lift: float = _drawn_height(world, mover) - 2.0 * radius
	if lift <= 0.0:
		return false
	var up: Vector3 = Vector3(0.0, lift, 0.0)
	# A head ALREADY inside something is left alone: the rule stops a head going
	# in, never traps one. An escape-window drop (D7) leaves the window with the
	# drawn head in the wall above the opening (windows are shorter than 180);
	# blocks_segment's escape rule would refuse every sideways move at that depth
	# and drop the body straight down the wall. A zero-length segment answers
	# "is this point inside a grown blocker".
	if world.collision.blocks_segment(from + up, from + up, radius):
		return false
	return world.collision.blocks_segment(from + up, to + up, radius)

## Lifts by the step-up allowance, moves across, and settles back down.
##
## Three phases, all swept. The lift must itself be clear, or an actor under a
## low ceiling would climb into it; and the settle is what makes the allowance
## a MAXIMUM rather than a fixed hop. Without it an actor clears a 5-high sill
## by rising the full 30, then drifts forward while gravity brings it back -
## sailing over the step entirely and landing beyond it.
func _try_step_up(world: SimWorld, actor: SimEntity, delta: Vector3) -> bool:
	var rise: float = world.tuning.step_up_height if world.tuning != null else 0.0
	if rise <= 0.0:
		return false
	# You step over a sill, not over a person. Without this an actor blocked by
	# another simply climbs it: the lift clears the other body, the crossing is
	# unobstructed at head height, and it comes down on the far side having
	# walked straight through somebody.
	if _blocked_by_actor(world, actor, actor.position, actor.position + delta):
		return false
	var raised: Vector3 = actor.position + Vector3(0.0, rise, 0.0)
	if not _can_traverse(world, actor, actor.position, raised):
		return false
	if not _can_traverse(world, actor, raised, raised + delta):
		return false
	# Come back down onto whatever was climbed, in the same tick, so the actor
	# is never left hovering above a sill it merely stepped over.
	actor.position = _sweep(world, actor, raised + delta, Vector3(0.0, -rise, 0.0))
	return true

## Moves along the part of `delta` that does not push into `blocker`.
##
## The tangent to the contact, which is what lets two bodies brush past each
## other instead of arguing. A perfectly head-on approach has no tangent at all,
## so that case steps ASIDE, and which side is decided by entity id: the two
## actors involved always pick opposite ways, so they pass rather than mirroring
## each other into a fresh deadlock. Arbitrary, but arbitrary identically on
## every machine, which is the only property required.
func _slide_past(
	world: SimWorld,
	actor: SimEntity,
	blocker: SimEntity,
	delta: Vector3
) -> bool:
	var away: Vector3 = actor.position - blocker.position
	away.y = 0.0
	var tangent: Vector3 = Vector3.ZERO
	if away.length_squared() > 0.0:
		var normal: Vector3 = away.normalized()
		tangent = delta - normal * delta.dot(normal)

	if tangent.length_squared() <= INTENT_DEADZONE_SQUARED:
		var sidestep: Vector3 = Vector3(delta.z, 0.0, -delta.x)
		tangent = sidestep if actor.id < blocker.id else -sidestep
	if tangent.length_squared() <= 0.0:
		return false

	if _can_traverse(world, actor, actor.position, actor.position + tangent):
		actor.position += tangent
		return true
	return false

## May an actor travel from `from` to `to` this tick?
##
## Two independent questions, per WORLD_AUTHORING.md §2: the destination must
## be inside the world shell, and the path must not cross anything solid. The
## path test is swept rather than sampled at the endpoint (§4), so a fast
## actor cannot step over a thin wall.
##
## Zones are deliberately NOT consulted. They answer "what rules apply here",
## not "can I be here" - that was the conflation the retired placeholder was
## built on, and it made every shared zone face a walkable doorway.
func _can_traverse(world: SimWorld, mover: SimEntity, from: Vector3, to: Vector3) -> bool:
	if world.collision != null:
		var radius: float = _radius_for(world, mover)
		if not world.collision.contains(to, radius):
			return false
		if world.collision.blocks_segment(from, to, radius):
			return false
		if _head_blocked(world, mover, from, to, radius):
			return false
	# Other bodies, last: geometry is the cheaper test and rules out most moves
	# before anyone has to be walked.
	return not _blocked_by_actor(world, mover, from, to)
