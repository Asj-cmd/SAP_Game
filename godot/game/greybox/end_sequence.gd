class_name EndSequence
extends Node
## The match end sequence (PT6-11, replacing PT2-7's single arc): about ten
## seconds between the match ending and the results panel, in two shots.
##   0-4 s   the losing family on the kerb outside their own SOLD house with
##           their belongings (EndSet SQUALOR, PT10-11): one slow push-in from
##           the road.
##   4-10 s  the winning family in luxury by the pool in their back yard (EndSet
##           LUXURY): a slow arc of at most 60 degrees, bundles raining down.
## Every machine sees the same shots AND the same captions (PT12-1, `scene_at`):
## one caption at a time, in one place (the tilted top band): the loss line in the
## losers' colour over shot 1, the win line in the winners' colour over shot 2. A
## winner's and a loser's machine show exactly the same thing.
## Space (or a pad's A button) after SKIP_AFTER ends it early (PT10-11).
##
## Presentation only. The sim's MATCH_END already holds everyone; the bodies in
## the shots are drawn-only figures GreyBoxMain stands there (the real bodies are
## hidden while it runs), and nothing here writes to a world or the network.
##
## Captions live in ONE file, `content/end_captions.cfg`: four groups (close_win,
## easy_win, close_loss, big_loss), `{family}` = a family's display name (the
## older `{name}` too), and a [margins] section saying which margin still counts
## as close (PT12-1: the feud's bundle margin, `feud_margin`). Picked with the
## host's lineup seed (LobbyState.title_seed), so every machine shows the same
## lines with no new network field.

const CAPTIONS_PATH: String = "res://content/end_captions.cfg"
const GROUPS: Array[StringName] = [&"close_win", &"easy_win", &"close_loss", &"big_loss"]
## A raid margin (winner's raids minus loser's) up to this is close. Since PT12-1
## only used when the tally has no raids (`feud_margin`). REVIEW.
const CLOSE_AT_MOST: int = 1
## PT12-1: a feud bundle margin (winner's total banked minus loser's, the
## receipt's TOTALs) up to this, or below 0, is close. REVIEW.
const CLOSE_BUNDLES_AT_MOST: int = 4
## Mixed into the lineup seed so the captions are not drawn in step with the titles.
const SEED_MIX: int = 0x5E0D11
## The built-in copy, used for a group the file is missing or leaves empty:
## three lines per group, each also in the shipped file (a test checks).
## (Untyped: a typed PackedStringArray value here held plain Arrays and crashed
## the engine when compared.)
const BUILT_IN: Dictionary = {
	&"close_win": [
		"The {family} won by one bundle and have had it framed.",
		"The {family} won by a nose. The nose is now insured.",
		"Dad keeps re-enacting the last raid at dinner. In slow motion.",
	],
	&"easy_win": [
		"Dad leaves the price tags on everything now.",
		"The {family} renamed the dog 'Dividend'.",
		"The {family} bought the house next door just to leave the lights on.",
	],
	&"close_loss": [
		"One bundle short. It was under the sofa the whole time.",
		"The {family} came second. Out of two.",
		"The {family} lost by a bundle. They are suing the bundle.",
	],
	&"big_loss": [
		"The {family} are calling it minimalism.",
		"Mom is selling Dad's car. Dad is still in it.",
		"New house rule: one noodle each.",
	],
}

