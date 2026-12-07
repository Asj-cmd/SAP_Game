class_name EndSet
extends Node3D
## The two sets of the match end sequence (PT6-11), built at the start of the
## sequence and freed when it ends. Never in LevelDef, collision or the sim;
## nothing here is read by a rule.
##
## SQUALOR (PT10-11), on the pavement in front of the losing family's own house,
## at the street kerb: they sit on their belongings (two cardboard boxes, their
## old armchair), with a sofa, a TV on a box, a floor lamp, a teddy bear, a
## plant, a shopping cart, a metal bin with a small fire and instant-noodle cups
## about them, and a SOLD board on a tall post in their front lawn behind the
## railings. The street's own hydrant and mailbox (ExteriorBuilder) stand among
## them; the layout leaves their spots clear.
## LUXURY, on the winners' back lawn: a pool, two armchairs (a winner sits in
## one), a gold bathtub, potted plants, piles of cash bundles (on the lawn and on
## the pool's rim) and a rain of bundles that lands on the lawn, never in the
## pool, and stays there.
##
## PT7-5: boxes, armchairs, the tub, the plants and (PT10-11) the losers'
## furniture are Kenney Furniture Kit pieces (CC0, `res://art/props/kenney/`),
## merged into this set's meshes in the colours below by their surface names
## (KENNEY_COLOURS, or a per-piece override); a missing file falls back to the
## primitive or is left out. The pack has no cart, bin to burn in, pool, noodle
## cup or sign: those stay primitives.
##
## The set's own frame: origin at the middle of the family's row (at the feet),
## +Z toward the camera (SQUALOR: out of the lot to the road; LUXURY: out of the
## house's back wall), +X = UP x out. Every prop is placed in that frame, so the
## set is the same on both lots (the houses are point-symmetric).
## Static props are merged into one mesh per material; the fire, smoke and the
## cash rain move in `advance`. Colours are the constants below (one file).

enum Kind { SQUALOR, LUXURY }

## What each family member does, by slot (slot % 4), per set. PT11-4: the
## crier is slot 0 (the dad, on a box), so every team size from 2v2 has one;
## the others slump (a box, the old armchair) or poke at noodles. Every winner
## dances, each its own way (`clip_for`).
const SQUALOR_ROLES: Array[StringName] = [&"cry", &"armchair", &"noodles", &"box"]
const LUXURY_ROLES: Array[StringName] = [&"dance", &"cash_overhead", &"lounge", &"tub"]
## Where each slot stands in the set's frame (x, z) and which way it faces.
## SQUALOR (PT10-11): the row along the pavement, the kerb's inner edge at
## SQUALOR_KERB; the street hydrant stands at SQUALOR_HYDRANT, between slots 2 and 3.
const SQUALOR_SPOTS: Array[Vector2] = [Vector2(60, 0), Vector2(270, -15), Vector2(-50, 10), Vector2(-262, 5)]
const SQUALOR_FACES: Array[Vector2] = [Vector2(0.1, 1), Vector2(-0.3, 1), Vector2(0.2, 1), Vector2(0.25, 1)]
## Where the street is in the SQUALOR frame (GreyBoxMain places the frame from
## ExteriorBuilder's street): the railings' line, the kerb's inner edge, the
## hydrant and the mailbox (x, z). Props keep clear of them.
const SQUALOR_RAILING: float = -140.0
const SQUALOR_KERB: float = 66.0
const SQUALOR_HYDRANT: Vector2 = Vector2(-155.0, 50.0)
const SQUALOR_MAILBOX: Vector2 = Vector2(150.0, -78.0)
## The SOLD board: its post's foot (x, z: in the front lawn behind the railings),
## how far below the pavement the lawn is, the post's height, the board's size
## and how far the board's bottom clears the railings' piers (232 over the lawn).
const SOLD_FOOT: Vector2 = Vector2(-90.0, -235.0)
const SOLD_LAWN_DROP: float = 12.0
const SOLD_POST: float = 372.0
const SOLD_BOARD: Vector2 = Vector2(170.0, 92.0)
const SOLD_BOARD_BOTTOM: float = 250.0
const LUXURY_SPOTS: Array[Vector2] = [Vector2(-80, 0), Vector2(120, -10), Vector2(-330, 30), Vector2(350, 20)]
const LUXURY_FACES: Array[Vector2] = [Vector2(0.1, 1), Vector2(-0.1, 1), Vector2(0.35, 1), Vector2(-0.35, 1)]

## Colours (albedo, roughness, metallic).
const COLOURS: Dictionary[StringName, Array] = {
	&"cardboard": [Color(0.62, 0.46, 0.29), 0.9, 0.0],
	&"tape": [Color(0.76, 0.64, 0.45), 0.6, 0.0],
	&"chrome": [Color(0.62, 0.63, 0.64), 0.4, 0.6],
	&"dark": [Color(0.1, 0.1, 0.1), 0.8, 0.0],
	&"bin": [Color(0.42, 0.43, 0.42), 0.55, 0.5],
	&"ash": [Color(0.16, 0.14, 0.13), 1.0, 0.0],
	&"wood": [Color(0.42, 0.3, 0.19), 0.85, 0.0],
	&"white": [Color(0.94, 0.93, 0.9), 0.6, 0.0],
	&"red": [Color(0.74, 0.12, 0.1), 0.6, 0.0],
	&"blanket": [Color(0.33, 0.38, 0.5), 0.95, 0.0],
	&"noodle": [Color(0.93, 0.83, 0.5), 0.8, 0.0],
	&"stone": [Color(0.86, 0.83, 0.77), 0.8, 0.0],
	&"water": [Color(0.2, 0.5, 0.66), 0.1, 0.0],
	&"teak": [Color(0.55, 0.38, 0.22), 0.7, 0.0],
	&"cushion": [Color(0.96, 0.95, 0.9), 0.85, 0.0],
	&"gold": [Color(1.0, 0.8, 0.32), 0.25, 0.65],
	&"foam": [Color(0.98, 0.98, 0.97), 0.9, 0.0],
	&"shades": [Color(0.04, 0.04, 0.05), 0.15, 0.2],
	&"leaf": [Color(0.28, 0.42, 0.22), 0.8, 0.0],
	&"pot": [Color(0.86, 0.84, 0.8), 0.5, 0.0],
	# PT10-11: the losers' furniture, faded.
	&"armchair": [Color(0.45, 0.37, 0.3), 0.95, 0.0],
	&"sofa": [Color(0.5, 0.44, 0.27), 0.95, 0.0],
	&"shade": [Color(0.9, 0.85, 0.72), 0.85, 0.0],
	&"bear": [Color(0.58, 0.41, 0.25), 1.0, 0.0],
	&"screen": [Color(0.12, 0.13, 0.13), 0.3, 0.0],
}
## PT10-11: per-piece surface colours for the losers' furniture (over KENNEY_COLOURS).
const NO_COLOURS: Dictionary[String, StringName] = {}
const SHABBY_ARMCHAIR: Dictionary[String, StringName] = {"fabric": &"armchair", "wood": &"wood"}
const SHABBY_SOFA: Dictionary[String, StringName] = {"fabric": &"sofa", "wood": &"wood"}
const SHABBY_TV: Dictionary[String, StringName] = {"screen": &"screen", "wood": &"wood"}
const SHABBY_LAMP: Dictionary[String, StringName] = {"lampshade": &"shade", "steel": &"chrome"}
const SHABBY_BEAR: Dictionary[String, StringName] = {"fabric": &"bear", "screen": &"dark"}

