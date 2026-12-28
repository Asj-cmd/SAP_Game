extends SceneTree
## PT26-2: the baked "Suburban" level can be played: every way up, down and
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
## a team-mate who walks in by either way frees them. PT27-1, the L-shaped stairs:
## the study window is the only way upstairs from outside, and nobody standing in
## the jail can see a body in the garage or the laundry.

const EXPECTED_CHECKS: int = 139
const PATH: String = "res://content/levels/suburban.tres"
const LOT: Vector2 = Vector2(7280.0, 3720.0)
const TICKS_PER_LEG: int = 150

const GROUND: float = 300.0
const UPPER: float = 660.0
const BASEMENT: float = -60.0

## House A, lot coordinates: the volume of each way, to close it off.
const WAYS: Dictionary[String, AABB] = {
	"front stairs": AABB(Vector3(2190, 440, 895), Vector3(220, 220, 380)),
	"back stairs": AABB(Vector3(1060, 440, 1785), Vector3(220, 220, 380)),
	"basement stairs": AABB(Vector3(1060, 40, 1785), Vector3(200, 255, 380)),
	"cellar": AABB(Vector3(1304, -60, 2396), Vector3(816, 355, 238)),
}
const FRONT_DOOR: Vector3 = Vector3(1860, 320, 600)
const STUDY: Vector3 = Vector3(1500, 680, 1200)
const BEDROOM: Vector3 = Vector3(2000, 680, 2100)
const HOUSE: AABB = AABB(Vector3(1030, -120, 425), Vector3(1410, 1180, 1970))
const JAIL: Vector3 = Vector3(1800, -40, 1900)
## The drawn body is 180 tall.
const EYES: float = 165.0
const CHEST: float = 120.0

## Each leg: x, z, then the feet height expected on arriving. The first is the start.
const TO_BACK_STAIRS: Array[Array] = [[1860, 560, GROUND], [1860, 1150, GROUND], [1930, 1400, GROUND],
	[1930, 1650, GROUND], [1760, 1900, GROUND], [1520, 1900, GROUND]]
const UP_FRONT: Array[Array] = [[1860, 560, GROUND], [1860, 795, GROUND], [2300, 795, 420.0], [2300, 1400, UPPER]]
const UP_BACK: Array[Array] = [[1520, 2265, GROUND], [1170, 2265, 420.0], [1170, 1660, UPPER]]
const DOWN_INSIDE: Array[Array] = [[1400, 1663, GROUND], [1160, 1663, GROUND], [1160, 2265, 30.0], [1500, 2265, BASEMENT]]
const DOWN_CELLAR: Array[Array] = [[1200, 2515, GROUND], [2000, 2515, BASEMENT], [2000, 2200, BASEMENT]]
const CLIMB: Array[Array] = [[950, 200, GROUND], [950, 380, 420.0], [942, 570, 540.0], [1100, 570, UPPER],
	[1350, 610, UPPER], [1350, 800, UPPER]]
## Out of the kitchen's back door and over the cellar steps' cover, then back on it.
const ON_COVER: Array[Array] = [[2270, 2100, GROUND], [2270, 2515, GROUND], [1770, 2515, GROUND], [1770, 2420, GROUND],
	[2090, 2610, GROUND]]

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
	_test_finished_room()
	_test_starts()
	_test_end_scenes()
	_test_culler()
	_test_surface_routes()
	_test_doors_face_away()
	_test_walked_routes()
	_test_sight()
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

## PT29-1: both living rooms are drawn finished, inside their own walls, and stand
## where the solid pieces they replace are.
func _test_finished_room() -> void:
	var rooms: Array[ZoneDef] = RoomArt.zones(_level)
	_check("room/all of them, and the outsides", [rooms.size(), RoomArt.whole(_level), RoomArt.houses(_level).map(
		func(part: MeshInstance3D) -> String:
			var name: String = part.name
			part.free()
			return name)], [18, true, ["house_a", "house_b"]])
	var parts: Array[MeshInstance3D] = RoomArt.build(_level)
	var fits: Array[bool] = []
	for i: int in parts.size():
		# Its openings' white boards reach through the walls, 30 thick.
		var walls: AABB = rooms[i].bounds.grow(31.0)
		if RoomArt.kind(rooms[i]) == "jail":
			walls.size.y += 360.0 # its stairs start a storey up, behind the laundry's door
		fits.append(walls.encloses(parts[i].transform * parts[i].mesh.get_aabb()))
		parts[i].free()
	_check("room/each inside its own walls", fits.count(true), 18)
	_test_sight_table(rooms)