## Seconds the sequence lasts, when shot 2 starts, and how long before a key may
## skip it (so a key still held from play does not skip it unseen). REVIEW.
const LENGTH: float = 10.0
const SPLIT: float = 4.0
## PT10-11: only Space (or a pad's A button) skips, and only after 3 s. REVIEW.
const SKIP_AFTER: float = 3.0
## Shot 1, the push-in: from FAR to NEAR out in front of the losers' row,
## drifting DRIFT along it, at EYE, looking at LOOK above their feet.
## (PT10-11: the row is 140 out on the pavement and the road runs 220 .. 920
## out, so the camera stands on the road, short of the far kerb's parked cars.)
## (PT10-11 redo: LOOK 85 -> 140, EYE 170 -> 160: the first frame was a third
## empty road.)
## (PT12-2: a straight push-in, eased, no side drift.)
const SQUALOR_FAR: float = 650.0
const SQUALOR_NEAR: float = 540.0
const SQUALOR_EYE: float = 160.0
const SQUALOR_LOOK: float = 140.0
## Shot 2 (PT12-2: was an arc), the same straight eased push-in: from FAR to
## NEAR out from a point AHEAD in front of the winners' row (over the pool), at
## EYE, looking at LOOK above that point.
const LUXURY_FAR: float = 660.0
const LUXURY_NEAR: float = 540.0
const LUXURY_AHEAD: float = 40.0
## (PT12-2 redo: EYE 240 -> 195, LOOK 105 -> 110: from 240 the pool filled the
## bottom third as a flat slab.)
const LUXURY_EYE: float = 195.0
const LUXURY_LOOK: float = 110.0
const FOV: float = 50.0
## PT7-5: smaller captions in a top band (the stack starts CAPTION_TOP down and,
## two lines each, ends inside the top ~20 % at 900 px), the winners' names on
## the bottom edge, so neither covers the figures.
## PT8-4 REDO: 34 -> 40 px and tilted like the HUD headline (PT7-6's caption read
## as plain outlined text).
const TITLE_SIZE: int = 40
const TITLE_TILT_DEG: float = -2.5
const PLAYERS_SIZE: int = 18
const CAPTION_TOP: float = 22.0
const CAPTION_SIDE: float = 160.0

var running: bool = false
## True once the sequence has run its length or been skipped; GreyBoxMain then
## opens the results panel.
var finished: bool = false
var elapsed: float = 0.0

var _camera: Camera3D = null
var _layer: CanvasLayer = null
var _title: Label = null
var _players: Label = null
var _shots: Array[Dictionary] = []
var _won_view: bool = true
var _win_line: String = ""
var _loss_line: String = ""
var _win_colour: Color = Color.WHITE
var _loss_colour: Color = Color.WHITE

## Debug capture only (`--capture-end-eye=` / `--capture-end-look=`): a fixed
## camera in the shot's set frame (x = UP x out, y up, z out); INF = the push-in.
static var capture_eye: Vector3 = Vector3.INF
static var capture_look: Vector3 = Vector3.ZERO
static var _captions: Dictionary = {}
static var _captions_loaded: bool = false

func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 7  # over the HUD text, under the results panel (8)
	_layer.visible = false
	add_child(_layer)
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	# The one caption in the top band (PT12-1: the losers' view no longer adds a
	# second, smaller line), so a line that wraps pushes nothing up.
	var stack: VBoxContainer = VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	stack.offset_left = CAPTION_SIDE
	stack.offset_right = -CAPTION_SIDE
	stack.offset_top = CAPTION_TOP
	stack.add_theme_constant_override("separation", 4)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stack)
	_title = _caption_label(UiTheme.HUD_BIG, TITLE_SIZE)
	# PT7-6: word art on the big caption; PT8-4 REDO: with the HUD headline's tilt,
	# so it sits in a plain holder (the stack would reset a rotation).
	UiTheme.word_art(_title, TITLE_TILT_DEG, maxi(6, roundi(TITLE_SIZE * 0.24)), 4)
	stack.add_child(_tilted_holder(_title))
	# PT5-1: the winners by name, along the bottom during their shot.
	_players = _caption_label(UiTheme.HUD, PLAYERS_SIZE)
	_players.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_players.offset_top = -38.0
	_players.offset_bottom = -10.0
	root.add_child(_players)

## A plain Control holding `label` across its whole width, as tall as the label's
## wrapped text plus room for its tilt; the label keeps its rotation in it.
static func _tilted_holder(label: Label) -> Control:
	var holder: Control = Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(label)
	var fit: Callable = func() -> void:
		label.size = Vector2(holder.size.x, 0.0)
		var need: float = label.get_combined_minimum_size().y
		# The line's ends rise and fall by this much at most (text as wide as the holder).
		var rise: float = ceilf(absf(sin(label.rotation)) * holder.size.x * 0.5)
		label.size = Vector2(holder.size.x, need)
		label.position = Vector2(0.0, rise)
		label.pivot_offset = label.size * 0.5
		if not is_equal_approx(holder.custom_minimum_size.y, need + rise * 2.0):
			holder.custom_minimum_size = Vector2(0.0, need + rise * 2.0)
	holder.resized.connect(fit)
	label.minimum_size_changed.connect(fit)
	return holder

