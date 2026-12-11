extends SceneTree
## P2-1b: puts a body from the Quaternius "Animated low poly men/women" packs
## (their own 42-bone rig) onto the figure skeleton the whole animation set is
## built for (the Universal Animation Library rig in `figure_male.gltf`), so the
## clips, the driver, the wristband and the bone nudges keep working and only
## the mesh changes.
##
##   node autobuild/run_tool.mjs rerig_character -- --src=<abs .fbx>
##        --rig=res://art/characters/figure_male.gltf --out=res://art/characters/x.gltf
##        [--normal-smooth=4] [--egg=1] [--egg-depth-max=1.45] [--kinds=Jacket:trim,Shirt:shirt]
##        [--hair=combover|beehive|bob|mohawk|pigtails_long|pigtails_short] [--hair-height=8]
##        [--belly=9] [--accessory=glasses_mustache|apron|headband|backpack]
##        [--ring-edge=1.2] [--ring-grow=0]
##
## --hair (P2-6) adds plain solid hair shapes on the blank head, painted `hair`
## and rigid on the Head bone; --belly pushes the front of the lower torso out
## by that many cm. --accessory (PT6-12) adds one plain painted accessory: head
## pieces rigid on the Head bone, the backpack on spine_03; the apron (PT11-2)
## is a thin panel cast over the front of the dress, skinned to the dress under it.
##
## --kinds overrides which paint region a source material becomes (exact
## material name -> bare | shirt | trim | trousers | shoes | drop).
##
## In order:
##  1. Poses the source body, through its own skin, into the rig's rest stance:
##     each limb segment is turned (shortest arc, parents first) to point the way
##     the rig's matching segment points. Lengths stay the source's own, so the
##     body keeps its proportions (long limbs, small head, big hands).
##  2. Scales it to the rig's height, feet on the floor, pelvis over the rig's.
##  3. Moves the rig's joints to the posed body's joints (rest ROTATIONS kept, so
##     every clip's local rotations mean what they meant), fingers and leaf bones
##     carried along scaled.
##  4. Rebinds the source weights to the rig's bones by name (`MAP`).
##  5. Paints like `figure_bake.mjs` (vertex colour: bare / shirt / trousers /
##     shoes; anything weighted to a foot is a shoe), drops eyes and hair,
##     projects the head onto a fitted ellipsoid (blank, D2), and shades with
##     normals smoothed over the welded mesh.

const PAINT: Dictionary[String, Color] = {
	"bare": Color8(255, 255, 255),
	"shirt": Color8(160, 174, 190),
	# A second colour on the top (two-tone sleeves, a jacket over a shirt): its
	# own region so the theme can colour it (ArtTheme.OUTFIT_REGIONS, P2-1b).
	"trim": Color8(200, 196, 160),
	"trousers": Color8(128, 122, 116),
	"shoes": Color8(80, 76, 72),
	# P2-6: plain hair shapes. A mid brown, so a figure drawn without the theme's
	# hair colours still has hair; the theme recolours it per member.
	"hair": Color8(122, 86, 58),
	# PT6-12: blond streaks on mom's bob, and the accessories. Each its own
	# region so the theme colours it (ArtTheme.OUTFIT_REGIONS); the baked paint
	# is a plain neutral, so a body drawn without the theme still looks dressed.
	"hair_hi": Color8(214, 190, 120),
	"glasses": Color8(30, 30, 34),
	"mustache": Color8(70, 48, 34),
	"apron": Color8(232, 226, 210),
	"cap": Color8(96, 110, 140),
	"backpack": Color8(110, 96, 80),
}

## Source bone -> rig bone, for the weights. Sides: ".L"/".R" -> "_l"/"_r".
const MAP: Dictionary[String, String] = {
	"Bone": "root", "Body": "pelvis", "Hips": "pelvis", "Abdomen": "spine_01",
	"Torso": "spine_03", "Neck": "neck_01", "Head": "Head", "Head_end": "Head",
	"Shoulder": "clavicle", "UpperArm": "upperarm", "LowerArm": "lowerarm",
	"Palm": "hand", "MiddleHand": "hand", "Fingers": "hand", "Fingers_end": "hand",
	"Thumb1": "hand", "Thumb2": "hand", "Thumb2_end": "hand",
	"UpperLeg": "thigh", "LowerLeg": "calf", "LowerLeg_end": "calf",
	"Foot": "foot", "Foot_end": "foot", "PoleTarget": "root", "PoleTarget_end": "root",
}

## Segments turned to the rig's stance: [source bone, source descendant, rig
## bone, rig descendant, flat]. Flat = only the horizontal direction (the
## source foot lies on the ground from an ankle AT the ground; the rig's foot
## slopes down from an ankle 8 cm up, which would push the toes into the floor).
const ALIGN: Array[Array] = [
	["Abdomen", "Torso", "spine_01", "spine_03", false],
	["Torso", "Neck", "spine_03", "neck_01", false],
	["Neck", "Head", "neck_01", "Head", false],
	["Shoulder.S", "UpperArm.S", "clavicle_s", "upperarm_s", false],
	["UpperArm.S", "LowerArm.S", "upperarm_s", "lowerarm_s", false],
	["LowerArm.S", "Palm.S", "lowerarm_s", "hand_s", false],
	["Palm.S", "Fingers.S", "hand_s", "middle_01_s", false],
	["UpperLeg.S", "LowerLeg.S", "thigh_s", "calf_s", false],
	["LowerLeg.S", "LowerLeg.S_end", "calf_s", "foot_s", false],
	["Foot.S", "Foot.S_end", "foot_s", "ball_leaf_s", true],
]

## Rig joint -> the posed source joint it moves to.
const JOINTS: Dictionary[String, String] = {
	"pelvis": "Body", "spine_01": "Abdomen", "spine_03": "Torso", "neck_01": "Neck",
	"Head": "Head", "clavicle_s": "Shoulder.S", "upperarm_s": "UpperArm.S",
	"lowerarm_s": "LowerArm.S", "hand_s": "Palm.S", "thigh_s": "UpperLeg.S",
	"calf_s": "LowerLeg.S", "foot_s": "LowerLeg.S_end",
}

var _opts: Dictionary[String, String] = {}

func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var eq: int = a.find("=")
			_opts[a.substr(2, eq - 2) if eq >= 0 else a.substr(2)] = a.substr(eq + 1) if eq >= 0 else "true"
	quit(_run())

func _read(path: String) -> Node:
	var fbx: bool = path.get_extension().to_lower() == "fbx"
	var reader: GLTFDocument = FBXDocument.new() if fbx else GLTFDocument.new()
	var state: GLTFState = FBXState.new() if fbx else GLTFState.new()
	if reader.append_from_file(path, state) != OK:
		push_error("cannot read %s" % path)
		return null
	return reader.generate_scene(state)

