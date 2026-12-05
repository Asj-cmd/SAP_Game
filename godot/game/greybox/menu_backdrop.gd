class_name MenuBackdrop
extends Node3D
## PT6-14: what stands behind the title screen. Built when the menu opens and
## freed when a match starts. Presentation only: nothing here is a sim entity,
## and nothing feeds collision, zones or a rule.
##
## - Both families on their own lawns, either side of the boundary fence in the
##   gap between the two houses, facing each other: the drawn figures held in
##   the lineup's idle pose, each giving its lineup gesture now and then
##   (FamilyLineup.pose_gesture, as at the round start).
## - The menu camera stands at the front of the lot and sways slowly from side
##   to side round them (a full orbit this close would pass through the
##   houses), aimed so the families stand to the right of the menu's buttons.
## - A few flat, unshaded clouds drifting along the horizon, and a car (boxes)
##   driving along the back street, seen through the gap, every 20 to 40 s.
## The warm low sun and ambient light are WorldBackdrop.apply_mood (Mood.MENU).

const MEMBERS: int = 4
## Each family's row stands this far from the fence, its members this far apart.
const STAND_OUT: float = 430.0
const SPACING: float = 220.0
## A family's gestures start again this often; the second family is half a beat later.
const GESTURE_EVERY: float = 7.0

## The camera: this far from the families, on the front (-z) side and turned
## SWAY_FROM_DEG toward one family's side, this high above the lawn (high
## enough to see the far family over the 230 fence and each row's members
## apart), swaying SWAY_DEG either way once per SWAY_SECONDS. It looks LOOK_UP
## above the lawn, SHIFT to the left of the families, so they stand right of
## the menu's buttons. Every angle keeps it in the gap between the houses.
const CAMERA_BACK: float = 1700.0
const CAMERA_UP: float = 900.0
const LOOK_UP: float = 60.0
const SWAY_FROM_DEG: float = 25.0
const SWAY_DEG: float = 10.0
const SWAY_SECONDS: float = 120.0
const SHIFT: float = 330.0
const FOV: float = 40.0

## Clouds: soft flat ovals standing upright far beyond the houses (the camera
## sees only a low band of sky), drifting along +x and wrapping round.
const CLOUDS: int = 7
const CLOUD_FROM: float = 6500.0 ## from the families toward the back of the lot
const CLOUD_DEPTH: float = 2600.0
const CLOUD_LOW: float = 900.0
const CLOUD_HIGH: float = 2300.0
const CLOUD_SPAN: float = 16000.0 ## the strip they wrap round in, centred on the lot
const CLOUD_SPEED: float = 70.0

## The car, on the back street's road (ExteriorBuilder: pavement 220, road 700).
const CAR_EVERY_MIN: float = 20.0
const CAR_EVERY_MAX: float = 40.0
const CAR_FIRST: float = 4.0
const CAR_SPEED: float = 1100.0
const CAR_COLOURS: Array[Color] = [Color(0.62, 0.18, 0.15), Color(0.2, 0.32, 0.5),
	Color(0.86, 0.83, 0.74), Color(0.42, 0.44, 0.45), Color(0.25, 0.4, 0.3)]

