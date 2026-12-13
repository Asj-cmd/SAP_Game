extends SceneTree
## Rule regressions for MovementSystem. See godot/CLAUDE.md - sim/ only, and
## only logic containing a decision: the state-machine transitions, speed
## selection, intent clamping, and containment/sliding.
##
##   godot --headless --path godot --script res://tests/movement_system_test.gd

const TICKS_PER_SECOND: int = 30
const MOVE_SPEED: float = 300.0
const CARRY_SCALE: float = 0.5

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== MovementSystem rules ===")
	_test_state_machine()
	_test_speed_and_intent()
	_test_containment_and_sliding()
	_test_collision_content()
	_test_overlap_recovery()
	_test_kinematic_ground()
	_test_zone_tracking()
	_test_actors_are_solid()
	_test_stance()
	_test_jump()
	_test_emote()
	_test_door_header()
	_test_home_speed()
	_test_held_actor()
	_test_bodies_like_walls()
	_test_stand_up_beside()
	_test_every_slot_crouches()

	print("\n%d passed, %d failed" % [_passed, _failed])
	if _failed > 0:
		print("\nFAILURES:")
		for failure: String in _failures:
			print("  - %s" % failure)
	quit(1 if _failed > 0 else 0)

func _check(case_name: String, actual: Variant, expected: Variant) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		_failures.append("%s: expected %s, got %s" % [case_name, expected, actual])

func _close(case_name: String, actual: float, expected: float, tolerance: float = 0.001) -> void:
	if absf(actual - expected) <= tolerance:
		_passed += 1
	else:
		_failed += 1
		_failures.append("%s: expected ~%f, got %f" % [case_name, expected, actual])

# ---- world ----

## The two-room box from WORLD_AUTHORING.md §8: a 200x100x100 shell split by a
## 4-thick wall at x=98..102 with one doorway at z=40..60.
##
## Zones still cover the space, but they no longer decide passability - that is
## the conflation the retired placeholder was built on. Solidity comes from
## WorldCollisionDef alone, so an actor crosses at the doorway and nowhere else.
func _collision(radius_source: TuningDef) -> WorldCollisionDef:
	var collision: WorldCollisionDef = WorldCollisionDef.new()
	collision.is_fixture = true # a rig, not a level
	collision.bounds = AABB(Vector3(0, 0, 0), Vector3(200, 100, 100))
	collision.blockers = [
		AABB(Vector3(98, 0, 0), Vector3(4, 100, 40)),
		AABB(Vector3(98, 0, 60), Vector3(4, 100, 40)),
	]
	return collision

func _build_world(actor_radius: float = 0.0) -> SimWorld:
	var room_a: ZoneDef = ZoneDef.new()
	room_a.id = &"room_a"
	room_a.role = ZoneDef.Role.NEUTRAL
	room_a.bounds = AABB(Vector3(0, 0, 0), Vector3(100, 100, 100))

	var room_b: ZoneDef = ZoneDef.new()
	room_b.id = &"room_b"
	room_b.role = ZoneDef.Role.NEUTRAL
	room_b.bounds = AABB(Vector3(100, 0, 0), Vector3(100, 100, 100))

	var tuning: TuningDef = TuningDef.new()
	tuning.move_speed = MOVE_SPEED
	tuning.carry_speed_scale = CARRY_SCALE
	tuning.actor_radius = actor_radius
	# Horizontal rules only: gravity is exercised by _test_kinematic_ground.
	tuning.gravity = 0.0

	var world: SimWorld = SimWorld.new(1)
	world.configure(GameModeDef.new(), tuning, [room_a, room_b], [], _collision(tuning))
	world.add_system(MovementSystem.new())
	# These suites exercise in-round rules, which only run in the live phase.
	world.match_phase = SimWorld.MatchPhase.PLAYING
	return world

func _add_actor(world: SimWorld, at: Vector3) -> SimEntity:
	var actor: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.ACTOR)
	actor.position = at
	return world.add_entity(actor)

func _step(world: SimWorld, commands: Array[SimCommand] = []) -> Array[SimEvent]:
	return world.step(commands)

# ---- state machine ----

## Each row: an actor in a given condition, and the state it must end in.
func _test_state_machine() -> void:
	var cases: Array[Dictionary] = [
		{"name": "idle without intent", "intent": Vector3.ZERO,
		 "captured": false, "at": Vector3(50, 50, 50),
		 "expect": SimEntity.MotionState.IDLE},
		{"name": "idle inside the deadzone", "intent": Vector3(0.01, 0, 0),
		 "captured": false, "at": Vector3(50, 50, 50),
		 "expect": SimEntity.MotionState.IDLE},
		{"name": "moving with intent and room to move", "intent": Vector3(1, 0, 0),
		 "captured": false, "at": Vector3(50, 50, 50),
		 "expect": SimEntity.MotionState.MOVING},
		{"name": "blocked pushing off the map", "intent": Vector3(-1, 0, 0),
		 "captured": false, "at": Vector3(0.5, 50, 50),
		 "expect": SimEntity.MotionState.BLOCKED},
		{"name": "held while captured", "intent": Vector3(1, 0, 0),
		 "captured": true, "at": Vector3(50, 50, 50),
		 "expect": SimEntity.MotionState.HELD},
	]

	for case: Dictionary in cases:
		var world: SimWorld = _build_world()
		var actor: SimEntity = _add_actor(world, case["at"])
		actor.is_captured = case["captured"]
		_step(world, [MoveCommand.move(actor.id, case["intent"])])
		_check("state/%s" % case["name"], actor.motion_state, case["expect"])

	# A captured actor does not drift, however hard it pushes.
	var world_held: SimWorld = _build_world()
	var held: SimEntity = _add_actor(world_held, Vector3(50, 50, 50))
	held.is_captured = true
	_step(world_held, [MoveCommand.move(held.id, Vector3(1, 0, 0))])
	_step(world_held)
	_check("state/held actor does not move", held.position, Vector3(50, 50, 50))
	_check("state/held actor has no velocity", held.velocity, Vector3.ZERO)

	# Released, it resumes under intent it never stopped holding.
	held.is_captured = false
	_step(world_held)
	_check("state/resumes moving once released", held.motion_state, SimEntity.MotionState.MOVING)

	# Transitions are announced once, not every tick.
	var world_events: SimWorld = _build_world()
	var walker: SimEntity = _add_actor(world_events, Vector3(50, 50, 50))
	var first: Array[SimEvent] = _step(world_events, [MoveCommand.move(walker.id, Vector3(1, 0, 0))])
	var second: Array[SimEvent] = _step(world_events)
	_check("state/announces the transition", _count(first, MovementEvent.KIND_MOTION_CHANGED), 1)
	_check("state/stays quiet while unchanged", _count(second, MovementEvent.KIND_MOTION_CHANGED), 0)

func _count(events: Array[SimEvent], kind: StringName) -> int:
	var total: int = 0
	for event: SimEvent in events:
		if event.kind == kind:
			total += 1
	return total

# ---- speed and intent ----

func _test_speed_and_intent() -> void:
	var per_tick: float = MOVE_SPEED / float(TICKS_PER_SECOND)

	var world: SimWorld = _build_world()
	var actor: SimEntity = _add_actor(world, Vector3(10, 50, 50))
	_step(world, [MoveCommand.move(actor.id, Vector3(1, 0, 0))])
	_close("speed/one tick at full intent", actor.position.x, 10.0 + per_tick)

	# Half intent, half the distance: analog input is respected.
	var world_half: SimWorld = _build_world()
	var half: SimEntity = _add_actor(world_half, Vector3(10, 50, 50))
	_step(world_half, [MoveCommand.move(half.id, Vector3(0.5, 0, 0))])
	_close("speed/half intent travels half as far", half.position.x, 10.0 + per_tick * 0.5)

	# An over-long vector is clamped, so it buys nothing.
	var world_cheat: SimWorld = _build_world()
	var cheat: SimEntity = _add_actor(world_cheat, Vector3(10, 50, 50))
	_step(world_cheat, [MoveCommand.move(cheat.id, Vector3(50, 0, 0))])
	_close("speed/over-long intent is clamped to unit", cheat.position.x, 10.0 + per_tick)

	# Carrying is slower - the tension of hauling something valuable.
	var world_laden: SimWorld = _build_world()
	var laden: SimEntity = _add_actor(world_laden, Vector3(10, 50, 50))
	var cash: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
	world_laden.add_entity(cash)
	laden.carrying_id = cash.id
	cash.carried_by = laden.id
	_step(world_laden, [MoveCommand.move(laden.id, Vector3(1, 0, 0))])
	_close("speed/carrying is slower", laden.position.x, 10.0 + per_tick * CARRY_SCALE)

	# Intent persists across ticks: a dropped packet must not stutter an actor.
	var world_persist: SimWorld = _build_world()
	var runner: SimEntity = _add_actor(world_persist, Vector3(10, 50, 50))
	_step(world_persist, [MoveCommand.move(runner.id, Vector3(1, 0, 0))])
	_step(world_persist)
	_close("speed/intent persists without a new command", runner.position.x, 10.0 + per_tick * 2.0)

	# Stopping is an explicit command, not the absence of one.
	_step(world_persist, [MoveCommand.stop(runner.id)])
	_check("speed/explicit stop halts", runner.motion_state, SimEntity.MotionState.IDLE)