func _run() -> int:
	var src: Node = _read(_opts.get("src", ""))
	var rig_path: String = _opts.get("rig", "res://art/characters/figure_male.gltf")
	var rig: Node = _read(ProjectSettings.globalize_path(rig_path))
	var out: String = _opts.get("out", "")
	if src == null or rig == null or out == "":
		push_error("need --src, --rig and --out")
		return 1
	var smooth_passes: int = int(_opts.get("normal-smooth", "4"))
	var egg: bool = _opts.get("egg", "1") != "0"
	var kinds: Dictionary[String, String] = {}
	for pair: String in _opts.get("kinds", "").split(",", false):
		kinds[pair.get_slice(":", 0)] = pair.get_slice(":", 1)
		if not PAINT.has(pair.get_slice(":", 1)) and pair.get_slice(":", 1) != "drop":
			push_error("--kinds: no paint region %s" % pair.get_slice(":", 1))
			return 1

	# --- The source: bones in bind space, to the scene root.
	var s_view: MeshInstance3D = _find(src, "MeshInstance3D") as MeshInstance3D
	var s_bones: Skeleton3D = s_view.get_node_or_null(s_view.skeleton) as Skeleton3D
	if s_bones == null or s_view.skin == null:
		push_error("source has no skinned mesh")
		return 1
	var s_root: Transform3D = _xf(s_bones)
	var bind: Dictionary[int, Transform3D] = {}  # bone -> bind global (root space)
	for b: int in s_view.skin.get_bind_count():
		var bone: int = s_view.skin.get_bind_bone(b)
		if bone < 0:
			bone = s_bones.find_bone(s_view.skin.get_bind_name(b))
		bind[bone] = s_root * s_view.skin.get_bind_pose(b).affine_inverse()
	var rest: Dictionary[int, Transform3D] = {}
	for b: int in _order(s_bones):
		var parent: int = s_bones.get_bone_parent(b)
		if bind.has(b):
			rest[b] = bind[b]
		elif parent >= 0:
			rest[b] = rest[parent] * s_bones.get_bone_rest(b)
		else:
			rest[b] = s_root * s_bones.get_bone_rest(b)

	# --- The rig: global rest, to the scene root.
	var r_bones: Skeleton3D = _find(rig, "Skeleton3D") as Skeleton3D
	var r_view: MeshInstance3D = _find(rig, "MeshInstance3D") as MeshInstance3D
	var r_root: Transform3D = _xf(r_bones)
	var r_rest: Dictionary[String, Transform3D] = {}
	for b: int in r_bones.get_bone_count():
		r_rest[r_bones.get_bone_name(b)] = r_root * r_bones.get_bone_global_rest(b)
	var r_height: float = (_xf(r_view) * r_view.get_aabb()).end.y
	# Which way each bone's own axes point at rest (root space), for whoever
	# writes bone scales in the theme: only the two axes ACROSS a bone thicken it.
	for bname: String in ["pelvis", "spine_03", "neck_01", "clavicle_l", "upperarm_l", "lowerarm_l"]:
		var b: Basis = r_rest[bname].basis.orthonormalized()
		print("axes: %s x %s y %s z %s" % [bname, b.x.snapped(Vector3.ONE * 0.01),
			b.y.snapped(Vector3.ONE * 0.01), b.z.snapped(Vector3.ONE * 0.01)])

	# --- 1. Pose the source into the rig's stance.
	var aligns: Dictionary[String, Array] = {}
	for row: Array in ALIGN:
		for side: Array in [["L", "l"], ["R", "r"]]:
			aligns[_side(row[0], side)] = [_side(row[1], side), _side(row[2], side), _side(row[3], side), row[4]]
	var posed: Dictionary[int, Transform3D] = {}
	var deferred: Array[int] = []
	for b: int in _order(s_bones):
		var parent: int = s_bones.get_bone_parent(b)
		var bname: String = s_bones.get_bone_name(b)
		# The source's feet hang off the root (an IK rig): placed after the legs,
		# at the shin's end.
		if bname.begins_with("Foot.") or (parent >= 0 and deferred.has(parent)):
			deferred.append(b)
			continue
		_pose_bone(s_bones, b, rest, posed, aligns, r_rest)
	for b: int in deferred:
		var bname: String = s_bones.get_bone_name(b)
		_pose_bone(s_bones, b, rest, posed, aligns, r_rest)
		if bname.begins_with("Foot.") and not bname.ends_with("_end"):
			var shin_end: int = s_bones.find_bone("LowerLeg.%s_end" % bname.substr(5))
			var moved: Transform3D = posed[b]
			moved.origin = posed[shin_end].origin
			posed[b] = moved
	var skinning: Dictionary[int, Transform3D] = {}
	for b: int in posed:
		if rest.has(b):
			skinning[b] = posed[b] * rest[b].affine_inverse()

	# --- Source vertices: skinned into the pose, painted, weights rebound.
	var points: PackedVector3Array = []
	var weights_out: Array[Dictionary] = []  # per corner: rig bone index -> weight
	var colours: PackedColorArray = []
	var head_w: PackedFloat32Array = []
	# PT13-4: per corner, 1 / 2 when it is on the left / right finger block (the
	# source's Fingers bone, which the rig only knows as part of the hand).
	var finger_side: PackedByteArray = []
	var dropped: PackedStringArray = []
	var bind_bone: PackedInt32Array = []
	for b: int in s_view.skin.get_bind_count():
		var bone: int = s_view.skin.get_bind_bone(b)
		bind_bone.append(bone if bone >= 0 else s_bones.find_bone(s_view.skin.get_bind_name(b)))
	# A body with its own scalp (HairBase) has hair strands on top: drop those.
	var has_scalp: bool = false
	for s: int in s_view.mesh.get_surface_count():
		var m: Material = s_view.mesh.surface_get_material(s)
		has_scalp = has_scalp or (m != null and m.resource_name.to_lower().contains("hairbase"))
	for s: int in s_view.mesh.get_surface_count():
		var mat: Material = s_view.mesh.surface_get_material(s)
		var mat_name: String = mat.resource_name if mat != null else "-"
		var kind: String = kinds.get(mat_name, _kind(mat_name))
		if has_scalp and mat_name.to_lower() == "hair":
			kind = "drop"
		if kind == "drop":
			dropped.append(mat_name)
			continue
		var arrays: Array = s_view.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var wts: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var per: int = ids.size() / verts.size()
		if index.is_empty():
			index.resize(verts.size())
			for i: int in verts.size():
				index[i] = i
		for i: int in index:
			var at: Vector3 = Vector3.ZERO
			var rebound: Dictionary = {}
			var on_head: float = 0.0
			var on_foot: float = 0.0
			var top: String = ""  # the source bone with the most weight
			var top_w: float = 0.0
			for k: int in per:
				var w: float = wts[i * per + k]
				if w <= 0.0:
					continue
				var bone: int = bind_bone[ids[i * per + k]]
				at += (skinning[bone] * (s_root * verts[i])) * w
				var src_name: String = s_bones.get_bone_name(bone)
				var to: String = _rig_name(src_name)
				var rb: int = r_bones.find_bone(to)
				rebound[rb] = float(rebound.get(rb, 0.0)) + w
				if src_name.begins_with("Head"):
					on_head += w
				if src_name.begins_with("Foot"):
					on_foot += w
				if w > top_w:
					top_w = w
					top = src_name
			points.append(at)
			# PT13-4: the mitten past the palm (step 2c keeps only its finger part).
			var on_mitten: bool = top.begins_with("MiddleHand.") or top.begins_with("Fingers.")
			finger_side.append(0 if not on_mitten else (1 if top.contains(".L") else 2))
			weights_out.append(rebound)
			# By weight, not material: the men's shoes share the eyes' material.
			colours.append(PAINT["shoes" if on_foot >= 0.5 else kind])
			head_w.append(on_head)

	# --- 2. Scale to the rig's height, feet down, pelvis over the rig's pelvis.
	var low: Vector3 = Vector3(INF, INF, INF)
	var high: Vector3 = -low
	for p: Vector3 in points:
		low = low.min(p)
		high = high.max(p)
	var scale: float = r_height / (high.y - low.y)
	var body: Vector3 = posed[s_bones.find_bone("Body")].origin
	var shift: Vector3 = Vector3(r_rest["pelvis"].origin.x - body.x * scale, -low.y * scale,
		r_rest["pelvis"].origin.z - body.z * scale)
	for i: int in points.size():
		points[i] = points[i] * scale + shift
	var joint: Dictionary[String, Vector3] = {}
	for b: int in posed:
		joint[s_bones.get_bone_name(b)] = posed[b].origin * scale + shift

	# Which way the body faces along z: toes ahead of the ankle, by the joints and
	# by the mesh (they must agree, or hair and belly would go on the back).
	var cm: float = r_height / 180.0
	var toe_z: float = joint["Foot.L_end"].z - joint["Foot.L"].z
	var foot_bone: int = r_bones.find_bone("foot_l")
	var foot_sum: float = 0.0
	var foot_n: int = 0
	for i: int in points.size():
		if float(weights_out[i].get(foot_bone, 0.0)) >= 0.5:
			foot_sum += points[i].z
			foot_n += 1
	var mesh_z: float = (foot_sum / foot_n - joint["LowerLeg.L_end"].z) if foot_n > 0 else 0.0
	var fwd: float = 1.0 if mesh_z >= 0.0 else -1.0
	print("facing: z %+.0f (toes %.2f by joints, %.2f by mesh), 1 cm = %.4f" % [fwd, toe_z, mesh_z, cm])
	if (_opts.has("hair") or _opts.has("belly")) and (absf(mesh_z) < 0.5 * cm or toe_z * mesh_z < 0.0):
		push_error("cannot tell which way the body faces")
		return 1

	# --- 2c. Fingers (PT13-4, --hands=fingers): the source's mitten finger block
	# goes and three low boxes replace it, a web across the knuckles and two
	# grouped fingers (index + middle on the thumb's side, ring + little), built
	# from the block's own extents. The thumb stays as modelled. Placed in step 5e.
	_finger_parts.clear()
	# --hands=round (the pick, PT13-4 REVIEW): the mitten stays, its finger block
	# tapered toward the tip, so the hand ends rounded instead of a flat slab.
	if _opts.get("hands", "mitten") == "round":
		var moved: int = 0
		for side: int in [1, 2]:
			moved += _round_mitten(points, finger_side, side, joint, cm, "L" if side == 1 else "R")
		print("hands: round mitten, %d corners tapered" % moved)
	if _opts.get("hands", "mitten") == "fingers":
		# The mitten's vertex rows (dad, cm along the fingers from the knuckle
		# joint): palm -17..-8, a row at -6, the knuckle row at -1..1, the tip
		# row at 5..7. The finger block is the knuckle row and on.
		for i: int in points.size():
			if finger_side[i] == 0:
				continue
			var cap: String = "L" if finger_side[i] == 1 else "R"
			var kn: Vector3 = joint["Fingers.%s" % cap]
			if (points[i] - kn).dot(_finger_axis(joint, cap)) < -3.0 * cm:
				finger_side[i] = 0
		var gone: PackedByteArray = []
		gone.resize(points.size() / 3)
		var removed: int = 0
		for side: int in [1, 2]:
			var cap: String = "L" if side == 1 else "R"
			if not _plan_fingers(points, finger_side, side, joint, cm, cap):
				push_error("--hands: no finger block on the %s hand" % cap)
				return 1
			for t: int in points.size() / 3:
				if finger_side[t * 3] == side and finger_side[t * 3 + 1] == side and finger_side[t * 3 + 2] == side:
					gone[t] = 1
					removed += 1
		var p2: PackedVector3Array = []
		var c2: PackedColorArray = []
		var w2: Array[Dictionary] = []
		for t: int in points.size() / 3:
			if gone[t] == 1:
				continue
			for k: int in 3:
				p2.append(points[t * 3 + k])
				c2.append(colours[t * 3 + k])
				w2.append(weights_out[t * 3 + k])
		points = p2
		colours = c2
		weights_out = w2
		print("hands: fingers, %d mitten triangles dropped" % removed)

	# --- 2a. The skirt (PT10-10, --skirt): the dress's cloth below the hips takes
	# new weights, so a stride cannot tear it. The pack weights it to the thigh
	# each corner is nearest, split hard down the middle, so in walk and jog the
	# front and back of the skirt pulled apart between the legs ("mom's dress
	# breaking"). Now each corner hangs partly from the pelvis and partly from both
	# thighs, the share between them eased across the middle; the thighs' share
	# grows toward the hem. The waist keeps its own weights.
	if _opts.get("skirt", "0") != "0":
		var pelvis_b: int = r_bones.find_bone("pelvis")
		var thigh_b: Dictionary[String, int] = {"l": r_bones.find_bone("thigh_l"), "r": r_bones.find_bone("thigh_r")}
		var hip_y: float = joint["UpperLeg.L"].y
		var mid_x: float = (joint["UpperLeg.L"].x + joint["UpperLeg.R"].x) * 0.5
		var leg_x: float = absf(joint["UpperLeg.L"].x - mid_x)
		var l_side: float = signf(joint["UpperLeg.L"].x - mid_x)
		var cloth: Array[int] = []
		var hem_y: float = INF
		for i: int in points.size():
			if colours[i] == PAINT["shirt"] and points[i].y < hip_y + 4.0 * cm:
				cloth.append(i)
				hem_y = minf(hem_y, points[i].y)
		for i: int in cloth:
			var p: Vector3 = points[i]
			var t: float = clampf((hip_y + 4.0 * cm - p.y) / maxf(hip_y + 4.0 * cm - hem_y, cm), 0.0, 1.0)
			var on_l: float = smoothstep(-leg_x, leg_x, (p.x - mid_x) * l_side)
			var share: float = lerpf(0.3, 0.7, t)
			var made: Dictionary = {pelvis_b: 1.0 - share, thigh_b["l"]: share * on_l, thigh_b["r"]: share * (1.0 - on_l)}
			var keep: float = 1.0 - smoothstep(0.0, 0.3, t)
			var mixed: Dictionary = {}
			for rb: int in weights_out[i]:
				mixed[rb] = float(weights_out[i][rb]) * keep
			for rb: int in made:
				mixed[rb] = float(mixed.get(rb, 0.0)) + float(made[rb]) * (1.0 - keep)
			weights_out[i] = mixed
		print("skirt: %d corners reweighted, hips %.1f, hem %.1f, legs %.1f apart" % [
			cloth.size(), hip_y, hem_y, 2.0 * leg_x])

	# --- 2b. The belly (P2-6): the front of the lower torso pushed forward, fading
	# out up, down and to the sides. A bone scale would widen the whole torso.
	var belly: float = float(_opts.get("belly", "0")) * cm
	if belly > 0.0:
		var torso: Array[int] = [r_bones.find_bone("pelvis"), r_bones.find_bone("spine_01"),
			r_bones.find_bone("spine_02"), r_bones.find_bone("spine_03")]
		# Fullest half way between the abdomen and chest joints (about the navel);
		# gone by the hip joints below and the chest above.
		var mid_y: float = lerpf(joint["Abdomen"].y, joint["Torso"].y, 0.5)
		var reach: float = (joint["Torso"].y - joint["Body"].y) * 0.8
		var mid: Vector3 = joint["Body"]
		var half_w: float = 0.0
		var depth: float = 0.0
		var on_torso: PackedFloat32Array = []
		for i: int in points.size():
			var tw: float = 0.0
			for rb: int in torso:
				tw += float(weights_out[i].get(rb, 0.0))
			on_torso.append(tw)
			if tw >= 0.5 and absf(points[i].y - mid_y) < reach * 0.5:
				half_w = maxf(half_w, absf(points[i].x - mid.x))
				depth = maxf(depth, (points[i].z - mid.z) * fwd)
		var moved: int = 0
		for i: int in points.size():
			if on_torso[i] <= 0.0 or half_w <= 0.0 or depth <= 0.0:
				continue
			var p: Vector3 = points[i]
			var gy: float = pow(cos(PI * 0.5 * minf(1.0, absf(p.y - mid_y) / reach)), 2.0)
			var gx: float = cos(PI * 0.5 * minf(1.0, absf(p.x - mid.x) / half_w))
			var gz: float = smoothstep(-0.2, 0.6, (p.z - mid.z) * fwd / depth)
			var push: float = belly * on_torso[i] * gy * gx * gz
			if push <= 0.0:
				continue
			p.z += push * fwd
			p.x += (p.x - mid.x) / half_w * push * 0.25
			points[i] = p
			moved += 1
		print("belly: %.1f out at y %.1f (reach %.1f, half width %.1f, depth %.1f), %d corners moved" % [
			belly, mid_y, reach, half_w, depth, moved])

	# --- 5a. The blank head: an ellipsoid fitted to the head points. The eyes and
	# nose FOLD onto it (their triangles end up back to back), so their smoothed
	# normals cancel and drew a ghost face by shading alone: egged points take
	# the ellipsoid's own normal instead (egg_normal, by egg_w).
	var egg_normal: PackedVector3Array = []
	var egg_w: PackedFloat32Array = []
	var egg_centre: Vector3 = Vector3.ZERO
	var egg_radii: Vector3 = Vector3.ONE
	if egg:
		# The egg's base is below the Head joint, at the chin: these heads hang
		# their jaw ~6 cm under the joint, and an egg fitted from the joint up
		# left the chin crumpled under it like a goatee (P2-1b rerig14).
		var base: float = float(_opts.get("egg-base", "0.035")) * r_height
		var made: Dictionary = _egg_head(points, joint["Head"].y - base, r_height, joint["Head"].z)
		points = made["points"]
		egg_normal = made["normals"]
		egg_w = made["weights"]
		egg_centre = made["centre"]
		egg_radii = made["radii"]
		# The egg is round only while every point on it moves together. These
		# rigs share the face's weights with the neck, so any clip that turns the
		# head against the neck pulled the folded eyes, nose and mouth back out
		# of the egg (the "face smudge" of P2-1b). Egged points follow the Head
		# bone alone, blended in by how far they are on the egg.
		var head_bone: int = r_bones.find_bone("Head")
		for i: int in egg_w.size():
			var w: float = egg_w[i]
			if w <= 0.0:
				continue
			var mixed: Dictionary = {}
			for rb: int in weights_out[i]:
				mixed[rb] = float(weights_out[i][rb]) * (1.0 - w)
			mixed[head_bone] = float(mixed.get(head_bone, 0.0)) + w
			weights_out[i] = mixed
		# The low-poly head is ~130 flat triangles still laid out like the face it
		# had (dense at eyes, nose and mouth). Facets that coarse shadow themselves
		# near the sun's terminator, and the shadow drew the old face (P2-1b
		# rerig11). Each subdivision level splits every triangle touching the egg
		# in four, new points on the egg: facet sag falls 4x per level.
		var levels: int = int(_opts.get("egg-subdiv", "1"))
		for _l: int in levels:
			var soup: Dictionary = _subdivide_egg({"points": points, "colours": colours,
				"weights": weights_out, "egg_normal": egg_normal, "egg_w": egg_w}, made["centre"], made["radii"])
			points = soup["points"]
			colours = soup["colours"]
			weights_out = soup["weights"]
			egg_normal = soup["egg_normal"]
			egg_w = soup["egg_w"]

	# --- 5b'. The neckline (PT13-4): the packs' collar edge follows their
	# triangles (a V in front, points climbing the neck's sides to the jaw, read
	# as sharp collar peaks). Every triangle round the neck is cut along one
	# smooth ring instead: skin above it, the clothing below it.
	if egg and _opts.get("neckline", "round") == "round":
		var cut: Dictionary = _round_neckline({"points": points, "colours": colours,
			"weights": weights_out, "egg_normal": egg_normal, "egg_w": egg_w}, joint, fwd, cm)
		points = cut["points"]
		colours = cut["colours"]
		weights_out = cut["weights"]
		egg_normal = cut["egg_normal"]
		egg_w = cut["egg_w"]

	# --- 5c. Hair (P2-6): closed plain shapes placed from the egg, painted
	# `hair`, every corner on the Head bone alone, shaded with the rest.
	var hair_style: String = _opts.get("hair", "")
	var accessory: String = _opts.get("accessory", "")
	_hc = egg_centre
	_hr = egg_radii
	_hf = fwd
	if (hair_style != "" or accessory != "") and not egg:
		push_error("--hair and --accessory need the egg head")
		return 1
	if hair_style != "":
		_begin_soup("hair", "Head")
		if not _build_hair(hair_style, cm, float(_opts.get("hair-height", "8")) * cm,
				joint["UpperArm.L"].y):
			push_error("--hair: no style %s" % hair_style)
			return 1
		var h_box: AABB = _add_soup(points, colours, weights_out, egg_normal, egg_w, r_bones)
		print("hair: %s, %d triangles, egg centre %s radii %s, hair box %s .. %s, crown %.1f, shoulder %.1f" % [
			hair_style, _hair.size() / 3, egg_centre, egg_radii, h_box.position, h_box.end,
			egg_centre.y + egg_radii.y, joint["UpperArm.L"].y])

	# --- 5d. The accessory (PT6-12).
	if accessory != "":
		_begin_soup(accessory, "Head")
		var repainted: int = 0
		match accessory:
			"glasses_mustache":
				_build_glasses(cm)
				_build_mustache(cm)
			"headband":
				_cur_paint = PAINT["cap"]
				_build_band(1.075)
			"backpack":
				_build_backpack(cm, points, weights_out, r_bones, joint, fwd)
			"apron":
				repainted = _build_apron(cm, points, colours, weights_out, r_bones, joint, fwd)
			_:
				push_error("--accessory: no style %s" % accessory)
				return 1
		var a_box: AABB = _add_soup(points, colours, weights_out, egg_normal, egg_w, r_bones)
		print("accessory: %s, %d triangles added, %d repainted, box %s .. %s" % [
			accessory, _hair.size() / 3, repainted, a_box.position, a_box.end])

	# --- 5e. The finger boxes (PT13-4), rigid on the hand like the mitten they
	# replace, so every clip and the carry solve hold the hand as before.
	if not _finger_parts.is_empty():
		_begin_soup("bare", "hand_l")
		for part: Array in _finger_parts:
			_cur_bone = part[0]
			_frustum(part[1], part[2], part[3], part[4], part[5], part[6])
		var f_box: AABB = _add_soup(points, colours, weights_out, egg_normal, egg_w, r_bones)
		print("hands: %d finger triangles added, box %s .. %s" % [_hair.size() / 3, f_box.position, f_box.end])

	# --- 3. Move the rig's joints.
	var placed: Dictionary[String, Vector3] = {}
	var hand_k: Dictionary[String, float] = {}
	for side: Array in [["L", "l"], ["R", "r"]]:
		var palm: Vector3 = joint["Palm.%s" % side[0]]
		var tips: Vector3 = joint["Fingers.%s" % side[0]]
		var r_hand: String = "hand_%s" % side[1]
		hand_k[side[1]] = palm.distance_to(tips) / r_rest[r_hand].origin.distance_to(r_rest["middle_01_%s" % side[1]].origin)
	for b: int in r_bones.get_bone_count():  # parents come first in this rig
		var bname: String = r_bones.get_bone_name(b)
		var parent: int = r_bones.get_bone_parent(b)
		var side_l: bool = bname.ends_with("_l")
		var key: String = bname.substr(0, bname.length() - 1) + "s" if (side_l or bname.ends_with("_r")) else bname
		var cap: String = "L" if side_l else "R"
		if JOINTS.has(key):
			placed[bname] = joint[JOINTS[key].replace(".S", "." + cap)]
		elif bname == "spine_02":
			var a: Vector3 = r_rest["spine_01"].origin
			var m: Vector3 = r_rest["spine_02"].origin
			var c: Vector3 = r_rest["spine_03"].origin
			placed[bname] = placed["spine_01"].lerp(joint["Torso"], a.distance_to(m) / (a.distance_to(m) + m.distance_to(c)))
		elif parent < 0:
			placed[bname] = r_rest[bname].origin
		else:
			var pname: String = r_bones.get_bone_name(parent)
			var k: float = 1.0
			if bname.contains("index") or bname.contains("middle") or bname.contains("ring") \
					or bname.contains("pinky") or bname.contains("thumb"):
				k = hand_k["l" if side_l else "r"]
			placed[bname] = placed[pname] + (r_rest[bname].origin - r_rest[pname].origin) * k
	var to_skel: Transform3D = r_root.affine_inverse()
	var new_global: Array[Transform3D] = []
	for b: int in r_bones.get_bone_count():
		var g: Transform3D = r_bones.get_bone_global_rest(b)
		new_global.append(Transform3D(g.basis, to_skel * placed[r_bones.get_bone_name(b)]))
	for b: int in r_bones.get_bone_count():
		var parent: int = r_bones.get_bone_parent(b)
		var local: Transform3D = new_global[b] if parent < 0 else new_global[parent].affine_inverse() * new_global[b]
		r_bones.set_bone_rest(b, local)
	r_bones.reset_bone_poses()

	# --- 4/5b. The mesh in the rig's skeleton space, normals smoothed, skin.
	for i: int in points.size():
		points[i] = to_skel * points[i]
	# Triangles folded inside out by the egg (fully on it, facing in) go: they
	# still cast the sun's shadow onto the head, smudging a ghost face.
	if not egg_w.is_empty():
		var kept: PackedInt32Array = []
		var folded: int = 0
		for t: int in points.size() / 3:
			var a: int = t * 3
			if egg_w[a] >= 0.99 and egg_w[a + 1] >= 0.99 and egg_w[a + 2] >= 0.99:
				var face: Vector3 = (points[a + 2] - points[a]).cross(points[a + 1] - points[a])
				var out_n: Vector3 = egg_normal[a] + egg_normal[a + 1] + egg_normal[a + 2]
				if face.dot(to_skel.basis * out_n) <= 0.0:
					folded += 1
					continue
			kept.append_array([a, a + 1, a + 2])
		var p2: PackedVector3Array = []
		var c2: PackedColorArray = []
		var w2: Array[Dictionary] = []
		var en2: PackedVector3Array = []
		var ew2: PackedFloat32Array = []
		for i: int in kept:
			p2.append(points[i])
			c2.append(colours[i])
			w2.append(weights_out[i])
			en2.append(egg_normal[i])
			ew2.append(egg_w[i])
		points = p2
		colours = c2
		weights_out = w2
		egg_normal = en2
		egg_w = ew2
		print("egg: %d folded triangles dropped" % folded)
	var normals: PackedVector3Array = _smooth_normals(points, smooth_passes)
	for i: int in egg_w.size():
		if egg_w[i] > 0.0:
			var round_n: Vector3 = (to_skel.basis * egg_normal[i]).normalized()
			normals[i] = normals[i].lerp(round_n, egg_w[i]).normalized()
	var arrays_out: Array = []
	arrays_out.resize(Mesh.ARRAY_MAX)
	var bones_out: PackedInt32Array = []
	var wts_out: PackedFloat32Array = []
	for i: int in points.size():
		var pairs: Array = []
		for rb: int in weights_out[i]:
			pairs.append([float(weights_out[i][rb]), rb])
		pairs.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		var total: float = 0.0
		for k: int in mini(4, pairs.size()):
			total += pairs[k][0]
		for k: int in 4:
			bones_out.append(pairs[k][1] if k < pairs.size() else 0)
			wts_out.append(pairs[k][0] / total if k < pairs.size() else 0.0)
	arrays_out[Mesh.ARRAY_VERTEX] = points
	arrays_out[Mesh.ARRAY_NORMAL] = normals
	arrays_out[Mesh.ARRAY_COLOR] = colours
	arrays_out[Mesh.ARRAY_BONES] = bones_out
	arrays_out[Mesh.ARRAY_WEIGHTS] = wts_out
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_out)
	var figure_mat: StandardMaterial3D = StandardMaterial3D.new()
	figure_mat.resource_name = "figure"
	figure_mat.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0, figure_mat)
	# Weld identical corners (position, normal, colour, weights) into an index.
	var tool: SurfaceTool = SurfaceTool.new()
	tool.create_from(mesh, 0)
	tool.index()
	mesh = tool.commit()
	mesh.surface_set_material(0, figure_mat)
	var skin: Skin = Skin.new()
	for b: int in r_bones.get_bone_count():
		skin.add_named_bind(r_bones.get_bone_name(b), new_global[b].affine_inverse())
	r_view.mesh = mesh
	r_view.skin = skin
	r_view.transform = Transform3D.IDENTITY
	if r_view.get_parent() != r_bones:
		push_warning("rig mesh is not a child of its skeleton; the skin is in skeleton space")

	var writer: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if writer.append_from_scene(rig, state) != OK or writer.write_to_filesystem(state, ProjectSettings.globalize_path(out)) != OK:
		push_error("cannot write %s" % out)
		return 1
	_stamp_bin_hash(ProjectSettings.globalize_path(out))
	var leg: float = placed["thigh_l"].distance_to(placed["calf_l"]) + placed["calf_l"].distance_to(placed["foot_l"])
	var r_leg: float = r_rest["thigh_l"].origin.distance_to(r_rest["calf_l"].origin) \
		+ r_rest["calf_l"].origin.distance_to(r_rest["foot_l"].origin)
	print("dropped: %s" % ", ".join(dropped))
	print("wrote %s: %d triangles, height %.1f (rig %.1f), leg %.1f (rig %.1f), head joint %.1f (rig %.1f), hand x%.2f" % [
		out, mesh.surface_get_array_index_len(0) / 3, r_height, r_height, leg, r_leg,
		placed["Head"].y, r_rest["Head"].origin.y, hand_k["l"]])
	src.free()
	rig.free()
	return 0

