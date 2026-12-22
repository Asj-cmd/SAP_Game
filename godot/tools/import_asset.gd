extends SceneTree
## The asset import pipeline's one step inside Godot (P1-6): turns a downloaded
## static model into a game-ready `.glb` under `res://art/`.
##
##   node autobuild/import_asset.mjs <source .glb/.gltf/.fbx> --out=res://art/props/<name>.glb [...]
##   godot --headless --path godot --script res://tools/import_asset.gd -- --src=<abs path> --out=...
##
## What it does, in order (godot/art/README.md has the whole pipeline):
##  1. Reads the source at RUNTIME (GLTFDocument, or FBXDocument for .fbx), so it
##     never has to be inside the project or imported by the editor first.
##  2. Drops everything that is not a static mesh: cameras, lights, animation,
##     physics bodies, collision shapes and `-col`/`-colonly` hint nodes. ART
##     NEVER CARRIES COLLISION (WORLD_AUTHORING §6). A skinned mesh is refused:
##     characters have their own path (autobuild/figure_bake.mjs).
##  3. Bakes every node transform, an optional yaw, and the scale to world units
##     into the vertices: 1 unit = 1 cm, so a metre-authored asset is ×100.
##     `--units=auto` decides from the size (anything under 20 units on its
##     longest side cannot be a centimetre prop) and SAYS what it decided.
##     `--height=N` instead scales uniformly to an exact height (a table to the
##     120 threshold, STYLE §3.1); `--fit=x,y,z` scales each axis to fit a
##     blockout box exactly.
##  4. Moves the pivot: `base` (default) = feet at the origin, centred on x/z,
##     so a prop placed at a floor point stands on it; `centre`; `keep`.
##  5. Merges every mesh into ONE mesh, one surface per source material name
##     (a surface is a draw call; STYLE "Rules that follow from the renderer").
##  6. Optionally decimates to `--max-tris=N` with the engine's own simplifier
##     (the LODs ImporterMesh generates), taking the first level that fits.
##  7. Replaces materials with plain placeholders that keep only a NAME and
##     the base colour; textures are dropped (UVs are kept, so a theme material
##     may carry a tiled texture). `--material=` renames them to the theme's
##     generic names (wood, fabric, steel ...). In game, ArtTheme.prop_instance /
##     dress maps the name to a theme material (`by_source_name`) or the role
##     default, so a pack's own look never ships (STYLE §3.3).
##  8. Checks the result against the per-asset budget for its `--role`
##     (prop / hero / cash, STYLE "Per asset") and prints a report plus a draft
##     ASSETS.md row. Exit 1 on a missing source, a refused mesh or a blown
##     budget, so a script can trust it.
##
## Flags: --src= --out= --units=auto|m|cm|<factor> --height= --fit=x,y,z
##        --yaw=<deg> --pivot=base|centre|keep --role=prop|hero|cash|street
##        --max-tris=N --material=name|src:name,... --dry (report only, write nothing)
##        --colormap=<png, relative to the source's folder> [--colormap-report]
##        --round=<node name prefix> --keep-textures[=diff] (PT15-12: the source's own
##        colour + normal maps, 1k max, instead of a theme material)
##        --atlas (PT18-7) --lift=SPLIT,BELOW,ABOVE (PT18-8)
##        PT19-1: --list[=dir] (print the mesh nodes; dir: write the colour maps)
##        --node=a|b --skip-node=c|d (keep / drop nodes whose path contains a name)
##        PT22-1: --part-side=nx,nz,d (keep connected parts whose centre has x*nx+z*nz >= d)
##        --thin=<material>:<n>[:<max tris>][|...] (keep 1 of every n such nodes)
##        --paint=u0,v0,u1,v1[,#rrggbb][,material][;...] (paint out a logo or text)
##        --box-slack=<fraction> (decimation's part-loss check, default 0.02)
##        --scissor=<material>[:<brightness>][|...] (cut out; with a brightness, the alpha
##        is built from the colour map first) --recolour=#from,#top,#bottom,tolerance
##        PT21-1: --blit=u0,v0,u1,v1,<png>,<axes>[,<glow>] (a new picture on a screen)
##
## PT9-6: Kenney's newer kits (car kit, city kits) paint a whole model with ONE
## material whose texture is a palette of colour swatches (`colormap.png`).
## Dropping the texture would leave a car one flat colour, so `--colormap=`
## splits the surface by the swatch under each triangle: each triangle goes to a
## surface named `cm_<row>_<column>` (4 rows x 16 columns of 32 px), which
## `--material=cm_1_14:car_paint,*:car_trim` then renames and merges as usual.
## The swatch colour is also baked into the vertex colour, so a theme material
## with vertex colour on can keep small details (lamps, grilles) apart; the
## texture itself is still dropped. `--colormap-report` prints the swatches a
## model uses, to choose the renames. `--round=wheel` keeps the nodes whose
## name starts with "wheel" round under a non-uniform `--fit`: they are scaled
## by the height factor about their own centre, and only their centre moves
## with the fit.

const MAX_CM_PROP_SIDE: float = 20.0
const METRE: float = 100.0
## Triangles: [typical, hard limit], and the most materials (surfaces) allowed.
## "street" (PT9-6): parked cars and street furniture, which ExteriorBuilder
## merges into the street's own few surfaces at run time, so their own surface
## count costs no draw calls.
const BUDGETS: Dictionary[String, Array] = {
	"prop": [2000, 6000, 2],
	"hero": [6000, 6000, 2],
	"cash": [500, 500, 1],
	"street": [3000, 6000, 4],
}
const SWATCH_ROWS: int = 4
const SWATCH_COLUMNS: int = 16
const COLLISION_SUFFIXES: Array[String] = ["-col", "-colonly", "-convcol", "-convcolonly", "_col", "_colonly"]

var _opts: Dictionary[String, String] = {}
var _notes: PackedStringArray = PackedStringArray()
var _dropped: Dictionary[String, int] = {}
var _renames: Dictionary[String, String] = {}
var _colormap: Image = null
var _round_prefix: String = ""
var _turn: Basis = Basis.IDENTITY
## Swatch cell -> [triangles, colour sum, node names] for --colormap-report.
var _swatch_use: Dictionary[String, Array] = {}

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var eq: int = arg.find("=")
			if eq < 0:
				_opts[arg.substr(2)] = "true"
			else:
				_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	quit(_run())