# ---- containment, sliding, and swept traversal ----

func _test_containment_and_sliding() -> void:
	# Straight into the shell: no movement at all.
	var world: SimWorld = _build_world()
	var actor: SimEntity = _add_actor(world, Vector3(0.5, 50, 50))
	_step(world, [MoveCommand.move(actor.id, Vector3(-1, 0, 0))])
	_check("contain/cannot leave the shell", actor.position, Vector3(0.5, 50, 50))

	# Diagonally into that same wall: the blocked axis is dropped and the free
	# one is kept, so the actor slides along it rather than sticking.
	var world_slide: SimWorld = _build_world()
	var slider: SimEntity = _add_actor(world_slide, Vector3(0.5, 50, 50))
	_step(world_slide, [MoveCommand.move(slider.id, Vector3(-0.7071, 0, 0.7071))])
	_check("slide/keeps the unblocked axis", slider.position.z > 50.0, true)
	_close("slide/drops the blocked axis", slider.position.x, 0.5)
	_check("slide/counts as moving", slider.motion_state, SimEntity.MotionState.MOVING)

	# The doorway is passable...
	var world_door: SimWorld = _build_world()
	var doorway: SimEntity = _add_actor(world_door, Vector3(95, 50, 50))
	_step(world_door, [MoveCommand.move(doorway.id, Vector3(1, 0, 0))])
	_check("wall/passes through the doorway", doorway.position.x > 102.0, true)

	# ...and the wall either side of it is not. This case is ALSO the
	# tunnelling test: one tick at MOVE_SPEED covers 10 units against a wall
	# only 4 thick, so the destination lands clear on the far side. An
	# endpoint-only test would wave it straight through; the swept segment
	# test is what stops it (WORLD_AUTHORING.md §4).
	var world_wall: SimWorld = _build_world()
	var walled: SimEntity = _add_actor(world_wall, Vector3(95, 50, 10))
	_step(world_wall, [MoveCommand.move(walled.id, Vector3(1, 0, 0))])
	_check("wall/solid away from the doorway", walled.position, Vector3(95, 50, 10))
	_check("wall/reports blocked", walled.motion_state, SimEntity.MotionState.BLOCKED)

	# The same again at absurd speed, so the step dwarfs the wall entirely.
	var world_fast: SimWorld = _build_world()
	world_fast.tuning.move_speed = MOVE_SPEED * 100.0
	var sprinter: SimEntity = _add_actor(world_fast, Vector3(95, 50, 10))
	_step(world_fast, [MoveCommand.move(sprinter.id, Vector3(1, 0, 0))])
	_check("wall/no tunnelling at any speed", sprinter.position, Vector3(95, 50, 10))

	# A body too wide for the gap does not fit through it.
	var world_fat: SimWorld = _build_world(11.0)
	var fat: SimEntity = _add_actor(world_fat, Vector3(95, 50, 50))
	_step(world_fat, [MoveCommand.move(fat.id, Vector3(1, 0, 0))])
	_check("wall/a 20-wide gap refuses a 22-wide body", fat.position, Vector3(95, 50, 50))

	# ...while a body that does fit still gets through the same gap.
	var world_thin: SimWorld = _build_world(8.0)
	var thin: SimEntity = _add_actor(world_thin, Vector3(95, 50, 50))
	_step(world_thin, [MoveCommand.move(thin.id, Vector3(1, 0, 0))])
	_check("wall/and admits one that fits", thin.position.x > 102.0, true)

## The authored fixture must parse and carry the geometry, since collision is
## content and a designer edits it without touching code.
func _test_collision_content() -> void:
	var collision: WorldCollisionDef = load("res://content/collision/two_room_box.tres") as WorldCollisionDef
	_check("content/two-room box loads", collision != null, true)
	if collision == null:
		return
	_check("content/has both wall segments", collision.blockers.size(), 2)
	_check("content/shell is authored", collision.bounds.size, Vector3(200, 100, 100))
	_check("content/doorway is an absence of blocker",
		collision.blocks_segment(Vector3(95, 50, 50), Vector3(105, 50, 50)), false)
	_check("content/wall is solid",
		collision.blocks_segment(Vector3(95, 50, 10), Vector3(105, 50, 10)), true)

# ---- zone tracking ----

func _test_zone_tracking() -> void:
	var world: SimWorld = _build_world()
	var actor: SimEntity = _add_actor(world, Vector3(95, 50, 50))
	_step(world)
	_check("zone/tracks the starting room", actor.zone_id, &"room_a")

	var events: Array[SimEvent] = _step(world, [MoveCommand.move(actor.id, Vector3(1, 0, 0))])
	_check("zone/updates on crossing", actor.zone_id, &"room_b")
	_check("zone/announces the crossing", _count(events, MovementEvent.KIND_ZONE_CHANGED), 1)

	var quiet: Array[SimEvent] = _step(world)
	_check("zone/stays quiet within a room", _count(quiet, MovementEvent.KIND_ZONE_CHANGED), 0)

# ---- overlap recovery ----

## An actor that ends up INSIDE geometry must always be able to get out.
##
## Blocking every direction while overlapping is the obvious reading of a
## collision test and it is a trap: the escape direction gets blocked along
## with everything else and the actor is stranded for good. Walking cannot
## reach that state today, but knockback and ragdolls exist to shove bodies
## into walls, so the recovery has to be in place before they land.
func _test_overlap_recovery() -> void:
	var collision: WorldCollisionDef = WorldCollisionDef.new()
	collision.is_fixture = true # a rig, not a level
	collision.bounds = AABB(Vector3(0, 0, 0), Vector3(200, 100, 100))
	# One wall: x 98..102, z 0..40.
	collision.blockers = [AABB(Vector3(98, 0, 0), Vector3(4, 100, 40))]

	# Buried at x=99, so the nearest face is 1 unit away in -x.
	var buried: Vector3 = Vector3(99, 50, 20)
	_check("overlap/detects penetration",
		WorldCollisionDef.penetration_depth(buried, collision.blockers[0]) > 0.0, true)

	_check("overlap/escaping is permitted",
		collision.blocks_segment(buried, Vector3(97, 50, 20)), false)
	_check("overlap/going deeper is refused",
		collision.blocks_segment(buried, Vector3(100, 50, 20)), true)
	_check("overlap/sliding at the same depth is refused",
		collision.blocks_segment(buried, Vector3(99, 50, 30)), true)

	# Flush against the far face: contact, not penetration.
	var flush: Vector3 = Vector3(102, 50, 20)
	_check("overlap/a face touch is not penetration",
		WorldCollisionDef.penetration_depth(flush, collision.blockers[0]), 0.0)
	_check("overlap/sliding along a face is free",
		collision.blocks_segment(flush, Vector3(102, 50, 35)), false)
	_check("overlap/leaving a face is free",
		collision.blocks_segment(flush, Vector3(110, 50, 20)), false)
	_check("overlap/re-entering from a face is refused",
		collision.blocks_segment(flush, Vector3(100, 50, 20)), true)

	# End to end through MovementSystem: an actor placed inside walks free.
	var world: SimWorld = _build_world()
	var stuck: SimEntity = _add_actor(world, Vector3(99, 50, 20))
	_step(world, [MoveCommand.move(stuck.id, Vector3(-1, 0, 0))])
	_check("overlap/an embedded actor can walk out", stuck.position.x < 99.0, true)
	_check("overlap/and is clear of the wall",
		world.collision.blocks_segment(stuck.position, stuck.position), false)

# ---- kinematic ground ----

const GROUND_RADIUS: float = 4.0
const FLOOR_TOP: float = 10.0
const STEP_TOP: float = 15.0