## Godot re-imports a .gltf only when the .gltf itself changes, so a re-run that
## changed only vertex data never reached the game (P1-5). The buffers' SHA-1
## goes into `asset.extras.bin_sha1`, as `figure_bake.mjs` does.
func _stamp_bin_hash(gltf_path: String) -> void:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(gltf_path))
	var hashing: HashingContext = HashingContext.new()
	hashing.start(HashingContext.HASH_SHA1)
	for buffer: Dictionary in doc.get("buffers", []):
		hashing.update(FileAccess.get_file_as_bytes(gltf_path.get_base_dir().path_join(buffer["uri"])))
	var asset: Dictionary = doc.get("asset", {})
	var extras: Dictionary = asset.get("extras", {})
	extras["bin_sha1"] = hashing.finish().hex_encode()
	asset["extras"] = extras
	doc["asset"] = asset
	var file: FileAccess = FileAccess.open(gltf_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(doc))
	file.close()

# --- Hair (P2-6). Shapes are written in the head's own frame: a point `u` is in
# egg radii from the egg's centre (x across, y up, z toward the face), so 1 on
# an axis is the egg's surface. Everything is a triangle soup in root space.
var _hc: Vector3 = Vector3.ZERO
var _hr: Vector3 = Vector3.ONE
var _hf: float = 1.0
var _hair: PackedVector3Array = []
## PT6-12: each soup corner's paint and bone (hair streaks, accessories).
var _hair_paint: PackedColorArray = []
var _hair_bone: PackedStringArray = []
var _cur_paint: Color = PAINT["hair"]
var _cur_bone: String = "Head"
## PT11-2: corners on "@given" take the weights stored here for their point.
var _given_w: Dictionary = {}

func _begin_soup(paint: String, bone: String) -> void:
	_hair.clear()
	_hair_paint.clear()
	_hair_bone.clear()
	_cur_paint = PAINT.get(paint, PAINT["hair"])
	_cur_bone = bone

## Appends the soup to the body (rigid on each corner's bone); returns its box.
func _add_soup(points: PackedVector3Array, colours: PackedColorArray, weights_out: Array[Dictionary],
		egg_normal: PackedVector3Array, egg_w: PackedFloat32Array, r_bones: Skeleton3D) -> AABB:
	var box: AABB = AABB(_hair[0], Vector3.ZERO) if not _hair.is_empty() else AABB()
	# PT10-10: corners on "@skin" / "@torso" take the weights of the nearest body
	# point (any but head and hands / the torso's own), so a strap lying on the
	# chest bends with the chest's skin instead of riding one bone through it.
	var body_n: int = points.size()
	var skin_ok: PackedByteArray = []
	var torso_ok: PackedByteArray = []
	skin_ok.resize(body_n)
	torso_ok.resize(body_n)
	var head: int = r_bones.find_bone("Head")
	var torso_bones: Array[int] = []
	for bname: String in ["pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r"]:
		torso_bones.append(r_bones.find_bone(bname))
	for i: int in body_n:
		var on_torso: float = 0.0
		var on_hand: float = 0.0
		for rb: int in weights_out[i]:
			var bname: String = r_bones.get_bone_name(rb)
			if torso_bones.has(rb):
				on_torso += float(weights_out[i][rb])
			if bname.begins_with("hand") or bname.begins_with("lowerarm") or bname.begins_with("index") \
					or bname.begins_with("middle") or bname.begins_with("ring") or bname.begins_with("pinky") \
					or bname.begins_with("thumb"):
				on_hand += float(weights_out[i][rb])
		skin_ok[i] = 1 if float(weights_out[i].get(head, 0.0)) < 0.3 and on_hand < 0.3 else 0
		torso_ok[i] = 1 if on_torso >= 0.6 else 0
	var skinned: int = 0
	for i: int in _hair.size():
		points.append(_hair[i])
		colours.append(_hair_paint[i])
		if _hair_bone[i] == "@given" and _given_w.has(_hair[i]):
			weights_out.append((_given_w[_hair[i]] as Dictionary).duplicate())
			skinned += 1
		elif _hair_bone[i].begins_with("@"):
			var allowed: PackedByteArray = torso_ok if _hair_bone[i] == "@torso" else skin_ok
			var best: int = -1
			var near: float = INF
			for j: int in body_n:
				if allowed[j] == 0:
					continue
				var d: float = points[j].distance_squared_to(_hair[i])
				if d < near:
					near = d
					best = j
			weights_out.append(weights_out[best].duplicate() if best >= 0 else {r_bones.find_bone("spine_03"): 1.0})
			skinned += 1
		else:
			weights_out.append({r_bones.find_bone(_hair_bone[i]): 1.0})
		egg_normal.append(Vector3.ZERO)
		egg_w.append(0.0)
		box = box.expand(_hair[i])
	if skinned > 0:
		print("strap: %d corners skinned to the nearest body point" % skinned)
	return box

func _hp(u: Vector3, k: float = 1.0) -> Vector3:
	return _hc + Vector3(u.x * _hr.x, u.y * _hr.y, u.z * _hr.z * _hf) * k

## One triangle, wound so its front faces away from `inside`.
func _tri(a: Vector3, b: Vector3, c: Vector3, inside: Vector3) -> void:
	var face: Vector3 = (c - a).cross(b - a)
	if face.length_squared() < 1e-9:
		return
	if face.dot((a + b + c) / 3.0 - inside) < 0.0:
		_hair.append_array(PackedVector3Array([a, c, b]))
	else:
		_hair.append_array(PackedVector3Array([a, b, c]))
	for _k: int in 3:
		_hair_paint.append(_cur_paint)
		_hair_bone.append(_cur_bone)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3) -> void:
	_tri(a, b, c, inside)
	_tri(a, c, d, inside)

## A layer of hair lying on the egg wherever `on` (unit direction -> 0..1) says:
## a patch of a slightly larger egg whose edge dips under the head's surface, so
## it needs no rim and leaves no gap.
func _hair_cap(on: Callable, outer: float, rings: int = 12, segs: int = 16) -> void:
	var grid: Array[PackedVector3Array] = []
	var cover: Array[PackedFloat32Array] = []
	for i: int in rings + 1:
		var phi: float = PI * i / rings
		var row: PackedVector3Array = []
		var ms: PackedFloat32Array = []
		for j: int in segs:
			var th: float = TAU * j / segs
			var d: Vector3 = Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var m: float = clampf(on.call(d), 0.0, 1.0)
			row.append(_hp(d, lerpf(0.95, outer, m)))
			ms.append(m)
		grid.append(row)
		cover.append(ms)
	for i: int in rings:
		for j: int in segs:
			var k: int = (j + 1) % segs
			if maxf(maxf(cover[i][j], cover[i][k]), maxf(cover[i + 1][j], cover[i + 1][k])) <= 0.0:
				continue
			_quad(grid[i][j], grid[i][k], grid[i + 1][k], grid[i + 1][j], _hc)

## A strip of hair over the head: side to side (round z, `offset` along z) or
## front to back (round x). Angles are from the crown, in degrees; `lift` (0..1
## along the strip -> root units) raises its top; `top_k` narrows the top.
func _hair_arc(front_to_back: bool, offset: float, half_w: float, from_deg: float, to_deg: float,
		lift: Callable, top_k: float, outer: float, segs: int) -> void:
	var rho: float = sqrt(maxf(0.0, 1.0 - offset * offset))
	var side: Vector3 = Vector3.RIGHT if front_to_back else Vector3.BACK
	var stations: Array[PackedVector3Array] = []  # base l, base r, top r, top l
	for k: int in segs + 1:
		var t: float = float(k) / segs
		var ang: float = deg_to_rad(lerpf(from_deg, to_deg, t))
		var mid: Vector3 = Vector3(rho * sin(ang), rho * cos(ang), offset)
		if front_to_back:
			mid = Vector3(offset, rho * cos(ang), rho * sin(ang))
		var up: Vector3 = (_hp(mid) - _hc).normalized() * float(lift.call(t))
		stations.append(PackedVector3Array([_hp(mid - side * half_w, 0.95), _hp(mid + side * half_w, 0.95),
			_hp(mid + side * half_w * top_k, outer) + up, _hp(mid - side * half_w * top_k, outer) + up]))
	for k: int in segs:
		var a: PackedVector3Array = stations[k]
		var b: PackedVector3Array = stations[k + 1]
		var inside: Vector3 = Vector3.ZERO
		for p: Vector3 in a + b:
			inside += p / 8.0
		_quad(a[0], a[3], b[3], b[0], inside)
		_quad(a[1], a[2], b[2], b[1], inside)
		_quad(a[3], a[2], b[2], b[3], inside)
		if k == 0:
			_quad(a[0], a[1], a[2], a[3], inside)
		if k == segs - 1:
			_quad(b[0], b[1], b[2], b[3], inside)

## A solid egg shape: `radii` along `turn`'s axes, about `at` (root space).
func _hair_blob(at: Vector3, radii: Vector3, turn: Basis, rings: int = 5, segs: int = 8) -> void:
	var grid: Array[PackedVector3Array] = []
	for i: int in rings + 1:
		var phi: float = PI * i / rings
		var row: PackedVector3Array = []
		for j: int in segs:
			var th: float = TAU * j / segs
			row.append(at + turn * (Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th)) * radii))
		grid.append(row)
	for i: int in rings:
		for j: int in segs:
			var k: int = (j + 1) % segs
			_quad(grid[i][j], grid[i][k], grid[i + 1][k], grid[i + 1][j], at)

## A column turned on a lathe: `profile` is [distance along `axis`, radius] rows
## from `base`; the last row closes it to a point.
func _hair_lathe(base: Vector3, axis: Vector3, profile: Array[Vector2], segs: int = 10) -> void:
	var across: Vector3 = axis.cross(Vector3.RIGHT).normalized()
	var other: Vector3 = axis.cross(across).normalized()
	var grid: Array[PackedVector3Array] = []
	for row: Vector2 in profile:
		var ring: PackedVector3Array = []
		for j: int in segs:
			var th: float = TAU * j / segs
			ring.append(base + axis * row.x + (across * cos(th) + other * sin(th)) * row.y)
		grid.append(ring)
	for i: int in profile.size() - 1:
		var inside: Vector3 = base + axis * (profile[i].x + profile[i + 1].x) * 0.5
		for j: int in segs:
			var k: int = (j + 1) % segs
			_quad(grid[i][j], grid[i][k], grid[i + 1][k], grid[i + 1][j], inside)

## Top and back of the head: the hairline runs from the top of the forehead,
## past the ears at the egg's middle height, down to the nape.
func _on_top_back(d: Vector3) -> float:
	return smoothstep(-0.08, 0.08, d.y - (0.55 * d.z + 0.02))

## A horseshoe round the sides and back: none on the forehead or the crown.
func _on_horseshoe(d: Vector3) -> float:
	var low: float = 0.4 * minf(d.z, 0.0) - 0.05
	return smoothstep(low - 0.08, low + 0.08, d.y) * (1.0 - smoothstep(0.42, 0.58, d.y)) \
		* (1.0 - smoothstep(0.2, 0.45, d.z))

func _flat(_t: float) -> float:
	return 0.0