## PT29-3: the table of which rooms are drawn knows them all, and from the middle of a
## room that room is drawn; from the front walk the living room; from the jail no bedroom.
func _test_sight_table(rooms: Array[ZoneDef]) -> void:
	var sight: RoomSight = load(RoomCuller.SIGHT["suburban"])
	var unseen: Array[StringName] = []
	for zone: ZoneDef in rooms:
		var bit: int = sight.rooms.find(zone.id)
		if bit < 0 or sight.from(zone.bounds.get_center()) & (1 << bit) == 0:
			unseen.append(zone.id)
	_check("sight/every room from inside itself", unseen, [] as Array[StringName])
	var sees: Callable = func(at: Vector3, room: StringName) -> bool:
		return sight.from(at) & (1 << sight.rooms.find(room)) != 0
	_check("sight/in at the front door, not out of the jail", [sees.call(Vector3(1860, 420, 200), &"living_room_a"),
		sees.call(Vector3(1800, 100, 1900), &"bedroom_a"), sees.call(Vector3(1860, 420, 200), &"living_room_b")],
		[true, false, false])

## PT30-2: what a camera indoors sees (RoomCuller): the basement's hall from the laundry
## (it vanished once), and past a door only while it stands open.
func _test_culler() -> void:
	var culler: RoomCuller = RoomCuller.make(_level, [] as Array[Node])
	var sight: RoomSight = load(RoomCuller.SIGHT["suburban"])
	var shut: Array[bool] = [true]
	culler.is_shut = func(_box: AABB, _eye: Vector3) -> bool: return shut[0] and _box.size.x > 25.0 and _box.size.z > 25.0
	var sees: Callable = func(eye: Vector3, look: Vector3, room: StringName, turned: bool) -> bool:
		var from: Vector3 = _at(eye, turned)
		var place: Transform3D = Transform3D(Basis(), from).looking_at(_at(look, turned))
		var bits: int = culler.sees(from, Projection.create_perspective(75.0, 16.0 / 9.0, 10.0, 9000.0)
			* Projection(place.affine_inverse()))
		var bit: int = culler._out if room == &"" else sight.rooms.find(StringName(String(room) + ("_b" if turned else "_a")))
		return bits & (1 << bit) != 0
	for turned: bool in [false, true]:
		var side: String = "B" if turned else "A"
		shut[0] = false
		_check("cull/house %s: the basement's hall from the laundry" % side,
			sees.call(Vector3(1500, 440, 1870), Vector3(1200, 420, 1660), &"jail", turned), true)
		_check("cull/house %s: the laundry past the open kitchen door" % side,
			sees.call(Vector3(2200, 440, 1900), Vector3(1700, 420, 1900), &"laundry", turned), true)
		shut[0] = true
		_check("cull/house %s: nothing past the shut one" % side, [
			sees.call(Vector3(2200, 440, 1900), Vector3(1700, 420, 1900), &"laundry", turned),
			sees.call(Vector3(2200, 440, 1900), Vector3(1700, 420, 1900), &"", turned),
			sees.call(Vector3(2200, 440, 1900), Vector3(2100, 420, 1400), &"kitchen", turned)], [false, false, true])
	culler.free()

