class_name FurnitureDresser
extends RefCounted
## Draws the level's furniture (LevelDef.props, P3-3). Presentation only: the
## pieces that block are blockers in the level already (tools/build_house.gd
## writes both from one table), and nothing here feeds collision or the sim.
##
## A fitted piece is scaled per axis to fill its box EXACTLY, so what a player
## sees is what they hit: a counter's top is at 120 because its collision is.
## Imported models come from the theme (`furniture_models`); the two silhouettes
## nothing else in the house may share are built here: the SAFE (squat, dark
## steel, a dial and a wheel) and the jail PEN (a cage of round bars with its
## gate open). A model that is missing is drawn as a plain box of the theme's
## `prop` material, so the house never has invisible furniture.

const BAR_RADIUS: float = 2.2
const BAR_SPACING: float = 14.0
const POST: float = 8.0
const RAIL: float = 6.0

## Furniture is merged per square of this many units (P3-6): one mesh per
## square, a surface per material. A square is about a room pair, so a view
## still culls the far side of a house and the other house.
const MERGE_CELL: float = 1200.0

## One node holding every piece, merged (MeshMerge) into a mesh per MERGE_CELL
## square by the centre of each piece's box. `merge = false` keeps one node per
## piece (named by model), for looking at a single piece.
## `ground_y` is the lot ground's top (PT10-6: rugs and mats on it clear the
## ground floor's drawn finish); INF when not known.
## `small_props` false (the Low preset, PT18-9) leaves out the SMALL_DECOR pieces;
## `lod_bias` is the realistic pieces' (OWN_LOD_BIAS, lower on Low).
static func build(props: Array[PropPlacement], theme: ArtTheme, merge: bool = true,
		ground_y: float = INF, small_props: bool = true, lod_bias: float = OWN_LOD_BIAS) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Furniture"
	var cells: Dictionary[Vector2i, Array] = {}
	var order: Array[Vector2i] = []
	var dressing: Array[PropPlacement] = []
	# PT21-2: between the two houses (a safe's plaque takes its house's family).
	var lo: float = INF
	var hi: float = -INF
	for placement: PropPlacement in props:
		lo = minf(lo, placement.box.get_center().x)
		hi = maxf(hi, placement.box.get_center().x)
	var middle: float = (lo + hi) * 0.5
	for placement: PropPlacement in props:
		var piece: Node3D = null
		if not small_props and is_small_decor(placement):
			continue
		if EXTERIOR_DRAWN.has(placement.model):
			continue # PT20-4 / PT21-4: ExteriorBuilder draws these (`_patios`, `_balconies`)
		if is_dressing(placement.model):
			dressing.append(placement)
			continue
		if placement.model == &"bed_double" and placement.fit:
			dressing.append(bed_plinth(placement))
		if placement.model == &"screen" and not placement.fit:
			dressing.append(tv_foot(placement))
		if placement.family != &"":
			piece = _yard(theme.yard_kind(placement.family, placement.model), placement, theme)
		else:
			match placement.model:
				&"safe":
					piece = _safe(placement, theme, &"team_a" if house_of(placement, middle) == 0 else &"team_b")
				&"jail_pen":
					piece = _pen(placement, theme)
				_:
					if KITCHEN_UNITS.has(placement.model):
						piece = _kitchen_unit(placement, theme)
					else:
						piece = _model(placement, theme, ground_y)
		if piece == null:
			continue
		if not merge or _keeps_own_lods(placement, theme) or placement.model == &"safe":
			if merge:
				_no_shadow(piece)
				_lod_bias(piece, lod_bias)
				_range(piece, SHOE_RANGE if SHOES.has(placement.model) else OWN_RANGE)
			root.add_child(piece)
			continue
		var centre: Vector3 = placement.box.get_center() if placement.box.size.x > 0.0 else placement.box.position
		var cell: Vector2i = Vector2i(floori(centre.x / MERGE_CELL), floori(centre.z / MERGE_CELL))
		if not cells.has(cell):
			cells[cell] = []
			order.append(cell)
		cells[cell].append(piece)
	for cell: Vector2i in order:
		var pieces: Array[Node3D] = []
		pieces.assign(cells[cell])
		var mesh: ArrayMesh = MeshMerge.of_trees(pieces)
		for piece: Node3D in pieces:
			piece.free()
		if mesh == null:
			continue
		var view: MeshInstance3D = MeshInstance3D.new()
		view.name = "furniture_%d_%d" % [cell.x, cell.y]
		view.mesh = mesh
		root.add_child(view)
	_add_dressing(root, dressing, theme, merge, ground_y)
	return root

## PT20-4: the back patio's floor, a flat marker the furniture never draws.
const PATIO: StringName = &"patio"
## PT21-4: the study's balcony (its box: the footprint, from the lawn up to its
## floor) and each run of its railing (its box: the run, its drawn height).
const BALCONY: StringName = &"balcony"
const RAILING: StringName = &"railing"
const EXTERIOR_DRAWN: Array[StringName] = [PATIO, BALCONY, RAILING]

## PT18-9: the small decor the Low preset leaves out: pieces that block nothing
## (placed unfitted by build_house.gd's `_decor`) and that no room needs to be
## read: plants, lamps, the kitchen's small appliances and the study's office
## chair. Doormats, the coat rack and the study's screen stay.
## PT19-2: plus the new decor: the mirrors, the floor lamp, the garden's shrubs
## and pots (the nightstands stay).
## PT21-2: plus the new plants, the arm desk lamp and the dining chairs.
const SMALL_DECOR: Array[StringName] = [&"plant_pot", &"sorrel", &"plant_clay_pot", &"potted_plant",
	&"table_lamp", &"desk_lamp", &"toaster", &"microwave", &"office_chair", &"dining_chair",
	&"wall_mirror", &"floor_lamp", &"shrub", &"shrub_potted", &"planter_pot", &"laundry_basket",
	&"bed_sorrel", &"balcony_plant", &"bed_shrub", &"boot_left", &"boot_right", &"slipper_left", &"slipper_right"]

## PT19-4: the base drawn under a fitted platform bed (`_plinth`), as a dressing
## piece in the bed's box, so it merges with the house's dressing.
static func bed_plinth(bed: PropPlacement) -> PropPlacement:
	var plinth: PropPlacement = PropPlacement.new()
	plinth.model = &"plinth"
	plinth.box = AABB(bed.box.position, Vector3(bed.box.size.x, BED_UNDERSIDE, bed.box.size.z))
	plinth.yaw_deg = bed.yaw_deg
	return plinth

## PT19-4: the study TV's foot (`_tv_foot`), a dressing piece centred on the
## TV's base. The TV model is a bare panel: only a 1 cm lip at its front touched
## the top, its middle 1.2 cm behind it (it would topple; the clip audit's
## resting-contact check).
const TV_FOOT: Vector3 = Vector3(40.0, 22.0, 16.0)
static func tv_foot(tv: PropPlacement) -> PropPlacement:
	var foot: PropPlacement = PropPlacement.new()
	foot.model = &"tv_foot"
	foot.yaw_deg = tv.yaw_deg
	foot.fit = false
	var quarter: bool = absf(sin(deg_to_rad(tv.yaw_deg))) > 0.5
	var size: Vector3 = Vector3(TV_FOOT.z if quarter else TV_FOOT.x, TV_FOOT.y, TV_FOOT.x if quarter else TV_FOOT.z)
	foot.box = AABB(tv.box.position - Vector3(size.x * 0.5, 0.0, size.z * 0.5), size)
	return foot

static func is_small_decor(placement: PropPlacement) -> bool:
	return not placement.fit and placement.family == &"" and SMALL_DECOR.has(placement.model)

## PT15-12: the realistic pieces (`res://art/props/polyhaven/`, 0.9-1.6k
## triangles each, their own textures) are NOT merged: a merged square's LOD is
## chosen by the distance to the nearest point of the whole square, so seen from
## the street it drew every piece at full detail. Alone, each piece drops to its
## imported LODs with distance. A draw each, no shadow (indoors, like the dressing).
## PT18-8: the Sketchfab pieces likewise.
const OWN_LOD_DIRS: Array[String] = ["res://art/props/polyhaven/", "res://art/props/sketchfab/"]

## PT19-2: realistic pieces that come in rows (the garden's shrubs and pots) ARE
## merged: one draw per material for a whole row instead of one per piece.
const MERGED_ANYWAY: Array[StringName] = [&"shrub", &"shrub_potted", &"planter_pot"]
## PT19-2 (REVIEW): the new decor models cut to at most this many triangles
## (ModelLod, the coarsest of their own LODs under it) before they are drawn:
## frustum culling has no walls, so every house's plants, lamps and mirrors were
## drawn from the street (the approach view 293k -> 406k triangles at full size).
const DECOR_TRIS: Dictionary[StringName, int] = {&"shrub": 150, &"shrub_potted": 150,
	&"planter_pot": 80, &"plant_pot": 1200, &"sorrel": 700, &"plant_clay_pot": 300, &"potted_plant": 1000,
	&"table_lamp": 350, &"microwave": 500, &"toaster": 500, &"nightstand": 400,
	&"wall_mirror": 250, &"floor_lamp": 400, &"slipper_left": 1000, &"slipper_right": 1000}
## PT22-1 (REVIEW): the real shoes by the doors (build_house.gd `_shoe_pair`):
## a left and a right ankle boot by the front door, a left and a right slipper by
## the back door, each its own model at real size. Drawn only within SHOE_RANGE
## (a shoe is a few pixels past it, and the street views have no triangles to
## spare), left out on Low like the other small decor, and stood on the floor
## drawn over the lot ground (`floor_lift`).
const SHOES: Array[StringName] = [&"boot_left", &"boot_right", &"slipper_left", &"slipper_right"]
const SHOE_RANGE: float = 1500.0

static func _keeps_own_lods(placement: PropPlacement, theme: ArtTheme) -> bool:
	if MERGED_ANYWAY.has(placement.model):
		return false
	var path: String = theme.furniture_models.get(placement.model, "")
	if placement.family != &"":
		path = String(theme.yard_kind(placement.family, placement.model))
	for dir: String in OWN_LOD_DIRS:
		if path.begins_with(dir):
			return true
	return false

## PT18-8: the realistic pieces drop to their coarser LODs sooner (Godot's
## default keeps a 1-pixel error, so a room's worth of them drew at full detail
## from the street and over the render budget). Indoors, behind walls.
const OWN_LOD_BIAS: float = 0.35

static func _lod_bias(node: Node, bias: float) -> void:
	var shown: GeometryInstance3D = node as GeometryInstance3D
	if shown != null:
		shown.lod_bias = bias
	for child: Node in node.get_children():
		_lod_bias(child, bias)

## PT21-2: the realistic pieces are not drawn past this distance (cm), as the
## inside doors (DoorSwinger.INSIDE_RANGE) and the street's cars
## (ExteriorBuilder.SINGLE_RANGE): a house is 21 m across, so every view from
## inside one keeps them; from the street (25 m and more off the front wall) they
## were a few pixels through a window, and with PT21-2's new pieces the approach
## view went over its render budget (466 draws, 332,710 triangles).
const OWN_RANGE: float = 3000.0

static func _range(node: Node, range_end: float) -> void:
	var shown: GeometryInstance3D = node as GeometryInstance3D
	if shown != null:
		shown.visibility_range_end = range_end
	for child: Node in node.get_children():
		_range(child, range_end)

static func _no_shadow(node: Node) -> void:
	var shown: GeometryInstance3D = node as GeometryInstance3D
	if shown != null:
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_no_shadow(child)

# ---- PT6-13 dressing built in code ----
#
# Wall art, curtains, wall shelves, rugs and mats, small clutter, and the cash
# rooms' family band and banner. Every piece is boxes and prisms painted by
# VERTEX COLOUR into one of two theme materials (`dressing_paint`,
# `dressing_cloth`), so a whole house's dressing is one mesh of two surfaces:
# two draws, where a material per colour per merge cell would have cost the
# approach view more draws than its budget has left. No shadow casting (it is
# indoors, under the house's own shadow). A model id is "<kind>" or
# "<kind>/<variant>"; a placement with a `family` takes that family's palette.

const DRESSING_KINDS: Array[String] = ["art", "clock", "curtains", "portrait", "certificate",
	"shelf", "rug", "boxes", "basket", "shoes", "fruit", "books", "worktop", "plinth", "tv_foot", "papers"]