## The five styles (P2-6 brief). `cm` is one centimetre in root units, `height`
## the mohawk's, `shoulder_y` where the long pigtails must stop. False = unknown.
func _build_hair(style: String, cm: float, height: float, shoulder_y: float) -> bool:
	match style:
		"combover":
			_hair_cap(_on_horseshoe, 1.07)
			# Three thin slabs laid across the bald crown, bare head between them.
			for z: float in [0.38, 0.05, -0.28]:
				_hair_arc(false, z, 0.085, -64.0, 64.0, _flat, 1.0, 1.09, 6)
		"beehive":
			# PT2-8: a tall stiff tower, ~34 cm over the crown, fattest two thirds
			# up, a rounded top, leaning back 12 deg.
			_hair_cap(_on_top_back, 1.08)
			var lean: float = deg_to_rad(12.0)
			var axis: Vector3 = Vector3(0.0, cos(lean), -sin(lean) * _hf)
			var top: float = 0.55 * _hr.y
			var r: float = _hr.x
			var profile: Array[Vector2] = [Vector2(0.0, 0.92 * r), Vector2(top + 3.0 * cm, 0.96 * r),
				Vector2(top + 12.0 * cm, 1.01 * r), Vector2(top + 19.0 * cm, 1.05 * r),
				Vector2(top + 25.0 * cm, 1.0 * r), Vector2(top + 28.5 * cm, 0.9 * r),
				Vector2(top + 31.0 * cm, 0.72 * r), Vector2(top + 32.8 * cm, 0.46 * r),
				Vector2(top + 33.7 * cm, 0.22 * r), Vector2(top + 34.0 * cm, 0.0)]
			_hair_lathe(_hp(Vector3(0.0, 0.45, -0.12)), axis, profile, 12)
		"bob":
			_build_bob(cm)
		"mohawk":
			# One ridge down the middle, top of the forehead to the nape, no cap.
			# PT2-8: a wider base (0.24 -> 0.32), height from --hair-height.
			# PT4-8 REDO: base half-width from --hair-width (egg radii), so the
			# younger boy's can be narrower than the elder boy's.
			# PT10-10: the strip still read as one smooth dark shape (a beanie from
			# behind). Now a low strip lying on the scalp plus a row of chunky
			# tufts of uneven height, lean and twist along it: hair, not a fin.
			var half_w: float = float(_opts.get("hair-width", "0.32"))
			_build_mohawk_tufts(cm, height, half_w)
		"pigtails_long":
			_hair_cap(_on_top_back, 1.05)
			# PT2-8: two shabby, uneven bunches from behind the ears. One side
			# hangs to just above the shoulder nearly straight; the other is
			# thinner and splays out. Each is two offset blobs.
			# PT4-8 REDO: the short side splays 38 deg (was 22) and is 30 %
			# shorter than the long side, so the two differ from the front.
			# (The member's Head scale in the theme stretches them ~17 % further down.)
			var top_y: float = _hc.y + 0.2 * _hr.y
			var full: float = top_y - (shoulder_y + 8.0 * cm)
			# [side, length k, tilt deg, radius k, wobble cm]
			for row: Array in [[-1.0, 1.0, 6.0, 1.08, 0.8], [1.0, 0.7, 38.0, 0.82, -0.9]]:
				var s: float = row[0]
				var pivot: Vector3 = _hp(Vector3(s * 0.85, 0.0, -0.45))
				pivot.x += s * 1.0 * cm
				pivot.y = top_y
				var length: float = full * float(row[1])
				var tilt: float = deg_to_rad(float(row[2])) * s
				var k: float = row[3]
				var down: Vector3 = Basis(Vector3.BACK, tilt) * Vector3.DOWN
				_hair_blob(pivot + down * length * 0.3, Vector3(2.8 * cm * k, length * 0.33, 3.0 * cm * k),
					Basis(Vector3.BACK, tilt))
				# The lower blob kinks a little further out and back.
				var tilt2: float = tilt + deg_to_rad(7.0) * s
				var down2: Vector3 = Basis(Vector3.BACK, tilt2) * Vector3.DOWN
				var low: Vector3 = pivot + down * length * 0.5 + down2 * length * 0.22
				low += Vector3(s * float(row[4]) * cm, 0.0, -0.6 * cm * _hf)
				_hair_blob(low, Vector3(2.5 * cm * k, length * 0.27, 2.7 * cm * k), Basis(Vector3.BACK, tilt2))
				var tip: Vector3 = low + down2 * length * 0.27
				print("pigtail %s: length %.1f cm, tilt %.0f deg, tip %.1f cm out from the head centre, %.1f cm below it" % [
					"L" if s < 0.0 else "R", length / cm, rad_to_deg(absf(tilt)),
					absf(tip.x - _hc.x) / cm, (_hc.y - tip.y) / cm])
		"pigtails_short":
			_hair_cap(_on_top_back, 1.05)
			# PT2-8: two short, uneven bunches set high: one sticks out 25 deg up,
			# the other sits a little lower, nearly flat (5 deg) and 30 % shorter.
			# Each is a bunch plus a smaller tuft kinked off its tip.
			# [side, up deg, length k, root height]
			for row: Array in [[-1.0, 25.0, 1.0, 0.42], [1.0, 5.0, 0.7, 0.34]]:
				var s: float = row[0]
				var up: float = row[1]
				var k: float = row[2]
				var out: Vector3 = Vector3(s * cos(deg_to_rad(up)), sin(deg_to_rad(up)), 0.0)
				var at: Vector3 = _hp(Vector3(s * 0.88, float(row[3]), -0.1)) + out * 4.0 * cm * k
				# The blob's long (y) axis is turned to lie along `out`.
				_hair_blob(at, Vector3(3.8 * cm, 5.5 * cm * k, 3.8 * cm),
					Basis(Vector3.BACK, -s * deg_to_rad(90.0 - up)))
				var up2: float = up - 18.0
				var out2: Vector3 = Vector3(s * cos(deg_to_rad(up2)), sin(deg_to_rad(up2)), 0.0)
				var tip: Vector3 = at + out * 4.2 * cm * k + out2 * 2.2 * cm + Vector3(0.0, 0.0, -0.8 * cm * _hf)
				_hair_blob(tip, Vector3(2.4 * cm, 3.2 * cm * k, 2.6 * cm),
					Basis(Vector3.BACK, -s * deg_to_rad(90.0 - up2)))
		_:
			return false
	return true

## PT10-10: the boys' mohawk. A fixed table (no RNG, so a rebake gives the same
## hair): [angle from the crown, degrees, + toward the face; height k; lean back,
## degrees; lean to the side, degrees; width k; twist, degrees]. The front tuft
## comes up just behind the sweatband's top edge; the last lies low at the back.
const MOHAWK_TUFTS: Array[Array] = [
	[44.0, 0.75, 18.0, -7.0, 0.9, 12.0],
	[22.0, 1.1, 26.0, 6.0, 1.0, -10.0],
	[0.0, 0.95, 30.0, -4.0, 1.05, 8.0],
	[-23.0, 1.15, 36.0, 8.0, 1.0, -14.0],
	[-48.0, 0.85, 44.0, -6.0, 0.95, 6.0],
	[-74.0, 0.55, 55.0, 4.0, 0.85, -8.0],
]

## Redo (first frames): round blobs 3-6 cm tall read as a row of beads along the
## scalp. Each tuft is now a flattened pointed spike, 1.7x taller, on a raised
## strip, so the row reads as one mohawk of chunky, uneven spikes.
const MOHAWK_TUFT_K: float = 1.7

func _build_mohawk_tufts(cm: float, height: float, half_w: float) -> void:
	# The strip under the tufts: stands ~1.5 cm off the scalp, as wide as they are.
	_hair_arc(true, 0.0, half_w * 0.9, 52.0, -100.0, _flat, 0.9, 1.12, 8)
	var across: float = half_w * _hr.x * 0.85
	var tops: PackedStringArray = []
	for row: Array in MOHAWK_TUFTS:
		var ang: float = deg_to_rad(float(row[0]))
		var dir: Vector3 = Vector3(0.0, cos(ang), sin(ang))
		var base: Vector3 = _hp(dir)
		var normal: Vector3 = _egg_n(dir)
		# Back = away from the face (-z * _hf); a turn round +x by a positive angle
		# takes +y toward +z, so leaning back is the negative angle times _hf.
		var axis: Vector3 = Basis(Vector3.RIGHT, -deg_to_rad(float(row[2])) * _hf) * normal
		axis = (Basis(Vector3.BACK, deg_to_rad(float(row[3]))) * axis).normalized()
		var h: float = height * float(row[1]) * MOHAWK_TUFT_K
		var x_axis: Vector3 = (Vector3.RIGHT - axis * axis.x).normalized()
		var turn: Basis = Basis(x_axis, axis, x_axis.cross(axis).normalized())
		turn = Basis(axis, deg_to_rad(float(row[5]))) * turn
		_tuft(base - normal * 0.8 * cm, turn, h + 0.8 * cm, across * float(row[4]), 3.6 * cm)
		tops.append("%.1f" % (h / cm))
	print("mohawk: %d tufts, tops %s cm over the scalp, %.1f cm across (head %.1f cm)" % [
		MOHAWK_TUFTS.size(), ", ".join(tops), 2.0 * across / cm, 2.0 * _hr.x / cm])

## PT10-10: one mohawk spike: a cone flattened to `rx` across (turn.x) by `rz`
## along the ridge (turn.z), `h` up turn.y from `base`, bulging a little before
## it narrows to its point. Six sides, so it stays chunky, not round.
func _tuft(base: Vector3, turn: Basis, h: float, rx: float, rz: float) -> void:
	var profile: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.4, 0.82), Vector2(0.75, 0.42)]
	var segs: int = 6
	var rings: Array[PackedVector3Array] = []
	for row: Vector2 in profile:
		var ring: PackedVector3Array = []
		for j: int in segs:
			var th: float = TAU * (j + 0.5) / segs
			ring.append(base + turn * Vector3(cos(th) * rx * row.y, row.x * h, sin(th) * rz * row.y))
		rings.append(ring)
	var tip: Vector3 = base + turn.y * h
	var inside: Vector3 = base + turn.y * h * 0.3
	for i: int in rings.size() - 1:
		for j: int in segs:
			var k: int = (j + 1) % segs
			_quad(rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j], inside)
	for j: int in segs:
		_tri(rings[rings.size() - 1][j], rings[rings.size() - 1][(j + 1) % segs], tip, inside)

## A point in the head's frame (egg radii, z toward the face) on a surface of
## revolution: `rho` out from the head's vertical axis at height `v`, `th` round
## from the front.
func _ring_point(th: float, v: float, rho: float) -> Vector3:
	return _hp(Vector3(sin(th) * rho, v, cos(th) * rho))

## The egg's outward normal (root space) at unit direction `u` of the head frame.
func _egg_n(u: Vector3) -> Vector3:
	var p: Vector3 = _hp(u.normalized()) - _hc
	return Vector3(p.x / (_hr.x * _hr.x), p.y / (_hr.y * _hr.y), p.z / (_hr.z * _hr.z)).normalized()

## The face's surface at (ux, uy) of the head frame, `out` along its normal.
func _face_point(ux: float, uy: float, out: float) -> Vector3:
	var u: Vector3 = Vector3(ux, uy, sqrt(maxf(0.0, 1.0 - ux * ux - uy * uy)))
	return _hp(u) + _egg_n(u) * out

## A horizontal tangent and an up tangent to the egg where its normal is `n`.
func _tangents(n: Vector3) -> Basis:
	var right: Vector3 = Vector3(n.z, 0.0, -n.x).normalized()
	return Basis(right, n.cross(right).normalized(), n)

## A closed box (12 triangles): `half` along `turn`'s axes about `centre`.
func _box(centre: Vector3, half: Vector3, turn: Basis) -> void:
	var c: Array[Vector3] = []
	for i: int in 8:
		c.append(centre + turn * Vector3(half.x * (1.0 if i & 1 else -1.0),
			half.y * (1.0 if i & 2 else -1.0), half.z * (1.0 if i & 4 else -1.0)))
	for f: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		_quad(c[f[0]], c[f[1]], c[f[2]], c[f[3]], centre)

## A bar from `a` to `b`: `width` across along `side`, `thick` the other way.
func _bar(a: Vector3, b: Vector3, width: float, thick: float, side: Vector3) -> void:
	var y: Vector3 = (b - a).normalized()
	var x: Vector3 = (side - side.dot(y) * y).normalized()
	_box((a + b) * 0.5, Vector3(width * 0.5, a.distance_to(b) * 0.5, thick * 0.5), Basis(x, y, x.cross(y)))

## A closed frustum (12 triangles) from `a0` to `a1`: half sizes `h0` / `h1` at
## each end along `x` and `z`.
func _frustum(a0: Vector3, a1: Vector3, h0: Vector2, h1: Vector2, x: Vector3, z: Vector3) -> void:
	var c: Array[Vector3] = []
	for i: int in 8:
		var h: Vector2 = h1 if i & 2 else h0
		c.append((a1 if i & 2 else a0) + x * h.x * (1.0 if i & 1 else -1.0) + z * h.y * (1.0 if i & 4 else -1.0))
	for f: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		_quad(c[f[0]], c[f[1]], c[f[2]], c[f[3]], (a0 + a1) * 0.5)

# --- PT13-4: fingers. Each part: [rig bone, base centre, tip centre, half size at
# the base (across, thick), half size at the tip, across axis, thick axis].
var _finger_parts: Array[Array] = []

## Along the fingers: the knuckle joint to the fingertip joint.
func _finger_axis(joint: Dictionary[String, Vector3], cap: String) -> Vector3:
	var knuckle: Vector3 = joint["Fingers.%s" % cap]
	var tip: String = "Fingers.%s_end" % cap
	var end: Vector3 = joint[tip] if joint.has(tip) else knuckle * 2.0 - joint["Palm.%s" % cap]
	return (end - knuckle).normalized()

## PT13-4: tapers one hand's mitten past the knuckle joint (corners on `side`):
## in the hand's frame (along the fingers, across toward the thumb, through the
## hand) each corner is pulled toward the block's centre line, more the nearer
## the tip: at the tip 70 % across and 65 % through, and the tip row's outer
## corners drawn back 1 cm, so the end reads rounded. Returns the corners moved.
func _round_mitten(points: PackedVector3Array, finger_side: PackedByteArray, side: int,
		joint: Dictionary[String, Vector3], cm: float, cap: String) -> int:
	var knuckle: Vector3 = joint["Fingers.%s" % cap]
	var d: Vector3 = _finger_axis(joint, cap)
	var a: Vector3 = joint["Thumb1.%s" % cap] - joint["Palm.%s" % cap]
	a = (a - a.dot(d) * d).normalized()
	var n: Vector3 = d.cross(a).normalized()
	var idx: PackedInt32Array = []
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = -lo
	for i: int in points.size():
		if finger_side[i] != side:
			continue
		var q: Vector3 = Vector3((points[i] - knuckle).dot(d), (points[i] - knuckle).dot(a), (points[i] - knuckle).dot(n))
		if q.x < -1.5 * cm:
			continue  # the palm and the row before the knuckles stay
		idx.append(i)
		lo = lo.min(q)
		hi = hi.max(q)
	if idx.is_empty():
		return 0
	var start: float = maxf(lo.x, -1.5 * cm)
	var length: float = maxf(hi.x - start, 0.1 * cm)
	var mid_a: float = (lo.y + hi.y) * 0.5
	var mid_n: float = (lo.z + hi.z) * 0.5
	var half_a: float = maxf((hi.y - lo.y) * 0.5, 0.01 * cm)
	for i: int in idx:
		var p: Vector3 = points[i] - knuckle
		var x: float = p.dot(d)
		var u: float = p.dot(a) - mid_a
		var v: float = p.dot(n) - mid_n
		var s: float = clampf((x - start) / length, 0.0, 1.0)
		var s2: float = s * s
		var u2: float = u * (1.0 - 0.30 * s2)
		var v2: float = v * (1.0 - 0.35 * s2)
		# The tip's outer corners come back along the fingers, rounding the end.
		var x2: float = x - cm * s2 * s2 * pow(clampf(absf(u) / half_a, 0.0, 1.0), 2.0)
		points[i] = knuckle + d * x2 + a * (u2 + mid_a) + n * (v2 + mid_n)
	print("hands: %s mitten past the knuckle %.1f long, %.1f wide (cm), %d corners" % [cap, length / cm, 2.0 * half_a / cm, idx.size()])
	return idx.size()

