extends SceneTree
## PT15-9: builds the cash bundle, `res://art/models/cash.glb`. Replaces
## `art/blender/build_cash.py` (there is no Blender on the build PC).
##
##   node autobuild/run_tool.mjs build_cash             # build, write, measure
##   node autobuild/run_tool.mjs build_cash -- --measure  # only measure today's file
##   then: headless --import, so the game draws the new mesh
##
## Units are cm, Y up, ORIGIN AT THE BOTTOM CENTRE: CarrySystem rests a
## carriable exactly on the surface it lands on, so a model centred on its own
## middle would bury half of itself in the floor.
##
## The shape: a stack of note slabs with rounded corners, each a little offset
## and turned (slightly uneven, never a splayed deck: from across a room a fanned
## stack reads as cards), a paper band round the middle, and the top two notes
## fanned and lifted a little at ONE end only, so the outline stays a crisp block
## from 10 m. The four material NAMES (NotePale, NoteDeep, Band, Seal) are what
## the theme dresses (`ArtTheme.dress`, `by_source_name`): keep them. Since
## PT17-2 the note sides are on NotePale too (the textured atlas, see FACE_V), so
## no surface carries NoteDeep; the theme still maps it.

const OUT: String = "res://art/models/cash.glb"
## Footprint of a note slab (x across the carrier's body, z the short side).
const NOTE_W: float = 43.0
const NOTE_D: float = 23.2
## Rounded corners: radius and segments per corner.
const CORNER_R: float = 1.6
const CORNER_SEG: int = 2
## The stack: slabs of notes under the band.
const SLABS: int = 6
const SLAB_T: float = 2.5
## The loose top notes, fanned at the -x end.
const TOP_NOTES: int = 2
const TOP_T: float = 0.55
## Fan (about y) and lift (about z) of each top note past the band, degrees.
const TOP_FAN: Array[float] = [3.0, 6.0]
const TOP_LIFT: Array[float] = [1.5, 3.5]
## Uneven stack: largest offset (x, z) and turn of a slab.
const JITTER_X: float = 0.9
const JITTER_Z: float = 0.5
const JITTER_TURN: float = 1.4
## The band: width along x, paper thickness, clearance over the notes.
const BAND_W: float = 10.5
const BAND_T: float = 0.35
const BAND_GAP: float = 0.15
## Bevel on the band's two top edges.
const BAND_BEVEL: float = 0.6
const SEAL: Vector3 = Vector3(3.4, 3.4, 0.45)
const SEED: int = 1509
## PT17-2 texture layout. The note texture (art/textures/cash/note.png, 512x320)
## is an atlas: the face in v 0..FACE_V, the side strip under it, one slab thick
## and once round the outline (so face and sides are one material: two draws a
## bundle, as before). The band texture (band.png, 256x64) runs along the strap,
## BAND_TILE cm per repeat, its printed amount centred on the top; its right end
## holds the round stamp the seal box shows.
const FACE_V: float = 256.0 / 320.0
const STRIP_V0: float = 256.5 / 320.0
const STRIP_V1: float = 319.5 / 320.0
const BAND_TILE: float = BAND_W * 4.0
const BAND_U_TOP: float = 0.375
const STAMP_UV: Rect2 = Rect2(0.875 - 0.1016, 0.5 - 0.406, 0.2031, 0.8125)
const TAN_UV: Vector2 = Vector2(0.72, 0.5)

var _surfaces: Dictionary[String, SurfaceTool] = {}
var _tris: Dictionary[String, int] = {}

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	print("before    %s" % _describe(_measure_imported()))
	if not args.has("--measure"):
		var code: int = _build()
		if code != 0:
			quit(code)
			return
		print("after     %s" % _describe(_measure_file()))
	quit(0)

# ---------------------------------------------------------------- build

