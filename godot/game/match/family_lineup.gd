class_name FamilyLineup
extends RefCounted
## The round-start lineup (PT4-2, PT6-9). While the confirmed world counts down,
## the local seat looks through lineup cameras instead of its chase camera; the
## family's name shows above each row and each member's role and who plays it
## under each body. Back to the chase camera when play starts.
##
## Raid 1 of a feud (7 s, PT6-9 / PT7-4): both families stand drawn on either
## side of the main gate, facing each other across the fence: a wide shot along
## the fence for the mode's `lineup_wide_seconds` (2 s), then the local family
## close for the rest, a hard cut. Later raids (3 s, PT10-5): no lineup; the
## chase view stays live under the "RAID N" headline (`kind_for`). The old
## later-raid shot of the family's row was a dark blank screen in playtest 10.
##
## Presentation only. The sim's countdown already holds everyone still; the
## figures shown are drawn-only stand-ins (game_main). Nothing here writes to
## a world.

## The camera stands this far out from the row's middle, this high above the
## lawn, looking at a point this high over the row (the row sits in the lower
## half of the frame, under the round headline). The street railings are within
## their cut-away reach of a camera this far out (fence_cutaway.gdshader).
const DISTANCE: float = 600.0
const EYE: float = 170.0
const LOOK: float = 200.0
const FOV: float = 50.0
## Where the family name sits: its bottom edge this many pixels above a point
## this high over the row (just over the tallest head, 180).
const HEAD: float = 190.0
const NAME_GAP: float = 10.0
const LABEL_GAP: float = 6.0
const LABEL_SIZE: int = 20

## Raid 1's shots (PT7-4): the wide shot for the mode's `lineup_wide_seconds`,
## then the local family close to the end of the countdown (shot_at).
## Raid 1's staging: each family's row stands this far from the fence, on its own
## side, centred on the main gate (the lot's middle). The close camera (DISTANCE
## out) then stands just over the fence and looks back through the 400-wide gate:
## a 4v4 row (750) crosses the fence line within 100 of the gate's middle. At 600
## the end bodies stood in the yard props by the side doors (barbecue, picnic
## table; first frames).
const STAGE_OUT: float = 450.0
## The wide shot: from this far along the fence past the rows' middle, this high,
## looking at a point this high over the gate.
const WIDE_BACK: float = 1250.0
const WIDE_EYE: float = 520.0
const WIDE_LOOK: float = 60.0
## The titles file (PT6-9) and the section each member draws from. Not shown
## since PT7-4 (the lineup shows only role and name); kept with its picker and
## tests in case a later playtest wants the titles back.
const TITLES_PATH: String = "res://content/lineup_titles.cfg"
const FALLBACK_TITLES: Dictionary[StringName, String] = {
	&"dad": "Reads the manual for fun",
	&"mom": "Keeps receipts. All of them.",
	&"son": "Has never closed a cupboard",
	&"daughter": "Has a spreadsheet of grudges",
}
static var _titles: Dictionary[StringName, PackedStringArray] = {}
static var _titles_loaded: bool = false

## The idle gesture (PT6-9): each member's starts this long into its family's
## shot, one after another by slot, and takes GESTURE_TIME there and back.
## PT9-4: longer and further apart (1.3 / 0.25 before), so a still catches
## different members mid-gesture; the other family runs OTHER_LAG behind.
const GESTURE_START: float = 0.15
const GESTURE_STEP: float = 0.45
const GESTURE_TIME: float = 1.6
const OTHER_LAG: float = GESTURE_STEP * 0.5
## Degrees: mom lifts her chin, a daughter tilts her head. A glance aside was
## tried first and could not be seen on the blank egg head. Dad reaches forward
## (the "interact" clip) as if to shake hands over the fence. PT9-4: the head
## turn alone could not be seen either, so mom, son and daughter move their arms
## (arm_targets): stiff, held, no waggle (D2); the son's nod is gone.
const CHIN_DEG: float = 16.0
const TILT_DEG: float = 15.0
## The arm chain each side, shoulder out (bones `<name>_l` / `<name>_r`).
const ARM_BONES: Array[String] = ["clavicle", "upperarm", "lowerarm", "hand"]
## How far a shrug lifts the shoulder: the clavicle's direction gains this much up.
const SHRUG_LIFT: float = 0.35