## PT7-5: the Kenney pieces, and which colour above each of their surface names
## (the names import_asset.gd gave them, see each .source.json) takes.
const KENNEY_DIR: String = "res://art/props/kenney/"
const KENNEY_COLOURS: Dictionary[String, StringName] = {
	"cardboard": &"cardboard", "cardboard_dark": &"tape",
	"fabric": &"cushion", "wood": &"teak",
	"enamel": &"gold", "steel": &"gold",
	"plant": &"leaf", "painted": &"pot",
}
## The open box's flaps reach out this many times its body's width.
const OPEN_BOX_SPREAD: float = 37.2 / 21.3
## The armchair (lounge_chair.glb): its seat at this share of its height, the
## back cushion's front this share of its depth behind its middle, the seat
## cushion running from there to its front edge (0.8 of the depth).
const CHAIR_SEAT_SHARE: float = 0.5
const CHAIR_BACK_SHARE: float = 0.3
const CHAIR_CUSHION_SHARE: float = 0.8
## The bathtub (bathtub.glb): rim and inside floor as shares of its height.
const TUB_RIM_SHARE: float = 35.0 / 42.0
const TUB_FLOOR_SHARE: float = 9.0 / 42.0
## A sitting body (the `sit` clip): the buttocks this share of the drawn height
## below and behind the hip joints; the seat's front edge at the knees. Used with
## the figure's measured hips/knees (`dress_role`'s `sit`), or with the defaults
## below when nothing was measured.
const SIT_BUTT_SHARE: float = 0.05
const SIT_DEFAULT_HIP: Vector3 = Vector3(0.0, 0.29, -0.23)
const SIT_DEFAULT_KNEE: Vector3 = Vector3(0.0, 0.29, -0.06)
const SIT_DEFAULT_LIFT: float = 0.029
## The box the losers' dad sits on is this wide.
const SEAT_BOX_WIDTH: float = 52.0
const FLAME_COLOURS: Array[Color] = [Color(1.0, 0.42, 0.08), Color(1.0, 0.62, 0.12),
	Color(1.0, 0.82, 0.3), Color(0.98, 0.5, 0.1)]
## PT10-11: the smoke puffs read as brown balls against the brick in both
## frames (also after the redo made them lighter), so none are drawn; set
## SMOKE_PUFFS to 2 to bring them back.
const SMOKE_COLOUR: Color = Color(0.74, 0.73, 0.72, 0.3)
const SMOKE_PUFFS: int = 0

## The gold tub's rim (a winner stands in it).
const LUXURY_TUB_RIM: float = 52.0

## The cash rain: how many bundles, over what box (set frame), how fast. PT10-11:
## each bundle falls once from RAIN_LOW .. RAIN_LOW + RAIN_SPREAD high (at the
## start of the winners' shot, EndSequence.SPLIT), turns flat over its last
## RAIN_SETTLE and stays on the lawn. Bundles are only dropped over open lawn:
## never over the pool and its rim (POOL_* below, plus RAIN_CLEAR), nor within
## RAIN_CLEAR of a family spot, the tub or the spare armchair.
const RAIN_COUNT: int = 54
const RAIN_HALF_X: float = 480.0
const RAIN_Z: Vector2 = Vector2(-160.0, 380.0)
const RAIN_LOW: float = 220.0
const RAIN_SPREAD: float = 950.0
const RAIN_SPEED: float = 170.0
const RAIN_SETTLE: float = 40.0
const RAIN_CLEAR: float = 45.0
## The pool, in the LUXURY frame: its middle, the water's size, the rim's height
## and width.
const POOL_AT: Vector3 = Vector3(0.0, 0.0, 300.0)
const POOL_SIZE: Vector2 = Vector2(540.0, 210.0)
const POOL_RIM: float = 22.0
const POOL_EDGE: float = 24.0
## The spare armchair (LUXURY), its foot and turn.
const SPARE_CHAIR_AT: Vector3 = Vector3(-470.0, 0.0, -90.0)
const SPARE_CHAIR_TURN: float = 18.0

var kind: Kind = Kind.SQUALOR
## Per slot (0..3): {at: Vector3 world feet, face: Vector3 world direction, role}.
var spots: Array[Dictionary] = []

var _materials: Dictionary[StringName, StandardMaterial3D] = {}
var _tools: Dictionary[StringName, SurfaceTool] = {}
var _flames: Array[MeshInstance3D] = []
var _smoke: Array[MeshInstance3D] = []
var _rain: MultiMeshInstance3D = null
## Per rain bundle: (x, z, speed share, start height share) and its tumble axis.
var _rain_seeds: Array[Vector4] = []
var _rain_axes: Array[Vector3] = []
var _bundle_mesh: Mesh = null
var _bundle_material: Material = null
var _bundle_size: Vector3 = Vector3(20.0, 8.0, 10.0)
var _font: Font = null
var _sign_text: String = "SOLD"

