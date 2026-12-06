extends SceneTree
## Rule regressions for CaptureSystem. See godot/CLAUDE.md - sim/ only, and
## only logic containing a decision: the capture and release conditions, the
## lockup timeout, and the two safe-room conditions.
##
##   godot --headless --path godot --script res://tests/capture_system_test.gd
##
## Table-driven throughout: one runner per rule family, iterating a list of
## cases. Adding a case is a row, not a function.

const TICKS_PER_SECOND: int = 30
const RANGE: float = 50.0
const HOLD_SECONDS: float = 2.0

## Safe-room variants, all reachable by editing a .tres and touching no code.
const VARIANT_NONE: int = 0 # offers no protection
const VARIANT_B: int = 1 # 5s, pickup-independent - what ships
const VARIANT_A: int = 2 # never expires on its own, ends on pickup
const VARIANT_BOTH: int = 3 # 5s AND ends on pickup

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== CaptureSystem rules ===")
	_test_content_variants_load()
	_test_capture_conditions()
	_test_territory_line()
	_test_safe_room_variants()
	_test_release_conditions()
	_test_timeout()
	_test_escalating_sentences()
	_test_holding_spots()
	_test_every_member_catches_alike()
	_test_contextual_verb()
	_test_standing_on_props()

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

# ---- world construction ----

## Six rooms in a row, each 100 wide, so a position's zone is just its x.
##   0..100 home_a | 100..200 corridor | 200..300 cash_a
##   300..400 home_b | 400..500 jail_a | 500..600 jail_b
## jail_a is owned by team_a and therefore holds team_b's prisoners.
func _make_zone(zone_id: StringName, role: ZoneDef.Role, owner: StringName, x: float) -> ZoneDef:
	var zone: ZoneDef = ZoneDef.new()
	zone.id = zone_id
	zone.role = role
	zone.owner_team = owner
	zone.bounds = AABB(Vector3(x, 0.0, 0.0), Vector3(100.0, 100.0, 100.0))
	return zone

func _apply_variant(zone: ZoneDef, variant: int) -> void:
	match variant:
		VARIANT_B:
			zone.safe_duration_seconds = 5.0
			zone.safe_ends_on_pickup = false
		VARIANT_A:
			zone.safe_duration_seconds = -1.0
			zone.safe_ends_on_pickup = true
		VARIANT_BOTH:
			zone.safe_duration_seconds = 5.0
			zone.safe_ends_on_pickup = true
		_:
			zone.safe_duration_seconds = 0.0
			zone.safe_ends_on_pickup = false

func _build_world(cash_variant: int) -> SimWorld:
	var cash: ZoneDef = _make_zone(&"cash_a", ZoneDef.Role.CASH_ROOM, &"team_a", 200.0)
	_apply_variant(cash, cash_variant)

	var zone_defs: Array[ZoneDef] = [
		_make_zone(&"home_a", ZoneDef.Role.HOME, &"team_a", 0.0),
		_make_zone(&"corridor", ZoneDef.Role.NEUTRAL, &"", 100.0),
		cash,
		_make_zone(&"home_b", ZoneDef.Role.HOME, &"team_b", 300.0),
		_make_zone(&"jail_a", ZoneDef.Role.JAIL, &"team_a", 400.0),
		_make_zone(&"jail_b", ZoneDef.Role.JAIL, &"team_b", 500.0),
	]

	var team_a: TeamDef = TeamDef.new()
	team_a.id = &"team_a"
	team_a.home_zone = &"home_a"
	team_a.jail_zone = &"jail_b" # team_a's captured members are held by team_b
	var team_b: TeamDef = TeamDef.new()
	team_b.id = &"team_b"
	team_b.home_zone = &"home_b"
	team_b.jail_zone = &"jail_a"

	var mode: GameModeDef = GameModeDef.new()
	mode.capture_seconds = HOLD_SECONDS
	var tuning: TuningDef = TuningDef.new()
	tuning.capture_range = RANGE
	tuning.rescue_range = RANGE

	var world: SimWorld = SimWorld.new(1)
	world.configure(mode, tuning, zone_defs, [team_a, team_b])
	world.add_system(CaptureSystem.new())
	# These suites exercise in-round rules, which only run in the live phase.
	world.match_phase = SimWorld.MatchPhase.PLAYING
	return world

func _add_actor(world: SimWorld, team: StringName, at: Vector3) -> SimEntity:
	var actor: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.ACTOR)
	actor.team = team
	actor.position = at
	return world.add_entity(actor)

func _give_carriable(world: SimWorld, holder: SimEntity) -> void:
	var cash: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
	cash.position = holder.position
	world.add_entity(cash)
	cash.carried_by = holder.id
	holder.carrying_id = cash.id

func _run(world: SimWorld, commands: Array[SimCommand]) -> Array[SimEvent]:
	return world.step(commands)

func _idle(world: SimWorld, ticks: int) -> void:
	var none: Array[SimCommand] = []
	for i: int in ticks:
		world.step(none)

# ---- the one interact key ----

