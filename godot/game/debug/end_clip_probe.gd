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
## Set pieces a body or a prop is meant to be in or on: the tub's cash and the
## bundle piles (seats), the lawn.
const SEAT_KEYS: Array[String] = ["lawn", "ground", "pavement"]

var _next: float = 0.0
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
		# Body into body (bodies sit, lie and lean on the set's seats, tub and
		# pile by design, so body into set pieces is not checked).
		for k: int in range(i + 1, shown.size()):
			var hit: Array = ClipGeometry.solids_hit(bodies[i], bodies[k], BODY_TOL)
			_note("%s body %s" % [name, who], "%s hit %s %s" % [hit[2], _who(shown[k]), hit[3]], hit, t)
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
	var keys: Array = _found.keys()
	keys.sort()
	for key: String in keys:
		var row: Array = _found[key]
		var p: Vector3 = row[1]
		print("CLIP ending %s %.0f,%.0f,%.0f %s at %.1f s (%.1f cm)" % [row[3], p.x, p.y, p.z, row[4],
			float(row[2]), float(row[0])])
	print("CLIP_SUMMARY total=%d ending=%d samples=%d" % [keys.size(), keys.size(), _samples])
	flow.main.get_tree().quit(1 if not keys.is_empty() else 0)
