extends SceneTree
## PT22-6: the door models' own shapes, to fit them to their frames: for the
## interior leaf (reduced as DoorSwinger draws it) and each front half, the box,
## and the slab's extent (x at the slab's mid depth, z near the hinge edge).
##   node autobuild/run_tool.mjs door_probe

const DOORS: GDScript = preload("res://game/art/door_swinger.gd")

func _init() -> void:
	var leaf: Mesh = DOORS._first_mesh(DOORS.LEAF_MODEL)
	leaf = ModelLod.reduced(leaf, DOORS.LEAF_TRIS)
	_report("interior", leaf)
	var front: Mesh = DOORS._first_mesh(DOORS.FRONT_MODEL)
	var halves: Array[Mesh] = DOORS._halves(ModelLod.reduced(front, DOORS.FRONT_TRIS))
	_report("front_left", halves[0])
	_report("front_right", halves[1])
	quit(0)

func _report(label: String, mesh: Mesh) -> void:
	var box: AABB = mesh.get_aabb()
	print("%s box %s" % [label, box])
	var verts: PackedVector3Array = PackedVector3Array()
	for s: int in mesh.get_surface_count():
		verts.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	# x reach at mid height in z bands; z reach in x bands; y reach.
	var mid_y: float = box.get_center().y
	for zb: int in 8:
		var z0: float = box.position.z + box.size.z * zb / 8.0
		var z1: float = z0 + box.size.z / 8.0
		var lo: float = INF
		var hi: float = -INF
		var ylo: float = INF
		var yhi: float = -INF
		for v: Vector3 in verts:
			if v.z >= z0 and v.z <= z1:
				lo = minf(lo, v.x)
				hi = maxf(hi, v.x)
				ylo = minf(ylo, v.y)
				yhi = maxf(yhi, v.y)
		print("  z %.2f..%.2f: x %.2f..%.2f  y %.2f..%.2f" % [z0, z1, lo, hi, ylo, yhi])
	for xb: int in 10:
		var x0: float = box.position.x + box.size.x * xb / 10.0
		var x1: float = x0 + box.size.x / 10.0
		var lo: float = INF
		var hi: float = -INF
		for v: Vector3 in verts:
			if v.x >= x0 and v.x <= x1 and absf(v.y - mid_y) < box.size.y * 0.3:
				lo = minf(lo, v.z)
				hi = maxf(hi, v.z)
		print("  x %.2f..%.2f: z %.2f..%.2f" % [x0, x1, lo, hi])
