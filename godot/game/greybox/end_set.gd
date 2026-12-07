class_name EndSet
extends Node3D
## The two sets of the match end sequence (PT6-11), built at the start of the
## sequence and freed when it ends. Never in LevelDef, collision or the sim;
## nothing here is read by a rule.
##
## SQUALOR (PT10-11, PT12-2), on the pavement in front of the losing family's own
## house, at the street kerb: they sit on their belongings (cardboard boxes, their
## old armchair), with their sofa (the teddy bear on it), the TV on a box, an open
## box, a metal bin with a small fire and instant-noodle cups about them, and a
## SOLD board on a tall post in their front lawn behind the railings. The street's
## own hydrant and mailbox (ExteriorBuilder) stand among them; the layout leaves
## their spots clear.
## LUXURY, on the winners' back lawn: a pool, two armchairs (a winner sits in
## one, cash on the other), a gold bathtub, two potted plants, two piles of cash
## bundles and a rain of bundles that lands on the lawn, never in the pool, and
## stays there.
##
## PT12-2: fewer, better props. Every piece of furniture, the boxes, the tub, the
## plants and the bin are Kenney Furniture Kit pieces (CC0, `res://art/props/kenney/`),
## placed from the tables SQUALOR_PROPS / LUXURY_PROPS (`props`, which the
## clipping test reads too), merged into this set's meshes in the colours below
## by their surface names (KENNEY_COLOURS, or a per-piece override). The pack has
## no pool, noodle cup or sign: the pool is one code-built mesh (chamfered coping,
## tiled inner wall, water under the coping), the cups and the sign stay small
## primitives.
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
## the others slump (a box, the old armchair) or stand over noodles. PT12-2:
## every winner plays its own library clip as authored (`clip_for`): the dance,
## a jog on the spot with cash overhead, chatting with a drink in the armchair,
## chatting in the tub.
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
	# PT12-2 redo: the coping read pure white and the water a flat glaring blue
	# slab in the sun; warmer grey stone, deeper rougher water.
	&"stone": [Color(0.72, 0.69, 0.63), 0.85, 0.0],
	&"water": [Color(0.1, 0.38, 0.5), 0.35, 0.0],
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
	# PT12-2: the pool's tiled inner wall, and the drink.
	&"tile": [Color(0.78, 0.88, 0.9), 0.35, 0.0],
	&"glass": [Color(0.85, 0.9, 0.88), 0.1, 0.0],
	&"drink": [Color(0.95, 0.62, 0.2), 0.3, 0.0],
}
## PT10-11: per-piece surface colours for the losers' furniture (over KENNEY_COLOURS).
const NO_COLOURS: Dictionary[String, StringName] = {}
const SHABBY_ARMCHAIR: Dictionary[String, StringName] = {"fabric": &"armchair", "wood": &"wood"}
const SHABBY_SOFA: Dictionary[String, StringName] = {"fabric": &"sofa", "wood": &"wood"}
const SHABBY_TV: Dictionary[String, StringName] = {"screen": &"screen", "wood": &"wood"}
const SHABBY_BEAR: Dictionary[String, StringName] = {"fabric": &"bear", "screen": &"dark"}
const SHABBY_BIN: Dictionary[String, StringName] = {"steel": &"bin", "painted": &"ash"}