## Plans one hand's finger boxes from the mitten's finger block (the corners on
## `side`), in the hand's own frame: along the fingers (knuckle joint to the
## block's tip), across toward the thumb, and through the hand. Returns false if
## the hand has no finger block.
func _plan_fingers(points: PackedVector3Array, finger_side: PackedByteArray, side: int,
		joint: Dictionary[String, Vector3], cm: float, cap: String) -> bool:
	var block: PackedVector3Array = []
	for i: int in points.size():
		if finger_side[i] == side:
			block.append(points[i])
	if block.size() < 6:
		return false
	var knuckle: Vector3 = joint["Fingers.%s" % cap]
	var d: Vector3 = _finger_axis(joint, cap)
	var a: Vector3 = joint["Thumb1.%s" % cap] - joint["Palm.%s" % cap]
	a = (a - a.dot(d) * d).normalized()
	var n: Vector3 = d.cross(a).normalized()
	var lo: Vector3 = Vector3(INF, INF, INF)  # x along d, y along a, z along n
	var hi: Vector3 = -lo
	for p: Vector3 in block:
		var q: Vector3 = Vector3((p - knuckle).dot(d), (p - knuckle).dot(a), (p - knuckle).dot(n))
		lo = lo.min(q)
		hi = hi.max(q)
	var length: float = hi.x - lo.x
	var width: float = hi.y - lo.y
	var gap: float = maxf(0.5 * cm, 0.1 * width)
	var hv: float = (hi.z - lo.z) * 0.5
	var at: Callable = func(s: float, u: float) -> Vector3:
		return knuckle + d * s + a * u + n * (lo.z + hv)
	var bone: String = "hand_l" if side == 1 else "hand_r"
	# The web: the whole width, from just inside the palm to a third of the way.
	var web_end: float = lo.x + 0.35 * length
	var um: float = (lo.y + hi.y) * 0.5
	_finger_parts.append([bone, at.call(lo.x - 0.8 * cm, um), at.call(web_end, um),
		Vector2(width * 0.5, hv), Vector2(width * 0.5, hv * 0.95), a, n])
	# Index + middle (thumb side), full length; ring + little, a little shorter.
	var g1: Vector2 = Vector2(um + gap * 0.5, hi.y)
	var g2: Vector2 = Vector2(lo.y, um - gap * 0.5)
	for g: Array in [[g1, hi.x], [g2, lo.x + 0.86 * length]]:
		var span: Vector2 = g[0]
		var hu: float = (span.y - span.x) * 0.5
		var uc: float = (span.x + span.y) * 0.5
		_finger_parts.append([bone, at.call(web_end - 0.6 * cm, uc), at.call(float(g[1]), uc),
			Vector2(hu, hv * 0.95), Vector2(hu * 0.8, hv * 0.7), a, n])
	print("hands: %s finger block %d corners, %.1f long, %.1f wide, %.1f thick (cm), gap %.1f" % [
		cap, block.size(), length / cm, width / cm, 2.0 * hv / cm, gap / cm])
	return true

## PT14-4: how many times the front edges crossing the ring are halved before
## the cut, and how far round from the front (cos of the angle) that is done.
const RING_PASSES: int = 3
const RING_FRONT_COS: float = 0.4
## (cm) A front triangle the ring crosses is split while its longest edge is this long.
const RING_EDGE: float = 1.2
## The ring offset of a point (set by `_round_neckline` for `_neck_cut`).
var _ring_f: Callable = func(_p: Vector3) -> float: return 0.0

## An edge's key, the same from both of its triangles.
func _edge_key(p: Vector3, q: Vector3) -> Array:
	return [p, q] if p < q else [q, p]

## PT14-4: every soup triangle with an edge in `split` (keys `_edge_key`) is cut
## at those edges' middles: one edge into 2 triangles, two into 3, three into 4,
## winding kept. A middle is the same from both triangles on the edge (position,
## weights, egg normal and weight halfway), so the surface stays closed; it
## takes its own triangle's paint.
func _split_edges(soup: Dictionary, split: Dictionary) -> Dictionary:
	var points: PackedVector3Array = soup["points"]
	var colours: PackedColorArray = soup["colours"]
	var weights: Array[Dictionary] = soup["weights"]
	var en: PackedVector3Array = soup["egg_normal"]
	var ew: PackedFloat32Array = soup["egg_w"]
	var p_out: PackedVector3Array = []
	var c_out: PackedColorArray = []
	var w_out: Array[Dictionary] = []
	var n_out: PackedVector3Array = []
	var e_out: PackedFloat32Array = []
	for t: int in points.size() / 3:
		var a: int = t * 3
		var c: Array = []
		for k: int in 3:
			c.append([points[a + k], colours[a + k], weights[a + k], en[a + k], ew[a + k]])
		var cuts: Array[bool] = []
		var mids: Array = []
		for k: int in 3:
			var x: Array = c[k]
			var y: Array = c[(k + 1) % 3]
			var cut: bool = split.has(_edge_key(x[0], y[0]))
			cuts.append(cut)
			mids.append(_edge_mid(x, y, colours[a]) if cut else [])
		var n: int = int(cuts[0]) + int(cuts[1]) + int(cuts[2])
		var tris: Array = []
		if n == 0:
			tris.append([c[0], c[1], c[2]])
		elif n == 3:
			tris.append_array([[c[0], mids[0], mids[2]], [mids[0], c[1], mids[1]], [mids[2], mids[1], c[2]],
				[mids[0], mids[1], mids[2]]])
		else:
			# Turn the corners so the cut edges start at corner r.
			var r: int = 0
			for k: int in 3:
				if n == 1 and cuts[k]:
					r = k
				if n == 2 and cuts[k] and cuts[(k + 1) % 3]:
					r = k
			var ca: Array = c[r]
			var cb: Array = c[(r + 1) % 3]
			var cc: Array = c[(r + 2) % 3]
			var mab: Array = mids[r]
			if n == 1:
				tris.append_array([[ca, mab, cc], [mab, cb, cc]])
			else:
				var mbc: Array = mids[(r + 1) % 3]
				tris.append_array([[mab, cb, mbc], [ca, mab, mbc], [ca, mbc, cc]])
		for tri: Array in tris:
			for corner: Array in tri:
				p_out.append(corner[0]); c_out.append(corner[1]); w_out.append(corner[2])
				n_out.append(corner[3]); e_out.append(corner[4])
	return {"points": p_out, "colours": c_out, "weights": w_out, "egg_normal": n_out, "egg_w": e_out}

## The middle of the edge between soup corners [point, colour, weights, egg
## normal, egg weight], canonical in its two ends.
func _edge_mid(x: Array, y: Array, paint: Color) -> Array:
	if (y[0] as Vector3) < (x[0] as Vector3):
		var swap: Array = x
		x = y
		y = swap
	var mixed: Dictionary = {}
	for rb: int in x[2]:
		mixed[rb] = float(x[2][rb]) * 0.5
	for rb: int in y[2]:
		mixed[rb] = float(mixed.get(rb, 0.0)) + float(y[2][rb]) * 0.5
	var n: Vector3 = (x[3] as Vector3).lerp(y[3], 0.5)
	return [(x[0] as Vector3).lerp(y[0], 0.5), paint, mixed, n.normalized() if n.length() > 1e-6 else Vector3.ZERO,
		lerpf(float(x[4]), float(y[4]), 0.5)]

## PT13-4: the neckline cut. Ring height round the neck's centre, at angle `th`
## from the front: low in front, level with the jaw's underside at the sides and
## back (cm above or below the neck joint: front -4.5, sides +0.5, back +0.8).
func _neck_ring_y(neck_y: float, th: float, cm: float) -> float:
	return neck_y + cm * (-0.675 - 2.65 * cos(th) - 1.175 * cos(2.0 * th))

func _round_neckline(soup: Dictionary, joint: Dictionary[String, Vector3], fwd: float, cm: float) -> Dictionary:
	var points: PackedVector3Array = soup["points"]
	var colours: PackedColorArray = soup["colours"]
	var weights: Array[Dictionary] = soup["weights"]
	var en: PackedVector3Array = soup["egg_normal"]
	var ew: PackedFloat32Array = soup["egg_w"]
	var neck: Vector3 = joint["Neck"]
	var head_y: float = joint["Head"].y
	var reach: float = 13.5 * cm
	# The neck's middle: the box of the surface 0-2 cm over the neck joint.
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = -lo
	for p: Vector3 in points:
		if p.y >= neck.y and p.y <= neck.y + 2.0 * cm and Vector2(p.x - neck.x, p.z - neck.z).length() < reach:
			lo = lo.min(Vector2(p.x, p.z))
			hi = hi.max(Vector2(p.x, p.z))
	var centre: Vector2 = (lo + hi) * 0.5
	# How far a point is above the ring (negative: below it).
	_ring_f = func(p: Vector3) -> float:
		var off: Vector2 = Vector2(p.x, p.z) - centre
		return p.y - _neck_ring_y(neck.y, atan2(off.x, off.y * fwd), cm)
	# The zone a triangle is repainted in, judged by its centre (a test on all
	# three corners left the packs' V-necks bare under a band of cloth, read as a
	# ragged collar): within `reach` of the neck, under the head joint, and down
	# to 4 cm under the ring at the sides and back, 16 cm in front (the V's depth).
	var zone: Callable = func(q: Vector3) -> bool:
		var off: Vector2 = Vector2(q.x, q.z) - centre
		var th: float = atan2(off.x, off.y * fwd)
		var depth: float = cm * (4.0 + 12.0 * pow(maxf(0.0, cos(th)), 2.0))
		return off.length() < reach and q.y > _neck_ring_y(neck.y, th, cm) - depth and q.y < head_y
	# PT14-4: the ring's front is a U, but the packs' triangles there are big,
	# so the cut (straight inside each triangle) drew it as a V: the collar's
	# peak. Every edge in the zone's front that crosses the ring is halved first
	# (both triangles on it, so no T-junction), RING_PASSES times; the sides and
	# back of the ring are nearly level, where a straight cut already follows it.
	var refined: int = 0
	# `--ring-edge=cm` per body (a busy body's triangle budget).
	var edge_cm: float = float(_opts.get("ring-edge", str(RING_EDGE)))
	for pass_n: int in RING_PASSES:
		var split: Dictionary = {}
		for t: int in points.size() / 3:
			var a: int = t * 3
			var mid: Vector3 = (points[a] + points[a + 1] + points[a + 2]) / 3.0
			if not zone.call(mid):
				continue
			var above: int = 0
			var longest: float = 0.0
			for k: int in 3:
				above += 1 if float(_ring_f.call(points[a + k])) >= 0.0 else 0
				longest = maxf(longest, points[a + k].distance_to(points[a + (k + 1) % 3]))
			var off: Vector2 = Vector2(mid.x, mid.z) - centre
			if above == 0 or above == 3 or longest < edge_cm * cm or cos(atan2(off.x, off.y * fwd)) <= RING_FRONT_COS:
				continue
			# All three edges: halving only the two the ring crosses never helps
			# when it clips a corner (the cut stays in the corner's piece).
			for k: int in 3:
				split[_edge_key(points[a + k], points[a + (k + 1) % 3])] = true
		if split.is_empty():
			break
		var before: int = points.size() / 3
		var out: Dictionary = _split_edges({"points": points, "colours": colours, "weights": weights,
			"egg_normal": en, "egg_w": ew}, split)
		points = out["points"]
		colours = out["colours"]
		weights = out["weights"]
		en = out["egg_normal"]
		ew = out["egg_w"]
		refined += points.size() / 3 - before
	var f: PackedFloat32Array = []
	for p: Vector3 in points:
		f.append(float(_ring_f.call(p)))
	var bare: Color = PAINT["bare"]
	# Skin under the ring takes the clothing paint most corners in the zone under
	# the ring have (one colour, not each triangle's nearest, which made patches).
	var counts: Dictionary = {}
	for i: int in points.size():
		var c: Color = colours[i]
		if f[i] < 0.0 and c != bare and c != PAINT["shoes"] and c != PAINT["hair"] and zone.call(points[i]):
			counts[c] = int(counts.get(c, 0)) + 1
	var main_cloth: Color = PAINT["shirt"]
	var most: int = 0
	for c: Color in counts:
		if counts[c] > most:
			most = counts[c]
			main_cloth = c
	var near_ok: PackedByteArray = []
	near_ok.resize(points.size())
	for t: int in points.size() / 3:
		var mid: Vector3 = (points[t * 3] + points[t * 3 + 1] + points[t * 3 + 2]) / 3.0
		var ok: int = 1 if zone.call(mid) else 0
		for k: int in 3:
			near_ok[t * 3 + k] = ok
	# PT14-4 REDO: the shirts' packs leave skin triangles just past the zone's
	# floor at the sides of the V, seen as a fleck under the collar. `--ring-grow=N`
	# adds, N times over, every bare triangle wholly under the ring that shares a
	# corner with one already in (only on the bodies that need it: the tank top's
	# bare shoulders must stay bare).
	var grown: int = 0
	for pass_i: int in int(_opts.get("ring-grow", "0")):
		var held: Dictionary = {}
		for t: int in points.size() / 3:
			if near_ok[t * 3] == 1:
				for k: int in 3:
					held[points[t * 3 + k]] = true
		var add: Array[int] = []
		for t: int in points.size() / 3:
			var a: int = t * 3
			if near_ok[a] == 1 or colours[a] != bare or f[a] >= 0.0 or f[a + 1] >= 0.0 or f[a + 2] >= 0.0:
				continue
			if held.has(points[a]) or held.has(points[a + 1]) or held.has(points[a + 2]):
				add.append(a)
		for a: int in add:
			for k: int in 3:
				near_ok[a + k] = 1
		grown += add.size()
	var p_out: PackedVector3Array = []
	var c_out: PackedColorArray = []
	var w_out: Array[Dictionary] = []
	var n_out: PackedVector3Array = []
	var e_out: PackedFloat32Array = []
	var cut_n: int = 0
	var to_skin: int = 0
	var to_cloth: int = 0
	for t: int in points.size() / 3:
		var a: int = t * 3
		var corners: Array = []
		for k: int in 3:
			corners.append([points[a + k], colours[a + k], weights[a + k], en[a + k], ew[a + k], f[a + k]])
		var inside: bool = near_ok[a] == 1 and near_ok[a + 1] == 1 and near_ok[a + 2] == 1
		var paint: Color = colours[a]
		if not inside or paint == PAINT["shoes"] or paint == PAINT["hair"]:
			for c: Array in corners:
				p_out.append(c[0]); c_out.append(c[1]); w_out.append(c[2]); n_out.append(c[3]); e_out.append(c[4])
			continue
		var cloth: Color = paint if paint != bare else main_cloth
		var up: Array[bool] = [f[a] >= 0.0, f[a + 1] >= 0.0, f[a + 2] >= 0.0]
		var pieces: Array = []  # [corners, above]
		if up[0] == up[1] and up[1] == up[2]:
			pieces.append([corners, up[0]])
		else:
			cut_n += 1
			var lone: int = 0
			for k: int in 3:
				if up[k] != up[(k + 1) % 3] and up[k] != up[(k + 2) % 3]:
					lone = k
			var c0: Array = corners[lone]
			var c1: Array = corners[(lone + 1) % 3]
			var c2: Array = corners[(lone + 2) % 3]
			var m01: Array = _neck_cut(c0, c1)
			var m02: Array = _neck_cut(c0, c2)
			pieces.append([[c0, m01, m02], up[lone]])
			pieces.append([[m01, c1, c2], not up[lone]])
			pieces.append([[m01, c2, m02], not up[lone]])
		for piece: Array in pieces:
			var colour: Color = bare if piece[1] else cloth
			if colour != paint:
				if piece[1]:
					to_skin += 1
				else:
					to_cloth += 1
			for c: Array in piece[0]:
				p_out.append(c[0]); c_out.append(colour); w_out.append(c[2]); n_out.append(c[3]); e_out.append(c[4])
	# PT14-4: the check the cut must pass: in the zone, no clothing corner above
	# the ring and no skin corner below it (by more than 0.05 cm).
	var wrong: int = 0
	for t: int in p_out.size() / 3:
		var a: int = t * 3
		if not zone.call((p_out[a] + p_out[a + 1] + p_out[a + 2]) / 3.0) or c_out[a] == PAINT["shoes"] \
				or c_out[a] == PAINT["hair"]:
			continue
		for k: int in 3:
			var off: float = float(_ring_f.call(p_out[a + k]))
			if (c_out[a + k] == bare and off < -0.05 * cm) or (c_out[a + k] != bare and off > 0.05 * cm):
				wrong += 1
	print("neckline: centre (%.1f, %.1f) from the neck joint, ring y front %.1f sides %.1f back %.1f; %d triangles added at the front, %d cut, %d pieces to skin, %d to cloth, %d corners on the wrong side, %d grown" % [
		centre.x - neck.x, centre.y - neck.z, _neck_ring_y(neck.y, 0.0, cm), _neck_ring_y(neck.y, PI * 0.5, cm),
		_neck_ring_y(neck.y, PI, cm), refined, cut_n, to_skin, to_cloth, wrong, grown])
	return {"points": p_out, "colours": c_out, "weights": w_out, "egg_normal": n_out, "egg_w": e_out}