func _run() -> int:
	var src: String = _opts.get("src", "")
	var out: String = _opts.get("out", "")
	var role: String = _opts.get("role", "prop")
	if src == "" or (out == "" and not _opts.has("dry")):
		print("usage: --src=<file> --out=res://art/<dir>/<name>.glb [--units= --height= --fit= --yaw= --pivot= --role= --max-tris= --dry]")
		return 2
	if not BUDGETS.has(role):
		print("FAIL unknown --role=%s (prop, hero, cash)" % role)
		return 2
	if not FileAccess.file_exists(src):
		print("FAIL no such file: %s" % src)
		return 1

	# 1. Read.
	var fbx: bool = src.get_extension().to_lower() == "fbx"
	var reader: GLTFDocument = FBXDocument.new() if fbx else GLTFDocument.new()
	var state: GLTFState = FBXState.new() if fbx else GLTFState.new()
	var failed: Error = reader.append_from_file(src, state)
	if failed != OK:
		print("FAIL cannot read %s (error %d)" % [src, failed])
		return 1
	var scene: Node = reader.generate_scene(state)
	if scene == null:
		print("FAIL %s has no scene" % src)
		return 1

	# 2. Collect static meshes, refuse skins, count what is dropped.
	var pieces: Array[Array] = []  # [Mesh, Transform3D, node name, node path]
	if not _collect(scene, Transform3D.IDENTITY, pieces, ""):
		scene.free()
		return 1
	scene.free()
	if _opts.has("list"):
		_list(pieces)
	pieces = _filter_nodes(pieces)
	if _opts.has("part-side"):
		pieces = _part_side(pieces)
	if pieces.is_empty():
		print("FAIL %s has no mesh%s" % [src, " left after --node/--skip-node" if _opts.has("node") or _opts.has("skip-node") else ""])
		return 1
	var source_tris: int = 0
	var source_surfaces: int = 0
	for piece: Array in pieces:
		var mesh: Mesh = piece[0]
		source_surfaces += mesh.get_surface_count()
		source_tris += _mesh_tris(mesh)

	_renames = _material_renames()
	if _opts.has("colormap"):
		var path: String = _opts["colormap"]
		if path.is_relative_path():
			path = src.get_base_dir().path_join(path)
		_colormap = Image.load_from_file(path)
		if _colormap == null or _colormap.is_empty():
			print("FAIL cannot read --colormap %s" % path)
			return 1
		_notes.append("split by colormap swatch (%s)" % _opts["colormap"])
	_round_prefix = _opts.get("round", "")

	# 3. Orientation first, then the scale measured from the oriented size.
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(float(_opts.get("yaw", "0"))))
	_turn = turn
	var raw: Dictionary[String, Array] = _merge(pieces, turn)
	var raw_box: AABB = _bounds(raw)
	var scale: Vector3 = _scale_for(raw_box)
	if scale == Vector3.ZERO:
		return 1
	_swatch_use.clear()
	var groups: Dictionary[String, Array] = _merge(pieces, Basis.from_scale(scale) * turn)
	var box: AABB = _bounds(groups)
	if _opts.has("colormap-report"):
		var cells: Array[String] = []
		for cell: String in _swatch_use:
			cells.append(cell)
		cells.sort_custom(func(a: String, b: String) -> bool: return _swatch_use[a][0] > _swatch_use[b][0])
		for cell: String in cells:
			var use: Array = _swatch_use[cell]
			var mean: Color = (use[1] as Color) / float(use[0])
			print("swatch    %s  %4d tris  #%s  mean height %.0f (model %.0f..%.0f)  %s" % [cell, use[0],
				mean.to_html(false), float(use[3]) / float(use[0]), box.position.y, box.end.y, use[2]])

	# 4. Pivot.
	var pivot: String = _opts.get("pivot", "base")
	var shift: Vector3 = Vector3.ZERO
	match pivot:
		"base":
			shift = Vector3(box.get_center().x, box.position.y, box.get_center().z)
		"centre", "center":
			shift = box.get_center()
		"keep":
			pass
		_:
			print("FAIL unknown --pivot=%s (base, centre, keep)" % pivot)
			return 2
	for key: String in groups:
		var arrays: Array = groups[key][1]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i: int in verts.size():
			verts[i] -= shift
		arrays[Mesh.ARRAY_VERTEX] = verts
	box.position -= shift

	# 4b. PT18-8 --lift=SPLIT,BELOW,ABOVE (cm): every point at or under height
	# SPLIT is raised by BELOW times its height, the rest stays SPLIT * BELOW up
	# plus ABOVE times what is over SPLIT. A bed whose mattress must meet the
	# house's 120 jump-on top keeps a headboard of its own proportions.
	if _opts.has("lift"):
		var lift: PackedStringArray = String(_opts["lift"]).split(",")
		if lift.size() != 3:
			print("FAIL --lift=SPLIT,BELOW,ABOVE")
			return 2
		var split: float = float(lift[0])
		var below: float = float(lift[1])
		var above: float = float(lift[2])
		for key: String in groups:
			_lift(groups[key][1], split, below, above)
		_notes.append("lifted: under %s x%s, over it x%s" % [lift[0], lift[1], lift[2]])

	# 5 + 6. One mesh; decimate if asked.
	var final_mesh: ArrayMesh = _build(groups, int(_opts.get("max-tris", "0")))
	var tris: int = _mesh_tris(final_mesh)
	# PT18-7: the size reported (and checked below) is the mesh as written,
	# after any decimation, not the merged source.
	box = final_mesh.get_aabb()

	# 8. Budget.
	var budget: Array = BUDGETS[role]
	var verdict: String = "ok"
	var exit_code: int = 0
	if tris > int(budget[1]) or final_mesh.get_surface_count() > int(budget[2]):
		verdict = "OVER BUDGET (role %s: <= %d triangles, <= %d materials)" % [role, budget[1], budget[2]]
		exit_code = 1
	elif tris > int(budget[0]):
		verdict = "heavy (over the %d typical for a %s; allowed up to %d)" % [budget[0], role, budget[1]]

	print("source    %s" % src)
	print("read      %d mesh node(s), %d surface(s), %d triangles%s" % [pieces.size(), source_surfaces, source_tris,
		"" if _dropped.is_empty() else "; dropped %s" % _describe_dropped()])
	for note: String in _notes:
		print("step      %s" % note)
	print("size      %.1f x %.1f x %.1f cm (w x h x d), pivot %s" % [box.size.x, box.size.y, box.size.z, pivot])
	print("result    1 mesh, %d surface(s) %s, %d triangles" % [final_mesh.get_surface_count(), _surface_names(final_mesh), tris])
	print("budget    %s" % verdict)
	if box.size.y > 400.0 or maxf(box.size.x, maxf(box.size.y, box.size.z)) < 2.0:
		print("WARNING   %.0f cm tall is not a household object; check --units" % box.size.y)

	if _opts.has("dry"):
		print("dry run: nothing written")
		return exit_code
	if exit_code != 0:
		print("FAIL not written: over budget (try --max-tris=%d)" % budget[0])
		return exit_code

	# 7. Write.
	var root: Node3D = Node3D.new()
	root.name = out.get_file().get_basename()
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = root.name
	view.mesh = final_mesh
	root.add_child(view)
	view.owner = root
	var writer: GLTFDocument = GLTFDocument.new()
	var out_state: GLTFState = GLTFState.new()
	failed = writer.append_from_scene(root, out_state)
	if failed == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
		failed = writer.write_to_filesystem(out_state, ProjectSettings.globalize_path(out))
	root.free()
	if failed != OK:
		print("FAIL cannot write %s (error %d)" % [out, failed])
		return 1
	print("wrote     %s" % out)
	print("ASSETS.md | %s | %s | %s | %s | Yes, by tools/import_asset.gd: %s | `godot/%s` |" % [
		out.get_file().get_basename(), _opts.get("url", "<source URL>"), _opts.get("licence", "<licence>"),
		Time.get_date_string_from_system(), _modified_summary(box, tris, source_tris), out.trim_prefix("res://")])
	return 0