## PT12-2: the props of each set, in the set's frame. Each row: the Kenney
## `file`; `at` (x, z) its base centre, `y` how high its base is, `turn`
## (degrees about UP); its size: `scale` (of the imported size), `width` (x, cm,
## kept in proportion), `size` (cm, stretched) or `seat` (the armchair's seat
## height, cm); `colours` per surface (else KENNEY_COLOURS); `on` names an earlier
## row it rests on (then `at` / `y` / `turn` are relative to it and `y` is a
## share of its height).
const SQUALOR_PROPS: Array[Dictionary] = [
	{"name": "sofa", "file": "sofa", "at": Vector2(-385, -80), "turn": 6.0, "width": 170.0, "colours": SHABBY_SOFA},
	{"name": "bear", "file": "bear", "on": "sofa", "at": Vector2(45, 4), "y": 0.42, "turn": -20.0, "scale": 1.0,
		"colours": SHABBY_BEAR},
	{"name": "tv_box", "file": "cardboard_box", "at": Vector2(-185, -88), "turn": -8.0, "size": Vector3(62, 48, 54)},
	{"name": "tv", "file": "tv_vintage", "on": "tv_box", "at": Vector2(0, 2), "y": 1.0, "turn": -6.0, "scale": 0.8,
		"colours": SHABBY_TV},
	{"name": "open_box", "file": "cardboard_box_open", "at": Vector2(410, -84), "turn": 12.0,
		"size": Vector3(52.0 * 37.2 / 21.3, 40, 46)},
	{"name": "bin", "file": "trashcan", "at": Vector2(168, 40), "turn": 10.0, "scale": 1.0, "colours": SHABBY_BIN},
]
const LUXURY_PROPS: Array[Dictionary] = [
	{"name": "spare_chair", "file": "lounge_chair", "at": Vector2(-470, -90), "turn": 18.0, "seat": 40.0},
	{"name": "plant_l", "file": "potted_plant", "at": Vector2(-250, -170), "scale": 1.3},
	{"name": "plant_r", "file": "potted_plant", "at": Vector2(250, -200), "scale": 1.3},
]
## The cash piles on the winners' lawn (x, z, turn degrees, bottom layer count,
## layers) and the one on the spare armchair's seat. PT12-2: two piles (the third
## and the two stacks on the pool's rim are gone).
const LUXURY_PILES: Array[Dictionary] = [
	{"at": Vector2(215, -95), "turn": 12.0, "base": 3, "layers": 3},
	{"at": Vector2(-200, 105), "turn": -20.0, "base": 3, "layers": 2},
	{"on": "spare_chair", "base": 2, "layers": 2},
]
## How near a figure's middle may come to a prop it does not use (its drawn
## body's half width, about), for the clipping test and the layout.
const FIGURE_RADIUS: float = 24.0
## The noodle cups on the pavement (x, z), and one tipped over in the gutter.
const CUPS: Array[Vector2] = [Vector2(-110, 42), Vector2(225, 55), Vector2(-215, 52)]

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
## never over the pool and its coping, a prop, a pile or a family spot (each
## grown by RAIN_CLEAR; `rain_lands_clear`).
const RAIN_COUNT: int = 54
const RAIN_HALF_X: float = 480.0
const RAIN_Z: Vector2 = Vector2(-160.0, 380.0)
const RAIN_LOW: float = 220.0
const RAIN_SPREAD: float = 950.0
const RAIN_SPEED: float = 170.0
const RAIN_SETTLE: float = 40.0
const RAIN_CLEAR: float = 45.0
## The roles' seats and tub kept clear of the rain are sized for this tall a body
## (the tallest: they are biggest for it).
const RAIN_ROLE_HEIGHT: float = 180.0
## The pool, in the LUXURY frame: its middle, the water's size, the coping's
## height over the lawn and width, the chamfer on its edges, and how far the
## water lies under the coping's top (PT12-2: one mesh, `_pool`).
const POOL_AT: Vector3 = Vector3(0.0, 0.0, 300.0)
const POOL_SIZE: Vector2 = Vector2(540.0, 210.0)
const POOL_RIM: float = 10.0
const POOL_EDGE: float = 32.0
const POOL_CHAMFER: float = 3.0
const POOL_WATER_DROP: float = 7.0

## The Kenney meshes read so far, by file (the props tables are resolved more
## than once per build).
static var _mesh_cache: Dictionary[String, Mesh] = {}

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

## The clip a role plays (PT11-4: every one loops and moves; PT12-2: each a
## library clip as authored, at most with one held arm pose, never cycled).
static func clip_for(role: StringName) -> StringName:
	match role:
		&"cry":
			return &"cry"
		&"box", &"armchair":
			return &"slump"
		&"noodles":
			return &"noodles"
		&"dance":
			return &"dance"
		&"cash_overhead":
			return &"carry_dance"
		&"lounge":
			return &"sit_talk"
		&"tub":
			return &"talk"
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
	var prop: Dictionary = role_prop(role, height, sit)
	if prop.is_empty():
		return placed
	var at: Transform3D = Transform3D(local.basis, local.origin + local.basis.z * float(prop["ahead"]))
	var size: Vector3 = prop["size"]
	match role:
		&"box", &"cry":
			_box_prop(at, size, 0.0)
		&"lounge", &"armchair":
			if not _kenney("lounge_chair", size, at, SHABBY_ARMCHAIR if role == &"armchair" else NO_COLOURS):
				_box(&"cushion", size, at * Transform3D(Basis(), Vector3.UP * size.y * 0.5))
		&"tub":
			if not _kenney("bathtub", size, at):
				_tub(at, LUXURY_TUB_RIM)
	placed = Transform3D(stand.basis, stand.origin + Vector3.UP * float(prop["lift"]))
	_finish()
	return placed

