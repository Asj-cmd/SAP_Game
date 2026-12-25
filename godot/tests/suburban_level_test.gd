extends SceneTree
## PT26-2: the baked "Suburban (grey)" level can be played: every way up, down and
## into the jail works for a real body, in both houses. See godot/CLAUDE.md.
##
##   godot --headless --path godot --script res://tests/suburban_level_test.gd
##
## Two proofs per route. The SURFACE ones ask the baked walkable surface (what the
## bots and the load gate use) with every other way closed off. The WALKED ones
## drive one body with move and jump commands through the movement system, which is
## the only proof the garage climb has: the surface knows no jumps.
##
## PT26-3 adds the jail: a raider seized on any storey is held in the basement, and
## a team-mate who walks in by either way frees them.

const EXPECTED_CHECKS: int = 74
const PATH: String = "res://content/levels/suburban.tres"
const LOT: Vector2 = Vector2(7280.0, 3720.0)
const TICKS_PER_LEG: int = 150

const GROUND: float = 300.0
const UPPER: float = 660.0
const BASEMENT: float = -60.0

## House A, lot coordinates: the volume of each way, to close it off.
const WAYS: Dictionary[String, AABB] = {
	"front stairs": AABB(Vector3(2150, 301, 900), Vector3(260, 330, 400)),
	"back stairs": AABB(Vector3(1060, 331, 1700), Vector3(285, 300, 500)),
	"outside stairs": AABB(Vector3(500, 301, 2370), Vector3(500, 330, 290)),
	"jail stairs": AABB(Vector3(1060, -30, 1700), Vector3(240, 320, 500)),
	"cellar": AABB(Vector3(1450, -60, 2396), Vector3(240, 390, 675)),
}
const FRONT_DOOR: Vector3 = Vector3(1950, 320, 600)
const STUDY: Vector3 = Vector3(1500, 680, 1200)
const BEDROOM: Vector3 = Vector3(2000, 680, 2100)
const JAIL: Vector3 = Vector3(1800, -40, 1900)
const BACK_YARD: Vector3 = Vector3(1570, 320, 3200)

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()
var _level: MatchLevel = null
## One world with one body in it, moved to each route's start.
var _rig: SimWorld = null

func _initialize() -> void:
	print("=== Suburban level ===")
	_level = MatchLevel.new(MatchLevel.SafeVariant.B, PATH, 4)
	_test_loads()
	_test_surface_routes()
	_test_walked_routes()
	_test_jail()
	if _passed + _failed != EXPECTED_CHECKS:
		_failed += 1
		_failures.append("harness: ran %d checks, expected %d - a case was skipped"
			% [_passed + _failed, EXPECTED_CHECKS])
	print("\n%d passed, %d failed" % [_passed, _failed])
	for failure: String in _failures:
		print("  - %s" % failure)
	quit(1 if _failed > 0 else 0)

func _test_loads() -> void:
	var world: SimWorld = _world()
	_check("load/passes the content gate", world.has_valid_content(), true)
	_check("load/is map 1, drawn plain", [_level.map_index, _level.level.plain], [1, true])

func _test_surface_routes() -> void:
	var walk: WalkableSurface = WalkableSurface.from_def(_level.surface, _level.collision)
	var up: Array[String] = ["front stairs", "back stairs", "outside stairs"]
	var down: Array[String] = ["jail stairs", "cellar"]
	# from, to, the one way left open, the ways it is chosen from
	var cases: Array[Array] = []
	for way: String in up:
		cases.append(["front door to study", FRONT_DOOR, STUDY, way, up])
		cases.append(["front door to bedroom", FRONT_DOOR, BEDROOM, way, up])
	for way: String in down:
		cases.append(["into the jail", FRONT_DOOR, JAIL, way, down])
		cases.append(["out of the jail", JAIL, FRONT_DOOR, way, down])
	# With every way shut there must be no route, or the closing proves nothing.
	cases.append(["no other way up", FRONT_DOOR, STUDY, "", up])
	cases.append(["no other way down", FRONT_DOOR, JAIL, "", down])
	for turned: bool in [false, true]:
		for case: Array in cases:
			var closed: Dictionary[int, bool] = {}
			for way: String in case[4]:
				if way == case[3]:
					continue
				var box: AABB = _turned_box(WAYS[way]) if turned else WAYS[way]
				for i: int in walk.nodes.size():
					if box.has_point(walk.nodes[i]):
						closed[i] = true
			var from: int = walk.stance_under(_at(case[1], turned), 60.0)
			var to: int = walk.stance_under(_at(case[2], turned), 60.0)
			_check("surface/house %s: %s by %s" % ["B" if turned else "A", case[0], case[3]],
				walk.component_from(from, closed).has(to), case[3] != "")