## A set of `kind` for a family whose row middle (feet) is `centre` and whose
## camera side is `out` (see the frame above). `bundle_mesh` / `bundle_material`
## draw the cash (may be null: then a plain green box). `font` and `sign_text`
## dress the losers' sign.
static func build(set_kind: Kind, centre: Vector3, out: Vector3, bundle_mesh: Mesh,
		bundle_material: Material, font: Font = null, sign_text: String = "SOLD") -> EndSet:
	var made: EndSet = EndSet.new()
	made.kind = set_kind
	made.name = "EndSet%s" % ("Squalor" if set_kind == Kind.SQUALOR else "Luxury")
	var z: Vector3 = Vector3(out.x, 0.0, out.z).normalized()
	var x: Vector3 = Vector3.UP.cross(z)
	made.transform = Transform3D(Basis(x, Vector3.UP, z), centre)
	made._bundle_mesh = bundle_mesh
	made._bundle_material = bundle_material
	if bundle_mesh != null:
		made._bundle_size = bundle_mesh.get_aabb().size
	made._font = font
	made._sign_text = sign_text
	var roles: Array[StringName] = SQUALOR_ROLES if set_kind == Kind.SQUALOR else LUXURY_ROLES
	var places: Array[Vector2] = SQUALOR_SPOTS if set_kind == Kind.SQUALOR else LUXURY_SPOTS
	var faces: Array[Vector2] = SQUALOR_FACES if set_kind == Kind.SQUALOR else LUXURY_FACES
	for i: int in roles.size():
		var face: Vector3 = made.transform.basis * Vector3(faces[i].x, 0.0, faces[i].y).normalized()
		made.spots.append({"at": made.transform * Vector3(places[i].x, 0.0, places[i].y),
			"face": face, "role": roles[i]})
	if set_kind == Kind.SQUALOR:
		made._squalor()
	else:
		made._luxury()
	made._finish()
	return made

## The clip a role plays (PT11-4: every one loops and moves).
static func clip_for(role: StringName) -> StringName:
	match role:
		&"cry":
			return &"cry"
		&"box", &"armchair":
			return &"slump"
		&"noodles":
			return &"poke_noodles"
		&"dance":
			return &"dance"
		&"cash_overhead":
			return &"carry_dance"
		&"lounge":
			return &"dance_seat"
		&"tub":
			return &"dance_tub"
	return &"idle"

## True for a role that sits on a seat fitted to the body's `sit` clip (a box,
## an armchair); its own clip is a sitting one.
static func sits(role: StringName) -> bool:
	return role in [&"box", &"cry", &"armchair", &"lounge"]

## Builds what a member's role needs around it and returns where its figure
## goes (world): a closed cardboard box to sit on (the losers' dad), an armchair
## to sit in (a winner), a gold tub to stand in (raised onto its floor). `stand`
## is where it would stand, `height` its drawn height, `sit` (sitting roles) the
## figure measured in its `sit` clip, in `stand`'s space: {hip, knee (the joints'
## middles), lift (how far the clip sinks its feet below the standing pose)};
## empty: the SIT_DEFAULT_* shares. Any other role: `stand` unchanged.
func dress_role(role: StringName, stand: Transform3D, height: float, sit: Dictionary = {}) -> Transform3D:
	var local: Transform3D = transform.affine_inverse() * stand
	var placed: Transform3D = stand
	match role:
		&"box", &"cry", &"lounge", &"armchair":
			var seat: Vector3 = seat_for(sit, height)
			var lift: float = float(sit.get("lift", height * SIT_DEFAULT_LIFT))
			placed = Transform3D(stand.basis, stand.origin + Vector3.UP * lift)
			if role == &"box" or role == &"cry":
				var depth: float = seat.z - seat.y
				var box_at: Transform3D = Transform3D(local.basis,
					local.origin + local.basis.z * (seat.y + depth * 0.5))
				_box_prop(box_at, Vector3(SEAT_BOX_WIDTH, seat.x, depth), 0.0)
			else:
				var natural: Vector3 = kenney_size("lounge_chair")
				if natural.y > 0.0:
					var grow: float = seat.x / (natural.y * CHAIR_SEAT_SHARE)
					var depth: float = (seat.z - seat.y) / CHAIR_CUSHION_SHARE
					var chair_at: Transform3D = Transform3D(local.basis,
						local.origin + local.basis.z * (seat.y + depth * CHAIR_BACK_SHARE))
					_kenney("lounge_chair", Vector3(natural.x * grow, natural.y * grow, depth), chair_at,
						SHABBY_ARMCHAIR if role == &"armchair" else NO_COLOURS)
				else:
					_box(&"cushion", Vector3(SEAT_BOX_WIDTH, seat.x, seat.z - seat.y), Transform3D(local.basis,
						local.origin + local.basis.z * (seat.y + seat.z) * 0.5 + Vector3.UP * seat.x * 0.5))
		&"tub":
			var tub_at: Transform3D = Transform3D(local.basis, local.origin + local.basis.z * 6.0)
			var natural: Vector3 = kenney_size("bathtub")
			if natural.y > 0.0:
				var grow: float = LUXURY_TUB_RIM / (natural.y * TUB_RIM_SHARE)
				_kenney("bathtub", natural * grow, tub_at)
				placed = Transform3D(stand.basis, stand.origin + Vector3.UP * natural.y * grow * TUB_FLOOR_SHARE)
			else:
				_tub(tub_at, LUXURY_TUB_RIM)
	_finish()
	return placed

## A sitting body's seat in its standing spot's space: x the seat's top, y its
## back edge, z its front edge (along the body's facing, +z), from `sit` (see
## `dress_role`) or the default shares.
static func seat_for(sit: Dictionary, height: float) -> Vector3:
	var hip: Vector3 = sit.get("hip", SIT_DEFAULT_HIP * height)
	var knee: Vector3 = sit.get("knee", SIT_DEFAULT_KNEE * height)
	var lift: float = float(sit.get("lift", height * SIT_DEFAULT_LIFT))
	var back: float = hip.z - height * SIT_BUTT_SHARE
	var front: float = maxf(knee.z, back + height * 0.15)
	return Vector3(hip.y + lift - height * SIT_BUTT_SHARE, back, front)