## Where the ring crosses the edge between two soup corners [point, colour,
## weights, egg normal, egg weight, ring offset]; canonical in its two ends so
## both triangles on an edge make the same point.
func _neck_cut(x: Array, y: Array) -> Array:
	if (y[0] as Vector3) < (x[0] as Vector3):
		var swap: Array = x
		x = y
		y = swap
	var fx: float = x[5]
	var fy: float = y[5]
	var t: float = clampf(fx / (fx - fy), 0.0, 1.0) if fx != fy else 0.5
	# PT14-4: exactly on the ring (it is not straight along an edge: its height
	# turns with the angle round the neck), by bisection between the two ends.
	if fx != fy and (fx >= 0.0) != (fy >= 0.0):
		var lo_t: float = 0.0
		var hi_t: float = 1.0
		for _i: int in 16:
			var mid_t: float = (lo_t + hi_t) * 0.5
			var fm: float = float(_ring_f.call((x[0] as Vector3).lerp(y[0], mid_t)))
			if (fm >= 0.0) == (fx >= 0.0):
				lo_t = mid_t
			else:
				hi_t = mid_t
		t = (lo_t + hi_t) * 0.5
	var mixed: Dictionary = {}
	for rb: int in x[2]:
		mixed[rb] = float(x[2][rb]) * (1.0 - t)
	for rb: int in y[2]:
		mixed[rb] = float(mixed.get(rb, 0.0)) + float(y[2][rb]) * t
	var nx: Vector3 = x[3]
	var ny: Vector3 = y[3]
	var n: Vector3 = nx.lerp(ny, t)
	return [(x[0] as Vector3).lerp(y[0], t), x[1], mixed, n.normalized() if n.length() > 1e-6 else Vector3.ZERO,
		lerpf(float(x[4]), float(y[4]), t), 0.0]

## PT6-12: mom's "speak to the manager" bob. A dome over the crown ending in a
## blunt fringe across the brow, sides and back hanging straight to the chin,
## the back stacked into spiky wedges, a few blond streaks over the top.
func _build_bob(cm: float) -> void:
	var k: float = 1.13         # outer, in egg radii
	var fringe_v: float = 0.3   # the fringe's blunt edge, egg height
	var hem_v: float = -0.8     # chin length
	var opening: float = deg_to_rad(58.0)  # the face, each side of the front
	var segs: int = 24
	# Dome: the egg scaled by k down to the fringe line, closed underneath by a
	# strip back into the head (the blunt fringe seen from the front).
	var phi_b: float = acos(fringe_v / k)
	var rings: int = 9
	var dome: Array[PackedVector3Array] = []
	for i: int in rings + 1:
		var phi: float = phi_b * i / rings
		var row: PackedVector3Array = []
		for j: int in segs:
			var th: float = TAU * j / segs
			row.append(_hp(Vector3(sin(phi) * sin(th), cos(phi), sin(phi) * cos(th)), k))
		dome.append(row)
	for i: int in rings:
		for j: int in segs:
			var jn: int = (j + 1) % segs
			_quad(dome[i][j], dome[i][jn], dome[i + 1][jn], dome[i + 1][j], _hc)
	for j: int in segs:
		var jn: int = (j + 1) % segs
		var th: float = TAU * j / segs
		var thn: float = TAU * jn / segs
		# Inside = a point in the hair above the strip, so the strip faces down.
		var below: Vector3 = ((dome[rings - 2][j] + dome[rings - 2][jn]) * 0.5).lerp(_hc, 0.2)
		_quad(dome[rings][j], dome[rings][jn], _ring_point(thn, fringe_v - 0.04, 0.9 * sqrt(1.0 - fringe_v * fringe_v)),
			_ring_point(th, fringe_v - 0.04, 0.9 * sqrt(1.0 - fringe_v * fringe_v)), below)
	# Curtain: sides and back, from inside the dome to the hem, flaring a little.
	var rows: PackedFloat32Array = [0.42, 0.3, 0.15, 0.0, -0.2, -0.4, -0.6, hem_v]
	var c_segs: int = 16
	var curtain: Array[PackedVector3Array] = []
	var inner: Array[PackedVector3Array] = []
	for v: float in rows:
		var rho: float = sqrt(maxf(0.0, k * k - v * v)) if v >= 0.0 else k + 0.07 * (-v / -hem_v)
		if v > fringe_v:
			rho *= 0.99
		var head_rho: float = 0.9 * sqrt(maxf(0.0, 1.0 - v * v))
		var row: PackedVector3Array = []
		var in_row: PackedVector3Array = []
		for j: int in c_segs + 1:
			var th: float = lerpf(opening, TAU - opening, float(j) / c_segs)
			row.append(_ring_point(th, v, rho))
			in_row.append(_ring_point(th, v, head_rho))
		curtain.append(row)
		inner.append(in_row)
	var axis_in: Vector3 = _hc
	for i: int in rows.size() - 1:
		for j: int in c_segs:
			_quad(curtain[i][j], curtain[i][j + 1], curtain[i + 1][j + 1], curtain[i + 1][j], axis_in)
	# The hem and the two front edges, closed back into the head.
	var last: int = rows.size() - 1
	var hem_inside: Vector3 = _ring_point(0.0, hem_v + 0.3, 0.0)
	for j: int in c_segs:
		_quad(curtain[last][j], curtain[last][j + 1], inner[last][j + 1], inner[last][j], hem_inside)
	for i: int in last:
		for col: int in [0, c_segs]:
			# Inside = the middle of the next column round, behind the edge.
			var nxt: int = 1 if col == 0 else c_segs - 1
			var behind: Vector3 = (curtain[i][nxt] + inner[i + 1][nxt]) * 0.5
			_quad(curtain[i][col], curtain[i + 1][col], inner[i + 1][col], inner[i][col], behind)
	# Stacked spiky back: wedges in three rows, pointing back and a little down.
	for row: Array in [[0.18, [150.0, 180.0, 210.0]], [-0.18, [140.0, 165.0, 195.0, 220.0]],
			[-0.52, [155.0, 180.0, 205.0]]]:
		var v: float = row[0]
		var rho: float = sqrt(maxf(0.0, k * k - v * v)) if v >= 0.0 else k + 0.07 * (-v / -hem_v)
		for deg: float in row[1]:
			var th: float = deg_to_rad(deg)
			var out: Vector3 = Vector3(sin(th) * _hr.x, 0.0, cos(th) * _hr.z * _hf).normalized()
			var base: Vector3 = _ring_point(th, v, rho) - out * 0.6 * cm
			var side: Vector3 = out.cross(Vector3.UP).normalized()
			var h: float = 2.0 * cm
			var tip: Vector3 = base + out * 3.6 * cm + Vector3.DOWN * 2.2 * cm
			var corners: Array[Vector3] = [base + Vector3.UP * h + side * h, base + Vector3.UP * h - side * h,
				base - Vector3.UP * h - side * h, base - Vector3.UP * h + side * h]
			var inside: Vector3 = base - out * cm
			for q: int in 4:
				_tri(corners[q], corners[(q + 1) % 4], tip, inside)
	# Blond streaks over the top, front to back.
	_cur_paint = PAINT["hair_hi"]
	for x: float in [-0.5, -0.18, 0.16, 0.46]:
		_hair_arc(true, x, 0.06, 70.0, -80.0, _flat, 1.0, k + 0.014, 10)
	_cur_paint = PAINT["hair"]

## PT6-12: dad's thick rectangular frames (no lenses, nothing behind them).
func _build_glasses(cm: float) -> void:
	_cur_paint = PAINT["glasses"]
	var lens_w: float = 2.4 * cm
	var lens_h: float = 1.7 * cm
	var bar: float = 0.8 * cm
	var depth: float = 0.7 * cm
	var inner_pts: Array[Vector3] = []
	for s: float in [-1.0, 1.0]:
		var u: Vector3 = Vector3(s * 0.36, 0.04, 0.0)
		u.z = sqrt(1.0 - u.x * u.x - u.y * u.y)
		var turn: Basis = _tangents(_egg_n(u))
		var c: Vector3 = _hp(u) + turn.z * 0.9 * cm
		_box(c + turn.y * lens_h, Vector3(lens_w + bar * 0.5, bar * 0.5, depth * 0.5), turn)
		_box(c - turn.y * lens_h, Vector3(lens_w + bar * 0.5, bar * 0.5, depth * 0.5), turn)
		_box(c + turn.x * lens_w, Vector3(bar * 0.5, lens_h + bar * 0.5, depth * 0.5), turn)
		_box(c - turn.x * lens_w, Vector3(bar * 0.5, lens_h + bar * 0.5, depth * 0.5), turn)
		var p1: Vector3 = c + turn.x * lens_w
		var p2: Vector3 = c - turn.x * lens_w
		var outer: Vector3 = p1 if absf(p1.x - _hc.x) > absf(p2.x - _hc.x) else p2
		inner_pts.append((p2 if outer == p1 else p1) + turn.y * lens_h * 0.35)
		# The arm: from the rim's outer top, along the side of the head to the ear.
		var top: Vector3 = outer + turn.y * lens_h * 0.6
		var u1: Vector3 = Vector3(s * 0.94, 0.08, 0.34).normalized()
		var q1: Vector3 = _hp(u1) + _egg_n(u1) * 0.6 * cm
		var u2: Vector3 = Vector3(s * 0.99, 0.06, -0.2).normalized()
		var q2: Vector3 = _hp(u2) + _egg_n(u2) * 0.5 * cm
		_bar(top, q1, bar, bar * 0.8, Vector3.UP)
		_bar(q1, q2, bar, bar * 0.8, Vector3.UP)
	# The bridge, bowed out over the middle of the face.
	var mid: Vector3 = _face_point(0.0, 0.1, 0.8 * cm)
	_bar(inner_pts[0], mid, bar, depth, Vector3.UP)
	_bar(mid, inner_pts[1], bar, depth, Vector3.UP)

## PT6-12: a broad push-broom mustache: three flattened blobs along the lip.
func _build_mustache(cm: float) -> void:
	_cur_paint = PAINT["mustache"]
	# PT6-12 redo: bigger (the first was a smudge at 9 m), the ends drooping.
	for row: Array in [[-0.3, -0.45], [-0.12, -0.39], [0.12, -0.39], [0.3, -0.45]]:
		var ux: float = row[0]
		var uy: float = row[1]
		var u: Vector3 = Vector3(ux, uy, sqrt(1.0 - ux * ux - uy * uy))
		var turn: Basis = _tangents(_egg_n(u))
		_hair_blob(_hp(u) + turn.z * 0.5 * cm, Vector3(2.0 * cm, 1.3 * cm, 1.3 * cm), turn, 5, 8)

## PT9-5 REDO: the boys' sweatband as a clean band: an outer wall at `outer`
## between two edge lines (the middle of _on_headband's ramps, `half` either
## side of its centre line), closed at each edge by a flat lip that goes straight
## in under the head's surface. The PT6-12 cap ramped from under the skin to
## `outer` across one 15° ring, and the head's own triangles cut that slope in a
## ragged line: green "drips" on the forehead.
func _build_band(outer: float, half: float = 0.14, rows: int = 4, segs: int = 32) -> void:
	var walls: Array[PackedVector3Array] = []
	var lips: Array[PackedVector3Array] = []
	for i: int in rows + 1:
		var t: float = float(i) / rows
		var row: PackedVector3Array = []
		var lip: PackedVector3Array = []
		for j: int in segs:
			var th: float = TAU * j / segs
			var ring: Vector3 = Vector3(cos(th), 0.0, sin(th))
			# The centre line rises toward the front (+z), as _on_headband's does.
			var c: float = 0.36 + 0.06 * ring.z * sqrt(1.0 - 0.36 * 0.36)
			var y: float = c + lerpf(-half, half, t)
			var d: Vector3 = (ring * sqrt(maxf(0.0, 1.0 - y * y)) + Vector3.UP * y).normalized()
			row.append(_hp(d, outer))
			lip.append(_hp(d, 0.95))
		walls.append(row)
		lips.append(lip)
	var above: Vector3 = _hc + Vector3.UP * _hr.y * 4.0
	var below: Vector3 = _hc - Vector3.UP * _hr.y * 4.0
	for j: int in segs:
		var k: int = (j + 1) % segs
		for i: int in rows:
			_quad(walls[i][j], walls[i][k], walls[i + 1][k], walls[i + 1][j], _hc)
		# The lower lip faces down, the upper one up.
		_quad(lips[0][j], lips[0][k], walls[0][k], walls[0][j], above)
		_quad(lips[rows][j], lips[rows][k], walls[rows][k], walls[rows][j], below)

## PT6-12: the boys' sweatband, a band round the brow under the mohawk, a
## little higher at the front. (PT9-5: built by _build_band now; kept as the
## band's shape on record.)
func _on_headband(d: Vector3) -> float:
	var c: float = 0.36 + 0.06 * d.z
	return smoothstep(c - 0.17, c - 0.11, d.y) * (1.0 - smoothstep(c + 0.11, c + 0.17, d.y))

## PT6-12: a small backpack on the daughters' backs (spine_03), with two straps
## over the shoulders.
func _build_backpack(cm: float, points: PackedVector3Array, weights: Array[Dictionary],
		r_bones: Skeleton3D, joint: Dictionary[String, Vector3], fwd: float) -> void:
	_cur_paint = PAINT["backpack"]
	_cur_bone = "spine_03"
	var chest: Array[int] = [r_bones.find_bone("spine_02"), r_bones.find_bone("spine_03")]
	var y0: float = joint["Abdomen"].y
	var y1: float = joint["Neck"].y
	var mid_x: float = joint["Neck"].x
	var back: float = INF
	var front: float = -INF
	for i: int in points.size():
		var w: float = float(weights[i].get(chest[0], 0.0)) + float(weights[i].get(chest[1], 0.0))
		if w >= 0.5 and points[i].y > lerpf(y0, y1, 0.3) and points[i].y < lerpf(y0, y1, 0.8):
			back = minf(back, points[i].z * fwd)
			front = maxf(front, points[i].z * fwd)
	var top: float = lerpf(y0, y1, 0.84)
	var bottom: float = lerpf(y0, y1, 0.4)
	var depth: float = 10.0 * cm
	var half: Vector3 = Vector3(11.0 * cm, (top - bottom) * 0.5, depth * 0.5)
	var centre: Vector3 = Vector3(mid_x, (top + bottom) * 0.5, (back - half.z + 1.0 * cm) * fwd)
	_box(centre, half, Basis.IDENTITY)
	_hair_blob(centre + Vector3.UP * half.y, Vector3(half.x, 3.0 * cm, half.z), Basis.IDENTITY, 4, 10)
	_box(centre + Vector3(0.0, -half.y * 0.35, -(half.z + 1.4 * cm) * fwd),
		Vector3(half.x * 0.62, half.y * 0.4, 1.6 * cm), Basis.IDENTITY)
	# PT10-10: the straps follow the body's own outline. Each is the body cut by a
	# plane (its triangles, so the low-poly mesh's few vertex rows don't matter),
	# with rays cast from a point inside the chest: over the shoulder from the
	# pack's top down the front to arm height, then level round the side under the
	# arm to the pack's lower corner. Each station sits STRAP_GAP outside the
	# outline. They were straight bars between a few measured points, and the
	# ones across the chest cut through it (the user saw it, PT10-9).
	var head_bone: int = r_bones.find_bone("Head")
	var neck_bone: int = r_bones.find_bone("neck_01")
	var arm_y: float = lerpf(y0, y1, 0.62)
	var band_y: float = arm_y - 2.5 * cm
	var cu: float = (back + front) * 0.5
	# Which triangles each cut may use: no head, hair, neck (a ray straight up
	# would climb it) or hands for the shoulder cut; no arm for the side cut (it
	# hangs right beside the torso there).
	var over_ok: PackedByteArray = []
	var side_ok: PackedByteArray = []
	for t: int in points.size() / 3:
		var bad: int = 0
		var torso_n: int = 0
		for k: int in 3:
			var wt: Dictionary = weights[t * 3 + k]
			var hand_w: float = 0.0
			for rb: int in wt:
				var bn: String = r_bones.get_bone_name(rb)
				if bn.begins_with("hand") or bn.begins_with("lowerarm"):
					hand_w += float(wt[rb])
			if float(wt.get(head_bone, 0.0)) >= 0.3 or float(wt.get(neck_bone, 0.0)) >= 0.4 or hand_w >= 0.3:
				bad += 1
			var arm_w: float = hand_w
			for rb: int in wt:
				if r_bones.get_bone_name(rb).begins_with("upperarm"):
					arm_w += float(wt[rb])
			if arm_w < 0.5:
				torso_n += 1
		var low_y: float = minf(points[t * 3].y, minf(points[t * 3 + 1].y, points[t * 3 + 2].y))
		over_ok.append(1 if bad == 0 and low_y > lerpf(y0, y1, 0.3) else 0)
		side_ok.append(1 if torso_n >= 2 else 0)
	for s: float in [-1.0, 1.0]:
		var sx: float = mid_x + s * 6.5 * cm
		# Shoulder cut: plane x = sx; u = forward (z * fwd), v = up.
		var over: PackedVector2Array = _plane_cut(points, over_ok, Vector3.RIGHT, sx,
			Vector3(0.0, 0.0, fwd), Vector3.UP)
		var path: Array[Vector3] = []
		for deg: float in [140.0, 124.0, 108.0, 92.0, 76.0, 60.0, 44.0, 28.0, 14.0, 0.0, -6.0]:
			var r: float = _ray_reach(over, Vector2(cu, arm_y), deg_to_rad(deg))
			if r > 0.0:
				r += STRAP_GAP * cm
				path.append(Vector3(sx, arm_y + sin(deg_to_rad(deg)) * r, (cu + cos(deg_to_rad(deg)) * r) * fwd))
		if path.size() < 2:
			push_error("backpack: the shoulder cut found no outline")
			return
		_cur_bone = "@skin"
		for k: int in path.size() - 1:
			_bar(path[k], path[k + 1], 3.0 * cm, 0.8 * cm, Vector3.RIGHT)
		# Side cut: plane y = band_y; u = out to this side (x * s), v = forward.
		var ring: PackedVector2Array = _plane_cut(points, side_ok, Vector3.UP, band_y,
			Vector3(s, 0.0, 0.0), Vector3(0.0, 0.0, fwd))
		_cur_bone = "@torso"
		var round_side: Array[Vector3] = [path[path.size() - 1]]
		var side_x: float = 0.0
		for deg: float in [45.0, 60.0, 75.0, 90.0, 105.0, 122.0]:
			# Angle from straight ahead (0) round to this side (90).
			var r: float = _ray_reach(ring, Vector2(mid_x * s, cu), deg_to_rad(90.0 - deg))
			if r > 0.0:
				r += STRAP_GAP * cm
				var th: float = deg_to_rad(deg)
				round_side.append(Vector3(mid_x + s * sin(th) * r, band_y, (cu + cos(th) * r) * fwd))
				side_x = maxf(side_x, sin(th) * r)
		round_side.append(Vector3(mid_x + s * half.x * 0.8, bottom + 3.0 * cm, (back - 0.5 * cm) * fwd))
		for k: int in round_side.size() - 1:
			_bar(round_side[k], round_side[k + 1], 3.0 * cm, 0.8 * cm, Vector3.UP)
		var top_y: float = -INF
		for p: Vector3 in path:
			top_y = maxf(top_y, p.y)
		print("strap %+.0f: cuts of %d + %d segments, %d stations over the shoulder (top %.1f), %d round the side (out %.1f), chest front %.1f" % [
			s, over.size() / 2, ring.size() / 2, path.size(), top_y, round_side.size() - 2, side_x,
			path[path.size() - 1].z * fwd])
		_cur_bone = "spine_03"
	print("backpack: torso back %.1f front %.1f, pack %.1f x %.1f x %.1f" % [back, front,
		2.0 * half.x / cm, 2.0 * half.y / cm, depth / cm])