## Walks the generated scene; appends [mesh, transform-to-root] per mesh node.
## False (and a FAIL line) on anything that must not be imported as a prop.
func _collect(node: Node, above: Transform3D, into: Array[Array], above_path: String) -> bool:
	var here: Transform3D = above
	var spatial: Node3D = node as Node3D
	if spatial != null:
		here = above * spatial.transform
	var path: String = String(node.name) if above_path == "" else "%s/%s" % [above_path, node.name]
	var lower: String = String(node.name).to_lower()
	for suffix: String in COLLISION_SUFFIXES:
		if lower.ends_with(suffix):
			_drop("collision hint")
			return true
	if node is CollisionObject3D or node is CollisionShape3D:
		_drop("collision")
		return true
	if node is Camera3D:
		_drop("camera")
		return true
	if node is Light3D:
		_drop("light")
		return true
	if node is AnimationPlayer:
		_drop("animation")
		return true
	if node is Skeleton3D:
		print("FAIL skinned model (Skeleton3D '%s'): characters go through autobuild/figure_bake.mjs, not this" % node.name)
		return false
	var mesh: Mesh = null
	if node is MeshInstance3D:
		var shown: MeshInstance3D = node as MeshInstance3D
		if shown.skin != null:
			print("FAIL skinned mesh '%s': characters go through autobuild/figure_bake.mjs" % node.name)
			return false
		mesh = shown.mesh
	elif node is ImporterMeshInstance3D:
		var raw: ImporterMeshInstance3D = node as ImporterMeshInstance3D
		if raw.skin != null:
			print("FAIL skinned mesh '%s': characters go through autobuild/figure_bake.mjs" % node.name)
			return false
		if raw.mesh != null:
			mesh = raw.mesh.get_mesh()
	if mesh != null:
		into.append([mesh, here, String(node.name), path])
	for child: Node in node.get_children():
		if not _collect(child, here, into, path):
			return false
	return true

## PT19-1 `--list`: every mesh node's path, triangles, world-space box (source
## units, node transforms applied) and materials with their texture sizes, to
## pick `--node` / `--skip-node` names and `--paint` areas.
func _list(pieces: Array[Array]) -> void:
	for piece: Array in pieces:
		var mesh: Mesh = piece[0]
		var placed: Transform3D = piece[1]
		var box: AABB = placed * mesh.get_aabb()
		var mats: PackedStringArray = PackedStringArray()
		for s: int in mesh.get_surface_count():
			var m: BaseMaterial3D = mesh.surface_get_material(s) as BaseMaterial3D
			var label: String = "?" if m == null else m.resource_name
			if m != null and m.albedo_texture != null:
				label += "(albedo %dpx)" % m.albedo_texture.get_width()
				# `--list=<dir>` also writes each colour map out, to find --paint areas.
				if _opts["list"] != "true":
					var image: Image = m.albedo_texture.get_image()
					if image != null:
						if image.is_compressed():
							image.decompress()
						DirAccess.make_dir_recursive_absolute(_opts["list"])
						image.save_png(_opts["list"].path_join("%s.png" % m.resource_name.validate_filename()))
			if m != null and m.normal_texture != null:
				label += "(normal)"
			mats.append(label)
		print("node      %s  %d tris  box %s .. %s  [%s]" % [piece[3], _mesh_tris(mesh),
			box.position.snappedf(0.001), box.end.snappedf(0.001), ", ".join(mats)])

## PT19-1 `--node=a|b` keeps only the mesh nodes whose path contains one of the
## names (case-insensitive); `--skip-node=c|d` drops those whose path contains
## one. Splits a pack of several models into one file each.
func _filter_nodes(pieces: Array[Array]) -> Array[Array]:
	var keep: PackedStringArray = String(_opts.get("node", "")).to_lower().split("|", false)
	var skip: PackedStringArray = String(_opts.get("skip-node", "")).to_lower().split("|", false)
	# `--thin=<material>:<n>[:<max tris>][|...]` keeps one of every n mesh nodes
	# drawn in that source material (only nodes of at most <max tris>, if given),
	# in file order: a tree's 1,600 separate leaf cards and 400 twigs, which the
	# simplifier cannot reduce one by one.
	var thins: Dictionary[String, Array] = {}  # material -> [every, max tris, seen]
	for rule: String in String(_opts.get("thin", "")).split("|", false):
		var thin: PackedStringArray = rule.split(":")
		thins[thin[0]] = [maxi(1, int(thin[1])) if thin.size() > 1 else 2, int(thin[2]) if thin.size() > 2 else 1 << 30, 0]
	if keep.is_empty() and skip.is_empty() and thins.is_empty():
		return pieces
	var out: Array[Array] = []
	for piece: Array in pieces:
		var path: String = String(piece[3]).to_lower()
		var wanted: bool = keep.is_empty()
		for name: String in keep:
			wanted = wanted or path.contains(name)
		for name: String in skip:
			if path.contains(name):
				wanted = false
		if wanted and not thins.is_empty():
			var mesh: Mesh = piece[0]
			var first: Material = mesh.surface_get_material(0) if mesh.get_surface_count() > 0 else null
			if first != null and thins.has(first.resource_name) and _mesh_tris(mesh) <= int(thins[first.resource_name][1]):
				var rule: Array = thins[first.resource_name]
				wanted = int(rule[2]) % int(rule[0]) == 0
				rule[2] = int(rule[2]) + 1
		if wanted:
			out.append(piece)
		else:
			_drop("node left out by --node/--skip-node/--thin")
	for material: String in thins:
		_notes.append("thinned %s: kept 1 of every %d of its %d nodes" % [material, thins[material][0], thins[material][2]])
	return out

## PT22-1 `--part-side=nx,nz,d`: keeps only the connected parts (triangles
## joined by shared or coincident vertices) whose centre, in the source's own
## placed coordinates (before --yaw and the scale), has x*nx + z*nz >= d. Splits
## a pair of shoes modelled in one mesh into one shoe.
func _part_side(pieces: Array[Array]) -> Array[Array]:
	var rule: PackedStringArray = String(_opts["part-side"]).split(",")
	var normal: Vector2 = Vector2(float(rule[0]), float(rule[1]))
	var limit: float = float(rule[2])
	var out: Array[Array] = []
	var kept_parts: int = 0
	var all_parts: int = 0
	for piece: Array in pieces:
		var mesh: Mesh = piece[0]
		var node: Transform3D = piece[1]
		var cut: ArrayMesh = ArrayMesh.new()
		for surface: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if index.is_empty():
				index.resize(verts.size())
				for i: int in verts.size():
					index[i] = i
			var parent: PackedInt32Array = PackedInt32Array()
			parent.resize(verts.size())
			for i: int in verts.size():
				parent[i] = i
			var weld: Dictionary = {}
			for i: int in verts.size():
				var key: Vector3i = Vector3i((verts[i] * 10000.0).round())
				if weld.has(key):
					_union(parent, i, int(weld[key]))
				else:
					weld[key] = i
			for t: int in range(0, index.size(), 3):
				_union(parent, index[t], index[t + 1])
				_union(parent, index[t], index[t + 2])
			var sums: Dictionary = {}  # root -> [sum of placed points, count]
			for i: int in verts.size():
				var r: int = _root(parent, i)
				var s: Array = sums.get(r, [Vector3.ZERO, 0])
				sums[r] = [(s[0] as Vector3) + node * verts[i], int(s[1]) + 1]
			var keep_root: Dictionary = {}
			for r: int in sums:
				var centre: Vector3 = (sums[r][0] as Vector3) / float(sums[r][1])
				keep_root[r] = centre.x * normal.x + centre.z * normal.y >= limit
				all_parts += 1
				kept_parts += 1 if keep_root[r] else 0
			var kept: PackedInt32Array = PackedInt32Array()
			for t: int in range(0, index.size(), 3):
				if keep_root[_root(parent, index[t])]:
					kept.append_array([index[t], index[t + 1], index[t + 2]])
			if kept.is_empty():
				continue
			# Only the vertices the kept triangles use, so the bounds are the part's.
			var remap: Dictionary = {}
			var order: PackedInt32Array = PackedInt32Array()
			for i: int in kept:
				if not remap.has(i):
					remap[i] = order.size()
					order.append(i)
			for k: int in kept.size():
				kept[k] = int(remap[kept[k]])
			var count: int = verts.size()
			for slot: int in Mesh.ARRAY_MAX:
				if slot == Mesh.ARRAY_INDEX or arrays[slot] == null:
					continue
				var data: Variant = arrays[slot]
				var size: int = (data as Array).size() if data is Array else data.size()
				if size == 0:
					continue
				var stride: int = size / count
				var picked: Variant = data.duplicate()
				picked.resize(order.size() * stride)
				for n: int in order.size():
					for c: int in stride:
						picked[n * stride + c] = data[order[n] * stride + c]
				arrays[slot] = picked
			arrays[Mesh.ARRAY_INDEX] = kept
			cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			cut.surface_set_material(cut.get_surface_count() - 1, mesh.surface_get_material(surface))
		if cut.get_surface_count() > 0:
			out.append([cut, piece[1], piece[2], piece[3]])
	_notes.append("part-side %s: kept %d of %d connected parts" % [_opts["part-side"], kept_parts, all_parts])
	return out