## PT17-3: every picture on the walls is one region of ONE texture, the paint
## material's (`ArtTheme.dressing_paint`), drawn by tools/make_portraits.gd; a
## plain-coloured face samples the white block, so the dressing stays two draws
## a house. Index 0 of each pair is House A (team_a, classic), 1 House B
## (team_b, modern). Pictures 0-2 are A's paintings, 3-5 B's photos.
const ATLAS_PATH: String = "res://art/props/dressing/dressing_atlas.png"
## PT21-2: 1536 -> 2048 tall, for six more pictures and the rug fabrics.
const ATLAS_SIZE: Vector2i = Vector2i(2048, 2048)
const ATLAS_WHITE: Rect2i = Rect2i(1536, 384, 64, 64)
const ATLAS_PORTRAITS: Array[Rect2i] = [Rect2i(0, 0, 512, 640), Rect2i(512, 0, 512, 640)]
const ATLAS_CERTIFICATES: Array[Rect2i] = [Rect2i(1024, 0, 512, 384), Rect2i(1536, 0, 512, 384)]
const ATLAS_CLOCKS: Array[Rect2i] = [Rect2i(1024, 384, 256, 256), Rect2i(1280, 384, 256, 256)]
const ATLAS_PICTURES: Array[Rect2i] = [Rect2i(0, 640, 512, 384), Rect2i(512, 640, 512, 384),
	Rect2i(1024, 640, 512, 384), Rect2i(1536, 640, 512, 384), Rect2i(0, 1024, 512, 384),
	Rect2i(512, 1024, 512, 384), Rect2i(1024, 1024, 512, 384), Rect2i(1536, 1024, 512, 384),
	Rect2i(0, 1408, 512, 384), Rect2i(512, 1408, 512, 384), Rect2i(1024, 1408, 512, 384),
	Rect2i(1536, 1408, 512, 384)]
## PT21-2: each house's six pictures, by atlas index (A's painted, B's photos),
## so no floor shows one twice (build_house hangs at most six on a floor).
const HOUSE_PICTURES: Array[Array] = [[0, 1, 2, 6, 7, 8], [3, 4, 5, 9, 10, 11]]
## PT21-2 (REVIEW): the rugs' fields are CC0 Poly Haven fabrics
## (tools/make_portraits.gd), each region RUG_FABRIC_CM of cloth, so every rug
## shows its weave at the same scale; RUG_FABRIC picks one per rug variant.
const ATLAS_RUGS: Array[Rect2i] = [Rect2i(0, 1792, 512, 256), Rect2i(512, 1792, 512, 256),
	Rect2i(1024, 1792, 512, 256), Rect2i(1536, 1792, 512, 256)]
const RUG_FABRIC_CM: Vector2 = Vector2(300.0, 150.0)
## Each fabric's slug (autobuild/Incoming/polyhaven_tex/<slug>/, fetched with
## autobuild/fetch_texture.mjs), and how many times its real size it is drawn
## (the jacquards' motifs drawn larger, as a rug's are).
const RUG_FABRICS: Array[Array] = [["quatrefoil_jacquard_fabric", 2.0], ["wool_boucle", 1.0],
	["hessian_230", 1.0], ["floral_jacquard", 2.0]]
const RUG_FABRIC: Array[int] = [0, 1, 2, 3, 2, 0, 2]
## Rug variants: [field, border] colour names. `family` = the family's main / dark.
## PT22-8: variant 6 is the kitchen's neutral one, plain hessian in oatmeal.
## PT24-4: LOOK L4's palette accents (dusty rose, dusty blue, sage, ochre) on
## walnut or warm-white borders; the field's fabric (the graded atlas, its rug
## regions grey) is tinted by the field colour.
const RUGS: Array[Array] = [[&"rose", &"walnut"], [&"dusty_blue", &"warm_white"], [&"sage", &"warm_white"],
	[&"ochre", &"walnut"], [&"dusty_blue", &"walnut"], [&"rose", &"warm_white"], [&"oatmeal", &"linen"]]
const BOOK_COLOURS: Array[StringName] = [&"navy", &"rust", &"sage", &"ochre", &"plum",
	&"slate", &"cream", &"teal", &"charcoal"]

static func is_dressing(model: StringName) -> bool:
	return DRESSING_KINDS.has(String(model).get_slice("/", 0))

## One mesh per half of the lot (each house), or one per piece without merging.
static func _add_dressing(root: Node3D, pieces: Array[PropPlacement], theme: ArtTheme,
		merge: bool, ground_y: float) -> void:
	if pieces.is_empty():
		return
	var lo: float = INF
	var hi: float = -INF
	for placement: PropPlacement in pieces:
		lo = minf(lo, placement.box.get_center().x)
		hi = maxf(hi, placement.box.get_center().x)
	var middle: float = (lo + hi) * 0.5
	var houses: Dictionary[PropPlacement, int] = {}
	for placement: PropPlacement in pieces:
		houses[placement] = house_of(placement, middle)
	var groups: Array[Array] = [[], []]
	if merge:
		for placement: PropPlacement in pieces:
			groups[0 if placement.box.get_center().x < middle else 1].append(placement)
	else:
		groups.clear()
		for placement: PropPlacement in pieces:
			groups.append([placement])
	for i: int in groups.size():
		if groups[i].is_empty():
			continue
		var into: DressingMesh = DressingMesh.new(theme)
		for placement: PropPlacement in groups[i]:
			into.house = houses[placement]
			_dress(into, placement, theme, ground_y)
		var view: MeshInstance3D = MeshInstance3D.new()
		view.name = "dressing_%d" % i if merge else String(groups[i][0].model)
		view.mesh = into.commit(theme)
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(view)

## PT17-3: which house's style a piece takes, 0 (A, classic) or 1 (B, modern):
## a cash-room piece by its family (team_a lives in House A), any other by the
## side of the lot it is on (`middle` = between the two houses).
static func house_of(placement: PropPlacement, middle: float) -> int:
	if placement.family != &"":
		return 0 if placement.family == &"team_a" else 1
	return 0 if placement.box.get_center().x < middle else 1

## The part of atlas region `rect` a face of `aspect` (width / height) shows,
## in UV: the middle of the region, cropped to the face's shape (no stretching),
## one texel in from its edges.
static func atlas_uv(rect: Rect2i, aspect: float) -> Rect2:
	var size: Vector2 = Vector2(rect.size) - Vector2(2.0, 2.0)
	var shown: Vector2 = size
	if aspect > size.x / size.y:
		shown.y = size.x / aspect
	else:
		shown.x = size.y * aspect
	var at: Vector2 = Vector2(rect.position) + Vector2.ONE + (size - shown) * 0.5
	var whole: Vector2 = Vector2(ATLAS_SIZE)
	return Rect2(at / whole, shown / whole)

## Builds one piece in model space (front +z, width along x, floor at y 0,
## centred on x / z, its back on the wall) and places it like `_placed`.
static func _dress(into: DressingMesh, placement: PropPlacement, theme: ArtTheme,
		ground_y: float) -> void:
	var box: AABB = placement.box
	var quarter: bool = absf(sin(deg_to_rad(placement.yaw_deg))) > 0.5
	var w: float = box.size.z if quarter else box.size.x
	var d: float = box.size.x if quarter else box.size.z
	var h: float = box.size.y
	into.at = Transform3D(Basis(Vector3.UP, deg_to_rad(placement.yaw_deg)),
		Vector3(box.get_center().x, box.position.y, box.get_center().z))
	into.family = placement.family
	var kind: String = String(placement.model).get_slice("/", 0)
	var variant: String = String(placement.model).get_slice("/", 1) if String(placement.model).contains("/") else ""
	match kind:
		"art": _art(into, w, h, d, int(variant))
		"clock": _clock(into, w, d)
		"curtains": _curtains(into, w, h, d, StringName(variant) if variant != "" else &"linen")
		"portrait": _portrait(into, w, h, d)
		"certificate": _certificate(into, w, h, d)
		"shelf": _shelf(into, w, h, d, variant)
		"rug": _rug(into, w, d, variant, floor_lift(box.position.y, ground_y))
		"boxes": _boxes(into, w, h, d)
		"basket": _basket(into, w, h, d)
		"worktop": _worktop(into, w, h, d)
		"plinth": _plinth(into, w, d)
		"tv_foot": _tv_foot(into, w, h, d)
		"shoes": _shoes(into, w, d)
		"fruit": _fruit(into, w, h)
		"books": _book_stack(into, w, h, d)
		"papers": _papers(into, w, d)

## A framed picture (PT17-3: a landscape from the atlas, no abstract art).
## House A: a classic moulded frame (gilt or dark wood) round a painting.
## House B: a thin black frame, a white mat, a photo.
static func _art(into: DressingMesh, w: float, h: float, d: float, variant: int) -> void:
	var own: Array = HOUSE_PICTURES[into.house]
	var picture: int = own[variant % own.size()]
	if into.house == 0:
		var f: float = clampf(minf(w, h) * 0.09, 4.0, 9.0)
		var frame: StringName = [&"frame_gold", &"frame_wood", &"frame_gold"][variant % 3]
		_frame_bars(into, w, h, d, f, frame, &"brass" if frame == &"frame_gold" else &"frame_black")
		into.picture(Vector3(0.0, h * 0.5, d * 0.2), w - f * 2.0, h - f * 2.0,
			atlas_uv(ATLAS_PICTURES[picture], (w - f * 2.0) / (h - f * 2.0)))
	else:
		var f: float = 2.2
		_frame_bars(into, w, h, d, f, &"frame_black", &"frame_black")
		var mat: float = minf(w, h) * 0.12
		into.box(false, Vector3(0.0, h * 0.5, -d * 0.1), Vector3(w - f * 2.0, h - f * 2.0, d * 0.6), &"white")
		var pw: float = w - f * 2.0 - mat * 2.0
		var ph: float = h - f * 2.0 - mat * 2.0
		into.picture(Vector3(0.0, h * 0.5, d * 0.2 + 0.1), pw, ph, atlas_uv(ATLAS_PICTURES[picture], pw / ph))

## Four frame bars (`f` wide, `d` deep, the box's full size), a raised outer lip
## on a classic frame, and a thin inner bead in `bead`.
static func _frame_bars(into: DressingMesh, w: float, h: float, d: float, f: float, colour: StringName,
		bead: StringName) -> void:
	into.box(false, Vector3(0.0, h - f * 0.5, 0.0), Vector3(w, f, d), colour)
	into.box(false, Vector3(0.0, f * 0.5, 0.0), Vector3(w, f, d), colour)
	for side: float in [-1.0, 1.0]:
		into.box(false, Vector3(side * (w - f) * 0.5, h * 0.5, 0.0), Vector3(f, h - f * 2.0, d), colour)
	if f < 4.0:
		return
	# A lip round the outside, standing proud of the bars, and a bead inside.
	var lip: float = f * 0.3
	var z: float = d * 0.5 + 0.6
	into.box(false, Vector3(0.0, h - lip * 0.5, z), Vector3(w, lip, 1.2), colour)
	into.box(false, Vector3(0.0, lip * 0.5, z), Vector3(w, lip, 1.2), colour)
	for side: float in [-1.0, 1.0]:
		into.box(false, Vector3(side * (w - lip) * 0.5, h * 0.5, z), Vector3(lip, h - lip * 2.0, 1.2), colour)
	var b: float = 0.9
	var iw: float = w - f * 2.0
	var ih: float = h - f * 2.0
	z = d * 0.5 + 0.3
	into.box(false, Vector3(0.0, h - f - b * 0.5, z), Vector3(iw + b * 2.0, b, 0.8), bead)
	into.box(false, Vector3(0.0, f + b * 0.5, z), Vector3(iw + b * 2.0, b, 0.8), bead)
	for side: float in [-1.0, 1.0]:
		into.box(false, Vector3(side * (iw + b) * 0.5, h * 0.5, z), Vector3(b, ih, 0.8), bead)