## PT28-2: at every team size each family stands on its own lawn in a row centred on
## the main gate, turned to the other house, and the chase camera behind each body
## has a clear line to it. The facing and the camera's yaw are worked out as
## GameMain._update_lineup does for every countdown, raid 1 and later alike.
func _test_starts() -> void:
	var rows: Dictionary[int, Array] = {1: [1860.0], 2: [1735.0, 1985.0], 3: [1610.0, 1860.0, 2110.0],
		4: [1485.0, 1735.0, 1985.0, 2235.0]}
	var gate: Array[float] = []
	for box: AABB in _level.level.furniture:
		if box.has_point(Vector3(LOT.x * 0.5, GROUND + 1.0, box.get_center().z)):
			gate.append_array([box.position.z, box.end.z])
	var before: Array[float] = gate.filter(func(z: float) -> bool: return z < LOT.y * 0.5)
	var after: Array[float] = gate.filter(func(z: float) -> bool: return z > LOT.y * 0.5)
	_check("starts/the main gate is centred on z 1860", (before.max() + after.min()) * 0.5, 1860.0)
	for size: int in rows:
		var level: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B, PATH, size)
		var bodies: Array[Vector3] = []
		var middles: Array[Vector3] = []
		var fronts: Array[Vector3] = []
		for team: TeamDef in level.teams:
			var row: Array[Vector3] = []
			for slot: int in size:
				row.append(team.spawn_point_for_slot(slot))
			bodies.append_array(row)
			var indoors: Vector3 = Vector3.ZERO
			for point: Vector3 in team.cash_points:
				indoors += point / float(team.cash_points.size())
			var framed: Array[Vector3] = FamilyLineup.frame(row, indoors, level.tuning.actor_radius)
			middles.append(framed[0])
			fronts.append(framed[1])
		for t: int in 2:
			var label: String = "starts/%dv%d house %s" % [size, size, "B" if t == 1 else "A"]
			var wanted: Array[Vector3] = []
			for z: float in rows[size]:
				wanted.append(_at(Vector3(3000.0, GROUND + 20.0, z), t == 1))
			_check("%s: the row" % label, bodies.slice(t * size, (t + 1) * size), wanted)
			var toward: Vector3 = (middles[1 - t] - middles[t]).normalized()
			_check("%s: bodies face the other house" % label, fronts[t].angle_to(toward) < deg_to_rad(3.0), true)
			_check("%s: outdoors, on its own side" % label, bodies.slice(t * size, (t + 1) * size).all(
				func(at: Vector3) -> bool: return _zone_at(level, at) == (&"yard_b" if t == 1 else &"yard_a")), true)
			var blocked: PackedStringArray = PackedStringArray()
			var rig: ChaseCamera = ChaseCamera.new()
			rig.face_at_start(atan2(-toward.x, -toward.z))
			var look: Vector3 = rig.forward()
			var pitch: float = rig._pitch_pivot.rotation.x
			rig.rig.free()
			for i: int in range(t * size, (t + 1) * size):
				var pivot: Vector3 = bodies[i] + Vector3(0.0, ChaseCamera.PIVOT_HEIGHT - level.tuning.actor_radius, 0.0)
				var eye: Vector3 = pivot + (-look * cos(pitch) - Vector3.UP * sin(pitch)) * ChaseCamera.ARM_LENGTH
				for box: AABB in level.collision.blockers:
					if box.grow(ChaseCamera.PROBE_RADIUS).intersects_segment(pivot, eye) != null:
						blocked.append("%s behind %s" % [box, bodies[i]])
				for other: int in bodies.size():
					var stands: AABB = AABB(bodies[other] - Vector3(40.0, 20.0, 40.0), Vector3(80.0, 180.0, 80.0))
					if other != i and stands.intersects_segment(pivot, eye) != null:
						blocked.append("body %d before body %d" % [other, i])
			_check("%s: a clear camera, looking at the other house" % label,
				[blocked, look.angle_to(toward) < deg_to_rad(3.0)], [PackedStringArray(), true])

func _zone_at(level: MatchLevel, at: Vector3) -> StringName:
	for zone: ZoneDef in level.zones:
		if not zone.outdoor and zone.contains_point(at):
			return zone.id
	for zone: ZoneDef in level.zones:
		if zone.contains_point(at):
			return zone.id
	return &""

## PT30-3: the ending's own places (EndStage). The losers are out on the road before their
## house, the winners on their own front lawn between the railings and the house, for both
## families; nobody stands in a wall and no camera looks through one.
func _test_end_scenes() -> void:
	var stage: Dictionary = EndStage.of(_level)
	var plan: Array[Dictionary] = EndStage.dress(stage, EndSequence.full_plan())
	_check("end/a place for each shot, one after the other",
		plan.map(func(row: Dictionary) -> int: return row["frame"]), [0, 0, 1, 2, 3])
	var lot: AABB = _level.collision.bounds
	for t: int in 2:
		var turned: bool = t == 1
		var street: Vector3 = Vector3.BACK if turned else Vector3.FORWARD
		var wrong: PackedStringArray = PackedStringArray()
		for row: Dictionary in plan:
			var place: Dictionary = EndStage.place(stage, _level, row["place"], turned)
			var set_at: EndSet = EndSet.build(place["kind"], place["centre"], place["out"], null, null, null,
				"SOLD", 4, 1, place)
			var spots: Array[Dictionary] = set_at.photo_spots if row["name"] == &"PHOTO" else set_at.spots
			for slot: int in row["slots"]:
				var at: Vector3 = spots[slot]["at"]
				var from_house: Vector3 = _at(Vector3(at.x, at.y, at.z), turned)
				var out_on_road: bool = from_house.z < -ExteriorBuilder.PAVEMENT_WIDTH \
					and from_house.z > -ExteriorBuilder.PAVEMENT_WIDTH - ExteriorBuilder.ROAD_WIDTH
				var before_house: bool = from_house.z > 60.0 and from_house.z < 640.0 and lot.has_point(at + Vector3.UP * 50.0)
				if not (out_on_road if int(row["set"]) == 0 else before_house):
					wrong.append("%s slot %d stands at %s" % [row["name"], slot, from_house])
				var body: AABB = AABB(at + Vector3(-25.0, 10.0, -25.0), Vector3(50.0, 160.0, 50.0))
				for eye: Vector3 in [row["eye"], row["eye_to"]]:
					var lens: Vector3 = set_at.transform * eye
					for box: AABB in _level.collision.blockers:
						if box.intersects(body) or box.grow(12.0).has_point(lens) \
								or box.intersects_segment(lens, at + Vector3.UP * 110.0) != null:
							wrong.append("%s slot %d: %s in the way" % [row["name"], slot, box])
			if (set_at.transform.basis * ((row["look"] as Vector3) - (row["eye_to"] as Vector3))).dot(street) > 0.0:
				wrong.append("%s does not look at the house" % row["name"])
			set_at.free()
		_check("end/house %s: losers on the road, winners before their house" % ("B" if turned else "A"),
			wrong, PackedStringArray())

