class_name EndClipProbe
extends RefCounted
## PT18-2 (debug, `--clip-audit-end` with `--end-after`): the clipping audit of
## the end sequence as the game plays it. Ten times a second of the scene, every
## figure on screen is skinned on the CPU (ClipGeometry) and checked: body into
## body, a held prop (riding a bone: tag, cup, glasses, piggy bank, fan, stick)
## into its holder or another body, the holding hand through a solid prop, a
## held prop floating off its holder, and a body or a held prop into the set's
## pieces. One line per finding (the worst moment of each), then
## `CLIP_SUMMARY total=N ending=N samples=S`, and the game quits (exit 1 on any).
## Read by autobuild/clip_audit.mjs. Never in a normal run.

const BODY_TOL: float = 2.0
## A held prop farther than this from every point of its holder floats.
const HELD_GAP: float = 3.0
## A held prop thinner than this (a fan of notes, a tag) is gripped through on
## purpose: only solid props are checked for the hand going through them.
const SOLID_MIN: float = 5.0
const STEP: float = 0.1
## Spacing of the body points tested (cm along each triangle edge).
const POINT_STEP: float = 5.0
## Set pieces a body or a prop is meant to be in or on: the cash throne and the
## bundle piles (seats), the lawn.
const SEAT_KEYS: Array[String] = ["lawn", "ground", "pavement"]

## PT19-5: the sobbing dad's hand points stay at least this far (cm) outside his
## head's drawn shell; hands farther than FACE_NEAR from the head are not measured.
const FACE_GAP: float = 1.0
const FACE_NEAR: float = 8.0

var _next: float = 0.0
## PT19-5: "who hand" -> [smallest gap to the head seen (cm), when].
var _face_gap: Dictionary = {}
var _samples: int = 0
var _found: Dictionary = {}
var _set_cache: Dictionary = {}

static func wanted() -> bool:
	return OS.get_cmdline_user_args().has("--clip-audit-end")

## One frame of the ending, `t` seconds in (EndFlow._animate_end_cast).
func sample(flow: EndFlow, t: float) -> void:
	if t < _next:
		return
	_next = floorf(t / STEP + 1.0) * STEP
	var plan: Array[Dictionary] = flow._end_plan
	var shot: int = EndSequence.shot_at(t, plan)
	if shot == EndSequence.PAGE:
		_finish(flow)
		return
	_samples += 1
	if _samples % 10 == 1:
		print("CLIP_PROGRESS %.1f s of the ending, %d ms" % [t, Time.get_ticks_msec()])
	var name: String = String(EndSequence.shot_name(shot, plan))
	var on_screen: int = EndSequence.set_at(t, plan)
	var shown: Array[Dictionary] = []
	for cast: Dictionary in flow._end_cast:
		if int(cast["shot"]) == on_screen and (cast["holder"] as Node3D).is_visible_in_tree():
			shown.append(cast)
	var bodies: Array[Dictionary] = []
	for cast: Dictionary in shown:
		bodies.append(ClipGeometry.solids(ClipGeometry.skinned_parts(cast["art"], Transform3D.IDENTITY), POINT_STEP))
	var pieces: Dictionary = _set_pieces(flow._end_sets[on_screen]) if on_screen < flow._end_sets.size() else {}
	for i: int in shown.size():
		var who: String = _who(shown[i])
		# Body into body (bodies sit, lie and lean on the set's seats, throne and
		# pile by design, so body into set pieces is not checked).
		for k: int in range(i + 1, shown.size()):
			var hit: Array = ClipGeometry.solids_hit(bodies[i], bodies[k], BODY_TOL)
			_note("%s body %s" % [name, who], "%s hit %s %s" % [hit[2], _who(shown[k]), hit[3]], hit, t)
		# PT19-5: the sobbing dad's hands stay in front of his face, never in it:
		# every hand point at least FACE_GAP outside his head's drawn shell.
		if shown[i]["role"] == &"noodle_sob":
			_check_face_gap(name, who, bodies[i], t)
		# What it holds.
		var skeleton: Skeleton3D = shown[i]["skeleton"]
		for extra: Dictionary in shown[i]["extras"]:
			var node: Node3D = extra["node"]
			if int(extra.get("bone", -1)) < 0 or not node.is_visible_in_tree():
				continue
			var corners: PackedVector3Array = PackedVector3Array()
			var parent: Node3D = node.get_parent_node_3d()
			ClipGeometry.tris(node, parent.global_transform if parent != null else Transform3D.IDENTITY, corners)
			if corners.is_empty():
				continue
			var prop: Dictionary = ClipGeometry.solids({String(node.name): corners})
			var prop_name: String = String(node.name)
			var hold: String = ClipGeometry.part_of_bone(skeleton, int(extra["bone"]))
			var where: String = "%s %s holds %s" % [name, who, prop_name]
			var hit: Array = ClipGeometry.solids_hit(prop, bodies[i], BODY_TOL, [], [hold] as Array[String])
			_note(where, "in own %s" % hit[3], hit, t)
			for k: int in shown.size():
				if k != i:
					hit = ClipGeometry.solids_hit(prop, bodies[k], BODY_TOL)
					_note(where, "in %s %s" % [_who(shown[k]), hit[3]], hit, t)
			var size: Vector3 = (prop[prop_name]["box"] as AABB).size
			if minf(size.x, minf(size.y, size.z)) >= SOLID_MIN and bodies[i].has(hold):
				hit = ClipGeometry.solids_hit({hold: bodies[i][hold]}, prop, BODY_TOL)
				_note(where, "%s through it" % hold, hit, t)
			for piece: String in pieces:
				hit = ClipGeometry.solids_hit(prop, {piece: pieces[piece]}, BODY_TOL)
				_note(where, "in set %s" % piece, hit, t)
			# Floating: how far it is from the part that holds it.
			var away: float = ClipGeometry.gap(prop[prop_name]["points"], bodies[i][hold]["points"]) \
				if bodies[i].has(hold) else 0.0
			if away > HELD_GAP:
				_note(where, "floating off the body", [away - HELD_GAP, ClipGeometry.box_of(corners).get_center(),
					"", ""], t)