## Curtains (PT17-4 REDO): a rod with a turned finial at each end, and a
## pleated panel hanging from rings at each side: a smooth-shaded wave of
## `CURTAIN_FOLDS` folds, gathered tighter under the rod and a little wider at
## the hem, the troughs darker. `w` spans both panels.
const CURTAIN_FOLDS: int = 9
const CURTAIN_FOLD_DEPTH: float = 5.0
const VALANCE_UNDER: float = 100.0 ## a curtain this short is a valance (PT18-2)
const CURTAIN_BRACKET: float = 8.0 ## PT24-4: the rod brackets' reach behind the box
static func _curtains(into: DressingMesh, w: float, h: float, d: float, colour: StringName) -> void:
	var rod: StringName = &"frame_gold" if into.family != &"" else &"frame_wood"
	var rod_y: float = h - 4.0
	var rod_z: float = d * 0.5 - 4.0
	into.box(false, Vector3(0.0, rod_y, rod_z), Vector3(w + 10.0, 2.4, 2.4), rod)
	var ball: Array[Vector2] = [Vector2(0.0, -1.6), Vector2(1.6, -1.6), Vector2(1.6, -0.6),
		Vector2(2.6, 0.2), Vector2(3.4, 2.0), Vector2(3.0, 4.0), Vector2(1.8, 5.2), Vector2(0.0, 5.6)]
	for side: float in [-1.0, 1.0]:
		# PT24-4: 8 sides (was 10), rings 6 (was 8), pleats 4 steps a fold (was 6):
		# they pay for the bevelled boxes in the render counters.
		into.lathe(Vector3(side * (w * 0.5 + 6.5), rod_y - 2.0, rod_z), ball, 8, rod)
	# PT24-4 (LOOK L8): a bracket at each end holds the rod off the wall,
	# reaching CURTAIN_BRACKET past the box's back (into the wall behind it).
	var bracket_back: float = -d * 0.5 - CURTAIN_BRACKET
	for side: float in [-1.0, 1.0]:
		into.box(false, Vector3(side * (w * 0.5 + 1.5), rod_y, (rod_z + bracket_back) * 0.5),
			Vector3(1.6, 1.6, rod_z - bracket_back), rod)
	# PT18-2: a short pair (under VALANCE_UNDER tall) is a valance hung over a
	# window a body walks through, above the head: its two panels meet in the
	# middle, straight-sided.
	var valance: bool = h < VALANCE_UNDER
	var panel: float = minf(60.0, w * 0.22)
	var top: float = rod_y - 3.5
	for side: float in [-1.0, 1.0]:
		var outer: float = side * (w * 0.5 - 1.0)
		var inner_top: float = 0.0 if valance else side * (w * 0.5 - 1.0 - panel * 0.9)
		var inner_hem: float = 0.0 if valance else side * (w * 0.5 - 1.0 - panel * 1.1)
		into.pleats(Vector2(outer, inner_top), Vector2(outer, inner_hem), top, 2.0, rod_z - 1.0,
			CURTAIN_FOLDS, CURTAIN_FOLD_DEPTH, colour)
		# A ring round the rod over each fold's front.
		for i: int in CURTAIN_FOLDS + 1:
			var x: float = lerpf(outer, inner_top, float(i) / float(CURTAIN_FOLDS))
			into.prism(false, Vector3(x, rod_y, rod_z), 2.1, 3.0, 6, rod)

## PT17-3: the family portrait over a vault's safe: the house's own family (the
## atlas portrait rendered from their real figures, blank faces). House A: an
## oval canvas in a gilt oval frame with a moulded profile. House B: a box
## canvas print, the image on the front, its sides plain.
const PORTRAIT_BACK: float = 1.5
static func _portrait(into: DressingMesh, w: float, h: float, d: float) -> void:
	var rect: Rect2i = ATLAS_PORTRAITS[into.house]
	var c: Vector3 = Vector3(0.0, h * 0.5, 0.0)
	if into.house == 1:
		into.box(false, c, Vector3(w, h, d), &"print_edge", atlas_uv(rect, w / h))
		return
	var rx: float = w * 0.5
	var ry: float = h * 0.5
	# The moulding's profile across the frame, outside to inside: (share of the
	# radii, height over the wall as a share of `d`, colour).
	var profile: Array[Array] = [[1.0, 0.0, &"frame_gold"], [1.0, 0.45, &"frame_gold"],
		[0.975, 0.85, &"frame_gold"], [0.95, 1.0, &"frame_gold"], [0.925, 0.85, &"frame_gold"],
		[0.905, 0.55, &"brass"], [0.895, 0.66, &"brass"], [0.882, 0.4, &"frame_gold"],
		[0.875, 0.22, &"frame_gold"]]
	into.oval_moulding(c, rx, ry, d, profile, 48)
	# PT24-4 (LOOK L8): a backing board behind the oval, back to the wall.
	into.box(false, c + Vector3(0.0, 0.0, -PORTRAIT_BACK * 0.5), Vector3(rx * 1.2, ry * 1.2, PORTRAIT_BACK),
		&"frame_wood")
	var uv: Rect2 = atlas_uv(rect, w / h)
	into.oval_picture(c + Vector3(0.0, 0.0, d * 0.22), rx * 0.885, ry * 0.885, 48, uv)

## PT17-3: a framed certificate over the study's safe (gilt frame in A, a thin
## silver one in B), the paper from the atlas.
static func _certificate(into: DressingMesh, w: float, h: float, d: float) -> void:
	var f: float = 6.0 if into.house == 0 else 2.0
	var colour: StringName = &"frame_gold" if into.house == 0 else &"silver"
	_frame_bars(into, w, h, d, f, colour, &"brass")
	into.picture(Vector3(0.0, h * 0.5, d * 0.15), w - f * 2.0, h - f * 2.0,
		atlas_uv(ATLAS_CERTIFICATES[into.house], (w - f * 2.0) / (h - f * 2.0)))

## A round wall clock: a rim (dark wood in A, black in B) and the face from the
## atlas (roman numerals in A, bars in B), hands drawn on it.
static func _clock(into: DressingMesh, w: float, d: float) -> void:
	var r: float = w * 0.5
	var c: Vector3 = Vector3(0.0, r, 0.0)
	var rim: float = 3.5 if into.house == 0 else 2.0
	into.prism(false, c, r, d, 28, &"frame_wood" if into.house == 0 else &"charcoal")
	var uv: Rect2 = atlas_uv(ATLAS_CLOCKS[into.house], 1.0)
	into.oval_picture(c + Vector3(0.0, 0.0, d * 0.5 + 0.2), r - rim, r - rim, 28, uv)

## A wall shelf: a board on two brackets, with books, jars or laundry things
## standing on it. The box's bottom is the board's underside.
static func _shelf(into: DressingMesh, w: float, h: float, d: float, what: String) -> void:
	var board: StringName = &"shelf"
	if what == "trophies":
		board = &"frame_wood" if into.house == 0 else &"white"
	into.box(false, Vector3(0.0, 1.5, 0.0), Vector3(w, 3.0, d), board)
	# PT17-4 REDO: slim triangular brackets tight under the board (they were
	# square brass tabs that read as stray cards), in the board's dark wood in
	# the classic house, charcoal elsewhere.
	for side: float in [-1.0, 1.0]:
		into.bracket(side * w * 0.36, 0.0, -d * 0.5, d * 0.72, 10.0, 1.6,
			&"frame_wood" if what == "trophies" and into.house == 0 else &"charcoal")
	var x: float = -w * 0.5 + 4.0
	var room: float = h - 3.0
	var i: int = 0
	match what:
		"trophies":
			# PT17-3: three cups on dark plinths, the middle one tallest: gold in
			# House A, silver in House B.
			var metal: StringName = &"gold" if into.house == 0 else &"silver"
			var cups: Array[Vector2] = [Vector2(-w * 0.3, 0.72), Vector2(0.0, 1.0), Vector2(w * 0.3, 0.82)]
			for cup: Vector2 in cups:
				_trophy(into, Vector3(cup.x, 3.0, 0.0), room * cup.y, metal)
		"jars":
			var jars: Array[StringName] = [&"cream", &"rust", &"white", &"ochre", &"sage"]
			while x < w * 0.5 - 12.0:
				var r: float = 4.0 + float(i % 3)
				var tall: float = room * (0.55 + 0.15 * float(i % 2))
				into.prism(false, Vector3(x + r, 3.0 + tall * 0.5, 0.0), r, tall, 8, jars[i % jars.size()], true)
				into.prism(false, Vector3(x + r, 3.0 + tall + 1.0, 0.0), r * 0.8, 2.0, 8, &"charcoal", true)
				x += r * 2.0 + 5.0
				i += 1
		"laundry":
			var bottles: Array[StringName] = [&"white", &"teal", &"rose", &"sky"]
			for b: int in 4:
				var bw: float = 9.0 + float(b % 2) * 3.0
				var bh: float = room * (0.6 + 0.12 * float(b % 3))
				into.box(false, Vector3(x + bw * 0.5, 3.0 + bh * 0.5, 0.0), Vector3(bw, bh, d * 0.5), bottles[b])
				into.box(false, Vector3(x + bw * 0.5, 3.0 + bh + 2.0, 0.0), Vector3(4.0, 4.0, 4.0), &"charcoal")
				x += bw + 4.0
			# Folded towels, stacked.
			var towels: Array[StringName] = [&"sky", &"white", &"rose"]
			for t: int in 3:
				into.box(true, Vector3(w * 0.5 - 20.0, 3.0 + 4.0 + 8.0 * float(t), 0.0),
					Vector3(28.0, 7.5, d * 0.8), towels[t])
		_: # books upright, then a short lying stack
			while x < w * 0.25:
				var bw: float = 3.5 + float((i * 7) % 4)
				var bh: float = room * (0.7 + 0.08 * float((i * 5) % 4))
				into.box(false, Vector3(x + bw * 0.5, 3.0 + bh * 0.5, 0.0), Vector3(bw, bh, d * 0.75),
					BOOK_COLOURS[(i * 4) % BOOK_COLOURS.size()])
				x += bw + 0.4
				i += 1
			for s: int in 3:
				into.box(false, Vector3(w * 0.36, 3.0 + 2.0 + 4.0 * float(s), 0.0),
					Vector3(22.0 - float(s) * 3.0, 3.8, d * 0.7), BOOK_COLOURS[(s * 3 + 1) % BOOK_COLOURS.size()])

## A trophy cup `tall` high standing at `at`: a dark square plinth, then a
## turned stem, knot, bowl with a rolled rim and two loop handles in `metal`.
static func _trophy(into: DressingMesh, at: Vector3, tall: float, metal: StringName) -> void:
	var k: float = tall / 34.0
	into.box(false, at + Vector3(0.0, 2.5 * k, 0.0), Vector3(11.0 * k, 5.0 * k, 11.0 * k), &"charcoal")
	into.box(false, at + Vector3(0.0, 5.6 * k, 0.0), Vector3(8.0 * k, 1.2 * k, 8.0 * k), &"charcoal")
	# (radius, height) from the foot up the outside, over the rim and down the inside.
	var outline: Array[Vector2] = [Vector2(4.2, 6.2), Vector2(4.2, 7.2), Vector2(1.4, 8.8),
		Vector2(1.0, 13.0), Vector2(2.4, 14.4), Vector2(1.1, 15.8), Vector2(1.6, 17.0),
		Vector2(4.6, 19.0), Vector2(6.6, 23.0), Vector2(7.4, 29.5), Vector2(7.9, 30.2),
		Vector2(7.2, 30.4), Vector2(6.5, 25.0), Vector2(4.8, 21.0), Vector2(0.0, 20.0)]
	var scaled: Array[Vector2] = []
	for point: Vector2 in outline:
		scaled.append(point * k)
	into.lathe(at, scaled, 10, metal) # PT24-4: 10 sides (was 14) keeps the shelf in L7 with bevelled boxes
	for side: float in [-1.0, 1.0]:
		var x: float = side * 7.6 * k
		into.box(false, at + Vector3(x + side * 1.6 * k, 28.0 * k, 0.0), Vector3(3.6 * k, 1.2 * k, 1.2 * k), metal)
		into.box(false, at + Vector3(x + side * 3.0 * k, 24.6 * k, 0.0), Vector3(1.2 * k, 7.0 * k, 1.2 * k), metal)
		into.box(false, at + Vector3(x + side * 0.8 * k, 21.4 * k, 0.0), Vector3(5.0 * k, 1.2 * k, 1.2 * k), metal)

## PT10-6: rugs and mats against the floor DRAWN under them. The ground floor's
## finish is drawn ShellBuilder.GROUND_LIFT (1.2) over the lot ground a rug's
## base stands on; an upper floor's is the slab top itself (no lift). The old
## layers (border top at base + 1.2, field + 1.6) were coplanar with the ground
## floor's finish and 0.1 from a contact-shadow disc (ContactShadows.LIFT over
## the slab): the flicker. Now every flat top is at least RUG_GAP over the drawn
## floor, RUG_STEP over the layer under it, and clear of the disc; the edges
## reach RUG_SKIRT below the base, so no gap shows under a rug at any angle.
const RUG_GAP: float = 2.0
const RUG_STEP: float = 0.6
const RUG_SKIRT: float = 0.5

