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
static func build(props: Array[PropPlacement], theme: ArtTheme, merge: bool = true,
		ground_y: float = INF) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Furniture"
	var cells: Dictionary[Vector2i, Array] = {}
	var order: Array[Vector2i] = []
	var dressing: Array[PropPlacement] = []
	for placement: PropPlacement in props:
		var piece: Node3D = null
		if is_dressing(placement.model):
			dressing.append(placement)
			continue
		if placement.family != &"":
			piece = _yard(theme.yard_kind(placement.family, placement.model), placement, theme)
		else:
			match placement.model:
				&"safe":
					piece = _safe(placement, theme)
				&"jail_pen":
					piece = _pen(placement, theme)
				_:
					piece = _model(placement, theme, ground_y)
		if piece == null:
			continue
		if not merge or _keeps_own_lods(placement, theme):
			if merge:
				_no_shadow(piece)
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

## PT15-12: the realistic pieces (`res://art/props/polyhaven/`, 0.9-1.6k
## triangles each, their own textures) are NOT merged: a merged square's LOD is
## chosen by the distance to the nearest point of the whole square, so seen from
## the street it drew every piece at full detail. Alone, each piece drops to its
## imported LODs with distance. A draw each, no shadow (indoors, like the dressing).
const OWN_LOD_DIR: String = "res://art/props/polyhaven/"

static func _keeps_own_lods(placement: PropPlacement, theme: ArtTheme) -> bool:
	return String(theme.furniture_models.get(placement.model, "")).begins_with(OWN_LOD_DIR)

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

const DRESSING_KINDS: Array[String] = ["art", "clock", "curtains", "banner", "shelf",
	"rug", "band", "boxes", "basket", "shoes", "fruit", "books"]
## Rug variants: [field, border] colour names. `family` = the family's main / dark.
const RUGS: Array[Array] = [[&"rust", &"cream"], [&"navy", &"linen"], [&"sage", &"cream"],
	[&"ochre", &"rust"], [&"slate", &"linen"], [&"rose", &"plum"]]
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
			_dress(into, placement, theme, ground_y)
		var view: MeshInstance3D = MeshInstance3D.new()
		view.name = "dressing_%d" % i if merge else String(groups[i][0].model)
		view.mesh = into.commit(theme)
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(view)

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
		"banner": _banner(into, w, h, d)
		"shelf": _shelf(into, w, h, d, variant)
		"rug": _rug(into, w, d, variant, floor_lift(box.position.y, ground_y))
		"band": into.box(false, Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d), &"main")
		"boxes": _boxes(into, w, h, d)
		"basket": _basket(into, w, h, d)
		"shoes": _shoes(into, w, d)
		"fruit": _fruit(into, w, h)
		"books": _book_stack(into, w, h, d)