## PT10-3: what E means (CaptureSystem.contextual_verb) for a team_a body. In the
## pen holding its team-mates (jail_b, x 500..600) with a held one in rescue range:
## free. On its own ground with an intruder there in capture range: seize. Else
## nothing. Each row: me, my state, then other bodies as [team, position, held].
func _test_contextual_verb() -> void:
	var cases: Array[Dictionary] = [
		{"name": "in own team's pen, held ally in range", "me": Vector3(550, 50, 50),
		 "others": [[&"team_a", Vector3(570, 50, 50), true]], "want": &"free"},
		{"name": "in own team's pen, held ally out of range", "me": Vector3(510, 50, 50),
		 "others": [[&"team_a", Vector3(590, 50, 50), true]], "want": &""},
		{"name": "in own team's pen, ally there not held", "me": Vector3(550, 50, 50),
		 "others": [[&"team_a", Vector3(570, 50, 50), false]], "want": &""},
		{"name": "held ally in range but I am outside the pen", "me": Vector3(495, 50, 50),
		 "others": [[&"team_a", Vector3(505, 50, 50), true]], "want": &""},
		{"name": "own ground, intruder in range", "me": Vector3(50, 50, 50),
		 "others": [[&"team_b", Vector3(60, 50, 50), false]], "want": &"seize"},
		{"name": "own ground, intruder out of range", "me": Vector3(5, 50, 50),
		 "others": [[&"team_b", Vector3(95, 50, 50), false]], "want": &""},
		{"name": "own ground, enemy just over the line", "me": Vector3(95, 50, 50),
		 "others": [[&"team_b", Vector3(105, 50, 50), false]], "want": &""},
		{"name": "enemy ground, enemy in range", "me": Vector3(350, 50, 50),
		 "others": [[&"team_b", Vector3(360, 50, 50), false]], "want": &""},
		{"name": "own ground, team-mate in range", "me": Vector3(50, 50, 50),
		 "others": [[&"team_a", Vector3(60, 50, 50), false]], "want": &""},
		{"name": "held actor", "me": Vector3(550, 50, 50), "held": true,
		 "others": [[&"team_a", Vector3(570, 50, 50), true]], "want": &""},
		{"name": "free wins over seize", "me": Vector3(550, 50, 50),
		 "others": [[&"team_b", Vector3(540, 50, 50), false], [&"team_a", Vector3(570, 50, 50), true]],
		 "want": &"free"},
	]
	for case: Dictionary in cases:
		var world: SimWorld = _build_world(VARIANT_NONE)
		var me: SimEntity = _add_actor(world, &"team_a", case["me"])
		me.is_captured = bool(case.get("held", false))
		for other: Array in case["others"]:
			var body: SimEntity = _add_actor(world, other[0], other[1])
			body.is_captured = other[2]
		_check("interact key/%s" % case["name"], CaptureSystem.contextual_verb(world, me.id), case["want"])

# ---- capture conditions ----

## Each row is one condition from the original handle_lock.
func _test_capture_conditions() -> void:
	var cases: Array[Dictionary] = [
		{"name": "captures intruder on own home ground",
		 "captor": Vector3(50, 50, 50), "target": Vector3(60, 50, 50),
		 "captor_team": &"team_a", "target_team": &"team_b", "expect": true},
		{"name": "rejects a target on unowned ground next door",
		 "captor": Vector3(95, 50, 50), "target": Vector3(105, 50, 50),
		 "captor_team": &"team_a", "target_team": &"team_b", "expect": false},
		{"name": "rejects beyond capture range",
		 "captor": Vector3(5, 50, 50), "target": Vector3(95, 50, 50),
		 "captor_team": &"team_a", "target_team": &"team_b", "expect": false},
		{"name": "rejects a teammate",
		 "captor": Vector3(50, 50, 50), "target": Vector3(60, 50, 50),
		 "captor_team": &"team_a", "target_team": &"team_a", "expect": false},
		{"name": "rejects on neutral ground",
		 "captor": Vector3(150, 50, 50), "target": Vector3(160, 50, 50),
		 "captor_team": &"team_a", "target_team": &"team_b", "expect": false},
		{"name": "rejects on enemy ground",
		 "captor": Vector3(350, 50, 50), "target": Vector3(360, 50, 50),
		 "captor_team": &"team_a", "target_team": &"team_b", "expect": false},
		# Guards camping the pen would make rescue impossible by design.
		{"name": "rejects inside own jail",
		 "captor": Vector3(450, 50, 50), "target": Vector3(460, 50, 50),
		 "captor_team": &"team_a", "target_team": &"team_b", "expect": false},
	]

	for case: Dictionary in cases:
		var world: SimWorld = _build_world(VARIANT_NONE)
		var captor: SimEntity = _add_actor(world, case["captor_team"], case["captor"])
		var target: SimEntity = _add_actor(world, case["target_team"], case["target"])
		_run(world, [CaptureCommand.capture(captor.id, target.id)])
		_check("capture/%s" % case["name"], target.is_captured, case["expect"])

	# Conditions that need pre-existing capture state.
	var world_a: SimWorld = _build_world(VARIANT_NONE)
	var captor_a: SimEntity = _add_actor(world_a, &"team_a", Vector3(50, 50, 50))
	var target_a: SimEntity = _add_actor(world_a, &"team_b", Vector3(60, 50, 50))
	captor_a.is_captured = true
	_run(world_a, [CaptureCommand.capture(captor_a.id, target_a.id)])
	_check("capture/a held actor cannot capture", target_a.is_captured, false)

	var world_b: SimWorld = _build_world(VARIANT_NONE)
	var captor_b: SimEntity = _add_actor(world_b, &"team_a", Vector3(50, 50, 50))
	var target_b: SimEntity = _add_actor(world_b, &"team_b", Vector3(60, 50, 50))
	_run(world_b, [CaptureCommand.capture(captor_b.id, target_b.id)])
	var jailed_at: Vector3 = target_b.position
	_check("capture/moves target to the holding pen",
		world_b.zone_at(jailed_at).id, &"jail_a")
	_check("capture/sets the lockup clock",
		target_b.capture_ticks_remaining, int(HOLD_SECONDS * TICKS_PER_SECOND))

	# A held actor cannot keep hold of anything.
	var world_c: SimWorld = _build_world(VARIANT_NONE)
	var captor_c: SimEntity = _add_actor(world_c, &"team_a", Vector3(50, 50, 50))
	var target_c: SimEntity = _add_actor(world_c, &"team_b", Vector3(60, 50, 50))
	_give_carriable(world_c, target_c)
	var events: Array[SimEvent] = _run(world_c, [CaptureCommand.capture(captor_c.id, target_c.id)])
	_check("capture/breaks the target's grip", target_c.is_carrying(), false)
	_check("capture/announces the dropped carriable",
		_has_event(events, CaptureEvent.KIND_CARRIABLE_RELEASED), true)

	_test_crouch_rule()

