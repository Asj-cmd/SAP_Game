class_name SoftBox
extends RefCounted
## PT24-4 (LOOK L3): the bevelled box every code-built piece is made of. Each
## of a box's twelve edges is cut by a 45-degree chamfer CHAMFER wide (less on
## a box too thin for it, at most a quarter of its smallest side), and each
## corner by a small triangle, so no two faces meet at a hard 90 degrees: a lit
## edge catches a thin highlight as a real bevelled board does. 44 triangles a
## box (a plain one is 12). Flat-shaded faces; the style gate (tools/style_gate.gd)
## counts a 45-degree join as soft.

const CHAMFER: float = 0.5

## The chamfer a box of `size` gets.
static func chamfer_for(size: Vector3) -> float:
	return minf(CHAMFER, minf(absf(size.x), minf(absf(size.y), absf(size.z))) * 0.25)

## The box's polygons, centred on `centre`: each [corners (3 or 4 points, any
## winding), outward normal, face axis (0-2) or -1 for a bevel or corner, sign].
## The six main faces come first in the order x-, x+, y-, y+, z-, z+.
static func faces(centre: Vector3, size: Vector3, chamfer: float = -1.0) -> Array[Array]:
	var c: float = chamfer_for(size) if chamfer < 0.0 else chamfer
	var h: Vector3 = size.abs() * 0.5
	var inner: Vector3 = h - Vector3(c, c, c)
	var out: Array[Array] = []
	# Main faces: inset by c in their own plane.
	for axis: int in 3:
		for sign: float in [-1.0, 1.0]:
			var u: int = (axis + 1) % 3
			var v: int = (axis + 2) % 3
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = Vector3.ZERO
				p[axis] = sign * h[axis]
				p[u] = corner.x * inner[u]
				p[v] = corner.y * inner[v]
				corners.append(centre + p)
			var normal: Vector3 = Vector3.ZERO
			normal[axis] = sign
			out.append([corners, normal, axis, sign])
	if c <= 0.0:
		return out
	# Edge bevels: along axis `along`, at the signs (su, sv) of the other two.
	for along: int in 3:
		var u2: int = (along + 1) % 3
		var v2: int = (along + 2) % 3
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				var corners2: Array[Vector3] = []
				for end: float in [-1.0, 1.0]:
					var a: Vector3 = Vector3.ZERO
					a[along] = end * inner[along]
					a[u2] = su * h[u2]
					a[v2] = sv * inner[v2]
					var b: Vector3 = Vector3.ZERO
					b[along] = end * inner[along]
					b[u2] = su * inner[u2]
					b[v2] = sv * h[v2]
					if end < 0.0:
						corners2.append(centre + a)
						corners2.append(centre + b)
					else:
						corners2.append(centre + b)
						corners2.append(centre + a)
				var n2: Vector3 = Vector3.ZERO
				n2[u2] = su
				n2[v2] = sv
				out.append([corners2, n2.normalized(), -1, 0.0])
	# Corner triangles.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var s: Vector3 = Vector3(sx, sy, sz)
				var tri: Array[Vector3] = [
					centre + Vector3(sx * h.x, sy * inner.y, sz * inner.z),
					centre + Vector3(sx * inner.x, sy * h.y, sz * inner.z),
					centre + Vector3(sx * inner.x, sy * inner.y, sz * h.z)]
				out.append([tri, s.normalized(), -1, 0.0])
	return out

## The box into `tool` as triangles, wound to face out, each with its normal
## and a planar UV (its position in units / `uv_unit` on the face's plane, the
## way ShellBuilder sizes its tiles); turned by `turn` about `centre`. The
## caller sets the colour before.
static func append(tool: SurfaceTool, centre: Vector3, size: Vector3, turn: Basis = Basis.IDENTITY,
		uv_unit: float = 100.0, chamfer: float = -1.0) -> void:
	for face: Array in faces(Vector3.ZERO, size, chamfer):
		var corners: Array[Vector3] = face[0]
		var normal: Vector3 = face[1]
		var points: Array[Vector3] = []
		for p: Vector3 in corners:
			points.append(centre + turn * p)
		var n: Vector3 = (turn * normal).normalized()
		for i: int in range(1, points.size() - 1):
			var tri: Array[Vector3] = [points[0], points[i], points[i + 1]]
			# SurfaceTool's front faces wind clockwise seen from outside.
			if (tri[1] - tri[0]).cross(tri[2] - tri[0]).dot(n) > 0.0:
				tri = [tri[0], tri[2], tri[1]]
			for p: Vector3 in tri:
				tool.set_normal(n)
				tool.set_uv(_uv(p, n) / uv_unit)
				tool.add_vertex(p)

static var _meshes: Dictionary[String, ArrayMesh] = {}

## The box of `size` as a one-surface mesh centred on the origin (cached), for
## `SurfaceTool.append_from`: that way a tool that also takes engine primitives
## (cylinders) keeps one index list (the jail pen lost its rails and posts when
## the boxes came unindexed and the cylinders indexed, PT24-4).
static func mesh(size: Vector3, uv_unit: float = 100.0) -> ArrayMesh:
	var key: String = "%s %s" % [size, uv_unit]
	if _meshes.has(key):
		return _meshes[key]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	append(tool, Vector3.ZERO, size, Basis.IDENTITY, uv_unit)
	# Indexed, as the engine's primitives are: a tool that takes an indexed
	# CylinderMesh after unindexed boxes draws only the cylinder's indices.
	tool.index()
	tool.generate_tangents()
	var made: ArrayMesh = tool.commit()
	_meshes[key] = made
	return made

## ShellBuilder._uv's convention (tiles upright on the walls), for any normal.
static func _uv(p: Vector3, n: Vector3) -> Vector2:
	if absf(n.y) > 0.5:
		return Vector2(p.x, p.z)
	if absf(n.x) > absf(n.z):
		return Vector2(p.z * signf(n.x), -p.y)
	return Vector2(-p.x * signf(n.z), -p.y)