var active: bool = false
var _camera: Camera3D = null
var _overlay: Control = null
var _names: Array[Label] = []
var _labels: Array[Label] = []

## The title section a member draws from: dad, mom, son (every boy), daughter
## (every girl); &"" for anything else.
static func title_group(member_id: StringName) -> StringName:
	var text: String = String(member_id)
	if text == "dad" or text == "mom":
		return member_id
	if text.ends_with("_boy"):
		return &"son"
	if text.ends_with("_girl"):
		return &"daughter"
	return &""

## Every section of TITLES_PATH (read once), FALLBACK_TITLES' one line for a
## section that is missing or empty.
static func titles() -> Dictionary[StringName, PackedStringArray]:
	if not _titles_loaded:
		_titles_loaded = true
		var text: String = ""
		if FileAccess.file_exists(TITLES_PATH):
			text = FileAccess.get_file_as_string(TITLES_PATH)
		_titles = parse_titles(text)
	return _titles

## `[section]` headers, one title per line under them; `#` comments and blank
## lines skipped, ends trimmed, lines before any header or under an unknown
## header ignored. Every FALLBACK_TITLES section is present afterwards.
static func parse_titles(text: String) -> Dictionary[StringName, PackedStringArray]:
	var found: Dictionary[StringName, PackedStringArray] = {}
	var section: StringName = &""
	for raw: String in text.split("\n"):
		var line: String = raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			section = StringName(line.substr(1, line.length() - 2).strip_edges().to_lower())
			continue
		if not FALLBACK_TITLES.has(section):
			continue
		var lines: PackedStringArray = found.get(section, PackedStringArray())
		lines.append(line)
		found[section] = lines
	for key: StringName in FALLBACK_TITLES:
		if not found.has(key) or found[key].is_empty():
			found[key] = PackedStringArray([FALLBACK_TITLES[key]])
	return found

## One title per member, in the order given (`groups`, title_group per member;
## both families, one after the other), drawn from `seed` only: the same seed
## gives the same titles on every machine. No line twice in the lineup while its
## section has lines left (the first frames had both daughters on one line).
static func pick_titles(sections: Dictionary[StringName, PackedStringArray],
		groups: Array[StringName], seed: int) -> Array[String]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var used: Dictionary[StringName, Array] = {}
	var picked: Array[String] = []
	for group: StringName in groups:
		var lines: PackedStringArray = sections.get(group, PackedStringArray())
		if lines.is_empty():
			picked.append("")
			continue
		var taken: Array = used.get(group, [])
		var free: Array[int] = []
		for i: int in lines.size():
			if not taken.has(i):
				free.append(i)
		if free.is_empty():
			for i: int in lines.size():
				free.append(i)
		var index: int = free[rng.randi_range(0, free.size() - 1)]
		taken.append(index)
		used[group] = taken
		picked.append(lines[index])
	return picked

## PT10-5: what a countdown shows. `first_countdown` is the feud's first raid
## (MatchFlowSystem.countdown_seconds gives it the long first countdown: raid 1,
## a drawn raid 1 replayed, raid 1 of a rematch). With two families that is the
## staged lineup (&"lineup"); every other countdown keeps the live chase view
## under the "RAID N" headline (&"raid_card").
static func kind_for(first_countdown: bool, team_count: int) -> StringName:
	return &"lineup" if first_countdown and team_count == 2 else &"raid_card"

## Which of raid 1's shots (PT7-4) is up `elapsed` seconds into its countdown,
## the wide shot lasting `wide` seconds: 0 the wide shot, 1 the local family.
static func shot_at(elapsed: float, wide: float) -> int:
	return 0 if elapsed < wide else 1