## The crouch rule (PT6-5): under LOW_CATCH a crouched target needs a crouched
## captor; under SNEAK (the default, and a world with no mode) stance never
## matters to a seizure.
func _test_crouch_rule() -> void:
	var sneak: int = GameModeDef.CrouchRule.SNEAK
	var low: int = GameModeDef.CrouchRule.LOW_CATCH
	var up: SimEntity.Stance = SimEntity.Stance.STANDING
	var down: SimEntity.Stance = SimEntity.Stance.CROUCHED
	var cases: Array[Dictionary] = [
		{"name": "sneak: standing seizes standing", "rule": sneak, "captor": up, "target": up, "expect": true},
		{"name": "sneak: standing seizes crouched", "rule": sneak, "captor": up, "target": down, "expect": true},
		{"name": "sneak: crouched seizes standing", "rule": sneak, "captor": down, "target": up, "expect": true},
		{"name": "sneak: crouched seizes crouched", "rule": sneak, "captor": down, "target": down, "expect": true},
		{"name": "low: standing seizes standing", "rule": low, "captor": up, "target": up, "expect": true},
		{"name": "low: standing cannot seize crouched", "rule": low, "captor": up, "target": down, "expect": false},
		{"name": "low: crouched seizes standing", "rule": low, "captor": down, "target": up, "expect": true},
		{"name": "low: crouched seizes crouched", "rule": low, "captor": down, "target": down, "expect": true},
		{"name": "no mode: standing seizes crouched", "rule": -1, "captor": up, "target": down, "expect": true},
		# PT10-2: bots and players alike. is_bot is presentation's flag; no rule
		# reads it, so a bot on either side gets the same answer as a player.
		{"name": "low: standing bot cannot seize crouched player", "rule": low, "captor": up, "target": down,
		 "captor_bot": true, "expect": false},
		{"name": "low: crouched bot seizes crouched player", "rule": low, "captor": down, "target": down,
		 "captor_bot": true, "expect": true},
		{"name": "low: standing player cannot seize crouched bot", "rule": low, "captor": up, "target": down,
		 "target_bot": true, "expect": false},
		{"name": "low: crouched bot seizes crouched bot", "rule": low, "captor": down, "target": down,
		 "captor_bot": true, "target_bot": true, "expect": true},
	]
	for case: Dictionary in cases:
		var world: SimWorld = _build_world(VARIANT_NONE)
		if int(case["rule"]) < 0:
			world.mode = null
		else:
			world.mode.crouch_rule = int(case["rule"]) as GameModeDef.CrouchRule
		var captor: SimEntity = _add_actor(world, &"team_a", Vector3(50, 50, 50))
		var target: SimEntity = _add_actor(world, &"team_b", Vector3(60, 50, 50))
		captor.stance = case["captor"]
		target.stance = case["target"]
		captor.is_bot = bool(case.get("captor_bot", false))
		target.is_bot = bool(case.get("target_bot", false))
		_run(world, [CaptureCommand.capture(captor.id, target.id)])
		_check("crouch rule/%s" % case["name"], target.is_captured, case["expect"])
	_test_crouch_on_the_seize_tick()

## PT7-2: a crouch pressed on the very tick a defender seizes. Seizures are
## resolved with the commands, before movement sets the stance, so before the
## fix the first case was seized standing. Movement runs too, so the stance the
## tick ends in is checked as well. Batch order must not matter: on the host a
## player's commands come before the bots', a guest's after the host's.
func _test_crouch_on_the_seize_tick() -> void:
	var sneak: int = GameModeDef.CrouchRule.SNEAK
	var low: int = GameModeDef.CrouchRule.LOW_CATCH
	var cases: Array[Dictionary] = [
		{"name": "low: target crouches that tick, after the seize in the batch", "rule": low,
		 "target_cmd": "crouch", "first": "seize", "expect": false, "target_ends_low": true},
		{"name": "low: target crouches that tick, before the seize in the batch", "rule": low,
		 "target_cmd": "crouch", "first": "stance", "expect": false, "target_ends_low": true},
		{"name": "low: a carrier pressing crouch that tick is seized", "rule": low,
		 "target_cmd": "crouch", "carry": true, "first": "stance", "expect": true},
		{"name": "low: both crouch that tick, the crouched captor seizes", "rule": low,
		 "target_cmd": "crouch", "captor_cmd": "crouch", "first": "seize", "expect": true},
		{"name": "low: a captor crouching that tick seizes a standing target", "rule": low,
		 "captor_cmd": "crouch", "first": "seize", "expect": true},
		{"name": "low: a crouched target asking to stand that tick is still low", "rule": low,
		 "target_low": true, "target_cmd": "stand", "first": "seize", "expect": false},
		{"name": "low: a crouch held from an earlier tick counts", "rule": low,
		 "target_intent": true, "first": "seize", "expect": false},
		{"name": "sneak: crouching that tick changes nothing", "rule": sneak,
		 "target_cmd": "crouch", "first": "stance", "expect": true},
	]
	for case: Dictionary in cases:
		var world: SimWorld = _build_world(VARIANT_NONE)
		world.add_system(MovementSystem.new())
		world.mode.crouch_rule = int(case["rule"]) as GameModeDef.CrouchRule
		var captor: SimEntity = _add_actor(world, &"team_a", Vector3(50, 50, 50))
		var target: SimEntity = _add_actor(world, &"team_b", Vector3(60, 50, 50))
		if case.get("carry", false):
			_give_carriable(world, target)
		if case.get("target_low", false):
			target.stance = SimEntity.Stance.CROUCHED
			target.crouch_intent = true
		target.crouch_intent = target.crouch_intent or bool(case.get("target_intent", false))
		var stances: Array[SimCommand] = []
		for who: Array in [[captor, case.get("captor_cmd", "")], [target, case.get("target_cmd", "")]]:
			var body: SimEntity = who[0]
			if who[1] == "crouch":
				stances.append(StanceCommand.crouch(body.id))
			elif who[1] == "stand":
				stances.append(StanceCommand.stand(body.id))
		var seize: Array[SimCommand] = [CaptureCommand.capture(captor.id, target.id)]
		var batch: Array[SimCommand] = []
		if case["first"] == "seize":
			batch.append_array(seize)
			batch.append_array(stances)
		else:
			batch.append_array(stances)
			batch.append_array(seize)
		_run(world, batch)
		_check("seize tick/%s" % case["name"], target.is_captured, case["expect"])
		if case.has("target_ends_low"):
			_check("seize tick/%s, and ends the tick crouched" % case["name"],
				target.stance == SimEntity.Stance.CROUCHED, case["target_ends_low"])
		if case["name"] == cases[0]["name"]:
			_check("seize tick/the batch is forgotten after the step",
				world.commands_this_tick().is_empty(), true)