func _build() -> int:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var plain: PackedVector2Array = _outline(0.0)
	var bent: PackedVector2Array = _outline(BAND_W * 0.5)
	var y: float = 0.0
	var reach_z: float = NOTE_D * 0.5
	for i: int in SLABS:
		var shift: Vector3 = Vector3(rng.randf_range(-JITTER_X, JITTER_X), 0.0, rng.randf_range(-JITTER_Z, JITTER_Z))
		if i == 0:
			shift = Vector3.ZERO  # the bottom note sits square on the floor
		var turn: float = deg_to_rad(rng.randf_range(-JITTER_TURN, JITTER_TURN)) if i > 0 else 0.0
		var place: Transform3D = Transform3D(Basis(Vector3.UP, turn), shift + Vector3(0.0, y, 0.0))
		_slab(plain, SLAB_T, place, 0.0, 0.0, "NotePale", i == 0)
		reach_z = maxf(reach_z, _reach_z(place))
		y += SLAB_T
	for j: int in TOP_NOTES:
		var shift_top: Vector3 = Vector3(rng.randf_range(-0.4, 0.4), y, rng.randf_range(-0.3, 0.3))
		var place_top: Transform3D = Transform3D(Basis.IDENTITY, shift_top)
		# No bottom cap: it lies on the stack, and the lifted end shows at most a
		# sliver from below (the approach view's triangle budget, PT15-9).
		_slab(bent, TOP_T, place_top, deg_to_rad(TOP_FAN[j]), deg_to_rad(TOP_LIFT[j]), "NotePale", false)
		reach_z = maxf(reach_z, _reach_z(place_top))
		y += TOP_T
	var band_top: float = y + BAND_GAP
	var half_in: float = reach_z + BAND_GAP
	_band(band_top, half_in)
	# The seal: a small warm square on the band's front, half way up.
	var seal_at: Vector3 = Vector3(0.0, band_top * 0.55, -(half_in + BAND_T + SEAL.z * 0.5))
	_box(seal_at, SEAL, "Seal")

	var mesh: ArrayMesh = ArrayMesh.new()
	var colours: Dictionary[String, Color] = {
		"NotePale": Color(0.70, 0.74, 0.66), "NoteDeep": Color(0.55, 0.60, 0.52),
		"Band": Color(0.80, 0.68, 0.50), "Seal": Color(0.80, 0.68, 0.50),
	}
	for name: String in ["NotePale", "NoteDeep", "Band", "Seal"]:
		if not _surfaces.has(name):
			continue
		var tool: SurfaceTool = _surfaces[name]
		tool.index()
		tool.commit(mesh)
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.resource_name = name
		material.albedo_color = colours[name]
		material.roughness = 0.55
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
		mesh.surface_set_name(mesh.get_surface_count() - 1, name)
	var root: Node3D = Node3D.new()
	root.name = "cash"
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = "bundle"
	view.mesh = mesh
	root.add_child(view)
	view.owner = root
	var writer: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var failed: int = writer.append_from_scene(root, state)
	if failed == OK:
		failed = writer.write_to_filesystem(state, ProjectSettings.globalize_path(OUT))
	root.free()
	if failed != OK:
		print("FAIL cannot write %s (error %d)" % [OUT, failed])
		return 1
	var parts: PackedStringArray = PackedStringArray()
	for name: String in _tris:
		parts.append("%s %d" % [name, _tris[name]])
	print("built     %s" % ", ".join(parts))
	print("wrote     %s" % OUT)
	return 0

## The note outline in x/z, counter-clockwise seen from above, rounded corners.
## `bend_x` > 0 adds a point on each long edge at x = -bend_x, where a top note
## starts to fan (the band's edge).
func _outline(bend_x: float) -> PackedVector2Array:
	var hx: float = NOTE_W * 0.5 - CORNER_R
	var hz: float = NOTE_D * 0.5 - CORNER_R
	var centres: Array[Vector2] = [Vector2(hx, hz), Vector2(-hx, hz), Vector2(-hx, -hz), Vector2(hx, -hz)]
	var points: PackedVector2Array = PackedVector2Array()
	for c: int in 4:
		var start: float = PI * 0.5 * c
		if c == 1 and bend_x > 0.0:
			points.append(Vector2(-bend_x, NOTE_D * 0.5))
		if c == 3 and bend_x > 0.0:
			points.append(Vector2(-bend_x, -NOTE_D * 0.5))
		for s: int in CORNER_SEG + 1:
			var a: float = start + PI * 0.5 * float(s) / float(CORNER_SEG)
			points.append(centres[c] + Vector2(cos(a), sin(a)) * CORNER_R)
	return points