## PT9-4: how many seconds into its gesture clock a family is (`gesture_progress`'s
## `into_shot`), `elapsed` seconds into the lineup, the wide shot lasting `wide`;
## -1 while the family is not on screen. Raid 1 (`staged`): both families from
## the start of the wide shot, the other family OTHER_LAG behind, then the own
## family again from the start of its close shot. A later raid's single shot of
## the own family: from the start.
static func gesture_into(own: bool, elapsed: float, wide: float, staged: bool) -> float:
	if not staged:
		return elapsed if own else -1.0
	if shot_at(elapsed, wide) == 0:
		return elapsed if own else elapsed - OTHER_LAG
	return elapsed - wide if own else -1.0

## PT9-4: what each member does in the lineup: dad reaches (the "interact" clip),
## mom puts her hands on her hips, a son gives one stiff raised-hand wave, a
## daughter shrugs. &"" for anyone else.
static func gesture_kind(group: StringName) -> StringName:
	match group:
		&"dad":
			return &"reach"
		&"mom":
			return &"hands_on_hips"
		&"son":
			return &"wave"
		&"daughter":
			return &"shrug"
	return &""

## PT9-4: where one arm points at the height of its gesture (world directions,
## not normalised): "upper" shoulder to elbow, "lower" elbow to wrist (ZERO =
## left as held), and "lift" how far the shoulder shrugs up. `facing` is the way
## the body faces, `out` the way this arm's shoulder lies from the body's middle
## (level), `right` whether it is the right arm. Empty when this arm stays still.
static func arm_targets(group: StringName, facing: Vector3, out: Vector3, right: bool) -> Dictionary:
	var f: Vector3 = Vector3(facing.x, 0.0, facing.z).normalized()
	var s: Vector3 = Vector3(out.x, 0.0, out.z).normalized()
	var u: Vector3 = Vector3.UP
	match gesture_kind(group):
		&"hands_on_hips":
			# Elbows out and a little back, wrists in to the waist.
			return {"upper": -u * 0.75 + s * 0.55 - f * 0.25, "lower": -u * 0.45 - s * 0.8 + f * 0.3,
				"lift": 0.0}
		&"wave":
			# The right arm only: upper arm out level to the side (about 85° from
			# the body) and a little forward, forearm up and leaning out, so the
			# hand is at head height, well outside the head and in front of it.
			# PT9-5 REDO: the PT9-4 aim (elbow up, forearm straight up, the hand
			# behind the body's plane) read from the angled close shot as a hand
			# scratching behind the head.
			if not right:
				return {}
			return {"upper": s + f * 0.3, "lower": u + s * 0.5 + f * 0.25, "lift": 0.0}
		&"shrug":
			# Shoulders up, elbows at the sides, forearms out forward and apart.
			return {"upper": -u * 0.95 + s * 0.2 + f * 0.1, "lower": f * 0.75 + s * 0.55 + u * 0.1,
				"lift": SHRUG_LIFT}
	return {}

## How far through its idle gesture member `slot` is, 0..1, `into_shot` seconds
## into its family's gesture clock (gesture_into); 0 before it starts and 1
## after it ends.
static func gesture_progress(slot: int, into_shot: float) -> float:
	return clampf((into_shot - GESTURE_START - GESTURE_STEP * float(slot)) / GESTURE_TIME, 0.0, 1.0)

## How much of the gesture shows at `progress`: eases in, holds, eases out, and
## is exactly 0 at both ends (stiff, D2: no overshoot).
static func gesture_weight(progress: float) -> float:
	return smoothstep(0.0, 0.25, progress) * (1.0 - smoothstep(0.75, 1.0, progress))

## The row's middle on the lawn and the way out of the house, from the spawn
## points of the seats in play and the family's cash (which is indoors): the
## outward axis is whichever of x or z the row lies further along from the cash.
static func frame(spawns: Array[Vector3], indoors: Vector3, ground_lift: float) -> Array[Vector3]:
	var middle: Vector3 = Vector3.ZERO
	for point: Vector3 in spawns:
		middle += point
	if not spawns.is_empty():
		middle /= float(spawns.size())
	middle.y -= ground_lift
	var away: Vector3 = middle - indoors
	var out: Vector3 = Vector3(signf(away.x), 0.0, 0.0) if absf(away.x) > absf(away.z) \
		else Vector3(0.0, 0.0, signf(away.z))
	return [middle, out]