## Moves the fire, smoke and cash rain to `t` seconds into the sequence.
func advance(t: float) -> void:
	for i: int in _flames.size():
		var flame: MeshInstance3D = _flames[i]
		var base: Vector3 = flame.get_meta(&"base")
		var flicker: float = 0.72 + 0.22 * sin(t * (11.0 + i * 2.3) + i * 1.9) \
			+ 0.12 * sin(t * (23.0 + i * 3.1) + i)
		flame.scale = Vector3(1.0 + 0.12 * sin(t * 17.0 + i), flicker, 1.0 + 0.1 * cos(t * 13.0 + i))
		flame.position = base + Vector3(2.0 * sin(t * 9.0 + i * 2.0), 0.0, 2.0 * cos(t * 7.0 + i))
	for cloud: MeshInstance3D in _smoke:
		var cycle: float = fmod(t * 0.5 + float(cloud.get_meta(&"phase")), 1.0)
		cloud.position = cloud.get_meta(&"base") + Vector3(10.0 * sin(t * 1.3 + cycle * 3.0), cycle * 110.0, 0.0)
		cloud.scale = Vector3.ONE * (0.6 + cycle * 1.1)
		cloud.transparency = clampf(cycle * 1.1, 0.0, 1.0)
	if _rain != null:
		var since: float = maxf(t - EndSequence.SPLIT, 0.0)
		var rest: float = -_bundle_aabb_bottom()
		for i: int in _rain_seeds.size():
			var drop: Vector4 = _rain_seeds[i]
			var start: float = RAIN_LOW + drop.w * RAIN_SPREAD
			var y: float = maxf(start - since * RAIN_SPEED * (0.8 + 0.4 * drop.z), rest)
			var spin: Quaternion = Quaternion(_rain_axes[i], since * (3.0 + 4.0 * drop.z) + drop.w * TAU)
			# Lying flat once down, turned about UP only; eased in over RAIN_SETTLE.
			var flat: Quaternion = Quaternion(Vector3.UP, drop.w * TAU * 3.0)
			var settle: float = clampf(1.0 - (y - rest) / RAIN_SETTLE, 0.0, 1.0)
			_rain.multimesh.set_instance_transform(i, Transform3D(Basis(spin.slerp(flat, settle)),
				Vector3(drop.x, y, drop.y)))

## Sunglasses for a head (PT6-11, every winner): two dark lenses, a bridge and
## two arms, sized from `head` (the head's width). Origin between the lenses,
## lenses facing +Z, arms back along -Z.
static func sunglasses(head: float) -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "Sunglasses"
	var lens: Vector3 = Vector3(head * 0.36, head * 0.2, head * 0.05)
	for side: float in [-1.0, 1.0]:
		made._box(&"shades", lens, Transform3D(Basis(), Vector3(side * head * 0.22, 0.0, 0.0)))
		made._box(&"shades", Vector3(head * 0.035, head * 0.05, head * 0.62),
			Transform3D(Basis(), Vector3(side * head * 0.42, head * 0.04, -head * 0.3)))
	made._box(&"shades", Vector3(head * 0.12, head * 0.04, head * 0.04),
		Transform3D(Basis(), Vector3(0.0, head * 0.05, 0.0)))
	made._finish()
	return made

## An instant-noodle cup (for a hand), base at the origin.
static func noodle_cup() -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "NoodleCup"
	made._cup(Transform3D.IDENTITY)
	made._finish()
	return made

# ---- the two sets ----

func _squalor() -> void:
	# The bin with its fire, at the kerb between the dad's box and the armchair.
	var bin_at: Vector3 = Vector3(168.0, 0.0, 42.0)
	_cylinder(&"bin", 30.0, 26.0, 72.0, Transform3D(Basis(), bin_at + Vector3(0.0, 36.0, 0.0)))
	_cylinder(&"bin", 32.0, 32.0, 4.0, Transform3D(Basis(), bin_at + Vector3(0.0, 71.0, 0.0)))
	for ring: float in [20.0, 48.0]:
		_cylinder(&"bin", 30.5, 30.5, 3.0, Transform3D(Basis(), bin_at + Vector3(0.0, ring, 0.0)))
	_cylinder(&"ash", 28.0, 28.0, 2.0, Transform3D(Basis(), bin_at + Vector3(0.0, 68.0, 0.0)))
	var heights: Array[float] = [52.0, 40.0, 34.0, 46.0]
	var offsets: Array[Vector2] = [Vector2(0, 0), Vector2(11, 7), Vector2(-10, 9), Vector2(-4, -11)]
	for i: int in 4:
		var flame: MeshInstance3D = MeshInstance3D.new()
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 13.0 - i * 1.5
		cone.height = heights[i]
		cone.radial_segments = 7
		cone.rings = 1
		flame.mesh = cone
		var fire: StandardMaterial3D = StandardMaterial3D.new()
		fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fire.albedo_color = FLAME_COLOURS[i % FLAME_COLOURS.size()]
		flame.material_override = fire
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var base: Vector3 = bin_at + Vector3(offsets[i].x, 70.0 + heights[i] * 0.5, offsets[i].y)
		flame.position = base
		flame.set_meta(&"base", base)
		add_child(flame)
		_flames.append(flame)
	# SMOKE_PUFFS soft grey puffs rising over it, out of step (none, see above).
	var puff: SphereMesh = SphereMesh.new()
	puff.radius = 16.0
	puff.height = 28.0
	puff.radial_segments = 12
	puff.rings = 6
	var smoke: StandardMaterial3D = StandardMaterial3D.new()
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.albedo_color = SMOKE_COLOUR
	smoke.roughness = 1.0
	for i: int in SMOKE_PUFFS:
		var cloud: MeshInstance3D = MeshInstance3D.new()
		cloud.mesh = puff
		cloud.material_override = smoke
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.set_meta(&"base", bin_at + Vector3(0.0, 115.0, 0.0))
		cloud.set_meta(&"phase", i * 0.5)
		cloud.position = cloud.get_meta(&"base")
		add_child(cloud)
		_smoke.append(cloud)

	# PT10-11: their belongings along the railings behind them, and on the kerb.
	# The sofa against the railings at the left end, the teddy bear on it.
	var sofa: Vector3 = kenney_size("sofa")
	var sofa_at: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(6.0)), Vector3(-385.0, 0.0, -80.0))
	if sofa.y > 0.0:
		var grow: float = 170.0 / maxf(sofa.x, 1.0)
		_kenney("sofa", sofa * grow, sofa_at, SHABBY_SOFA)
		var bear: Vector3 = kenney_size("bear")
		if bear.y > 0.0:
			_kenney("bear", bear, sofa_at * Transform3D(Basis(Vector3.UP, deg_to_rad(-20.0)),
				Vector3(45.0, sofa.y * grow * 0.42, 4.0)), SHABBY_BEAR)
	# The TV on a closed box, screen out, the floor lamp beside it.
	_box_prop(Transform3D(Basis(Vector3.UP, deg_to_rad(-8.0)), Vector3(-185.0, 0.0, -88.0)), Vector3(62.0, 48.0, 54.0), 0.0)
	var tv: Vector3 = kenney_size("tv_vintage")
	if tv.y > 0.0:
		_kenney("tv_vintage", tv * 0.8, Transform3D(Basis(Vector3.UP, deg_to_rad(-14.0)),
			Vector3(-185.0, 48.0, -86.0)), SHABBY_TV)
	var lamp: Vector3 = kenney_size("floor_lamp")
	if lamp.y > 0.0:
		_kenney("floor_lamp", lamp * 0.95, Transform3D(Basis(), Vector3(-95.0, 0.0, -112.0)), SHABBY_LAMP)
	# A potted plant and a stack of boxes by the gate end, an open box at the kerb.
	# (A railing pier stands at about x 15, the gate's piers at 208 and 482.)
	_kenney("potted_plant", kenney_size("potted_plant") * 1.1, Transform3D(Basis(), Vector3(390.0, 0.0, -92.0)))
	_box_prop(Transform3D(Basis(Vector3.UP, deg_to_rad(8.0)), Vector3(88.0, 0.0, -92.0)), Vector3(70.0, 55.0, 60.0), 0.0)
	_box_prop(Transform3D(Basis(Vector3.UP, deg_to_rad(-14.0)), Vector3(92.0, 55.0, -90.0)), Vector3(52.0, 42.0, 46.0), 0.0)
	_box_prop(Transform3D(Basis(Vector3.UP, deg_to_rad(35.0)), Vector3(-430.0, 0.0, 30.0)), Vector3(46.0, 36.0, 40.0), 1.0)
	# The shopping cart at the right end, angled, a box and a blanket in it.
	_cart(Transform3D(Basis(Vector3.UP, deg_to_rad(-24.0)), Vector3(445.0, 0.0, -20.0)))
	# Noodle cups on the pavement, one tipped over in the gutter.
	for at: Vector2 in [Vector2(-110, 40), Vector2(10, 52), Vector2(215, 60), Vector2(-205, 55),
			Vector2(330, 30)]:
		_cup(Transform3D(Basis(), Vector3(at.x, 0.0, at.y)))
	_cup(Transform3D(Basis(Vector3.FORWARD, deg_to_rad(90.0)), Vector3(95.0, -5.0, SQUALOR_KERB + 30.0)))
	# SOLD on a tall post in their front lawn, behind the railings, its board
	# above the railings and the family's heads, facing the street.
	_sign(Vector3(SOLD_FOOT.x, -SOLD_LAWN_DROP, SOLD_FOOT.y))

