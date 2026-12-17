class_name ClipGeometry
## PT18-2: the clipping audit's shared geometry (tools/clip_audit.gd and the
## ending's probe, EndClipProbe): drawn triangles, figures skinned on the CPU and
## split into body parts, and "column" solids. Debug only; nothing here draws or
## changes the game.
##
## A solid is read as COLUMNS: on a CELL grid over the floor, each cell holds the
## lowest and highest point of the thing over it. Exact for a convex piece (a
## limb, a box, a cup), so a figure is split into its parts first.

const CELL: float = 2.0

## The parts a skinned vertex belongs to, by its heaviest bone: the first of
## these prefixes on the way up the bone chain names the part (with its _l / _r).
const PART_PREFIXES: Array[String] = ["hand", "lowerarm", "upperarm", "clavicle", "foot", "ball", "calf",
	"thigh", "Head", "neck", "spine", "pelvis"]

## Every triangle under `node`, in `node`'s parent space times `to_root`, as
## corner triples. Hidden meshes are left out.
static func tris(node: Node, to_root: Transform3D, out: PackedVector3Array) -> void:
	var here: Transform3D = to_root
	var spatial: Node3D = node as Node3D
	if spatial != null:
		if not spatial.visible:
			return
		here = to_root * spatial.transform
	var view: MeshInstance3D = node as MeshInstance3D
	if view != null and view.mesh != null and view.skin == null:
		var as_array: ArrayMesh = view.mesh as ArrayMesh
		for s: int in view.mesh.get_surface_count():
			if as_array != null and as_array.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays: Array = view.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] != null:
				index = arrays[Mesh.ARRAY_INDEX]
			var count: int = index.size() if index.size() > 0 else verts.size()
			for t: int in count - count % 3:
				out.append(here * verts[index[t] if index.size() > 0 else t])
	for child: Node in node.get_children():
		tris(child, here, out)

static func box_of(points: PackedVector3Array) -> AABB:
	if points.is_empty():
		return AABB()
	var box: AABB = AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(p)
	return box