## THE naming rule (PT18-1), used wherever a player is named (lineup, lobby
## cards, event lines, HUD, MVP, receipt, newspaper): a human is their name, each
## word's first letter capitalised as family names are (PT10-8), " (you)" after
## the local player's; a player with no name is "Player"; a bot is its role and
## "(bot)". "Sam", "Sam (you)", "Daughter (bot)". `role` follows Kid Swap
## (`slot_words`). Words `seat_you` / `name_bot` in words.cfg.
static func player_text(role: String, shown: String, is_you: bool, is_bot: bool) -> String:
	if is_bot:
		return "%s %s" % [role, Words.say(&"name_bot", "(bot)")]
	var who: String = FamilyNames.capitalise(shown.strip_edges()) if shown.strip_edges() != "" \
		else LobbyState.DEFAULT_PLAYER
	return "%s %s" % [who, Words.say(&"seat_you", "(you)")] if is_you else who

## Every member of `team_id` named for the newspaper, in slot order, from the
## lobby view, by the one rule (`player_text`; PT18-1 replaced PT17-7's "Dad
## (Sam)"); an empty seat is named as a bot, as the photo draws one there.
## `my_team` / `my_slot` / `own_name` name the local player until the view does,
## as in `roster`.
static func paper_roster(view: LobbyState, team_id: StringName, my_team: StringName, my_slot: int,
		own_name: String = "") -> Array[String]:
	var lines: Array[String] = []
	if view == null:
		return lines
	var slots: Array[int] = []
	for seat: LobbyState.Seat in view.seats:
		if seat.team == team_id:
			slots.append(seat.slot)
	slots.sort()
	var words: Array[String] = slot_words(team_id, slots.size())
	for i: int in slots.size():
		var seat: LobbyState.Seat = view.seat_at(team_id, slots[i])
		var role: String = words[i] if i < words.size() else "Member %d" % (i + 1)
		var you: bool = team_id == my_team and seat.slot == my_slot
		var shown: String = seat.name if seat.name != "" else (own_name if you else "")
		var bot: bool = seat.occupant != LobbyState.Occupant.HUMAN and not you
		lines.append(player_text(role, shown, you, bot))
	return lines

## The name the lobby view shows for the person in member `slot` of `team_id`,
## "" for a bot, an empty seat or no view.
static func seat_name(view: LobbyState, team_id: StringName, slot: int) -> String:
	if view == null:
		return ""
	var seat: LobbyState.Seat = view.seat_at(team_id, slot)
	if seat == null or seat.occupant != LobbyState.Occupant.HUMAN:
		return ""
	return seat.name

## Every member of `team_id` as the lobby view has them, one `player_text` each
## in slot order; an empty seat reads "<Role> (empty)". `my_team` / `my_slot`
## mark the local player, whose own name is `own_name` until the view names them.
static func roster(view: LobbyState, team_id: StringName, my_team: StringName, my_slot: int,
		own_name: String = "") -> Array[String]:
	var lines: Array[String] = []
	if view == null:
		return lines
	var slots: Array[int] = []
	for seat: LobbyState.Seat in view.seats:
		if seat.team == team_id:
			slots.append(seat.slot)
	slots.sort()
	var words: Array[String] = slot_words(team_id, slots.size())
	for i: int in slots.size():
		var seat: LobbyState.Seat = view.seat_at(team_id, slots[i])
		var role: String = words[i] if i < words.size() else "Member %d" % (i + 1)
		var you: bool = team_id == my_team and seat.slot == my_slot
		if seat.occupant == LobbyState.Occupant.EMPTY and not you:
			lines.append("%s %s" % [role, Words.say(&"name_empty", "(empty)")])
			continue
		var shown: String = seat.name if seat.name != "" else (own_name if you else "")
		lines.append(player_text(role, shown, you, seat.occupant == LobbyState.Occupant.BOT and not you))
	return lines