## PT10-10: how far a backpack strap's centre line sits outside the body's
## outline (cm): half its 0.8 cm thickness plus a little air.
const STRAP_GAP: float = 0.9

## PT10-10: the body's triangles (those `keep` allows) cut by the plane
## p . normal = offset, as 2D segments (u = p . u_axis, v = p . v_axis), two
## points per segment.
func _plane_cut(points: PackedVector3Array, keep: PackedByteArray, normal: Vector3, offset: float,
		u_axis: Vector3, v_axis: Vector3) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for t: int in points.size() / 3:
		if keep[t] == 0:
			continue
		var hits: PackedVector2Array = []
		for k: int in 3:
			var a: Vector3 = points[t * 3 + k]
			var b: Vector3 = points[t * 3 + (k + 1) % 3]
			var da: float = a.dot(normal) - offset
			var db: float = b.dot(normal) - offset
			if (da < 0.0) == (db < 0.0) or da == db:
				continue
			var p: Vector3 = a.lerp(b, da / (da - db))
			hits.append(Vector2(p.dot(u_axis), p.dot(v_axis)))
		if hits.size() == 2:
			out.append_array(hits)
	return out

## PT10-10: the furthest crossing of a ray from `centre` (direction `phi`, from
## +u toward +v) with the cut's segments; 0 when it crosses none.
func _ray_reach(segments: PackedVector2Array, centre: Vector2, phi: float) -> float:
	var d: Vector2 = Vector2(cos(phi), sin(phi))
	var reach: float = 0.0
	for k: int in range(0, segments.size() - 1, 2):
		var a: Vector2 = segments[k]
		var e: Vector2 = segments[k + 1] - a
		var denom: float = d.cross(e)
		if absf(denom) < 1e-9:
			continue
		var ac: Vector2 = a - centre
		var t: float = ac.cross(e) / denom
		var u: float = ac.cross(d) / denom
		if t > 0.0 and u >= 0.0 and u <= 1.0:
			reach = maxf(reach, t)
	return reach

## PT11-2: mom's apron, one clean panel laid over the dress (it was the dress's
## own triangles repainted, PT6-12, and on the low-poly mesh its edge followed the
## triangles: a jagged white strip through the dress). One thin sheet cast on the
## body's outline: a skirt from above the knee to the waist, straight sides, that
## steps in to a narrower bib up to the chest. Each station sits APRON_GAP outside the
## dress, the cloth bridged over hollows (between the bust, under it, between the
## legs) like stretched fabric; each slab is a sheet APRON_THICK thick. Every
## station takes the weights of the dress right behind it ("@given", the hit
## triangle's corners blended), so the panel moves as an offset of the dress and
## the skirt bends with the eased --skirt weights. (Nearest-point weights let the
## dress poke 7.7 cm through mid-jog: a corner could hang from the wrong leg,
## measured by tools/apron_probe.gd.) Thin straps (spine_03) go from the
## bib's top corners round the back of the neck. Nothing of the body is repainted.
func _build_apron(cm: float, points: PackedVector3Array, colours: PackedColorArray,
		weights: Array[Dictionary], r_bones: Skeleton3D, joint: Dictionary[String, Vector3], fwd: float) -> int:
	_given_w.clear()
	var mid_x: float = joint["Body"].x
	var waist: float = joint["Abdomen"].y + 2.0 * cm
	var bib_top: float = lerpf(joint["Torso"].y, joint["Neck"].y, 0.45)
	# The dress's own hem: its lowest cloth corner.
	var dress_hem: float = INF
	for i: int in points.size():
		if colours[i] == PAINT["shirt"]:
			dress_hem = minf(dress_hem, points[i].y)
	var hem: float = maxf(dress_hem + 5.0 * cm, joint["LowerLeg.L"].y + 10.0 * cm)
	# The cuts use the torso and dress only: no arm, hand, head or neck (the upper
	# chest hangs from the clavicles, so they stay).
	var limbs: Array[int] = []
	for b: int in r_bones.get_bone_count():
		var bname: String = r_bones.get_bone_name(b)
		if bname.contains("arm") or bname.contains("hand") \
				or bname.contains("Head") or bname.contains("neck"):
			limbs.append(b)
	var ok: PackedByteArray = []
	for t: int in points.size() / 3:
		var on_limb: float = 0.0
		for k: int in 3:
			for b: int in limbs:
				on_limb += float(weights[t * 3 + k].get(b, 0.0)) / 3.0
		var region: String = _region_of(colours[t * 3])
		ok.append(1 if on_limb < 0.25 and region != "hair" and region != "shoes" else 0)
	# The dress's half width at a height (for the skirt's sides).
	var dress_half: Callable = func(y: float) -> float:
		var cut: PackedVector2Array = _plane_cut(points, ok, Vector3.UP, y, Vector3.RIGHT, Vector3(0.0, 0.0, fwd))
		var half: float = 0.0
		for p: Vector2 in cut:
			half = maxf(half, absf(p.x - mid_x))
		return half
	var hips_half: float = dress_half.call(waist - 6.0 * cm)
	var hem_half: float = dress_half.call(hem)
	var bib_w: float = 7.5 * cm
	var skirt_top_w: float = minf(12.0 * cm, hips_half * 0.72)
	var skirt_hem_w: float = minf(13.0 * cm, hem_half * 0.72)
	# One sheet, no seam: the skirt's rows from the hem up to the waist, a step
	# row just over the waist where it narrows to the bib, the bib's rows up to
	# the chest. (Two slabs meeting at the waist pulled apart when the waist bent
	# and showed a sliver of dress, PT11-2's first frames.) The cloth is bridged
	# over the skirt part and over the bib part separately: one span from the hem
	# to the bust would lift the waist off the body.
	var cols: int = 5
	var step: float = waist + 1.5 * cm
	var rows: PackedFloat32Array = []
	for r: int in 5:
		rows.append(lerpf(hem, waist, r / 4.0))
	for r: int in 5:
		rows.append(lerpf(step, bib_top, r / 4.0))
	var sheet: Dictionary = _apron_grid(points, ok, weights, rows,
		func(y: float) -> float: return bib_w if y > waist + 0.01 * cm else lerpf(skirt_hem_w, skirt_top_w, inverse_lerp(hem, waist, y)),
		mid_x, cols, fwd, cm, [Vector2i(0, 4), Vector2i(4, 9)])
	if sheet.is_empty():
		push_error("apron: the cuts found no dress front")
		return 0
	_cur_paint = PAINT["apron"]
	_cur_bone = "@given"
	var before: int = _hair.size()
	_apron_slab(sheet, cols, fwd, cm)
	var panel_tris: int = (_hair.size() - before) / 3
	print("apron: panel %d triangles; bib %.1f..%.1f x %.1f wide, skirt %.1f..%.1f x %.1f..%.1f wide (dress %.1f / %.1f), hem of dress %.1f, most bridged %.1f" % [
		panel_tris, step, bib_top, 2.0 * bib_w, hem, waist, 2.0 * skirt_hem_w, 2.0 * skirt_top_w,
		2.0 * hips_half, 2.0 * hem_half, dress_hem, float(sheet["bridged"])])
	var bib: Dictionary = sheet
	# Straps: bib corners up to the sides of the neck, then round the back of it.
	_cur_bone = "spine_03"
	# The neck by place, not weight: the egg hands most of it to the Head bone.
	var neck_y: float = joint["Neck"].y + 1.0 * cm
	var neck_w: float = 0.0
	var neck_back: float = INF
	var neck_front: float = -INF
	var neck_bones: Array[int] = [r_bones.find_bone("neck_01"), r_bones.find_bone("Head")]
	for i: int in points.size():
		var on_neck: float = float(weights[i].get(neck_bones[0], 0.0)) + float(weights[i].get(neck_bones[1], 0.0))
		if on_neck >= 0.4 and absf(points[i].y - neck_y) < 2.0 * cm \
				and absf(points[i].x - joint["Neck"].x) < 9.0 * cm:
			neck_w = maxf(neck_w, absf(points[i].x - joint["Neck"].x))
			neck_back = minf(neck_back, points[i].z * fwd)
			neck_front = maxf(neck_front, points[i].z * fwd)
	var neck_mid: float = (neck_back + neck_front) * 0.5
	var sides: Array[Vector3] = []
	var top_row: Array = bib["front"][rows.size() - 1]
	for s: float in [-1.0, 1.0]:
		# Out of the bib's top edge, one station in from each side corner.
		var at: Vector3 = top_row[1 if s < 0.0 else cols - 1]
		var corner: Vector3 = at - Vector3(0.0, 0.8 * cm, 0.3 * cm * fwd)
		var side: Vector3 = Vector3(joint["Neck"].x + s * (neck_w + 0.4 * cm), neck_y, neck_mid * fwd)
		_bar(corner, side, 1.6 * cm, 0.6 * cm, Vector3.RIGHT)
		sides.append(side)
	var behind: Vector3 = Vector3(joint["Neck"].x, neck_y, (neck_back - 0.4 * cm) * fwd)
	_bar(sides[0], behind, 1.6 * cm, 0.6 * cm, Vector3.UP)
	_bar(behind, sides[1], 1.6 * cm, 0.6 * cm, Vector3.UP)
	print("apron: neck %.1f wide %.1f, %d triangles in all" % [neck_y, neck_w, _hair.size() / 3])
	return 0

## PT11-2: how far the apron's face sits outside the dress (cm), and the cloth's
## thickness (its back sheet is this far behind the face).
const APRON_GAP: float = 0.8
const APRON_THICK: float = 0.6

## PT11-2: one apron slab's stations. `rows` are heights (low to high), `half`
## the half width at a height; each row is cut from the body (triangles `ok`
## allows), each station's front is the furthest point of the cut at its x. The
## fronts are then raised to their upper hull across each row and down each
## column, so the cloth spans hollows instead of following them. Returns
## {"front": rows of the face's points (APRON_GAP out), "back": the back sheet's
## points (APRON_THICK behind), "bridged": the most any station was raised};
## empty if a row's cut found nothing.
func _apron_grid(points: PackedVector3Array, ok: PackedByteArray, weights: Array[Dictionary],
		rows: PackedFloat32Array, half: Callable, mid_x: float, cols: int, fwd: float, cm: float,
		sections: Array[Vector2i]) -> Dictionary:
	var raw: Array[PackedFloat32Array] = []
	var xs: Array[PackedFloat32Array] = []
	var skin: Array = []  # rows of each station's weights
	for y: float in rows:
		var row: PackedFloat32Array = []
		var row_x: PackedFloat32Array = []
		var row_w: Array[Dictionary] = []
		var w: float = half.call(y)
		for j: int in cols + 1:
			var x: float = mid_x + lerpf(-w, w, float(j) / cols)
			var hit: Dictionary = _front_hit(points, ok, weights, x, y, fwd)
			row.append(float(hit.get("z", -INF)))
			row_w.append(hit.get("w", {}))
			row_x.append(x)
		# A station that hit nothing takes its neighbour's front and weights.
		for pass_n: int in 2:
			for j: int in cols + 1:
				if row[j] == -INF:
					var from: int = j - 1 if j > 0 and row[j - 1] != -INF else j + 1
					if from <= cols and row[from] != -INF:
						row[j] = row[from]
						row_w[j] = row_w[from]
		if row.has(-INF):
			return {}
		# An end station may wrap round the side of a leg or the chest; cloth
		# hangs across instead: it falls back at most 1 cm more than the slope
		# of the two stations inside it, and then hangs from its neighbour.
		for e: Array in [[0, 1, 2], [cols, cols - 1, cols - 2]]:
			var least: float = 2.0 * row[e[1]] - row[e[2]] - 1.0 * cm
			if row[e[0]] < least:
				row[e[0]] = least
				row_w[e[0]] = row_w[e[1]]
		raw.append(row)
		xs.append(row_x)
		skin.append(row_w)
	var lifted: Array[PackedFloat32Array] = []
	for r: int in rows.size():
		lifted.append(_upper_hull(xs[r], raw[r]))
	# Down each column, within each section (rows sec.x..sec.y); a row in two
	# sections keeps the higher.
	var hulls: Array[PackedFloat32Array] = []
	for j: int in cols + 1:
		var out_col: PackedFloat32Array = []
		out_col.resize(rows.size())
		out_col.fill(-INF)
		for sec: Vector2i in sections:
			var at: PackedFloat32Array = []
			var col: PackedFloat32Array = []
			for r: int in range(sec.x, sec.y + 1):
				at.append(rows[r])
				col.append(lifted[r][j])
			var hull: PackedFloat32Array = _upper_hull(at, col)
			for k: int in hull.size():
				out_col[sec.x + k] = maxf(out_col[sec.x + k], hull[k])
		hulls.append(out_col)
	for r: int in rows.size():
		var row: PackedFloat32Array = []
		for j: int in cols + 1:
			row.append(hulls[j][r])
		lifted[r] = row
	var front: Array = []
	var back: Array = []
	var bridged: float = 0.0
	for r: int in rows.size():
		var f_row: Array[Vector3] = []
		var b_row: Array[Vector3] = []
		for j: int in cols + 1:
			f_row.append(Vector3(xs[r][j], rows[r], (lifted[r][j] + APRON_GAP * cm) * fwd))
			b_row.append(Vector3(xs[r][j], rows[r], (lifted[r][j] + (APRON_GAP - APRON_THICK) * cm) * fwd))
			_given_w[f_row[j]] = skin[r][j]
			_given_w[b_row[j]] = skin[r][j]
			bridged = maxf(bridged, (lifted[r][j] - raw[r][j]) / cm)
		front.append(f_row)
		back.append(b_row)
		var shown: PackedStringArray = []
		for j: int in cols + 1:
			shown.append("%.1f%s" % [raw[r][j], "" if lifted[r][j] - raw[r][j] < 0.05 else "+%.1f" % (lifted[r][j] - raw[r][j])])
		print("apron: row y %.1f: %s" % [rows[r], " ".join(shown)])
	return {"front": front, "back": back, "bridged": bridged}

