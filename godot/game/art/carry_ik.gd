class_name CarryIK
extends RefCounted
## PT11-1: the two-handed overhead carry, solved per figure at runtime.
##
## PRESENTATION ONLY: it turns arm bones of a drawn figure and says where the
## carried bundle is drawn; nothing in the simulation reads it.
##
## The carry_* clips are baked once on the rest skeleton (build_figure_anims.gd)
## and shared by six bodies with different heads (the kids' are a quarter
## bigger), so their hands ended beside the head with the bundle on the wrists.
## Here, on the figure's OWN posed skeleton, after the clip has been applied:
##   1. the head top is found from the mesh itself (the highest vertices at rest,
##      skinned with this frame's pose, so hair and a crouch are included);
##   2. the bundle's bottom goes CLEARANCE above it, centred over the head;
##   3. each palm centre goes PALM_SINK under the bundle's bottom, under one of
##      its ends (HALF_SPREAD out from the middle, scaled by the drawn height);
##   4. a two-bone solve (upper arm, forearm) puts the wrist there with the elbow
##      out to the side and a little forward; the hand turns palm up, fingers
##      forward and a little in; most of that turn is a roll of the forearm.
## The clavicles keep the clip's rotation (relaxed shoulders); only if a wrist
## still cannot reach is its clavicle raised, by at most CLAVICLE_MAX_DEG.

## Bundle bottom over the drawn head top (hair included), world units.
const CLEARANCE: float = 2.0
## Palm centre (half way from the wrist to the knuckles, inside the hand) under
## the bundle's bottom, world units: about half a hand's thickness.
const PALM_SINK: float = 1.0
## Each palm this far out from the bundle's middle at a drawn height of 180.
const HALF_SPREAD: float = 13.0
## The bundle's middle this far ahead of the head top, at 180.
const FORWARD: float = 2.0
## Elbow direction per side: out, up, forward (normalised).
const ELBOW_POLE: Vector3 = Vector3(1.0, -0.1, 0.25)
## The fingers point forward, turned in by this share of "out", raised this much.
const HAND_INWARD: float = 0.55
const HAND_RISE_DEG: float = 4.0
## Share of the hand's palm-up turn taken by a roll of the forearm.
const FOREARM_ROLL: float = 0.7
const CLAVICLE_MAX_DEG: float = 10.0
## A palm this far (world units) under its target counts as out of reach.
const REACH_SLACK: float = 0.2
## The arm is never solved straighter than this share of its length: a locked
## elbow reads stiff, and a straight arm cannot grow (see _solve).
const STRAIGHT_MAX: float = 0.992
## Solve passes per arm (each moves the wrist target by the palm's miss).
const PASSES: int = 5
## How many of the mesh's highest rest vertices stand for the head top.
const CROWN_POINTS: int = 24
const SIDES: Array[String] = ["l", "r"]

## Per mesh: the CROWN_POINTS highest vertices at rest, as skin influences.
static var _crown_cache: Dictionary = {}

var skeleton: Skeleton3D = null
## The drawn height (world units): scales HALF_SPREAD and FORWARD.
var height: float = 180.0
## The last solve's bundle bottom centre, in skeleton space (INF: none yet).
var _base_local: Vector3 = Vector3.INF
## Per side: clavicle, upper arm, forearm, hand, middle_01.
var _chain: Dictionary = {}
var _head: int = -1
## The shaped model: its +Z is the way the figure faces.
var _art: Node3D = null
## Hand-local length axis and palm normal per side.
var _axis_local: Dictionary = {}
var _palm_local: Dictionary = {}
## Crown influences for each skinned mesh: [bone indices, weights, points].
var _crown: Array = []

## A solver for `art` (a shaped figure) with `bones`; null when the skeleton
## lacks the bones the carry needs. `drawn_height` is the member's height.
static func make(art: Node3D, bones: Skeleton3D, drawn_height: float) -> CarryIK:
	if bones == null:
		return null
	var made: CarryIK = CarryIK.new()
	made.skeleton = bones
	made.height = drawn_height
	for side: String in SIDES:
		var ids: PackedInt32Array = PackedInt32Array()
		for bone: String in ["clavicle_", "upperarm_", "lowerarm_", "hand_", "middle_01_"]:
			var at: int = bones.find_bone(bone + side)
			if at < 0:
				return null
			ids.append(at)
		made._chain[side] = ids
		made._axis_local[side] = bones.get_bone_rest(ids[4]).origin.normalized()
		made._palm_local[side] = _palm_normal(bones, side)
	made._head = bones.find_bone("Head")
	if made._head < 0:
		return null
	# Forward is the figure's own facing (+Z of the shaped model), taken each
	# solve: the rig's rest pose stands mid-stride with the shoulders turned
	# ~10 deg, so neither the feet nor the shoulders at rest give it.
	made._art = art
	for found: Node in art.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = found as MeshInstance3D
		if view.skin != null and view.mesh != null:
			made._crown.append(_crown_of(view, bones))
	if made._crown.is_empty():
		return null
	return made

