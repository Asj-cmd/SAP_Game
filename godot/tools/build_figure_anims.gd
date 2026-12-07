extends SceneTree
## Builds the figures' one animation set (P2-2): `res://art/characters/figure_anims.res`,
## an AnimationLibrary for the baked figure rig, from the Quaternius Universal
## Animation Library (CC0, D10; same rig as the bodies).
##
##   node autobuild/run_tool.mjs build_figure_anims [-- --src=<UAL1_Standard.glb>] [--figure=res://….gltf] [--list]
##
## Reads the library at RUNTIME (GLTFDocument), so the 7.6 MB .glb never has to
## be in the project; it stays in the gitignored autobuild/Incoming/x/ (D10).
##
## What goes into every clip, and why:
##  - ROTATION tracks for the body's 21 big bones (pelvis, spine, neck, head,
##    arms, legs). Rotations apply as they are: the bake (autobuild/figure_bake.mjs)
##    put this library's own idle rotations into the bodies' rest pose, so the two
##    rigs agree. Fingers keep the rest pose (stiff hands, D2), leaf bones are
##    skipped.
##  - ONE position track, the pelvis, as a CHANGE from the library's idle frame 0
##    scaled by figure leg length / library leg length (the bodies' legs are ~7 %
##    longer), so a crouch drops the hips far enough for these legs. Every other
##    bone keeps the body's own bone lengths.
##  - NO scale tracks: the theme's "slightly off" nudges and the family's sizes
##    are bone POSE scales (ArtTheme.shape_figure) and must survive playback.
##  - Clips the sim moves vertically (jumps) may dip the pelvis but never raise
##    it: the sim owns the body's height (`no_lift`).
##  - Arm poses that are not in the library (cash held overhead like a brick,
##    the two-handed push of a throw) are solved by
##    two-bone IK on the figure's own rest skeleton, stored as local rotations of
##    clavicle-relative arm bones, so they ride the torso of whatever clip they
##    are laid over.
##  - Metadata per locomotion clip: `stride_speed`, the speed (model units / s,
##    i.e. cm at the model's natural size, BEFORE ArtTheme.shape_figure scales it)
##    at which the feet do not slide, measured from the library's root-motion
##    copy. The driver (P2-3) sets playback speed = body speed / (stride_speed ×
##    figure scale).
##
## The table CLIPS is the whole set. Names are what the driver plays.

const FPS: float = 30.0
const OUT: String = "res://art/characters/figure_anims.res"
## The body whose skeleton the clips are built against (pelvis rest height, leg
## ratio, IK arm poses). P2-1b: the re-rigged low-poly man; `--figure=` to change.
const FIGURE: String = "res://art/characters/figure_lp_male.gltf"
const SRC_DIR: String = "../autobuild/Incoming/x/Universal Animation Library[Standard]/Unreal-Godot/"
const SRC_FILE: String = "UAL1_Standard.glb"
const RM_FILE: String = "UAL1_Standard_RM.glb"

const BONES: Array[String] = [
	"pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head",
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "ball_l",
	"thigh_r", "calf_r", "foot_r", "ball_r",
]
const ARM_BONES: Array[String] = [
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
]