## Where a slab placed at `place` reaches in z under the band (|x| <= band half).
func _reach_z(place: Transform3D) -> float:
	var most: float = 0.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			most = maxf(most, absf((place * Vector3(sx * BAND_W * 0.5, 0.0, sz * NOTE_D * 0.5)).z))
	return most

## One slab: outline extruded by `thick`, placed. Past x = -BAND_W/2 its points
## turn by `fan` about y and `lift` about z, pivoting on the band's edge.
func _slab(outline: PackedVector2Array, thick: float, place: Transform3D, fan: float, lift: float,
		material: String, bottom: bool) -> void:
	var tool: SurfaceTool = _tool(material)
	var pivot: Vector3 = Vector3(-BAND_W * 0.5, 0.0, 0.0)
	var bend: Basis = Basis(Vector3.UP, -fan) * Basis(Vector3.BACK, -lift)
	var n: int = outline.size()
	# Distance round the outline to each point, for the side strip's u.
	var round_at: PackedFloat32Array = PackedFloat32Array([0.0])
	for i: int in n:
		round_at.append(round_at[i] + outline[i].distance_to(outline[(i + 1) % n]))
	var perimeter: float = round_at[n]
	var face_uv: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in outline:
		# Seen from the front (-z), looking down: +z is up the picture, -x right.
		face_uv.append(Vector2((NOTE_W * 0.5 - p.x) / NOTE_W, (NOTE_D * 0.5 - p.y) / NOTE_D * FACE_V))
	var strip_top: float = STRIP_V0 + (STRIP_V1 - STRIP_V0) * minf(thick / SLAB_T, 1.0)
	var lows: PackedVector3Array = PackedVector3Array()
	var highs: PackedVector3Array = PackedVector3Array()
	var turned: Array[Basis] = []
	for p: Vector2 in outline:
		var b: Basis = Basis.IDENTITY
		if p.x < pivot.x - 0.01 and (fan != 0.0 or lift != 0.0):
			b = bend
		var low: Vector3 = pivot + b * (Vector3(p.x, 0.0, p.y) - pivot)
		var high: Vector3 = pivot + b * (Vector3(p.x, thick, p.y) - pivot)
		lows.append(place * low)
		highs.append(place * high)
		turned.append(place.basis * b)
	# Side walls, smooth round the outline: each point's normal is the
	# outward perpendicular of its neighbours.
	for i: int in n:
		var k: int = (i + 1) % n
		var ni: Vector3 = _side_normal(outline, i, turned[i])
		var nk: Vector3 = _side_normal(outline, k, turned[k])
		var ui: float = round_at[i] / perimeter
		var uk: float = round_at[i + 1] / perimeter
		_tri(tool, [lows[i], highs[k], highs[i]], [ni, nk, ni],
			[Vector2(ui, STRIP_V0), Vector2(uk, strip_top), Vector2(ui, strip_top)])
		_tri(tool, [lows[i], lows[k], highs[k]], [ni, nk, nk],
			[Vector2(ui, STRIP_V0), Vector2(uk, STRIP_V0), Vector2(uk, strip_top)])
	# Caps: a fan (the outline is convex). On a bent note the fan starts at a
	# point ON the fold (x = -BAND_W/2), so no triangle spans the fold: one from
	# a flat corner to the lifted end rose over the band (PT17-2's close-up).
	var o: int = 0
	if fan != 0.0 or lift != 0.0:
		for i: int in n:
			if absf(outline[i].x - pivot.x) < 0.001:
				o = i
				break
	var up_o: Vector3 = (turned[o] * Vector3.UP).normalized()
	for j: int in range(1, n - 1):
		var a: int = (o + j) % n
		var b: int = (o + j + 1) % n
		var up_a: Vector3 = (turned[a] * Vector3.UP).normalized()
		var up_b: Vector3 = (turned[b] * Vector3.UP).normalized()
		_tri(tool, [highs[o], highs[b], highs[a]], [up_o, up_b, up_a], [face_uv[o], face_uv[b], face_uv[a]])
		if bottom:
			_tri(tool, [lows[o], lows[a], lows[b]], [-up_o, -up_a, -up_b], [face_uv[o], face_uv[a], face_uv[b]])