## PT12-2: the prop a role's figure uses (sits on, stands in), in its standing
## spot's space: {file, ahead (its base centre this far along the body's facing),
## size (cm), lift (how far the figure is raised onto it)}; empty for a role
## with none. `height` / `sit` as in `dress_role`. One rule for the builder and
## the clipping test.
static func role_prop(role: StringName, height: float, sit: Dictionary = {}) -> Dictionary:
	match role:
		&"box", &"cry", &"lounge", &"armchair":
			var seat: Vector3 = seat_for(sit, height)
			var lift: float = float(sit.get("lift", height * SIT_DEFAULT_LIFT))
			if role == &"box" or role == &"cry":
				var depth: float = seat.z - seat.y
				return {"file": "cardboard_box", "ahead": seat.y + depth * 0.5,
					"size": Vector3(SEAT_BOX_WIDTH, seat.x, depth), "lift": lift}
			var natural: Vector3 = kenney_size("lounge_chair")
			if natural.y <= 0.0:
				return {"file": "", "ahead": (seat.y + seat.z) * 0.5,
					"size": Vector3(SEAT_BOX_WIDTH, seat.x, seat.z - seat.y), "lift": lift}
			var grow: float = seat.x / (natural.y * CHAIR_SEAT_SHARE)
			var deep: float = (seat.z - seat.y) / CHAIR_CUSHION_SHARE
			return {"file": "lounge_chair", "ahead": seat.y + deep * CHAIR_BACK_SHARE,
				"size": Vector3(natural.x * grow, natural.y * grow, deep), "lift": lift}
		&"tub":
			var natural: Vector3 = kenney_size("bathtub")
			if natural.y <= 0.0:
				return {"file": "", "ahead": 6.0, "size": Vector3(90.0, LUXURY_TUB_RIM, 160.0), "lift": 0.0}
			var grow: float = LUXURY_TUB_RIM / (natural.y * TUB_RIM_SHARE)
			return {"file": "bathtub", "ahead": 6.0, "size": natural * grow,
				"lift": natural.y * grow * TUB_FLOOR_SHARE}
	return {}

## PT12-2: the set's props resolved from its table: per row {name, file, at
## (Transform3D, base centre, set frame), size (cm), colours}. Rows whose file
## is missing are left out (and so are rows resting on them).
static func props(set_kind: Kind) -> Array[Dictionary]:
	var rows: Array[Dictionary] = SQUALOR_PROPS if set_kind == Kind.SQUALOR else LUXURY_PROPS
	var placed: Dictionary[String, Dictionary] = {}
	var out: Array[Dictionary] = []
	for row: Dictionary in rows:
		var natural: Vector3 = kenney_size(row["file"])
		if natural.y <= 0.0:
			continue
		var size: Vector3 = natural * float(row.get("scale", 1.0))
		if row.has("width"):
			size = natural * (float(row["width"]) / natural.x)
		elif row.has("size"):
			size = row["size"]
		elif row.has("seat"):
			size = natural * (float(row["seat"]) / (natural.y * CHAIR_SEAT_SHARE))
		var flat: Vector2 = row.get("at", Vector2.ZERO)
		var turn: Basis = Basis(Vector3.UP, deg_to_rad(float(row.get("turn", 0.0))))
		var at: Transform3D = Transform3D(turn, Vector3(flat.x, float(row.get("y", 0.0)), flat.y))
		if row.has("on"):
			if not placed.has(row["on"]):
				continue
			var under: Dictionary = placed[row["on"]]
			var top: float = (under["size"] as Vector3).y * float(row.get("y", 0.0))
			at = (under["at"] as Transform3D) * Transform3D(turn, Vector3(flat.x, top, flat.y))
		var made: Dictionary = {"name": row["name"], "file": row["file"], "at": at, "size": size,
			"colours": row.get("colours", NO_COLOURS)}
		placed[row["name"]] = made
		out.append(made)
	return out