func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i

func _union(parent: PackedInt32Array, a: int, b: int) -> void:
	parent[_root(parent, a)] = _root(parent, b)

func _drop(what: String) -> void:
	_dropped[what] = _dropped.get(what, 0) + 1

func _describe_dropped() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for what: String in _dropped:
		parts.append("%d %s" % [_dropped[what], what])
	return ", ".join(parts)

## Every piece transformed by `basis` then its own node transform, merged into
## one SurfaceTool per (source material name, vertex format).
## Returns key -> [material name, arrays, source material].
func _merge(pieces: Array[Array], basis: Basis) -> Dictionary[String, Array]:
	var tools: Dictionary[String, SurfaceTool] = {}
	var meta: Dictionary[String, Array] = {}
	var normals: Dictionary[String, bool] = {}
	for piece: Array in pieces:
		var mesh: Mesh = piece[0]
		var node: Transform3D = piece[1]
		var placed: Transform3D = Transform3D(basis, Vector3.ZERO) * node
		if _round_prefix != "" and String(piece[2]).begins_with(_round_prefix):
			# Scaled by the height factor about its own centre; the centre moves
			# with the full (maybe non-uniform) scale.
			var centre: Vector3 = mesh.get_aabb().get_center()
			var even: Basis = Basis.from_scale(Vector3.ONE * basis.get_scale().y) * _turn * node.basis
			placed = Transform3D(even, basis * (node * centre) - even * centre)
		for surface: int in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				_drop("non-triangle surface")
				continue
			if _colormap != null:
				_split_by_swatch(mesh, surface, placed, String(piece[2]), tools, meta, normals)
				continue
			var material: Material = mesh.surface_get_material(surface)
			var name: String = material.resource_name if material != null and material.resource_name != "" else "surface"
			if _renames.has(name):
				name = _renames[name]
			elif _renames.has("*"):
				name = _renames["*"]
			# Only the attribute bits (vertex .. index); flags above them differ
			# between otherwise mergeable surfaces.
			var format: int = mesh.surface_get_format(surface) & ((1 << Mesh.ARRAY_FORMAT_CUSTOM_BASE) - 1)
			var key: String = "%s|%d" % [name, format]
			if not tools.has(key):
				var tool: SurfaceTool = SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[key] = tool
				meta[key] = [name, material]
				normals[key] = (format & Mesh.ARRAY_FORMAT_NORMAL) != 0
			tools[key].append_from(mesh, surface, placed)
	var merged: Dictionary[String, Array] = {}
	for key: String in tools:
		var tool: SurfaceTool = tools[key]
		if not normals[key]:
			tool.generate_normals()
		tool.index()
		merged[key] = [meta[key][0], tool.commit_to_arrays(), meta[key][1]]
	return merged

## `--colormap`: one surface of `mesh`, placed, split into the tools of the
## swatch each triangle's UV centre lies on (renamed by --material), with the
## swatch colour (sampled halfway to that centre, inside the swatch) baked into
## every vertex.
func _split_by_swatch(mesh: Mesh, surface: int, placed: Transform3D, node_name: String,
		tools: Dictionary[String, SurfaceTool], meta: Dictionary[String, Array],
		normals: Dictionary[String, bool]) -> void:
	var arrays: Array = mesh.surface_get_arrays(surface)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var has_normals: bool = arrays[Mesh.ARRAY_NORMAL] != null
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if has_normals else PackedVector3Array()
	if arrays[Mesh.ARRAY_TEX_UV] == null:
		_drop("surface without UVs (colormap)")
		return
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var count: int = indices.size() if indices.size() > 0 else verts.size()
	var normal_basis: Basis = placed.basis.inverse().transposed()
	var material: Material = mesh.surface_get_material(surface)
	for t: int in range(0, count, 3):
		var ids: Array[int] = []
		for k: int in 3:
			ids.append(indices[t + k] if indices.size() > 0 else t + k)
		var centre: Vector2 = (uvs[ids[0]] + uvs[ids[1]] + uvs[ids[2]]) / 3.0
		var cell: String = _swatch(centre)
		var name: String = cell
		if _renames.has(name):
			name = _renames[name]
		elif _renames.has("*"):
			name = _renames["*"]
		var key: String = "%s|colormap" % name
		if not tools.has(key):
			var tool: SurfaceTool = SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = tool
			meta[key] = [name, material]
			normals[key] = has_normals
		var into: SurfaceTool = tools[key]
		var colour: Color = _sample(centre)
		for id: int in ids:
			into.set_color(_sample(uvs[id].lerp(centre, 0.5)))
			if has_normals:
				into.set_normal((normal_basis * norms[id]).normalized())
			into.set_uv(uvs[id])
			into.add_vertex(placed * verts[id])
		if not _swatch_use.has(cell):
			_swatch_use[cell] = [0, Color(0, 0, 0, 0), "", 0.0]
		var use: Array = _swatch_use[cell]
		use[0] = int(use[0]) + 1
		use[1] = (use[1] as Color) + colour
		use[3] = float(use[3]) + (placed * ((verts[ids[0]] + verts[ids[1]] + verts[ids[2]]) / 3.0)).y
		var where: String = node_name.get_slice("-", 0)
		if not (" %s " % use[2]).contains(" %s " % where):
			use[2] = ("%s %s" % [use[2], where]).strip_edges()

func _swatch(uv: Vector2) -> String:
	var u: float = fposmod(uv.x, 1.0)
	var v: float = fposmod(uv.y, 1.0)
	return "cm_%d_%d" % [mini(int(v * SWATCH_ROWS), SWATCH_ROWS - 1), mini(int(u * SWATCH_COLUMNS), SWATCH_COLUMNS - 1)]

func _sample(uv: Vector2) -> Color:
	var x: int = clampi(int(fposmod(uv.x, 1.0) * _colormap.get_width()), 0, _colormap.get_width() - 1)
	var y: int = clampi(int(fposmod(uv.y, 1.0) * _colormap.get_height()), 0, _colormap.get_height() - 1)
	return _colormap.get_pixel(x, y)

func _bounds(groups: Dictionary[String, Array]) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for key: String in groups:
		var verts: PackedVector3Array = (groups[key][1] as Array)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			if first:
				box = AABB(v, Vector3.ZERO)
				first = false
			else:
				box = box.expand(v)
	return box