## One row per clip.
##   src      library clip; from/to trim it (seconds; to < 0 = its end)
##   still    true = one key at `from` (D9: standing still is fully motionless)
##   loop     loops
##   arms     "" (the clip's own), a pose name from _arm_poses, or keys
##            [[t, pose], ...] (seconds from the clip's start; "clip" = its own),
##            or {"cycle": [a, b], "cycles": n}: a -> b -> a, n times per clip
##   speed    plays the library clip this much slower or faster (loops)
##   lean     a key of LEANS: the spine, neck and head bent forward
##   carry    also emit "carry_<name>" with the arms in the carry pose
##            (`carry_arms` names another pose, e.g. carry_crouch)
##   no_lift  the pelvis may dip, never rise (the sim moves the body up)
const CLIPS: Array[Dictionary] = [
	{"name": "idle", "src": "Idle_Loop", "still": true, "carry": true},
	{"name": "walk", "src": "Walk_Formal_Loop", "loop": true, "carry": true},
	{"name": "walk_loose", "src": "Walk_Loop", "loop": true},
	{"name": "jog", "src": "Jog_Fwd_Loop", "loop": true, "carry": true},
	# No carry_sprint: the sprint's lean tips overhead arms forward.
	{"name": "sprint", "src": "Sprint_Loop", "loop": true},
	# Crouch: the library holds its hands up by the face, a sneak (acting, D2);
	# here the arms hang stiff ("rest" = the idle arms, riding the bent torso).
	{"name": "crouch_idle", "src": "Crouch_Idle_Loop", "still": true, "arms": "rest", "carry": true, "carry_arms": "carry_crouch"},
	{"name": "crouch_walk", "src": "Crouch_Fwd_Loop", "loop": true, "arms": "rest", "carry": true, "carry_arms": "carry_crouch"},
	# Jump, made deadpan (D2/D9): the library's is a superhero leap (a wind-up
	# crouch the instant sim jump would not wait for, one arm flung up, a deep
	# landing squat). Kept: lift-off to tuck, ONE held air pose, and the second
	# half of the landing (a shallow dip back to standing); arms stiff throughout.
	{"name": "jump_start", "src": "Jump_Start", "from": 0.27, "to": 0.6, "no_lift": true, "arms": "rest", "carry": true},
	{"name": "jump_air", "src": "Jump_Start", "from": 0.6, "still": true, "no_lift": true, "arms": "rest", "carry": true},
	{"name": "jump_land", "src": "Jump_Land", "from": 0.75, "to": -1.0, "no_lift": true, "arms": "rest", "carry": true},
	{"name": "grab", "src": "PickUp_Table"},
	{"name": "interact", "src": "Interact"},
	{"name": "throw", "src": "Idle_Loop", "still_body": true, "to": 0.9,
		"arms": [[0.0, "carry"], [0.12, "throw_back"], [0.3, "throw_push"], [0.5, "throw_push"], [0.9, "rest"]]},
	{"name": "arms_carry", "src": "Idle_Loop", "still": true, "arms": "carry", "arms_only": true},
	# PT6-11: the end sequence only (the winners dance). Never played in a
	# match.
	{"name": "dance", "src": "Dance_Loop", "loop": true},
	# PT7-5: the end sequence only (the losers' dad on a box, a winner in a
	# recliner). Sitting_Idle_Loop has NO pelvis rotation track (the library's
	# rest holds it), so the old IDENTITY fallback tipped the body over, legs in
	# the air (PT6-11). `rest_fill`: a missing track takes the library's rest.
	{"name": "sit", "src": "Sitting_Idle_Loop", "loop": true, "rest_fill": true},
	# PT11-4: the end sequence only. Every winner dances, no two alike; the
	# losers cry, slump or poke at their noodles (the one place for acting, D2).
	# The library has one dance and no crying, so the rest are library bodies
	# with arm poses solved here (`_arm_poses`), alternating in `cycle`s.
	# The cash winner: a jog on the spot, slowed, the bundle overhead.
	{"name": "carry_dance", "src": "Jog_Fwd_Loop", "loop": true, "speed": 0.62, "arms": "carry"},
	# The armchair winner: "raise the roof", both palms pushing up, ~1.8 a second.
	{"name": "dance_seat", "src": "Sitting_Idle_Loop", "loop": true, "rest_fill": true,
		"arms": {"cycle": ["roof_low", "roof_high"], "cycles": 3}},
	# The winner in the gold tub: both arms overhead, swung side to side.
	{"name": "dance_tub", "src": "Idle_Loop", "loop": true, "to": 2.4,
		"arms": {"cycle": ["sway_l", "sway_r"], "cycles": 2}},
	# The crier on a box: bent over, hands on the face, shoulders jerking up.
	{"name": "cry", "src": "Sitting_Idle_Loop", "loop": true, "rest_fill": true, "lean": "cry",
		"arms": {"cycle": ["cry", "cry_shrug"], "cycles": 6}},
	# Slumped on a box or in the old armchair: bent over, arms hanging between
	# the knees, a slow breath.
	{"name": "slump", "src": "Sitting_Idle_Loop", "loop": true, "rest_fill": true, "lean": "slump",
		"arms": "slump"},
	# Standing over a noodle cup in the left hand, the right hand jabbing at it.
	{"name": "poke_noodles", "src": "Idle_Loop", "loop": true, "to": 2.4, "lean": "noodles",
		"arms": {"cycle": ["poke_up", "poke_down"], "cycles": 4}},
]

## PT11-4: a bend forward at the waist and neck for the end-sequence clips:
## [total degrees (spread over the spine, neck and head by LEAN_SHARES), breath
## degrees (a sine on top), breaths per clip, extra head degrees]. The arm poses
## for these bodies are solved on the body bent this way.
const LEANS: Dictionary[String, Array] = {
	"cry": [16.0, 0.0, 1.0, 14.0],
	"slump": [26.0, 3.0, 1.0, 8.0],
	"noodles": [8.0, 0.0, 1.0, 22.0],
}
const LEAN_SHARES: Dictionary[String, float] = {
	"spine_01": 0.25, "spine_02": 0.25, "spine_03": 0.2, "neck_01": 0.15, "Head": 0.15,
}

var _opts: Dictionary[String, String] = {}
## The library skeleton's rest rotation per bone (for `rest_fill` rows).
var _source_rest: Dictionary[String, Quaternion] = {}
## PT11-4: per leaning bone, the axis (in its parent's space) a forward bend
## turns about: the body's left-right axis, which a forward bend leaves alone.
var _lean_axes: Dictionary[String, Vector3] = {}
## The body's forward and its bend axis (UP x forward), skeleton space.
var _forward: Vector3 = Vector3.FORWARD
var _bend_axis: Vector3 = Vector3.RIGHT

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var eq: int = arg.find("=")
			if eq < 0:
				_opts[arg.substr(2)] = "true"
			else:
				_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	quit(_run())