func _luxury() -> void:
	# The pool: a low box, stone rim, blue water just under the rim.
	var pool: Vector3 = POOL_AT
	var size: Vector2 = POOL_SIZE
	var rim: float = POOL_RIM
	var edge: float = POOL_EDGE
	_box(&"stone", Vector3(size.x + edge * 2.0, rim, edge), Transform3D(Basis(), pool + Vector3(0, rim * 0.5, -(size.y + edge) * 0.5)))
	_box(&"stone", Vector3(size.x + edge * 2.0, rim, edge), Transform3D(Basis(), pool + Vector3(0, rim * 0.5, (size.y + edge) * 0.5)))
	_box(&"stone", Vector3(edge, rim, size.y), Transform3D(Basis(), pool + Vector3(-(size.x + edge) * 0.5, rim * 0.5, 0)))
	_box(&"stone", Vector3(edge, rim, size.y), Transform3D(Basis(), pool + Vector3((size.x + edge) * 0.5, rim * 0.5, 0)))
	_box(&"water", Vector3(size.x, rim - 4.0, size.y), Transform3D(Basis(), pool + Vector3(0, (rim - 4.0) * 0.5, 0)))
	# The second (empty) armchair, at the far left, cash on its seat.
	var spare: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(SPARE_CHAIR_TURN)), SPARE_CHAIR_AT)
	var chair: Vector3 = kenney_size("lounge_chair")
	if chair.y > 0.0:
		var grow: float = 40.0 / (chair.y * CHAIR_SEAT_SHARE)
		_kenney("lounge_chair", chair * grow, spare)
		_pile(spare * Transform3D(Basis(), Vector3(0.0, 40.0, chair.z * grow * 0.1)), 2, 2)
	else:
		_lounger(spare, 40.0)
		_pile(spare * Transform3D(Basis(), Vector3(0.0, 41.0, 10.0)), 2, 2)
	# Two potted plants against the house, either side of the family.
	for at: Vector3 in [Vector3(-250.0, 0.0, -170.0), Vector3(250.0, 0.0, -200.0)]:
		_kenney("potted_plant", kenney_size("potted_plant") * 1.3, Transform3D(Basis(), at))
	# Piles of cash: a big one between the dancer and the tub, two smaller.
	_pile(Transform3D(Basis(Vector3.UP, deg_to_rad(12.0)), Vector3(250.0, 0.0, -80.0)), 4, 3)
	_pile(Transform3D(Basis(Vector3.UP, deg_to_rad(-20.0)), Vector3(-210.0, 0.0, 110.0)), 3, 2)
	_pile(Transform3D(Basis(Vector3.UP, deg_to_rad(40.0)), Vector3(40.0, 0.0, 150.0)), 2, 1)
	# PT10-11: two short stacks on the family-side rim's TOP, one bundle across
	# (its short side over the rim's width), so they neither hang over the water
	# nor sink into the stone.
	var near_rim: float = pool.z - (size.y + edge) * 0.5
	for x: float in [-170.0, 190.0]:
		_rim_row(Vector3(x, rim, near_rim), 3, 2)
	# The rain.
	_rain = MultiMeshInstance3D.new()
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _bundle_mesh if _bundle_mesh != null else _plain_bundle()
	many.instance_count = RAIN_COUNT
	_rain.multimesh = many
	if _bundle_material != null:
		_rain.material_override = _bundle_material
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 6011
	var keep_clear: Array[Vector3] = [SPARE_CHAIR_AT, Vector3(250.0, 0.0, -80.0), Vector3(-210.0, 0.0, 110.0),
		Vector3(40.0, 0.0, 150.0), Vector3(-250.0, 0.0, -170.0), Vector3(250.0, 0.0, -200.0)]
	for spot: Vector2 in LUXURY_SPOTS:
		keep_clear.append(Vector3(spot.x, 0.0, spot.y))
	while _rain_seeds.size() < RAIN_COUNT:
		var x: float = rng.randf_range(-RAIN_HALF_X, RAIN_HALF_X)
		var z: float = rng.randf_range(RAIN_Z.x, RAIN_Z.y)
		var speed: float = rng.randf()
		var start: float = rng.randf()
		var axis: Vector3 = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if not rain_lands_clear(Vector2(x, z), keep_clear):
			continue
		_rain_seeds.append(Vector4(x, z, speed, start))
		_rain_axes.append(axis.normalized() if axis.length() > 0.01 else Vector3.UP)
	advance(0.0)