## The scale from source units to centimetres; ZERO (and a FAIL line) if the
## flags make no sense.
func _scale_for(raw: AABB) -> Vector3:
	var longest: float = maxf(raw.size.x, maxf(raw.size.y, raw.size.z))
	if longest <= 0.0:
		print("FAIL the mesh has no size")
		return Vector3.ZERO
	if _opts.has("fit"):
		var parts: PackedStringArray = _opts["fit"].split(",")
		if parts.size() != 3:
			print("FAIL --fit wants x,y,z in cm")
			return Vector3.ZERO
		var want: Vector3 = Vector3(float(parts[0]), float(parts[1]), float(parts[2]))
		var each: Vector3 = Vector3(want.x / maxf(raw.size.x, 1e-6), want.y / maxf(raw.size.y, 1e-6),
			want.z / maxf(raw.size.z, 1e-6))
		_notes.append("--fit to %s: x %.3f, y %.3f, z %.3f (non-uniform)" % [_opts["fit"], each.x, each.y, each.z])
		return each
	if _opts.has("height"):
		var factor: float = float(_opts["height"]) / maxf(raw.size.y, 1e-6)
		_notes.append("--height=%s: uniform x%.3f (source %.3f tall)" % [_opts["height"], factor, raw.size.y])
		return Vector3.ONE * factor
	var units: String = _opts.get("units", "auto")
	var chosen: float = 1.0
	match units:
		"auto":
			if longest < MAX_CM_PROP_SIDE:
				chosen = METRE
				_notes.append("auto: longest side %.3f < %.0f, read as METRES, x100" % [longest, MAX_CM_PROP_SIDE])
			else:
				_notes.append("auto: longest side %.1f, read as CENTIMETRES, x1" % longest)
		"m":
			chosen = METRE
			_notes.append("--units=m: x100")
		"cm":
			_notes.append("--units=cm: x1")
		_:
			chosen = float(units)
			if chosen <= 0.0:
				print("FAIL --units wants auto, m, cm or a factor")
				return Vector3.ZERO
			_notes.append("--units=%s" % units)
	return Vector3.ONE * chosen

## The final mesh: one surface per group with a placeholder material that keeps
## only the source name and base colour. `max_tris` > 0 decimates.
func _build(groups: Dictionary[String, Array], max_tris: int) -> ArrayMesh:
	var keys: Array[String] = []
	for key: String in groups:
		keys.append(key)
	keys.sort()
	var surfaces: Array[Array] = []  # [arrays, placeholder]
	for key: String in keys:
		var name: String = groups[key][0]
		var source: Material = groups[key][2]
		# PT18-7: extra UV sets (glTF TEXCOORD_2+) arrive as custom channels whose
		# format flags SurfaceTool drops, so the surface would be refused; a prop
		# never uses them.
		var stripped: Array = groups[key][1]
		for c: int in 4:
			stripped[Mesh.ARRAY_CUSTOM0 + c] = null
		var placeholder: StandardMaterial3D = StandardMaterial3D.new()
		placeholder.resource_name = name
		var base: BaseMaterial3D = source as BaseMaterial3D
		if base != null:
			placeholder.albedo_color = base.albedo_color
			placeholder.roughness = base.roughness
			placeholder.metallic = base.metallic
			if _opts.has("keep-textures"):
				_keep_textures(base, placeholder)
		surfaces.append([groups[key][1], placeholder])

	var total: int = 0
	for surface: Array in surfaces:
		total += _array_tris(surface[0])
	if max_tris > 0 and total > max_tris:
		# Every surface shrinks by the same ratio. The engine's LOD generator
		# (meshoptimizer, normal- and UV-aware) is run again on its own smallest
		# level until the surface fits or a round gains < 10 %. Measured on Poly
		# Haven's 5.6k ArmChair_01: one level at exactly half, then nothing, at
		# any normal-merge angle (25/90/180) - it will not break UV or normal
		# seams. A model that must go lower is decimated in Blender first.
		var ratio: float = float(max_tris) / float(total)
		var after: int = 0
		var rounds: int = 0
		var shrunk: int = 0
		for s: int in surfaces.size():
			var arrays: Array = surfaces[s][0]
			var want: int = maxi(1, int(_array_tris(arrays) * ratio))
			# PT18-7: a level is only taken if it keeps the surface's box: the
			# simplifier drops whole small parts (a chair's backrest, a plant's
			# leaves, a kitchen's return) to reach a count, which a box check sees.
			var full: AABB = _index_box(arrays[Mesh.ARRAY_VERTEX], _indices_of(arrays))
			for pass_no: int in 8:
				var have: int = _array_tris(arrays)
				if have <= want:
					break
				var step: ImporterMesh = ImporterMesh.new()
				step.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, surfaces[s][1] as Material, "s")
				step.generate_lods(float(_opts.get("merge-angle", "25")), 60.0, [])
				# PT18-7: the LOD indices point into the surface as generate_lods
				# left it (it may weld and reorder vertices), not into `arrays`.
				var welded: Array = step.get_surface_arrays(0)
				var picked: PackedInt32Array = PackedInt32Array()
				for lod: int in step.get_surface_lod_count(0):
					var level: PackedInt32Array = step.get_surface_lod_indices(0, lod)
					if not _keeps_box(_index_box(welded[Mesh.ARRAY_VERTEX], level), full,
							float(_opts.get("box-slack", "0.02"))):
						shrunk += 1
						break
					picked = level
					if picked.size() / 3 <= want:
						break
				if picked.is_empty() or picked.size() / 3 > int(have * 0.9):
					break
				welded[Mesh.ARRAY_INDEX] = picked
				arrays = _compact(welded)
				rounds = maxi(rounds, pass_no + 1)
			surfaces[s][0] = arrays
			after += _array_tris(arrays)
		_notes.append("decimated %d -> %d triangles (asked <= %d, %d round(s))" % [total, after, max_tris, rounds])
		if shrunk > 0:
			_notes.append("%d coarser level(s) refused: they shrank the model's box" % shrunk)
		if after > max_tris:
			_notes.append("could NOT reach %d: the simplifier stops where the shape would break" % max_tris)

	if _opts.has("atlas") and surfaces.size() > 1:
		surfaces = _atlas(surfaces)

	var mesh: ArrayMesh = ArrayMesh.new()
	for surface: Array in surfaces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface[0])
		mesh.surface_set_material(mesh.get_surface_count() - 1, surface[1])
	return mesh

## PT15-12 `--keep-textures`: the source's own colour map (and normal map, unless
## `--keep-textures=diff`) ride along, at most 1024 px, with the roughness and
## metal values but not their maps (one texture fetch fewer each). The material
## keeps its source name, so ArtTheme.dress leaves it alone (no `by_source_name`
## row) and the theme's Low preset can turn the normal map off.
func _keep_textures(source: BaseMaterial3D, into: StandardMaterial3D) -> void:
	var colour: Texture2D = _painted(_capped(source.albedo_texture), source.resource_name, false)
	var key: float = _scissor_luma(source.resource_name)
	if colour != null and key > 0.0:
		colour = _luma_keyed(colour, key)
	if colour != null:
		into.albedo_texture = colour
		into.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if source.normal_enabled and source.normal_texture != null and _opts["keep-textures"] != "diff":
		into.normal_enabled = true
		into.normal_texture = _painted(_capped(source.normal_texture), source.resource_name, true)
		into.normal_scale = source.normal_scale
	if _opts.has("blit") and colour != null:
		_blit_screen(into, source.resource_name)
	into.roughness = clampf(source.roughness, 0.35, 1.0) if source.roughness_texture != null else source.roughness
	into.metallic = source.metallic if source.metallic_texture == null else minf(source.metallic, 0.2)
	# glTF doubleSided (thin leaves, cards): drawn from both sides as in the source.
	into.cull_mode = source.cull_mode
	# PT19-1 `--scissor=a|b`: these source materials are cut out by their colour
	# map's alpha even when the file marks them opaque (a SketchUp tree's leaves).
	# `name:luma` builds that alpha first, for a colour map with none (see _luma_keyed).
	var cut: bool = key >= 0.0
	if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or cut:
		into.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		into.alpha_scissor_threshold = 0.5
		into.cull_mode = BaseMaterial3D.CULL_DISABLED
	_notes.append("kept %s's textures (colour%s)" % [into.resource_name, ", normal" if into.normal_enabled else ""])