## The palm's normal in the hand bone's own space (build_figure_anims.gd
## _palm_normal): across the knuckles crossed with the hand's length, on the
## side the thumb's tip curls toward.
static func _palm_normal(bones: Skeleton3D, side: String) -> Vector3:
	var index: int = bones.find_bone("index_01_" + side)
	var pinky: int = bones.find_bone("pinky_01_" + side)
	var middle: int = bones.find_bone("middle_01_" + side)
	if index < 0 or pinky < 0 or middle < 0:
		return Vector3.FORWARD
	var across: Vector3 = bones.get_bone_rest(index).origin - bones.get_bone_rest(pinky).origin
	var n: Vector3 = bones.get_bone_rest(middle).origin.normalized().cross(across).normalized()
	var thumb: Transform3D = Transform3D.IDENTITY
	for bone: String in ["thumb_01_", "thumb_02_", "thumb_03_", "thumb_04_leaf_"]:
		var b: int = bones.find_bone(bone + side)
		if b >= 0:
			thumb = thumb * bones.get_bone_rest(b)
	return n * (1.0 if n.dot(thumb.origin.normalized()) >= 0.0 else -1.0)

## The highest CROWN_POINTS vertices of `view`'s mesh at rest, as influences
## (bone, weight, the vertex in that bone's bind space). Cached per mesh.
static func _crown_of(view: MeshInstance3D, bones: Skeleton3D) -> Array:
	var key: int = view.mesh.get_instance_id()
	if _crown_cache.has(key):
		return _crown_cache[key]
	var skin: Skin = view.skin
	var bind_bone: PackedInt32Array = PackedInt32Array()
	for i: int in skin.get_bind_count():
		var b: int = skin.get_bind_bone(i)
		if b < 0:
			b = bones.find_bone(skin.get_bind_name(i))
		bind_bone.append(b)
	# The highest vertices first: (y, surface, index).
	var best: Array = []
	for s: int in view.mesh.get_surface_count():
		var verts: PackedVector3Array = view.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v: int in verts.size():
			var y: float = verts[v].y
			if best.size() < CROWN_POINTS or y > best[best.size() - 1][0]:
				best.append([y, s, v])
				best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
				if best.size() > CROWN_POINTS:
					best.resize(CROWN_POINTS)
	var ids: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	var points: PackedVector3Array = PackedVector3Array()
	var counts: PackedInt32Array = PackedInt32Array()
	var arrays_of: Dictionary = {}
	for row: Array in best:
		var s: int = row[1]
		if not arrays_of.has(s):
			arrays_of[s] = view.mesh.surface_get_arrays(s)
		var arrays: Array = arrays_of[s]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bone_ix: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var bone_w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per: int = bone_ix.size() / maxi(verts.size(), 1)
		var v: int = row[2]
		var n: int = 0
		for k: int in per:
			var w: float = bone_w[v * per + k]
			var bind: int = bone_ix[v * per + k]
			if w <= 0.0 or bind >= bind_bone.size() or bind_bone[bind] < 0:
				continue
			ids.append(bind_bone[bind])
			weights.append(w)
			points.append(skin.get_bind_pose(bind) * verts[v])
			n += 1
		counts.append(n)
	var made: Array = [ids, weights, points, counts]
	_crown_cache[key] = made
	return made

## The drawn head top this frame, skeleton space: the highest of the crown
## vertices skinned with the current pose (measured along `up`).
func crown(up: Vector3) -> Vector3:
	var top: Vector3 = Vector3.INF
	var top_h: float = -INF
	var poses: Dictionary = {}
	for mesh: Array in _crown:
		var ids: PackedInt32Array = mesh[0]
		var weights: PackedFloat32Array = mesh[1]
		var points: PackedVector3Array = mesh[2]
		var counts: PackedInt32Array = mesh[3]
		var at: int = 0
		for n: int in counts:
			var p: Vector3 = Vector3.ZERO
			var total: float = 0.0
			for k: int in n:
				var b: int = ids[at + k]
				if not poses.has(b):
					poses[b] = skeleton.get_bone_global_pose(b)
				p += (poses[b] as Transform3D) * points[at + k] * weights[at + k]
				total += weights[at + k]
			at += n
			if total <= 0.0:
				continue
			p /= total
			if p.dot(up) > top_h:
				top_h = p.dot(up)
				top = p
	return top