func _run() -> int:
	var dir: String = ProjectSettings.globalize_path("res://").path_join(SRC_DIR)
	var src_path: String = _opts.get("src", dir.path_join(SRC_FILE))
	var rm_path: String = _opts.get("rm", dir.path_join(RM_FILE))
	var source: Node = _read(src_path)
	if source == null:
		return 1
	var source_player: AnimationPlayer = _find(source, "AnimationPlayer") as AnimationPlayer
	var source_bones: Skeleton3D = _find(source, "Skeleton3D") as Skeleton3D
	if _opts.has("list"):
		for clip: StringName in source_player.get_animation_list():
			print("  %s %.2f" % [clip, source_player.get_animation(clip).length])
		return 0
	for bone: String in BONES:
		var index: int = source_bones.find_bone(bone)
		if index >= 0:
			_source_rest[bone] = source_bones.get_bone_rest(index).basis.get_rotation_quaternion()
	var figure: Node = _read(ProjectSettings.globalize_path(_opts.get("figure", FIGURE)))
	if figure == null:
		return 1
	var bones: Skeleton3D = _find(figure, "Skeleton3D") as Skeleton3D
	var skeleton_path: String = String(_path_from(figure, bones))
	var leg_ratio: float = _leg(bones) / _leg(source_bones)
	print("figure skeleton at '%s', leg ratio %.3f (figure / library)" % [skeleton_path, leg_ratio])

	var rm: Node = _read(rm_path)
	var rm_player: AnimationPlayer = null if rm == null else _find(rm, "AnimationPlayer") as AnimationPlayer

	_lean_setup(bones)
	var poses: Dictionary[String, Dictionary] = _arm_poses(bones, source_player)
	var idle: Animation = source_player.get_animation(&"Idle_Loop")
	var pelvis_zero: Vector3 = _position_at(idle, "pelvis", 0.0)
	var pelvis: int = bones.find_bone("pelvis")
	var pelvis_rest: Vector3 = bones.get_bone_rest(pelvis).origin
	# The pelvis track is in its parent's (root's) space: which way is up there.
	var root_rest: Basis = bones.get_bone_global_rest(bones.get_bone_parent(pelvis)).basis
	var up_local: Vector3 = (root_rest.inverse() * Vector3.UP).normalized()

	var library: AnimationLibrary = AnimationLibrary.new()
	var rows: Array[Dictionary] = []
	for row: Dictionary in CLIPS:
		rows.append(row)
		if row.get("carry", false):
			var carried: Dictionary = row.duplicate()
			carried["name"] = "carry_" + row["name"]
			carried["arms"] = row.get("carry_arms", "carry")
			carried.erase("carry")
			rows.append(carried)
	for row: Dictionary in rows:
		var from_clip: Animation = source_player.get_animation(StringName(row["src"]))
		if from_clip == null:
			push_error("no library clip %s" % row["src"])
			return 1
		var made: Animation = _build(row, from_clip, skeleton_path, poses,
			pelvis_rest, pelvis_zero, leg_ratio, up_local)
		if rm_player != null and row.get("loop", false) and not row.has("speed") \
				and rm_player.has_animation(StringName(row["src"])):
			var travel: float = _travel(rm_player.get_animation(StringName(row["src"])))
			if travel > 0.0:
				# Library metres -> the figure's model units (armature x100), legs scaled.
				made.set_meta(&"stride_speed", travel * 100.0 * leg_ratio)
		library.add_animation(StringName(row["name"]), made)
		print("  %-20s %5.2f s  %3d keys%s%s" % [row["name"], made.length,
			made.track_get_key_count(0), "  loop" if made.loop_mode != Animation.LOOP_NONE else "",
			"  stride %.0f/s" % made.get_meta(&"stride_speed") if made.has_meta(&"stride_speed") else ""])
	library.set_meta(&"skeleton_path", skeleton_path)
	var failed: Error = ResourceSaver.save(library, OUT)
	if failed != OK:
		push_error("could not save %s (%d)" % [OUT, failed])
		return 1
	# A readable summary next to it: what changed in a re-build shows in a diff,
	# and autobuild/anim_sheet.mjs reads the lengths from it.
	var summary: Dictionary = {}
	for clip: StringName in library.get_animation_list():
		var each: Animation = library.get_animation(clip)
		summary[String(clip)] = {"length": snappedf(each.length, 0.001),
			"loop": each.loop_mode != Animation.LOOP_NONE,
			"stride_speed": snappedf(float(each.get_meta(&"stride_speed", 0.0)), 0.1)}
	var notes: FileAccess = FileAccess.open(OUT.get_basename() + ".json", FileAccess.WRITE)
	notes.store_string(JSON.stringify(summary, "  ", false) + "\n")
	notes.close()
	print("wrote %s: %d clips" % [OUT, library.get_animation_list().size()])
	for node: Node in [source, figure, rm]:
		if node != null:
			node.free()
	return 0