func _caption_label(variation: StringName, size: int) -> Label:
	var made: Label = Label.new()
	made.theme = UiTheme.current()
	made.theme_type_variation = variation
	made.add_theme_font_size_override("font_size", size)
	if variation == UiTheme.HUD_BIG:
		# The headline outline (12) is drawn for 60+ px lines; thinner at these sizes.
		made.add_theme_constant_override("outline_size", maxi(4, roundi(size * 0.22)))
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made

# ---- captions ----

## Which caption group a family's result falls in: `won` or not, by `margin`
## (since PT12-1 normally the feud's bundle margin, `feud_margin`), close when it
## is at most `close_at_most` (a negative margin is always close).
static func group_for(won: bool, margin: int, close_at_most: int) -> StringName:
	var close: bool = margin <= close_at_most
	if won:
		return &"close_win" if close else &"easy_win"
	return &"close_loss" if close else &"big_loss"

## The caption file read once: {group: PackedStringArray, &"close_at_most": int,
## &"close_bundles_at_most": int}.
static func captions() -> Dictionary:
	if not _captions_loaded:
		_captions_loaded = true
		var text: String = ""
		if FileAccess.file_exists(CAPTIONS_PATH):
			text = FileAccess.get_file_as_string(CAPTIONS_PATH)
		_captions = parse_captions(text)
	return _captions

## Parses the caption file: `[group]` sections, one caption per line; `#`
## comments and blank lines skipped; `[margins]` holds `close_bundles_at_most = N`
## (PT12-1) and the older `close_at_most = N`. A group missing or empty takes
## BUILT_IN's lines; a missing or bad margin, CLOSE_BUNDLES_AT_MOST / CLOSE_AT_MOST.
static func parse_captions(text: String) -> Dictionary:
	var lines: Dictionary[StringName, Array] = {}
	for group: StringName in GROUPS:
		lines[group] = []
	var margins: Dictionary[StringName, int] = {
		&"close_at_most": CLOSE_AT_MOST, &"close_bundles_at_most": CLOSE_BUNDLES_AT_MOST}
	var section: StringName = &""
	for raw: String in text.split("\n"):
		var line: String = raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			section = StringName(line.substr(1, line.length() - 2).strip_edges())
			continue
		if section == &"margins":
			var at: int = line.find("=")
			var key: StringName = StringName(line.substr(0, at).strip_edges()) if at > 0 else &""
			if margins.has(key):
				var value: String = line.substr(at + 1).strip_edges()
				if value.is_valid_int() and int(value) >= 0:
					margins[key] = int(value)
		elif lines.has(section):
			lines[section].append(line)
	var found: Dictionary = {}
	for group: StringName in GROUPS:
		found[group] = built_in(group) if lines[group].is_empty() else PackedStringArray(lines[group])
	for key: StringName in margins:
		found[key] = margins[key]
	return found

## PT12-1: how close the feud was, {margin, close_at_most}, for `pick_captions`.
## The margin is the winner's TOTAL minus the loser's, the bundles banked summed
## over every raid in `raid_list` (MatchTally.total_banked, the receipt's TOTAL
## rows), held to `sections`' close_bundles_at_most. A tally with no raids falls
## back to `raid_margin` (raids won minus raids lost) and close_at_most.
static func feud_margin(sections: Dictionary, raid_list: Array, winner: StringName,
		loser: StringName, raid_margin: int) -> Dictionary:
	if raid_list.is_empty():
		return {&"margin": raid_margin,
			&"close_at_most": int(sections.get(&"close_at_most", CLOSE_AT_MOST))}
	return {&"margin": MatchTally.total_banked(raid_list, winner) - MatchTally.total_banked(raid_list, loser),
		&"close_at_most": int(sections.get(&"close_bundles_at_most", CLOSE_BUNDLES_AT_MOST))}