func _test_surface_routes() -> void:
	var walk: WalkableSurface = WalkableSurface.from_def(_level.surface, _level.collision)
	var up: Array[String] = ["front stairs", "back stairs"]
	var down: Array[String] = ["basement stairs", "cellar"]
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
			var reached: Dictionary[int, bool] = walk.component_from(from, closed)
			_check("surface/house %s: %s by %s" % ["B" if turned else "A", case[0], case[3]],
				reached.has(to), case[3] != "")
			if case[0] == "no other way up":
				# This house only: the other one's stairs are open.
				var house: AABB = _turned_box(HOUSE) if turned else HOUSE
				var above: int = reached.keys().filter(func(i: int) -> bool:
					return walk.nodes[i].y > UPPER and house.has_point(walk.nodes[i])).size()
				_check("surface/house %s: nowhere upstairs without the inner stairs" % ("B" if turned else "A"), above, 0)
	# The surface knows no jumps, so the openings themselves are counted too.
	var ways_out: Array[StringName] = []
	for i: int in _level.level.doorways.size():
		if _level.level.doorways[i].position.y >= UPPER and _level.level.doorway_kinds[i] != &"interior":
			ways_out.append(_level.level.doorway_kinds[i])
	_check("surface/one window a house is the only way out upstairs", ways_out, [&"window", &"window"] as Array[StringName])

## Every way out of a house opens on the street or the back yard: a doorway whose
## thin side lies along x would face the fence or the side.
func _test_doors_face_away() -> void:
	for turned: bool in [false, true]:
		var house: AABB = _turned_box(HOUSE) if turned else HOUSE
		var kinds: Array[StringName] = []
		var sideways: Array[AABB] = []
		for i: int in _level.level.doorways.size():
			var opening: AABB = _level.level.doorways[i]
			if _level.level.doorway_kinds[i] == &"interior" or not house.intersects(opening):
				continue
			kinds.append(_level.level.doorway_kinds[i])
			if opening.size.x < opening.size.z:
				sideways.append(opening)
		kinds.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		_check("doors/house %s: front, kitchen back, cellar, study window" % ("B" if turned else "A"), kinds,
			[&"front", &"outer", &"outer", &"window"] as Array[StringName])
		_check("doors/house %s: none faces the fence" % ("B" if turned else "A"), sideways, [] as Array[AABB])