func _side_normal(outline: PackedVector2Array, i: int, b: Basis) -> Vector3:
	var n: int = outline.size()
	var along: Vector2 = outline[(i + 1) % n] - outline[(i - 1 + n) % n]
	var out: Vector3 = Vector3(along.y, 0.0, -along.x).normalized()
	return (b * out).normalized()

## The paper band: a strip BAND_W wide over the top and down the front and back
## to the floor (it does not go under: the bundle's base stays at y = 0).
## Cross-section in y/z, its top edges bevelled.
func _band(top: float, half_in: float) -> void:
	var tool: SurfaceTool = _tool("Band")
	var zo: float = half_in + BAND_T
	var yo: float = top + BAND_T
	var bv: float = BAND_BEVEL
	# Outer and inner section, front (-z) bottom round to back (+z) bottom.
	var outer: Array[Vector2] = [Vector2(-zo, 0.0), Vector2(-zo, yo - bv), Vector2(-zo + bv, yo),
		Vector2(zo - bv, yo), Vector2(zo, yo - bv), Vector2(zo, 0.0)]
	var hx: float = BAND_W * 0.5
	# Distance along the strap from its front foot; u is centred on the top.
	var along_at: PackedFloat32Array = PackedFloat32Array([0.0])
	for i: int in outer.size() - 1:
		along_at.append(along_at[i] + outer[i].distance_to(outer[i + 1]))
	var middle: float = along_at[outer.size() - 1] * 0.5
	for i: int in outer.size() - 1:
		var a: Vector2 = outer[i]
		var b: Vector2 = outer[i + 1]
		var along: Vector2 = b - a
		var out: Vector3 = Vector3(0.0, -along.x, along.y).normalized()
		# Facing out: (y, z) perpendicular pointing away from the notes.
		if out.dot(Vector3(0.0, (a.y + b.y) * 0.5 - top * 0.5, (a.x + b.x) * 0.5)) < 0.0:
			out = -out
		var p0: Vector3 = Vector3(-hx, a.y, a.x)
		var p1: Vector3 = Vector3(hx, a.y, a.x)
		var p2: Vector3 = Vector3(hx, b.y, b.x)
		var p3: Vector3 = Vector3(-hx, b.y, b.x)
		# Only the outer face: the cut edges are 0.35 thick, never seen at play
		# distances, and cost the approach view its triangle budget (PT15-9).
		var ua: float = BAND_U_TOP + (along_at[i] - middle) / BAND_TILE
		var ub: float = BAND_U_TOP + (along_at[i + 1] - middle) / BAND_TILE
		# v = 1 at -x: the print's top edge at +x, so the lettering reads (turned
		# a quarter) rather than mirrored, seen from the front.
		_quad(tool, p0, p1, p2, p3, out, [Vector2(ua, 1.0), Vector2(ua, 0.0), Vector2(ub, 0.0), Vector2(ub, 1.0)])

## A box without its back face (it sits on the band), for the seal.
func _box(centre: Vector3, size: Vector3, material: String) -> void:
	var tool: SurfaceTool = _tool(material)
	var h: Vector3 = size * 0.5
	var c: Vector3 = centre
	# Front (-z), top, bottom, left, right.
	# The front shows the stamp (seen from -z: -x is right, +y up); the rims are
	# plain tan.
	var s: Rect2 = STAMP_UV
	_quad(tool, c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z), Vector3.FORWARD,
		[s.end, Vector2(s.position.x, s.end.y), s.position, Vector2(s.end.x, s.position.y)])
	var tan: Array[Vector2] = [TAN_UV, TAN_UV, TAN_UV, TAN_UV]
	_quad(tool, c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z), Vector3.UP, tan)
	_quad(tool, c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(-h.x, -h.y, -h.z), Vector3.DOWN, tan)
	_quad(tool, c + Vector3(-h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, -h.z), c + Vector3(-h.x, h.y, -h.z), c + Vector3(-h.x, h.y, h.z), Vector3.LEFT, tan)
	_quad(tool, c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(h.x, h.y, -h.z), Vector3.RIGHT, tan)