## True when a rain bundle dropped at `at` (LUXURY frame, x/z) lands on open
## lawn: off the pool and its rim by RAIN_CLEAR, and RAIN_CLEAR from every point
## in `keep_clear` (the family's spots, the spare armchair).
static func rain_lands_clear(at: Vector2, keep_clear: Array[Vector3]) -> bool:
	var half: Vector2 = POOL_SIZE * 0.5 + Vector2(POOL_EDGE, POOL_EDGE) + Vector2(RAIN_CLEAR, RAIN_CLEAR)
	if absf(at.x - POOL_AT.x) < half.x and absf(at.y - POOL_AT.z) < half.y:
		return false
	for point: Vector3 in keep_clear:
		if at.distance_to(Vector2(point.x, point.z)) < RAIN_CLEAR + 25.0:
			return false
	return true

# ---- props ----

## A cardboard box `size` big, its base centre at `at`; `open` > 0 lifts flaps.
func _carton(at: Transform3D, size: Vector3, open: float) -> void:
	_box(&"cardboard", size, at * Transform3D(Basis(), Vector3(0.0, size.y * 0.5, 0.0)))
	if open > 0.0:
		for side: float in [-1.0, 1.0]:
			var hinge: Transform3D = at * Transform3D(Basis(), Vector3(side * size.x * 0.5, size.y, 0.0))
			var flap: Transform3D = hinge * Transform3D(Basis(Vector3.BACK, side * deg_to_rad(-55.0)), Vector3.ZERO)
			_box(&"cardboard", Vector3(size.x * 0.48, 1.2, size.z * 0.96),
				flap * Transform3D(Basis(), Vector3(side * size.x * 0.24, 0.0, 0.0)))
	else:
		_box(&"tape", Vector3(size.x * 0.14, 0.6, size.z + 0.4), at * Transform3D(Basis(), Vector3(0.0, size.y + 0.3, 0.0)))

## A cardboard box with a body `size` big, its base centre at `at`: the Kenney
## box (open: flaps out, `open` > 0), or the primitive carton without the file.
func _box_prop(at: Transform3D, size: Vector3, open: float) -> void:
	var file: String = "cardboard_box_open" if open > 0.0 else "cardboard_box"
	var spread: Vector3 = Vector3(size.x * OPEN_BOX_SPREAD, size.y, size.z) if open > 0.0 else size
	if not _kenney(file, spread, at):
		_carton(at, size, open)

## The size of Kenney piece `file` as imported (cm); ZERO when it is not there.
static func kenney_size(file: String) -> Vector3:
	var mesh: Mesh = _kenney_mesh(file)
	return mesh.get_aabb().size if mesh != null else Vector3.ZERO

static func _kenney_mesh(file: String) -> Mesh:
	var path: String = KENNEY_DIR + file + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var made: Node = scene.instantiate()
	var view: MeshInstance3D = made as MeshInstance3D
	if view == null:
		var found: Array[Node] = made.find_children("*", "MeshInstance3D", true, false)
		view = found[0] as MeshInstance3D if not found.is_empty() else null
	var mesh: Mesh = view.mesh if view != null else null
	made.free()
	return mesh

## Kenney piece `file` stretched to `size` (its base centre at `at`, its front
## +Z), merged into this set's meshes surface by surface in `colours`, else
## KENNEY_COLOURS (an unlisted name: cardboard). False when the file is not there.
func _kenney(file: String, size: Vector3, at: Transform3D,
		colours: Dictionary[String, StringName] = NO_COLOURS) -> bool:
	var mesh: Mesh = _kenney_mesh(file)
	if mesh == null:
		return false
	var natural: Vector3 = mesh.get_aabb().size
	var stretch: Vector3 = Vector3(size.x / maxf(natural.x, 0.01), size.y / maxf(natural.y, 0.01),
		size.z / maxf(natural.z, 0.01))
	for surface: int in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(surface)
		var named: String = material.resource_name if material != null else ""
		var key: StringName = colours.get(named, KENNEY_COLOURS.get(named, &"cardboard"))
		_append_stretched(key, mesh.surface_get_arrays(surface), stretch, at)
	return true

## An instant-noodle cup, base centre at `at`.
func _cup(at: Transform3D) -> void:
	_cylinder(&"white", 5.2, 4.0, 11.0, at * Transform3D(Basis(), Vector3(0.0, 5.5, 0.0)))
	_cylinder(&"red", 4.9, 4.6, 3.0, at * Transform3D(Basis(), Vector3(0.0, 6.5, 0.0)))
	_cylinder(&"noodle", 5.0, 5.0, 0.8, at * Transform3D(Basis(), Vector3(0.0, 10.8, 0.0)))