## PT21-1 `--blit=u0,v0,u1,v1,<png>,<axes>[,<glow>][,<material>]` (with
## `--keep-textures`): draws a picture into that rect (UV 0..1) of the colour map,
## e.g. a new picture on a monitor's screen. The normal map is flattened there,
## and a glow (0..1) adds an emission map that lights only the rect, at that
## strength (emission colour white, operator multiply). <axes> names the texture
## direction along the picture's x, then along its y: `+u+v` is the picture as
## drawn; `-v-u` runs its x along falling v and its y along falling u (a screen
## mapped on its side). <png> is absolute or relative to the repository root.
func _blit_screen(into: StandardMaterial3D, material_name: String) -> void:
	var parts: PackedStringArray = String(_opts["blit"]).split(",")
	if parts.size() < 5:
		_notes.append("--blit ignored: wants u0,v0,u1,v1,<png>[,axes][,glow][,material]")
		return
	var only: String = parts[7] if parts.size() > 7 else ""
	if only != "" and only != material_name:
		return
	var path: String = parts[4]
	if path.is_relative_path():
		path = ProjectSettings.globalize_path("res://").path_join("..").path_join(path).simplify_path()
	var picture: Image = Image.load_from_file(path)
	if picture == null or picture.is_empty():
		_notes.append("--blit ignored: cannot read %s" % path)
		return
	picture.convert(Image.FORMAT_RGBA8)
	var axes: String = parts[5] if parts.size() > 5 and parts[5] != "" else "+u+v"
	var glow: float = float(parts[6]) if parts.size() > 6 and parts[6] != "" else 0.0
	var image: Image = into.albedo_texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var w: int = image.get_width()
	var h: int = image.get_height()
	var r: Rect2i = Rect2i(Vector2i(int(float(parts[0]) * w), int(float(parts[1]) * h)), Vector2i.ZERO)
	r = r.expand(Vector2i(ceili(float(parts[2]) * w), ceili(float(parts[3]) * h))).intersection(Rect2i(0, 0, w, h))
	if not r.has_area():
		return
	# The picture resized to the texels it lands on, then read by nearest pixel.
	var along_x_u: bool = axes[1] == "u"
	var along_y_u: bool = axes[3] == "u"
	picture.resize(r.size.x if along_x_u else r.size.y, r.size.x if along_y_u else r.size.y, Image.INTERPOLATE_LANCZOS)
	var emission: Image = null
	if glow > 0.0:
		emission = Image.create_empty(w, h, false, Image.FORMAT_RGB8)
		emission.fill(Color.BLACK)
	for y: int in r.size.y:
		for x: int in r.size.x:
			var fu: float = (float(x) + 0.5) / float(r.size.x)
			var fv: float = (float(y) + 0.5) / float(r.size.y)
			var px: float = fu if along_x_u else fv
			var py: float = fu if along_y_u else fv
			if axes[0] == "-":
				px = 1.0 - px
			if axes[2] == "-":
				py = 1.0 - py
			var c: Color = picture.get_pixel(clampi(int(px * picture.get_width()), 0, picture.get_width() - 1),
				clampi(int(py * picture.get_height()), 0, picture.get_height() - 1))
			image.set_pixel(r.position.x + x, r.position.y + y, Color(c.r, c.g, c.b, 1.0))
			if emission != null:
				emission.set_pixel(r.position.x + x, r.position.y + y, Color(c.r * glow, c.g * glow, c.b * glow))
	into.albedo_texture = ImageTexture.create_from_image(image)
	if into.normal_texture != null:
		var flat: Image = into.normal_texture.get_image()
		if flat.is_compressed():
			flat.decompress()
		flat.convert(Image.FORMAT_RGBA8)
		var k: Vector2 = Vector2(flat.get_size()) / Vector2(w, h)
		flat.fill_rect(Rect2i(Vector2i(Vector2(r.position) * k), Vector2i((Vector2(r.size) * k).ceil())), Color(0.5, 0.5, 1.0))
		into.normal_texture = ImageTexture.create_from_image(flat)
	if emission != null:
		into.emission_enabled = true
		into.emission = Color.WHITE
		into.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		into.emission_texture = ImageTexture.create_from_image(emission)
	_notes.append("blitted %s into %s (%d x %d texels, axes %s%s)" % [path.get_file(), r, r.size.x, r.size.y, axes,
		", glow %.2f" % glow if glow > 0.0 else ""])

## PT18-7 `--atlas` (with `--keep-textures`): every surface into ONE surface and
## ONE material (STYLE "Per asset": 1 material, at most 2). Each source
## material gets a square cell of a 1024 px atlas (a grid of ceil(sqrt(n))
## cells); the part of its texture its UVs actually use is cropped, scaled into
## the cell (inside a pad that holds the same picture a little larger, against
## mipmap bleed) and tinted by its albedo colour; a material without a texture
## fills its cell with its colour and its UVs collapse to the cell's centre.
## The normal maps go into a second atlas the same way (flat where a material has
## none). Roughness and metal become the triangle-weighted mean. Tiled UVs (out
## of 0..1) on a textured surface cannot share an atlas: FAIL-free, but noted.
func _atlas(surfaces: Array[Array]) -> Array[Array]:
	const SIZE: int = 1024
	var grid: int = ceili(sqrt(float(surfaces.size())))
	var cell: int = SIZE / grid
	var pad: int = maxi(2, cell / 48)
	var inner: int = cell - 2 * pad
	var albedo: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	albedo.fill(Color.WHITE)
	var any_normal: bool = false
	for surface: Array in surfaces:
		any_normal = any_normal or (surface[1] as StandardMaterial3D).normal_texture != null
	var normal: Image = null
	if any_normal:
		normal = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		normal.fill(Color(0.5, 0.5, 1.0))
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var weight: float = 0.0
	var rough: float = 0.0
	var metal: float = 0.0
	var cull: BaseMaterial3D.CullMode = BaseMaterial3D.CULL_BACK
	var scissor: bool = false
	var tiled: PackedStringArray = PackedStringArray()
	for i: int in surfaces.size():
		var arrays: Array = surfaces[i][0]
		var material: StandardMaterial3D = surfaces[i][1]
		var origin: Vector2i = Vector2i((i % grid) * cell, (i / grid) * cell)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var textured: bool = material.albedo_texture != null and uvs.size() == verts.size()
		var lo: Vector2 = Vector2.ZERO
		var hi: Vector2 = Vector2.ONE
		if textured:
			lo = Vector2(INF, INF)
			hi = -lo
			for uv: Vector2 in uvs:
				lo = lo.min(uv)
				hi = hi.max(uv)
			if lo.x < -0.01 or lo.y < -0.01 or hi.x > 1.01 or hi.y > 1.01:
				tiled.append(material.resource_name)
			lo = lo.clamp(Vector2.ZERO, Vector2.ONE)
			hi = hi.clamp(Vector2.ZERO, Vector2.ONE)
			_blit_cell(albedo, material.albedo_texture.get_image(), lo, hi, origin, cell, pad, material.albedo_color)
			if normal != null and material.normal_texture != null:
				_blit_cell(normal, material.normal_texture.get_image(), lo, hi, origin, cell, pad, Color.WHITE)
		else:
			albedo.fill_rect(Rect2i(origin, Vector2i(cell, cell)), material.albedo_color)
		var moved: PackedVector2Array = PackedVector2Array()
		moved.resize(verts.size())
		var span: Vector2 = (hi - lo).max(Vector2(1e-6, 1e-6))
		for v: int in verts.size():
			var local: Vector2 = Vector2(0.5, 0.5)
			if textured:
				local = ((uvs[v].clamp(lo, hi) - lo) / span)
			moved[v] = (Vector2(origin + Vector2i(pad, pad)) + local * float(inner)) / float(SIZE)
		arrays[Mesh.ARRAY_TEX_UV] = moved
		arrays[Mesh.ARRAY_TANGENT] = null
		arrays[Mesh.ARRAY_COLOR] = null
		arrays[Mesh.ARRAY_TEX_UV2] = null
		var piece: ArrayMesh = ArrayMesh.new()
		piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		tool.append_from(piece, 0, Transform3D.IDENTITY)
		var tris: float = float(_array_tris(arrays))
		weight += tris
		rough += material.roughness * tris
		metal += material.metallic * tris
		if material.cull_mode == BaseMaterial3D.CULL_DISABLED:
			cull = BaseMaterial3D.CULL_DISABLED
		scissor = scissor or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	tool.index()
	if normal != null:
		tool.generate_tangents()
	var out_name: String = _opts.get("out", "atlas").get_file().get_basename()
	var atlas: StandardMaterial3D = StandardMaterial3D.new()
	atlas.resource_name = "%s_atlas" % out_name
	albedo.generate_mipmaps()
	var albedo_texture: ImageTexture = ImageTexture.create_from_image(albedo)
	albedo_texture.resource_name = "atlas_albedo"
	atlas.albedo_texture = albedo_texture
	atlas.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if normal != null:
		normal.generate_mipmaps()
		var normal_texture: ImageTexture = ImageTexture.create_from_image(normal)
		normal_texture.resource_name = "atlas_normal"
		atlas.normal_enabled = true
		atlas.normal_texture = normal_texture
	atlas.roughness = rough / maxf(weight, 1.0)
	atlas.metallic = metal / maxf(weight, 1.0)
	atlas.cull_mode = cull
	if scissor:
		atlas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		atlas.alpha_scissor_threshold = 0.5
	_notes.append("atlas: %d materials -> 1 (%dx%d cells of %d px, roughness %.2f, metal %.2f)%s" % [
		surfaces.size(), grid, grid, cell, atlas.roughness, atlas.metallic,
		"" if tiled.is_empty() else "; TILED UVs clamped on %s" % ", ".join(tiled)])
	var merged: Array[Array] = [[tool.commit_to_arrays(), atlas]]
	return merged