## How high the floor drawn under a rug stands over its base: the shell's ground
## floor finish on the lot ground (`ground_y`, its top; INF = not known, taken
## as the ground), else 0 (a slab's own top).
static func floor_lift(base_y: float, ground_y: float) -> float:
	if is_inf(ground_y) or absf(base_y - ground_y) < 0.5:
		return ShellBuilder.GROUND_LIFT
	return 0.0

## A rug's layers over its base, each Vector2(bottom, top): border, field, and
## for the `family` variant the stripe. Each sits inside the one below it.
static func rug_layers(variant: String, lift: float) -> Array[Vector2]:
	var top: float = lift + RUG_GAP
	var layers: Array[Vector2] = [Vector2(-RUG_SKIRT, top),
		Vector2(top - RUG_STEP * 0.5, top + RUG_STEP)]
	if variant == "family":
		layers.append(Vector2(top + RUG_STEP * 0.5, top + RUG_STEP * 2.0))
	return layers

## How far an imported mat (the Kenney doormat, its top `model_top` over its
## base) is raised so its top is RUG_GAP over the drawn floor.
static func mat_raise(model_top: float, lift: float) -> float:
	return maxf(0.0, lift + RUG_GAP - model_top)

## A flat rug or mat: a border and a raised field, clear of the floor.
static func _rug(into: DressingMesh, w: float, d: float, variant: String, lift: float) -> void:
	var pair: Array = [&"main", &"dark"] if variant == "family" else RUGS[int(variant) % RUGS.size()]
	var b: float = minf(w, d) * 0.09
	var layers: Array[Vector2] = rug_layers(variant, lift)
	var sizes: Array[Vector2] = [Vector2(w, d), Vector2(w - b * 2.0, d - b * 2.0),
		Vector2(w - b * 4.0, d * 0.1)]
	var colours: Array[StringName] = [pair[1], pair[0], &"second"]
	for i: int in layers.size():
		var span: Vector2 = layers[i]
		var centre: Vector3 = Vector3(0.0, (span.x + span.y) * 0.5, 0.0)
		var size: Vector3 = Vector3(sizes[i].x, span.y - span.x, sizes[i].y)
		if i == 1 and variant != "family":
			# PT21-2: the field shows its fabric on top (the atlas), its edges in
			# the field colour; the family vault rugs stay as they were.
			into.box(true, centre, size, colours[i], Rect2(), true)
			into.top_picture(centre + Vector3(0.0, size.y * 0.5, 0.0), size.x, size.z,
				rug_uv(RUG_FABRIC[int(variant) % RUG_FABRIC.size()], size.x, size.z), colours[i])
			continue
		into.box(true, centre, size, colours[i])

## PT21-2: the part of fabric `index` a rug field `w` x `d` (cm) shows: that
## much cloth at RUG_FABRIC_CM per region, centred, one texel in from its edges.
static func rug_uv(index: int, w: float, d: float) -> Rect2:
	var rect: Rect2i = ATLAS_RUGS[index]
	var usable: Vector2 = Vector2(rect.size) - Vector2(2.0, 2.0)
	var shown: Vector2 = Vector2(minf(w / RUG_FABRIC_CM.x, 1.0) * usable.x, minf(d / RUG_FABRIC_CM.y, 1.0) * usable.y)
	var at: Vector2 = Vector2(rect.position) + Vector2.ONE + (usable - shown) * 0.5
	return Rect2(at / Vector2(ATLAS_SIZE), shown / Vector2(ATLAS_SIZE))

## Cardboard boxes, two side by side and one on top, taped.
static func _boxes(into: DressingMesh, w: float, h: float, d: float) -> void:
	var parts: Array[Array] = [[Vector3(-w * 0.22, 0.0, 0.0), Vector3(w * 0.54, h * 0.58, d * 0.9)],
		[Vector3(w * 0.27, 0.0, d * 0.05), Vector3(w * 0.42, h * 0.46, d * 0.75)],
		[Vector3(-w * 0.12, h * 0.58, 0.0), Vector3(w * 0.42, h * 0.42, d * 0.7)]]
	for part: Array in parts:
		var at: Vector3 = part[0]
		var size: Vector3 = part[1]
		into.box(false, at + Vector3(0.0, size.y * 0.5, 0.0), size, &"cardboard")
		into.box(false, at + Vector3(0.0, size.y + 0.3, 0.0), Vector3(size.x * 0.16, 0.6, size.z + 0.4), &"cream")

## PT19-4: a laundry worktop filling the run's box (`h` its whole height): a
## slab WORKTOP_THICK thick at the top on a side panel from the floor at each
## end (the machines stand under it, between them).
const WORKTOP_THICK: float = 3.0
const WORKTOP_PANEL: float = 2.5
static func _worktop(into: DressingMesh, w: float, h: float, d: float) -> void:
	into.box(false, Vector3(0.0, h - WORKTOP_THICK * 0.5, 0.0), Vector3(w, WORKTOP_THICK, d), &"shelf")
	for side: float in [-1.0, 1.0]:
		into.box(false, Vector3(side * (w * 0.5 - WORKTOP_PANEL * 0.5), (h - WORKTOP_THICK) * 0.5, 0.0),
			Vector3(WORKTOP_PANEL, h - WORKTOP_THICK, d), &"shelf")

## PT19-4 (REVIEW): the platform bed's base. Its model (bed_lifted) floats on
## a hidden middle with its underside BED_UNDERSIDE over the floor; this dark
## box fills from the floor to there, inset BED_PLINTH_SIDE at the sides,
## BED_PLINTH_FOOT at the foot (+z) and BED_PLINTH_HEAD behind the headboard
## (-z), so no light shows under the platform.
const BED_UNDERSIDE: float = 31.0
const BED_PLINTH_SIDE: float = 12.0
const BED_PLINTH_FOOT: float = 22.0
const BED_PLINTH_HEAD: float = 36.0
static func _plinth(into: DressingMesh, w: float, d: float) -> void:
	into.box(false, Vector3(0.0, BED_UNDERSIDE * 0.5, (BED_PLINTH_HEAD - BED_PLINTH_FOOT) * 0.5),
		Vector3(w - BED_PLINTH_SIDE * 2.0, BED_UNDERSIDE, d - BED_PLINTH_HEAD - BED_PLINTH_FOOT), &"charcoal")

## PT19-4: a TV's foot (`w` x `d` plate, `h` the neck's height): a dark plate
## 1 cm thick from the panel's front lip (TV_LIP in front of its middle) back,
## and a neck up the panel's back (TV_BACK behind its middle).
const TV_LIP: float = 1.5
const TV_BACK: float = 3.2
static func _tv_foot(into: DressingMesh, w: float, h: float, d: float) -> void:
	into.box(false, Vector3(0.0, 0.5, TV_LIP - d * 0.5), Vector3(w, 1.0, d), &"charcoal")
	into.box(false, Vector3(0.0, h * 0.5, -TV_BACK - 1.25), Vector3(w * 0.25, h, 2.5), &"charcoal")

## A laundry basket heaped with clothes.
static func _basket(into: DressingMesh, w: float, h: float, d: float) -> void:
	into.box(false, Vector3(0.0, h * 0.35, 0.0), Vector3(w, h * 0.7, d), &"wicker")
	var heap: Array[StringName] = [&"sky", &"rose", &"white", &"navy"]
	for i: int in 4:
		into.box(true, Vector3((float(i % 2) - 0.5) * w * 0.4, h * 0.72 + float(i / 2) * 5.0, (float(i / 2) - 0.5) * d * 0.3),
			Vector3(w * 0.5, 8.0, d * 0.55), heap[i])

## Two pairs of shoes side by side.
static func _shoes(into: DressingMesh, w: float, d: float) -> void:
	var colours: Array[StringName] = [&"charcoal", &"frame_wood"]
	for pair: int in 2:
		for foot: int in 2:
			var x: float = -w * 0.5 + 8.0 + float(pair) * w * 0.5 + float(foot) * 13.0
			into.box(false, Vector3(x, 4.0, 0.0), Vector3(10.0, 8.0, minf(d, 28.0)), colours[pair])

## A bowl of fruit on a table top.
static func _fruit(into: DressingMesh, w: float, h: float) -> void:
	into.prism(false, Vector3(0.0, 3.0, 0.0), w * 0.5, 6.0, 12, &"cream", true)
	var fruit: Array[StringName] = [&"fruit", &"apple", &"fruit", &"mustard"]
	for i: int in 4:
		var angle: float = TAU * float(i) / 4.0
		into.prism(false, Vector3(cos(angle) * w * 0.2, 6.0 + h * 0.25, sin(angle) * w * 0.2), w * 0.14,
			h * 0.5, 8, fruit[i], true)

## PT21-2: a few loose sheets of paper on a desk, each a little turned, inside
## `w` x `d`.
static func _papers(into: DressingMesh, w: float, d: float) -> void:
	var sheet: Vector3 = Vector3(21.0, 0.15, 29.7)
	var spots: Array[Vector3] = [Vector3(-w * 0.18, 0.0, 0.0), Vector3(w * 0.2, 0.0, -d * 0.08),
		Vector3(w * 0.02, 0.0, d * 0.06)]
	var turns: Array[float] = [-0.18, 0.12, 0.42]
	var shades: Array[StringName] = [&"white", &"cream", &"white"]
	var base: Transform3D = into.at
	for i: int in spots.size():
		into.at = base * Transform3D(Basis(Vector3.UP, turns[i]), spots[i] + Vector3(0.0, 0.1 + float(i) * 0.2, 0.0))
		into.box(false, Vector3(0.0, sheet.y * 0.5, 0.0), sheet, shades[i])
	into.at = base

## A short stack of books lying flat.
static func _book_stack(into: DressingMesh, w: float, h: float, d: float) -> void:
	var y: float = 0.0
	for i: int in 3:
		var t: float = h / 3.0
		into.box(false, Vector3(float(i % 2) * 2.0 - 1.0, y + t * 0.5, 0.0),
			Vector3(w - float(i) * 4.0, t - 0.3, d - float(i) * 3.0), BOOK_COLOURS[(i * 2 + 1) % BOOK_COLOURS.size()])
		y += t