## A shopping cart, its footprint centre at `at`, handle toward -Z.
func _cart(at: Transform3D) -> void:
	var rod: float = 2.4
	var w: float = 56.0
	var l: float = 90.0
	var bottom: float = 42.0
	var top: float = 96.0
	# The basket's frame: the four top and bottom edges, the four corners.
	for y: float in [bottom, top]:
		for side: float in [-1.0, 1.0]:
			_box(&"chrome", Vector3(rod, rod, l), at * Transform3D(Basis(), Vector3(side * w * 0.5, y, 0.0)))
			_box(&"chrome", Vector3(w, rod, rod), at * Transform3D(Basis(), Vector3(0.0, y, side * l * 0.5)))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(&"chrome", Vector3(rod, top - bottom, rod), at * Transform3D(Basis(), Vector3(sx * w * 0.5, (top + bottom) * 0.5, sz * l * 0.5)))
	# The mesh: upright wires along the sides and ends, a middle rail.
	for i: int in range(1, 6):
		var z: float = -l * 0.5 + l * i / 6.0
		for side: float in [-1.0, 1.0]:
			_box(&"chrome", Vector3(1.2, top - bottom, 1.2), at * Transform3D(Basis(), Vector3(side * w * 0.5, (top + bottom) * 0.5, z)))
	for i: int in range(1, 4):
		var x: float = -w * 0.5 + w * i / 4.0
		for side: float in [-1.0, 1.0]:
			_box(&"chrome", Vector3(1.2, top - bottom, 1.2), at * Transform3D(Basis(), Vector3(x, (top + bottom) * 0.5, side * l * 0.5)))
	for side: float in [-1.0, 1.0]:
		_box(&"chrome", Vector3(1.2, 1.2, l), at * Transform3D(Basis(), Vector3(side * w * 0.5, (top + bottom) * 0.5, 0.0)))
	_box(&"chrome", Vector3(w, 1.2, l), at * Transform3D(Basis(), Vector3(0.0, bottom, 0.0)))
	# The handle, behind and above the basket.
	_cylinder(&"red", 2.2, 2.2, w + 6.0, at * Transform3D(Basis(Vector3.BACK, deg_to_rad(90.0)), Vector3(0.0, top + 8.0, -l * 0.5 - 12.0)))
	for side: float in [-1.0, 1.0]:
		_box(&"chrome", Vector3(rod, rod, 18.0), at * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(30.0)), Vector3(side * w * 0.5, top + 4.0, -l * 0.5 - 7.0)))
	# Legs, a base and four castors.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(&"chrome", Vector3(rod, bottom - 10.0, rod), at * Transform3D(Basis(), Vector3(sx * (w * 0.5 - 4.0), (bottom + 10.0) * 0.5, sz * (l * 0.5 - 6.0))))
			_cylinder(&"dark", 6.0, 6.0, 3.5, at * Transform3D(Basis(Vector3.BACK, deg_to_rad(90.0)), Vector3(sx * (w * 0.5 - 4.0), 6.0, sz * (l * 0.5 - 6.0))))
	for side: float in [-1.0, 1.0]:
		_box(&"chrome", Vector3(rod, rod, l - 8.0), at * Transform3D(Basis(), Vector3(side * (w * 0.5 - 4.0), 12.0, 0.0)))
	# What is in it: a box and a rolled blanket.
	_carton(at * Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.0, bottom + 1.0, 14.0)), Vector3(38.0, 34.0, 34.0), 1.0)
	_cylinder(&"blanket", 13.0, 13.0, 50.0, at * Transform3D(Basis(Vector3.BACK, deg_to_rad(84.0)), Vector3(0.0, bottom + 14.0, -24.0)))

## The SOLD board (PT10-11) on a tall estate-agent post, its foot at `foot`: an
## arm from the post's top, the board hanging from it on two short rods, its
## bottom SOLD_BOARD_BOTTOM over the foot (clear of the railings), facing +Z.
func _sign(foot: Vector3) -> void:
	var board_size: Vector2 = SOLD_BOARD
	_box(&"wood", Vector3(9.0, SOLD_POST, 9.0), Transform3D(Basis(), foot + Vector3(0.0, SOLD_POST * 0.5, 0.0)))
	var reach: float = board_size.x + 16.0
	var arm_y: float = SOLD_POST - 10.0
	_box(&"wood", Vector3(reach, 8.0, 8.0), Transform3D(Basis(), foot + Vector3(reach * 0.5, arm_y, 0.0)))
	var middle_x: float = 12.0 + board_size.x * 0.5
	var board: Vector3 = foot + Vector3(middle_x, SOLD_BOARD_BOTTOM + board_size.y * 0.5, 0.0)
	_box(&"red", Vector3(board_size.x, board_size.y, 2.5), Transform3D(Basis(), board))
	_box(&"white", Vector3(board_size.x - 12.0, board_size.y - 12.0, 2.9), Transform3D(Basis(), board + Vector3(0.0, 0.0, 0.4)))
	var hang: float = arm_y - 4.0 - (SOLD_BOARD_BOTTOM + board_size.y)
	for side: float in [-1.0, 1.0]:
		_box(&"chrome", Vector3(1.0, hang, 1.0), Transform3D(Basis(), foot + Vector3(middle_x + side * board_size.x * 0.38,
			SOLD_BOARD_BOTTOM + board_size.y + hang * 0.5, 0.0)))
	var words: Label3D = Label3D.new()
	words.text = _sign_text
	words.font_size = 160
	words.pixel_size = 0.3
	words.outline_size = 0
	words.modulate = COLOURS[&"red"][0]
	if _font != null:
		words.font = _font
	words.position = board + Vector3(0.0, 0.0, 2.2)
	words.double_sided = false
	add_child(words)

## A sun lounger, its centre at `at` (foot end toward +Z), cushion top at `seat`,
## `l` long, its back raised `back_degrees` (0: flat, no raised back).
func _lounger(at: Transform3D, seat: float, l: float = 150.0, back_degrees: float = 60.0) -> void:
	var w: float = 66.0
	_box(&"teak", Vector3(w, 6.0, l), at * Transform3D(Basis(), Vector3(0.0, seat - 10.0, 0.0)))
	_box(&"cushion", Vector3(w - 6.0, 6.0, l - 6.0), at * Transform3D(Basis(), Vector3(0.0, seat - 3.0, 0.0)))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(&"teak", Vector3(5.0, seat - 10.0, 5.0), at * Transform3D(Basis(), Vector3(sx * (w * 0.5 - 4.0), (seat - 10.0) * 0.5, sz * (l * 0.5 - 6.0))))
	if back_degrees <= 0.0:
		return
	# The raised back at the head end (toward -Z), tipped back.
	var hinge: Transform3D = at * Transform3D(Basis(), Vector3(0.0, seat - 3.0, -l * 0.5))
	var back: Transform3D = hinge * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-back_degrees)), Vector3.ZERO)
	_box(&"teak", Vector3(w, 5.0, 80.0), back * Transform3D(Basis(), Vector3(0.0, 0.0, -40.0)))
	_box(&"cushion", Vector3(w - 6.0, 6.0, 76.0), back * Transform3D(Basis(), Vector3(0.0, 4.0, -40.0)))