## The part `lo..hi` of `source` into the cell at `origin`: first the whole cell
## (the pad then holds the picture's own edge colours), then the inner square.
static func _blit_cell(into: Image, source: Image, lo: Vector2, hi: Vector2, origin: Vector2i, cell: int,
		pad: int, tint: Color) -> void:
	var image: Image = source.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var w: int = image.get_width()
	var h: int = image.get_height()
	var from: Vector2i = Vector2i(clampi(floori(lo.x * w), 0, w - 1), clampi(floori(lo.y * h), 0, h - 1))
	var to: Vector2i = Vector2i(clampi(ceili(hi.x * w), from.x + 1, w), clampi(ceili(hi.y * h), from.y + 1, h))
	var crop: Image = image.get_region(Rect2i(from, to - from))
	if tint != Color.WHITE:
		for y: int in crop.get_height():
			for x: int in crop.get_width():
				crop.set_pixel(x, y, crop.get_pixel(x, y) * tint)
	for step: Array in [[cell, Vector2i.ZERO], [cell - 2 * pad, Vector2i(pad, pad)]]:
		var scaled: Image = crop.duplicate() as Image
		scaled.resize(int(step[0]), int(step[0]), Image.INTERPOLATE_CUBIC)
		into.blit_rect(scaled, Rect2i(Vector2i.ZERO, scaled.get_size()), origin + (step[1] as Vector2i))

## PT19-1 `--paint=u0,v0,u1,v1[,#rrggbb][,material];...` (UV 0..1 of the source
## texture, rects separated by `;`): paints over a badge, plate or lettering in
## the colour map: with the colour given, else with the per-channel median of a
## 3 px ring just outside the rect. The same rect is flattened in the normal map.
## A rect naming a material applies to that source material only.
func _painted(texture: Texture2D, material_name: String, is_normal: bool) -> Texture2D:
	if texture == null or not (_opts.has("paint") or _opts.has("recolour")):
		return texture
	if not _opts.has("paint"):
		return _recoloured(texture, is_normal)
	var image: Image = texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var w: int = image.get_width()
	var h: int = image.get_height()
	var count: int = 0
	for rect_text: String in String(_opts["paint"]).split(";", false):
		var parts: PackedStringArray = rect_text.split(",")
		if parts.size() < 4:
			continue
		var colour: Variant = null
		var only: String = ""
		for extra: int in range(4, parts.size()):
			if parts[extra].begins_with("#"):
				colour = Color.html(parts[extra])
			else:
				only = parts[extra]
		if only != "" and only != material_name:
			continue
		var r: Rect2i = Rect2i(Vector2i(int(float(parts[0]) * w), int(float(parts[1]) * h)), Vector2i.ZERO)
		r = r.expand(Vector2i(ceili(float(parts[2]) * w), ceili(float(parts[3]) * h)))
		r = r.intersection(Rect2i(0, 0, w, h))
		if r.has_area():
			var fill: Color = Color(0.5, 0.5, 1.0) if is_normal else (colour if colour != null else _ring_median(image, r))
			image.fill_rect(r, fill)
			count += 1
	if count == 0:
		return _recoloured(texture, is_normal)
	if not is_normal:
		_notes.append("painted out %d area(s) of %s's colour map" % [count, material_name])
	return _recoloured(ImageTexture.create_from_image(image), is_normal)

## PT19-1 `--recolour=#from,#top,#bottom,tolerance`: every colour-map pixel within
## `tolerance` (0..1, per channel) of `from` becomes a vertical gradient from `top`
## (v = 0) to `bottom` (v = 1). A mirror's flat grey glass, which shares its
## texture with the frame, made to read as glass.
func _recoloured(texture: Texture2D, is_normal: bool) -> Texture2D:
	if is_normal or not _opts.has("recolour"):
		return texture
	var parts: PackedStringArray = String(_opts["recolour"]).split(",")
	if parts.size() < 4:
		return texture
	var from: Color = Color.html(parts[0])
	var top: Color = Color.html(parts[1])
	var bottom: Color = Color.html(parts[2])
	var tolerance: float = float(parts[3])
	var image: Image = texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var changed: int = 0
	for y: int in image.get_height():
		var to: Color = top.lerp(bottom, float(y) / float(maxi(1, image.get_height() - 1)))
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if absf(c.r - from.r) <= tolerance and absf(c.g - from.g) <= tolerance and absf(c.b - from.b) <= tolerance:
				image.set_pixel(x, y, Color(to.r, to.g, to.b, c.a))
				changed += 1
	_notes.append("recoloured %d pixel(s) near #%s" % [changed, from.to_html(false)])
	return ImageTexture.create_from_image(image)

## PT19-1 `--scissor=a|b:0.56`: -1 when material `name` is not listed, 0 when it
## is listed without a brightness, else that brightness (0..1).
func _scissor_luma(material_name: String) -> float:
	for entry: String in String(_opts.get("scissor", "")).split("|", false):
		if entry.get_slice(":", 0) == material_name:
			return float(entry.get_slice(":", 1)) if entry.contains(":") else 0.0
	return -1.0