## A framed picture: a frame of four bars, a recessed canvas and an abstract
## design on it (colour fields, stripes, a landscape of blocks, a sun, a grid).
## No copied paintings and no text.
static func _art(into: DressingMesh, w: float, h: float, d: float, variant: int) -> void:
	var f: float = clampf(minf(w, h) * 0.07, 3.0, 7.0)
	var frame: StringName = [&"frame_wood", &"frame_black", &"frame_gold"][variant % 3]
	into.box(false, Vector3(0.0, h - f * 0.5, 0.0), Vector3(w, f, d), frame)
	into.box(false, Vector3(0.0, f * 0.5, 0.0), Vector3(w, f, d), frame)
	for side: float in [-1.0, 1.0]:
		into.box(false, Vector3(side * (w - f) * 0.5, h * 0.5, 0.0), Vector3(f, h - f * 2.0, d), frame)
	var iw: float = w - f * 2.0
	var ih: float = h - f * 2.0
	into.box(false, Vector3(0.0, h * 0.5, -d * 0.25), Vector3(iw, ih, d * 0.5), &"canvas")
	var z: float = 0.4
	var c: Vector3 = Vector3(0.0, h * 0.5, z)
	var flat: float = 0.8
	match variant % 6:
		0: # two colour fields
			into.box(false, c + Vector3(0.0, ih * 0.18, 0.0), Vector3(iw * 0.8, ih * 0.48, flat), &"ochre")
			into.box(false, c + Vector3(0.0, -ih * 0.26, 0.0), Vector3(iw * 0.8, ih * 0.3, flat), &"rust")
		1: # three upright stripes
			var stripes: Array[StringName] = [&"teal", &"mustard", &"navy"]
			for i: int in 3:
				into.box(false, c + Vector3(iw * 0.27 * float(i - 1), 0.0, 0.0),
					Vector3(iw * 0.2, ih * 0.82, flat), stripes[i])
		2: # a landscape: sky, two hills of blocks, a sun
			into.box(false, c + Vector3(0.0, ih * 0.2, 0.0), Vector3(iw, ih * 0.6, flat), &"sky")
			into.box(false, c + Vector3(-iw * 0.2, -ih * 0.3, z), Vector3(iw * 0.6, ih * 0.4, flat), &"hill")
			into.box(false, c + Vector3(iw * 0.22, -ih * 0.22, z * 2.0), Vector3(iw * 0.56, ih * 0.56, flat), &"sage")
			into.prism(false, c + Vector3(iw * 0.28, ih * 0.28, z * 3.0), ih * 0.09, flat, 12, &"mustard")
		3: # one big disc over a dark bar
			into.prism(false, c + Vector3(0.0, ih * 0.08, 0.0), minf(iw, ih) * 0.3, flat, 16, &"rust")
			into.box(false, c + Vector3(0.0, -ih * 0.36, 0.0), Vector3(iw * 0.7, ih * 0.08, flat), &"charcoal")
		4: # level stripes
			var bands: Array[StringName] = [&"sage", &"cream", &"slate", &"rose"]
			for i: int in 4:
				into.box(false, c + Vector3(0.0, ih * (0.3 - 0.2 * float(i)), 0.0),
					Vector3(iw * 0.86, ih * 0.16, flat), bands[i])
		_: # a grid of four squares
			var squares: Array[StringName] = [&"teal", &"ochre", &"rose", &"navy"]
			for i: int in 4:
				var cell: Vector3 = Vector3((float(i % 2) - 0.5) * iw * 0.44, (0.5 - float(i / 2)) * ih * 0.44, 0.0)
				into.box(false, c + cell, Vector3(iw * 0.38, ih * 0.38, flat), squares[i])

## A round wall clock: dark rim, white face, two hands.
static func _clock(into: DressingMesh, w: float, d: float) -> void:
	var r: float = w * 0.5
	var c: Vector3 = Vector3(0.0, r, 0.0)
	into.prism(false, c, r, d, 20, &"charcoal")
	into.prism(false, c + Vector3(0.0, 0.0, d * 0.5), r - 3.0, 1.0, 20, &"white")
	var front: float = d * 0.5 + 1.0
	into.box(false, c + Vector3(0.0, r * 0.25, front), Vector3(2.0, r * 0.5, 0.8), &"charcoal")
	into.box(false, c + Vector3(r * 0.3, 0.0, front + 0.4), Vector3(r * 0.6, 2.0, 0.8), &"charcoal")

## Curtains: a rod with end knobs, a pelmet, and a folded panel hanging each
## side (folds = narrow strips stepped in and out). `w` spans both panels.
static func _curtains(into: DressingMesh, w: float, h: float, d: float, colour: StringName) -> void:
	var rod: StringName = &"frame_gold" if into.family != &"" else &"frame_wood"
	into.box(false, Vector3(0.0, h - 4.0, d * 0.5 - 3.0), Vector3(w + 12.0, 3.0, 3.0), rod)
	for side: float in [-1.0, 1.0]:
		into.box(false, Vector3(side * (w * 0.5 + 7.0), h - 4.0, d * 0.5 - 3.0), Vector3(6.0, 6.0, 6.0), rod)
	into.box(true, Vector3(0.0, h - 14.0, d * 0.5 - 1.0), Vector3(w, 18.0, 4.0), colour)
	var panel: float = minf(60.0, w * 0.22)
	var folds: int = 4
	var strip: float = panel / float(folds)
	for side: float in [-1.0, 1.0]:
		for i: int in folds:
			var x: float = side * (w * 0.5 - panel + strip * (float(i) + 0.5))
			var out: float = 2.5 if i % 2 == 0 else -1.0
			into.box(true, Vector3(x, (h - 8.0) * 0.5 + 2.0, d * 0.5 - 6.0 + out),
				Vector3(strip + 1.0, h - 8.0 - 2.0, 3.0), colour)

