extends RefCounted
## PT24-4: the style gate's pure measures (LOOK.md L3, L4, L5, L7, L8). No scene,
## no files: numbers in, numbers out, so `tests/style_predicates_test.gd` can pin
## them. `tools/style_gate.gd` walks the drawn world and asks these.
##
## Preloaded, not a class_name (a tool's helper; no --import needed).

## L5: texels per metre, props and big surfaces (allowed ranges).
const PROP_DENSITY: Vector2 = Vector2(256.0, 768.0)
const BIG_DENSITY: Vector2 = Vector2(128.0, 384.0)
## L7: triangles per piece.
const PROP_TRIS: int = 2000
const HERO_TRIS: int = 6000
## L4: HSL saturation at most this.
const MAX_SATURATION: float = 0.35
## L8: the gap under a foot or behind a hanging back, at most (cm).
const MAX_GAP: float = 0.5
## L3: an edge counts when longer than this (cm); it is hard when its two faces
## meet at HARD_ANGLE or more AND their normals along it are split (differ by
## more than SPLIT_ANGLE); a mesh fails when more than MAX_HARD_SHARE of its
## counted edges are hard (DECISIONS PT24-4, REVIEW).
const EDGE_MIN: float = 2.0
const HARD_ANGLE: float = 60.0
const SPLIT_ANGLE: float = 10.0
const MAX_HARD_SHARE: float = 0.5

## Below this HSL lightness a colour shows no hue on screen (a near-black
## shading tone): its saturation counts as 0 (HSL saturation runs away there).
const MIN_LIGHTNESS: float = 0.08

## HSL saturation of a colour (its r, g, b as stored, sRGB).
static func saturation(c: Color) -> float:
	var hi: float = maxf(c.r, maxf(c.g, c.b))
	var lo: float = minf(c.r, minf(c.g, c.b))
	var l: float = (hi + lo) * 0.5
	if hi - lo < 1e-6 or l < MIN_LIGHTNESS:
		return 0.0
	return (hi - lo) / (1.0 - absf(2.0 * l - 1.0))

static func saturation_ok(c: Color) -> bool:
	return saturation(c) <= MAX_SATURATION + 1e-4

## Texels per metre of a planar-mapped surface: a texture `tex_px` (w, h) over
## `uv_area` (in UV units, the uv1_scale applied) spread on `world_area` cm².
static func planar_density(tex_px: Vector2, uv_area: float, world_area: float) -> float:
	if world_area <= 0.0 or uv_area <= 0.0:
		return 0.0
	return sqrt(uv_area * tex_px.x * tex_px.y / world_area) * 100.0

## Texels per metre of a world-triplanar surface: one image every 1/scale cm.
static func triplanar_density(tex_px: float, uv_scale: float) -> float:
	return tex_px * absf(uv_scale) * 100.0

static func density_range(big: bool) -> Vector2:
	return BIG_DENSITY if big else PROP_DENSITY

static func density_ok(density: float, big: bool) -> bool:
	var span: Vector2 = density_range(big)
	return density <= 0.0 or (density >= span.x - 0.5 and density <= span.y + 0.5)

static func tri_budget(hero: bool) -> int:
	return HERO_TRIS if hero else PROP_TRIS

static func gap_ok(gap: float) -> bool:
	return gap <= MAX_GAP + 1e-4

## L3: of the edges longer than EDGE_MIN shared by two triangles, the share that
## are hard. `points` / `normals` are a triangle list (three per triangle, the
## normals per corner); corners are matched by position (to 0.01 cm). Returns
## Vector2(hard, counted).
static func hard_edges(points: PackedVector3Array, normals: PackedVector3Array) -> Vector2i:
	var edges: Dictionary = {}
	var faces: PackedVector3Array = PackedVector3Array()
	var tris: int = points.size() / 3
	faces.resize(tris)
	for t: int in tris:
		faces[t] = (points[t * 3 + 1] - points[t * 3]).cross(points[t * 3 + 2] - points[t * 3]).normalized()
	for t: int in tris:
		for e: int in 3:
			var ia: int = t * 3 + e
			var ib: int = t * 3 + (e + 1) % 3
			var a: Vector3 = points[ia]
			var b: Vector3 = points[ib]
			if a.distance_to(b) <= EDGE_MIN:
				continue
			var ka: Vector3i = _key(a)
			var kb: Vector3i = _key(b)
			var key: Array = [ka, kb] if _less(ka, kb) else [kb, ka]
			var first_a: int = ia if _less(ka, kb) else ib
			var first_b: int = ib if _less(ka, kb) else ia
			if not edges.has(key):
				edges[key] = [[t, first_a, first_b]]
			elif (edges[key] as Array).size() < 2:
				(edges[key] as Array).append([t, first_a, first_b])
	var hard: int = 0
	var counted: int = 0
	var cos_hard: float = cos(deg_to_rad(HARD_ANGLE))
	var cos_split: float = cos(deg_to_rad(SPLIT_ANGLE))
	for key: Array in edges:
		var pair: Array = edges[key]
		if pair.size() < 2:
			continue
		counted += 1
		var one: Array = pair[0]
		var two: Array = pair[1]
		var fa: Vector3 = faces[int(one[0])]
		var fb: Vector3 = faces[int(two[0])]
		if fa == Vector3.ZERO or fb == Vector3.ZERO or absf(fa.dot(fb)) > cos_hard:
			continue
		var split: bool = normals[int(one[1])].normalized().dot(normals[int(two[1])].normalized()) < cos_split \
			or normals[int(one[2])].normalized().dot(normals[int(two[2])].normalized()) < cos_split
		if split:
			hard += 1
	return Vector2i(hard, counted)

static func hard_share(counts: Vector2i) -> float:
	return float(counts.x) / float(counts.y) if counts.y > 0 else 0.0

static func soft_ok(counts: Vector2i) -> bool:
	return hard_share(counts) <= MAX_HARD_SHARE + 1e-4

static func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 100.0), roundi(p.y * 100.0), roundi(p.z * 100.0))

static func _less(a: Vector3i, b: Vector3i) -> bool:
	if a.x != b.x:
		return a.x < b.x
	if a.y != b.y:
		return a.y < b.y
	return a.z < b.z

## L8: how far a box's `bottom` is over the highest support top at or under it
## (`tops`: every top under the piece's base); INF with none.
static func rest_gap(bottom: float, tops: PackedFloat32Array) -> float:
	var best: float = -INF
	for top: float in tops:
		if top <= bottom + MAX_GAP:
			best = maxf(best, top)
	return bottom - best if best > -INF else INF

## L8 for a hanging piece: the gap between its drawn box and the nearest of
## `walls` (0 when touching or inside), INF with none.
static func hang_gap(drawn: AABB, walls: Array[AABB]) -> float:
	var best: float = INF
	for wall: AABB in walls:
		var d: Vector3 = Vector3(
			maxf(0.0, maxf(wall.position.x - drawn.end.x, drawn.position.x - wall.end.x)),
			maxf(0.0, maxf(wall.position.y - drawn.end.y, drawn.position.y - wall.end.y)),
			maxf(0.0, maxf(wall.position.z - drawn.end.z, drawn.position.z - wall.end.z)))
		best = minf(best, d.length())
	return best