## Two surface tools (paint, cloth) taking boxes and prisms in a piece's model
## space, coloured by name through the theme (and the piece's family). Every
## paint vertex has a UV in the atlas (PT17-3): the white block for a plain
## colour, a picture's region for a picture face.
class DressingMesh:
	const TRI_AS_IS: Array[int] = [0, 1, 2]
	const TRI_TURNED: Array[int] = [0, 2, 1]
	var paint: SurfaceTool = SurfaceTool.new()
	var cloth: SurfaceTool = SurfaceTool.new()
	var at: Transform3D = Transform3D.IDENTITY
	var family: StringName = &""
	## The style of the piece being built: 0 House A, 1 House B (`house_of`).
	var house: int = 0
	var _theme: ArtTheme = null
	var _used: Array[bool] = [false, false]
	var _white: Vector2 = Vector2.ZERO

	func _init(theme: ArtTheme) -> void:
		_theme = theme
		paint.begin(Mesh.PRIMITIVE_TRIANGLES)
		cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
		_white = (Vector2(ATLAS_WHITE.position) + Vector2(ATLAS_WHITE.size) * 0.5) / Vector2(ATLAS_SIZE)

	## A box; with `front_uv` its +z face shows that part of the atlas.
	## `no_top` (PT21-2) leaves the +y face off (a picture goes there instead).
	## PT24-4: bevelled (SoftBox, LOOK L3); a picture front is inset by the
	## chamfer.
	func box(soft: bool, centre: Vector3, size: Vector3, colour: StringName,
			front_uv: Rect2 = Rect2(), no_top: bool = false) -> void:
		var half: Vector3 = size * 0.5
		var c: float = SoftBox.chamfer_for(size)
		for face: Array in SoftBox.faces(centre, size, c):
			var axis: int = face[2]
			var sign: float = face[3]
			if no_top and axis == 1 and sign > 0.0:
				continue
			var corners: Array[Vector3] = face[0]
			if axis == 2 and sign > 0.0 and front_uv.has_area():
				var span: Vector3 = (corners[2] - corners[0]).abs()
				picture(centre + Vector3(0.0, 0.0, half.z), span.x, span.y, front_uv)
				continue
			if corners.size() == 4:
				_quad(soft, corners, face[1], colour)
			else:
				_tri(soft, corners, face[1], colour)

	## A flat picture facing +z, `w` x `h` centred on `centre`, showing `uv`
	## (top of the image up).
	func picture(centre: Vector3, w: float, h: float, uv: Rect2) -> void:
		var corners: Array[Vector3] = [centre + Vector3(-w * 0.5, -h * 0.5, 0.0),
			centre + Vector3(w * 0.5, -h * 0.5, 0.0), centre + Vector3(w * 0.5, h * 0.5, 0.0),
			centre + Vector3(-w * 0.5, h * 0.5, 0.0)]
		var uvs: Array[Vector2] = [Vector2(uv.position.x, uv.end.y), uv.end,
			Vector2(uv.end.x, uv.position.y), uv.position]
		_tri(false, [corners[0], corners[1], corners[2]], Vector3.BACK, &"white", [uvs[0], uvs[1], uvs[2]])
		_tri(false, [corners[0], corners[2], corners[3]], Vector3.BACK, &"white", [uvs[0], uvs[2], uvs[3]])

	## PT21-2: a flat picture facing up, `w` (x) by `d` (z) centred on `centre`,
	## showing `uv` (the image's top toward -z).
	func top_picture(centre: Vector3, w: float, d: float, uv: Rect2, colour: StringName = &"white") -> void:
		var corners: Array[Vector3] = [centre + Vector3(-w * 0.5, 0.0, d * 0.5),
			centre + Vector3(w * 0.5, 0.0, d * 0.5), centre + Vector3(w * 0.5, 0.0, -d * 0.5),
			centre + Vector3(-w * 0.5, 0.0, -d * 0.5)]
		var uvs: Array[Vector2] = [Vector2(uv.position.x, uv.end.y), uv.end,
			Vector2(uv.end.x, uv.position.y), uv.position]
		_tri(false, [corners[0], corners[1], corners[2]], Vector3.UP, colour, [uvs[0], uvs[1], uvs[2]])
		_tri(false, [corners[0], corners[2], corners[3]], Vector3.UP, colour, [uvs[0], uvs[2], uvs[3]])

	## An oval picture facing +z (a fan of `sides`), its bounding box showing `uv`.
	func oval_picture(centre: Vector3, rx: float, ry: float, sides: int, uv: Rect2) -> void:
		var mid: Vector2 = uv.get_center()
		for i: int in sides:
			var a0: float = TAU * float(i) / float(sides)
			var a1: float = TAU * float(i + 1) / float(sides)
			var p0: Vector2 = Vector2(cos(a0), sin(a0))
			var p1: Vector2 = Vector2(cos(a1), sin(a1))
			_tri(false, [centre, centre + Vector3(p0.x * rx, p0.y * ry, 0.0), centre + Vector3(p1.x * rx, p1.y * ry, 0.0)],
				Vector3.BACK, &"white", [mid, mid + Vector2(p0.x, -p0.y) * uv.size * 0.5,
				mid + Vector2(p1.x, -p1.y) * uv.size * 0.5])

	## An oval frame's moulding: rings of [share of the radii, height over the
	## wall as a share of `depth`, colour] from outside to inside, joined round
	## `sides` steps, each strip lit by its slope across the profile.
	func oval_moulding(centre: Vector3, rx: float, ry: float, depth: float, profile: Array[Array],
			sides: int) -> void:
		var mean: float = (rx + ry) * 0.5
		for i: int in sides:
			var a0: float = TAU * float(i) / float(sides)
			var a1: float = TAU * float(i + 1) / float(sides)
			var am: float = (a0 + a1) * 0.5
			var out: Vector3 = Vector3(cos(am) / rx, sin(am) / ry, 0.0).normalized()
			for j: int in profile.size() - 1:
				var s0: float = profile[j][0]
				var s1: float = profile[j + 1][0]
				var z0: float = float(profile[j][1]) * depth
				var z1: float = float(profile[j + 1][1]) * depth
				# Across the profile (outward share, height), its normal (dz, -ds).
				var across: Vector2 = Vector2((s1 - s0) * mean, z1 - z0)
				var n2: Vector2 = Vector2(across.y, -across.x).normalized()
				var normal: Vector3 = (out * n2.x + Vector3.BACK * n2.y).normalized()
				var corners: Array[Vector3] = [
					centre + Vector3(cos(a0) * rx * s0, sin(a0) * ry * s0, z0),
					centre + Vector3(cos(a1) * rx * s0, sin(a1) * ry * s0, z0),
					centre + Vector3(cos(a1) * rx * s1, sin(a1) * ry * s1, z1),
					centre + Vector3(cos(a0) * rx * s1, sin(a0) * ry * s1, z1)]
				_quad(false, corners, normal, profile[j][2])

	## A turned shape round an upright axis at `base`: `outline` is (radius,
	## height) points; each step between two of them is a band of `sides` faces.
	func lathe(base: Vector3, outline: Array[Vector2], sides: int, colour: StringName) -> void:
		for j: int in outline.size() - 1:
			var p0: Vector2 = outline[j]
			var p1: Vector2 = outline[j + 1]
			var along: Vector2 = p1 - p0
			if along.length() < 0.0001:
				continue
			var n2: Vector2 = Vector2(along.y, -along.x).normalized()
			for i: int in sides:
				var a0: float = TAU * float(i) / float(sides)
				var a1: float = TAU * float(i + 1) / float(sides)
				var am: float = (a0 + a1) * 0.5
				var normal: Vector3 = Vector3(cos(am) * n2.x, n2.y, sin(am) * n2.x).normalized()
				var corners: Array[Vector3] = [
					base + Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x),
					base + Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x),
					base + Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x),
					base + Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)]
				if p0.x < 0.001:
					_tri(false, [corners[0], corners[2], corners[3]], normal, colour)
				elif p1.x < 0.001:
					_tri(false, [corners[0], corners[1], corners[2]], normal, colour)
				else:
					_quad(false, corners, normal, colour)

	## A closed prism of `sides` round `centre`, its axis along z (a disc facing
	## the front), or along y with `upright`. The back cap is left off a disc
	## (it is against the wall); an upright one has both.
	func prism(soft: bool, centre: Vector3, radius: float, depth: float, sides: int,
			colour: StringName, upright: bool = false) -> void:
		var turn: Basis = Basis(Vector3.RIGHT, -PI * 0.5) if upright else Basis.IDENTITY
		var ring: Array[Vector3] = []
		for i: int in sides:
			var angle: float = TAU * float(i) / float(sides)
			ring.append(Vector3(cos(angle) * radius, sin(angle) * radius, 0.0))
		var front: Vector3 = Vector3(0.0, 0.0, depth * 0.5)
		for i: int in sides:
			var a: Vector3 = ring[i]
			var b: Vector3 = ring[(i + 1) % sides]
			_tri(soft, [centre + turn * front, centre + turn * (a + front), centre + turn * (b + front)],
				turn * Vector3.BACK, colour)
			if upright:
				_tri(soft, [centre - turn * front, centre + turn * (b - front), centre + turn * (a - front)],
					turn * Vector3.FORWARD, colour)
			var out: Vector3 = turn * ((a + b) * 0.5).normalized()
			_quad(soft, [centre + turn * (a - front), centre + turn * (b - front),
				centre + turn * (b + front), centre + turn * (a + front)], out, colour)

	## PT17-4: a pleated cloth panel facing +z: from x `top.x` (outer edge) to
	## `top.y` (inner edge) at `y_top`, flaring to `hem` at `y_hem`, a sine wave
	## of `folds` folds `depth` deep (crest to trough) round the plane `z`,
	## deeper in the gathered heading under the top. Smooth normals; the
	## troughs are painted darker so the folds read under flat light.
	func pleats(top: Vector2, hem: Vector2, y_top: float, y_hem: float, z: float, folds: int,
			depth: float, colour: StringName) -> void:
		var steps: int = folds * 4
		# (y, outer x, inner x, half depth) per row, top down.
		var heading: float = minf(12.0, (y_top - y_hem) * 0.1)
		var rows: Array[Array] = [[y_top, top.x, top.y, depth * 0.6],
			[y_top - heading, lerpf(top.x, hem.x, heading / (y_top - y_hem)),
				lerpf(top.y, hem.y, heading / (y_top - y_hem)), depth * 0.55],
			[y_hem, hem.x, hem.y, depth * 0.45]]
		var grid: Array[Array] = []
		for row: Array in rows:
			var points: Array = []
			for i: int in steps + 1:
				var t: float = float(i) / float(steps)
				var phase: float = TAU * float(folds) * t
				var x: float = lerpf(row[1], row[2], t)
				var half: float = row[3]
				var dx: float = row[2] - row[1]
				var dz: float = half * TAU * float(folds) * cos(phase)
				var normal: Vector3 = Vector3(-dz, 0.0, dx)
				if normal.z < 0.0:
					normal = -normal
				var shade: float = 0.72 + 0.28 * (0.5 + 0.5 * sin(phase))
				points.append([Vector3(x, row[0], z + half * sin(phase)), normal.normalized(), shade])
			grid.append(points)
		for r: int in grid.size() - 1:
			for i: int in steps:
				var a: Array = grid[r][i]
				var b: Array = grid[r][i + 1]
				var c: Array = grid[r + 1][i + 1]
				var e: Array = grid[r + 1][i]
				_tri_smooth(true, [a, b, c], colour)
				_tri_smooth(true, [a, c, e], colour)

	## A triangle of [point, normal, shade] corners, each with its own normal
	## and its colour times `shade`; wound to face the mean normal.
	func _tri_smooth(soft: bool, corners: Array, colour: StringName) -> void:
		var tool: SurfaceTool = cloth if soft else paint
		_used[1 if soft else 0] = true
		var world: Array[Vector3] = []
		var mean: Vector3 = Vector3.ZERO
		for corner: Array in corners:
			world.append(at * (corner[0] as Vector3))
			mean += at.basis * (corner[1] as Vector3)
		var turning: float = (world[1] - world[0]).cross(world[2] - world[0]).dot(mean)
		var order: Array[int] = TRI_TURNED if turning > 0.0 else TRI_AS_IS
		var tint: Color = _theme.dressing_colour(colour, family)
		for index: int in order:
			var shade: float = corners[index][2]
			tool.set_color(Color(tint.r * shade, tint.g * shade, tint.b * shade, tint.a))
			tool.set_normal((at.basis * (corners[index][1] as Vector3)).normalized())
			tool.set_uv(_white)
			tool.add_vertex(world[index])

	## A shelf bracket (PT17-4 REDO): a slim triangular gusset `thick` wide at
	## `x`, its back edge flat on the wall at `z_wall` from `y_top` down `drop`,
	## its top edge under the board out `reach`, the third side the diagonal.
	func bracket(x: float, y_top: float, z_wall: float, reach: float, drop: float, thick: float,
			colour: StringName) -> void:
		var tri: Array[Vector2] = [Vector2(z_wall, y_top), Vector2(z_wall + reach, y_top),
			Vector2(z_wall, y_top - drop)]
		for side: float in [-1.0, 1.0]:
			var px: float = x + side * thick * 0.5
			var pts: Array = []
			for p: Vector2 in tri:
				pts.append(Vector3(px, p.y, p.x))
			_tri(false, pts, Vector3(side, 0.0, 0.0), colour)
		# The diagonal face and the underside of the top (the wall side is hidden).
		var slope: Vector2 = tri[1] - tri[2]
		var out: Vector3 = Vector3(0.0, -slope.x, slope.y).normalized()
		if out.z < 0.0:
			out = -out
		var x0: float = x - thick * 0.5
		var x1: float = x + thick * 0.5
		_quad(false, [Vector3(x0, tri[2].y, tri[2].x), Vector3(x1, tri[2].y, tri[2].x),
			Vector3(x1, tri[1].y, tri[1].x), Vector3(x0, tri[1].y, tri[1].x)], out, colour)

	func _quad(soft: bool, corners: Array[Vector3], normal: Vector3, colour: StringName) -> void:
		_tri(soft, [corners[0], corners[1], corners[2]], normal, colour)
		_tri(soft, [corners[0], corners[2], corners[3]], normal, colour)

	func _tri(soft: bool, points: Array, normal: Vector3, colour: StringName, uvs: Array = []) -> void:
		var tool: SurfaceTool = cloth if soft else paint
		_used[1 if soft else 0] = true
		var world: Array[Vector3] = []
		for p: Vector3 in points:
			world.append(at * p)
		var n: Vector3 = (at.basis * normal).normalized()
		var turning: float = (world[1] - world[0]).cross(world[2] - world[0]).dot(n)
		var order: Array[int] = TRI_TURNED if turning > 0.0 else TRI_AS_IS
		var tint: Color = _theme.dressing_colour(colour, family)
		for index: int in order:
			tool.set_color(tint)
			tool.set_normal(n)
			tool.set_uv(uvs[index] if uvs.size() == 3 else _white)
			tool.add_vertex(world[index])

	func commit(theme: ArtTheme) -> ArrayMesh:
		var mesh: ArrayMesh = null
		if _used[0]:
			mesh = paint.commit()
			mesh.surface_set_material(mesh.get_surface_count() - 1, theme.dressing_paint)
		if _used[1]:
			mesh = cloth.commit(mesh) if mesh != null else cloth.commit()
			mesh.surface_set_material(mesh.get_surface_count() - 1, theme.dressing_cloth)
		return mesh