## PT19-5: each hand's nearest approach to the head (signed: a point inside the
## shell counts below zero). Under FACE_GAP is a finding; the smallest seen is
## printed as CLIP_INFO at the end.
func _check_face_gap(shot: String, who: String, body: Dictionary, t: float) -> void:
	if not body.has("head"):
		return
	var head: PackedVector3Array = body["head"]["tris"]
	var reach: AABB = (body["head"]["box"] as AABB).grow(FACE_NEAR)
	var outward: float = outward_of(head)
	for side: String in ["hand_l", "hand_r"]:
		if not body.has(side):
			continue
		var best: float = INF
		var at: Vector3 = Vector3.ZERO
		for p: Vector3 in ClipGeometry.samples(body[side]["tris"], 1.0):
			if not reach.has_point(p):
				continue
			var d: float = face_distance(p, head, FACE_NEAR, outward)
			if d < best:
				best = d
				at = p
		if best == INF:
			continue
		var key: String = "%s %s" % [who, side]
		if not _face_gap.has(key) or float(_face_gap[key][0]) > best:
			_face_gap[key] = [best, t]
		if best < FACE_GAP:
			_note("%s body %s" % [shot, who], "%s within %.0f cm of the face" % [side, FACE_GAP],
				[FACE_GAP - best, at, side, "head"], t)

## The signed distance from `p` to the nearest of `tris` (corner triples):
## negative behind that triangle's face, i.e. inside the shell; `limit` when
## none is nearer. Of triangles equally near (an edge, a corner), the one facing
## `p` most squarely decides the side. `outward` is outward_of(tris).
static func face_distance(p: Vector3, tris: PackedVector3Array, limit: float, outward: float) -> float:
	var best: float = limit
	var square: float = -1.0
	var side: float = 1.0
	for k: int in range(0, tris.size() - 2, 3):
		var a: Vector3 = tris[k]
		var b: Vector3 = tris[k + 1]
		var c: Vector3 = tris[k + 2]
		var lo: Vector3 = a.min(b).min(c) - Vector3.ONE * best
		var hi: Vector3 = a.max(b).max(c) + Vector3.ONE * best
		if p.x < lo.x or p.y < lo.y or p.z < lo.z or p.x > hi.x or p.y > hi.y or p.z > hi.z:
			continue
		var n: Vector3 = (b - a).cross(c - a)
		if n.length_squared() < 1e-12:
			continue
		n = n.normalized() * outward
		var q: Vector3 = _closest_on_triangle(p, a, b, c)
		var d: float = p.distance_to(q)
		var facing: float = absf((p - q).normalized().dot(n)) if d > 1e-5 else 1.0
		if d < best - 1e-3 or (d <= best + 1e-3 and facing > square):
			best = minf(best, d)
			square = facing
			side = 1.0 if (p - q).dot(n) >= 0.0 else -1.0
	return best * side