## PT11-2: the body's front at (x, y): the furthest forward crossing of the line
## along z with a triangle `ok` allows, and the skin weights there (the
## triangle's corners blended by where it crosses). {} when it crosses none.
func _front_hit(points: PackedVector3Array, ok: PackedByteArray, weights: Array[Dictionary],
		x: float, y: float, fwd: float) -> Dictionary:
	var best: float = -INF
	var best_t: int = -1
	var best_bc: Vector3 = Vector3.ZERO
	for t: int in points.size() / 3:
		if ok[t] == 0:
			continue
		var a: Vector3 = points[t * 3]
		var b: Vector3 = points[t * 3 + 1]
		var c: Vector3 = points[t * 3 + 2]
		var den: float = (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
		if absf(den) < 1e-9:
			continue
		var l0: float = ((b.y - c.y) * (x - c.x) + (c.x - b.x) * (y - c.y)) / den
		var l1: float = ((c.y - a.y) * (x - c.x) + (a.x - c.x) * (y - c.y)) / den
		var l2: float = 1.0 - l0 - l1
		if l0 < 0.0 or l1 < 0.0 or l2 < 0.0:
			continue
		var z: float = (a.z * l0 + b.z * l1 + c.z * l2) * fwd
		if z > best:
			best = z
			best_t = t
			best_bc = Vector3(l0, l1, l2)
	if best_t < 0:
		return {}
	var mixed: Dictionary = {}
	for k: int in 3:
		var wk: Dictionary = weights[best_t * 3 + k]
		for rb: int in wk:
			mixed[rb] = float(mixed.get(rb, 0.0)) + float(wk[rb]) * best_bc[k]
	return {"z": best, "w": mixed}

## PT11-2: the smallest concave profile over (at[i], v[i]) (`at` ascending), at
## each `at`: a cloth stretched over the points.
func _upper_hull(at: PackedFloat32Array, v: PackedFloat32Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = v.duplicate()
	for i: int in at.size():
		for a: int in i:
			for b: int in range(i + 1, at.size()):
				var t: float = (at[i] - at[a]) / (at[b] - at[a])
				out[i] = maxf(out[i], lerpf(v[a], v[b], t))
	return out

## PT11-2: an apron slab, a sheet of cloth APRON_THICK thick: the face as a grid
## of quads facing forward, the same grid behind it facing the body (seen in the
## gap under the bib), and a thin rim round its four edges.
func _apron_slab(grid: Dictionary, cols: int, fwd: float, cm: float) -> void:
	var front: Array = grid["front"]
	var back: Array = grid["back"]
	var rows: int = front.size()
	var deep: Vector3 = Vector3(0.0, 0.0, -20.0 * cm * fwd)
	for sheet: Array in [[front, 1.0], [back, -1.0]]:
		var g: Array = sheet[0]
		for r: int in rows - 1:
			for j: int in cols:
				var a: Vector3 = g[r][j]
				var b: Vector3 = g[r][j + 1]
				var c: Vector3 = g[r + 1][j + 1]
				var d: Vector3 = g[r + 1][j]
				_quad(a, b, c, d, (a + b + c + d) * 0.25 + deep * float(sheet[1]))
	# The ring runs counter-clockwise seen from the front (x right, y up), so each
	# edge's outside is its direction turned a quarter clockwise.
	var ring: Array[Vector2i] = []
	for j: int in cols:
		ring.append(Vector2i(0, j))
	for r: int in rows - 1:
		ring.append(Vector2i(r, cols))
	for j: int in range(cols, 0, -1):
		ring.append(Vector2i(rows - 1, j))
	for r: int in range(rows - 1, 0, -1):
		ring.append(Vector2i(r, 0))
	for k: int in ring.size():
		var p: Vector2i = ring[k]
		var q: Vector2i = ring[(k + 1) % ring.size()]
		var a: Vector3 = front[p.x][p.y]
		var b: Vector3 = front[q.x][q.y]
		var out: Vector3 = Vector3(b.y - a.y, -(b.x - a.x), 0.0).normalized()
		var centre: Vector3 = (a + b + back[q.x][q.y] + back[p.x][p.y]) * 0.25
		_quad(a, b, back[q.x][q.y], back[p.x][p.y], centre - out * cm)

## The paint region nearest a corner's colour.
func _region_of(colour: Color) -> String:
	var best: String = "bare"
	var nearest: float = INF
	for region: String in PAINT:
		var p: Color = PAINT[region]
		var off: float = Vector3(colour.r - p.r, colour.g - p.g, colour.b - p.b).length_squared()
		if off < nearest:
			nearest = off
			best = region
	return best

## Poses one source bone: follows its parent, then turns toward the rig.
func _pose_bone(bones: Skeleton3D, b: int, rest: Dictionary[int, Transform3D],
		posed: Dictionary[int, Transform3D], aligns: Dictionary[String, Array],
		r_rest: Dictionary[String, Transform3D]) -> void:
	var parent: int = bones.get_bone_parent(b)
	if parent < 0 or not posed.has(parent):
		posed[b] = rest[b]
	else:
		posed[b] = posed[parent] * (rest[parent].affine_inverse() * rest[b])
	var bname: String = bones.get_bone_name(b)
	if not aligns.has(bname):
		return
	var row: Array = aligns[bname]
	var child: int = bones.find_bone(row[0])
	if child < 0:
		return
	var now: Vector3 = (posed[b] * (rest[b].affine_inverse() * rest[child]).origin) - posed[b].origin
	var want: Vector3 = r_rest[row[2]].origin - r_rest[row[1]].origin
	if row[3]:
		now.y = 0.0
		want.y = 0.0
	if now.length() < 1e-6 or want.length() < 1e-6:
		return
	var turn: Quaternion = Quaternion(now.normalized(), want.normalized())
	posed[b] = Transform3D(Basis(turn) * posed[b].basis, posed[b].origin)

## The head is chosen by HEIGHT above the head joint, not by weight: these rigs
## share the face's weights with the neck, and a weight blend left the nose,
## brow and hairline half there. Fully on the ellipsoid from `rise` above the
## joint, blended over `blend` below that; nothing under the joint moves.
## Returns {points, normals (the ellipsoid's), weights (0 = untouched)}: a
## packed array argument is a copy in GDScript, so nothing is changed in place.
func _egg_head(source: PackedVector3Array, joint_y: float, height: float, joint_z: float = 0.0) -> Dictionary:
	var points: PackedVector3Array = source.duplicate()
	var normals: PackedVector3Array = []
	normals.resize(points.size())
	var weights: PackedFloat32Array = []
	weights.resize(points.size())
	var result: Dictionary = {"points": points, "normals": normals, "weights": weights,
		"centre": Vector3.ZERO, "radii": Vector3.ONE}
	# Fully on the egg from the joint itself: in the low-poly men the eyes sit
	# only ~7 cm, the nose ~4 and the mouth ~1 above the Head joint, so a rise
	# of 3 % of height left nose and mouth half-blended (the P2-1b smudge).
	var rise: float = float(_opts.get("egg-rise", "0")) * height
	var blend: float = float(_opts.get("egg-blend", "0.03")) * height
	var low: Vector3 = Vector3(INF, INF, INF)
	var high: Vector3 = -low
	var n: int = 0
	for i: int in points.size():
		if points[i].y >= joint_y:
			low = low.min(points[i])
			high = high.max(points[i])
			n += 1
	if n == 0:
		return result
	var centre: Vector3 = (low + high) * 0.5
	var radii: Vector3 = (high - low) * 0.5
	# A bun or ponytail stretches the box backwards and the egg with it (the
	# dress body: a head like a loaf from the side). The depth is capped at
	# `egg-depth-max` times the width, about the Head joint.
	var deepest: float = float(_opts.get("egg-depth-max", "1.45")) * radii.x
	print("egg: radii %s, depth/width %.2f" % [radii, radii.z / radii.x])
	if deepest > 0.0 and radii.z > deepest:
		radii.z = deepest
		centre.z = clampf(joint_z, low.z + radii.z, high.z - radii.z)
	for i: int in points.size():
		var w: float = smoothstep(joint_y + rise - blend, joint_y + rise, points[i].y)
		if w <= 0.0:
			continue
		var d: Vector3 = (points[i] - centre) / radii
		if d.length() < 1e-6:
			continue
		var on: Vector3 = centre + (d.normalized() * radii)
		points[i] = points[i].lerp(on, w)
		# The gradient of the ellipsoid at `on`.
		normals[i] = ((on - centre) / (radii * radii)).normalized()
		weights[i] = w
	result["points"] = points
	result["normals"] = normals
	result["weights"] = weights
	result["centre"] = centre
	result["radii"] = radii
	return result

## One level of 1-to-4 subdivision of every triangle with a corner on the egg
## (egg weight > 0), over the triangle soup. An edge's new point is its chord
## midpoint moved onto the egg by the mean egg weight of its ends, so an edge
## with both ends off the egg stays straight (no crack against an undivided
## neighbour) and both triangles sharing an edge make the same point.
func _subdivide_egg(soup: Dictionary, centre: Vector3, radii: Vector3) -> Dictionary:
	var points: PackedVector3Array = soup["points"]
	var colours: PackedColorArray = soup["colours"]
	var weights: Array[Dictionary] = soup["weights"]
	var en: PackedVector3Array = soup["egg_normal"]
	var ew: PackedFloat32Array = soup["egg_w"]
	var out: Dictionary = {"points": PackedVector3Array(), "colours": PackedColorArray(),
		"weights": [] as Array[Dictionary], "egg_normal": PackedVector3Array(), "egg_w": PackedFloat32Array()}
	var p_out: PackedVector3Array = []
	var c_out: PackedColorArray = []
	var w_out: Array[Dictionary] = []
	var n_out: PackedVector3Array = []
	var e_out: PackedFloat32Array = []
	for t: int in points.size() / 3:
		var a: int = t * 3
		var corners: Array = []
		for k: int in 3:
			corners.append([points[a + k], colours[a + k], weights[a + k], en[a + k], ew[a + k]])
		if ew[a] <= 0.0 and ew[a + 1] <= 0.0 and ew[a + 2] <= 0.0:
			for c: Array in corners:
				p_out.append(c[0]); c_out.append(c[1]); w_out.append(c[2]); n_out.append(c[3]); e_out.append(c[4])
			continue
		var mids: Array = []
		for k: int in 3:
			mids.append(_egg_mid(corners[k], corners[(k + 1) % 3], centre, radii))
		# Corners 0,1,2 with midpoints m01, m12, m20; same winding as the parent.
		for tri: Array in [[corners[0], mids[0], mids[2]], [mids[0], corners[1], mids[1]],
				[mids[2], mids[1], corners[2]], [mids[0], mids[1], mids[2]]]:
			for c: Array in tri:
				p_out.append(c[0]); c_out.append(c[1]); w_out.append(c[2]); n_out.append(c[3]); e_out.append(c[4])
	out["points"] = p_out
	out["colours"] = c_out
	out["weights"] = w_out
	out["egg_normal"] = n_out
	out["egg_w"] = e_out
	return out

## The new corner between two soup corners [point, colour, weights, egg normal,
## egg weight]. Symmetric in its two ends up to the order of the sums, which is
## made canonical so both sides of an edge agree exactly.
func _egg_mid(x: Array, y: Array, centre: Vector3, radii: Vector3) -> Array:
	var p: Vector3 = x[0]
	var q: Vector3 = y[0]
	if q < p:
		var swap: Array = x
		x = y
		y = swap
	var chord: Vector3 = ((x[0] as Vector3) + (y[0] as Vector3)) * 0.5
	var w: float = (float(x[4]) + float(y[4])) * 0.5
	var d: Vector3 = (chord - centre) / radii
	var on: Vector3 = centre + d.normalized() * radii if d.length() > 1e-6 else chord
	var at: Vector3 = chord.lerp(on, w)
	var normal: Vector3 = ((on - centre) / (radii * radii)).normalized()
	var mixed: Dictionary = {}
	for side: Dictionary in [x[2], y[2]]:
		for rb: int in side:
			mixed[rb] = float(mixed.get(rb, 0.0)) + float(side[rb]) * 0.5
	var colour: Color = (x[1] as Color).lerp(y[1] as Color, 0.5)
	return [at, colour, mixed, normal, w]

## Area-weighted normals over the mesh welded by position, then averaged with
## their neighbours `passes` times (soft, plain shading; P2-1 did the same).
func _smooth_normals(points: PackedVector3Array, passes: int) -> PackedVector3Array:
	var weld: Dictionary[Vector3i, int] = {}
	var id: PackedInt32Array = []
	for p: Vector3 in points:
		var key: Vector3i = Vector3i(roundi(p.x * 1e5), roundi(p.y * 1e5), roundi(p.z * 1e5))
		if not weld.has(key):
			weld[key] = weld.size()
		id.append(weld[key])
	var count: int = weld.size()
	var acc: PackedVector3Array = []
	acc.resize(count)
	var links: Array[Dictionary] = []
	links.resize(count)
	for i: int in count:
		links[i] = {}
	for t: int in points.size() / 3:
		var a: int = t * 3
		# Godot's front faces wind clockwise: this order points outward.
		var face: Vector3 = (points[a + 2] - points[a]).cross(points[a + 1] - points[a])
		for k: int in 3:
			acc[id[a + k]] += face
			links[id[a + k]][id[a + (k + 1) % 3]] = true
			links[id[a + k]][id[a + (k + 2) % 3]] = true
	for i: int in count:
		acc[i] = acc[i].normalized()
	for _p: int in passes:
		var next: PackedVector3Array = acc.duplicate()
		for i: int in count:
			var sum: Vector3 = acc[i]
			for j: int in links[i]:
				sum += acc[j]
			next[i] = sum.normalized()
		acc = next
	var out: PackedVector3Array = []
	for i: int in points.size():
		out.append(acc[id[i]])
	return out

func _kind(mat_name: String) -> String:
	var key: String = mat_name.to_lower()
	# Eyes and hair close the head (it is open under them): kept, bare, and
	# folded into the egg with the rest of the head.
	if key.contains("skin") or key.contains("hair") or key.contains("eye"):
		return "bare"
	if key.contains("shoe") or key.contains("sock"):
		return "shoes"
	if key.contains("pant") or key.contains("short"):
		return "trousers"
	if key.contains("jacket") or key.contains("shirt2") or key.contains("tie") or key.contains("detail"):
		return "trim"
	return "shirt"

func _rig_name(src_name: String) -> String:
	var side: String = ""
	var base: String = src_name
	for s: String in [".L", ".R"]:
		var at: int = src_name.find(s)
		if at >= 0:
			side = "_" + s.substr(1).to_lower()
			base = src_name.substr(0, at) + src_name.substr(at + 2)
	if not MAP.has(base):
		push_warning("no rig bone for %s, using root" % src_name)
		return "root"
	var to: String = MAP[base]
	return to + side if side != "" and to != "root" else to

func _side(name: String, side: Array) -> String:
	return name.replace(".S", "." + side[0]).replace("_s", "_" + side[1])

func _order(bones: Skeleton3D) -> Array[int]:
	var out: Array[int] = []
	var todo: Array[int] = []
	for b: int in bones.get_bone_count():
		if bones.get_bone_parent(b) < 0:
			todo.append(b)
	while not todo.is_empty():
		var b: int = todo.pop_front()
		out.append(b)
		for c: int in bones.get_bone_children(b):
			todo.append(c)
	return out

func _find(node: Node, type: String) -> Node:
	if node.is_class(type):
		return node
	for child: Node in node.get_children():
		var hit: Node = _find(child, type)
		if hit != null:
			return hit
	return null

func _xf(node: Node) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	var n: Node = node
	while n != null:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