## An imported model, turned to face `yaw_deg` and fitted to its box (or stood
## on the box's point at its own size).
static func _model(placement: PropPlacement, theme: ArtTheme, ground_y: float = INF,
		path: String = "") -> Node3D:
	if path == "":
		path = theme.furniture_models.get(placement.model, "")
	var made: Node3D = theme.prop_instance(path)
	if made == null:
		return _stand_in(placement, theme)
	if DECOR_TRIS.has(placement.model):
		var views: Array[Node] = made.find_children("*", "MeshInstance3D", true, false)
		if made is MeshInstance3D:
			views.append(made)
		for node: Node in views:
			var view: MeshInstance3D = node as MeshInstance3D
			view.mesh = ModelLod.reduced(view.mesh, DECOR_TRIS[placement.model])
	if placement.model == &"fridge":
		_fridge_handles(made, theme)
	var bounds: AABB = _bounds(made, Transform3D.IDENTITY)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0 or bounds.size.z <= 0.0:
		return _stand_in(placement, theme)
	var yaw: float = fmod(placement.yaw_deg + theme.furniture_front_yaw
		+ float(theme.furniture_turn.get(placement.model, 0.0)), 360.0)
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(yaw))
	var basis: Basis = turn
	if not placement.fit:
		basis = turn * Basis.from_scale(Vector3.ONE * float(theme.furniture_decor_scale.get(placement.model, 1.0)))
	var box: AABB = placement.box
	# Bottom centre to bottom centre.
	var anchor: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	var target: Vector3 = box.position
	if placement.fit and box.size.x > 0.0:
		target = Vector3(box.get_center().x, box.position.y, box.get_center().z)
		var top: float = bounds.end.y
		var top_name: String = theme.furniture_top_surface.get(placement.model, "")
		if top_name != "":
			top = _surface_top(made, top_name, Transform3D.IDENTITY, bounds.end.y)
		if theme.furniture_top_height.has(placement.model):
			top = bounds.position.y + float(theme.furniture_top_height[placement.model])
		# A quarter turn swaps which model axis lies along world x.
		var quarter: bool = absf(sin(deg_to_rad(yaw))) > 0.5
		var want: Vector3 = Vector3(box.size.z, box.size.y, box.size.x) if quarter else box.size
		var across: float = want.x / bounds.size.x
		var deep: float = want.z / bounds.size.z
		if theme.furniture_keep_plan.has(placement.model):
			across = minf(across, deep)
			deep = across
		basis = turn * Basis.from_scale(Vector3(across, want.y / maxf(top - bounds.position.y, 0.01), deep))
	if SHOES.has(placement.model):
		# PT22-1: the sole on the floor drawn under it, not 1.2 cm in it.
		target.y += floor_lift(box.position.y, ground_y)
	if placement.model == &"doormat":
		# PT10-6: a mat's top clear of the floor drawn under it.
		target.y += mat_raise(bounds.size.y, floor_lift(box.position.y, ground_y))
	made.transform = Transform3D(basis, target - basis * anchor)
	made.name = String(placement.model)
	return made

## PT22-8: the fridge's two bar handles get their own surface in the theme's
## darker `steel`, the rest keeps its stainless paint (`fridge_atlas`). A bar is
## every triangle wholly more than FRIDGE_HANDLE_Z in front of the model's
## origin, in its own units: the doors' faces end at 25.6, the bars stand from
## 27.4 to 31. Both surfaces share the vertices; the model's own LODs go (about
## 1,600 triangles, drawn whole).
const FRIDGE_HANDLE_Z: float = 27.0
static func _fridge_handles(made: Node3D, theme: ArtTheme) -> void:
	var dark: StandardMaterial3D = theme.by_source_name.get("steel", null)
	if dark == null:
		return
	var views: Array[Node] = made.find_children("*", "MeshInstance3D", true, false)
	if made is MeshInstance3D:
		views.append(made)
	for node: Node in views:
		var view: MeshInstance3D = node as MeshInstance3D
		if view.mesh == null or view.mesh.get_surface_count() != 1:
			continue
		var arrays: Array = view.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var body: PackedInt32Array = PackedInt32Array()
		var bars: PackedInt32Array = PackedInt32Array()
		for t: int in range(0, indices.size() - 2, 3):
			var front: bool = points[indices[t]].z > FRIDGE_HANDLE_Z and points[indices[t + 1]].z > FRIDGE_HANDLE_Z \
				and points[indices[t + 2]].z > FRIDGE_HANDLE_Z
			for q: int in 3:
				if front:
					bars.append(indices[t + q])
				else:
					body.append(indices[t + q])
		if bars.is_empty() or body.is_empty():
			continue
		var paint: Material = view.get_surface_override_material(0)
		if paint == null:
			paint = view.mesh.surface_get_material(0)
		var split: ArrayMesh = ArrayMesh.new()
		for part: PackedInt32Array in [body, bars]:
			var copy: Array = arrays.duplicate()
			copy[Mesh.ARRAY_INDEX] = part
			split.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copy)
		split.surface_set_material(0, paint)
		split.surface_set_material(1, dark)
		view.mesh = split
		view.set_surface_override_material(0, paint)
		view.set_surface_override_material(1, dark)

## A missing model: a plain box filling the collision box, never nothing.
static func _stand_in(placement: PropPlacement, theme: ArtTheme) -> Node3D:
	if not placement.fit or placement.box.size.x <= 0.0:
		return null
	var view: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = placement.box.size
	view.mesh = mesh
	view.material_override = theme.prop
	view.position = placement.box.get_center()
	view.name = "%s_stand_in" % placement.model
	return view

## The safe: a dark steel block on a plinth, a raised door on its front with a
## dial and a three-spoke wheel, two hinge barrels. Fills its box; one mesh,
## two surfaces (body, brass-ish trim).
const SAFE_TRIM_OUT: float = 7.0 ## PT18-2: the trim's reach past the door

## PT21-2 (REVIEW): the safe is the antique iron safe (`safe_model` in the
## theme) fitted to its box, with a small plaque in its family's colour (`team`:
## whose house it stands in) on its door PLAQUE_UP of the way up: a brass-edged
## plate and, engraved in the family's dark shade, the family's colour-blind
## mark (PT19-7: stripes for team_a, dots for team_b), always shown so the two
## plaques never rely on hue alone. The drawn block is the fallback.
const PLAQUE: Vector2 = Vector2(24.0, 10.0)
const PLAQUE_RIM: float = 1.2
const PLAQUE_DEPTH: float = 0.8
const PLAQUE_UP: float = 0.66
static func _safe(placement: PropPlacement, theme: ArtTheme, team: StringName) -> Node3D:
	var path: String = theme.furniture_models.get(&"safe_model", "")
	var made: Node3D = _model(placement, theme, INF, path) if path != "" else null
	if made == null or made.name.ends_with("_stand_in"):
		return _drawn_safe(placement, theme)
	var root: Node3D = Node3D.new()
	root.name = "safe"
	root.add_child(made)
	var box: AABB = placement.box
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(placement.yaw_deg))
	var forward: Vector3 = turn * Vector3.BACK
	var side: Vector3 = turn * Vector3.RIGHT
	var quarter: bool = absf(sin(deg_to_rad(placement.yaw_deg))) > 0.5
	var half_depth: float = (box.size.x if quarter else box.size.z) * 0.5
	var centre: Vector3 = Vector3(box.get_center().x, box.position.y + box.size.y * PLAQUE_UP, box.get_center().z)
	# The door's face under the plaque: the frontmost vertex in its outline.
	var face: float = -INF
	for point: Vector3 in _world_points(made, Transform3D.IDENTITY):
		var p: Vector3 = point - centre
		if absf(p.dot(side)) <= PLAQUE.x * 0.5 + PLAQUE_RIM and absf(p.y) <= PLAQUE.y * 0.5 + PLAQUE_RIM:
			face = maxf(face, p.dot(forward))
	if is_inf(face):
		face = half_depth - PLAQUE_DEPTH
	face = minf(face, half_depth - PLAQUE_DEPTH)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var palette: Dictionary = theme.family_palettes.get(team, {})
	var main: Color = palette.get(&"main", theme.family_colour(team))
	var dark: Color = palette.get(&"dark", main.darkened(0.5))
	var brass: Color = theme.safe_trim.albedo_color if theme.safe_trim != null else Color(0.6, 0.55, 0.42)
	_coloured_box(tool, Vector3(0.0, 0.0, PLAQUE_DEPTH * 0.25),
		Vector3(PLAQUE.x + PLAQUE_RIM * 2.0, PLAQUE.y + PLAQUE_RIM * 2.0, PLAQUE_DEPTH * 0.5), brass)
	_coloured_box(tool, Vector3(0.0, 0.0, PLAQUE_DEPTH * 0.6), Vector3(PLAQUE.x, PLAQUE.y, PLAQUE_DEPTH * 0.3), main)
	var mark: float = PLAQUE_DEPTH * 0.85
	if team == &"team_a":
		for i: int in 7:
			var x: float = (float(i) - 3.0) * PLAQUE.x / 7.5
			_coloured_box(tool, Vector3(x, 0.0, mark), Vector3(1.0, PLAQUE.y - 2.0, 0.3), dark,
				Basis(Vector3.BACK, deg_to_rad(30.0)))
	else:
		for i: int in 8:
			for j: int in 3:
				_coloured_box(tool, Vector3((float(i) - 3.5) * 2.7, (float(j) - 1.0) * 2.7, mark),
					Vector3(1.1, 1.1, 0.3), dark)
	var plaque: MeshInstance3D = MeshInstance3D.new()
	plaque.name = "plaque"
	plaque.mesh = tool.commit()
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.resource_name = "safe_plaque"
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.45
	paint.metallic = 0.3
	plaque.material_override = paint
	plaque.transform = Transform3D(turn, centre + forward * face)
	root.add_child(plaque)
	return root

## A box of one vertex colour into `tool` (front +z), turned by `turn` about its centre.
static func _coloured_box(tool: SurfaceTool, centre: Vector3, size: Vector3, colour: Color,
		turn: Basis = Basis.IDENTITY) -> void:
	tool.set_color(colour)
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var arrays: Array = box.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index: int in indices:
		tool.set_color(colour)
		tool.set_normal(turn * normals[index])
		tool.add_vertex(centre + turn * points[index])

## Every vertex under `node`, in the space `to_parent` maps the node into.
static func _world_points(node: Node, to_parent: Transform3D) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var spatial: Node3D = node as Node3D
	var here: Transform3D = to_parent * (spatial.transform if spatial != null else Transform3D.IDENTITY)
	var view: MeshInstance3D = node as MeshInstance3D
	if view != null and view.mesh != null:
		for surface: int in view.mesh.get_surface_count():
			var points: PackedVector3Array = view.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point: Vector3 in points:
				out.append(here * point)
	for child: Node in node.get_children():
		out.append_array(_world_points(child, here))
	return out

## PT21-2 (REVIEW): the kitchen's base units, drawn in the Sketchfab kitchen
## set's look (its cupboards are ONE mesh for its whole L, so no unit can be cut
## from it): a recessed plinth, a cream carcass with matt doors or drawer fronts
## and steel bar handles, a stone worktop. The sink unit carries the set's own
## basin sunk into the top (`kitchen_basin`), the stove the set's hob
## (`kitchen_hob`) over an oven door. Each fills its box (front +z); the
## handles reach its front face, nothing passes it.
## PT22-8 (REVIEW): the kitchen's one scheme is in the theme (charcoal fronts
## `kitchen_door`, a darker `kitchen_plinth`, brushed steel bars
## `kitchen_handle`, a white stone `worktop`). `kitchen_drawers_oak` is the
## island's seating end: drawers like `kitchen_drawers` under an oak top (the
## theme's `wood`).
const KITCHEN_UNITS: Array[StringName] = [&"kitchen_counter", &"kitchen_drawers", &"kitchen_sink",
	&"kitchen_stove", &"kitchen_drawers_oak"]