## The body presses jump only on the climb, when it is standing still against something.
func _test_walked_routes() -> void:
	var study_side: Array[Array] = [[2100, 1400, UPPER], [2100, 1150, UPPER], [1500, 1150, UPPER]]
	var bedroom_side: Array[Array] = [[2270, 1650, UPPER], [2050, 1650, UPPER], [2050, 2100, UPPER]]
	var there: Dictionary[String, Array] = {
		"front door to study by the front stairs": UP_FRONT + study_side,
		"front door to bedroom by the front stairs": UP_FRONT + bedroom_side,
		"front door to study by the back stairs": TO_BACK_STAIRS + UP_BACK + [[1170, 1200, UPPER]],
		"front door to bedroom by the back stairs": TO_BACK_STAIRS + UP_BACK
			+ [[1450, 1660, UPPER], [1450, 1900, UPPER], [1950, 1900, UPPER]],
		"front door to jail by the basement stairs": TO_BACK_STAIRS + DOWN_INSIDE,
		"front door to jail by the cellar": [[1860, 560, GROUND], [2600, 560, GROUND], [2600, 1700, GROUND],
			[2600, 2800, GROUND], [1900, 2800, GROUND], [1200, 2800, GROUND]] + DOWN_CELLAR,
		"front door to jail by the kitchen back door": TO_BACK_STAIRS.slice(0, 4) + [[2250, 1650, GROUND], [2250, 2700, GROUND],
			[1200, 2700, GROUND]] + DOWN_CELLAR,
	}
	var routes: Dictionary[String, Array] = {"garage climb": CLIMB}
	for route: String in there:
		routes[route] = there[route]
		var back: Array = there[route].duplicate()
		back.reverse()
		routes[route + ", and back"] = back
	for turned: bool in [false, true]:
		for route: String in routes:
			var legs: Array = routes[route]
			_check("walked/house %s: %s" % ["B" if turned else "A", route],
				_walk(legs, turned, route == "garage climb"), "arrived")
		_check("walked/house %s: the cellar's cover holds" % ("B" if turned else "A"), _walk(ON_COVER, turned, false), "arrived")
	# Nothing but the climb may need a jump: the walked rows above never press it.
	for turned: bool in [false, true]:
		_check("walked/house %s: the climb needs its jumps" % ("B" if turned else "A"),
			_walk(CLIMB, turned, false) == "arrived", false)
	_check("walked/every route in both houses", routes.size() * 2, 30)
	_check("walked/the study window is a way in", _level.zones.any(func(zone: ZoneDef) -> bool:
		return zone.id == &"study_a" and zone.contains_point(Vector3(1350, 680, 800))), true)

## From every standing place on the jail's floor, a line to the head and chest of a
## body anywhere in the garage or the laundry meets something solid.
func _test_sight() -> void:
	var walk: WalkableSurface = WalkableSurface.from_def(_level.surface, _level.collision)
	for turned: bool in [false, true]:
		var side: String = "b" if turned else "a"
		var eyes: Array[Vector3] = []
		var bodies: Array[Vector3] = []
		for zone: ZoneDef in _level.zones:
			for node: Vector3 in walk.nodes:
				if not zone.contains_point(node):
					continue
				var feet: Vector3 = node - Vector3(0.0, 20.0, 0.0)
				if zone.id == StringName("jail_" + side) and absf(feet.y - BASEMENT) < 1.0:
					eyes.append(feet + Vector3(0.0, EYES, 0.0))
				elif zone.id == StringName("garage_" + side) or zone.id == StringName("laundry_" + side):
					bodies.append(feet + Vector3(0.0, EYES, 0.0))
					bodies.append(feet + Vector3(0.0, CHEST, 0.0))
		# Only this house's pieces: every line stays inside its walls.
		var house: AABB = _turned_box(HOUSE) if turned else HOUSE
		var solids: Array[AABB] = []
		for box: AABB in _level.collision.blockers:
			if box.intersects(house):
				solids.append(box)
		var seen: PackedStringArray = PackedStringArray()
		for eye: Vector3 in eyes:
			for body: Vector3 in bodies:
				if _sees(eye, body, solids):
					seen.append("%s sees %s" % [_at(eye, turned), _at(body, turned)])
		print("sight/house %s: %d places in the jail, %d points upstairs of it" % [side, eyes.size(), bodies.size()])
		_check("sight/house %s: nobody in the garage or laundry seen from the jail" % side, seen.slice(0, 5), PackedStringArray())
		# The scan can see: out of the basement doorway, over its flat floor.
		_check("sight/house %s: the basement doorway is open" % side, eyes.size() > 100 and bodies.size() > 100 and _sees(
			_at(Vector3(1160, GROUND + EYES, 1663), turned), _at(Vector3(1450, GROUND + EYES, 1663), turned), solids), true)

## The solid that blocked the last line is tried first: neighbours share it.
var _last_solid: AABB = AABB()

func _sees(eye: Vector3, body: Vector3, solids: Array[AABB]) -> bool:
	if _last_solid.intersects_segment(eye, body) != null and _last_solid.size.x > 0.0:
		return false
	for box: AABB in solids:
		if box.intersects_segment(eye, body) != null:
			_last_solid = box
			return false
	return true

## Seizures on every storey of both houses, by a member of the family that lives
## there, then a rescue by each way in.
func _test_jail() -> void:
	var seizures: Dictionary[String, Vector3] = {
		# Not in a cash room: that is the safe room until the raider grabs something.
		"in the playroom": Vector3(1950, 680, 1100),
		"in the living room": Vector3(1900, 320, 900),
		"in the cellar pit": Vector3(2000, -40, 2440),
	}
	var ways_in: Dictionary[String, Array] = {
		"basement stairs": DOWN_INSIDE,
		"cellar": DOWN_CELLAR,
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
	var start: Vector3 = Vector3(legs[0][0], float(legs[0][2]) + 20.0, legs[0][1])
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