## The corners plus points every `step` along each edge.
static func samples(corners: PackedVector3Array, step: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for t: int in range(0, corners.size() - 2, 3):
		for e: int in 3:
			var a: Vector3 = corners[t + e]
			var b: Vector3 = corners[t + (e + 1) % 3]
			out.append(a)
			var n: int = int(a.distance_to(b) / step)
			for k: int in range(1, n):
				out.append(a.lerp(b, float(k) / float(n)))
	return out

## Column field: cell -> Vector2(lowest, highest).
static func columns(corners: PackedVector3Array) -> Dictionary:
	var field: Dictionary = {}
	for t: int in range(0, corners.size() - 2, 3):
		var a: Vector3 = corners[t]
		var b: Vector3 = corners[t + 1]
		var c: Vector3 = corners[t + 2]
		var x0: int = floori(minf(a.x, minf(b.x, c.x)) / CELL)
		var x1: int = floori(maxf(a.x, maxf(b.x, c.x)) / CELL)
		var z0: int = floori(minf(a.z, minf(b.z, c.z)) / CELL)
		var z1: int = floori(maxf(a.z, maxf(b.z, c.z)) / CELL)
		var den: float = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(den) > 1e-6:
			for i: int in range(x0, x1 + 1):
				for k: int in range(z0, z1 + 1):
					var px: float = (float(i) + 0.5) * CELL
					var pz: float = (float(k) + 0.5) * CELL
					var u: float = ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / den
					var v: float = ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / den
					var w: float = 1.0 - u - v
					if u < -1e-4 or v < -1e-4 or w < -1e-4:
						continue
					_column_add(field, Vector2i(i, k), u * a.y + v * b.y + w * c.y)
		# Edges, so a wall-like face (no area seen from above) still counts.
		for e: int in 3:
			var p: Vector3 = corners[t + e]
			var q: Vector3 = corners[t + (e + 1) % 3]
			var n: int = maxi(1, int(p.distance_to(q) / (CELL * 0.5)))
			for s: int in n + 1:
				var r: Vector3 = p.lerp(q, float(s) / float(n))
				_column_add(field, Vector2i(floori(r.x / CELL), floori(r.z / CELL)), r.y)
	return field

static func _column_add(field: Dictionary, cell: Vector2i, y: float) -> void:
	var have: Variant = field.get(cell)
	if have == null:
		field[cell] = Vector2(y, y)
	else:
		var span: Vector2 = have
		field[cell] = Vector2(minf(span.x, y), maxf(span.y, y))

## How deep `p` is inside `field` (beyond `tol` on every side), or -1.
static func depth_in(field: Dictionary, p: Vector3, tol: float) -> float:
	var cell: Vector2i = Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	var reach: int = int(ceil(tol / CELL))
	var depth: float = INF
	for offset: Vector2i in [Vector2i.ZERO, Vector2i(reach, 0), Vector2i(-reach, 0),
			Vector2i(0, reach), Vector2i(0, -reach)]:
		var have: Variant = field.get(cell + offset)
		if have == null:
			return -1.0
		var span: Vector2 = have
		var d: float = minf(p.y - span.x, span.y - p.y)
		if d <= tol:
			return -1.0
		depth = minf(depth, d)
	return depth

## The deepest of `points` inside `field` past `tol` (only those inside `within`):
## [depth, point]; depth 0 when none.
static func deepest(points: PackedVector3Array, field: Dictionary, within: AABB, tol: float) -> Array:
	var worst: float = 0.0
	var at: Vector3 = Vector3.ZERO
	for p: Vector3 in points:
		if not within.has_point(p):
			continue
		var d: float = depth_in(field, p, tol)
		if d > worst:
			worst = d
			at = p
	return [worst, at]

## The part a bone belongs to (PART_PREFIXES, with its side), "" for none.
static func part_of_bone(bones: Skeleton3D, bone: int) -> String:
	var walk: int = bone
	while walk >= 0:
		var n: String = bones.get_bone_name(walk)
		for prefix: String in PART_PREFIXES:
			if n.begins_with(prefix):
				var side: String = n.right(2) if n.ends_with("_l") or n.ends_with("_r") else ""
				return prefix.to_lower() + side
		walk = bones.get_bone_parent(walk)
	return "torso"

## A figure's drawn triangles skinned on the CPU, in `to_space` space, split by
## body part (each triangle goes with its first corner's heaviest bone):
## part -> corner triples. Unskinned meshes under `art` (hair, glasses riding a
## bone attachment) go in part "other".
static func skinned_parts(art: Node3D, to_space: Transform3D) -> Dictionary:
	var out: Dictionary = {}
	var found: Array[Node] = art.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return out
	var bones: Skeleton3D = found[0] as Skeleton3D
	for node: Node in art.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = node as MeshInstance3D
		if view.mesh == null or not view.is_visible_in_tree():
			continue
		if view.skin == null:
			var flat: PackedVector3Array = PackedVector3Array()
			tris(view, to_space * view.get_parent_node_3d().global_transform
				if view.get_parent_node_3d() != null else to_space, flat)
			var other: PackedVector3Array = out.get("other", PackedVector3Array())
			other.append_array(flat)
			out["other"] = other
			continue
		var skin: Skin = view.skin
		var mats: Array[Transform3D] = []
		var parts: Array[String] = []
		for i: int in skin.get_bind_count():
			var b: int = skin.get_bind_bone(i)
			if b < 0:
				b = bones.find_bone(skin.get_bind_name(i))
			mats.append(to_space * bones.global_transform * bones.get_bone_global_pose(b) * skin.get_bind_pose(i))
			parts.append(part_of_bone(bones, b))
		for s: int in view.mesh.get_surface_count():
			var arrays: Array = view.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = ix.size() / maxi(verts.size(), 1)
			var posed: PackedVector3Array = PackedVector3Array()
			posed.resize(verts.size())
			var part_at: PackedStringArray = PackedStringArray()
			part_at.resize(verts.size())
			for v: int in verts.size():
				var p: Vector3 = Vector3.ZERO
				var best: float = -1.0
				for k: int in per:
					var weight: float = w[v * per + k]
					if weight > 0.0:
						p += (mats[ix[v * per + k]] * verts[v]) * weight
					if weight > best:
						best = weight
						part_at[v] = parts[ix[v * per + k]]
				posed[v] = p
			var index: PackedInt32Array = PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] != null:
				index = arrays[Mesh.ARRAY_INDEX]
			var count: int = index.size() if index.size() > 0 else verts.size()
			if index.is_empty():
				index.resize(count)
				for t: int in count:
					index[t] = t
			# One pass per part (a packed array held in a Dictionary is copied
			# on write, so each part's list is built locally).
			var names: Array[String] = []
			for t: int in range(0, count - 2, 3):
				if not names.has(part_at[index[t]]):
					names.append(part_at[index[t]])
			for part: String in names:
				var list: PackedVector3Array = out.get(part, PackedVector3Array())
				for t: int in range(0, count - 2, 3):
					if part_at[index[t]] == part:
						list.append(posed[index[t]])
						list.append(posed[index[t + 1]])
						list.append(posed[index[t + 2]])
				out[part] = list
	return out

## Parts ready to test: part -> {"tris", "box", "field", "points"}.
static func solids(parts: Dictionary, step: float = 2.0) -> Dictionary:
	var out: Dictionary = {}
	for part: String in parts:
		var corners: PackedVector3Array = parts[part]
		if corners.is_empty():
			continue
		out[part] = {"tris": corners, "box": box_of(corners), "field": columns(corners),
			"points": samples(corners, step)}
	return out

## The deepest any of solid set `a`'s parts goes into any of `b`'s, past `tol`,
## leaving out the parts named in `skip_a` / `skip_b`: [depth, point, part a,
## part b]; depth 0 when none.
static func solids_hit(a: Dictionary, b: Dictionary, tol: float, skip_a: Array[String] = [],
		skip_b: Array[String] = []) -> Array:
	var worst: Array = [0.0, Vector3.ZERO, "", ""]
	for pa: String in a:
		if skip_a.has(pa):
			continue
		var box_a: AABB = a[pa]["box"]
		for pb: String in b:
			if skip_b.has(pb):
				continue
			var inside: AABB = (b[pb]["box"] as AABB).grow(-tol)
			# Thinner than twice the tolerance: nothing can be deeper in it.
			if inside.size.x < 0.0 or inside.size.y < 0.0 or inside.size.z < 0.0:
				continue
			if not box_a.intersects(inside):
				continue
			var hit: Array = deepest(a[pa]["points"], b[pb]["field"], inside, tol)
			if float(hit[0]) > float(worst[0]):
				worst = [hit[0], hit[1], pa, pb]
	return worst

## The nearest two points of `a` and `b` (sample lists): the distance.
static func gap(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var best: float = INF
	var box_b: AABB = box_of(b)
	for p: Vector3 in a:
		# Cheap reject: farther from b's box than the best so far.
		var q: Vector3 = p.clamp(box_b.position, box_b.end)
		if p.distance_to(q) >= best:
			continue
		for r: Vector3 in b:
			best = minf(best, p.distance_to(r))
	return best