## The territory line (P3-8): a strip of five zones with real walls, x only.
##   0..100 house_a | 100..200 yard_a | 200..300 yard_b | 300..400 house_b
##   400..500 pen_a (team_a's jail, holding team_b's prisoners)
## A house wall at x 98..102 and the fence at x 198..202, each with a doorway
## at z 40..60. Positions sit 20 off the floor like a body's.
func _build_line_world() -> SimWorld:
	var zone_defs: Array[ZoneDef] = [
		_make_zone(&"house_a", ZoneDef.Role.HOME, &"team_a", 0.0),
		_make_zone(&"yard_a", ZoneDef.Role.HOME, &"team_a", 100.0),
		_make_zone(&"yard_b", ZoneDef.Role.HOME, &"team_b", 200.0),
		_make_zone(&"house_b", ZoneDef.Role.HOME, &"team_b", 300.0),
		_make_zone(&"pen_a", ZoneDef.Role.JAIL, &"team_a", 400.0),
	]
	var team_a: TeamDef = TeamDef.new()
	team_a.id = &"team_a"
	team_a.jail_zone = &"pen_b"
	var team_b: TeamDef = TeamDef.new()
	team_b.id = &"team_b"
	team_b.jail_zone = &"pen_a"
	var mode: GameModeDef = GameModeDef.new()
	mode.capture_seconds = HOLD_SECONDS
	var tuning: TuningDef = TuningDef.new()
	tuning.capture_range = RANGE
	var world: SimWorld = SimWorld.new(1)
	world.configure(mode, tuning, zone_defs, [team_a, team_b])
	# Set after configure: the load gate would judge this rig as a level.
	var walls: WorldCollisionDef = WorldCollisionDef.new()
	for x: float in [98.0, 198.0]:
		walls.blockers.append(AABB(Vector3(x, 0.0, 0.0), Vector3(4.0, 100.0, 40.0)))
		walls.blockers.append(AABB(Vector3(x, 0.0, 60.0), Vector3(4.0, 100.0, 40.0)))
	world.collision = walls
	world.add_system(CaptureSystem.new())
	world.match_phase = SimWorld.MatchPhase.PLAYING
	return world

func _test_territory_line() -> void:
	var a: StringName = &"team_a"
	var b: StringName = &"team_b"
	var cases: Array[Dictionary] = [
		{"name": "defender seizes an intruder in its yard",
		 "captor": Vector3(140, 20, 20), "target": Vector3(160, 20, 20),
		 "captor_team": a, "target_team": b, "expect": true},
		{"name": "defender seizes an intruder in its house",
		 "captor": Vector3(40, 20, 20), "target": Vector3(60, 20, 20),
		 "captor_team": a, "target_team": b, "expect": true},
		{"name": "from the house through the doorway to the yard",
		 "captor": Vector3(85, 20, 50), "target": Vector3(115, 20, 50),
		 "captor_team": a, "target_team": b, "expect": true},
		{"name": "not through the house wall",
		 "captor": Vector3(85, 20, 20), "target": Vector3(115, 20, 20),
		 "captor_team": a, "target_team": b, "expect": false},
		{"name": "up to the fence's own face",
		 "captor": Vector3(170, 20, 80), "target": Vector3(196, 20, 80),
		 "captor_team": a, "target_team": b, "expect": true},
		{"name": "not an intruder still on its own side of the gate",
		 "captor": Vector3(190, 20, 50), "target": Vector3(210, 20, 50),
		 "captor_team": a, "target_team": b, "expect": false},
		{"name": "both in the gate, on the defender's side",
		 "captor": Vector3(185, 20, 50), "target": Vector3(195, 20, 50),
		 "captor_team": a, "target_team": b, "expect": true},
		{"name": "both in the gate, on the other side",
		 "captor": Vector3(205, 20, 50), "target": Vector3(215, 20, 50),
		 "captor_team": a, "target_team": b, "expect": false},
		{"name": "the other family seizes on its own side of the gate",
		 "captor": Vector3(215, 20, 50), "target": Vector3(205, 20, 50),
		 "captor_team": b, "target_team": a, "expect": true},
		{"name": "the other family not across the line",
		 "captor": Vector3(210, 20, 50), "target": Vector3(190, 20, 50),
		 "captor_team": b, "target_team": a, "expect": false},
		{"name": "never in the defender's own jail",
		 "captor": Vector3(440, 20, 20), "target": Vector3(460, 20, 20),
		 "captor_team": a, "target_team": b, "expect": false},
	]
	for case: Dictionary in cases:
		var world: SimWorld = _build_line_world()
		var captor: SimEntity = _add_actor(world, case["captor_team"], case["captor"])
		var target: SimEntity = _add_actor(world, case["target_team"], case["target"])
		_run(world, [CaptureCommand.capture(captor.id, target.id)])
		_check("line/%s" % case["name"], target.is_captured, case["expect"])

func _has_event(events: Array[SimEvent], kind: StringName) -> bool:
	for event: SimEvent in events:
		if event.kind == kind:
			return true
	return false

