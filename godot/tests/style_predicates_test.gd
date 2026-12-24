extends SceneTree
## The style gate's pure measures (PT24-4, tools/style_predicates.gd): HSL
## saturation (L4), texture density (L5), triangle budgets (L7), resting and
## hanging gaps (L8) and the hard-edge share (L3: a plain box is all hard edges,
## a SoftBox is none). One table per measure.
##
##   godot --headless --path godot --script res://tests/style_predicates_test.gd

const SP: GDScript = preload("res://tools/style_predicates.gd")
const EXPECTED_CHECKS: int = 34

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== Style predicates ===")
	# colour, saturation, ok
	var colours: Array[Array] = [
		[Color(0.5, 0.5, 0.5), 0.0, true],
		[Color(0.902, 0.875, 0.824), 0.285, true], # LOOK warm white
		[Color(0.361, 0.259, 0.196), 0.296, true], # LOOK walnut
		[Color(1.0, 0.0, 0.0), 1.0, false],
		[Color(0.66, 0.32, 0.22), 0.5, false], # the old rust rug
		[Color(0.05, 0.1, 0.02), 0.0, true], # too dark to show a hue
	]
	for c: Array in colours:
		var sat: float = SP.saturation(c[0])
		_check(absf(sat - float(c[1])) < 0.01, "saturation %s: %.3f, expected %.3f" % [c[0], sat, c[1]])
		_check(SP.saturation_ok(c[0]) == c[2], "saturation_ok %s: expected %s" % [c[0], c[2]])
	# texture px (w, h), uv area, world area cm², density px/m
	var planar: Array[Array] = [
		[Vector2(1024, 1024), 1.0, 40000.0, 512.0], # one image over 2 m x 2 m
		[Vector2(512, 512), 0.25, 10000.0, 256.0],
		[Vector2(1024, 1024), 0.0, 100.0, 0.0],
	]
	for p: Array in planar:
		var d: float = SP.planar_density(p[0], p[1], p[2])
		_check(absf(d - float(p[3])) < 0.5, "planar_density %s: %.1f, expected %.1f" % [p, d, p[3]])
	_check(absf(SP.triplanar_density(1024.0, 0.005) - 512.0) < 0.01, "triplanar_density 1024 px every 2 m")
	# density, big, ok
	var ranges: Array[Array] = [[512.0, false, true], [200.0, false, false], [800.0, false, false],
		[200.0, true, true], [400.0, true, false], [0.0, false, true]]
	for r: Array in ranges:
		_check(SP.density_ok(r[0], r[1]) == r[2], "density_ok %s" % [r])
	_check(SP.tri_budget(false) == 2000 and SP.tri_budget(true) == 6000, "tri budgets 2,000 / 6,000")
	# L8: bottom, tops, gap
	var rests: Array[Array] = [[100.0, PackedFloat32Array([100.0]), 0.0],
		[100.3, PackedFloat32Array([100.0, 50.0]), 0.3], [102.0, PackedFloat32Array([100.0]), 2.0],
		[100.0, PackedFloat32Array([120.0]), INF]]
	for r: Array in rests:
		var gap: float = SP.rest_gap(r[0], r[1])
		_check(gap == r[2] or absf(gap - float(r[2])) < 1e-3, "rest_gap %s: %.2f" % [r, gap])
	var wall: Array[AABB] = [AABB(Vector3(0, 0, 0), Vector3(30, 300, 400))]
	_check(SP.hang_gap(AABB(Vector3(30.4, 100, 100), Vector3(2, 50, 50)), wall) < 0.5, "hang_gap touching (0.4)")
	_check(not SP.gap_ok(SP.hang_gap(AABB(Vector3(31.6, 100, 100), Vector3(2, 50, 50)), wall)), "hang_gap 1.6 fails")
	_check(SP.gap_ok(SP.hang_gap(AABB(Vector3(20, 100, 100), Vector3(20, 50, 50)), wall)), "hang_gap overlapping = 0")
	# L3: a plain box (split normals on every edge) against the bevelled one.
	var plain_soup: Array = _soup(SoftBox.faces(Vector3.ZERO, Vector3(40, 20, 30), 0.0))
	var plain: Vector2i = SP.hard_edges(plain_soup[0], plain_soup[1])
	# 12 box edges hard, of 18 counted (the six face diagonals are flat)
	_check(plain.x == 12 and plain.y == 18, "plain box: 12 of 18 edges hard, got %s" % plain)
	_check(not SP.soft_ok(plain), "plain box fails L3")
	var soft_soup: Array = _soup(SoftBox.faces(Vector3.ZERO, Vector3(40, 20, 30)))
	var soft: Vector2i = SP.hard_edges(soft_soup[0], soft_soup[1])
	_check(soft.x == 0 and soft.y > 0, "SoftBox: no hard edges, got %s" % soft)
	_check(SP.soft_ok(soft), "SoftBox passes L3")
	var ran: int = _passed + _failed
	if ran != EXPECTED_CHECKS:
		_failed += 1
		_failures.append("harness: ran %d checks, expected %d" % [ran, EXPECTED_CHECKS])
	print("\n%d passed, %d failed" % [_passed, _failed])
	for failure: String in _failures:
		print("  - %s" % failure)
	quit(1 if _failed > 0 else 0)

## SoftBox polygons as a triangle list with flat per-face normals: [points, normals].
static func _soup(faces: Array[Array]) -> Array:
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	for face: Array in faces:
		var corners: Array[Vector3] = face[0]
		for i: int in range(1, corners.size() - 1):
			for p: Vector3 in [corners[0], corners[i], corners[i + 1]]:
				points.append(p)
				normals.append(face[1])
	return [points, normals]

func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		_failures.append(what)