## The two captions of a finished feud: {win, loss, win_group, loss_group}, the
## win line naming `winner_name`, the loss line `loser_name`, each drawn from its
## group by `seed` (the same seed gives the same lines on every machine).
## `close_at_most` below 0 takes the file's close_at_most (the raid-margin rule).
static func pick_captions(sections: Dictionary, margin: int, seed_value: int,
		winner_name: String, loser_name: String, close_at_most: int = -1) -> Dictionary:
	var close: int = close_at_most if close_at_most >= 0 \
		else int(sections.get(&"close_at_most", CLOSE_AT_MOST))
	var win_group: StringName = group_for(true, margin, close)
	var loss_group: StringName = group_for(false, margin, close)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value ^ SEED_MIX
	var wins: PackedStringArray = PackedStringArray(sections.get(win_group, built_in(win_group)))
	var losses: PackedStringArray = PackedStringArray(sections.get(loss_group, built_in(loss_group)))
	var win_line: String = wins[rng.randi_range(0, wins.size() - 1)]
	var loss_line: String = losses[rng.randi_range(0, losses.size() - 1)]
	return {
		&"win": fill(win_line, winner_name),
		&"loss": fill(loss_line, loser_name),
		&"win_group": win_group,
		&"loss_group": loss_group,
	}

## A caption line with its placeholder filled by `family_name`: `{family}` (PT11-5)
## and the older `{name}`, so a file edited before PT11-5 still works.
static func fill(line: String, family_name: String) -> String:
	return line.replace("{family}", family_name).replace("{name}", family_name)

## BUILT_IN's lines for `group` as a PackedStringArray (the constant's literals
## are plain Arrays).
static func built_in(group: StringName) -> PackedStringArray:
	return PackedStringArray(BUILT_IN[group])

## Which shot is up `at` seconds in: 0 the losers' squalor, 1 the winners' luxury.
static func shot_at(at: float) -> int:
	return 0 if at < SPLIT else 1

## PT13-2: the jingle to start when the sequence moves from `prev_at` to `at`
## seconds: &"lose" as the losers' scene starts (crossing 0; the first call is
## from -1 to 0), &"win_scene" as the winners' scene starts (crossing SPLIT), else
## &"". The jingle follows the SCENE, the same on every machine (REVIEW). A skip
## stops the clock, so nothing more crosses.
static func jingle_between(prev_at: float, at: float) -> StringName:
	if prev_at < 0.0 and at >= 0.0:
		return &"lose"
	if prev_at < SPLIT and at >= SPLIT:
		return &"win_scene"
	return &""

## The family a shot shows: shot 0 the losers (squalor), shot 1 the winners
## (luxury), as GreyBoxMain builds the sets.
static func family_for_shot(shot: int, winner: StringName, loser: StringName) -> StringName:
	return loser if shot == 0 else winner

## PT12-1: what is on screen `at` seconds in: {shot, family, caption (&"loss" over
## the losers' shot, &"win" over the winners'), captions (every caption shown:
## always exactly that one)}. `_viewer_won` (a winner's machine or a loser's) is
## taken so the rule is stated for both, and changes nothing: every machine shows
## the same scene with the same one caption in the same place.
static func scene_at(at: float, winner: StringName, loser: StringName, _viewer_won: bool) -> Dictionary:
	var shot: int = shot_at(at)
	var caption: StringName = &"loss" if shot == 0 else &"win"
	return {&"shot": shot, &"family": family_for_shot(shot, winner, loser), &"caption": caption,
		&"captions": [caption]}

# ---- running ----

## Starts the sequence in `viewport`. `shots[0]` / `shots[1]` frame the losers'
## and the winners' sets: {centre (row middle at the feet), out (the way out of
## the house), side (along the row)}. `won_view` is true on a winner's machine.
func begin(viewport: Node, shots: Array[Dictionary], won_view: bool, win_line: String,
		loss_line: String, win_colour: Color, loss_colour: Color, players: String = "") -> void:
	_shots = shots
	_won_view = won_view
	_win_line = win_line
	_loss_line = loss_line
	_win_colour = win_colour.lightened(0.15)
	_loss_colour = loss_colour.lightened(0.15)
	_players.text = players
	if _camera == null or not is_instance_valid(_camera) or _camera.get_parent() != viewport:
		if _camera != null and is_instance_valid(_camera):
			_camera.queue_free()
		_camera = Camera3D.new()
		_camera.fov = FOV
		_camera.near = ChaseCamera.NEAR_PLANE
		_camera.far = ChaseCamera.FAR_PLANE
		viewport.add_child(_camera)
	_layer.visible = true
	running = true
	finished = false
	elapsed = 0.0
	_place_camera()
	_show_captions()
	_camera.current = true

## One frame on: the camera moves; `finished` at LENGTH.
func advance(delta: float) -> void:
	if not running:
		return
	elapsed += delta
	if elapsed >= LENGTH:
		finished = true
	_place_camera()
	_show_captions()