## PT12-2: where the cash piles go: per pile {at (Transform3D, its base centre,
## set frame: the lawn, or the top of the seat it rests on), base, layers}.
static func piles(set_kind: Kind) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if set_kind != Kind.LUXURY:
		return out
	var found: Dictionary[String, Dictionary] = {}
	for prop: Dictionary in props(set_kind):
		found[prop["name"]] = prop
	for row: Dictionary in LUXURY_PILES:
		var at: Transform3D
		if row.has("on"):
			if not found.has(row["on"]):
				continue
			var seat: Dictionary = found[row["on"]]
			var size: Vector3 = seat["size"]
			# On the seat cushion's middle (its front 0.8 from the back cushion).
			at = (seat["at"] as Transform3D) * Transform3D(Basis(),
				Vector3(0.0, size.y * CHAIR_SEAT_SHARE, size.z * 0.1))
		else:
			var flat: Vector2 = row["at"]
			at = Transform3D(Basis(Vector3.UP, deg_to_rad(float(row.get("turn", 0.0)))), Vector3(flat.x, 0.0, flat.y))
		out.append({"at": at, "base": int(row["base"]), "layers": int(row["layers"])})
	return out

## PT12-2: the ground footprints of everything standing in a set (set frame):
## per thing {name, centre (x, z), half (x, z, in its own turn), turn (radians
## about UP), bottom, top}. The props, the piles (`bundle` is one bundle's
## size), the pool with its coping (LUXURY) and the SOLD post (SQUALOR). The
## roles' own seats / tub are not in it (`role_prop`).
static func footprints(set_kind: Kind, bundle: Vector3 = Vector3(20.0, 8.0, 10.0)) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for prop: Dictionary in props(set_kind):
		var mesh: Mesh = _kenney_mesh(prop["file"])
		var box: AABB = mesh.get_aabb()
		var size: Vector3 = prop["size"]
		var stretch: Vector3 = size / box.size
		var at: Transform3D = prop["at"]
		var middle: Vector3 = at * (box.get_center() * stretch)
		out.append(_footprint(prop["name"], at.basis, middle, size, at.origin.y + box.position.y * stretch.y))
	for pile: Dictionary in piles(set_kind):
		var at: Transform3D = pile["at"]
		var across: Vector3 = Vector3(bundle.x * 1.02 * int(pile["base"]), bundle.y * int(pile["layers"]),
			bundle.z * 1.04 * int(pile["base"]))
		out.append(_footprint("pile", at.basis, at.origin + Vector3.UP * across.y * 0.5, across, at.origin.y))
	if set_kind == Kind.LUXURY:
		var outer: Vector2 = POOL_SIZE + Vector2(POOL_EDGE, POOL_EDGE) * 2.0
		out.append(_footprint("pool", Basis(), POOL_AT + Vector3.UP * POOL_RIM * 0.5,
			Vector3(outer.x, POOL_RIM, outer.y), 0.0))
	else:
		out.append(_footprint("sold_post", Basis(), Vector3(SOLD_FOOT.x, SOLD_POST * 0.5 - SOLD_LAWN_DROP, SOLD_FOOT.y),
			Vector3(9.0, SOLD_POST, 9.0), -SOLD_LAWN_DROP))
	return out

static func _footprint(what: String, basis: Basis, middle: Vector3, size: Vector3, bottom: float) -> Dictionary:
	var ahead: Vector3 = basis * Vector3.BACK
	return {"name": what, "centre": Vector2(middle.x, middle.z), "half": Vector2(size.x, size.z) * 0.5,
		"turn": atan2(ahead.x, ahead.z), "bottom": bottom, "top": bottom + size.y}