func _build(row: Dictionary, source: Animation, skeleton_path: String,
		poses: Dictionary[String, Dictionary], pelvis_rest: Vector3, pelvis_zero: Vector3,
		leg_ratio: float, up_local: Vector3) -> Animation:
	var start: float = float(row.get("from", 0.0))
	var end: float = float(row.get("to", -1.0))
	if end < 0.0:
		end = source.length
	var still: bool = row.get("still", false)
	var still_body: bool = row.get("still_body", false)
	var loop: bool = row.get("loop", false)
	var arms_only: bool = row.get("arms_only", false)
	var speed: float = float(row.get("speed", 1.0))
	var length: float = 1.0 / FPS if still else (end - start) / speed
	var count: int = 1 if still else (int(round(length * FPS)) if loop else int(round(length * FPS)) + 1)
	var made: Animation = Animation.new()
	made.length = length
	made.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var arms: Variant = row.get("arms", "")
	var lean: Array = LEANS.get(String(row.get("lean", "")), [])
	for bone: String in BONES:
		var is_arm: bool = ARM_BONES.has(bone)
		if arms_only and not is_arm:
			continue
		var track: int = made.add_track(Animation.TYPE_ROTATION_3D)
		made.track_set_path(track, NodePath("%s:%s" % [skeleton_path, bone]))
		for k: int in count:
			var t: float = minf(k / FPS, length)
			var at: float = start if (still or still_body) else start + t * speed
			var turn: Quaternion = _rotation_at(source, bone, at)
			if row.get("rest_fill", false) and _track(source, bone, Animation.TYPE_ROTATION_3D) < 0:
				turn = _source_rest.get(bone, Quaternion.IDENTITY)
			if not lean.is_empty() and not is_arm:
				turn = _leaned(bone, turn, lean, t / length)
			if is_arm and not (arms is String and arms == ""):
				turn = _arm_rotation(arms, bone, t, poses, source, start, length)
			made.rotation_track_insert_key(track, t, turn)
	if not arms_only:
		var track: int = made.add_track(Animation.TYPE_POSITION_3D)
		made.track_set_path(track, NodePath("%s:pelvis" % skeleton_path))
		for k: int in count:
			var t: float = minf(k / FPS, length)
			var at: float = start if (still or still_body) else start + t * speed
			var change: Vector3 = (_position_at(source, "pelvis", at) - pelvis_zero) * leg_ratio
			if row.get("no_lift", false):
				var lift: float = change.dot(up_local)
				if lift > 0.0:
					change -= up_local * lift
			made.position_track_insert_key(track, t, pelvis_rest + change)
	return made

## The arm bone's rotation at `t` for an `arms` entry: one pose, or keys.
func _arm_rotation(arms: Variant, bone: String, t: float,
		poses: Dictionary[String, Dictionary], source: Animation, start: float, length: float) -> Quaternion:
	if arms is String:
		return _pose_rotation(String(arms), bone, poses, source, start + t)
	if arms is Dictionary:
		# PT11-4: a -> b -> a, `cycles` times over the clip, eased at each end.
		var pair: Array = arms["cycle"]
		var period: float = length / float(arms.get("cycles", 1))
		var into: float = fmod(t, period) / period
		var w: float = 1.0 - absf(1.0 - 2.0 * into)
		var a0: Quaternion = _pose_rotation(String(pair[0]), bone, poses, source, start + t)
		var b0: Quaternion = _pose_rotation(String(pair[1]), bone, poses, source, start + t)
		return a0.slerp(b0, w * w * (3.0 - 2.0 * w))
	var keys: Array = arms
	var before: Array = keys[0]
	var after: Array = keys[keys.size() - 1]
	for i: int in keys.size():
		var key: Array = keys[i]
		if float(key[0]) <= t:
			before = key
			after = keys[mini(i + 1, keys.size() - 1)]
	var a: Quaternion = _pose_rotation(String(before[1]), bone, poses, source, start + t)
	var b: Quaternion = _pose_rotation(String(after[1]), bone, poses, source, start + t)
	var span: float = float(after[0]) - float(before[0])
	if span <= 0.0:
		return a
	# Smoothstep between keys: arms that move stiffly, without a snap at each key.
	var w: float = clampf((t - float(before[0])) / span, 0.0, 1.0)
	return a.slerp(b, w * w * (3.0 - 2.0 * w))

func _pose_rotation(pose: String, bone: String, poses: Dictionary[String, Dictionary],
		source: Animation, at: float) -> Quaternion:
	if pose == "clip":
		return _rotation_at(source, bone, at)
	var table: Dictionary = poses.get(pose, {})
	if not table.has(bone):
		push_error("no arm pose %s for %s" % [pose, bone])
		return Quaternion.IDENTITY
	return table[bone]