## The cash rooms' family banner: a gold rod, a cloth in the family's main
## colour with a dark band, an emblem disc in its second colour, a gold fringe.
static func _banner(into: DressingMesh, w: float, h: float, d: float) -> void:
	into.box(false, Vector3(0.0, h - 2.0, d * 0.5 - 2.0), Vector3(w, 3.0, 3.0), &"frame_gold")
	var cw: float = w * 0.8
	var ch: float = h - 10.0
	into.box(true, Vector3(0.0, 6.0 + ch * 0.5, 0.0), Vector3(cw, ch, 2.0), &"main")
	into.box(true, Vector3(0.0, 6.0 + ch * 0.24, 1.2), Vector3(cw, ch * 0.08, 0.6), &"dark")
	into.prism(false, Vector3(0.0, 6.0 + ch * 0.6, 1.4), cw * 0.24, 0.8, 16, &"second")
	into.prism(false, Vector3(0.0, 6.0 + ch * 0.6, 2.0), cw * 0.12, 0.8, 16, &"dark")
	into.box(false, Vector3(0.0, 3.5, 0.0), Vector3(cw, 5.0, 2.4), &"frame_gold")

## A wall shelf: a board on two brackets, with books, jars or laundry things
## standing on it. The box's bottom is the board's underside.
static func _shelf(into: DressingMesh, w: float, h: float, d: float, what: String) -> void:
	into.box(false, Vector3(0.0, 1.5, 0.0), Vector3(w, 3.0, d), &"shelf")
	for side: float in [-1.0, 1.0]:
		into.box(false, Vector3(side * w * 0.36, -6.0, -d * 0.2), Vector3(2.5, 12.0, d * 0.6), &"charcoal")
	var x: float = -w * 0.5 + 4.0
	var room: float = h - 3.0
	var i: int = 0
	match what:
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
		into.box(true, Vector3(0.0, (span.x + span.y) * 0.5, 0.0),
			Vector3(sizes[i].x, span.y - span.x, sizes[i].y), colours[i])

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

## A short stack of books lying flat.
static func _book_stack(into: DressingMesh, w: float, h: float, d: float) -> void:
	var y: float = 0.0
	for i: int in 3:
		var t: float = h / 3.0
		into.box(false, Vector3(float(i % 2) * 2.0 - 1.0, y + t * 0.5, 0.0),
			Vector3(w - float(i) * 4.0, t - 0.3, d - float(i) * 3.0), BOOK_COLOURS[(i * 2 + 1) % BOOK_COLOURS.size()])
		y += t