## The role words of a family's first `count` slots: slot n names the member its
## body draws (`ArtTheme.member_of`, the active Kid Swap; PT15-2). The "Play as"
## pickers (PT4-3), lobby, lineup, results, receipt and ending all read these.
static func slot_words(team_id: StringName, count: int) -> Array[String]:
	var theme: ArtTheme = ArtTheme.current()
	var ids: Array[StringName] = []
	for slot: int in count:
		var member: FamilyMember = theme.member_of(team_id, slot)
		ids.append(member.id if member != null else &"player")
	return role_words(ids)

## "Dad", "Mom", "Daughter", "Son" per member id, in the order given; "Elder" /
## "Younger" in front only when two children in the row share a sex.
static func role_words(member_ids: Array[StringName]) -> Array[String]:
	var girls: int = 0
	var boys: int = 0
	for id: StringName in member_ids:
		if String(id).ends_with("_girl"):
			girls += 1
		elif String(id).ends_with("_boy"):
			boys += 1
	var words: Array[String] = []
	for id: StringName in member_ids:
		var text: String = String(id)
		var word: String = text.capitalize()
		var twins: bool = false
		if text == "dad":
			word = "Dad"
		elif text == "mom":
			word = "Mom"
		elif text.ends_with("_girl"):
			word = "Daughter"
			twins = girls > 1
		elif text.ends_with("_boy"):
			word = "Son"
			twins = boys > 1
		if twins:
			word = ("Elder " if text.begins_with("elder") else "Younger ") + word
		words.append(word)
	return words

## Builds the overlay under `layer` (once).
func attach(layer: CanvasLayer) -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.visible = false
	layer.add_child(_overlay)
	_names = []
	_labels = []

## Looks through the lineup camera in `viewport` this frame, from `eye` at `look`.
func shoot(viewport: Node, eye: Vector3, look: Vector3) -> void:
	if _camera == null or not is_instance_valid(_camera) or _camera.get_parent() != viewport:
		_camera = Camera3D.new()
		_camera.fov = FOV
		# The chase camera's near plane (PT11-3). Godot's default 0.05 left the
		# depth buffer a unit or so of precision at lineup distance, so the
		# flat lawn-coloured ground box won over the textured lawn laid 0.3-0.6
		# above it: a pale, flat lawn with banded lines in the shadows.
		_camera.near = ChaseCamera.NEAR_PLANE
		_camera.far = 20000.0
		viewport.add_child(_camera)
	_camera.global_position = eye
	_camera.look_at(look, Vector3.UP)
	_camera.current = true
	active = true

## The camera standing out in front of a row (`middle` at its feet, `out` the
## way the row faces), as PT4-2 framed it: the close shot.
func shoot_row(viewport: Node, middle: Vector3, out: Vector3) -> void:
	shoot(viewport, middle + out * DISTANCE + Vector3.UP * EYE, middle + Vector3.UP * LOOK)

## The labels this frame, through the camera `shoot` placed. `rows` holds per
## family a "middle" (the row's middle at its feet), a "name" and a "colour"; and,
## when `per_body`, "bodies": per body a "foot" (its drawn feet) and a "text"
## ("Dad - Sam (you)", PT5-1). Anything behind the camera is hidden.
func label(rows: Array[Dictionary], per_body: bool) -> void:
	if _overlay == null or _camera == null:
		return
	_overlay.visible = true
	var shown: int = 0
	var bodies_shown: int = 0
	for row: Dictionary in rows:
		var top: Vector3 = (row["middle"] as Vector3) + Vector3.UP * HEAD
		if not _camera.is_position_behind(top):
			var name_label: Label = _label_from(_names, shown, UiTheme.HUD_BIG, 0)
			shown += 1
			var at: Vector2 = _camera.unproject_position(top)
			name_label.text = String(row["name"]).to_upper()
			name_label.add_theme_color_override("font_color", row["colour"])
			name_label.reset_size()
			name_label.position = Vector2(at.x - name_label.size.x * 0.5,
				at.y - NAME_GAP - name_label.size.y)
		if not per_body:
			continue
		for body: Dictionary in row.get("bodies", []):
			var foot: Vector3 = body["foot"]
			if _camera.is_position_behind(foot):
				continue
			var at: Vector2 = _camera.unproject_position(foot)
			var who: Label = _label_from(_labels, bodies_shown, UiTheme.HUD, LABEL_SIZE)
			who.text = String(body["text"])
			who.reset_size()
			who.position = Vector2(at.x - who.size.x * 0.5, at.y + LABEL_GAP)
			bodies_shown += 1
	_hide_from(_names, shown)
	_hide_from(_labels, bodies_shown)