# ---- safe rooms ----

## The three shipping-relevant configurations, each purely a content change.
## `wait` is seconds spent in the room before the capture attempt.
func _test_safe_room_variants() -> void:
	var cases: Array[Dictionary] = [
		# Variant B: 5s, pickup-independent. What ships.
		{"name": "B/protected on arrival", "variant": VARIANT_B,
		 "wait": 0.0, "carrying": false, "expect": false},
		{"name": "B/still protected just before expiry", "variant": VARIANT_B,
		 "wait": 4.9, "carrying": false, "expect": false},
		{"name": "B/capturable once the timer runs out", "variant": VARIANT_B,
		 "wait": 5.0, "carrying": false, "expect": true},
		{"name": "B/carrying does not end protection", "variant": VARIANT_B,
		 "wait": 1.0, "carrying": true, "expect": false},
		# Variant A: no timer at all, ended only by the grab.
		{"name": "A/protected indefinitely while empty-handed", "variant": VARIANT_A,
		 "wait": 30.0, "carrying": false, "expect": false},
		{"name": "A/the grab ends protection", "variant": VARIANT_A,
		 "wait": 0.0, "carrying": true, "expect": true},
		# Both conditions live at once: whichever fires first ends it.
		{"name": "both/protected while empty-handed and inside the timer",
		 "variant": VARIANT_BOTH, "wait": 1.0, "carrying": false, "expect": false},
		{"name": "both/the grab ends it early", "variant": VARIANT_BOTH,
		 "wait": 1.0, "carrying": true, "expect": true},
		{"name": "both/the timer ends it when no grab happens",
		 "variant": VARIANT_BOTH, "wait": 5.0, "carrying": false, "expect": true},
		# A room configured with neither condition protects nobody.
		{"name": "none/offers no protection at all", "variant": VARIANT_NONE,
		 "wait": 0.0, "carrying": false, "expect": true},
	]

	for case: Dictionary in cases:
		var world: SimWorld = _build_world(case["variant"])
		# cash_a is owned by team_a, so team_a may capture there; team_b's
		# raider is the one the room protects.
		var captor: SimEntity = _add_actor(world, &"team_a", Vector3(250, 50, 50))
		var target: SimEntity = _add_actor(world, &"team_b", Vector3(260, 50, 50))
		if case["carrying"]:
			_give_carriable(world, target)
		_idle(world, int(round(float(case["wait"]) * TICKS_PER_SECOND)))
		_run(world, [CaptureCommand.capture(captor.id, target.id)])
		_check("safe/%s" % case["name"], target.is_captured, case["expect"])

	# Leaving and returning restarts the grant: a timed room is a repeatable
	# tactic, not a once-per-round consumable.
	var world_r: SimWorld = _build_world(VARIANT_B)
	var captor_r: SimEntity = _add_actor(world_r, &"team_a", Vector3(250, 50, 50))
	var target_r: SimEntity = _add_actor(world_r, &"team_b", Vector3(260, 50, 50))
	_idle(world_r, 5 * TICKS_PER_SECOND) # burn the whole grant
	target_r.position = Vector3(150, 50, 50) # step out to the corridor
	_idle(world_r, 1)
	target_r.position = Vector3(260, 50, 50) # and back in
	_run(world_r, [CaptureCommand.capture(captor_r.id, target_r.id)])
	_check("safe/re-entry restarts protection", target_r.is_captured, false)

# ---- release ----

func _test_release_conditions() -> void:
	var cases: Array[Dictionary] = [
		{"name": "ally in the pen frees the prisoner",
		 "rescuer": Vector3(450, 50, 50), "team": &"team_b",
		 "rescuer_held": false, "target_held": true, "expect": true},
		{"name": "rejects from outside the pen",
		 "rescuer": Vector3(350, 50, 50), "team": &"team_b",
		 "rescuer_held": false, "target_held": true, "expect": false},
		{"name": "rejects an enemy opening the door",
		 "rescuer": Vector3(450, 50, 50), "team": &"team_a",
		 "rescuer_held": false, "target_held": true, "expect": false},
		{"name": "rejects when the target is not held",
		 "rescuer": Vector3(450, 50, 50), "team": &"team_b",
		 "rescuer_held": false, "target_held": false, "expect": false},
		{"name": "a held actor cannot free anyone",
		 "rescuer": Vector3(450, 50, 50), "team": &"team_b",
		 "rescuer_held": true, "target_held": true, "expect": false},
	]

	for case: Dictionary in cases:
		var world: SimWorld = _build_world(VARIANT_NONE)
		var prisoner: SimEntity = _add_actor(world, &"team_b", Vector3(455, 50, 50))
		var rescuer: SimEntity = _add_actor(world, case["team"], case["rescuer"])
		if case["target_held"]:
			prisoner.is_captured = true
			prisoner.capture_ticks_remaining = 999
		if case["rescuer_held"]:
			rescuer.is_captured = true
		_run(world, [CaptureCommand.release(rescuer.id, prisoner.id)])
		var freed: bool = case["target_held"] and not prisoner.is_captured
		_check("release/%s" % case["name"], freed, case["expect"])

	# Out of range, inside the same pen.
	var world_far: SimWorld = _build_world(VARIANT_NONE)
	var prisoner_far: SimEntity = _add_actor(world_far, &"team_b", Vector3(405, 50, 50))
	var rescuer_far: SimEntity = _add_actor(world_far, &"team_b", Vector3(495, 50, 50))
	prisoner_far.is_captured = true
	prisoner_far.capture_ticks_remaining = 999
	_run(world_far, [CaptureCommand.release(rescuer_far.id, prisoner_far.id)])
	_check("release/rejects beyond rescue range", prisoner_far.is_captured, true)

# ---- timeout ----

