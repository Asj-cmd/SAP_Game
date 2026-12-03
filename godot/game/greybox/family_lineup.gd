class_name FamilyLineup
extends RefCounted
## The round-start lineup (PT4-2, PT6-9). While the confirmed world counts down,
## the local seat looks through lineup cameras instead of its chase camera; the
## family's name shows above each row, each member's role and who plays it under
## each body, and a one-line title (`content/lineup_titles.cfg`) under that. Back
## to the chase camera when play starts.
##
## Raid 1 of a feud (6 s, PT6-9): both families stand drawn on either side of the
## main gate, facing each other across the fence: a wide shot along the fence,
## then the local family close, then the other family close, hard cuts. Later
## raids (3 s): the local family's row on its front lawn, as PT4-2.
##
## Presentation only. The sim's countdown already holds everyone still; the
## figures shown are drawn-only stand-ins (greybox_main), and the titles are
## picked from the host's lobby seed, never a world's generator. Nothing here
## writes to a world.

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

## Raid 1's shots (PT6-9), seconds into the countdown: the wide shot until
## WIDE_UNTIL, the local family until OWN_UNTIL, then the other family.
const WIDE_UNTIL: float = 1.5
const OWN_UNTIL: float = 3.75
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
## The title line under the role line.
const TITLE_SIZE: int = 15
const TITLE_ALPHA: float = 0.85

## The titles file (PT6-9) and the section each member draws from.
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
## close shot, one after another by slot, and takes GESTURE_TIME there and back.
const GESTURE_START: float = 0.15
const GESTURE_STEP: float = 0.25
const GESTURE_TIME: float = 1.3
## Degrees: mom lifts her chin, a son drops his head, a daughter tilts hers. A
## glance aside was tried first and could not be seen on the blank egg head.
## Dad reaches forward (the "interact" clip) as if to shake hands over the fence.
const CHIN_DEG: float = 16.0
const NOD_DEG: float = 20.0
const TILT_DEG: float = 15.0

var active: bool = false
var _camera: Camera3D = null
var _overlay: Control = null
var _names: Array[Label] = []
var _labels: Array[Label] = []
var _lines: Array[Label] = []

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

## One title per member of a family, in the order given (`groups`, title_group
## per member), drawn from `seed` only: the same seed gives the same titles on
## every machine. No line twice in one family while its section has lines left.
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

## The seed one family's titles are drawn from: the lobby's seed, apart per
## family so the two families never share a draw.
static func family_seed(seed: int, team_index: int) -> int:
	return seed + 1000003 * (team_index + 1)

## Which of raid 1's shots (PT6-9) is up `elapsed` seconds into its countdown:
## 0 the wide shot, 1 the local family, 2 the other family.
static func shot_at(elapsed: float) -> int:
	if elapsed < WIDE_UNTIL:
		return 0
	if elapsed < OWN_UNTIL:
		return 1
	return 2

## How far through its idle gesture member `slot` is, 0..1, `into_shot` seconds
## into its family's close shot; 0 before it starts and 1 after it ends.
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

## How a body is named wherever a player is named (PT5-1): "<Role> - <name>",
## " (you)" after the local player's own name, "<Role> - Bot" for a bot; a
## player with no name is "Player". "Dad - Sam (you)", "Mom - Bot".
static func player_text(role: String, shown: String, is_you: bool, is_bot: bool) -> String:
	if is_bot:
		return "%s - Bot" % role
	var who: String = shown if shown != "" else LobbyState.DEFAULT_PLAYER
	return "%s - %s%s" % [role, who, " (you)" if is_you else ""]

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
## in slot order; an empty seat reads "<Role> - (empty)". `my_team` / `my_slot`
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
			lines.append("%s - (empty)" % role)
			continue
		var shown: String = seat.name if seat.name != "" else (own_name if you else "")
		lines.append(player_text(role, shown, you, seat.occupant == LobbyState.Occupant.BOT and not you))
	return lines

## The role words of a family's first `count` slots (slot n draws member n of
## the theme's order, without the kid swap): the "Play as" pickers (PT4-3).
static func slot_words(team_id: StringName, count: int) -> Array[String]:
	var theme: ArtTheme = ArtTheme.current()
	var ids: Array[StringName] = []
	for slot: int in count:
		var member: FamilyMember = theme.member_for(team_id, slot, false)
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
	_lines = []

## Looks through the lineup camera in `viewport` this frame, from `eye` at `look`.
func shoot(viewport: Node, eye: Vector3, look: Vector3) -> void:
	if _camera == null or not is_instance_valid(_camera) or _camera.get_parent() != viewport:
		_camera = Camera3D.new()
		_camera.fov = FOV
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
## when `per_body`, "bodies": per body a "foot" (its drawn feet), a "text" ("Dad -
## Sam (you)", PT5-1) and a "title" (PT6-9). Anything behind the camera is hidden.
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
			var line: Label = _label_from(_lines, bodies_shown, UiTheme.HUD, TITLE_SIZE)
			line.text = String(body.get("title", ""))
			line.visible = line.text != ""
			line.modulate.a = TITLE_ALPHA
			line.reset_size()
			line.position = Vector2(at.x - line.size.x * 0.5, who.position.y + who.size.y - 2.0)
			bodies_shown += 1
	_hide_from(_names, shown)
	_hide_from(_labels, bodies_shown)
	_hide_from(_lines, bodies_shown)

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
## Dad plays part of the "interact" clip (a stiff reach forward); the others turn
## the head about a world axis from the pose it was held in: mom lifts her chin,
## a son drops his head, a daughter tilts hers. Exactly the held pose at 0
## and 1. Drawn only.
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
	var axis: Vector3 = facing.cross(Vector3.UP).normalized()
	var degrees: float = 0.0
	match group:
		# About the body's side axis (facing x up), a positive angle turns the
		# front of the head upward.
		&"mom":
			degrees = CHIN_DEG
		&"son":
			degrees = -NOD_DEG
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

## What pose_gesture needs for one stand-in whose `art` (in the tree) has just been
## held still in "idle" by `player`: the skeleton, its head bone and the head's
## held pose. Empty when the figure has no skeleton or no player.
static func rig_for(art: Node3D, player: AnimationPlayer) -> Dictionary:
	if player == null:
		return {}
	var found: Array[Node] = art.find_children("*", "Skeleton3D", true, false)
	var skeleton: Skeleton3D = found[0] as Skeleton3D if not found.is_empty() else null
	var head: int = skeleton.find_bone("Head") if skeleton != null else -1
	return {
		"player": player,
		"skeleton": skeleton,
		"head": head,
		"head_rest": skeleton.get_bone_pose_rotation(head) if head >= 0 else Quaternion.IDENTITY,
		"head_global": skeleton.get_bone_global_pose(head).basis if head >= 0 else Basis.IDENTITY,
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