## A floor, a low step an actor walks over, and a wall it cannot.
##   floor  y 0..10   across the whole shell
##   step   y 10..15  at x 100..120
##   wall   y 10..60  at x 150..170
## A resting actor's centre sits radius above whatever it stands on.
func _build_ground_world() -> SimWorld:
	var room: ZoneDef = ZoneDef.new()
	room.id = &"room"
	room.role = ZoneDef.Role.NEUTRAL
	room.bounds = AABB(Vector3(0, 0, 0), Vector3(200, 100, 100))

	var collision: WorldCollisionDef = WorldCollisionDef.new()
	collision.is_fixture = true # a rig, not a level
	collision.bounds = AABB(Vector3(0, 0, 0), Vector3(200, 100, 100))
	collision.blockers = [
		AABB(Vector3(0, 0, 0), Vector3(200, FLOOR_TOP, 100)),
		AABB(Vector3(100, FLOOR_TOP, 0), Vector3(20, STEP_TOP - FLOOR_TOP, 100)),
		AABB(Vector3(150, FLOOR_TOP, 0), Vector3(20, 50, 100)),
	]

	var tuning: TuningDef = TuningDef.new()
	tuning.move_speed = MOVE_SPEED
	tuning.actor_radius = GROUND_RADIUS
	tuning.gravity = 2000.0
	tuning.step_up_height = 30.0

	var world: SimWorld = SimWorld.new(1)
	world.configure(GameModeDef.new(), tuning, [room], [], collision)
	world.add_system(MovementSystem.new())
	world.match_phase = SimWorld.MatchPhase.PLAYING
	return world

func _test_kinematic_ground() -> void:
	# Dropped from height, an actor falls and comes to rest ON the floor -
	# centre one radius above it, because the body has a half-height.
	var world: SimWorld = _build_ground_world()
	var faller: SimEntity = _add_actor(world, Vector3(50, 80, 50))
	_step(world)
	_check("ground/falls when unsupported", faller.position.y < 80.0, true)
	_check("ground/is airborne while falling", faller.is_grounded, false)

	for i: int in 60:
		_step(world)
	_close("ground/lands on the floor", faller.position.y, FLOOR_TOP + GROUND_RADIUS, 0.5)
	_check("ground/reports grounded", faller.is_grounded, true)
	_check("ground/stops falling", faller.velocity.y, 0.0)

	# And stays there rather than creeping down.
	var rested: float = faller.position.y
	for i: int in 30:
		_step(world)
	_close("ground/does not sink", faller.position.y, rested, 0.001)

	# A low step is walked over without a jump. Two ticks at MOVE_SPEED covers
	# 20 units, which puts the actor squarely on top of the 20-wide sill -
	# walking further would carry it off the far side and back to floor level,
	# which is correct behaviour and simply not what this case is about.
	var world_step: SimWorld = _build_ground_world()
	var climber: SimEntity = _add_actor(world_step, Vector3(90, FLOOR_TOP + GROUND_RADIUS, 50))
	for i: int in 2:
		_step(world_step, [MoveCommand.move(climber.id, Vector3(1, 0, 0))])
	_check("ground/steps over a low sill", climber.position.x > 105.0, true)
	_check("ground/is on top of the sill", climber.position.x < 120.0, true)
	_close("ground/ends up standing on it", climber.position.y, STEP_TOP + GROUND_RADIUS, 0.5)
	_check("ground/is grounded on the sill", climber.is_grounded, true)

	# The same sill with the body flush against a side wall (the shell at z 100)
	# and leaning a hair into it: the part of the move that slides along the
	# wall must still get the step. A bot stood on a stair tread for 650 s
	# because only the whole move was tried for it (P3-3e).
	var world_flush: SimWorld = _build_ground_world()
	var hugger: SimEntity = _add_actor(world_flush, Vector3(90, FLOOR_TOP + GROUND_RADIUS, 100.0 - GROUND_RADIUS))
	for i: int in 2:
		_step(world_flush, [MoveCommand.move(hugger.id, Vector3(1, 0, 0.00001))])
	_check("ground/steps a sill while leaning into a side wall", hugger.position.x > 105.0, true)
	_close("ground/and stands on it", hugger.position.y, STEP_TOP + GROUND_RADIUS, 0.5)

	# ...but a wall too tall to step is not.
	var world_wall: SimWorld = _build_ground_world()
	var blocked: SimEntity = _add_actor(world_wall, Vector3(140, FLOOR_TOP + GROUND_RADIUS, 50))
	for i: int in 10:
		_step(world_wall, [MoveCommand.move(blocked.id, Vector3(1, 0, 0))])
	_check("ground/cannot step a full wall", blocked.position.x < 150.0, true)
	_check("ground/reports blocked at the wall", blocked.motion_state, SimEntity.MotionState.BLOCKED)

	# Intent has no vertical component: aiming up does not fly.
	var world_fly: SimWorld = _build_ground_world()
	var flier: SimEntity = _add_actor(world_fly, Vector3(50, FLOOR_TOP + GROUND_RADIUS, 50))
	for i: int in 20:
		_step(world_fly, [MoveCommand.move(flier.id, Vector3(0, 1, 0))])
	_close("ground/cannot fly by aiming up", flier.position.y, FLOOR_TOP + GROUND_RADIUS, 0.5)

	# With no gravity authored, nothing falls and everything counts as standing.
	var world_flat: SimWorld = _build_world()
	var floater: SimEntity = _add_actor(world_flat, Vector3(50, 50, 50))
	_step(world_flat)
	_check("ground/no gravity authored means no falling", floater.position.y, 50.0)
	_check("ground/and nothing reads as airborne", floater.is_grounded, true)

# ---- bodies are solid to each other ----

## Players walked through one another, which the playtest noticed immediately.
##
## The interesting cases are not "does it block" but the two that make blocking
## survivable: an overlapping pair must be able to separate, and a prisoner must
## not become furniture.
func _test_actors_are_solid() -> void:
	# Six, not ten: a radius-10 body is exactly as wide as this fixture's
	# doorway, so the load gate refuses the content and the world never steps -
	# which looks precisely like a movement bug and is not one.
	const RADIUS: float = 6.0
	var world: SimWorld = _build_world(RADIUS)
	var mover: SimEntity = _add_actor(world, Vector3(20, 50, 50))
	var blocker: SimEntity = _add_actor(world, Vector3(60, 50, 50))

	# The invariant is that bodies never OVERLAP - not that one never gets past
	# the other. Blocked actors slide around each other, which is the whole
	# point: two bots that merely stopped deadlocked in open ground and a bot
	# match went to zero pick-ups.
	var closest: float = INF
	for i: int in 8:
		_step(world, [MoveCommand.move(mover.id, Vector3(1, 0, 0))] as Array[SimCommand])
		closest = minf(closest, mover.position.distance_to(blocker.position))
	_check("solid/bodies never overlap", closest >= RADIUS * 2.0 - 0.5, true)
	_check("solid/but neither is stopped dead", mover.position.x > 20.0, true)

	# Away from it is always allowed. Measured from where it was HELD, not from
	# where it set off - it has been walking towards the other body for eight
	# ticks and is nowhere near its starting point.
	var held: float = mover.position.x
	_step(world, [MoveCommand.move(mover.id, Vector3(-1, 0, 0))] as Array[SimCommand])
	_check("solid/but may still walk away", mover.position.x < held, true)

	# Overlapping - a spawn, a round reset, a release - must be escapable, or a
	# pair is stuck against each other for the rest of the round.
	var stuck: SimWorld = _build_world(RADIUS)
	var left: SimEntity = _add_actor(stuck, Vector3(50, 50, 50))
	var right: SimEntity = _add_actor(stuck, Vector3(53, 50, 50))
	var gap: float = absf(left.position.x - right.position.x)
	for i: int in 5:
		_step(stuck, [MoveCommand.move(left.id, Vector3(-1, 0, 0))] as Array[SimCommand])
	_check("solid/an overlapping pair can separate",
		absf(left.position.x - right.position.x) > gap, true)

	# A prisoner is inert. Every prisoner is placed on the pen's single centre
	# point, so solid ones would weld into a lump and wall off their own rescue.
	var pen: SimWorld = _build_world(RADIUS)
	var prisoner: SimEntity = _add_actor(pen, Vector3(40, 50, 50))
	prisoner.is_captured = true
	var rescuer: SimEntity = _add_actor(pen, Vector3(80, 50, 50))
	for i: int in 8:
		_step(pen, [MoveCommand.move(rescuer.id, Vector3(-1, 0, 0))] as Array[SimCommand])
	_check("solid/a held actor is not an obstacle",
		rescuer.position.x < prisoner.position.x + RADIUS, true)

	# Deterministic: the same two actors, advanced in the same id order, land in
	# the same place. Resolution order is what makes that true.
	var again: SimWorld = _build_world(RADIUS)
	_add_actor(again, Vector3(50, 50, 50))
	_add_actor(again, Vector3(52, 50, 50))
	var replay: SimWorld = _build_world(RADIUS)
	_add_actor(replay, Vector3(50, 50, 50))
	_add_actor(replay, Vector3(52, 50, 50))
	for i: int in 8:
		var push: Array[SimCommand] = [
			MoveCommand.move(1, Vector3(1, 0, 0)), MoveCommand.move(2, Vector3(-1, 0, 0)),
		]
		again.step(push)
		replay.step(push)
	_check("solid/two runs resolve identically", replay.state_digest(), again.state_digest())

