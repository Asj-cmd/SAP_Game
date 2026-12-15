class_name EndSequence
extends Node
## The match end sequence (PT15-15, replacing PT6-11 / PT10-11's two long
## shots): quick sitcom cuts, each a fixed camera on ONE gag that reads in a
## still frame, then the winners' last frame frozen as the photo on a newspaper
## front page (FrontPage), then the results.
##   0-2.5 s   L1  the losers' dad on his box, crying into his noodle cup (close)
##   2.5-5 s   L2  the elder child (2v2: the mom) toasting one noodle on a stick
##                 over the bin fire
##   5-7.5 s   W1  the winners' dad lying on the cash pile doing the money angel,
##                 the mom's victory lap in the background
##   7.5-10 s  W2  the cash cannon by the pool (the daughter; 2v2: the mom)
##   10-13 s   the front page: masthead, date, the win caption as the headline,
##             the frozen photo, "Pictured:" the winners, Classifieds with the
##             loss caption
## Each shot is a hard cut to its own camera (SHOTS, in its set's frame) with a
## slow push-in. No captions over the shots: they are on the front page. Every
## machine sees the same shots and the same words (`scene_at`); Save picture is
## per machine.
## Space (or a pad's A button) after SKIP_AFTER ends it early, straight to the
## results (PT10-11); on the front page Enter does too. The page goes on by
## itself after PAGE_HOLD unless the player moves the mouse or clicks on it,
## which holds it until Space / Enter / Continue (REVIEW), or PAGE_LIMIT 30 s after
## it opened (PT17-1).
##
## Presentation only. The sim's MATCH_END already holds everyone; the bodies in
## the shots are drawn-only figures EndFlow stands there (the real bodies are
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

## PT15-15 (REVIEW): the four shots, in order: when each starts, which set it
## shows (0 the losers' kerb, 1 the winners' yard: EndSet SQUALOR / LUXURY), and
## its camera in that set's frame (x = UP x out, y up, z out; EndSet's frame):
## the eye eases from `eye` to `eye_to` over the shot, looking at `look`.
## L1: close on the losers' dad (EndSet.SQUALOR_SPOTS[0], sitting, face to the
## road), waist up, a little from his left. L2: the toaster's spot and the bin
## (SQUALOR_SPOTS[2], the fire at EndSet.fire_point), the dad at the left edge.
## W1: from the lawn beside the dad's bed pile (LUXURY_PILES[0]), the dad lying
## on it in the middle of the frame (the first cut had him half off the right
## edge; the mom's lap is too far round the pool to share his frame: she is
## off W1, REVIEW). W2: from behind the pool's near end, the water across the
## bottom of the frame, the daughter's cannon (LUXURY_SPOTS[2], firing toward
## -x) right of the middle; this frame becomes the front page's photo.
const SHOTS: Array[Dictionary] = [
	{"name": &"L1", "from": 0.0, "set": 0,
		"eye": Vector3(100.0, 122.0, 172.0), "eye_to": Vector3(92.0, 118.0, 142.0), "look": Vector3(60.0, 98.0, 0.0)},
	{"name": &"L2", "from": 2.5, "set": 0,
		"eye": Vector3(232.0, 124.0, 236.0), "eye_to": Vector3(224.0, 119.0, 204.0), "look": Vector3(200.0, 84.0, 20.0)},
	{"name": &"W1", "from": 5.0, "set": 1,
		"eye": Vector3(690.0, 135.0, -160.0), "eye_to": Vector3(665.0, 128.0, -182.0), "look": Vector3(500.0, 50.0, -330.0)},
	{"name": &"W2", "from": 7.5, "set": 1,
		"eye": Vector3(240.0, 185.0, 520.0), "eye_to": Vector3(225.0, 175.0, 470.0), "look": Vector3(70.0, 10.0, -40.0)},
]
## When the winners' set starts (its scene clock's zero), when the front page
## opens, and the whole length (the page shows PAGE_HOLD).
const WIN_AT: float = 5.0
const PAGE_AT: float = 10.0
const PAGE_HOLD: float = 3.0
const LENGTH: float = PAGE_AT + PAGE_HOLD
## PT17-1 (REVIEW): a held page goes on by itself this long after it opens, so the
## game can never sit on it for good.
const PAGE_LIMIT: float = 30.0
## `shot_at`'s answer while the front page is up.
const PAGE: int = 4
## PT10-11: only Space (or a pad's A button) skips, and only after 3 s. REVIEW.
const SKIP_AFTER: float = 3.0
## Mouse travel (px) on the front page that holds it (a tiny jitter as the cursor
## appears does not).
const HOLD_MOTION: float = 12.0
const FOV: float = 50.0

var running: bool = false
## True once the sequence has run its length or been skipped; GameMain then
## opens the results panel.
var finished: bool = false
var elapsed: float = 0.0

