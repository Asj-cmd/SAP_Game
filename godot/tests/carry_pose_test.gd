extends SceneTree
## PT11-1: the overhead carry, solved per figure at runtime (CarryIK). For each
## of the six family members in three carry clips, the arms are solved the way
## FigureAnimator does in play and the bundle is placed on the palms:
##   - both palm centres inside the bundle's footprint (44 x 26, origin at its
##     bottom centre, turned with the figure);
##   - both palms facing up (normal . up >= 0.8);
##   - the bundle clear of the drawn head top (hair included) by >= 0.5 cm (the
##     solver aims for 2; the younger girl's right arm reaches 0.8 over her
##     buns); the boys' mohawk spikes stand 5-6 cm over the scalp, out of their
##     arms' reach, so for them the spike tips are inside the bundle instead
##     (its top >= crown + 1);
##   - each palm centre 0-3.5 cm under the bundle's bottom (the hand is about
##     2.5 cm thick, so it touches; never inside the bundle);
##   - each clavicle within 10 deg of the clip's (relaxed shoulders).
##
##   godot --headless --path godot --script res://tests/carry_pose_test.gd

const EXPECTED_CHECKS: int = 90
const CLIPS: Array[Array] = [
	[&"carry_idle", 0.5],
	[&"carry_jog", 0.3],
	[&"carry_crouch_idle", 0.5],
]
## Cash bundle (art/models/cash.glb): width across the body, depth, height.
const BUNDLE: Vector3 = Vector3(44.0, 17.0, 26.0)
## Members whose hair the arms cannot clear (the spikes sit inside the bundle).
const HAIR_IN_BUNDLE: Array[StringName] = [&"elder_boy", &"younger_boy"]

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()
var _frame: int = 0
## [art, member, clip]
var _cases: Array[Array] = []

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_build()
		return false
	if _frame < 3:
		return false
	print("=== Carry pose ===")
	for row: Array in _cases:
		_check_case(row[0] as Node3D, row[1] as FamilyMember, row[2] as StringName)
	if _passed + _failed != EXPECTED_CHECKS:
		_failed += 1
		_failures.append("harness: ran %d checks, expected %d - a case was skipped"
			% [_passed + _failed, EXPECTED_CHECKS])
	print("\n%d passed, %d failed" % [_passed, _failed])
	if _failed > 0:
		print("\nFAILURES:")
		for failure: String in _failures:
			print("  - %s" % failure)
	# Free the figures before quitting, so the exit status is the result alone.
	for row: Array in _cases:
		(row[0] as Node3D).get_parent().free()
	_cases.clear()
	quit(1 if _failed > 0 else 0)
	return false

func _build() -> void:
	var theme: ArtTheme = ArtTheme.current()
	var x: float = 0.0
	for who: FamilyMember in theme.family:
		for row: Array in CLIPS:
			var art: Node3D = theme.member_scene(who).instantiate() as Node3D
			theme.shape_figure(art, who)
			var holder: Node3D = Node3D.new()
			holder.position = Vector3(x, 0.0, 0.0)
			holder.set_meta(&"drawn_height", minf(who.height, theme.figure_height))
			x += 300.0
			holder.add_child(art)
			root.add_child(holder)
			FigureAnimation.pose(art, row[0] as StringName, float(row[1]))
			_cases.append([art, who, row[0]])

func _check_case(art: Node3D, who: FamilyMember, clip: StringName) -> void:
	var name: String = "%s/%s" % [who.id, clip]
	var bones: Skeleton3D = art.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var height: float = float(art.get_parent().get_meta(&"drawn_height"))
	var ik: CarryIK = CarryIK.make(art, bones, height)
	if ik == null:
		for i: int in 5:
			_check(name + "/solver", false, true)
		return
	var clavicles: Array[Quaternion] = [bones.get_bone_pose_rotation(bones.find_bone("clavicle_l")),
		bones.get_bone_pose_rotation(bones.find_bone("clavicle_r"))]
	ik.apply(1.0)
	var to_world: Transform3D = bones.global_transform
	var base: Vector3 = ik.base_point()
	var crown: float = (to_world * ik.crown(to_world.basis.inverse() * Vector3.UP)).y
	var facing: Basis = (art.get_parent() as Node3D).global_transform.basis.orthonormalized()
	var outside: PackedStringArray = PackedStringArray()
	var not_up: PackedStringArray = PackedStringArray()
	var off_bottom: PackedStringArray = PackedStringArray()
	var shrugged: PackedStringArray = PackedStringArray()
	for i: int in 2:
		var side: String = ["l", "r"][i]
		var palm: Vector3 = to_world * ik.palm_centre(side)
		var rel: Vector3 = facing.inverse() * (palm - base)
		if absf(rel.x) > BUNDLE.x * 0.5 or absf(rel.z) > BUNDLE.z * 0.5:
			outside.append("%s (%.1f, %.1f)" % [side, rel.x, rel.z])
		var up: float = (to_world.basis * ik.palm_normal(side)).normalized().dot(Vector3.UP)
		if up < 0.8:
			not_up.append("%s %.2f" % [side, up])
		var under: float = base.y - palm.y
		if under < 0.0 or under > 3.5:
			off_bottom.append("%s %.1f" % [side, under])
		var turned: float = ik.clavicle_change(side, clavicles[i])
		if turned > 10.5:
			shrugged.append("%s %.1f" % [side, turned])
	_check(name + "/palms inside the footprint", ", ".join(outside), "")
	_check(name + "/palms face up", ", ".join(not_up), "")
	if who.id in HAIR_IN_BUNDLE:
		_check(name + "/hair tips inside the bundle", base.y + BUNDLE.y >= crown + 1.0, true)
	else:
		_check(name + "/bundle over the head top (%.1f over)" % (base.y - crown), base.y >= crown + 0.5, true)
	_check(name + "/palms 0-3.5 under the bundle", ", ".join(off_bottom), "")
	_check(name + "/clavicles within 10 deg", ", ".join(shrugged), "")

func _check(name: String, got: Variant, want: Variant) -> void:
	if got == want:
		_passed += 1
	else:
		_failed += 1
		_failures.append("%s: got %s, want %s" % [name, got, want])