## Solves both arms on the pose the clip left, blended by `weight` (0..1), and
## remembers where the bundle's bottom goes. Call after the clip is applied.
func apply(weight: float) -> void:
	if skeleton == null or weight <= 0.0 or not skeleton.is_inside_tree():
		return
	var to_world: Transform3D = skeleton.global_transform
	var to_local: Basis = to_world.basis.inverse()
	var up: Vector3 = (to_local * Vector3.UP).normalized()
	# World units -> skeleton units (the figure is scaled uniformly).
	var unit: float = 1.0 / to_world.basis.get_scale().x
	var facing: Vector3 = to_local * _art.global_transform.basis.z
	var forward: Vector3 = (facing - up * facing.dot(up)).normalized()
	# The left side's "out": square to forward, on the left shoulder's side.
	var left_out: Vector3 = up.cross(forward).normalized()
	var across: Vector3 = skeleton.get_bone_global_pose(_chain["l"][1]).origin \
		- skeleton.get_bone_global_pose(_chain["r"][1]).origin
	if left_out.dot(across) < 0.0:
		left_out = -left_out
	var top: Vector3 = crown(up)
	if top == Vector3.INF:
		return
	var head: Vector3 = skeleton.get_bone_global_pose(_head).origin
	var middle: Vector3 = head + up * (top - head).dot(up)
	var size: float = height / 180.0
	var base: Vector3 = middle + up * CLEARANCE * unit + forward * FORWARD * size * unit
	var before: Dictionary = {}
	for side: String in SIDES:
		var ids: PackedInt32Array = _chain[side]
		before[side] = [skeleton.get_bone_pose_rotation(ids[0]), skeleton.get_bone_pose_rotation(ids[1]),
			skeleton.get_bone_pose_rotation(ids[2]), skeleton.get_bone_pose_rotation(ids[3])]
	_solve_both(base, up, forward, left_out, size, unit)
	# A body whose arms cannot reach over its hair (the boys' mohawk spikes stand
	# 5-6 cm over the scalp) holds the bundle where its palms do reach: the base
	# comes down to the lower palm and both arms are solved again from the clip's
	# pose, so both palms sit under it and the spike tips are inside the bundle.
	var short: float = 0.0
	for side: String in SIDES:
		short = maxf(short, (base - up * PALM_SINK * unit - palm_centre(side)).dot(up))
	if short > REACH_SLACK * unit:
		base -= up * short
		_restore(before)
		_solve_both(base, up, forward, left_out, size, unit)
	# A nearly straight arm can end its palm a little high; the bundle never
	# sinks into a hand: it rests on the higher palm.
	var over: float = -INF
	for side: String in SIDES:
		over = maxf(over, (palm_centre(side) - (base - up * PALM_SINK * unit)).dot(up))
	if over > REACH_SLACK * unit:
		base += up * over
	if weight < 1.0:
		for side: String in SIDES:
			var ids: PackedInt32Array = _chain[side]
			var was: Array = before[side]
			for i: int in 4:
				skeleton.set_bone_pose_rotation(ids[i],
					(was[i] as Quaternion).slerp(skeleton.get_bone_pose_rotation(ids[i]), weight))
	_base_local = base
	if weight < 1.0:
		# Blended: the bundle follows the hands part way (hands_point + 3 was
		# where it sat before this solve existed).
		var wrists: Vector3 = (skeleton.get_bone_global_pose(_chain["l"][3]).origin
			+ skeleton.get_bone_global_pose(_chain["r"][3]).origin) * 0.5 + up * 3.0 * unit
		_base_local = wrists.lerp(base, weight)

func _solve_both(base: Vector3, up: Vector3, forward: Vector3, left_out: Vector3, size: float,
		unit: float) -> void:
	for side: String in SIDES:
		var out: Vector3 = left_out if side == "l" else -left_out
		var palm: Vector3 = base + out * HALF_SPREAD * size * unit - up * PALM_SINK * unit
		_solve(side, palm, up, forward, out)