func _test_timeout() -> void:
	var hold_ticks: int = int(HOLD_SECONDS * TICKS_PER_SECOND)
	var world: SimWorld = _build_world(VARIANT_NONE)
	var captor: SimEntity = _add_actor(world, &"team_a", Vector3(50, 50, 50))
	var target: SimEntity = _add_actor(world, &"team_b", Vector3(60, 50, 50))
	_run(world, [CaptureCommand.capture(captor.id, target.id)])

	_idle(world, hold_ticks - 1)
	_check("timeout/still held one tick short", target.is_captured, true)
	var events: Array[SimEvent] = _run(world, [])
	_check("timeout/released when the clock runs out", target.is_captured, false)
	_check("timeout/announces the release",
		_has_event(events, CaptureEvent.KIND_RELEASED), true)

# ---- content ----

## The shipping .tres must actually parse and carry variant B, since the whole
## point of the two conditions is that a designer can retune them without code.
func _test_content_variants_load() -> void:
	var zone: ZoneDef = load("res://content/zones/cash_room_a.tres") as ZoneDef
	_check("content/cash room loads", zone != null, true)
	if zone == null:
		return
	_check("content/ships variant B duration", zone.safe_duration_seconds, 5.0)
	_check("content/ships variant B pickup rule", zone.safe_ends_on_pickup, false)
	_check("content/is a cash room", zone.role, ZoneDef.Role.CASH_ROOM)
	_check("content/grants safety", zone.grants_safety(), true)

# ---- repeat offenders ----

## Being caught twice must cost more than being caught once.
##
## Otherwise the pen is a slow respawn, and the cheapest way to play is to throw
## yourself at the vault until something sticks. The sentence is short on
## purpose - rescue is the real way out and the timer is only the fallback - so
## the deterrent has to come from repetition rather than from length.
func _test_escalating_sentences() -> void:
	var world: SimWorld = _build_world(VARIANT_NONE)
	world.mode.capture_escalation_seconds = 5.0
	var guard: SimEntity = _add_actor(world, &"team_a", Vector3(0, 0, 0))
	var raider: SimEntity = _add_actor(world, &"team_b", Vector3(10, 0, 0))

	_run(world, [CaptureCommand.capture(guard.id, raider.id)] as Array[SimCommand])
	_check("repeat/a first sentence is the base one",
		raider.capture_ticks_remaining, SimWorld.seconds_to_ticks(HOLD_SECONDS))
	_check("repeat/and the offence is remembered", raider.captures_this_round, 1)

	# Freed, and caught again in the same round.
	raider.is_captured = false
	raider.capture_ticks_remaining = 0
	raider.captured_on_tick = -1
	raider.position = Vector3(10, 0, 0)
	_run(world, [CaptureCommand.capture(guard.id, raider.id)] as Array[SimCommand])
	_check("repeat/the second costs the escalation on top",
		raider.capture_ticks_remaining, SimWorld.seconds_to_ticks(HOLD_SECONDS + 5.0))
	_check("repeat/and the count keeps up", raider.captures_this_round, 2)

	# Escalation off is the default, and must stay a flat sentence.
	var flat: SimWorld = _build_world(VARIANT_NONE)
	var warden: SimEntity = _add_actor(flat, &"team_a", Vector3(0, 0, 0))
	var thief: SimEntity = _add_actor(flat, &"team_b", Vector3(10, 0, 0))
	thief.captures_this_round = 4
	_run(flat, [CaptureCommand.capture(warden.id, thief.id)] as Array[SimCommand])
	_check("repeat/with escalation off every sentence is the same",
		thief.capture_ticks_remaining, SimWorld.seconds_to_ticks(HOLD_SECONDS))

# ---- holding spots (PT6-2) ----

## The real house: both pens, the baked walkable surface and the pen's bars.
const LOT_CENTRE: Vector2 = Vector2(3640.0, 1860.0)

## One level for every house world, with its baked walkable surface (building the
## surface from the geometry each time took the suite past verify's 180 s).
var _house_level: GreyBoxLevel = null

func _house_world() -> SimWorld:
	if _house_level == null:
		_house_level = GreyBoxLevel.new()
	var level: GreyBoxLevel = _house_level
	var world: SimWorld = SimWorld.new(3)
	world.configure(level.mode, level.tuning, level.zones, level.teams, level.collision, level.surface)
	world.add_system(CaptureSystem.new())
	world.match_phase = SimWorld.MatchPhase.PLAYING
	return world

## Seizes `count` members of `team` one after another, through the seize itself,
## and returns where each was put, in order.
func _jail_in_turn(world: SimWorld, team: StringName, count: int) -> Array[Vector3]:
	var system: CaptureSystem = CaptureSystem.new()
	var other: StringName = &"team_b" if team == &"team_a" else &"team_a"
	var captor: SimEntity = _add_actor(world, other, Vector3.ZERO)
	var placed: Array[Vector3] = []
	for i: int in count:
		var prisoner: SimEntity = _add_actor(world, team, Vector3.ZERO)
		system._seize(world, captor, prisoner)
		placed.append(prisoner.position)
	return placed