const KITCHEN_TOP: float = 4.0
const KITCHEN_KICK: float = 10.0
const KITCHEN_KICK_IN: float = 6.0
const KITCHEN_DOOR: float = 2.0
const KITCHEN_HANDLE_OUT: float = 3.0
const KITCHEN_SEAM: float = 0.6
## The set's basin and hob at this scale (the house's worktops are 120, the
## set's 92): the basin's bowl reaches KITCHEN_BOWL under its rim.
const KITCHEN_PART_SCALE: float = 1.2
const KITCHEN_BOWL: float = 14.6
const KITCHEN_DOOR_COLOUR: Color = Color(0.2, 0.21, 0.22)
const KITCHEN_PLINTH_COLOUR: Color = Color(0.13, 0.135, 0.14)
static func _kitchen_unit(placement: PropPlacement, theme: ArtTheme) -> Node3D:
	var size: Vector3 = placement.box.size
	var quarter: bool = absf(sin(deg_to_rad(placement.yaw_deg))) > 0.5
	var w: float = size.z if quarter else size.x
	var d: float = size.x if quarter else size.z
	var h: float = size.y
	var kind: StringName = placement.model
	var door: SurfaceTool = SurfaceTool.new()
	var top: SurfaceTool = SurfaceTool.new()
	var steel: SurfaceTool = SurfaceTool.new()
	var plinth: SurfaceTool = SurfaceTool.new()
	var glass: SurfaceTool = SurfaceTool.new()
	for tool: SurfaceTool in [door, top, steel, plinth, glass]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front: float = d * 0.5
	var body_front: float = front - KITCHEN_HANDLE_OUT - KITCHEN_DOOR
	var back: float = -d * 0.5
	_box_into(plinth, Vector3(0.0, KITCHEN_KICK * 0.5, (back + body_front - KITCHEN_KICK_IN) * 0.5),
		Vector3(w, KITCHEN_KICK, body_front - KITCHEN_KICK_IN - back))
	var body_top: float = h - KITCHEN_TOP
	_box_into(door, Vector3(0.0, (KITCHEN_KICK + body_top) * 0.5, (back + body_front) * 0.5),
		Vector3(w, body_top - KITCHEN_KICK, body_front - back))
	# The worktop over the doors' faces, 1 short of the box's front.
	var top_front: float = front - 1.0
	var hole: Vector2 = Vector2.ZERO
	var basin_z: float = 0.0
	if kind == &"kitchen_sink":
		hole = Vector2(89.0 - 12.0, 44.8 - 12.0) * KITCHEN_PART_SCALE
		basin_z = back + 6.0 + 44.8 * KITCHEN_PART_SCALE * 0.5
	if hole.x > 0.0:
		var z0: float = basin_z - hole.y * 0.5
		var z1: float = basin_z + hole.y * 0.5
		var y: float = h - KITCHEN_TOP * 0.5
		_box_into(top, Vector3(0.0, y, (back + z0) * 0.5), Vector3(w, KITCHEN_TOP, z0 - back))
		_box_into(top, Vector3(0.0, y, (z1 + top_front) * 0.5), Vector3(w, KITCHEN_TOP, top_front - z1))
		for s: float in [-1.0, 1.0]:
			var x0: float = hole.x * 0.5
			_box_into(top, Vector3(s * (x0 + w * 0.5) * 0.5, y, basin_z), Vector3(w * 0.5 - x0, KITCHEN_TOP, hole.y))
	else:
		_box_into(top, Vector3(0.0, h - KITCHEN_TOP * 0.5, (back + top_front) * 0.5),
			Vector3(w, KITCHEN_TOP, top_front - back))
	# The fronts: [x centre, y bottom, width, height, glass] in the face's frame.
	var face_bottom: float = KITCHEN_KICK + KITCHEN_SEAM
	var face_top: float = body_top - KITCHEN_SEAM
	var tall: float = face_top - face_bottom
	var fronts: Array[Array] = []
	match kind:
		&"kitchen_drawers", &"kitchen_drawers_oak":
			var y: float = face_bottom
			for share: float in [0.4, 0.33, 0.27]:
				fronts.append([0.0, y, w, tall * share, false])
				y += tall * share
		&"kitchen_stove":
			fronts.append([0.0, face_bottom, w, tall * 0.78, true])
			fronts.append([0.0, face_bottom + tall * 0.78, w, tall * 0.22, false])
		_:
			var doors: int = 2 if w >= 80.0 else 1
			for i: int in doors:
				var dw: float = w / float(doors)
				fronts.append([-w * 0.5 + dw * (float(i) + 0.5), face_bottom, dw, tall, false])
	var door_z: float = body_front + KITCHEN_DOOR * 0.5
	for f: Array in fronts:
		var fx: float = f[0]
		var fy: float = f[1]
		var fw: float = float(f[2]) - KITCHEN_SEAM
		var fh: float = float(f[3]) - KITCHEN_SEAM
		_box_into(door, Vector3(fx, fy + fh * 0.5, door_z), Vector3(fw, fh, KITCHEN_DOOR))
		if f[4]:
			# The oven: a dark glass window in its door.
			_box_into(glass, Vector3(fx, fy + fh * 0.45, door_z + KITCHEN_DOOR * 0.5 + 0.1),
				Vector3(fw * 0.7, fh * 0.42, 0.2))
		# A steel bar near the front's top, on two posts to the box's front.
		var bar: float = minf(fw * 0.6, 46.0)
		var bar_y: float = fy + fh - minf(7.0, fh * 0.25)
		var post_depth: float = KITCHEN_HANDLE_OUT - 1.2
		_box_into(steel, Vector3(fx, bar_y, front - 0.6), Vector3(bar, 1.2, 1.2))
		for s: float in [-1.0, 1.0]:
			_box_into(steel, Vector3(fx + s * (bar * 0.5 - 1.5), bar_y, body_front + KITCHEN_DOOR + post_depth * 0.5),
				Vector3(1.0, 1.0, post_depth))
	var mesh: ArrayMesh = null
	var materials: Array[Material] = []
	var door_paint: StandardMaterial3D = theme.by_source_name.get("kitchen_door", null)
	if door_paint == null:
		door_paint = ArtTheme._material(KITCHEN_DOOR_COLOUR, 0.75)
	var kick_paint: StandardMaterial3D = theme.by_source_name.get("kitchen_plinth", null)
	if kick_paint == null:
		kick_paint = ArtTheme._material(KITCHEN_PLINTH_COLOUR, 0.8)
	var stone: StandardMaterial3D = theme.by_source_name.get("worktop", theme.prop)
	var top_paint: StandardMaterial3D = theme.by_source_name.get("wood", stone) if kind == &"kitchen_drawers_oak" else stone
	var bar_paint: StandardMaterial3D = theme.by_source_name.get("kitchen_handle",
		theme.by_source_name.get("steel", theme.prop))
	var parts: Array[Array] = [[door, door_paint], [top, top_paint], [steel, bar_paint], [plinth, kick_paint]]
	if kind == &"kitchen_stove":
		parts.append([glass, theme.by_source_name.get("screen", theme.prop)])
	for part: Array in parts:
		var tool: SurfaceTool = part[0]
		mesh = tool.commit(mesh) if mesh != null else tool.commit()
		materials.append(part[1])
	for i: int in materials.size():
		mesh.surface_set_material(i, materials[i])
	var view: Node3D = _placed(mesh, placement, String(kind))
	var extra: StringName = &"kitchen_basin" if kind == &"kitchen_sink" else &"kitchen_hob" if kind == &"kitchen_stove" else &""
	if extra != &"":
		var made: Node3D = theme.prop_instance(theme.furniture_models.get(extra, ""))
		if made != null:
			var bounds: AABB = _bounds(made, Transform3D.IDENTITY)
			var y: float = h - KITCHEN_BOWL * KITCHEN_PART_SCALE if extra == &"kitchen_basin" else h
			var z: float = basin_z if extra == &"kitchen_basin" else back + 6.0 + bounds.size.z * KITCHEN_PART_SCALE * 0.5
			var anchor: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
			var scale: Basis = Basis.from_scale(Vector3.ONE * KITCHEN_PART_SCALE)
			made.transform = Transform3D(scale, Vector3(0.0, y, z) - scale * anchor)
			made.name = String(extra)
			view.add_child(made)
	return view

## The drawn safe (P3-3 to PT21-2), when the model is missing.
static func _drawn_safe(placement: PropPlacement, theme: ArtTheme) -> Node3D:
	var size: Vector3 = placement.box.size
	var quarter: bool = absf(sin(deg_to_rad(placement.yaw_deg))) > 0.5
	# Model space: front faces +z, width along x.
	var w: float = size.z if quarter else size.x
	# PT18-2: the dial and wheel stood up to 6.3 out of the box, where a body
	# against the safe walked into them: the whole safe sits SAFE_TRIM_OUT back.
	var d: float = (size.x if quarter else size.z) - SAFE_TRIM_OUT
	var back: Vector3 = Vector3(0.0, 0.0, -SAFE_TRIM_OUT * 0.5)
	var h: float = size.y
	var body: SurfaceTool = SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim: SurfaceTool = SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plinth: float = 8.0
	var door: float = 3.0
	_box_into(body, back + Vector3(0.0, plinth * 0.5, -door * 0.5), Vector3(w - 8.0, plinth, d - door - 8.0))
	_box_into(body, back + Vector3(0.0, plinth + (h - plinth) * 0.5, -door * 0.5),
		Vector3(w, h - plinth, d - door))
	var face_z: float = d * 0.5 - door
	var inset: float = 9.0
	_box_into(body, back + Vector3(0.0, plinth + (h - plinth) * 0.5, face_z + door * 0.5),
		Vector3(w - inset * 2.0, h - plinth - inset * 2.0, door))
	var front: float = d * 0.5
	# A cylinder's own axis is y; a dial and a hub face +z.
	var facing: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var dial_at: Vector3 = Vector3(-w * 0.12, plinth + (h - plinth) * 0.62, front)
	_cylinder_into(trim, back + dial_at + Vector3(0.0, 0.0, 2.0), 9.0, 4.0, 12, facing)
	var wheel_at: Vector3 = Vector3(w * 0.16, plinth + (h - plinth) * 0.45, front)
	_cylinder_into(trim, back + wheel_at + Vector3(0.0, 0.0, 3.0), 4.0, 6.0, 8, facing)
	for spoke: int in 3:
		var angle: float = TAU * float(spoke) / 3.0 + PI * 0.5
		var out: Vector3 = Vector3(cos(angle), sin(angle), 0.0)
		var spoke_basis: Basis = Basis(Vector3.BACK, angle)
		_box_into(trim, back + wheel_at + out * 8.0 + Vector3(0.0, 0.0, 4.5),
			Vector3(16.0, 2.4, 2.4), spoke_basis)
		_box_into(trim, back + wheel_at + out * 16.0 + Vector3(0.0, 0.0, 4.5), Vector3(3.6, 3.6, 3.6))
	for hinge: float in [0.28, 0.72]:
		_cylinder_into(trim, back + Vector3(-w * 0.5 + inset * 0.5, plinth + (h - plinth) * hinge, front - 1.0),
			2.2, 14.0, 8)
	var mesh: ArrayMesh = body.commit()
	mesh = trim.commit(mesh)
	mesh.surface_set_material(0, theme.safe_body if theme.safe_body != null else theme.prop)
	mesh.surface_set_material(1, theme.safe_trim if theme.safe_trim != null else theme.prop)
	return _placed(mesh, placement, "safe")

