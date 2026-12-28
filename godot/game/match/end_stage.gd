class_name EndStage
extends RefCounted
## PT30-3: where the match end sequence is played on a map that has its own places for it.
## A map without one (the house) keeps `EndFlow.end_frame` and `EndSequence.SHOTS`.
##
## A place is one EndSet: `at` its middle (x, z) and `out` the way its camera side faces,
## both for House A with its street towards -z; House B's are turned half a circle about
## the lot's middle. `rise` is how high it stands over the lawn. `without` leaves out
## pieces the place has no use for. A shot overrides its EndSequence.SHOTS row: `place`, and
## its camera in that place's frame. The gags, their props and their clips stay the same.
##
## SUBURBAN: the losers with everything they own out on the road across from their own
## shut gates, the house behind them SOLD; the winners on their front lawn, on the front
## path before their door, and in a row before the whole house for the photo.
const SUBURBAN: Dictionary = {
	"places": {
		&"road": {"kind": EndSet.Kind.SQUALOR, "at": Vector2(1840.0, -500.0), "out": Vector2(0.25, -0.968),
			"rise": ExteriorBuilder.ROAD_LIFT, "without": [&"gutter_cup"],
			"sold_at": Vector2(2190.0, 70.0), "sold_scale": 1.5},
		&"lawn": {"kind": EndSet.Kind.LUXURY, "at": Vector2(2702.0, -20.0), "out": Vector2(0.0, -1.0),
			"without": [&"pool", &"spare_chair", &"plant_l", &"plant_r", &"pile", &"flyers"]},
		&"door": {"kind": EndSet.Kind.LUXURY, "at": Vector2(2130.0, -380.0), "out": Vector2(-1.0, 0.0),
			"without": [&"pool", &"spare_chair", &"plant_l", &"plant_r", &"pile", &"bed"]},
		&"house": {"kind": EndSet.Kind.LUXURY, "at": Vector2(1970.0, 90.0), "out": Vector2(0.0, -1.0),
			"without": [&"pool", &"spare_chair", &"plant_l", &"plant_r", &"pile", &"bed", &"flyers"]},
	},
	"shots": {
		&"L-A": {"place": &"road", "eye": Vector3(60.0, 225.0, 455.0), "eye_to": Vector3(-20.0, 112.0, 292.0),
			"look": Vector3(-25.0, 128.0, -10.0)},
		&"L-B": {"place": &"road", "eye": Vector3(150.0, 100.0, 330.0), "eye_to": Vector3(165.0, 96.0, 300.0),
			"look": Vector3(290.0, 118.0, 10.0)},
		&"W-A": {"place": &"lawn", "eye": Vector3(520.0, 185.0, 80.0), "eye_to": Vector3(490.0, 165.0, 25.0),
			"look": Vector3(445.0, 100.0, -340.0)},
		&"W-B": {"place": &"door", "eye": Vector3(395.0, 135.0, 185.0), "eye_to": Vector3(455.0, 128.0, 175.0),
			"look": Vector3(830.0, 108.0, 140.0)},
		&"PHOTO": {"place": &"house", "eye": Vector3(135.0, 112.0, 75.0), "eye_to": Vector3(135.0, 110.0, 50.0),
			"look": Vector3(135.0, 142.0, -300.0), "fov": 54.0},
	},
}
## House A's front has the sun behind it: its winners get a soft lamp by the camera, this
## bright and reaching this far, without a shadow.
const FILL_REACH: float = 1300.0
const FILL_ENERGY: float = 2.4
const STAGES: Dictionary[String, Dictionary] = {"suburban": SUBURBAN}

## The stage of `level`'s map, or {} for one without.
static func of(level: MatchLevel) -> Dictionary:
	return STAGES.get(MatchLevel.MAPS[level.map_index]["id"], {})

## `plan` (EndSequence.plan) with this stage's cameras; each shot gets `frame`, which of
## `places_of(plan)` it is played in.
static func dress(stage: Dictionary, plan: Array[Dictionary]) -> Array[Dictionary]:
	if stage.is_empty():
		return plan
	var out: Array[Dictionary] = []
	var places: Array[StringName] = []
	for row: Dictionary in plan:
		var made: Dictionary = row.duplicate()
		made.merge(stage["shots"][row["name"]], true)
		if not places.has(made["place"]):
			places.append(made["place"])
		made["frame"] = places.find(made["place"])
		out.append(made)
	return out

## Where place `name` stands for house `turned` (B): {centre, out, without, sold_at (world)}.
static func place(stage: Dictionary, level: MatchLevel, name: StringName, turned: bool) -> Dictionary:
	var row: Dictionary = stage["places"][name]
	var ground: float = level.level.end_points.values()[0].y
	var out: Vector2 = row["out"]
	var made: Dictionary = {"kind": row["kind"], "without": row["without"],
		"centre": _point(level, row["at"], ground + float(row.get("rise", 0.0)), turned),
		"out": Vector3(out.x, 0.0, out.y).normalized() * (-1.0 if turned else 1.0)}
	if row.has("sold_at"):
		made["sold_at"] = _point(level, row["sold_at"], ground, turned)
		made["sold_scale"] = row["sold_scale"]
	return made

## The soft lamp for shot `row` (its camera's frame) in `made`.
static func fill(made: Node3D, row: Dictionary) -> void:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.name = "Fill"
	lamp.position = (row["eye_to"] as Vector3) + Vector3.UP * 130.0
	lamp.omni_range = FILL_REACH
	lamp.omni_attenuation = 0.6
	lamp.light_energy = FILL_ENERGY
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.light_specular = 0.0
	lamp.shadow_enabled = false
	made.add_child(lamp)

static func _point(level: MatchLevel, at: Vector2, y: float, turned: bool) -> Vector3:
	var middle: Vector3 = level.collision.bounds.get_center()
	return Vector3(middle.x * 2.0 - at.x, y, middle.z * 2.0 - at.y) if turned else Vector3(at.x, y, at.y)