## One to four prisoners in each pen: every one on its own spot, the spots
## apart by the tuning's spacing, on the pen's floor and inside its bars, the
## other house's pen the half-turned twin, the same on a second run; and a freed
## prisoner's spot is the next one handed out.
func _test_holding_spots() -> void:
	var world: SimWorld = _house_world()
	var spacing: float = world.tuning.jail_spot_spacing
	var lift: Vector3 = Vector3(0.0, CaptureSystem.REACH_LIFT, 0.0)
	_check("spots/spacing comes from the tuning", spacing, 70.0)
	var placed_by_team: Dictionary[StringName, Array] = {}
	for team: StringName in [&"team_a", &"team_b"] as Array[StringName]:
		var jail: ZoneDef = CaptureSystem.new()._jail_for(world, team)
		var spots: Array[Vector3] = CaptureSystem.new().holding_spots(world, jail)
		_check("spots/%s pen offers a spot per member of a 4v4 squad" % team, spots.size(), 4)
		for count: int in [1, 2, 3, 4]:
			var label: String = "spots/%s %d held" % [team, count]
			var fresh: SimWorld = _house_world()
			var placed: Array[Vector3] = _jail_in_turn(fresh, team, count)
			var faults: PackedStringArray = PackedStringArray()
			for i: int in placed.size():
				var p: Vector3 = placed[i]
				if not jail.contains_point(p):
					faults.append("%d outside the jail" % i)
				if absf(p.y - placed[0].y) > 0.01:
					faults.append("%d off the pen's floor" % i)
				if fresh.collision.blocks_segment(placed[0] + lift, p + lift):
					faults.append("%d behind the bars" % i)
				for j: int in range(i + 1, placed.size()):
					var gap: float = Vector2(p.x - placed[j].x, p.z - placed[j].z).length()
					if gap < spacing:
						faults.append("%d-%d only %.0f apart" % [i, j, gap])
			_check(label, ", ".join(faults), "")
			_check("%s same on a second run" % label, _jail_in_turn(_house_world(), team, count), placed)
			if count == 4:
				placed_by_team[team] = placed
	# team_a's prisoners are held in house B, team_b's in house A.
	var unmirrored: PackedStringArray = PackedStringArray()
	var a: Array = placed_by_team.get(&"team_a", [])
	var b: Array = placed_by_team.get(&"team_b", [])
	for i: int in mini(a.size(), b.size()):
		var pa: Vector3 = a[i]
		var pb: Vector3 = b[i]
		var twin: Vector3 = Vector3(2.0 * LOT_CENTRE.x - pa.x, pa.y, 2.0 * LOT_CENTRE.y - pa.z)
		if not pb.is_equal_approx(twin):
			unmirrored.append("spot %d: %s vs %s" % [i, pa, pb])
	_check("spots/the pens are half-turned twins", ", ".join(unmirrored), "")

	# Three held, the second freed, a fourth caught: the freed spot, and nobody moves.
	var again: SimWorld = _house_world()
	var system: CaptureSystem = CaptureSystem.new()
	var guard: SimEntity = _add_actor(again, &"team_a", Vector3.ZERO)
	var held: Array[SimEntity] = []
	for i: int in 3:
		var prisoner: SimEntity = _add_actor(again, &"team_b", Vector3.ZERO)
		system._seize(again, guard, prisoner)
		held.append(prisoner)
	var before: Array[Vector3] = [held[0].position, held[2].position]
	var freed_at: Vector3 = held[1].position
	system._free(again, held[1], SimEntity.NO_ENTITY, CaptureEvent.REASON_TIMEOUT)
	held[1].position = Vector3.ZERO # walked out
	var late: SimEntity = _add_actor(again, &"team_b", Vector3.ZERO)
	system._seize(again, guard, late)
	_check("spots/a freed spot is handed out next", late.position, freed_at)
	_check("spots/the others stay put", [held[0].position, held[2].position], before)

## One stair tread's rise (build_house.gd STEP).
const TREAD_RISE: float = 30.0

## PT9-5: every family member catches alike. The real house at 4v4, so all four
## roster slots (dad, mom, son, daughter) exist; each team_a slot seizes each
## team_b slot on team_a's front lawn, at 60 / 79 / 80 / 81 / 100 along the
## spawn row, standing or crouched (a crouched body's centre sits lower, as
## MovementSystem puts it), under both crouch rules; plus a captor one stair
## tread above its target. Expected: a seize iff the bodies' centres are within
## capture_range (flat within capture_reach_up in height, PT10-4, else 3D) and
## the crouch rule allows it, the same for every pair.
## The sim has one body size and reads no member: this pins that.
func _test_every_member_catches_alike() -> void:
	var level: GreyBoxLevel = GreyBoxLevel.new(GreyBoxLevel.SafeVariant.B, GreyBoxLevel.LEVEL_PATH, 4)
	var reach: float = level.tuning.capture_range
	_check("members/capture_range is the one reach", reach, 80.0)
	var drop: float = level.tuning.actor_radius * (1.0 - MovementSystem.CROUCH_RADIUS_SCALE)
	var team_a: TeamDef = level.teams.filter(func(t: TeamDef) -> bool: return t.id == &"team_a")[0]
	var base: Vector3 = team_a.spawn_point_for_slot(0)
	var along: Vector3 = team_a.spawn_point_for_slot(1) - base
	along = Vector3(along.x, 0.0, along.z).normalized()
	var distances: Array[float] = [60.0, 79.0, 80.0, 81.0, 100.0]
	var sneak: int = GameModeDef.CrouchRule.SNEAK
	var low: int = GameModeDef.CrouchRule.LOW_CATCH
	# rule, captor crouched, target crouched, captor raised (one tread above)
	var rows: Array[Array] = [
		[sneak, false, false, 0.0], [sneak, false, true, 0.0], [sneak, true, false, 0.0], [sneak, true, true, 0.0],
		[low, false, false, 0.0], [low, false, true, 0.0], [low, true, false, 0.0], [low, true, true, 0.0],
		[sneak, false, false, TREAD_RISE],
	]
	var signatures: Dictionary[String, bool] = {}
	# One world; a fresh roster per case (populate_roster clears the last one).
	var world: SimWorld = SimWorld.new(3)
	world.configure(level.mode, level.tuning, level.zones, level.teams, level.collision)
	world.add_system(CaptureSystem.new())
	world.match_phase = SimWorld.MatchPhase.PLAYING
	for captor_slot: int in 4:
		for target_slot: int in 4:
			var signature: String = ""
			for row: Array in rows:
				var rule: int = row[0]
				var captor_low: bool = row[1]
				var target_low: bool = row[2]
				var raised: float = row[3]
				var got: Array[bool] = []
				var want: Array[bool] = []
				for d: float in distances:
					world.mode.crouch_rule = rule as GameModeDef.CrouchRule
					world.populate_roster()
					var captor: SimEntity = null
					var target: SimEntity = null
					for id: int in world.sorted_entity_ids():
						var e: SimEntity = world.entities[id]
						if e.is_actor() and e.team == &"team_a" and e.slot == captor_slot:
							captor = e
						elif e.is_actor() and e.team == &"team_b" and e.slot == target_slot:
							target = e
					captor.position = base + Vector3.UP * (raised - (drop if captor_low else 0.0))
					target.position = base + along * d - Vector3.UP * (drop if target_low else 0.0)
					if captor_low:
						captor.stance = SimEntity.Stance.CROUCHED
					if target_low:
						target.stance = SimEntity.Stance.CROUCHED
					_run(world, [CaptureCommand.capture(captor.id, target.id)])
					got.append(target.is_captured)
					# PT10-4: within capture_reach_up in height the reach is flat.
					var rise: float = raised + (drop if target_low else 0.0) - (drop if captor_low else 0.0)
					var centres: float = d if absf(rise) <= level.tuning.capture_reach_up \
						else Vector2(d, rise).length()
					want.append(centres <= reach and not (rule == low and target_low and not captor_low))
				var label: String = "members/slot %d seizes slot %d, %s%s%s%s" % [captor_slot, target_slot,
					"low catch" if rule == low else "sneak", ", captor crouched" if captor_low else "",
					", target crouched" if target_low else "", ", one tread above" if raised > 0.0 else ""]
				_check(label, got, want)
				signature += str(got)
			signatures[signature] = true
	_check("members/all 16 pairs give the same outcomes", signatures.size(), 1)