## How far `point` (x, z) is outside footprint `box` (negative: inside).
static func outside_by(box: Dictionary, point: Vector2) -> float:
	var rel: Vector2 = (point - (box["centre"] as Vector2)).rotated(float(box["turn"]))
	var half: Vector2 = box["half"]
	var over: Vector2 = Vector2(absf(rel.x) - half.x, absf(rel.y) - half.y)
	if over.x <= 0.0 and over.y <= 0.0:
		return maxf(over.x, over.y)
	return Vector2(maxf(over.x, 0.0), maxf(over.y, 0.0)).length()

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
	_place_props()
	# The fire in the bin (the Kenney trash can, from the table), at the kerb
	# between the dad's box and the armchair: small cones out of its top.
	var bin_at: Vector3 = Vector3(168.0, 0.0, 40.0)
	var bin_top: float = 72.0
	for prop: Dictionary in props(kind):
		if prop["name"] == "bin":
			bin_at = (prop["at"] as Transform3D).origin
			bin_top = bin_at.y + (prop["size"] as Vector3).y
	var heights: Array[float] = [44.0, 34.0, 28.0, 38.0]
	var offsets: Array[Vector2] = [Vector2(0, 0), Vector2(7, 5), Vector2(-6, 6), Vector2(-3, -7)]
	for i: int in 4:
		var flame: MeshInstance3D = MeshInstance3D.new()
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 9.0 - i * 1.0
		cone.height = heights[i]
		cone.radial_segments = 7
		cone.rings = 1
		flame.mesh = cone
		var fire: StandardMaterial3D = StandardMaterial3D.new()
		fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fire.albedo_color = FLAME_COLOURS[i % FLAME_COLOURS.size()]
		flame.material_override = fire
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var base: Vector3 = Vector3(bin_at.x + offsets[i].x, bin_top - 3.0 + heights[i] * 0.5, bin_at.z + offsets[i].y)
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
		cloud.set_meta(&"base", bin_at + Vector3(0.0, bin_top + 43.0, 0.0))
		cloud.set_meta(&"phase", i * 0.5)
		cloud.position = cloud.get_meta(&"base")
		add_child(cloud)
		_smoke.append(cloud)

	# Noodle cups on the pavement, one tipped over in the gutter.
	for at: Vector2 in CUPS:
		_cup(Transform3D(Basis(), Vector3(at.x, 0.0, at.y)))
	_cup(Transform3D(Basis(Vector3.FORWARD, deg_to_rad(90.0)), Vector3(95.0, -5.0, SQUALOR_KERB + 30.0)))
	# SOLD on a tall post in their front lawn, behind the railings, its board
	# above the railings and the family's heads, facing the street.
	_sign(Vector3(SOLD_FOOT.x, -SOLD_LAWN_DROP, SOLD_FOOT.y))

func _luxury() -> void:
	_pool()
	_place_props()
	for pile: Dictionary in piles(kind):
		_pile(pile["at"], int(pile["base"]), int(pile["layers"]))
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
	var keep_clear: Array[Dictionary] = footprints(kind, _bundle_size)
	keep_clear.append_array(role_footprints(kind, RAIN_ROLE_HEIGHT))
	var tries: int = 0
	while _rain_seeds.size() < RAIN_COUNT and tries < RAIN_COUNT * 50:
		tries += 1
		var x: float = rng.randf_range(-RAIN_HALF_X, RAIN_HALF_X)
		var z: float = rng.randf_range(RAIN_Z.x, RAIN_Z.y)
		var speed: float = rng.randf()
		var start: float = rng.randf()
		var axis: Vector3 = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if not rain_lands_clear(Vector2(x, z), keep_clear):
			continue
		_rain_seeds.append(Vector4(x, z, speed, start))
		_rain_axes.append(axis.normalized() if axis.length() > 0.01 else Vector3.UP)
	_rain.multimesh.instance_count = _rain_seeds.size()
	advance(0.0)

## Every prop of this set's table (`props`), merged into its meshes.
func _place_props() -> void:
	for prop: Dictionary in props(kind):
		_kenney(prop["file"], prop["size"], prop["at"], prop["colours"])