## The arm poses the library does not have, by two-bone IK on the figure's rest
## skeleton (the idle stance). Each is { bone name: local rotation }. Targets are
## in the skeleton's own space, measured from the body (shoulder height, reach).
func _arm_poses(bones: Skeleton3D, library: AnimationPlayer) -> Dictionary[String, Dictionary]:
	var crouch: Animation = library.get_animation(&"Crouch_Idle_Loop")
	bones.reset_bone_poses()
	var up: Vector3 = Vector3.UP
	var head: Vector3 = _at(bones, "Head")
	var pelvis: Vector3 = _at(bones, "pelvis")
	var forward: Vector3 = _at(bones, "ball_l") - _at(bones, "foot_l")
	forward = Vector3(forward.x, 0.0, forward.z).normalized()
	var reach: float = _at(bones, "upperarm_l").distance_to(_at(bones, "lowerarm_l")) \
		+ _at(bones, "lowerarm_l").distance_to(_at(bones, "hand_l"))
	print("arm reach %.3f, head %.3f, pelvis %.3f, forward %s" % [reach, head.y, pelvis.y, forward])
	var poses: Dictionary[String, Dictionary] = {}
	var rest: Dictionary = {}
	for bone: String in ARM_BONES:
		rest[bone] = bones.get_bone_rest(bones.find_bone(bone)).basis.get_rotation_quaternion()
	poses["rest"] = rest
	# Carrying while crouched: the arm poses are torso-relative, and the crouch
	# bends the torso ~80 degrees, so the standing carry pointed the arms straight
	# AHEAD like a battering ram (first sheet). Solved instead on the skeleton bent
	# into the crouch, hands just over the head in world up.
	_bend_into(bones, crouch, 0.0)
	var crouched_head: Vector3 = _at(bones, "Head")
	var low: Dictionary = {}
	for side: String in ["l", "r"]:
		var outward: Vector3 = Vector3(signf(_at(bones, "upperarm_" + side).x - pelvis.x), 0.0, 0.0)
		# PT10-10: hands under the bundle's two ends (13 cm out, was 9), palms up.
		var target: Vector3 = crouched_head + outward * 0.13 + up * 0.24 + forward * 0.02
		_solve_arm(bones, side, target, outward - up * 0.2, low, _carry_hand_aim(forward, outward), outward)
	poses["carry_crouch"] = low
	bones.reset_bone_poses()
	# Each pose: per side, hand target = shoulder + (out, up, forward) in reach
	# fractions, and the way the elbow points.
	var specs: Dictionary[String, Array] = {
		# Cash held stiffly over the head like a brick (D9), elbows out to the
		# sides. PT10-10: the hands sit under the bundle's two ends (a little
		# inside the shoulders, ~13-14 cm either side of the middle; the bundle is
		# 44 across), palms up, fingers forward and in, so it rests ON them. They
		# were a hand-width apart under its middle, fingers tipped up: from the
		# chase camera two stubs poking into the bundle's underside.
		"carry": [Vector3(-0.07, 0.86, 0.06), Vector3(1.0, -0.15, -0.3)],
		# Throw: hands drawn back behind the head, then pushed forward together.
		"throw_back": [Vector3(-0.28, 0.66, -0.22), Vector3(1.0, -0.3, -0.4)],
		"throw_push": [Vector3(-0.26, 0.20, 0.92), Vector3(1.0, -0.6, 0.0)],
	}
	for pose: String in specs:
		var table: Dictionary = {}
		for side: String in ["l", "r"]:
			var shoulder: Vector3 = _at(bones, "upperarm_" + side)
			var outward: Vector3 = Vector3(signf(shoulder.x - pelvis.x), 0.0, 0.0)
			var aim: Vector3 = specs[pose][0]
			var bend: Vector3 = specs[pose][1]
			var target: Vector3 = shoulder + (outward * aim.x + up * aim.y + forward * aim.z) * reach
			var pole: Vector3 = outward * bend.x + up * bend.y + forward * bend.z
			var hand_aim: Vector3 = _carry_hand_aim(forward, outward) if pose == "carry" else Vector3.ZERO
			_solve_arm(bones, side, target, pole, table, hand_aim, outward if pose == "carry" else Vector3.ZERO)
		poses[pose] = table
	_end_poses(bones, library, poses)
	bones.reset_bone_poses()
	return poses

## PT11-4: the end sequence's arm poses, each solved on the body it is played
## over (sitting or standing, bent by its LEANS entry), so the hands land where
## they should: on the face, between the knees, over the head, at a noodle cup.
## Offsets are skeleton units (metres at the model's size).
func _end_poses(bones: Skeleton3D, library: AnimationPlayer, poses: Dictionary[String, Dictionary]) -> void:
	var sit: Animation = library.get_animation(&"Sitting_Idle_Loop")
	var stand: Animation = library.get_animation(&"Idle_Loop")
	var up: Vector3 = Vector3.UP
	var fwd: Vector3 = _forward
	var sides: Dictionary[String, Vector3] = {}
	for side: String in ["l", "r"]:
		sides[side] = Vector3(signf(_at(bones, "upperarm_" + side).x - _at(bones, "pelvis").x), 0.0, 0.0)

	# Crying: the face in both hands, fingers up, palms on the face, elbows down
	# and in; `cry_shrug` the same with both shoulders jerked up.
	for shrug: float in [0.0, 11.0]:
		_bend_into(bones, sit, 0.0, true, LEANS["cry"])
		var bend: float = deg_to_rad(float(LEANS["cry"][0]) + float(LEANS["cry"][3]))
		var face_up: Vector3 = up.rotated(_bend_axis, bend)
		var face_fwd: Vector3 = fwd.rotated(_bend_axis, bend)
		var head: Vector3 = _at(bones, "Head")
		var table: Dictionary = {}
		for side: String in ["l", "r"]:
			var out: Vector3 = sides[side]
			if shrug > 0.0:
				_raise_clavicle(bones, side, out, shrug)
			var wrist: Vector3 = head + face_up * 0.015 + face_fwd * 0.125 + out * 0.045
			_solve_arm(bones, side, wrist, out * 0.5 - face_up + face_fwd * 0.2, table,
				(face_up - out * 0.2).normalized(), out, -face_fwd)
			table["clavicle_" + side] = bones.get_bone_pose_rotation(bones.find_bone("clavicle_" + side))
		poses["cry_shrug" if shrug > 0.0 else "cry"] = table

	# Slumped: arms hanging between the knees, hands down.
	_bend_into(bones, sit, 0.0, true, LEANS["slump"])
	var knees: Vector3 = (_at(bones, "calf_l") + _at(bones, "calf_r")) * 0.5
	var slump: Dictionary = {}
	for side: String in ["l", "r"]:
		var out: Vector3 = sides[side]
		_solve_arm(bones, side, knees + out * 0.06 - up * 0.13 - fwd * 0.04, out - fwd * 0.3, slump)
	poses["slump"] = slump

	# Raise the roof (sitting): palms up, pushed from the shoulders to overhead.
	_bend_into(bones, sit, 0.0, true)
	for pose: String in ["roof_low", "roof_high"]:
		var table: Dictionary = {}
		var lift: float = 0.14 if pose == "roof_low" else 0.46
		for side: String in ["l", "r"]:
			var out: Vector3 = sides[side]
			var shoulder: Vector3 = _at(bones, "upperarm_" + side)
			_solve_arm(bones, side, shoulder + out * 0.13 + up * lift + fwd * 0.1, out - up * 0.2 - fwd * 0.2,
				table, _carry_hand_aim(fwd, out), out)
		poses[pose] = table

	# Swaying in the tub (standing): both hands high over the head, leaning to
	# one side, then the other.
	_bend_into(bones, stand, 0.0)
	var middle: Vector3 = (_at(bones, "upperarm_l") + _at(bones, "upperarm_r")) * 0.5
	for lean_side: String in ["l", "r"]:
		var toward: Vector3 = sides[lean_side]
		var table: Dictionary = {}
		for side: String in ["l", "r"]:
			var out: Vector3 = sides[side]
			_solve_arm(bones, side, middle + toward * 0.3 + out * 0.09 + up * 0.5 + fwd * 0.05, out - fwd * 0.3,
				table, (up + toward * 0.4).normalized(), out, fwd)
		poses["sway_" + lean_side] = table

	# Noodles (standing, bent over the cup): the cup on the left palm in front of
	# the belly, the right hand jabbing down into it.
	_bend_into(bones, stand, 0.0, false, LEANS["noodles"])
	var pelvis: Vector3 = _at(bones, "pelvis")
	var hold_out: Vector3 = sides["l"]
	var hold_wrist: Vector3 = pelvis + up * 0.3 + fwd * 0.26 + hold_out * 0.05
	var hold_aim: Vector3 = _carry_hand_aim(fwd, hold_out)
	var cup_top: Vector3 = hold_wrist + hold_aim * 0.05 + up * 0.13
	for pose: String in ["poke_up", "poke_down"]:
		var table: Dictionary = {}
		_solve_arm(bones, "l", hold_wrist, hold_out - up * 0.5, table, hold_aim, hold_out)
		var high: float = 0.2 if pose == "poke_up" else 0.06
		_solve_arm(bones, "r", cup_top + up * high + sides["r"] * 0.01, sides["r"] - up * 0.4, table,
			(-up + fwd * 0.15).normalized())
		poses[pose] = table