# ---- the verbs ----

## Lets gravity bring a body to rest before a verb case begins, so is_grounded
## is something the world decided rather than something the test asserted.
func _settle(world: SimWorld) -> void:
	for i: int in 20:
		world.step([])

## Body radius for the verb fixtures. Its own constant because every obstacle
## below is sized as a MULTIPLE of it - the verbs are about how a body relates
## to geometry, so the two have to move together.
const VERB_RADIUS: float = 6.0
## Floor thickness in the verb fixture. The floor is a blocker like any other
## and has to sit inside the shell, so bodies rest at FLOOR + VERB_RADIUS.
const FLOOR: float = 10.0

## A world with one waist-high obstacle and one low tunnel, both sized against
## the SPHERE the simulation actually collides with rather than the capsule
## §12's numbers describe. See MovementSystem._crouch_radius_scale.
func _verb_world() -> SimWorld:
	var room: ZoneDef = ZoneDef.new()
	room.id = &"room"
	room.role = ZoneDef.Role.NEUTRAL
	room.bounds = AABB(Vector3(0, 0, 0), Vector3(400, 200, 200))

	var tuning: TuningDef = TuningDef.new()
	tuning.move_speed = MOVE_SPEED
	tuning.actor_radius = VERB_RADIUS
	# REAL GRAVITY here, unlike the suites above. Both verbs are about how a
	# body meets geometry vertically: with gravity off, _apply_gravity calls
	# everything grounded, so "you cannot jump out of mid-air" is a rule the
	# fixture could not express and the test would pass without testing.
	tuning.gravity = 2000.0
	tuning.step_up_height = VERB_RADIUS * 0.5
	tuning.vault_height = VERB_RADIUS * 4.0
	# A body far taller than the collision sphere, as in the real game: the
	# ceiling cap is only meaningful when the two differ.
	tuning.actor_height = VERB_RADIUS * 6.0

	var collision: WorldCollisionDef = WorldCollisionDef.new()
	collision.is_fixture = true # a rig, not a level - skips the layout gates
	collision.bounds = AABB(Vector3(0, 0, 0), Vector3(400, 200, 200))
	collision.blockers = [
		# The floor, so gravity has something to land on and `is_grounded`
		# means what it says. INSIDE the shell - a blocker poking out of it is
		# refused by the content gate, and a refused world silently has no
		# collision at all.
		AABB(Vector3(0, 0, 0), Vector3(400, FLOOR, 200)),
		# Waist-high: taller than a step, and low enough to jump on top of.
		AABB(Vector3(100, FLOOR, 0), Vector3(20, VERB_RADIUS * 3.0, 200)),
		# A lid leaving a gap a CROUCHED body clears and a standing one does
		# not. Bodies rest with their centre one radius above the floor, so a
		# standing top reaches FLOOR+2*VERB_RADIUS and a crouched one
		# FLOOR+1.5*VERB_RADIUS. The underside sits between those two.
		AABB(Vector3(200, FLOOR + VERB_RADIUS * 1.75, 0), Vector3(20, 100, 200)),
	]

	var world: SimWorld = SimWorld.new(1)
	world.configure(GameModeDef.new(), tuning, [room], [], collision)
	world.add_system(MovementSystem.new())
	world.match_phase = SimWorld.MatchPhase.PLAYING
	return world

## Crouch is asked for, not taken: going down is free, coming up needs room.
func _test_stance() -> void:
	var world: SimWorld = _verb_world()
	var actor: SimEntity = _add_actor(world, Vector3(50, FLOOR + VERB_RADIUS, 100))
	_settle(world)

	_check("stance/starts standing", actor.stance, SimEntity.Stance.STANDING)
	_step(world, [StanceCommand.crouch(actor.id)] as Array[SimCommand])
	_check("stance/crouches when asked", actor.stance, SimEntity.Stance.CROUCHED)
	_step(world, [StanceCommand.stand(actor.id)] as Array[SimCommand])
	_check("stance/stands again in the open", actor.stance, SimEntity.Stance.STANDING)

	# Crouched, a body fits under the lid; standing, it does not.
	var under: SimWorld = _verb_world()
	var crawler: SimEntity = _add_actor(under, Vector3(150, FLOOR + VERB_RADIUS, 100))
	_settle(under)
	for i: int in 40:
		under.step([
			StanceCommand.crouch(crawler.id), MoveCommand.move(crawler.id, Vector3(1, 0, 0)),
		] as Array[SimCommand])
	_check("stance/crouched passes the low gap", crawler.position.x > 240.0, true)

	# And cannot stand back up while under it. Releasing the key is a request.
	under.step([StanceCommand.stand(crawler.id)] as Array[SimCommand])
	var trapped: bool = crawler.position.x > 200.0 and crawler.position.x < 240.0
	if trapped:
		_check("stance/cannot stand up under the lid",
			crawler.stance, SimEntity.Stance.CROUCHED)
	else:
		# Walked clear of the lid, so standing is legitimate - assert THAT
		# rather than silently skipping the case.
		_check("stance/stands once clear of the lid",
			crawler.stance, SimEntity.Stance.STANDING)

	var blocked: SimWorld = _verb_world()
	var walker: SimEntity = _add_actor(blocked, Vector3(150, FLOOR + VERB_RADIUS, 100))
	_settle(blocked)
	for i: int in 40:
		blocked.step([MoveCommand.move(walker.id, Vector3(1, 0, 0))] as Array[SimCommand])
	_check("stance/standing is stopped by the low gap", walker.position.x < 200.0, true)

	_test_crouch_rule()

func _hand_cash(world: SimWorld, holder: SimEntity) -> void:
	var cash: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
	cash.position = holder.position
	world.add_entity(cash)
	cash.carried_by = holder.id
	holder.carrying_id = cash.id

## The crouch rule (PT6-5). Under LOW_CATCH a carrier's crouch request is
## refused, but a carrier already crouched under the lid stays crouched until it
## is clear (never stood up into the ceiling). Under SNEAK, and for anyone not
## carrying, crouch works as before, so the crawl gap stays open to them.
func _test_crouch_rule() -> void:
	var sneak: int = GameModeDef.CrouchRule.SNEAK
	var low: int = GameModeDef.CrouchRule.LOW_CATCH
	var cases: Array[Dictionary] = [
		{"name": "sneak: carrier crouches", "rule": sneak, "carrying": true,
		 "expect": SimEntity.Stance.CROUCHED},
		{"name": "low: carrier's crouch refused", "rule": low, "carrying": true,
		 "expect": SimEntity.Stance.STANDING},
		{"name": "low: empty-handed crouches", "rule": low, "carrying": false,
		 "expect": SimEntity.Stance.CROUCHED},
		{"name": "low: crouched, then handed cash, stands in the open", "rule": low, "carrying": false,
		 "hand_after": true, "expect": SimEntity.Stance.STANDING},
	]
	for case: Dictionary in cases:
		var world: SimWorld = _verb_world()
		world.mode.crouch_rule = int(case["rule"]) as GameModeDef.CrouchRule
		var actor: SimEntity = _add_actor(world, Vector3(50, FLOOR + VERB_RADIUS, 100))
		_settle(world)
		if case["carrying"]:
			_hand_cash(world, actor)
		_step(world, [StanceCommand.crouch(actor.id)] as Array[SimCommand])
		if case.get("hand_after", false):
			_check("crouch rule/%s (crouched first)" % case["name"], actor.stance,
				SimEntity.Stance.CROUCHED)
			_hand_cash(world, actor)
			_step(world)
		_check("crouch rule/%s" % case["name"], actor.stance, case["expect"])

	# Under the lid when the cash arrives: still crouched (no room to stand), and
	# standing once crawled out, with the crouch key held all the way.
	var under: SimWorld = _verb_world()
	under.mode.crouch_rule = GameModeDef.CrouchRule.LOW_CATCH
	var crawler: SimEntity = _add_actor(under, Vector3(150, FLOOR + VERB_RADIUS, 100))
	_settle(under)
	under.step([StanceCommand.crouch(crawler.id)] as Array[SimCommand])
	for i: int in 40:
		if crawler.position.x >= 206.0:
			break
		under.step([MoveCommand.move(crawler.id, Vector3(1, 0, 0))] as Array[SimCommand])
	under.step([MoveCommand.move(crawler.id, Vector3.ZERO)] as Array[SimCommand])
	_check("crouch rule/low: crawler reached the lid",
		crawler.position.x > 200.0 and crawler.position.x < 220.0, true)
	_hand_cash(under, crawler)
	_step(under)
	_check("crouch rule/low: carrier under the lid stays crouched",
		crawler.stance, SimEntity.Stance.CROUCHED)
	for i: int in 40:
		under.step([MoveCommand.move(crawler.id, Vector3(1, 0, 0))] as Array[SimCommand])
	_check("crouch rule/low: carrier stands once clear of the lid",
		crawler.position.x > 230.0 and crawler.stance == SimEntity.Stance.STANDING, true)

	# A standing carrier cannot get under the lid under LOW_CATCH.
	var refused: SimWorld = _verb_world()
	refused.mode.crouch_rule = GameModeDef.CrouchRule.LOW_CATCH
	var runner: SimEntity = _add_actor(refused, Vector3(150, FLOOR + VERB_RADIUS, 100))
	_settle(refused)
	_hand_cash(refused, runner)
	for i: int in 40:
		refused.step([
			StanceCommand.crouch(runner.id), MoveCommand.move(runner.id, Vector3(1, 0, 0)),
		] as Array[SimCommand])
	_check("crouch rule/low: carrier is stopped by the low gap", runner.position.x < 200.0, true)