## Ends it: the captions hide and `chase` is the seat's camera again.
func end(chase: Camera3D) -> void:
	_layer.visible = false
	if not running:
		return
	running = false
	if _camera != null and is_instance_valid(_camera):
		_camera.current = false
	if chase != null and is_instance_valid(chase):
		chase.current = true

func _show_captions() -> void:
	# The families' ids do not matter for the caption; the one label shows the
	# scene's caption in its family's colour.
	var scene: Dictionary = scene_at(elapsed, &"", &"", _won_view)
	var win: bool = scene[&"caption"] == &"win"
	_title.visible = true
	_title.text = _win_line if win else _loss_line
	_title.add_theme_color_override("font_color", _win_colour if win else _loss_colour)
	_players.visible = int(scene[&"shot"]) == 1 and _players.text != ""

## Where the camera is `elapsed` seconds in.
func _place_camera() -> void:
	if _camera == null or not is_instance_valid(_camera) or _shots.size() < 2:
		return
	var shot: int = shot_at(elapsed)
	var frame: Dictionary = _shots[shot]
	var centre: Vector3 = frame["centre"]
	var out: Vector3 = (frame["out"] as Vector3).normalized()
	if capture_eye != Vector3.INF:
		# Debug capture only (PT14-3 close-ups): a fixed camera in the set's frame.
		var side: Vector3 = Vector3.UP.cross(out)
		_camera.global_position = centre + side * capture_eye.x + Vector3.UP * capture_eye.y + out * capture_eye.z
		_camera.look_at(centre + side * capture_look.x + Vector3.UP * capture_look.y + out * capture_look.z, Vector3.UP)
		return
	var push: Dictionary = push_in(elapsed)
	var middle: Vector3 = centre + out * float(push["ahead"])
	_camera.global_position = middle + out * float(push["distance"]) + Vector3.UP * float(push["eye"])
	_camera.look_at(middle + Vector3.UP * float(push["look"]), Vector3.UP)

## PT12-2: the camera `at` seconds in, in its shot's frame: a straight eased
## push-in along the set's out direction toward a point `ahead` of the row's
## middle, `distance` out from it, at `eye`, looking at `look` above it. Pure.
static func push_in(at: float) -> Dictionary:
	var shot: int = shot_at(at)
	var t: float = clampf(at / SPLIT, 0.0, 1.0) if shot == 0 \
		else clampf((at - SPLIT) / (LENGTH - SPLIT), 0.0, 1.0)
	var eased: float = t * t * (3.0 - 2.0 * t)
	if shot == 0:
		return {"shot": 0, "ahead": 0.0, "distance": lerpf(SQUALOR_FAR, SQUALOR_NEAR, eased),
			"eye": SQUALOR_EYE, "look": SQUALOR_LOOK}
	return {"shot": 1, "ahead": LUXURY_AHEAD, "distance": lerpf(LUXURY_FAR, LUXURY_NEAR, eased),
		"eye": LUXURY_EYE, "look": LUXURY_LOOK}

## Whether `event` skips a sequence `elapsed` seconds in (PT10-11): a fresh
## press of Space or a pad's A button, once SKIP_AFTER has passed.
static func skips(event: InputEvent, at: float) -> bool:
	if at < SKIP_AFTER:
		return false
	var key: InputEventKey = event as InputEventKey
	if key != null:
		return key.pressed and not key.is_echo() and key.keycode == KEY_SPACE
	var joy: InputEventJoypadButton = event as InputEventJoypadButton
	return joy != null and joy.pressed and joy.button_index == JOY_BUTTON_A

## Every key, mouse button and pad button press is used up here while it runs, so it
## does not also act in the match (Enter would ask for a rematch at once); only
## Space or pad A after SKIP_AFTER (`skips`) ends it early.
func _input(event: InputEvent) -> void:
	if not running:
		return
	var key: InputEventKey = event as InputEventKey
	var button: InputEventMouseButton = event as InputEventMouseButton
	var joy: InputEventJoypadButton = event as InputEventJoypadButton
	var pressed: bool = (key != null and key.pressed and not key.is_echo()) \
		or (button != null and button.pressed) or (joy != null and joy.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if skips(event, elapsed):
		finished = true