## Turns a clavicle so its shoulder end rises `degrees` (about the body's forward
## axis), on the skeleton's current pose.
func _raise_clavicle(bones: Skeleton3D, side: String, outward: Vector3, degrees: float) -> void:
	var clav: int = bones.find_bone("clavicle_" + side)
	var parent: Basis = bones.get_bone_global_pose(bones.get_bone_parent(clav)).basis.orthonormalized()
	var sign: float = signf(_forward.cross(outward).dot(Vector3.UP))
	var axis: Vector3 = (parent.inverse() * _forward).normalized()
	var turned: Quaternion = Quaternion(axis, deg_to_rad(degrees) * sign) * bones.get_bone_pose_rotation(clav)
	bones.set_bone_pose_rotation(clav, turned)
	bones.force_update_all_bone_transforms()

## PT11-4: the bend axis per leaning bone, from the rest skeleton.
func _lean_setup(bones: Skeleton3D) -> void:
	bones.reset_bone_poses()
	var forward: Vector3 = _at(bones, "ball_l") - _at(bones, "foot_l")
	_forward = Vector3(forward.x, 0.0, forward.z).normalized()
	_bend_axis = Vector3.UP.cross(_forward).normalized()
	for bone: String in LEAN_SHARES:
		var index: int = bones.find_bone(bone)
		var parent: Basis = bones.get_bone_global_rest(bones.get_bone_parent(index)).basis.orthonormalized()
		_lean_axes[bone] = (parent.inverse() * _bend_axis).normalized()

## `turn` (a body bone's local rotation) bent forward by its share of `lean`
## (a LEANS entry) at `share` (0..1) through the clip.
func _leaned(bone: String, turn: Quaternion, lean: Array, share: float) -> Quaternion:
	if not LEAN_SHARES.has(bone):
		return turn
	var total: float = float(lean[0]) + float(lean[1]) * sin(share * TAU * float(lean[2]))
	var degrees: float = total * LEAN_SHARES[bone] + (float(lean[3]) if bone == "Head" else 0.0)
	return Quaternion(_lean_axes[bone], deg_to_rad(degrees)) * turn

## PT4-7 (PT4-6 REDO): in the carry poses the hand is tipped back at the wrist so
## the fingers point forward (a little inward) and only slightly up, palms under
## the bundle. With the hand straight along the forearm the fingers stood 3-6 cm
## up into the bundle's front face. Direction in skeleton space.
## PT10-10: palms up (see _palm_up_roll), the hand nearly level and turned in
## further, so the two hands make a flat shelf under the bundle.
const CARRY_HAND_RISE_DEG: float = 4.0
const CARRY_HAND_INWARD: float = 0.55

func _carry_hand_aim(forward: Vector3, outward: Vector3) -> Vector3:
	var flat: Vector3 = (forward - outward * CARRY_HAND_INWARD).normalized()
	var rise: float = deg_to_rad(CARRY_HAND_RISE_DEG)
	return (flat * cos(rise) + Vector3.UP * sin(rise)).normalized()

