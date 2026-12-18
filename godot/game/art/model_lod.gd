class_name ModelLod
extends RefCounted
## PT19-2: imported models for places that MERGE them (the exterior's trees and
## street pieces, the garden's shrubs): a merged mesh has no LODs of its own (and
## a merged square's LOD would be picked by its nearest point anyway), so these
## pieces go in already coarse. `reduced` is a copy of a mesh with each surface's
## indices swapped for the coarsest of the LODs Godot's importer would make of it
## (`ImporterMesh.generate_lods`) that keeps the whole mesh at or under a
## triangle count. Vertices, UVs and materials are the source's. Cached.
##
## `pieces` is a model scene's meshes with their transforms to the scene's root;
## `bounds` their box. Drawn only, like every model.

static var _reduced: Dictionary[String, Array] = {}
static var _pieces: Dictionary[String, Array] = {}

## The meshes of the scene at `path`: [[Mesh, Transform3D to the root], ...];
## empty when the file is not there (art stays optional).
static func pieces(path: String) -> Array:
	if _pieces.has(path):
		return _pieces[path]
	var found: Array = []
	_pieces[path] = found
	if path == "" or not ResourceLoader.exists(path):
		return found
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return found
	var root: Node = scene.instantiate()
	var views: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		views.push_front(root)
	for node: Node in views:
		var view: MeshInstance3D = node as MeshInstance3D
		if view.mesh == null:
			continue
		var to_root: Transform3D = Transform3D.IDENTITY
		var walk: Node = view
		while walk != null and walk != root:
			if walk is Node3D:
				to_root = (walk as Node3D).transform * to_root
			walk = walk.get_parent()
		found.append([view.mesh, to_root])
	root.free()
	return found

## The box round every mesh of the model at `path` (its own space).
static func bounds(path: String) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for piece: Array in pieces(path):
		var placed: AABB = (piece[1] as Transform3D) * (piece[0] as Mesh).get_aabb()
		box = placed if first else box.merge(placed)
		first = false
	return box

## Triangles in `mesh` (every surface).
static func triangles(mesh: Mesh) -> int:
	var count: int = 0
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		count += ((indices as PackedInt32Array).size() if indices != null
			else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return count

## `mesh` at most `max_tris` triangles (each surface cut in the same share), or
## `mesh` itself when it already is or `max_tris` is 0. A surface whose LODs
## never get that low takes its coarsest.
static func reduced(mesh: Mesh, max_tris: int) -> Mesh:
	if mesh == null or max_tris <= 0:
		return mesh
	var key: String = "%d@%d" % [mesh.get_instance_id(), max_tris]
	if _reduced.has(key):
		return _reduced[key][1]
	var total: int = triangles(mesh)
	if total <= max_tris:
		_reduced[key] = [mesh, mesh]
		return mesh
	var share: float = float(max_tris) / float(total)
	var made: ArrayMesh = ArrayMesh.new()
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if indices != null:
			var want: int = int(float((indices as PackedInt32Array).size() / 3) * share)
			var importer: ImporterMesh = ImporterMesh.new()
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
			importer.generate_lods(25.0, 60.0, [])
			var picked: PackedInt32Array = indices
			for lod: int in importer.get_surface_lod_count(0):
				picked = importer.get_surface_lod_indices(0, lod)
				if picked.size() / 3 <= want:
					break
			arrays[Mesh.ARRAY_INDEX] = picked
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(s, mesh.surface_get_material(s))
	# The source rides along so its instance id is not reused while cached.
	_reduced[key] = [mesh, made]
	return made