## Each leg: x, z, then the feet height expected on arriving. The body presses jump
## only when it is standing still against something.
func _test_walked_routes() -> void:
	var routes: Dictionary[String, Array] = {
		"front stairs": [Vector2(1950, 560), [1950, 760, GROUND], [2300, 760, GROUND], [2300, 1450, UPPER]],
		"front stairs, down": [Vector3(2300, 680, 1450), [2300, 760, GROUND]],
		"back stairs": [Vector2(1360, 2310), [1180, 2310, GROUND], [1180, 1600, UPPER]],
		"back stairs, down": [Vector3(1180, 680, 1600), [1180, 2310, GROUND]],
		"outside stairs": [Vector2(400, 2515), [1180, 2515, UPPER], [1180, 2315, UPPER], [1400, 2315, UPPER]],
		"jail stairs": [Vector2(1400, 1600), [1180, 1600, GROUND], [1180, 2310, BASEMENT], [1500, 2310, BASEMENT]],
		"jail stairs, up": [Vector3(1180, -40, 2310), [1180, 1600, GROUND]],
		"cellar": [Vector2(1570, 3150), [1570, 2200, BASEMENT]],
		"cellar, up": [Vector3(1570, -40, 2200), [1570, 3150, GROUND]],
		"garage climb": [Vector2(950, 200), [950, 380, 420.0], [942, 570, 540.0], [1100, 570, UPPER],
			[1390, 610, UPPER], [1390, 800, UPPER]],
	}
	for turned: bool in [false, true]:
		for route: String in routes:
			var legs: Array = routes[route]
			_check("walked/house %s: %s" % ["B" if turned else "A", route],
				_walk(legs, turned, route == "garage climb"), "arrived")
	# Nothing but the climb may need a jump: the walked rows above never press it.
	for turned: bool in [false, true]:
		_check("walked/house %s: the climb needs its jumps" % ("B" if turned else "A"),
			_walk(routes["garage climb"], turned, false) == "arrived", false)
	_check("walked/every route in both houses", routes.size() * 2, 20)
	_check("walked/the study window is a way in", _level.zones.any(func(zone: ZoneDef) -> bool:
		return zone.id == &"study_a" and zone.contains_point(Vector3(1390, 680, 800))), true)