## PT12-2: the role props (`role_prop`) of every slot of a set, as footprints in
## the set's frame (`footprints`), for a figure `height` tall in the defaults'
## sitting pose; each also names its `slot`.
static func role_footprints(set_kind: Kind, height: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var roles: Array[StringName] = SQUALOR_ROLES if set_kind == Kind.SQUALOR else LUXURY_ROLES
	var places: Array[Vector2] = SQUALOR_SPOTS if set_kind == Kind.SQUALOR else LUXURY_SPOTS
	var faces: Array[Vector2] = SQUALOR_FACES if set_kind == Kind.SQUALOR else LUXURY_FACES
	for slot: int in roles.size():
		var prop: Dictionary = role_prop(roles[slot], height)
		if prop.is_empty():
			continue
		var face: Vector2 = faces[slot].normalized()
		var basis: Basis = Basis(Vector3.UP, atan2(face.x, face.y))
		var size: Vector3 = prop["size"]
		var foot: Vector3 = Vector3(places[slot].x, 0.0, places[slot].y) + basis.z * float(prop["ahead"])
		var made: Dictionary = _footprint(String(roles[slot]), basis, foot + Vector3.UP * size.y * 0.5, size, 0.0)
		made["slot"] = slot
		out.append(made)
	return out

## True when a rain bundle dropped at `at` (LUXURY frame, x/z) lands on open
## lawn: RAIN_CLEAR outside every footprint in `keep_clear` (`footprints`: the
## pool and its coping, the props, the piles, the roles' seats and tub) and
## RAIN_CLEAR + FIGURE_RADIUS from every family spot.
static func rain_lands_clear(at: Vector2, keep_clear: Array[Dictionary]) -> bool:
	for box: Dictionary in keep_clear:
		if outside_by(box, at) < RAIN_CLEAR:
			return false
	for spot: Vector2 in LUXURY_SPOTS:
		if at.distance_to(spot) < RAIN_CLEAR + FIGURE_RADIUS:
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
	if _mesh_cache.has(file):
		return _mesh_cache[file]
	var path: String = KENNEY_DIR + file + ".glb"
	if file == "" or not ResourceLoader.exists(path):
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
	_mesh_cache[file] = mesh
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

## PT12-2: the pool as one clean piece (no boxes): a stone coping around the
## water, POOL_EDGE wide and POOL_RIM over the lawn, its outer and inner top
## edges chamfered, mitred at the corners; under its inner edge a light tiled
## wall going down past the water, which lies POOL_WATER_DROP under the coping.
func _pool() -> void:
	var water: float = POOL_RIM - POOL_WATER_DROP
	var c: float = POOL_CHAMFER
	var e: float = POOL_EDGE
	# The cross-section from the lawn outside, over the top, down to the water:
	# (how far out from the water's edge, height).
	var stone: Array[Vector2] = [Vector2(e, 0.0), Vector2(e, POOL_RIM - c), Vector2(e - c, POOL_RIM),
		Vector2(c, POOL_RIM), Vector2(0.0, POOL_RIM - c)]
	var tile: Array[Vector2] = [Vector2(0.0, POOL_RIM - c), Vector2(0.0, water - 2.0)]
	for part: Array in [[&"stone", stone], [&"tile", tile]]:
		var profile: Array[Vector2] = []
		profile.assign(part[1])
		for i: int in profile.size() - 1:
			_pool_band(part[0], profile[i], profile[i + 1])
	var half: Vector2 = POOL_SIZE * 0.5
	var corners: Array[Vector3] = [Vector3(-half.x, water, -half.y), Vector3(half.x, water, -half.y),
		Vector3(half.x, water, half.y), Vector3(-half.x, water, half.y)]
	for i: int in corners.size():
		corners[i] += POOL_AT
	_quad(&"water", corners[0], corners[1], corners[2], corners[3], Vector3.UP)

## One band of the pool's cross-section, from profile point `p` to `q` (out from
## the water's edge, height), all the way round, mitred at the corners.
func _pool_band(key: StringName, p: Vector2, q: Vector2) -> void:
	var outwards: Array[Vector3] = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
	var signs: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var along: Vector2 = q - p
	var flat_normal: Vector2 = Vector2(along.y, -along.x).normalized()
	for side: int in 4:
		var a: Vector2 = signs[side]
		var b: Vector2 = signs[(side + 1) % 4]
		var corner: Callable = func(s: Vector2, at: Vector2) -> Vector3:
			var half: Vector2 = POOL_SIZE * 0.5 + Vector2(at.x, at.x)
			return POOL_AT + Vector3(s.x * half.x, at.y, s.y * half.y)
		var normal: Vector3 = (outwards[side] * flat_normal.x + Vector3.UP * flat_normal.y).normalized()
		_quad(key, corner.call(a, p), corner.call(b, p), corner.call(b, q), corner.call(a, q), normal)

## A flat quad (two triangles) facing `normal`, wound for Godot's front faces.
func _quad(key: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	var tool: SurfaceTool = _tool(key)
	for tri: Array in [[a, b, c], [a, c, d]]:
		var p0: Vector3 = tri[0]
		var p1: Vector3 = tri[1]
		var p2: Vector3 = tri[2]
		if (p1 - p0).cross(p2 - p0).dot(normal) > 0.0:
			var swap: Vector3 = p1
			p1 = p2
			p2 = swap
		for point: Vector3 in [p0, p1, p2]:
			tool.set_normal(normal)
			tool.add_vertex(point)

## PT12-2: a tumbler with an orange drink in it (for the armchair winner's
## hand), base at the origin.
static func drink() -> Node3D:
	var made: EndSet = EndSet.new()
	made.name = "Drink"
	# Opaque: the juice is the body, a pale glass rim above it and a thick base.
	made._cylinder(&"glass", 3.1, 3.1, 1.2, Transform3D(Basis(), Vector3(0.0, 0.6, 0.0)))
	made._cylinder(&"drink", 3.45, 3.1, 7.6, Transform3D(Basis(), Vector3(0.0, 5.0, 0.0)))
	made._cylinder(&"glass", 3.6, 3.45, 2.2, Transform3D(Basis(), Vector3(0.0, 9.9, 0.0)))
	made._finish()
	return made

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