## Label `index` of `pool`, made (in `variation`, at `size` px if not 0) if the
## pool is short of it, and shown.
func _label_from(pool: Array[Label], index: int, variation: StringName, size: int) -> Label:
	while pool.size() <= index:
		var made: Label = Label.new()
		made.theme = UiTheme.current()
		made.theme_type_variation = variation
		if size > 0:
			made.add_theme_font_size_override("font_size", size)
		made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		made.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.add_child(made)
		pool.append(made)
	pool[index].visible = true
	return pool[index]

func _hide_from(pool: Array[Label], first: int) -> void:
	for i: int in range(first, pool.size()):
		pool[i].visible = false

## Poses one stand-in's idle gesture (PT6-9) at `progress` (gesture_progress).
## `rig` is what `rig_for` returned for it; `facing` the way it faces (world).
## Dad plays part of the "interact" clip (a stiff reach forward); the others move
## their arms (arm_targets, PT9-4), and mom and a daughter turn the head about a
## world axis from the pose it was held in: mom lifts her chin, a daughter tilts
## hers. Exactly the held pose at 0 and 1. Drawn only.
static func pose_gesture(rig: Dictionary, group: StringName, progress: float, facing: Vector3) -> void:
	if rig.is_empty():
		return
	var player: AnimationPlayer = rig["player"]
	if group == &"dad":
		if progress > 0.0 and progress < 1.0 and player.has_animation(&"interact"):
			if player.current_animation != &"interact":
				player.play(&"interact")
			player.seek(0.4 + 1.2 * progress, true)
		elif player.current_animation != &"idle":
			player.play(&"idle")
			player.seek(0.5, true)
		return
	var skeleton: Skeleton3D = rig["skeleton"]
	var head: int = rig["head"]
	if skeleton == null or head < 0:
		return
	var weight: float = gesture_weight(progress)
	_pose_arms(rig, group, weight, facing)
	var axis: Vector3 = facing.cross(Vector3.UP).normalized()
	var degrees: float = 0.0
	match group:
		# About the body's side axis (facing x up), a positive angle turns the
		# front of the head upward.
		&"mom":
			degrees = CHIN_DEG
		&"son":
			# PT9-4: no nod under the wave (the head dropped under the raised
			# arm and read as ducking).
			degrees = 0.0
		&"daughter":
			axis = facing.normalized()
			degrees = TILT_DEG
	# The axis in the head's own frame at the held pose (rotation about a world
	# axis through the head: G' = R G, so locally R' = G^-1 R G).
	var to_skeleton: Basis = skeleton.global_transform.basis.orthonormalized().inverse()
	var head_basis: Basis = (rig["head_global"] as Basis).orthonormalized()
	var own_axis: Vector3 = (head_basis.inverse() * (to_skeleton * axis)).normalized()
	var held: Quaternion = rig["head_rest"]
	skeleton.set_bone_pose_rotation(head, held * Quaternion(own_axis, deg_to_rad(degrees * weight)))