## The gold bathtub, its centre at `at`, long way along Z, rim at `rim`.
func _tub(at: Transform3D, rim: float) -> void:
	var body: Transform3D = at * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.9)), Vector3(0.0, rim * 0.5 + 8.0, 0.0))
	_cylinder_scaled(&"gold", 42.0, 36.0, rim - 16.0, body)
	_cylinder_scaled(&"gold", 45.0, 45.0, 6.0, at * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.85)), Vector3(0.0, rim - 2.0, 0.0)))
	_cylinder_scaled(&"foam", 40.0, 40.0, 3.0, at * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.85)), Vector3(0.0, rim - 1.0, 0.0)))
	# Bubbles on the foam, and four gold feet.
	for b: Vector3 in [Vector3(-20, 0, 40), Vector3(18, 0, 52), Vector3(-8, 0, -50), Vector3(24, 0, -30), Vector3(-26, 0, -10)]:
		_sphere(&"foam", 10.0, at * Transform3D(Basis(), b + Vector3(0.0, rim + 2.0, 0.0)))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_sphere(&"gold", 8.0, at * Transform3D(Basis(), Vector3(sx * 30.0, 6.0, sz * 60.0)))

## A pile of bundles: `base` x `base` on the bottom layer, `layers` high,
## each layer one smaller, its base centre at `at`.
func _pile(at: Transform3D, base: int, layers: int) -> void:
	var size: Vector3 = _bundle_size
	var count: int = base
	var y: float = 0.0
	var placed: Array[Transform3D] = []
	for layer: int in layers:
		if count <= 0:
			break
		for i: int in count:
			for j: int in count:
				var x: float = (i - (count - 1) * 0.5) * size.x * 1.02
				var z: float = (j - (count - 1) * 0.5) * size.z * 1.04
				var turn: float = 0.07 * sin(float(i * 7 + j * 3 + layer * 5))
				placed.append(at * Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z)))
		y += size.y
		count -= 1
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _bundle_mesh if _bundle_mesh != null else _plain_bundle()
	many.instance_count = placed.size()
	var lift: Vector3 = Vector3(0.0, -_bundle_aabb_bottom(), 0.0)
	for i: int in placed.size():
		many.set_instance_transform(i, placed[i] * Transform3D(Basis(), lift))
	var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
	drawn.multimesh = many
	if _bundle_material != null:
		drawn.material_override = _bundle_material
	add_child(drawn)

## A row of `count` bundles along X centred at `at` (a rim's top middle), its
## short side across, stacked `layers` high, each layer one shorter.
func _rim_row(at: Vector3, count: int, layers: int) -> void:
	var size: Vector3 = _bundle_size
	var turned: bool = size.x < size.z
	var long: float = maxf(size.x, size.z)
	var turn: Basis = Basis(Vector3.UP, PI * 0.5) if turned else Basis()
	var lift: Vector3 = Vector3(0.0, -_bundle_aabb_bottom(), 0.0)
	var placed: Array[Transform3D] = []
	var y: float = 0.0
	for layer: int in layers:
		var n: int = count - layer
		for i: int in n:
			var x: float = (i - (n - 1) * 0.5) * long * 1.03
			placed.append(Transform3D(turn, at + Vector3(x, y, 0.0) + lift))
		y += size.y
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _bundle_mesh if _bundle_mesh != null else _plain_bundle()
	many.instance_count = placed.size()
	for i: int in placed.size():
		many.set_instance_transform(i, placed[i])
	var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
	drawn.multimesh = many
	if _bundle_material != null:
		drawn.material_override = _bundle_material
	add_child(drawn)

func _bundle_aabb_bottom() -> float:
	return _bundle_mesh.get_aabb().position.y if _bundle_mesh != null else -_bundle_size.y * 0.5

func _plain_bundle() -> Mesh:
	var box: BoxMesh = BoxMesh.new()
	box.size = _bundle_size
	var green: StandardMaterial3D = StandardMaterial3D.new()
	green.albedo_color = Color(0.45, 0.6, 0.4)
	box.material = green
	return box

# ---- merging ----

func _material(key: StringName) -> StandardMaterial3D:
	if not _materials.has(key):
		var spec: Array = COLOURS[key]
		var made: StandardMaterial3D = StandardMaterial3D.new()
		made.albedo_color = spec[0]
		made.roughness = spec[1]
		made.metallic = spec[2]
		_materials[key] = made
	return _materials[key]

func _tool(key: StringName) -> SurfaceTool:
	if not _tools.has(key):
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = tool
	return _tools[key]

func _box(key: StringName, size: Vector3, at: Transform3D) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	_tool(key).append_from(box, 0, at)

func _cylinder(key: StringName, top: float, bottom: float, height: float, at: Transform3D) -> void:
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = top
	tube.bottom_radius = bottom
	tube.height = height
	tube.radial_segments = 16
	tube.rings = 1
	_tool(key).append_from(tube, 0, at)

## A cylinder squashed by a scale in `at` (the tub's oval): the scale goes into
## the mesh's radius per axis instead, so the normals stay unit length.
func _cylinder_scaled(key: StringName, top: float, bottom: float, height: float, at: Transform3D) -> void:
	var stretch: Vector3 = at.basis.get_scale()
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = top
	tube.bottom_radius = bottom
	tube.height = height
	tube.radial_segments = 20
	tube.rings = 1
	_append_stretched(key, tube.surface_get_arrays(0), stretch, Transform3D(at.basis.orthonormalized(), at.origin))

## One surface's `arrays` scaled per axis by `stretch` (normals kept unit length,
## which `append_from` with a scaled transform would not), then placed by `at`.
func _append_stretched(key: StringName, arrays: Array, stretch: Vector3, at: Transform3D) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in points.size():
		points[i] = points[i] * stretch
		if i < normals.size():
			normals[i] = (normals[i] / stretch).normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	if not normals.is_empty():
		arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var squashed: ArrayMesh = ArrayMesh.new()
	squashed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tool(key).append_from(squashed, 0, at)

func _sphere(key: StringName, radius: float, at: Transform3D) -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 10
	ball.rings = 5
	_tool(key).append_from(ball, 0, at)

## Commits every material's merged geometry as one mesh instance each.
func _finish() -> void:
	for key: StringName in _tools:
		var mesh: ArrayMesh = _tools[key].commit()
		if mesh.get_surface_count() == 0:
			continue
		var drawn: MeshInstance3D = MeshInstance3D.new()
		drawn.mesh = mesh
		drawn.material_override = _material(key)
		drawn.name = String(key)
		add_child(drawn)
	_tools.clear()