## Jump is an impulse, spent once, and only from the ground.
func _test_jump() -> void:
	var world: SimWorld = _verb_world()
	var actor: SimEntity = _add_actor(world, Vector3(50, FLOOR + VERB_RADIUS, 100))
	_settle(world)
	var resting: float = actor.position.y
	_check("jump/starts on the ground", actor.is_grounded, true)

	world.step([JumpCommand.jump(actor.id)] as Array[SimCommand])
	_check("jump/leaves the ground", actor.is_grounded, false)
	_check("jump/reports AIRBORNE", actor.motion_state, SimEntity.MotionState.AIRBORNE)
	_check("jump/is rising", actor.velocity.y > 0.0, true)

	# It comes back down on its own, and lands where it started.
	var peak: float = actor.position.y
	for i: int in 120:
		world.step([])
		peak = maxf(peak, actor.position.y)
	_check("jump/lands again", actor.is_grounded, true)
	_close("jump/back where it started", actor.position.y, resting, 1.0)
	_check("jump/rose while airborne", peak > resting, true)

	# The request is SPENT, not held: one command is one jump, however many
	# ticks pass before the actor next touches down.
	var once: SimWorld = _verb_world()
	var hopper: SimEntity = _add_actor(once, Vector3(50, FLOOR + VERB_RADIUS, 100))
	_settle(once)
	once.step([JumpCommand.jump(hopper.id)] as Array[SimCommand])
	for i: int in 120:
		once.step([])
	_check("jump/one command is one jump", hopper.is_grounded, true)

	# And a jump asked for in mid-air is dropped rather than queued - otherwise
	# it fires by itself the moment the body lands.
	var air: SimWorld = _verb_world()
	var flier: SimEntity = _add_actor(air, Vector3(50, 150.0, 100))
	air.step([])
	_check("jump/a dropped body is airborne", flier.is_grounded, false)
	air.step([JumpCommand.jump(flier.id)] as Array[SimCommand])
	_check("jump/mid-air requests are refused", flier.velocity.y > 0.0, false)
	for i: int in 200:
		air.step([])
	_check("jump/and are not queued for landing", flier.is_grounded, true)

	# UNDER A CEILING the jump is cut down to fit the body being drawn, not the
	# sphere being collided with. Without this the visible character goes
	# through the floor above while every collision check reports clear.
	var roofed: SimWorld = _verb_world()
	var lid: WorldCollisionDef = roofed.collision
	var head_room: float = FLOOR + VERB_RADIUS * 6.0 + VERB_RADIUS
	lid.blockers.append(AABB(
		Vector3(300, head_room, 0), Vector3(100, 20, 200)))
	var ducker: SimEntity = _add_actor(roofed, Vector3(340, FLOOR + VERB_RADIUS, 100))
	_settle(roofed)
	var rest: float = ducker.position.y
	roofed.step([JumpCommand.jump(ducker.id)] as Array[SimCommand])
	var top: float = ducker.position.y
	for i: int in 90:
		roofed.step([])
		top = maxf(top, ducker.position.y)
	var head: float = top - VERB_RADIUS + roofed.tuning.actor_height
	_check("jump/a low ceiling caps the jump", top - rest < VERB_RADIUS * 4.0, true)
	_check("jump/and the drawn body stays under it", head <= head_room + 0.5, true)

	# Crouched actors stand first. Springing from a crouch is its own verb.
	var low: SimWorld = _verb_world()
	var croucher: SimEntity = _add_actor(low, Vector3(50, FLOOR + VERB_RADIUS, 100))
	_settle(low)
	low.step([StanceCommand.crouch(croucher.id)] as Array[SimCommand])
	low.step([JumpCommand.jump(croucher.id)] as Array[SimCommand])
	_check("jump/refused while crouched", croucher.is_grounded, true)

## PT15-8: an emote is accepted, refused while carrying or within the 60-tick
## cooldown, allowed in jail, and ended by its length, a move, a jump or a
## seizure. Nothing else in the world changes.
func _test_emote() -> void:
	# The gate on its own: [emote, carrying, last emote tick, now, allowed].
	var gate: Array = [
		[EmoteCommand.CLAP, false, -1, 0, true],
		[EmoteCommand.RUB, false, -1, 0, true],
		[0, false, -1, 0, false],
		[EmoteCommand.COUNT + 1, false, -1, 0, false],
		[EmoteCommand.SHRUG, true, -1, 0, false],
		[EmoteCommand.SHRUG, false, 100, 159, false],
		[EmoteCommand.SHRUG, false, 100, 160, true],
	]
	for row: Array in gate:
		var who: SimEntity = SimEntity.new(1, SimEntity.Kind.ACTOR)
		who.carrying_id = 9 if row[1] else SimEntity.NO_ENTITY
		who.emote_tick = row[2]
		_check("emote/gate %s carrying=%s last=%d now=%d" % [row[0], row[1], row[2], row[3]],
			MovementSystem.emote_allowed(who, row[0], row[3]), row[4])

	# Accepted, and recorded on the tick it arrived.
	var world: SimWorld = _verb_world()
	var actor: SimEntity = _add_actor(world, Vector3(50, FLOOR + VERB_RADIUS, 100))
	_settle(world)
	var start: int = world.tick
	var before: Vector3 = actor.position
	world.step([EmoteCommand.make(actor.id, EmoteCommand.CLAP)] as Array[SimCommand])
	_check("emote/accepted", [actor.emote_id, actor.emote_tick], [EmoteCommand.CLAP, start])
	_check("emote/moves nothing", actor.position, before)
	# Plays for its length, then ends by itself.
	for i: int in EmoteCommand.duration_of(EmoteCommand.CLAP) - 1:
		world.step([])
	_check("emote/still playing one tick before its end", actor.emote_id, EmoteCommand.CLAP)
	world.step([])
	_check("emote/ends after its length", actor.emote_id, SimEntity.NO_EMOTE)
	# 59 ticks after the first: refused; 60: accepted.
	while world.tick < start + 59:
		world.step([])
	world.step([EmoteCommand.make(actor.id, EmoteCommand.SHRUG)] as Array[SimCommand])
	_check("emote/refused 59 ticks after the last", [actor.emote_id, actor.emote_tick],
		[SimEntity.NO_EMOTE, start])
	world.step([EmoteCommand.make(actor.id, EmoteCommand.SHRUG)] as Array[SimCommand])
	_check("emote/accepted at 60", [actor.emote_id, actor.emote_tick],
		[EmoteCommand.SHRUG, start + 60])

	# Ended by moving, and by a jump.
	world.step([MoveCommand.move(actor.id, Vector3(1, 0, 0))] as Array[SimCommand])
	_check("emote/cancelled by moving", actor.emote_id, SimEntity.NO_EMOTE)
	world.step([MoveCommand.stop(actor.id)] as Array[SimCommand])
	_settle(world)
	_settle(world)
	_settle(world)
	world.step([EmoteCommand.make(actor.id, EmoteCommand.POINT)] as Array[SimCommand])
	_check("emote/accepted again after the wait", actor.emote_id, EmoteCommand.POINT)
	world.step([JumpCommand.jump(actor.id)] as Array[SimCommand])
	_check("emote/cancelled by a jump", actor.emote_id, SimEntity.NO_EMOTE)

	# Refused while carrying.
	var laden: SimWorld = _verb_world()
	var carrier: SimEntity = _add_actor(laden, Vector3(50, FLOOR + VERB_RADIUS, 100))
	_settle(laden)
	_hand_cash(laden, carrier)
	laden.step([EmoteCommand.make(carrier.id, EmoteCommand.RUB)] as Array[SimCommand])
	_check("emote/refused while carrying", [carrier.emote_id, carrier.emote_tick],
		[SimEntity.NO_EMOTE, -1])

	# Allowed in jail; and one begun before a seizure ends with it.
	var pen: SimWorld = _verb_world()
	var prisoner: SimEntity = _add_actor(pen, Vector3(50, FLOOR + VERB_RADIUS, 100))
	_settle(pen)
	prisoner.is_captured = true
	prisoner.captured_on_tick = pen.tick - 5
	pen.step([EmoteCommand.make(prisoner.id, EmoteCommand.SHRUG)] as Array[SimCommand])
	pen.step([])
	_check("emote/allowed in jail", prisoner.emote_id, EmoteCommand.SHRUG)
	var caught: SimWorld = _verb_world()
	var victim: SimEntity = _add_actor(caught, Vector3(50, FLOOR + VERB_RADIUS, 100))
	_settle(caught)
	caught.step([EmoteCommand.make(victim.id, EmoteCommand.CLAP)] as Array[SimCommand])
	victim.is_captured = true
	victim.captured_on_tick = victim.emote_tick
	caught.step([])
	_check("emote/ended by a seizure", victim.emote_id, SimEntity.NO_EMOTE)

	# A busted bot's emote: a pure hash, about 1 in 3, ids 1..4, same answer twice.
	var picked: int = 0
	var in_range: bool = true
	var stable: bool = true
	for t: int in 300:
		var which: int = BotDirector.jail_emote(12345, 7, t * 37)
		if which != SimEntity.NO_EMOTE:
			picked += 1
			in_range = in_range and which >= 1 and which <= EmoteCommand.COUNT
		stable = stable and which == BotDirector.jail_emote(12345, 7, t * 37)
	_check("emote/bot: about 1 in 3 busts (of 300: %d)" % picked, picked >= 70 and picked <= 130, true)
	_check("emote/bot: a real emote id", in_range, true)
	_check("emote/bot: the same bust gives the same answer", stable, true)
	_check("emote/bot: never without a capture", BotDirector.jail_emote(12345, 7, -1), SimEntity.NO_EMOTE)