var _cast: Array[Dictionary] = []
var _centre: Vector3 = Vector3.ZERO
var _sway: float = 0.0
var _time: float = 0.0
var _clouds: Array[Node3D] = []
var _car: Node3D = null
var _car_body: StandardMaterial3D = null
var _car_wait: float = CAR_FIRST
var _car_dir: float = 1.0
var _car_from: float = 0.0
var _car_to: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Stands both families and builds the sky dressing for `level`. `make_figure`
## is GreyBoxMain._figure_instance (team, model, slot) -> holder, or null.
func build(level: GreyBoxLevel, make_figure: Callable) -> void:
	_rng.seed = 614
	var lift: float = level.tuning.actor_radius
	var middles: Array[Vector3] = []
	for team: TeamDef in level.teams:
		var middle: Vector3 = Vector3.ZERO
		var count: int = 0
		for slot: int in mini(MEMBERS, team.spawn_points.size()):
			middle += team.spawn_point_for_slot(slot)
			count += 1
		middles.append(middle / float(maxi(count, 1)) - Vector3(0.0, lift, 0.0))
	if middles.size() != 2:
		return
	_centre = (middles[0] + middles[1]) * 0.5
	var apart: Vector3 = middles[0] - middles[1]
	# The fence runs across the lot's longer way between the two houses.
	var normal: Vector3 = Vector3(1.0, 0.0, 0.0) if absf(apart.x) > absf(apart.z) \
		else Vector3(0.0, 0.0, 1.0)
	for t: int in level.teams.size():
		var side: float = signf((middles[t] - _centre).dot(normal))
		var face: Vector3 = -normal * side
		var along: Vector3 = face.cross(Vector3.UP)
		var stand: Vector3 = _centre + normal * side * STAND_OUT
		for slot: int in MEMBERS:
			var foot: Vector3 = stand + along * (float(slot) - float(MEMBERS - 1) * 0.5) * SPACING
			_stand(make_figure, level.teams[t].id, slot, t, foot, face)
	_build_clouds(level)
	_build_car(level)

func _stand(make_figure: Callable, team: StringName, slot: int, family: int, foot: Vector3,
		face: Vector3) -> void:
	var holder: Node3D = make_figure.call(team, null, slot) as Node3D
	if holder == null:
		return
	add_child(holder)
	holder.global_position = foot
	holder.rotation = Vector3(0.0, atan2(face.x, face.z), 0.0)
	var art: Node3D = holder.get_child(0) as Node3D
	var player: AnimationPlayer = FigureAnimation.attach(art) if art != null else null
	if player != null and player.has_animation(&"idle"):
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.play(&"idle")
		player.seek(0.5, true)
	else:
		player = null
	var member: FamilyMember = ArtTheme.current().member_for(team, slot, false)
	_cast.append({
		"slot": slot, "family": family, "facing": face,
		"group": FamilyLineup.title_group(member.id if member != null else &""),
		"rig": FamilyLineup.rig_for(art, player) if art != null else {},
	})

## Places the menu camera for this frame (GreyBoxMain._orbit_menu_camera).
func aim(camera: Camera3D, delta: float) -> void:
	_sway = fmod(_sway + delta / SWAY_SECONDS, 1.0)
	var angle: float = deg_to_rad(SWAY_FROM_DEG + SWAY_DEG * sin(TAU * _sway))
	var at: Vector3 = _centre + Vector3(sin(angle) * CAMERA_BACK, CAMERA_UP, -cos(angle) * CAMERA_BACK)
	var ahead: Vector3 = _centre - at
	ahead.y = 0.0
	var right: Vector3 = ahead.normalized().cross(Vector3.UP)
	camera.fov = FOV
	camera.global_position = at
	camera.look_at(_centre + Vector3.UP * LOOK_UP - right * SHIFT, Vector3.UP)

func _process(delta: float) -> void:
	_time += delta
	for cast: Dictionary in _cast:
		var into: float = fmod(_time + GESTURE_EVERY * 0.5 * float(cast["family"]), GESTURE_EVERY)
		FamilyLineup.pose_gesture(cast["rig"], cast["group"],
			FamilyLineup.gesture_progress(int(cast["slot"]), into), cast["facing"])
	for cloud: Node3D in _clouds:
		cloud.position.x += CLOUD_SPEED * delta
		if cloud.position.x > _centre.x + CLOUD_SPAN * 0.5:
			cloud.position.x -= CLOUD_SPAN
	_drive(delta)

# ---- clouds ----