## Poses the body (not the arms) as `clip` at `t`: rotations only, which is all
## the arm IK needs to know where the shoulders and head are.
## `rest_fill` and `lean` as the CLIPS row of that name would apply them.
func _bend_into(bones: Skeleton3D, clip: Animation, t: float, rest_fill: bool = false,
		lean: Array = []) -> void:
	bones.reset_bone_poses()
	for bone: String in BONES:
		if not ARM_BONES.has(bone):
			var turn: Quaternion = _rotation_at(clip, bone, t)
			if rest_fill and _track(clip, bone, Animation.TYPE_ROTATION_3D) < 0:
				turn = _source_rest.get(bone, Quaternion.IDENTITY)
			if not lean.is_empty():
				turn = _leaned(bone, turn, lean, 0.0)
			bones.set_bone_pose_rotation(bones.find_bone(bone), turn)
	bones.force_update_all_bone_transforms()

## Two-bone IK for one arm on the skeleton's CURRENT pose (arms at rest): writes
## local rotations for clavicle (unchanged), upper arm, forearm and hand
## (unchanged, or turned so the fingers point along `hand_aim` when it is not
## zero) into `table`.
##
## PT10-10: `palm_outward` not zero (the arm's outward direction) also turns the
## palm to face up: most of the turn at the forearm (round its own length, so
## the wrist stays put), the rest at the hand round its aim.
func _solve_arm(bones: Skeleton3D, side: String, target: Vector3, pole: Vector3, table: Dictionary,
		hand_aim: Vector3 = Vector3.ZERO, palm_outward: Vector3 = Vector3.ZERO,
		palm_want: Vector3 = Vector3.UP) -> void:
	var clav: int = bones.find_bone("clavicle_" + side)
	var upper: int = bones.find_bone("upperarm_" + side)
	var lower: int = bones.find_bone("lowerarm_" + side)
	var hand: int = bones.find_bone("hand_" + side)
	var shoulder: Transform3D = bones.get_bone_global_pose(upper)
	var s: Vector3 = shoulder.origin
	var e: Vector3 = bones.get_bone_global_pose(lower).origin
	var w: Vector3 = bones.get_bone_global_pose(hand).origin
	var l1: float = s.distance_to(e)
	var l2: float = e.distance_to(w)
	var reach: Vector3 = target - s
	var d: float = clampf(reach.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var u: Vector3 = reach.normalized()
	var a: float = acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var v: Vector3 = (pole - u * pole.dot(u)).normalized()
	var elbow: Vector3 = s + l1 * (u * cos(a) + v * sin(a))
	var wrist: Vector3 = s + u * d
	var upper_global: Basis = Basis(Quaternion((e - s).normalized(), (elbow - s).normalized())) * shoulder.basis
	var clav_global: Basis = bones.get_bone_global_pose(clav).basis
	var lower_rest: Transform3D = bones.get_bone_rest(lower)
	var lower_global: Basis = upper_global * lower_rest.basis
	var along: Vector3 = (lower_global * bones.get_bone_rest(hand).origin).normalized()
	lower_global = Basis(Quaternion(along, (wrist - elbow).normalized())) * lower_global
	var palm: Vector3 = Vector3.ZERO
	if hand_aim != Vector3.ZERO and palm_outward != Vector3.ZERO:
		palm = _palm_normal(bones, side, palm_outward)
		var fore_axis: Vector3 = (wrist - elbow).normalized()
		var best: float = -INF
		var best_deg: float = 0.0
		for step: int in 72:
			var deg: float = -180.0 + step * 5.0
			var rolled: Basis = Basis(fore_axis, deg_to_rad(deg)) * lower_global
			var up_dot: float = (_aimed_hand(bones, side, rolled, hand_aim) * palm).normalized().dot(palm_want)
			# A small cost per degree: of two near-equal rolls, the smaller twist.
			var score: float = up_dot - absf(deg) * 0.0004
			if score > best:
				best = score
				best_deg = deg
		lower_global = Basis(fore_axis, deg_to_rad(best_deg)) * lower_global
		print("  carry %s: forearm roll %+.0f deg, palm up %.2f" % [side, best_deg, best + absf(best_deg) * 0.0004])
	table["clavicle_" + side] = bones.get_bone_pose_rotation(clav)
	table["upperarm_" + side] = (clav_global.inverse() * upper_global).get_rotation_quaternion()
	table["lowerarm_" + side] = (upper_global.inverse() * lower_global).get_rotation_quaternion()
	table["hand_" + side] = bones.get_bone_rest(hand).basis.get_rotation_quaternion()
	if hand_aim != Vector3.ZERO:
		# The hand's length axis: wrist to the middle finger's first joint.
		var finger: int = bones.find_bone("middle_01_" + side)
		var axis_local: Vector3 = Vector3.UP if finger < 0 else bones.get_bone_rest(finger).origin.normalized()
		var hand_global: Basis = lower_global * bones.get_bone_rest(hand).basis
		var axis: Vector3 = (hand_global * axis_local).normalized()
		hand_global = Basis(Quaternion(axis, hand_aim.normalized())) * hand_global
		if palm != Vector3.ZERO:
			# What the forearm's 5-degree steps left: a roll round the aim.
			var aim: Vector3 = hand_aim.normalized()
			var now: Vector3 = hand_global * palm
			now = (now - aim * now.dot(aim)).normalized()
			var want: Vector3 = (palm_want - aim * aim.dot(palm_want)).normalized()
			var angle: float = now.signed_angle_to(want, aim)
			hand_global = Basis(aim, angle) * hand_global
			print("  carry %s: hand roll %+.0f deg" % [side, rad_to_deg(angle)])
		table["hand_" + side] = (lower_global.inverse() * hand_global).get_rotation_quaternion()

## The hand's global basis with the forearm at `lower_global` and the hand's
## length turned (shortest arc) to `hand_aim`, as _solve_arm does.
func _aimed_hand(bones: Skeleton3D, side: String, lower_global: Basis, hand_aim: Vector3) -> Basis:
	var hand: int = bones.find_bone("hand_" + side)
	var finger: int = bones.find_bone("middle_01_" + side)
	var axis_local: Vector3 = Vector3.UP if finger < 0 else bones.get_bone_rest(finger).origin.normalized()
	var hand_global: Basis = lower_global * bones.get_bone_rest(hand).basis
	var axis: Vector3 = (hand_global * axis_local).normalized()
	return Basis(Quaternion(axis, hand_aim.normalized())) * hand_global

## PT10-10: the palm's normal in the hand bone's own space: across the knuckles
## (pinky to index) crossed with the hand's length, on the side the thumb's tip
## curls toward. Also checked against the rest stance (arms hanging, palms in):
## both are printed so a rebuild shows if they disagree.
func _palm_normal(bones: Skeleton3D, side: String, outward: Vector3) -> Vector3:
	var hand: int = bones.find_bone("hand_" + side)
	var across: Vector3 = bones.get_bone_rest(bones.find_bone("index_01_" + side)).origin \
		- bones.get_bone_rest(bones.find_bone("pinky_01_" + side)).origin
	var length: Vector3 = bones.get_bone_rest(bones.find_bone("middle_01_" + side)).origin.normalized()
	var n: Vector3 = length.cross(across).normalized()
	var thumb: Transform3D = Transform3D.IDENTITY
	for bone: String in ["thumb_01_", "thumb_02_", "thumb_03_", "thumb_04_leaf_"]:
		var b: int = bones.find_bone(bone + side)
		if b >= 0:
			thumb = thumb * bones.get_bone_rest(b)
	var by_thumb: float = n.dot(thumb.origin.normalized())
	var by_rest: float = (bones.get_bone_global_rest(hand).basis.orthonormalized() * n).dot(-outward)
	print("  palm %s: thumb side %+.2f, faces in at rest %+.2f" % [side, by_thumb, by_rest])
	return n * (1.0 if by_thumb >= 0.0 else -1.0)

## Root travel per second of a root-motion clip, library metres.
func _travel(clip: Animation) -> float:
	var track: int = _track(clip, "root", Animation.TYPE_POSITION_3D)
	if track < 0 or clip.length <= 0.0:
		return 0.0
	var first: Vector3 = clip.position_track_interpolate(track, 0.0)
	var last: Vector3 = clip.position_track_interpolate(track, clip.length)
	return first.distance_to(last) / clip.length

func _rotation_at(clip: Animation, bone: String, t: float) -> Quaternion:
	var track: int = _track(clip, bone, Animation.TYPE_ROTATION_3D)
	return Quaternion.IDENTITY if track < 0 else clip.rotation_track_interpolate(track, t)

func _position_at(clip: Animation, bone: String, t: float) -> Vector3:
	var track: int = _track(clip, bone, Animation.TYPE_POSITION_3D)
	return Vector3.ZERO if track < 0 else clip.position_track_interpolate(track, t)

func _track(clip: Animation, bone: String, kind: Animation.TrackType) -> int:
	for i: int in clip.get_track_count():
		if clip.track_get_type(i) == kind and String(clip.track_get_path(i)).get_slice(":", 1) == bone:
			return i
	return -1

## Where a bone is in the skeleton's current pose (the rest pose unless _bend_into).
func _at(bones: Skeleton3D, bone: String) -> Vector3:
	return bones.get_bone_global_pose(bones.find_bone(bone)).origin

## Hip to ankle, rest pose.
func _leg(bones: Skeleton3D) -> float:
	return _at(bones, "thigh_l").distance_to(_at(bones, "calf_l")) \
		+ _at(bones, "calf_l").distance_to(_at(bones, "foot_l"))

func _read(path: String) -> Node:
	if not FileAccess.file_exists(path):
		push_error("missing %s (extract the Quaternius zips into autobuild/Incoming/x/, D10)" % path)
		return null
	var reader: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var failed: Error = reader.append_from_file(path, state)
	if failed != OK:
		push_error("could not read %s (%d)" % [path, failed])
		return null
	return reader.generate_scene(state)

func _find(root: Node, kind: String) -> Node:
	if root.is_class(kind):
		return root
	var found: Array[Node] = root.find_children("*", kind, true, false)
	return null if found.is_empty() else found[0]

## The path from `top` down to `node` (neither needs to be in the tree).
func _path_from(top: Node, node: Node) -> NodePath:
	var names: PackedStringArray = PackedStringArray()
	var walk: Node = node
	while walk != null and walk != top:
		names.insert(0, String(walk.name))
		walk = walk.get_parent()
	return NodePath("/".join(names))