var _camera: Camera3D = null
var _layer: CanvasLayer = null
var _page: FrontPage = null
var _shots: Array[Dictionary] = []
var _won_view: bool = true
var _win_line: String = ""
var _loss_line: String = ""
var _pictured: String = ""
var _page_open: bool = false
var _held: bool = false
var _moved: float = 0.0

## Debug capture only (`--capture-end-eye=` / `--capture-end-look=`): a fixed
## camera in the shot's set frame (x = UP x out, y up, z out); INF = the shot's own.
static var capture_eye: Vector3 = Vector3.INF
static var capture_look: Vector3 = Vector3.ZERO
static var _captions: Dictionary = {}
static var _captions_loaded: bool = false

func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 7  # over the HUD text, under the results panel (8)
	_layer.visible = false
	add_child(_layer)
	_page = FrontPage.new()
	_page.visible = false
	_page.continue_pressed.connect(func() -> void: finished = true)
	_page.held.connect(func() -> void: _held = true)
	_layer.add_child(_page)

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

# ---- the shot table ----

## Which shot is up `at` seconds in: 0..3 (SHOTS), PAGE from PAGE_AT.
static func shot_at(at: float) -> int:
	if at >= PAGE_AT:
		return PAGE
	for i: int in range(SHOTS.size() - 1, -1, -1):
		if at >= float(SHOTS[i]["from"]):
			return i
	return 0

## Which set a shot shows: 0 the losers' (squalor), 1 the winners' (luxury); the
## front page keeps the winners' set behind it.
static func set_of(shot: int) -> int:
	if shot >= SHOTS.size():
		return 1
	return int(SHOTS[shot]["set"])

## The set on screen `at` seconds in.
static func set_at(at: float) -> int:
	return set_of(shot_at(at))

## The scene clock of the set on screen `at` seconds in: the losers' set from 0,
## the winners' from WIN_AT (EndSet's `pose_at` / `clip_at` / `advance` read it).
static func scene_time(at: float) -> float:
	return at if set_at(at) == 0 else at - WIN_AT

## PT13-2 / PT15-15: the sound to start when the sequence moves from `prev_at`
## to `at` seconds: &"lose" as the losers' set starts (crossing 0; the first call
## is from -1 to 0), &"win_scene" as the winners' starts (crossing WIN_AT),
## &"front_page" as the page opens (crossing PAGE_AT; PT15-16 gives it its
## shutter and press), else &"". The same on every machine (REVIEW). A skip stops
## the clock, so nothing more crosses.
static func jingle_between(prev_at: float, at: float) -> StringName:
	if prev_at < 0.0 and at >= 0.0:
		return &"lose"
	if prev_at < WIN_AT and at >= WIN_AT:
		return &"win_scene"
	if prev_at < PAGE_AT and at >= PAGE_AT:
		return &"front_page"
	return &""

## The family a shot shows: the losers' set's shots the losers, the rest (and
## the page) the winners.
static func family_for_shot(shot: int, winner: StringName, loser: StringName) -> StringName:
	return loser if set_of(shot) == 0 else winner

## PT12-1 / PT15-15: what is on screen `at` seconds in: {shot, family, captions
## (every caption shown: none over a shot; on the front page the win line as its
## headline and the loss line in its Classifieds)}. `_viewer_won` (a winner's
## machine or a loser's) is taken so the rule is stated for both, and changes
## nothing: every machine shows the same.
static func scene_at(at: float, winner: StringName, loser: StringName, _viewer_won: bool) -> Dictionary:
	var shot: int = shot_at(at)
	var shown: Array[StringName] = []
	if shot == PAGE:
		shown = [&"win", &"loss"]
	return {&"shot": shot, &"family": family_for_shot(shot, winner, loser), &"captions": shown}

## The camera `at` seconds in, in its set's frame: {shot, eye, look}. The eye
## eases from the shot's `eye` to `eye_to`; the look point holds. On the front
## page the camera holds W2's last place. Pure.
static func push_in(at: float) -> Dictionary:
	var shot: int = shot_at(at)
	var row: Dictionary = SHOTS[mini(shot, SHOTS.size() - 1)]
	var start: float = float(row["from"])
	var stop: float = PAGE_AT if shot >= SHOTS.size() - 1 else float(SHOTS[shot + 1]["from"])
	var t: float = 1.0 if shot == PAGE else clampf((at - start) / maxf(stop - start, 0.001), 0.0, 1.0)
	var eased: float = t * t * (3.0 - 2.0 * t)
	return {"shot": shot, "eye": (row["eye"] as Vector3).lerp(row["eye_to"], eased), "look": row["look"]}

# ---- running ----