## PT19-1: an alpha channel from brightness, for a cut-out colour map saved
## without one (the maple's leaves: dark leaves on a pale green / white ground).
## Darker than `luma` is kept, lighter is cut, with a 0.06 soft edge so the
## mipmaps fade the cut-out instead of stepping it.
func _luma_keyed(texture: Texture2D, luma: float) -> Texture2D:
	var image: Image = texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var cut: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			var a: float = clampf((luma + 0.03 - c.get_luminance()) / 0.06, 0.0, 1.0)
			if a < 0.5:
				cut += 1
			image.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	_notes.append("alpha from brightness below %.2f: %d pixel(s) cut" % [luma, cut])
	return ImageTexture.create_from_image(image)

static func _ring_median(image: Image, r: Rect2i) -> Color:
	var outer: Rect2i = r.grow(3).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var chans: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for y: int in range(outer.position.y, outer.end.y):
		for x: int in range(outer.position.x, outer.end.x):
			if r.has_point(Vector2i(x, y)):
				continue
			var c: Color = image.get_pixel(x, y)
			chans[0].append(c.r)
			chans[1].append(c.g)
			chans[2].append(c.b)
	if chans[0].is_empty():
		return Color.GRAY
	var out: Array[float] = []
	for chan: PackedFloat32Array in chans:
		chan.sort()
		out.append(chan[chan.size() / 2])
	return Color(out[0], out[1], out[2])

static func _capped(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	var image: Image = texture.get_image()
	if image == null:
		return texture
	if image.is_compressed():
		image.decompress()
	if maxi(image.get_width(), image.get_height()) > 1024:
		var k: float = 1024.0 / float(maxi(image.get_width(), image.get_height()))
		image.resize(maxi(1, int(image.get_width() * k)), maxi(1, int(image.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)

## `--material=wood` names every surface's material "wood"; `--material=Seat:fabric,Legs:wood`
## renames by source name (unlisted ones keep theirs). The names are the ones
## ArtTheme.by_source_name maps to theme materials, so a pack's own material
## names never have to appear in the theme. Surfaces renamed alike merge into
## one surface (one draw call).
func _material_renames() -> Dictionary[String, String]:
	var renames: Dictionary[String, String] = {}
	var text: String = _opts.get("material", "")
	if text == "":
		return renames
	for part: String in text.split(","):
		var colon: int = part.find(":")
		if colon < 0:
			renames["*"] = part.strip_edges()
		else:
			renames[part.substr(0, colon).strip_edges()] = part.substr(colon + 1).strip_edges()
	_notes.append("materials renamed %s" % text)
	return renames

## PT18-8 --lift: heights under `split` times `below`, the rest `above` times
## what is over `split`; normals and tangents bent to match (each side is a
## plain stretch along y).
static func _lift(arrays: Array, split: float, below: float, above: float) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
	var tangents: Variant = arrays[Mesh.ARRAY_TANGENT]
	for i: int in verts.size():
		var y: float = verts[i].y
		var k: float = below if y <= split else above
		verts[i].y = y * below if y <= split else split * below + (y - split) * above
		if normals != null:
			var n: Vector3 = normals[i]
			normals[i] = Vector3(n.x, n.y / k, n.z).normalized()
		if tangents != null:
			var t: Vector3 = Vector3(tangents[i * 4], tangents[i * 4 + 1] * k, tangents[i * 4 + 2]).normalized()
			tangents[i * 4] = t.x
			tangents[i * 4 + 1] = t.y
			tangents[i * 4 + 2] = t.z
	arrays[Mesh.ARRAY_VERTEX] = verts
	if normals != null:
		arrays[Mesh.ARRAY_NORMAL] = normals
	if tangents != null:
		arrays[Mesh.ARRAY_TANGENT] = tangents

## Drops the vertices no triangle uses any more (after decimation the index
## buffer is smaller but every vertex is still there) and renumbers the rest.
## Only per-vertex attributes a static prop can have; skins are refused earlier.
static func _compact(arrays: Array) -> Array:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var remap: PackedInt32Array = PackedInt32Array()
	remap.resize(verts.size())
	remap.fill(-1)
	var keep: PackedInt32Array = PackedInt32Array()
	for i: int in indices.size():
		var old: int = indices[i]
		if remap[old] < 0:
			remap[old] = keep.size()
			keep.append(old)
		indices[i] = remap[old]
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_INDEX] = indices
	# [array slot, components per vertex]
	var slots: Array[Array] = [[Mesh.ARRAY_VERTEX, 1], [Mesh.ARRAY_NORMAL, 1], [Mesh.ARRAY_TANGENT, 4],
		[Mesh.ARRAY_COLOR, 1], [Mesh.ARRAY_TEX_UV, 1], [Mesh.ARRAY_TEX_UV2, 1]]
	for slot: Array in slots:
		var at: int = slot[0]
		var width: int = slot[1]
		var source: Variant = arrays[at]
		if source == null:
			continue
		var picked: Variant = source.duplicate()
		picked.resize(keep.size() * width)
		for n: int in keep.size():
			for c: int in width:
				picked[n * width + c] = source[keep[n] * width + c]
		out[at] = picked
	return out

static func _indices_of(arrays: Array) -> PackedInt32Array:
	if arrays[Mesh.ARRAY_INDEX] != null:
		return arrays[Mesh.ARRAY_INDEX]
	var all: PackedInt32Array = PackedInt32Array()
	for i: int in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		all.append(i)
	return all

## The box of the vertices the triangles `indices` use.
static func _index_box(verts: PackedVector3Array, indices: PackedInt32Array) -> AABB:
	if indices.is_empty():
		return AABB()
	var box: AABB = AABB(verts[indices[0]], Vector3.ZERO)
	for i: int in indices:
		box = box.expand(verts[i])
	return box

## A decimated box keeps every face within 2 % of the model's size (0.5 cm at
## least); PT19-1 `--box-slack=0.05` loosens it for a piece checked by eye.
static func _keeps_box(box: AABB, full: AABB, fraction: float = 0.02) -> bool:
	var slack: Vector3 = (full.size * fraction).max(Vector3(0.5, 0.5, 0.5))
	var low: Vector3 = (box.position - full.position).abs()
	var high: Vector3 = (box.end - full.end).abs()
	for axis: int in 3:  # (Vector3 <= compares x first, not each axis)
		if low[axis] > slack[axis] or high[axis] > slack[axis]:
			return false
	return true

static func _array_tris(arrays: Array) -> int:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if indices.size() > 0:
		return indices.size() / 3
	return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3

static func _mesh_tris(mesh: Mesh) -> int:
	var count: int = 0
	for surface: int in mesh.get_surface_count():
		count += _array_tris(mesh.surface_get_arrays(surface))
	return count

static func _surface_names(mesh: Mesh) -> String:
	var names: PackedStringArray = PackedStringArray()
	for surface: int in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(surface)
		names.append(material.resource_name if material != null else "?")
	return "[%s]" % ", ".join(names)

func _modified_summary(box: AABB, tris: int, source_tris: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for note: String in _notes:
		parts.append(note)
	parts.append("pivot %s" % _opts.get("pivot", "base"))
	parts.append("merged to one mesh")
	parts.append("own textures kept (1k max)" if _opts.has("keep-textures") else "textures dropped, materials from the ArtTheme")
	parts.append("%.0f x %.0f x %.0f cm" % [box.size.x, box.size.y, box.size.z])
	return "; ".join(parts)