## The door-header fixture (PT9-2), at the game's real body numbers: radius 20,
## drawn height 180, jump 900 against gravity 2000 (peak ~202). A wall at
## x = 200..220 with a 60-wide doorway (z 70..130) whose header starts 210 above
## the floor, the WORLD_AUTHORING §12 minimum. No ceiling: the shell is tall
## enough that a jump in the open is never capped.
const HEADER_FLOOR: float = 10.0
const HEADER_BOTTOM: float = HEADER_FLOOR + 210.0
const HEADER_X: Vector2 = Vector2(200.0, 220.0)

func _header_world() -> SimWorld:
	var room: ZoneDef = ZoneDef.new()
	room.id = &"room"
	room.role = ZoneDef.Role.NEUTRAL
	room.bounds = AABB(Vector3(0, 0, 0), Vector3(400, 800, 200))
	var tuning: TuningDef = TuningDef.new()
	tuning.move_speed = MOVE_SPEED
	tuning.actor_radius = 20.0
	tuning.actor_height = 180.0
	tuning.gravity = 2000.0
	tuning.jump_speed = 900.0
	var collision: WorldCollisionDef = WorldCollisionDef.new()
	collision.is_fixture = true
	collision.bounds = AABB(Vector3(0, 0, 0), Vector3(400, 800, 200))
	var wall: float = HEADER_X.y - HEADER_X.x
	collision.blockers = [
		AABB(Vector3(0, 0, 0), Vector3(400, HEADER_FLOOR, 200)),
		AABB(Vector3(HEADER_X.x, HEADER_FLOOR, 0), Vector3(wall, 700, 70)),
		AABB(Vector3(HEADER_X.x, HEADER_FLOOR, 130), Vector3(wall, 700, 70)),
		AABB(Vector3(HEADER_X.x, HEADER_BOTTOM, 70), Vector3(wall, 700 - 210, 60)),
	]
	var world: SimWorld = SimWorld.new(1)
	world.configure(GameModeDef.new(), tuning, [room], [], collision)
	world.add_system(MovementSystem.new())
	world.match_phase = SimWorld.MatchPhase.PLAYING
	return world

## Is the drawn body's top inside the header? Under the header on the floor plan
## (its x span widened by the body radius) and the head above its underside.
## Half a unit of slack on each: a head resting flush on the header's face is
## touching it, not inside it.
func _head_in_header(body: SimEntity) -> bool:
	var under: bool = body.position.x > HEADER_X.x - 19.5 and body.position.x < HEADER_X.y + 19.5
	var head: float = body.position.y - 20.0 + 180.0
	return under and head > HEADER_BOTTOM + 0.5

## Jumping at a doorway never puts the drawn head into the wall above it.
## Each row: start x, whether it jumps, whether it runs +x, and the ticks run.
## Every tick is checked; the runners must come out the far side, and the one
## that reaches the header high up must have been held back by its head.
func _test_door_header() -> void:
	var cases: Array[Dictionary] = [
		{"name": "standing jump under the header", "x": 210.0, "jump": true, "run": false},
		{"name": "running jump from beside the door", "x": 150.0, "jump": true, "run": true,
		 "held": true},
		# Reaches the header still low: its rise is cut short instead, so it
		# slips under with its head flush below the header, never held back.
		{"name": "running jump from just short of it", "x": 170.0, "jump": true, "run": true},
		{"name": "grounded walk through the door", "x": 150.0, "jump": false, "run": true},
	]
	for case: Dictionary in cases:
		var world: SimWorld = _header_world()
		var body: SimEntity = _add_actor(world, Vector3(case["x"], HEADER_FLOOR + 20.0, 100))
		_settle(world)
		var resting: float = body.position.y
		var inside: int = 0
		var held_back: bool = false
		var left_floor: bool = false
		for i: int in 60:
			var commands: Array[SimCommand] = []
			if i == 0 and case["jump"]:
				commands.append(JumpCommand.jump(body.id))
			if case["run"]:
				commands.append(MoveCommand.move(body.id, Vector3(1, 0, 0)))
			world.step(commands)
			if _head_in_header(body):
				inside += 1
			if not body.is_grounded:
				left_floor = true
				held_back = held_back or body.motion_state == SimEntity.MotionState.BLOCKED
		_check("door header/%s: head never inside" % case["name"], inside, 0)
		if case["run"]:
			_check("door header/%s: passes through" % case["name"], body.position.x > 260.0, true)
		if case.get("held", false):
			_check("door header/%s: the head stopped it in the air" % case["name"], held_back, true)
		if not case["jump"]:
			_check("door header/%s: never leaves the floor" % case["name"],
				not left_floor and absf(body.position.y - resting) < 0.5, true)

## Defenders are faster at home (P4-8): the zone under the body is owned by its
## team. Each row: the zone's owner, the body's team, stance and cash, and the
## step it must make on one tick against an unscaled 1 a tick.
func _test_home_speed() -> void:
	var probe: TuningDef = TuningDef.new()
	var home: float = probe.home_speed_scale
	var cases: Array[Dictionary] = [
		{"name": "own ground", "owner": &"team_a", "team": &"team_a", "step": home},
		{"name": "the other family's ground", "owner": &"team_b", "team": &"team_a", "step": 1.0},
		{"name": "unowned ground", "owner": &"", "team": &"team_a", "step": 1.0},
		{"name": "a body with no team on owned ground", "owner": &"team_a", "team": &"", "step": 1.0},
		{"name": "carrier at home", "owner": &"team_a", "team": &"team_a", "carrying": true,
		 "step": probe.carry_speed_scale * home},
		{"name": "crouched at home", "owner": &"team_a", "team": &"team_a", "crouched": true,
		 "step": probe.crouch_speed_scale * home},
	]
	for case: Dictionary in cases:
		var world: SimWorld = _verb_world()
		world.tuning.move_speed = 30.0 # one unit a tick
		world.zones[&"room"].owner_team = case["owner"]
		var runner: SimEntity = _add_actor(world, Vector3(50, FLOOR + VERB_RADIUS, 10.0))
		runner.team = case["team"]
		if case.get("carrying", false):
			var cash: SimEntity = world.add_entity(SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE))
			runner.carrying_id = cash.id
			cash.carried_by = runner.id
		_settle(world)
		if case.get("crouched", false):
			world.step([StanceCommand.crouch(runner.id)])
		world.step([MoveCommand.move(runner.id, Vector3(0, 0, 1), world.tick)])
		var before: float = runner.position.z
		world.step([MoveCommand.move(runner.id, Vector3(0, 0, 1), world.tick)])
		_close("home/%s" % case["name"], runner.position.z - before, case["step"])