## Puts the four arm bones of each side back to the rotations in `was`.
func _restore(was: Dictionary) -> void:
	for side: String in SIDES:
		var ids: PackedInt32Array = _chain[side]
		var rotations: Array = was[side]
		for i: int in 4:
			skeleton.set_bone_pose_rotation(ids[i], rotations[i] as Quaternion)

## Where the bundle's bottom centre is drawn, world space (INF: no solve yet).
func base_point() -> Vector3:
	if _base_local == Vector3.INF or skeleton == null:
		return Vector3.INF
	return skeleton.global_transform * _base_local

## The palm centre of one side this frame, skeleton space: half way from the
## wrist to the middle finger's knuckle.
func palm_centre(side: String) -> Vector3:
	var ids: PackedInt32Array = _chain[side]
	return (skeleton.get_bone_global_pose(ids[3]).origin + skeleton.get_bone_global_pose(ids[4]).origin) * 0.5

## The palm's facing this frame, skeleton space (unit).
func palm_normal(side: String) -> Vector3:
	var hand: Basis = skeleton.get_bone_global_pose(_chain[side][3]).basis
	return (hand.inverse().transposed() * (_palm_local[side] as Vector3)).normalized()

## Clavicle rotation now against `was` (the clip's), degrees.
func clavicle_change(side: String, was: Quaternion) -> float:
	return rad_to_deg(skeleton.get_bone_pose_rotation(_chain[side][0]).angle_to(was))

func _solve(side: String, palm: Vector3, up: Vector3, forward: Vector3, out: Vector3) -> void:
	var ids: PackedInt32Array = _chain[side]
	var aim: Vector3 = (forward - out * HAND_INWARD).normalized()
	var rise: float = deg_to_rad(HAND_RISE_DEG)
	aim = (aim * cos(rise) + up * sin(rise)).normalized()
	# The wrist target allows for where the palm centre sits on the hand; after
	# each pass it moves by what the palm still misses (the hand's turn shifts it).
	var wrist: Vector3 = palm - _palm_offset(side, aim, up)
	var clip_clavicle: Quaternion = skeleton.get_bone_pose_rotation(ids[0])
	for attempt: int in PASSES:
		var shoulder: Vector3 = skeleton.get_bone_global_pose(ids[1]).origin
		var elbow: Vector3 = skeleton.get_bone_global_pose(ids[2]).origin
		var hand: Vector3 = skeleton.get_bone_global_pose(ids[3]).origin
		var l1: float = shoulder.distance_to(elbow)
		var l2: float = elbow.distance_to(hand)
		if attempt == 0 and shoulder.distance_to(wrist) > (l1 + l2) * STRAIGHT_MAX:
			_raise_clavicle(side, wrist, l1 + l2, up, clip_clavicle)
			shoulder = skeleton.get_bone_global_pose(ids[1]).origin
		var reach: Vector3 = wrist - shoulder
		var d: float = clampf(reach.length(), absf(l1 - l2) + 0.001, (l1 + l2) * STRAIGHT_MAX)
		var u: Vector3 = reach.normalized()
		var pole: Vector3 = (out * ELBOW_POLE.x + up * ELBOW_POLE.y + forward * ELBOW_POLE.z)
		var v: Vector3 = (pole - u * pole.dot(u)).normalized()
		var a: float = acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
		var elbow_to: Vector3 = shoulder + l1 * (u * cos(a) + v * sin(a))
		_aim(ids[1], ids[2], elbow_to - shoulder)
		elbow = skeleton.get_bone_global_pose(ids[2]).origin
		_aim(ids[2], ids[3], shoulder + u * d - elbow)
		_orient_hand(side, aim, up)
		if reach.length() >= (l1 + l2) * STRAIGHT_MAX:
			# Out of reach: the elbow keeps a slight bend and the target is not
			# moved (that would only swing the arm up and in). The next pass
			# measures the arm again: under a non-uniform upper-arm scale (mom's
			# 1.1 x 1.22) a bent forearm is longer, so it may reach then; if not,
			# apply() lowers the bundle to what the palms reach.
			continue
		wrist += palm - palm_centre(side)

## The palm centre's offset from the wrist with the hand turned to `aim`, palm `up`.
func _palm_offset(side: String, aim: Vector3, up: Vector3) -> Vector3:
	var ids: PackedInt32Array = _chain[side]
	var wrist: Vector3 = skeleton.get_bone_global_pose(ids[3]).origin
	var knuckle: Vector3 = skeleton.get_bone_global_pose(ids[4]).origin
	var length: float = wrist.distance_to(knuckle) * 0.5
	# Along the aim; the palm centre is on the bone line, so no sideways part.
	var _unused: Vector3 = up
	return aim * length