# ---- standing on props (PT10-4) ----

## The real house's yard tables (model `yard_table`, top 120), one per yard.
func _yard_tables(level: GreyBoxLevel) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for prop: PropPlacement in level.level.props:
		if prop.model == &"yard_table":
			boxes.append(prop.box)
	return boxes

## A raider standing on the yard table, a defender on the ground beside it, in
## both yards (the house is two half-turned twins). Reach is flat within
## capture_reach_up of height (130), so the table's long side is in reach and its
## far end is not; a fence panel between them still cuts the reach; a raider just
## over capture_reach_up above the defender is measured in 3D, out of reach. The
## E key's verb agrees with the seizure.
func _test_standing_on_props() -> void:
	var level: GreyBoxLevel = GreyBoxLevel.new()
	var tables: Array[AABB] = _yard_tables(level)
	_check("props/one yard table per yard", tables.size(), 2)
	var radius: float = level.tuning.actor_radius
	var reach_up: float = level.tuning.capture_reach_up
	_check("props/capture_reach_up comes from the tuning", reach_up, 130.0)
	for box: AABB in tables:
		var long_x: bool = box.size.x >= box.size.z
		var l: Vector3 = Vector3.RIGHT if long_x else Vector3.BACK
		var n: Vector3 = Vector3.BACK if long_x else Vector3.RIGHT
		var half_long: float = (box.size.x if long_x else box.size.z) * 0.5
		var half_short: float = (box.size.z if long_x else box.size.x) * 0.5
		var centre: Vector3 = box.get_center()
		var ground: float = box.position.y + radius
		var top: float = box.end.y + radius
		var on_table: Vector3 = Vector3(centre.x, top, centre.z) + n * (half_short - 20.0)
		var beside: Vector3 = Vector3(centre.x, ground, centre.z) + n * (half_short + radius + 5.0)
		var probe: SimWorld = _house_world()
		var owner: StringName = probe.zone_at(beside).owner_team
		var raider_team: StringName = &"team_b" if owner == &"team_a" else &"team_a"
		# A fence panel (230, the boundary fence's height) along the long side,
		# between the table's edge and the defender.
		var fence_from: Vector3 = Vector3(centre.x, box.position.y, centre.z) \
			+ n * (half_short + 8.0) - l * (half_long + 50.0)
		var fence: AABB = AABB(fence_from, Vector3.ZERO).expand(
			fence_from + l * (2.0 * half_long + 100.0) + n * 4.0 + Vector3.UP * 230.0)
		var cases: Array[Dictionary] = [
			{"name": "beside the long side", "target": on_table, "captor": beside, "want": true},
			{"name": "beside the other long side", "target": on_table - n * (2.0 * half_short - 40.0),
				"captor": beside - n * (2.0 * half_short + 2.0 * radius + 10.0), "want": true},
			{"name": "beside the far end", "target": on_table,
				"captor": Vector3(centre.x, ground, centre.z) + l * (half_long + radius + 5.0), "want": false},
			{"name": "a fence between them", "target": on_table, "captor": beside, "fence": true, "want": false},
			{"name": "exactly capture_reach_up above",
				"target": on_table + Vector3.UP * (reach_up - (top - ground)), "captor": beside, "want": true},
			{"name": "just over capture_reach_up above",
				"target": on_table + Vector3.UP * (reach_up + 1.0 - (top - ground)), "captor": beside, "want": false},
		]
		for case: Dictionary in cases:
			var world: SimWorld = _house_world()
			if case.get("fence", false):
				var walled: WorldCollisionDef = WorldCollisionDef.new()
				walled.bounds = world.collision.bounds
				var blockers: Array[AABB] = []
				blockers.assign(world.collision.blockers)
				blockers.append(fence)
				walled.blockers = blockers
				world.collision = walled
			var captor: SimEntity = _add_actor(world, owner, case["captor"])
			var target: SimEntity = _add_actor(world, raider_team, case["target"])
			var label: String = "props/%s table, %s" % [owner, case["name"]]
			if case["name"] == "beside the long side" or case["name"] == "beside the far end":
				_check("%s: E means %s" % [label, "seize" if case["want"] else "nothing"],
					CaptureSystem.contextual_verb(world, captor.id), &"seize" if case["want"] else &"")
			_run(world, [CaptureCommand.capture(captor.id, target.id)])
			_check(label, target.is_captured, case["want"])