## A jailed actor (D9) may send anything: none of it moves the body, a jump is
## counted rather than kept, and nothing asked for in jail fires after release.
## Each row: commands sent on the given held ticks, 60 ticks held, then 15 free.
func _test_held_actor() -> void:
	var cases: Array[Dictionary] = [
		{"name": "move, crouch and jump in jail move nothing",
		 "sends": {0: ["move", "crouch", "jump"]}, "jumps": 1},
		{"name": "every jump is counted",
		 "sends": {0: ["jump"], 10: ["jump"], 20: ["move", "jump"]}, "jumps": 3},
		{"name": "no jump, no count",
		 "sends": {0: ["move"], 30: ["crouch"]}, "jumps": 0},
	]
	for case: Dictionary in cases:
		var world: SimWorld = _verb_world()
		var prisoner: SimEntity = _add_actor(world, Vector3(50, FLOOR + VERB_RADIUS, 100))
		_settle(world)
		var spot: Vector3 = prisoner.position
		var sends: Dictionary = case["sends"]
		prisoner.is_captured = true
		for i: int in 60:
			var commands: Array[SimCommand] = []
			for what: String in sends.get(i, []):
				match what:
					"move": commands.append(MoveCommand.move(prisoner.id, Vector3(1, 0, 0), world.tick))
					"crouch": commands.append(StanceCommand.crouch(prisoner.id))
					"jump": commands.append(JumpCommand.jump(prisoner.id))
			world.step(commands)
		var label: String = "held/%s" % case["name"]
		_check(label + " (stays put)", prisoner.position, spot)
		_check(label + " (stands)", prisoner.stance, SimEntity.Stance.STANDING)
		_check(label + " (jumps counted)", prisoner.held_jumps, case["jumps"])
		_check(label + " (no jump kept)", prisoner.jump_intent, false)
		prisoner.is_captured = false
		var lifted: bool = false
		for i: int in 15:
			world.step([])
			lifted = lifted or not prisoner.is_grounded or prisoner.velocity.y > 0.0
		_check(label + " (no jump on release)", lifted, false)
		_check(label + " (count cleared)", prisoner.held_jumps, 0)

# ---- bodies block each other like walls (D9, P4-4) ----

## Floor top in the crowd fixture; a standing body rests at CROWD_FLOOR + radius.
const CROWD_FLOOR: float = 10.0

## A big flat floor with the GAME's tuning (TuningDef defaults: radius 20, pace
## 540, jump 900, gravity 2000, a 180 body), so the rows measure the
## numbers a player meets rather than a scaled-down rig.
func _crowd_world() -> SimWorld:
	var room: ZoneDef = ZoneDef.new()
	room.id = &"room"
	room.role = ZoneDef.Role.NEUTRAL
	room.bounds = AABB(Vector3(0, 0, 0), Vector3(2000, 600, 400))
	var collision: WorldCollisionDef = WorldCollisionDef.new()
	collision.is_fixture = true
	collision.bounds = AABB(Vector3(0, 0, 0), Vector3(2000, 600, 400))
	collision.blockers = [AABB(Vector3(0, 0, 0), Vector3(2000, CROWD_FLOOR, 400))]
	var world: SimWorld = SimWorld.new(1)
	world.configure(GameModeDef.new(), TuningDef.new(), [room], [], collision)
	world.add_system(MovementSystem.new())
	world.match_phase = SimWorld.MatchPhase.PLAYING
	return world

## Feet and head of a body as the player sees it: feet one (stance) radius under
## the centre, head the drawn height above the feet (crouch_gap when crouched).
func _body_span(world: SimWorld, body: SimEntity) -> Vector2:
	var crouched: bool = body.stance == SimEntity.Stance.CROUCHED
	var radius: float = world.tuning.actor_radius * (MovementSystem.CROUCH_RADIUS_SCALE if crouched else 1.0)
	var feet: float = body.position.y - radius
	return Vector2(feet, feet + (world.tuning.crouch_gap if crouched else world.tuning.actor_height))

## Two drawn bodies inside each other: closer than two radii on the floor plan
## AND their feet-to-head spans overlapping.
func _bodies_inside(world: SimWorld, a: SimEntity, b: SimEntity) -> bool:
	var flat: float = Vector2(a.position.x - b.position.x, a.position.z - b.position.z).length()
	if flat >= world.tuning.actor_radius * 2.0 - 0.5:
		return false
	var span_a: Vector2 = _body_span(world, a)
	var span_b: Vector2 = _body_span(world, b)
	return span_a.x < span_b.y and span_b.x < span_a.y

## Nearest the floor-plan offset comes to zero while it moves from `from` to `to`.
func _flat_gap_along(from: Vector3, to: Vector3) -> float:
	var a: Vector2 = Vector2(from.x, from.z)
	var b: Vector2 = Vector2(to.x, to.z)
	var leg: Vector2 = b - a
	var t: float = 0.0
	if leg.length_squared() > 0.0:
		t = clampf(-a.dot(leg) / leg.length_squared(), 0.0, 1.0)
	return (a + leg * t).length()

## Each row places bodies (x, z, height above rest; what each does from the first
## tick) and runs it. Checked on EVERY tick for every free pair: never inside
## each other, never swapped along x while within two radii across. A body with
## no intent must end exactly where it stood: nobody is moved by a bump.
func _test_bodies_like_walls() -> void:
	var fwd: Vector3 = Vector3(1, 0, 0)
	var back: Vector3 = Vector3(-1, 0, 0)
	var cases: Array[Dictionary] = []
	# (a) head-on at walking pace, every gap from just over a diameter to 90.
	for gap: int in range(41, 91):
		cases.append({"name": "head-on runners %d apart" % gap, "group": "a", "ticks": 12,
			"bodies": [{"x": 500.0, "intent": fwd},
				{"x": 500.0 + gap, "intent": back}]})
	cases.append_array([
		{"name": "b: a runner into a standing body", "ticks": 30, "still": 1,
		 "bodies": [{"x": 500.0, "intent": fwd}, {"x": 600.0}]},
		{"name": "b: a runner glancing a standing body", "ticks": 30, "still": 1,
		 "bodies": [{"x": 500.0, "intent": fwd}, {"x": 600.0, "z": 215.0}]},
		{"name": "c: a running jump at a standing body from 60", "ticks": 30, "still": 1,
		 "bodies": [{"x": 500.0, "intent": fwd, "jump": true}, {"x": 560.0}]},
		{"name": "c: a running jump at a standing body from 120", "ticks": 30, "still": 1,
		 "bodies": [{"x": 500.0, "intent": fwd, "jump": true}, {"x": 620.0}]},
		{"name": "d: falling from 150 onto a standing body", "ticks": 40, "still": 1, "measure_only": true,
		 "bodies": [{"x": 500.0, "dy": 150.0}, {"x": 500.0}]},
		{"name": "e: walking into a crouched body", "ticks": 30, "still": 1,
		 "bodies": [{"x": 500.0, "intent": fwd}, {"x": 600.0, "crouch": true}]},
		{"name": "e: crouch-walking into a standing body", "ticks": 40, "still": 1,
		 "bodies": [{"x": 500.0, "intent": fwd, "crouch": true}, {"x": 600.0}]},
		{"name": "e: a held body is walked through", "ticks": 12, "reach": 1,
		 "bodies": [{"x": 500.0, "intent": fwd}, {"x": 600.0, "held": true}]},
	])
	var failed_a: PackedStringArray = PackedStringArray()
	for case: Dictionary in cases:
		var world: SimWorld = _crowd_world()
		var rest: float = CROWD_FLOOR + world.tuning.actor_radius
		var bodies: Array[SimEntity] = []
		var crouches: Array[SimCommand] = []
		for spec: Dictionary in case["bodies"]:
			var at: Vector3 = Vector3(spec["x"], rest + float(spec.get("dy", 0.0)), float(spec.get("z", 200.0)))
			var body: SimEntity = _add_actor(world, at)
			bodies.append(body)
			if spec.get("crouch", false):
				crouches.append(StanceCommand.crouch(body.id))
		world.step(crouches)
		if not case.has("measure_only"):
			_settle(world) # the faller starts in the air: no settling for it
		var starts: Array[Vector3] = []
		for i: int in bodies.size():
			var spec: Dictionary = case["bodies"][i]
			bodies[i].is_captured = spec.get("held", false)
			starts.append(bodies[i].position)
		var inside: bool = false
		var through: bool = false
		var closest: float = INF
		for tick: int in int(case["ticks"]):
			var commands: Array[SimCommand] = []
			if tick == 0:
				for i: int in bodies.size():
					var spec: Dictionary = case["bodies"][i]
					if spec.has("intent"):
						commands.append(MoveCommand.move(bodies[i].id, spec["intent"], world.tick))
					if spec.get("jump", false):
						commands.append(JumpCommand.jump(bodies[i].id))
			var before: Array[Vector3] = []
			for body: SimEntity in bodies:
				before.append(body.position)
			world.step(commands)
			for i: int in bodies.size():
				for j: int in range(i + 1, bodies.size()):
					if bodies[i].is_captured or bodies[j].is_captured:
						continue
					inside = inside or _bodies_inside(world, bodies[i], bodies[j])
					# Bodies move one at a time in id order, so within a tick the
					# offset of j from i travels two legs: i's step, then j's.
					# Either leg crossing the other's footprint is a pass-through,
					# however far apart the two end up.
					var rel_start: Vector3 = before[j] - before[i]
					var rel_mid: Vector3 = before[j] - bodies[i].position
					var rel_end: Vector3 = bodies[j].position - bodies[i].position
					var crossed: float = minf(_flat_gap_along(rel_start, rel_mid), _flat_gap_along(rel_mid, rel_end))
					var tall: bool = absf(rel_end.y) < world.tuning.actor_height
					through = through or (tall and crossed < world.tuning.actor_radius * 2.0 - 0.5)
					closest = minf(closest, bodies[i].position.distance_to(bodies[j].position))
		var label: String = "walls/%s" % case["name"]
		var unmoved: bool = true
		if case.has("still"):
			var s: int = case["still"]
			unmoved = bodies[s].position == starts[s]
		print("  %s: inside=%s through=%s closest=%.1f unmoved=%s mover_end=%s" % [
			label, inside, through, closest, unmoved, bodies[0].position])
		if case.get("group", "") == "a":
			if inside or through:
				failed_a.append(str(case["name"]))
			continue
		if case.has("still"):
			_check(label + " (the other is not moved)", unmoved, true)
		if case.has("reach"):
			var r: int = case["reach"]
			# Straight through the pen's shared point and out the other side.
			_check(label + " (walks through it)", bodies[0].position.x > bodies[r].position.x
				and absf(bodies[0].position.z - bodies[r].position.z) < 0.001, true)
			continue
		if case.has("measure_only"):
			# Nobody stands on a head: that would be a 180-high step onto
			# balconies the threshold set never allows (D7's one-way drops).
			var top: float = _body_span(world, bodies[1]).y
			_check(label + " (not stood on the head)", _body_span(world, bodies[0]).x < top - 1.0, true)
			continue
		_check(label + " (never inside)", inside, false)
		_check(label + " (never through)", through, false)
	_check("walls/a: head-on runners never pass through (gaps 41-90)", failed_a, PackedStringArray())