## PT9-4: both arms back to the held pose, then, `weight` of the way, each one
## pointed as arm_targets says: the shoulder lifted, the upper arm, then the
## forearm (each turned the shortest way, so the hand follows unturned).
static func _pose_arms(rig: Dictionary, group: StringName, weight: float, facing: Vector3) -> void:
	var skeleton: Skeleton3D = rig["skeleton"]
	var arms: Array = rig.get("arms", [])
	for arm: Dictionary in arms:
		var bones: Array[int] = arm["bones"]
		var held: Array[Quaternion] = arm["held"]
		for k: int in bones.size():
			skeleton.set_bone_pose_rotation(bones[k], held[k])
	if weight <= 0.0 or arms.size() != 2:
		return
	var to_world: Transform3D = skeleton.global_transform
	var to_skeleton: Basis = to_world.basis.orthonormalized().inverse()
	var shoulders: Array[Vector3] = []
	for arm: Dictionary in arms:
		shoulders.append(to_world * skeleton.get_bone_global_pose(arm["bones"][1]).origin)
	var middle: Vector3 = (shoulders[0] + shoulders[1]) * 0.5
	var right_way: Vector3 = facing.cross(Vector3.UP)
	for i: int in arms.size():
		var out: Vector3 = shoulders[i] - middle
		out.y = 0.0
		var aim: Dictionary = arm_targets(group, facing, out, out.dot(right_way) > 0.0)
		if aim.is_empty():
			continue
		var bones: Array[int] = arms[i]["bones"]
		var lift: float = aim["lift"]
		if lift > 0.0:
			var reach: Vector3 = skeleton.get_bone_global_pose(bones[1]).origin \
				- skeleton.get_bone_global_pose(bones[0]).origin
			_aim(skeleton, bones[0], bones[1], reach.normalized() + to_skeleton * Vector3.UP * lift, weight)
		_aim(skeleton, bones[1], bones[2], to_skeleton * (aim["upper"] as Vector3), weight)
		_aim(skeleton, bones[2], bones[3], to_skeleton * (aim["lower"] as Vector3), weight)

## Turns `bone` (skeleton space) `weight` of the shortest way from pointing at
## `child` to pointing along `target`.
static func _aim(skeleton: Skeleton3D, bone: int, child: int, target: Vector3, weight: float) -> void:
	var from: Vector3 = skeleton.get_bone_global_pose(child).origin - skeleton.get_bone_global_pose(bone).origin
	if from.length_squared() < 1e-8 or target.length_squared() < 1e-8:
		return
	var a: Vector3 = from.normalized()
	var b: Vector3 = a.slerp(target.normalized(), weight).normalized()
	if a.dot(b) > 0.99999:
		return
	var turn: Quaternion = Quaternion(a, b)
	var parent: int = skeleton.get_bone_parent(bone)
	var parent_turn: Quaternion = Quaternion.IDENTITY
	if parent >= 0:
		parent_turn = skeleton.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, (parent_turn.inverse() * turn * parent_turn
		* skeleton.get_bone_pose_rotation(bone)).normalized())

## What pose_gesture needs for one stand-in whose `art` (in the tree) has just been
## held still in "idle" by `player`: the skeleton, its head bone and the head's
## held pose, and per arm (left, right) its ARM_BONES and their held rotations.
## Empty when the figure has no skeleton or no player.
static func rig_for(art: Node3D, player: AnimationPlayer) -> Dictionary:
	if player == null:
		return {}
	var found: Array[Node] = art.find_children("*", "Skeleton3D", true, false)
	var skeleton: Skeleton3D = found[0] as Skeleton3D if not found.is_empty() else null
	var head: int = skeleton.find_bone("Head") if skeleton != null else -1
	var arms: Array[Dictionary] = []
	if skeleton != null:
		for side: String in ["l", "r"]:
			var bones: Array[int] = []
			var held: Array[Quaternion] = []
			for bone_name: String in ARM_BONES:
				var bone: int = skeleton.find_bone("%s_%s" % [bone_name, side])
				bones.append(bone)
				held.append(skeleton.get_bone_pose_rotation(bone) if bone >= 0 else Quaternion.IDENTITY)
			if not bones.has(-1):
				arms.append({"bones": bones, "held": held})
	return {
		"player": player,
		"skeleton": skeleton,
		"head": head,
		"head_rest": skeleton.get_bone_pose_rotation(head) if head >= 0 else Quaternion.IDENTITY,
		"head_global": skeleton.get_bone_global_pose(head).basis if head >= 0 else Basis.IDENTITY,
		"arms": arms,
	}

## Ends the lineup: the overlay hides and `chase` is the seat's camera again.
func hide(chase: Camera3D) -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.visible = false
	if not active:
		return
	active = false
	if chase != null and is_instance_valid(chase):
		chase.current = true