func _tool(material: String) -> SurfaceTool:
	if not _surfaces.has(material):
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[material] = tool
		_tris[material] = 0
	return _surfaces[material]

## One quad, wound so its face points along `normal` whatever order it came in.
func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3,
		uv: Array[Vector2]) -> void:
	_tri(tool, [a, b, c], [normal, normal, normal], [uv[0], uv[1], uv[2]])
	_tri(tool, [a, c, d], [normal, normal, normal], [uv[0], uv[2], uv[3]])

## One triangle. Godot's front face is clockwise seen from the front; the
## winding is fixed here from the normals, so callers need not get it right.
func _tri(tool: SurfaceTool, at: Array[Vector3], normals: Array[Vector3], uvs: Array[Vector2]) -> void:
	var face: Vector3 = (at[1] - at[0]).cross(at[2] - at[0])
	var want: Vector3 = normals[0] + normals[1] + normals[2]
	var order: Array[int] = [0, 1, 2]
	# Godot's ArrayMesh front face is CLOCKWISE seen from the front (the glTF
	# writer flips it to glTF's counter-clockwise), so the plain cross product
	# must point AWAY from the normal.
	if face.dot(want) > 0.0:
		order = [0, 2, 1]
	for i: int in order:
		tool.set_normal(normals[i])
		tool.set_uv(uvs[i])
		tool.add_vertex(at[i])
	for name: String in _surfaces:
		if _surfaces[name] == tool:
			_tris[name] += 1

# ---------------------------------------------------------------- measure

func _measure_imported() -> Array:
	if not ResourceLoader.exists(OUT):
		return []
	var scene: PackedScene = load(OUT) as PackedScene
	if scene == null:
		return []
	var node: Node = scene.instantiate()
	var result: Array = _measure_tree(node)
	node.free()
	return result

func _measure_file() -> Array:
	var reader: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if reader.append_from_file(ProjectSettings.globalize_path(OUT), state) != OK:
		return []
	var node: Node = reader.generate_scene(state)
	var result: Array = _measure_tree(node)
	node.free()
	return result

## [aabb, triangles, surface names]
func _measure_tree(root: Node) -> Array:
	var box: AABB = AABB()
	var first: bool = true
	var tris: int = 0
	var names: PackedStringArray = PackedStringArray()
	for found: Node in root.find_children("*", "", true, false):
		var mesh: Mesh = null
		var at: Transform3D = Transform3D.IDENTITY
		var walk: Node = found
		while walk != null and walk != root:
			if walk is Node3D:
				at = (walk as Node3D).transform * at
			walk = walk.get_parent()
		if found is MeshInstance3D:
			mesh = (found as MeshInstance3D).mesh
		elif found is ImporterMeshInstance3D:
			var im: ImporterMesh = (found as ImporterMeshInstance3D).mesh
			mesh = im.get_mesh() if im != null else null
		if mesh == null:
			continue
		var b: AABB = at * mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
		for s: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			tris += (idx.size() if idx.size() > 0 else verts.size()) / 3
			var mat: Material = mesh.surface_get_material(s)
			names.append(mat.resource_name if mat != null else "?")
	return [box, tris, names]

func _describe(m: Array) -> String:
	if m.is_empty():
		return "(none)"
	var box: AABB = m[0]
	return "%.1f x %.1f x %.1f cm (x y z), from (%.1f, %.1f, %.1f), %d triangles, surfaces %s" % [
		box.size.x, box.size.y, box.size.z, box.position.x, box.position.y, box.position.z, m[1], ", ".join(m[2])]