## Turns `bone` (in its parent's frame) so the direction to `child` becomes `want`.
func _aim(bone: int, child: int, want: Vector3) -> void:
	var parent: int = skeleton.get_bone_parent(bone)
	var frame: Basis = skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var inverse: Basis = frame.inverse()
	var now: Vector3 = skeleton.get_bone_global_pose(child).origin - skeleton.get_bone_global_pose(bone).origin
	var a: Vector3 = (inverse * now).normalized()
	var b: Vector3 = (inverse * want).normalized()
	if a.is_zero_approx() or b.is_zero_approx() or a.dot(b) > 0.999999:
		return
	skeleton.set_bone_pose_rotation(bone, (Quaternion(a, b) * skeleton.get_bone_pose_rotation(bone)).normalized())

## The hand palm `up`, fingers along `aim`; FOREARM_ROLL of the twist about the
## forearm's length is taken by the forearm.
func _orient_hand(side: String, aim: Vector3, up: Vector3) -> void:
	var ids: PackedInt32Array = _chain[side]
	var fore: Basis = skeleton.get_bone_global_pose(ids[2]).basis
	var inverse: Basis = fore.inverse()
	var scale: Vector3 = skeleton.get_bone_pose_scale(ids[3])
	var a_dst: Vector3 = (inverse * aim).normalized()
	var u_dst: Vector3 = inverse * up
	u_dst = (u_dst - a_dst * u_dst.dot(a_dst)).normalized()
	var a_src: Vector3 = ((_axis_local[side] as Vector3) * scale).normalized()
	var u_src: Vector3 = (_palm_local[side] as Vector3) / scale
	u_src = (u_src - a_src * u_src.dot(a_src)).normalized()
	var src: Basis = Basis(a_src, u_src, a_src.cross(u_src))
	var dst: Basis = Basis(a_dst, u_dst, a_dst.cross(u_dst))
	var turn: Quaternion = (dst * src.transposed()).get_rotation_quaternion()
	# Twist about the forearm's own length (local, towards the hand).
	var t: Vector3 = skeleton.get_bone_pose_position(ids[3]).normalized()
	var along: Vector3 = t * Vector3(turn.x, turn.y, turn.z).dot(t)
	var twist: Quaternion = Quaternion(along.x, along.y, along.z, turn.w)
	if twist.length_squared() < 1e-8:
		twist = Quaternion.IDENTITY
	twist = twist.normalized()
	var share: Quaternion = Quaternion.IDENTITY.slerp(twist, FOREARM_ROLL)
	skeleton.set_bone_pose_rotation(ids[2], (skeleton.get_bone_pose_rotation(ids[2]) * share).normalized())
	skeleton.set_bone_pose_rotation(ids[3], (share.inverse() * turn).normalized())

## Raises the clavicle from the clip's rotation `start` (at most CLAVICLE_MAX_DEG)
## until the shoulder is within `reach` of `wrist`, if that is possible at all.
func _raise_clavicle(side: String, wrist: Vector3, reach: float, up: Vector3, start: Quaternion) -> void:
	var ids: PackedInt32Array = _chain[side]
	var clav: int = ids[0]
	skeleton.set_bone_pose_rotation(clav, start)
	var parent: int = skeleton.get_bone_parent(clav)
	var frame: Basis = skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var root: Vector3 = skeleton.get_bone_global_pose(clav).origin
	var tip: Vector3 = skeleton.get_bone_global_pose(ids[1]).origin
	var arm: Vector3 = tip - root
	var axis_world: Vector3 = arm.cross(up)
	if axis_world.length_squared() < 1e-10:
		return
	# A turn about axis_world lifts the shoulder end (sign chosen to go up).
	var axis: Vector3 = (frame.inverse() * axis_world).normalized()
	for step: int in range(1, int(CLAVICLE_MAX_DEG) + 1):
		var turn: Quaternion = Quaternion(axis, -deg_to_rad(float(step)))
		skeleton.set_bone_pose_rotation(clav, (turn * start).normalized())
		var shoulder: Vector3 = skeleton.get_bone_global_pose(ids[1]).origin
		if shoulder.dot(up) < tip.dot(up):
			turn = Quaternion(axis, deg_to_rad(float(step)))
			skeleton.set_bone_pose_rotation(clav, (turn * start).normalized())
			shoulder = skeleton.get_bone_global_pose(ids[1]).origin
		if shoulder.distance_to(wrist) <= reach * 0.995:
			return
