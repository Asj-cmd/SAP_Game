extends SceneTree
## PT13-4: the neckline of each family body at rest: the loop where bare (skin)
## triangles meet clothing triangles round the neck, as points sorted by angle
## round the neck (0 = front, +90 = the body's left), with each point's height
## and distance from the neck's axis. Peaks show as heights that jump between
## neighbours. A measuring tool, not a gate.
##   node autobuild/run_tool.mjs neck_probe [-- --only=shirt,male]

const BODIES: Array[String] = ["shirt", "dress", "male", "casual", "alt", "tank"]
const BARE: Color = Color8(255, 255, 255)

func _initialize() -> void:
	var only: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	for b: String in BODIES:
		if only != "" and not only.split(",").has(b):
			continue
		_probe(b)
	quit(0)

func _probe(body: String) -> void:
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path("res://art/characters/figure_lp_%s.gltf" % body), state) != OK:
		print("%s: cannot read" % body)
		return
	var scene: Node = doc.generate_scene(state)
	var view: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var bones: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var arrays: Array = view.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var u: float = 100.0 if view.mesh.get_aabb().size.y < 10.0 else 1.0
	var neck: Vector3 = bones.get_bone_global_rest(bones.find_bone("neck_01")).origin * u
	var head: Vector3 = bones.get_bone_global_rest(bones.find_bone("Head")).origin * u
	var sh: Vector3 = bones.get_bone_global_rest(bones.find_bone("upperarm_l")).origin * u
	# Edge (pair of rounded positions) -> [bare count, cloth count].
	var edges: Dictionary = {}
	for t: int in range(0, ix.size(), 3):
		var kind: int = 0
		var bare_n: int = 0
		for k: int in 3:
			if _near(cols[ix[t + k]], BARE):
				bare_n += 1
		kind = 1 if bare_n == 3 else (2 if bare_n == 0 else 0)
		if kind == 0:
			continue
		for k: int in 3:
			var a: Vector3 = (verts[ix[t + k]] * u).snappedf(0.01)
			var b: Vector3 = (verts[ix[t + (k + 1) % 3]] * u).snappedf(0.01)
			var key: String = "%s|%s" % [a, b] if str(a) < str(b) else "%s|%s" % [b, a]
			var c: Array = edges.get(key, [0, 0, a, b])
			c[kind - 1] += 1
			edges[key] = c
	var pts: Dictionary = {}
	for key: String in edges:
		var c: Array = edges[key]
		if c[0] > 0 and c[1] > 0:
			for p: Vector3 in [c[2], c[3]]:
				if p.y > sh.y - 25.0 and p.y < head.y + 2.0 and Vector2(p.x - neck.x, p.z - neck.z).length() < 22.0:
					pts[p] = true
	var rows: Array = []
	for p: Vector3 in pts:
		var ang: float = rad_to_deg(atan2(p.x - neck.x, p.z - neck.z))
		rows.append([ang, p])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	print("== %s: neck joint y %.1f, head %.1f, shoulder %.1f, %d neckline points" % [body, neck.y, head.y, sh.y, rows.size()])
	for r: Array in rows:
		var p: Vector3 = r[1]
		print("  %+6.0f deg  y %6.1f  r %5.1f  (%.1f, %.1f)" % [r[0], p.y, Vector2(p.x - neck.x, p.z - neck.z).length(), p.x - neck.x, p.z - neck.z])
	scene.free()

func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.03