## +1 or -1: the sign that turns `tris`' (b - a) x (c - a) outward, read off the
## triangle nearest a point well above them.
static func outward_of(tris: PackedVector3Array) -> float:
	var box: AABB = ClipGeometry.box_of(tris)
	var probe: Vector3 = box.get_center() + Vector3.UP * box.size.y
	var best: float = INF
	var sign_of: float = 1.0
	for k: int in range(0, tris.size() - 2, 3):
		var n: Vector3 = (tris[k + 1] - tris[k]).cross(tris[k + 2] - tris[k])
		if n.length_squared() < 1e-12:
			continue
		var q: Vector3 = _closest_on_triangle(probe, tris[k], tris[k + 1], tris[k + 2])
		var d: float = probe.distance_to(q)
		if d < best:
			best = d
			sign_of = 1.0 if (probe - q).dot(n) >= 0.0 else -1.0
	return sign_of

## The point of triangle abc nearest `p` (Ericson, Real-Time Collision Detection 5.1.5).
static func _closest_on_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab: Vector3 = b - a
	var ac: Vector3 = c - a
	var ap: Vector3 = p - a
	var d1: float = ab.dot(ap)
	var d2: float = ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp: Vector3 = p - b
	var d3: float = ab.dot(bp)
	var d4: float = ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc: float = d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp: Vector3 = p - c
	var d5: float = ab.dot(cp)
	var d6: float = ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb: float = d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va: float = d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var denom: float = 1.0 / (va + vb + vc)
	return a + ab * (vb * denom) + ac * (vc * denom)

func _who(cast: Dictionary) -> String:
	return "%s(slot%d)" % [cast["role"], int(cast.get("slot", -1))]

## Keeps the worst moment of each (where, what).
func _note(where: String, what: String, hit: Array, t: float) -> void:
	var depth: float = float(hit[0])
	if depth <= 0.0:
		return
	var key: String = "%s|%s" % [where, what]
	if not _found.has(key) or float(_found[key][0]) < depth:
		_found[key] = [depth, hit[1], t, where, what]

## The set's drawn pieces as solids, one per MeshInstance3D (EndSet merges a
## material's boxes into one mesh), cached while they stay put.
func _set_pieces(made: EndSet) -> Dictionary:
	var out: Dictionary = {}
	for node: Node in made.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = node as MeshInstance3D
		if not view.is_visible_in_tree() or SEAT_KEYS.has(String(view.name)):
			continue
		var key: String = "%s#%d" % [view.name, view.get_instance_id()]
		var at: Transform3D = view.global_transform
		if _set_cache.has(key) and (_set_cache[key][0] as Transform3D).is_equal_approx(at):
			out[String(view.name)] = _set_cache[key][1]
			continue
		var corners: PackedVector3Array = PackedVector3Array()
		var parent: Node3D = view.get_parent_node_3d()
		ClipGeometry.tris(view, parent.global_transform if parent != null else Transform3D.IDENTITY, corners)
		if corners.is_empty():
			continue
		var solid: Dictionary = ClipGeometry.solids({String(view.name): corners}, 4.0)
		_set_cache[key] = [at, solid[String(view.name)]]
		out[String(view.name)] = solid[String(view.name)]
	return out

func _finish(flow: EndFlow) -> void:
	var gaps: Array = _face_gap.keys()
	gaps.sort()
	for key: String in gaps:
		print("CLIP_INFO ending face gap %s %.1f cm at %.1f s" % [key, float(_face_gap[key][0]), float(_face_gap[key][1])])
	var keys: Array = _found.keys()
	keys.sort()
	for key: String in keys:
		var row: Array = _found[key]
		var p: Vector3 = row[1]
		print("CLIP ending %s %.0f,%.0f,%.0f %s at %.1f s (%.1f cm)" % [row[3], p.x, p.y, p.z, row[4],
			float(row[2]), float(row[0])])
	print("CLIP_SUMMARY total=%d ending=%d samples=%d" % [keys.size(), keys.size(), _samples])
	flow.main.get_tree().quit(1 if not keys.is_empty() else 0)
