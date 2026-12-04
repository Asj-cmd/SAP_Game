extends SceneTree
## PT7-5 scratch (not committed): a top-down height map of the imported props.

func _initialize() -> void:
	for path: String in ["res://art/props/kenney/lounge_chair.glb", "res://art/props/kenney/bathtub.glb",
			"res://art/props/kenney/cardboard_box_open.glb"]:
		var made: Node = (load(path) as PackedScene).instantiate()
		var mesh: MeshInstance3D = made.find_children("*", "MeshInstance3D", true, false)[0]
		var box: AABB = mesh.mesh.get_aabb()
		print("%s aabb %s (rows -z..+z, cols -x..+x, top height)" % [path.get_file(), box])
		var tris: PackedVector3Array = mesh.mesh.get_faces()
		var n: int = 10
		for j: int in n:
			var row: String = "  "
			var z: float = box.position.z + (j + 0.5) / n * box.size.z
			for i: int in n:
				var x: float = box.position.x + (i + 0.5) / n * box.size.x
				var top: float = -1.0
				for t: int in range(0, tris.size(), 3):
					var y: float = _hit(tris[t], tris[t + 1], tris[t + 2], x, z)
					top = maxf(top, y)
				row += "%4d" % int(round(top))
			print(row)
		made.free()
	quit(0)

func _hit(a: Vector3, b: Vector3, c: Vector3, x: float, z: float) -> float:
	var d: float = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	if absf(d) < 1e-6:
		return -1.0
	var u: float = ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / d
	var v: float = ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / d
	var w: float = 1.0 - u - v
	if u < 0.0 or v < 0.0 or w < 0.0:
		return -1.0
	return u * a.y + v * b.y + w * c.y