## Seizures on every storey of both houses, by a member of the family that lives
## there, then a rescue by each way in.
func _test_jail() -> void:
	var seizures: Dictionary[String, Vector3] = {
		# Not in a cash room: that is the safe room until the raider grabs something.
		"on the landing": Vector3(1850, 680, 1100),
		"in the front hall": Vector3(1900, 320, 900),
		"in the cellar pit": Vector3(1570, -40, 2440),
	}
	var ways_in: Dictionary[String, Array] = {
		"jail stairs": [Vector2(1400, 1600), [1180, 1600, GROUND], [1180, 2310, BASEMENT], [1500, 2310, BASEMENT]],
		"cellar": [Vector2(1570, 3150), [1570, 2200, BASEMENT]],
	}
	for turned: bool in [false, true]:
		var house: String = "B" if turned else "A"
		var home_team: StringName = &"team_b" if turned else &"team_a"
		var world: SimWorld = _world()
		world.add_system(CaptureSystem.new())
		var owner: SimEntity = null
		var raiders: Array[SimEntity] = []
		for id: int in world.actor_ids():
			var body: SimEntity = world.get_entity(id)
			if body.team == home_team:
				owner = body
			else:
				raiders.append(body)
		var held: Array[SimEntity] = []
		for where: String in seizures:
			var raider: SimEntity = raiders[held.size()]
			raider.position = _at(seizures[where], turned)
			owner.position = raider.position + Vector3(50.0, 0.0, 0.0)
			world.step([CaptureCommand.capture(owner.id, raider.id, world.tick)])
			held.append(raider)
			var cell: ZoneDef = world.zone_at(raider.position)
			_check("jail/house %s: seized %s, held on the basement floor" % [house, where],
				[raider.is_captured, cell.role, cell.owner_team, raider.position.y - world.tuning.actor_radius],
				[true, ZoneDef.Role.JAIL, home_team, BASEMENT])
			var kept_at: Vector3 = raider.position
			for tick: int in 30:
				world.step([MoveCommand.move(raider.id, Vector3(1.0, 0.0, 0.0), world.tick)])
			_check("jail/house %s: seized %s, cannot walk off" % [house, where], raider.position, kept_at)
		var next: int = 0
		var rescuer: SimEntity = raiders[3]
		for way: String in ways_in:
			var prisoner: SimEntity = held[next]
			next += 1
			var cell_a: Vector3 = _at(prisoner.position, turned)
			var legs: Array = ways_in[way].duplicate()
			legs.append([cell_a.x, cell_a.z + 60.0, BASEMENT])
			_check("rescue/house %s: a team-mate walks in by the %s" % [house, way],
				_walk(legs, turned, false, world, rescuer), "arrived")
			_check("rescue/house %s: still held until then (%s)" % [house, way], prisoner.is_captured, true)
			world.step([CaptureCommand.release(rescuer.id, prisoner.id, world.tick)])
			_check("rescue/house %s: and freed (%s)" % [house, way], prisoner.is_captured, false)

## Drives one body along `legs`: the lone body of `_rig`, or `who` in `where`.
func _walk(legs: Array, turned: bool, may_jump: bool, where: SimWorld = null, who: SimEntity = null) -> String:
	if _rig == null:
		_rig = _world()
		for id: int in _rig.actor_ids().slice(1):
			_rig.remove_entity(id)
	var world: SimWorld = where if where != null else _rig
	var start: Vector3 = legs[0] if legs[0] is Vector3 else Vector3(legs[0].x, GROUND + 20.0, legs[0].y)
	var body: SimEntity = who if who != null else world.get_entity(world.actor_ids()[0])
	body.position = _at(start, turned)
	body.velocity = Vector3.ZERO
	body.move_intent = Vector3.ZERO
	world.step([])
	for i: int in range(1, legs.size()):
		var goal: Vector3 = _at(Vector3(legs[i][0], 0.0, legs[i][1]), turned)
		var there: bool = false
		var stuck: bool = false
		for tick: int in TICKS_PER_LEG:
			var away: Vector3 = Vector3(goal.x - body.position.x, 0.0, goal.z - body.position.z)
			if away.length() < 14.0:
				if body.is_grounded:
					there = true
					break
				away = Vector3.ZERO
			var commands: Array[SimCommand] = [MoveCommand.move(body.id, away.normalized(), world.tick)]
			if may_jump and body.is_grounded and stuck:
				commands.append(JumpCommand.jump(body.id, world.tick))
			var before: Vector3 = body.position
			world.step(commands)
			stuck = Vector2(body.position.x - before.x, body.position.z - before.z).length() < 1.0
		var feet: float = body.position.y - world.tuning.actor_radius
		if not there or absf(feet - float(legs[i][2])) > 1.0:
			return "leg %d: at %s, feet %.0f" % [i, _at(body.position, turned), feet]
	return "arrived"

func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(26)
	world.configure(_level.mode, _level.tuning, _level.zones, _level.teams, _level.collision, _level.surface)
	world.add_system(MovementSystem.new())
	world.populate_roster()
	world.match_phase = SimWorld.MatchPhase.PLAYING
	return world

func _at(point: Vector3, turned: bool) -> Vector3:
	return Vector3(LOT.x - point.x, point.y, LOT.y - point.z) if turned else point

func _turned_box(box: AABB) -> AABB:
	return AABB(Vector3(LOT.x - box.end.x, box.position.y, LOT.y - box.end.z), box.size)

func _check(case_name: String, actual: Variant, expected: Variant) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		_failures.append("%s: expected %s, got %s" % [case_name, expected, actual])
