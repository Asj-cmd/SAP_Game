extends SceneTree
## PT26-3: where the chase camera ends up on a level, as numbers. The real rig
## (ChaseCamera, its spring arm and pivot) is stood on every STRIDE-th walkable
## stance and turned through YAWS x PITCHES against the level's own blockers.
## Per zone: how many views put the camera inside a blocker or below the level,
## and how many squeeze the arm so short that the body hides the view.
##
##   node autobuild/run_tool.mjs camera_probe -- [--level=res://content/levels/suburban.tres] [--stride=5]

const Y_STEP: int = 8
const PITCHES: Array[float] = [-60.0, -30.0, -12.0, 10.0, 25.0]
const LAYER: int = 2
const RIGS_PER_TICK: int = 400
## Shorter than this and the body is drawn at its faintest (ChaseCamera.FADE_TO).
const TIGHT: float = ChaseCamera.FADE_TO

var _level: MatchLevel = null
var _views: Array[Vector3] = [] ## (stance index, yaw, pitch)
var _next: int = 0
var _posed: int = 0
var _wait: int = 0
var _rigs: Array[ChaseCamera] = []
var _rows: Dictionary[String, Dictionary] = {}
var _examples: Array[String] = []
var _floor: float = 0.0

func _initialize() -> void:
	var path: String = "res://content/levels/suburban.tres"
	var stride: int = 5
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			path = arg.trim_prefix("--level=")
		if arg.begins_with("--stride="):
			stride = int(arg.trim_prefix("--stride="))
	_level = MatchLevel.new(MatchLevel.SafeVariant.B, path, 3)
	_floor = _level.collision.bounds.position.y
	for blocker: AABB in _level.collision.blockers:
		var body: StaticBody3D = StaticBody3D.new()
		body.position = blocker.get_center()
		body.collision_layer = LAYER
		body.collision_mask = 0
		var collider: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = blocker.size
		collider.shape = shape
		body.add_child(collider)
		root.add_child(body)
	for i: int in range(0, _level.surface.nodes.size(), stride):
		for yaw: int in Y_STEP:
			for pitch: float in PITCHES:
				_views.append(Vector3(i, TAU * float(yaw) / float(Y_STEP), deg_to_rad(pitch)))
	for i: int in RIGS_PER_TICK:
		var chase: ChaseCamera = ChaseCamera.new(LAYER)
		root.add_child(chase.rig)
		_rigs.append(chase)
	Engine.physics_ticks_per_second = 1000
	Engine.max_physics_steps_per_frame = 100
	print("%s: %d views from %d stances" % [path, _views.size(), _views.size() / (Y_STEP * PITCHES.size())])

func _physics_process(_delta: float) -> bool:
	_wait += 1
	if _posed > 0 and _wait < 3:
		return false
	_read()
	if _next >= _views.size():
		_report()
		return true
	_posed = mini(RIGS_PER_TICK, _views.size() - _next)
	_wait = 0
	for i: int in _posed:
		var view: Vector3 = _views[_next + i]
		_rigs[i].reset()
		_rigs[i].follow(_feet(view), 0.0)
		_rigs[i].pose(view.y, view.z)
	_next += _posed
	return false

## A stance is a body's centre height; the rig follows the feet.
func _feet(view: Vector3) -> Vector3:
	return _level.surface.nodes[int(view.x)] - Vector3(0.0, _level.tuning.actor_radius, 0.0)

func _read() -> void:
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	for i: int in _posed:
		var view: Vector3 = _views[_next - _posed + i]
		var eye: Vector3 = _rigs[i].world_position()
		var reach: float = eye.distance_to(_feet(view) + Vector3(0.0, ChaseCamera.PIVOT_HEIGHT, 0.0))
		var ask: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
		ask.position = eye
		ask.collision_mask = LAYER
		var inside: bool = not space.intersect_point(ask, 1).is_empty()
		var row: Dictionary = _rows.get_or_add(_place(_level.surface.nodes[int(view.x)]),
			{"views": 0, "inside": 0, "under": 0, "tight": 0, "reach": 0.0})
		row["views"] += 1
		row["reach"] += reach
		row["tight"] += int(reach < TIGHT)
		row["inside"] += int(inside)
		row["under"] += int(eye.y < _floor)
		if (inside or eye.y < _floor) and row["inside"] + row["under"] <= 3: # three a place
			_examples.append(_place(_level.surface.nodes[int(view.x)]) + ": feet %s yaw %d pitch %d -> camera %s" % [_feet(view).round(),
				int(rad_to_deg(view.y)), int(rad_to_deg(view.z)), eye.round()])

## The zone a stance is in, both houses together; a flight or pit apart from the
## floor of its zone by being off every storey's height.
func _place(at: Vector3) -> String:
	var name: String = "no zone"
	for zone: ZoneDef in _level.zones:
		if zone.contains_point(at):
			name = String(zone.id)
			if name.ends_with("_a") or name.ends_with("_b"):
				name = name.left(-2)
			break
	var feet: float = at.y - _level.tuning.actor_radius
	if absf(fposmod(feet - 300.0 + 180.0, 360.0) - 180.0) > 1.0:
		name += " (raised)" if feet > 300.0 else " (steps down)"
	return name

func _report() -> void:
	print("%-28s %7s %7s %7s %7s %9s" % ["place", "views", "inside", "under", "tight", "mean arm"])
	var names: Array = _rows.keys()
	names.sort()
	for name: String in names:
		var row: Dictionary = _rows[name]
		print("%-28s %7d %7d %7d %6.1f%% %9.0f" % [name, row["views"], row["inside"], row["under"],
			100.0 * float(row["tight"]) / float(row["views"]), float(row["reach"]) / float(row["views"])])
	for line: String in _examples:
		print("  %s" % line)