## Two surface tools (paint, cloth) taking boxes and prisms in a piece's model
## space, coloured by name through the theme (and the piece's family).
class DressingMesh:
	const TRI_AS_IS: Array[int] = [0, 1, 2]
	const TRI_TURNED: Array[int] = [0, 2, 1]
	var paint: SurfaceTool = SurfaceTool.new()
	var cloth: SurfaceTool = SurfaceTool.new()
	var at: Transform3D = Transform3D.IDENTITY
	var family: StringName = &""
	var _theme: ArtTheme = null
	var _used: Array[bool] = [false, false]

	func _init(theme: ArtTheme) -> void:
		_theme = theme
		paint.begin(Mesh.PRIMITIVE_TRIANGLES)
		cloth.begin(Mesh.PRIMITIVE_TRIANGLES)

	func box(soft: bool, centre: Vector3, size: Vector3, colour: StringName) -> void:
		var half: Vector3 = size * 0.5
		for axis: int in 3:
			for sign: float in [-1.0, 1.0]:
				var u: int = (axis + 1) % 3
				var v: int = (axis + 2) % 3
				var normal: Vector3 = Vector3.ZERO
				normal[axis] = sign
				var corners: Array[Vector3] = []
				for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var p: Vector3 = centre
					p[axis] += sign * half[axis]
					p[u] += corner.x * half[u]
					p[v] += corner.y * half[v]
					corners.append(p)
				_quad(soft, corners, normal, colour)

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

	func _quad(soft: bool, corners: Array[Vector3], normal: Vector3, colour: StringName) -> void:
		_tri(soft, [corners[0], corners[1], corners[2]], normal, colour)
		_tri(soft, [corners[0], corners[2], corners[3]], normal, colour)

	func _tri(soft: bool, points: Array, normal: Vector3, colour: StringName) -> void:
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
static func _model(placement: PropPlacement, theme: ArtTheme, ground_y: float = INF) -> Node3D:
	var made: Node3D = theme.prop_instance(theme.furniture_models.get(placement.model, ""))
	if made == null:
		return _stand_in(placement, theme)
	var bounds: AABB = _bounds(made, Transform3D.IDENTITY)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0 or bounds.size.z <= 0.0:
		return _stand_in(placement, theme)
	var yaw: float = fmod(placement.yaw_deg + theme.furniture_front_yaw, 360.0)
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(yaw))
	var basis: Basis = turn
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
		# A quarter turn swaps which model axis lies along world x.
		var quarter: bool = absf(sin(deg_to_rad(yaw))) > 0.5
		var want: Vector3 = Vector3(box.size.z, box.size.y, box.size.x) if quarter else box.size
		basis = turn * Basis.from_scale(Vector3(want.x / bounds.size.x,
			want.y / maxf(top - bounds.position.y, 0.01), want.z / bounds.size.z))
	if placement.model == &"doormat":
		# PT10-6: a mat's top clear of the floor drawn under it.
		target.y += mat_raise(bounds.size.y, floor_lift(box.position.y, ground_y))
	made.transform = Transform3D(basis, target - basis * anchor)
	made.name = String(placement.model)
	return made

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
static func _safe(placement: PropPlacement, theme: ArtTheme) -> Node3D:
	var size: Vector3 = placement.box.size
	var quarter: bool = absf(sin(deg_to_rad(placement.yaw_deg))) > 0.5
	# Model space: front faces +z, width along x.
	var w: float = size.z if quarter else size.x
	var d: float = size.x if quarter else size.z
	var h: float = size.y
	var body: SurfaceTool = SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim: SurfaceTool = SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plinth: float = 8.0
	var door: float = 3.0
	_box_into(body, Vector3(0.0, plinth * 0.5, -door * 0.5), Vector3(w - 8.0, plinth, d - door - 8.0))
	_box_into(body, Vector3(0.0, plinth + (h - plinth) * 0.5, -door * 0.5),
		Vector3(w, h - plinth, d - door))
	var face_z: float = d * 0.5 - door
	var inset: float = 9.0
	_box_into(body, Vector3(0.0, plinth + (h - plinth) * 0.5, face_z + door * 0.5),
		Vector3(w - inset * 2.0, h - plinth - inset * 2.0, door))
	var front: float = d * 0.5
	# A cylinder's own axis is y; a dial and a hub face +z.
	var facing: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var dial_at: Vector3 = Vector3(-w * 0.12, plinth + (h - plinth) * 0.62, front)
	_cylinder_into(trim, dial_at + Vector3(0.0, 0.0, 2.0), 9.0, 4.0, 12, facing)
	var wheel_at: Vector3 = Vector3(w * 0.16, plinth + (h - plinth) * 0.45, front)
	_cylinder_into(trim, wheel_at + Vector3(0.0, 0.0, 3.0), 4.0, 6.0, 8, facing)
	for spoke: int in 3:
		var angle: float = TAU * float(spoke) / 3.0 + PI * 0.5
		var out: Vector3 = Vector3(cos(angle), sin(angle), 0.0)
		var spoke_basis: Basis = Basis(Vector3.BACK, angle)
		_box_into(trim, wheel_at + out * 8.0 + Vector3(0.0, 0.0, 4.5),
			Vector3(16.0, 2.4, 2.4), spoke_basis)
		_box_into(trim, wheel_at + out * 16.0 + Vector3(0.0, 0.0, 4.5), Vector3(3.6, 3.6, 3.6))
	for hinge: float in [0.28, 0.72]:
		_cylinder_into(trim, Vector3(-w * 0.5 + inset * 0.5, plinth + (h - plinth) * hinge, front - 1.0),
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

## A box whose UVs are its size in units (ShellBuilder's convention), so a
## tiled theme texture (brick, boards, roof tile) shows at its true size.
static func _sized_box_into(tool: SurfaceTool, centre: Vector3, size: Vector3) -> void:
	var half: Vector3 = size * 0.5
	for axis: int in 3:
		for sign: float in [-1.0, 1.0]:
			var u: int = (axis + 1) % 3
			var w: int = (axis + 2) % 3
			var normal: Vector3 = Vector3.ZERO
			normal[axis] = sign
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = centre
				p[axis] += sign * half[axis]
				p[u] += corner.x * half[u]
				p[w] += corner.y * half[w]
				corners.append(p)
			var turning: float = (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal)
			var order: Array[int] = ShellBuilder.QUAD_TURNED if turning > 0.0 else ShellBuilder.QUAD_AS_IS
			for index: int in order:
				tool.set_normal(normal)
				tool.set_uv(ShellBuilder._uv(corners[index], normal))
				tool.add_vertex(corners[index])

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

static func _box_into(tool: SurfaceTool, centre: Vector3, size: Vector3,
		turn: Basis = Basis.IDENTITY) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	tool.append_from(box, 0, Transform3D(turn, centre))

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