## The pen: corner posts, top and bottom rails, round bars every BAR_SPACING,
## and the gate gap (PropPlacement.PEN_GATE) left open in the middle of the
## front side, framed by two posts. Matches build_house.gd's collision boxes:
## PEN_BAR thick, the box's full height.
static func _pen(placement: PropPlacement, theme: ArtTheme) -> Node3D:
	var size: Vector3 = placement.box.size
	var quarter: bool = absf(sin(deg_to_rad(placement.yaw_deg))) > 0.5
	var w: float = size.z if quarter else size.x
	var d: float = size.x if quarter else size.z
	var h: float = size.y
	var bar: float = PropPlacement.PEN_BAR
	var gate: float = PropPlacement.PEN_GATE
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each side as a segment in model space (front = +z), inset to the bars'
	# middle so the bars sit inside the collision.
	var hx: float = w * 0.5 - bar * 0.5
	var hz: float = d * 0.5 - bar * 0.5
	var sides: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-hx, -hz), Vector2(hx, -hz)]), # back
		PackedVector2Array([Vector2(-hx, -hz), Vector2(-hx, hz)]),
		PackedVector2Array([Vector2(hx, -hz), Vector2(hx, hz)]),
		PackedVector2Array([Vector2(-hx, hz), Vector2(-gate * 0.5, hz)]), # front, left of the gate
		PackedVector2Array([Vector2(gate * 0.5, hz), Vector2(hx, hz)]),
	]
	for side: PackedVector2Array in sides:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var length: float = a.distance_to(b)
		var mid: Vector2 = (a + b) * 0.5
		var along_x: bool = absf(b.x - a.x) > absf(b.y - a.y)
		var rail_size: Vector3 = Vector3(length, RAIL, RAIL) if along_x else Vector3(RAIL, RAIL, length)
		for rail_y: float in [RAIL * 0.5 + 4.0, h - RAIL * 0.5, h * 0.55]:
			_box_into(tool, Vector3(mid.x, rail_y, mid.y), rail_size)
		var count: int = maxi(1, int(round(length / BAR_SPACING)))
		for i: int in range(1, count):
			var at: Vector2 = a.lerp(b, float(i) / float(count))
			_cylinder_into(tool, Vector3(at.x, h * 0.5, at.y), BAR_RADIUS, h, 6)
		for end: Vector2 in [a, b]:
			_box_into(tool, Vector3(end.x, h * 0.5, end.y), Vector3(POST, h, POST))
	var mesh: ArrayMesh = tool.commit()
	mesh.surface_set_material(0, theme.pen_bars if theme.pen_bars != null else theme.prop)
	return _placed(mesh, placement, "jail_pen")

## Plain colours for the yard pieces' materials the theme does not have.
const YARD_FALLBACK: Dictionary[StringName, Color] = {
	&"fence_wood": Color(0.45, 0.33, 0.23), &"fence_post": Color(0.36, 0.27, 0.19),
	&"fence_steel": Color(0.1, 0.105, 0.11), &"fence_cap": Color(0.72, 0.69, 0.63),
	&"soil": Color(0.25, 0.19, 0.14), &"hedge": Color(0.2, 0.33, 0.17),
	&"bin": Color(0.16, 0.25, 0.17), &"door": Color(0.2, 0.22, 0.25),
}

## A yard prop (P3-8): plain household things built from boxes, each filling
## its collision box exactly, so what you see is what you hit. The two
## families get different things in the same box (`ArtTheme.yard_models`).
## An unknown kind is the plain stand-in box.
static func _yard(kind: StringName, placement: PropPlacement, theme: ArtTheme) -> Node3D:
	# PT18-8: a kind that is a model path is that model fitted to the box.
	if String(kind).begins_with("res://"):
		return _model(placement, theme, INF, String(kind))
	if kind == &"garden_bin":
		return _garden_bin(placement, theme)
	var size: Vector3 = placement.box.size
	var quarter: bool = absf(sin(deg_to_rad(placement.yaw_deg))) > 0.5
	# Model space: front faces +z, width along x, floor at y 0.
	var w: float = size.z if quarter else size.x
	var d: float = size.x if quarter else size.z
	var h: float = size.y
	var parts: Array[Array] = [] # [material key, centre, size]
	match kind:
		&"picnic_table":
			parts.append([&"fence_wood", Vector3(0.0, h - 4.0, 0.0), Vector3(w, 8.0, d * 0.6)])
			for side: float in [-1.0, 1.0]:
				parts.append([&"fence_wood", Vector3(0.0, 66.0, side * (d * 0.5 - 12.0)),
					Vector3(w * 0.94, 6.0, 24.0)])
			for end: float in [-1.0, 1.0]:
				var x: float = end * (w * 0.5 - 24.0)
				for side: float in [-1.0, 1.0]:
					parts.append([&"fence_post", Vector3(x, (h - 8.0) * 0.5, side * d * 0.2),
						Vector3(9.0, h - 8.0, 9.0)])
				parts.append([&"fence_post", Vector3(x, 60.0, 0.0), Vector3(9.0, 6.0, d - 2.0)])
		&"barbecue":
			parts.append([&"brick", Vector3(0.0, 45.0, 0.0), Vector3(w, 90.0, d)])
			parts.append([&"fence_cap", Vector3(0.0, 93.0, 0.0), Vector3(w, 6.0, d)])
			parts.append([&"fence_steel", Vector3(0.0, 108.0, 0.0), Vector3(w * 0.5, 24.0, d * 0.75)])
			parts.append([&"fence_steel", Vector3(0.0, 119.0, 0.0), Vector3(w * 0.54, 2.0, d * 0.8)])
		&"shed":
			parts.append([&"fence_wood", Vector3(0.0, 100.0, 0.0), Vector3(w - 10.0, 200.0, d - 10.0)])
			parts.append([&"roof", Vector3(0.0, 215.0, 0.0), Vector3(w, 30.0, d)])
			parts.append([&"fence_post", Vector3(0.0, 90.0, d * 0.5 - 4.0), Vector3(84.0, 180.0, 2.0)])
		&"outhouse":
			parts.append([&"brick", Vector3(0.0, 102.0, 0.0), Vector3(w - 8.0, 204.0, d - 8.0)])
			parts.append([&"fence_cap", Vector3(0.0, 217.0, 0.0), Vector3(w, 26.0, d)])
			parts.append([&"door", Vector3(0.0, 96.0, d * 0.5 - 3.0), Vector3(84.0, 192.0, 2.0)])
		&"compost_bin":
			parts.append([&"bin", Vector3(0.0, 55.0, 0.0), Vector3(w - 8.0, 110.0, d - 8.0)])
			parts.append([&"bin", Vector3(0.0, 115.0, 0.0), Vector3(w, 10.0, d)])
		&"planter":
			parts.append([&"fence_wood", Vector3(0.0, 50.0, 0.0), Vector3(w, 100.0, d)])
			parts.append([&"soil", Vector3(0.0, 100.5, 0.0), Vector3(w - 12.0, 1.0, d - 12.0)])
			parts.append([&"hedge", Vector3(0.0, 110.0, 0.0), Vector3(w * 0.62, 20.0, d * 0.62)])
		_:
			return _stand_in(placement, theme)
	var tools: Dictionary[StringName, SurfaceTool] = {}
	var order: Array[StringName] = []
	for part: Array in parts:
		var key: StringName = part[0]
		if not tools.has(key):
			var tool: SurfaceTool = SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = tool
			order.append(key)
		_sized_box_into(tools[key], part[1], part[2])
	var mesh: ArrayMesh = null
	for key: StringName in order:
		mesh = tools[key].commit(mesh) if mesh != null else tools[key].commit()
		mesh.surface_set_material(mesh.get_surface_count() - 1, _yard_material(key, theme))
	return _placed(mesh, placement, String(kind))

## PT20-6: the wheelie bin's share of its yard box (width, depth); its height
## fills the box, so the lid is the 120 top a body can stand on.
const GARDEN_BIN_FILL: Vector2 = Vector2(0.7, 0.75)

## PT20-6: the green garden-waste wheelie bin (the street's bin model in
## `ArtTheme.garden_bin_paint`), standing in the middle of its yard box, front
## to the box's front. The box (its collision) is unchanged: the bin fills
## GARDEN_BIN_FILL of its footprint (a bin stretched to the square box read as
## a skip) and all of its height.
static func _garden_bin(placement: PropPlacement, theme: ArtTheme) -> Node3D:
	var pieces: Array = ModelLod.pieces(ExteriorBuilder.BIN_MODEL)
	var bounds: AABB = ModelLod.bounds(ExteriorBuilder.BIN_MODEL)
	var box: AABB = placement.box
	if pieces.is_empty() or bounds.size.x <= 0.0 or box.size.x <= 0.0:
		return _stand_in(placement, theme)
	var quarter: bool = absf(sin(deg_to_rad(placement.yaw_deg))) > 0.5
	var w: float = box.size.z if quarter else box.size.x
	var d: float = box.size.x if quarter else box.size.z
	var scale: Vector3 = Vector3(w * GARDEN_BIN_FILL.x / bounds.size.x, box.size.y / bounds.size.y,
		d * GARDEN_BIN_FILL.y / bounds.size.z)
	var anchor: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	var root: Node3D = Node3D.new()
	root.name = "garden_bin"
	root.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(placement.yaw_deg)),
		Vector3(box.get_center().x, box.position.y, box.get_center().z))
	for piece: Array in pieces:
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = piece[0]
		view.transform = Transform3D(Basis.from_scale(scale), -anchor * scale) * (piece[1] as Transform3D)
		for s: int in view.mesh.get_surface_count():
			var source: BaseMaterial3D = view.mesh.surface_get_material(s) as BaseMaterial3D
			if source != null and source.albedo_texture != null:
				view.set_surface_override_material(s,
					ExteriorBuilder.paint_material(source, theme.garden_bin_paint, true))
		root.add_child(view)
	return root

## A box whose UVs are its size in units (ShellBuilder's convention), so a
## tiled theme texture (brick, boards, roof tile) shows at its true size.
## PT24-4: bevelled (SoftBox, LOOK L3).
static func _sized_box_into(tool: SurfaceTool, centre: Vector3, size: Vector3) -> void:
	tool.append_from(SoftBox.mesh(size, 1.0), 0, Transform3D(Basis.IDENTITY, centre))

static func _yard_material(key: StringName, theme: ArtTheme) -> Material:
	match key:
		&"brick":
			return theme.wall_outside
		&"roof":
			return theme.roof
	var found: StandardMaterial3D = theme.exterior_materials.get(key, null)
	if found != null:
		return found
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_color = YARD_FALLBACK.get(key, Color(0.6, 0.6, 0.6))
	made.roughness = 0.85
	return made

## A model-space mesh (front +z, centred on x/z, floor at y 0) put at its box.
static func _placed(mesh: ArrayMesh, placement: PropPlacement, label: String) -> Node3D:
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.name = label
	var box: AABB = placement.box
	view.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(placement.yaw_deg)),
		Vector3(box.get_center().x, box.position.y, box.get_center().z))
	return view

## PT24-4: bevelled (SoftBox, LOOK L3), UVs in metres.
static func _box_into(tool: SurfaceTool, centre: Vector3, size: Vector3,
		turn: Basis = Basis.IDENTITY) -> void:
	tool.append_from(SoftBox.mesh(size), 0, Transform3D(turn, centre))

static func _cylinder_into(tool: SurfaceTool, centre: Vector3, radius: float, height: float,
		sides: int, turn: Basis = Basis.IDENTITY) -> void:
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = sides
	cylinder.rings = 1
	tool.append_from(cylinder, 0, Transform3D(turn, centre))

## The highest vertex of the surfaces whose material is named `surface_name`,
## in the root's space; `fallback` when no surface has that name.
static func _surface_top(node: Node, surface_name: String, to_root: Transform3D,
		fallback: float) -> float:
	var best: float = -INF
	var view: MeshInstance3D = node as MeshInstance3D
	if view != null and view.mesh != null:
		for surface: int in view.mesh.get_surface_count():
			var material: Material = view.mesh.surface_get_material(surface)
			if material == null or material.resource_name != surface_name:
				continue
			var points: PackedVector3Array = view.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point: Vector3 in points:
				best = maxf(best, (to_root * point).y)
	for child: Node in node.get_children():
		var spatial: Node3D = child as Node3D
		var inner: float = _surface_top(child, surface_name,
			to_root * (spatial.transform if spatial != null else Transform3D.IDENTITY), -INF)
		best = maxf(best, inner)
	return best if best > -INF else fallback

## The model's bounds in its own root's space, over every mesh under it.
static func _bounds(node: Node, to_root: Transform3D) -> AABB:
	var here: Transform3D = to_root
	var found: AABB = AABB()
	var any: bool = false
	var view: MeshInstance3D = node as MeshInstance3D
	if view != null and view.mesh != null:
		found = here * view.mesh.get_aabb()
		any = true
	for child: Node in node.get_children():
		var child_spatial: Node3D = child as Node3D
		var child_to_root: Transform3D = here * (child_spatial.transform if child_spatial != null else Transform3D.IDENTITY)
		var inner: AABB = _bounds(child, child_to_root)
		if inner.size == Vector3.ZERO and inner.position == Vector3.ZERO:
			continue
		found = inner if not any else found.merge(inner)
		any = true
	return found