## Starts the sequence in `viewport`. `shots[0]` / `shots[1]` frame the losers'
## and the winners' sets: {centre (row middle at the feet), out (the way out of
## the house), side (along the row)}. `won_view` is true on a winner's machine.
## `win_line` / `loss_line` go on the front page (headline, Classifieds),
## `pictured` under its photo.
func begin(viewport: Node, shots: Array[Dictionary], won_view: bool, win_line: String,
		loss_line: String, pictured: String = "") -> void:
	_shots = shots
	_won_view = won_view
	_win_line = win_line
	_loss_line = loss_line
	_pictured = pictured
	if _camera == null or not is_instance_valid(_camera) or _camera.get_parent() != viewport:
		if _camera != null and is_instance_valid(_camera):
			_camera.queue_free()
		_camera = Camera3D.new()
		_camera.fov = FOV
		_camera.near = ChaseCamera.NEAR_PLANE
		_camera.far = ChaseCamera.FAR_PLANE
		viewport.add_child(_camera)
	_layer.visible = true
	_page.visible = false
	_page_open = false
	_held = false
	_moved = 0.0
	running = true
	finished = false
	elapsed = 0.0
	_place_camera()
	_camera.current = true

## One frame on: the camera cuts and moves; the page opens at PAGE_AT;
## `finished` at LENGTH unless the page is held.
func advance(delta: float) -> void:
	if not running:
		return
	elapsed += delta
	if elapsed >= PAGE_AT and not _page_open:
		_open_page()
	if page_done(elapsed, _held):
		finished = true
	_place_camera()

## Whether the sequence ends by itself `at` seconds in: at LENGTH unless the page is
## `held` (a mouse move or click on it), and at PAGE_AT + PAGE_LIMIT even when held
## (PT17-1). Pure.
static func page_done(at: float, held: bool) -> bool:
	return (at >= LENGTH and not held) or at >= PAGE_AT + PAGE_LIMIT

## Ends it: the page hides and `chase` is the seat's camera again.
func end(chase: Camera3D) -> void:
	_layer.visible = false
	_page.visible = false
	_page_open = false
	if not running:
		return
	running = false
	if _camera != null and is_instance_valid(_camera):
		_camera.current = false
	if chase != null and is_instance_valid(chase):
		chase.current = true

## The front page: the frame on screen now (W2's last) becomes its photo.
func _open_page() -> void:
	_page_open = true
	var photo: Texture2D = null
	# The dummy renderer (headless runs) has no image to read back.
	if DisplayServer.get_name() != "headless":
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and not image.is_empty():
			photo = ImageTexture.create_from_image(image)
	_page.open(photo, _win_line, _loss_line, _pictured, Time.get_datetime_dict_from_system())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Where the camera is `elapsed` seconds in.
func _place_camera() -> void:
	if _camera == null or not is_instance_valid(_camera) or _shots.size() < 2:
		return
	var frame: Dictionary = _shots[set_at(elapsed)]
	var centre: Vector3 = frame["centre"]
	var out: Vector3 = (frame["out"] as Vector3).normalized()
	var side: Vector3 = Vector3.UP.cross(out)
	var eye: Vector3 = capture_eye
	var look: Vector3 = capture_look
	if capture_eye == Vector3.INF:
		var now: Dictionary = push_in(elapsed)
		eye = now["eye"]
		look = now["look"]
	_camera.global_position = centre + side * eye.x + Vector3.UP * eye.y + out * eye.z
	_camera.look_at(centre + side * look.x + Vector3.UP * look.y + out * look.z, Vector3.UP)

## Whether `event` ends a sequence `at` seconds in (PT10-11): a fresh press of
## Space or a pad's A button once SKIP_AFTER has passed; on the front page Enter
## too (PT15-15).
static func skips(event: InputEvent, at: float) -> bool:
	if at < SKIP_AFTER:
		return false
	var key: InputEventKey = event as InputEventKey
	if key != null:
		if not key.pressed or key.is_echo():
			return false
		return key.keycode == KEY_SPACE \
			or (at >= PAGE_AT and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER))
	var joy: InputEventJoypadButton = event as InputEventJoypadButton
	return joy != null and joy.pressed and joy.button_index == JOY_BUTTON_A

## Every key and pad button press is used up here while it runs, so it does not
## also act in the match (Enter would ask for a rematch at once); only `skips`
## ends it early. Mouse clicks are used up too until the front page opens; then
## they go to the page (its buttons), and moving the mouse or clicking holds it.
func _input(event: InputEvent) -> void:
	if not running:
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	var button: InputEventMouseButton = event as InputEventMouseButton
	if _page_open:
		if motion != null:
			_moved += motion.relative.length()
			if _moved > HOLD_MOTION:
				_held = true
			return
		if button != null:
			if button.pressed:
				_held = true
			return
	var key: InputEventKey = event as InputEventKey
	var joy: InputEventJoypadButton = event as InputEventJoypadButton
	var pressed: bool = (key != null and key.pressed and not key.is_echo()) \
		or (button != null and button.pressed) or (joy != null and joy.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if skips(event, elapsed):
		finished = true