## PT10-1: standing up is a question about what is ABOVE the body. Each row puts
## a crouched body (game numbers: radius 20, crouched 10) on the crowd floor next
## to some geometry, releases crouch once, and says whether it stands on that
## same tick; a stood body must end outside everything at full radius.
func _test_stand_up_beside() -> void:
	var rest: float = CROWD_FLOOR + 10.0 # a crouched centre: feet + crouched radius
	var wall: AABB = AABB(Vector3(1000, 0, 0), Vector3(20, 600, 400))
	var fence: AABB = AABB(Vector3(1000, CROWD_FLOOR, 0), Vector3(30, 230, 400)) # the P3-8 slab
	var side: AABB = AABB(Vector3(0, 0, 220), Vector3(2000, 600, 20)) # a wall along x
	# A lid a crouched body clears (top feet+20) and a standing one does not (feet+40).
	var lid: AABB = AABB(Vector3(900, CROWD_FLOOR + 30.0, 0), Vector3(200, 20, 400))
	var cases: Array[Dictionary] = [
		{"name": "open ground", "x": 500.0, "z": 200.0, "add": [], "stands": true},
		{"name": "flush against a wall", "x": 990.0, "z": 200.0, "add": [wall], "stands": true},
		{"name": "5 off a wall", "x": 985.0, "z": 200.0, "add": [wall], "stands": true},
		{"name": "flush against the boundary fence", "x": 990.0, "z": 200.0, "add": [fence], "stands": true},
		{"name": "flush against the fence, far side", "x": 1040.0, "z": 200.0, "add": [fence], "stands": true},
		{"name": "flush in a corner", "x": 990.0, "z": 210.0, "add": [wall, side], "stands": true},
		{"name": "under a lid", "x": 1000.0, "z": 200.0, "add": [lid], "stands": false},
		{"name": "under a lid beside a wall", "x": 990.0, "z": 200.0, "add": [lid, wall], "stands": false},
	]
	for case: Dictionary in cases:
		var world: SimWorld = _crowd_world()
		for box: AABB in case["add"]:
			world.collision.blockers.append(box)
		var body: SimEntity = _add_actor(world, Vector3(case["x"], rest, case["z"]))
		body.stance = SimEntity.Stance.CROUCHED
		body.crouch_intent = true
		_settle(world)
		var label: String = "stand up/%s" % case["name"]
		_check(label + " (crouched first)", body.stance, SimEntity.Stance.CROUCHED)
		_step(world, [StanceCommand.stand(body.id)] as Array[SimCommand])
		var stood: bool = body.stance == SimEntity.Stance.STANDING
		_check(label, stood, case["stands"])
		if stood:
			_check(label + " (outside everything at full radius)",
				world.collision.blocks_segment(body.position, body.position, world.tuning.actor_radius), false)
			_check(label + " (moved at most 10 per axis)",
				absf(body.position.x - case["x"]) <= 10.02 and absf(body.position.z - case["z"]) <= 10.02, true)
	_test_stand_up_real_fence()

## PT10-1: the real boundary fence at 4v4, from both sides: a crouched body
## pressed against it stands the tick crouch is released.
func _test_stand_up_real_fence() -> void:
	var level: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B, MatchLevel.LEVEL_PATH, 4)
	var panel: AABB = AABB()
	for box: AABB in level.collision.blockers:
		if is_equal_approx(box.size.x, 30.0) and is_equal_approx(box.size.y, 230.0) and box.size.z > 400.0:
			panel = box
			break
	_check("stand up/the real fence panel is found", panel.size.z > 400.0, true)
	for west: bool in [true, false]:
		var world: SimWorld = SimWorld.new(1)
		world.configure(level.mode, level.tuning, level.zones, [], level.collision, level.surface)
		world.add_system(MovementSystem.new())
		world.match_phase = SimWorld.MatchPhase.PLAYING
		var x: float = panel.position.x - 10.0 if west else panel.end.x + 10.0
		var body: SimEntity = _add_actor(world, Vector3(x, panel.position.y + 10.0, panel.get_center().z))
		body.stance = SimEntity.Stance.CROUCHED
		body.crouch_intent = true
		_settle(world)
		var label: String = "stand up/real fence, %s side" % ("west" if west else "east")
		_check(label + " (crouched, against it)", body.stance == SimEntity.Stance.CROUCHED
			and absf(body.position.x - x) < 0.01, true)
		_step(world, [StanceCommand.stand(body.id)] as Array[SimCommand])
		_check(label, body.stance, SimEntity.Stance.STANDING)

## PT10-1 (a): every roster slot of both teams at 4v4 crouches on its spawn and
## stands again (the sim has one body; this pins that no slot differs). And a
## crouch held into a phase change does not outlive it (invalidate_intent).
func _test_every_slot_crouches() -> void:
	var level: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B, MatchLevel.LEVEL_PATH, 4)
	var world: SimWorld = SimWorld.new(1)
	world.configure(level.mode, level.tuning, level.zones, level.teams, level.collision, level.surface)
	world.add_system(MovementSystem.new())
	world.match_phase = SimWorld.MatchPhase.PLAYING
	world.populate_roster()
	_settle(world)
	var rows: Array[String] = []
	var want: Array[String] = []
	var crouch: Array[SimCommand] = []
	var stand: Array[SimCommand] = []
	for id: int in world.actor_ids():
		crouch.append(StanceCommand.crouch(id))
		stand.append(StanceCommand.stand(id))
	_step(world, crouch)
	for id: int in world.actor_ids():
		var body: SimEntity = world.get_entity(id)
		rows.append("%s/%d %s" % [body.team, body.slot, SimEntity.Stance.keys()[body.stance]])
		want.append("%s/%d CROUCHED" % [body.team, body.slot])
	_check("slots/all crouch at 4v4", rows, want)
	_check("slots/8 bodies", rows.size(), 8)
	world.invalidate_intent()
	_step(world)
	var after: Array[bool] = []
	for id: int in world.actor_ids():
		var body: SimEntity = world.get_entity(id)
		after.append(body.stance == SimEntity.Stance.STANDING and not body.crouch_intent)
	_check("slots/a phase change drops a held crouch", after.count(false), 0)
	_step(world, crouch)
	_step(world, stand)
	var up: Array[bool] = []
	for id: int in world.actor_ids():
		up.append(world.get_entity(id).stance == SimEntity.Stance.STANDING)
	_check("slots/all stand again", up.count(false), 0)