func _build_clouds(level: GreyBoxLevel) -> void:
	var ramp: Gradient = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
	var blob: GradientTexture2D = GradientTexture2D.new()
	blob.gradient = ramp
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	blob.width = 128
	blob.height = 128
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_texture = blob
	look.albedo_color = Color(1.0, 0.95, 0.9)
	look.disable_fog = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.disable_receive_shadows = true
	# The camera stands on the families' -z side looking +z (aim), so the clouds
	# go on the +z side, beyond the back street.
	for i: int in CLOUDS:
		var cloud: Node3D = Node3D.new()
		cloud.position = Vector3(
			_centre.x - CLOUD_SPAN * 0.5 + CLOUD_SPAN * (float(i) + _rng.randf_range(0.1, 0.9)) / float(CLOUDS),
			_centre.y + _rng.randf_range(CLOUD_LOW, CLOUD_HIGH),
			_centre.z + CLOUD_FROM + _rng.randf_range(0.0, CLOUD_DEPTH))
		var width: float = _rng.randf_range(1400.0, 2400.0)
		var offsets: Array[float] = [0.0, -0.3, 0.3]
		for part: int in 3:
			var quad: MeshInstance3D = MeshInstance3D.new()
			var mesh: QuadMesh = QuadMesh.new()
			var w: float = width * (1.0 if part == 0 else _rng.randf_range(0.5, 0.75))
			mesh.size = Vector2(w, w * _rng.randf_range(0.28, 0.4))
			quad.mesh = mesh
			quad.material_override = look
			quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			quad.position = Vector3(offsets[part] * width,
				0.0 if part == 0 else width * _rng.randf_range(0.04, 0.1), float(part))
			cloud.add_child(quad)
		add_child(cloud)
		_clouds.append(cloud)

# ---- the car ----

func _build_car(level: GreyBoxLevel) -> void:
	var lot: AABB = level.collision.bounds
	# The back street (the lot's +z edge, away from the camera), along x.
	var back_z: float = lot.end.z
	var outward: float = 1.0
	_car_from = lot.position.x - 1500.0
	_car_to = lot.end.x + 1500.0
	_car = Node3D.new()
	_car.visible = false
	_car.set_meta(&"lanes", Vector2(back_z + outward * (ExteriorBuilder.PAVEMENT_WIDTH + 175.0),
		back_z + outward * (ExteriorBuilder.PAVEMENT_WIDTH + ExteriorBuilder.ROAD_WIDTH - 175.0)))
	_car_body = StandardMaterial3D.new()
	_car_body.roughness = 0.45
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.albedo_color = Color(0.2, 0.24, 0.28)
	glass.roughness = 0.2
	var tyre: StandardMaterial3D = StandardMaterial3D.new()
	tyre.albedo_color = Color(0.1, 0.1, 0.1)
	tyre.roughness = 0.9
	var wheel: float = 32.0
	# Length along x, width along z; the car's floor sits on its wheels.
	_car_box(Vector3(0.0, wheel + 45.0, 0.0), Vector3(430.0, 70.0, 180.0), _car_body)
	_car_box(Vector3(-20.0, wheel + 110.0, 0.0), Vector3(230.0, 62.0, 166.0), glass)
	_car_box(Vector3(-20.0, wheel + 143.0, 0.0), Vector3(214.0, 6.0, 168.0), _car_body)
	for x: float in [-140.0, 140.0]:
		for z: float in [-80.0, 80.0]:
			_car_box(Vector3(x, wheel, z), Vector3(wheel * 2.0, wheel * 2.0, 24.0), tyre)
	_car.position.y = _centre.y + ExteriorBuilder.ROAD_LIFT
	add_child(_car)

func _car_box(at: Vector3, size: Vector3, look: StandardMaterial3D) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = look
	part.position = at
	_car.add_child(part)

func _drive(delta: float) -> void:
	if _car == null:
		return
	if not _car.visible:
		_car_wait -= delta
		if _car_wait > 0.0:
			return
		_car_dir = 1.0 if _rng.randf() < 0.5 else -1.0
		var lanes: Vector2 = _car.get_meta(&"lanes")
		_car.position.z = lanes.x if _car_dir < 0.0 else lanes.y
		_car.position.x = _car_from if _car_dir > 0.0 else _car_to
		_car.rotation.y = 0.0 if _car_dir > 0.0 else PI
		_car_body.albedo_color = CAR_COLOURS[_rng.randi() % CAR_COLOURS.size()]
		_car.visible = true
		return
	_car.position.x += _car_dir * CAR_SPEED * delta
	if (_car_dir > 0.0 and _car.position.x > _car_to) or (_car_dir < 0.0 and _car.position.x < _car_from):
		_car.visible = false
		_car_wait = _rng.randf_range(CAR_EVERY_MIN, CAR_EVERY_MAX)
