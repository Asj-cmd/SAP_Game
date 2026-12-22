extends SceneTree
## Tool (PT22-1): for each mesh node of a source model (read at runtime), its
## long axis on the floor (xz), its length along it, and how tall each end is,
## so a shoe's toe (the low end) and heel (the tall end) can be told apart
## without a picture. Also which side the shoe's outline bulges to (the arch
## is on the inner side). node autobuild/run_tool.mjs shoe_probe -- <abs .glb>

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for path: String in args:
		if path.ends_with(".glb") or path.ends_with(".gltf"):
			_probe(path)
	quit(0)

func _probe(path: String) -> void:
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		print("%s: unreadable" % path)
		return
	var root: Node = doc.generate_scene(state)
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = node as MeshInstance3D
		var at: Transform3D = _global(view)
		for s: int in view.mesh.get_surface_count():
			var arrays: Array = view.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var parts: Array[PackedVector3Array] = _parts(verts, index, at)
			for part: PackedVector3Array in parts:
				_shoe("%s/%d (%d parts)" % [view.name, s, parts.size()], part)
	root.free()

## Connected pieces of a surface (vertices welded by position), each piece of
## over 50 vertices as its own point list in world space.
func _parts(verts: PackedVector3Array, index: PackedInt32Array, at: Transform3D) -> Array[PackedVector3Array]:
	var parent: PackedInt32Array = PackedInt32Array()
	parent.resize(verts.size())
	var weld: Dictionary = {}
	for i: int in verts.size():
		parent[i] = i
	for i: int in verts.size():
		var key: Vector3i = Vector3i((verts[i] * 1000.0).round())
		if weld.has(key):
			_join(parent, i, int(weld[key]))
		else:
			weld[key] = i
	for t: int in range(0, index.size(), 3):
		_join(parent, index[t], index[t + 1])
		_join(parent, index[t], index[t + 2])
	var groups: Dictionary = {}
	for i: int in verts.size():
		var r: int = _find(parent, i)
		if not groups.has(r):
			groups[r] = PackedVector3Array()
		var g: PackedVector3Array = groups[r]
		g.append(at * verts[i])
		groups[r] = g
	var out: Array[PackedVector3Array] = []
	for r: int in groups:
		if (groups[r] as PackedVector3Array).size() > 50:
			out.append(groups[r])
	return out

func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i

func _join(parent: PackedInt32Array, a: int, b: int) -> void:
	parent[_find(parent, a)] = _find(parent, b)

func _global(node: Node) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	var n: Node = node
	while n != null:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

func _shoe(name: String, points: PackedVector3Array) -> void:
	var mean: Vector3 = Vector3.ZERO
	var lo_y: float = INF
	var hi_y: float = -INF
	for p: Vector3 in points:
		mean += p
		lo_y = minf(lo_y, p.y)
		hi_y = maxf(hi_y, p.y)
	mean /= float(points.size())
	var sxx: float = 0.0
	var szz: float = 0.0
	var sxz: float = 0.0
	for p: Vector3 in points:
		var d: Vector3 = p - mean
		sxx += d.x * d.x
		szz += d.z * d.z
		sxz += d.x * d.z
	var angle: float = 0.5 * atan2(2.0 * sxz, sxx - szz)
	var axis: Vector2 = Vector2(cos(angle), sin(angle))
	var side: Vector2 = Vector2(-axis.y, axis.x)
	var a_lo: float = INF
	var a_hi: float = -INF
	for p: Vector3 in points:
		var a: float = Vector2(p.x - mean.x, p.z - mean.z).dot(axis)
		a_lo = minf(a_lo, a)
		a_hi = maxf(a_hi, a)
	var length: float = a_hi - a_lo
	var top_lo: float = -INF
	var top_hi: float = -INF
	var w_lo: float = INF
	var w_hi: float = -INF
	for p: Vector3 in points:
		var q: Vector2 = Vector2(p.x - mean.x, p.z - mean.z)
		var a: float = q.dot(axis)
		if a < a_lo + length / 3.0:
			top_lo = maxf(top_lo, p.y)
		elif a > a_hi - length / 3.0:
			top_hi = maxf(top_hi, p.y)
		w_lo = minf(w_lo, q.dot(side))
		w_hi = maxf(w_hi, q.dot(side))
	# Height profile along the axis (6 bins from a_lo to a_hi), per side half.
	for half: int in [-1, 1]:
		var tops: Array[float] = [-INF, -INF, -INF, -INF, -INF, -INF]
		var count: int = 0
		for p: Vector3 in points:
			var q: Vector2 = Vector2(p.x - mean.x, p.z - mean.z)
			if signf(q.dot(side)) != float(half):
				continue
			count += 1
			var bin: int = clampi(int((q.dot(axis) - a_lo) / length * 6.0), 0, 5)
			tops[bin] = maxf(tops[bin], p.y)
		var text: PackedStringArray = PackedStringArray()
		for t: float in tops:
			text.append("%.2f" % t)
		print("  half %d (%d verts) tops from -axis end to +axis end: %s" % [half, count, " ".join(text)])
	# The toe is the low end; the axis is turned to point at it.
	var toe: Vector2 = axis if top_hi < top_lo else -axis
	var toe_deg: float = rad_to_deg(atan2(toe.x, toe.y))
	print("%s: %d verts, centre (%.2f, %.2f, %.2f), y %.2f..%.2f, length %.2f, width %.2f, toe toward (%.2f, %.2f) = yaw %.1f deg from +z (x over z), end tops %.2f / %.2f" % [
		name, points.size(), mean.x, mean.y, mean.z, lo_y, hi_y, length, w_hi - w_lo,
		toe.x, toe.y, toe_deg, top_lo, top_hi])
