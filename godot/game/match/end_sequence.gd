class_name EndSequence
extends Node
## The match end sequence (PT15-15; PT17-5 rebuilt it to the storyboard in
## autobuild/ENDING_STORYBOARD.md): quick sitcom cuts, each a fixed camera on two
## members' gags that read in a still frame, then the family photo, whose flash
## frame becomes the photo on a newspaper front page (FrontPage), then the results.
##   0-3 s    L-A  the losers' dad sobbing into his hands; the mom's yard sale
##   3-6 s    L-B  the son toasting a noodle; the daughter shaking the piggy bank
##   6-9 s    W-A  the winners' dad's money angel; the mom fanning, dancing
##   9-12 s   W-B  the daughter on her cash throne; the son making it rain (single notes)
##   12-13 s  PHOTO the winners in a row, fans up; flash and shutter at 12.5 s
##   13-16 s  the front page
## A smaller family drops a member with its gag, and a shot nobody is left in
## (`plan`). Each shot is a hard cut to its own camera (SHOTS, in its set's
## frame) with a slow push-in. No captions over the shots: they are on the front
## page. Every machine sees the same shots and the same words (`scene_at`); Save
## picture is per machine.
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

## PT17-5 (REVIEW; autobuild/ENDING_STORYBOARD.md): the five shots, in order,
## each two members' gags (EndSet roles by slot) or the photo: which set it
## shows (0 the losers' kerb, 1 the winners' yard: EndSet SQUALOR / LUXURY), the
## slots it is about, how long it runs, and its camera in that set's frame (x =
## UP x out, y up, z out; EndSet's frame): the eye eases from `eye` to `eye_to`
## over the shot, looking at `look`. `focus` is where each slot's gag is (the
## camera slides by the difference when a member is missing, `plan`, so the one
## left is in the middle).
##   L-A  the losers' dad sobbing on his box; the mom's yard sale beside him
##   L-B  the son toasting a noodle over the bin; the daughter shaking the piggy bank
##   W-A  the winners' dad's money angel on the pile; the mom fanning, dancing
##   W-B  the daughter cross-legged on a throne of cash bundles, fanning herself
##        (PT19-6); the son flicking notes off his bundle into a pile at his feet
##   PHOTO the winners lined up in front of their house, fans of notes up; the
##        flash and shutter at PHOTO_FLASH, that frame becomes the front page's photo
const SHOTS: Array[Dictionary] = [
	{"name": &"L-A", "set": 0, "slots": [0, 1], "length": 3.0,
		"eye": Vector3(-5.0, 140.0, 268.0), "eye_to": Vector3(-10.0, 134.0, 236.0), "look": Vector3(-25.0, 92.0, -10.0),
		"focus": {0: Vector3(60.0, 100.0, 10.0), 1: Vector3(-95.0, 115.0, -40.0)}},
	{"name": &"L-B", "set": 0, "slots": [2, 3], "length": 3.0,
		"eye": Vector3(300.0, 140.0, 272.0), "eye_to": Vector3(298.0, 135.0, 242.0), "look": Vector3(290.0, 95.0, 10.0),
		"focus": {2: Vector3(365.0, 115.0, 12.0), 3: Vector3(225.0, 100.0, 10.0)}},
	{"name": &"W-A", "set": 1, "slots": [0, 1], "length": 3.0,
		"eye": Vector3(440.0, 178.0, -55.0), "eye_to": Vector3(436.0, 170.0, -88.0), "look": Vector3(420.0, 70.0, -340.0),
		"focus": {0: Vector3(505.0, 60.0, -350.0), 1: Vector3(330.0, 115.0, -330.0)}},
	{"name": &"W-B", "set": 1, "slots": [2, 3], "length": 3.0,
		"eye": Vector3(470.0, 195.0, 110.0), "eye_to": Vector3(495.0, 188.0, 112.0), "look": Vector3(830.0, 62.0, 140.0),
		"focus": {2: Vector3(785.0, 85.0, 240.0), 3: Vector3(860.0, 90.0, 40.0)}},
	{"name": &"PHOTO", "set": 1, "slots": [0, 1, 2, 3], "length": 1.0,
		"eye": Vector3(140.0, 118.0, 285.0), "eye_to": Vector3(140.0, 115.0, 260.0), "look": Vector3(140.0, 85.0, -300.0),
		"fov": PHOTO_FOV,
		"focus": {0: Vector3(0.0, 110.0, -300.0), 1: Vector3(95.0, 110.0, -300.0), 2: Vector3(-90.0, 110.0, -300.0),
			3: Vector3(185.0, 110.0, -300.0)}},
]
## The photo's flash (and shutter) this far into the photo shot; the flash fades
## over FLASH_FADE.
const PHOTO_FLASH: float = 0.5
## PT17-7 (REVIEW): the photo's longer lens. From 5.7 m it frames about 2.8 m
## of height at the row (the front page's wide photo shows 0.86 of it): the dad's
## head about a sixth under the photo's top, the row about two thirds of its
## height. The eye sits about 0.9 m right of the row's middle, so the row fills
## the left two thirds and the page's stamp lands on bare wall at the top right.
const PHOTO_FOV: float = 32.4
const FLASH_FADE: float = 0.18
## PT17-6: this far into the losers' first shot their small Classifieds photo is taken.
const KERB_GRAB: float = 1.6
## With every member there (`full_plan`): when the winners' set starts (its
## scene clock's zero), when the front page opens, and the whole length (the
## page shows PAGE_HOLD). A smaller plan has its own (`win_at`, `page_at`).
const WIN_AT: float = 6.0
const PAGE_AT: float = 13.0
const PAGE_HOLD: float = 3.0
const LENGTH: float = PAGE_AT + PAGE_HOLD
## PT17-1 (REVIEW): a held page goes on by itself this long after it opens, so the
## game can never sit on it for good.
const PAGE_LIMIT: float = 30.0
## `shot_at`'s answer while the front page is up.
const PAGE: int = 99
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
	# PT17-5: the photo's flash, over the shots and under the page.
	_flash = ColorRect.new()
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_flash)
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

## PT17-5 (REVIEW): the shots a finished feud plays, from the slots each family
## has (`losers` / `winners`: the members with a body, the roster): SHOTS in
## order, each kept only if a slot it is about is there (the photo: any winner),
## each row with `from` (when it starts), `present` (its slots that are there)
## and `shift` (how far its camera slides so the members there are in the middle:
## the mean of their `focus` less the mean of all its `focus`). The same on every
## machine (the roster is the confirmed world's).
static func plan(losers: Array[int], winners: Array[int]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at: float = 0.0
	for row: Dictionary in SHOTS:
		var family: Array[int] = losers if int(row["set"]) == 0 else winners
		var focus: Dictionary = row["focus"]
		var present: Array[int] = []
		var all: Vector3 = Vector3.ZERO
		var here: Vector3 = Vector3.ZERO
		for slot: int in row["slots"]:
			all += focus[slot]
			if family.has(slot):
				present.append(slot)
				here += focus[slot]
		if present.is_empty():
			continue
		var made: Dictionary = row.duplicate()
		made["from"] = at
		made["present"] = present
		made["shift"] = here / present.size() - all / (row["slots"] as Array).size()
		out.append(made)
		at += float(row["length"])
	return out

## Every member of both families (4v4): the five shots, 0-3-6-9-12, page at 13.
static func full_plan() -> Array[Dictionary]:
	return plan([0, 1, 2, 3], [0, 1, 2, 3])

static func _or_full(shots: Array[Dictionary]) -> Array[Dictionary]:
	return shots if not shots.is_empty() else full_plan()

## When the front page opens in `shots` (the end of the last shot).
static func page_at(shots: Array[Dictionary] = []) -> float:
	var p: Array[Dictionary] = _or_full(shots)
	var last: Dictionary = p[p.size() - 1]
	return float(last["from"]) + float(last["length"])

## When the winners' set starts in `shots` (its first shot; the page's time if none).
static func win_at(shots: Array[Dictionary] = []) -> float:
	for row: Dictionary in _or_full(shots):
		if int(row["set"]) == 1:
			return float(row["from"])
	return page_at(shots)

## The whole length of `shots` with the page's PAGE_HOLD.
static func length_of(shots: Array[Dictionary] = []) -> float:
	return page_at(shots) + PAGE_HOLD

## PT17-6: when the losers' small photo for the page's Classifieds is taken:
## KERB_GRAB into the losers' first shot (L-A, or L-B if it is the only one), held
## inside it; -1 with no losers' shot.
static func kerb_at(shots: Array[Dictionary] = []) -> float:
	for row: Dictionary in _or_full(shots):
		if int(row["set"]) == 0:
			return float(row["from"]) + minf(KERB_GRAB, float(row["length"]) - 0.1)
	return -1.0

## When the photo's flash goes off in `shots` (-1: no photo shot).
static func flash_at(shots: Array[Dictionary] = []) -> float:
	for row: Dictionary in _or_full(shots):
		if row["name"] == &"PHOTO":
			return float(row["from"]) + PHOTO_FLASH
	return -1.0

## Which shot of `shots` is up `at` seconds in: its index, PAGE from `page_at`.
static func shot_at(at: float, shots: Array[Dictionary] = []) -> int:
	var p: Array[Dictionary] = _or_full(shots)
	if at >= page_at(p):
		return PAGE
	for i: int in range(p.size() - 1, -1, -1):
		if at >= float(p[i]["from"]):
			return i
	return 0

## A shot's name (&"PAGE" for the page).
static func shot_name(shot: int, shots: Array[Dictionary] = []) -> StringName:
	var p: Array[Dictionary] = _or_full(shots)
	return &"PAGE" if shot < 0 or shot >= p.size() else StringName(p[shot]["name"])

## Which set a shot shows: 0 the losers' (squalor), 1 the winners' (luxury); the
## front page keeps the winners' set behind it.
static func set_of(shot: int, shots: Array[Dictionary] = []) -> int:
	var p: Array[Dictionary] = _or_full(shots)
	if shot < 0 or shot >= p.size():
		return 1
	return int(p[shot]["set"])

## The set on screen `at` seconds in.
static func set_at(at: float, shots: Array[Dictionary] = []) -> int:
	return set_of(shot_at(at, shots), shots)

## PT30-3: which of `begin`'s places is on screen `at` seconds in: the shot's `frame`
## (EndStage), else its set's. The front page holds the last shot's.
static func frame_at(at: float, shots: Array[Dictionary] = []) -> int:
	var p: Array[Dictionary] = _or_full(shots)
	var shot: int = shot_at(at, p)
	var row: Dictionary = p[p.size() - 1 if shot == PAGE else shot]
	return int(row.get("frame", 1 if shot == PAGE else row["set"]))

## The scene clock of the set on screen `at` seconds in: the losers' set from 0,
## the winners' from `win_at` (EndSet's `pose_at` / `clip_at` / `advance` read it).
static func scene_time(at: float, shots: Array[Dictionary] = []) -> float:
	return at if set_at(at, shots) == 0 else at - win_at(shots)

## PT13-2 / PT15-15 / PT17-5: the sound to start when the sequence moves from
## `prev_at` to `at` seconds: &"lose" as the losers' set starts (crossing 0; the
## first call is from -1 to 0), &"win_scene" as the winners' starts (crossing
## `win_at`), &"shutter" at the photo's flash, &"front_page" as the page opens,
## else &"". The same on every machine (REVIEW). A skip stops the clock.
static func jingle_between(prev_at: float, at: float, shots: Array[Dictionary] = []) -> StringName:
	if prev_at < 0.0 and at >= 0.0:
		return &"lose"
	var win: float = win_at(shots)
	if prev_at < win and at >= win:
		return &"win_scene"
	var flash: float = flash_at(shots)
	if flash >= 0.0 and prev_at < flash and at >= flash:
		return &"shutter"
	var page: float = page_at(shots)
	if prev_at < page and at >= page:
		return &"front_page"
	return &""

## How white the photo's flash is `at` seconds in (0..1): 1 at the flash, fading
## to 0 over FLASH_FADE.
static func flash_alpha(at: float, shots: Array[Dictionary] = []) -> float:
	var flash: float = flash_at(shots)
	if flash < 0.0 or at < flash:
		return 0.0
	return clampf(1.0 - (at - flash) / FLASH_FADE, 0.0, 1.0)

## The family a shot shows: the losers' set's shots the losers, the rest (and
## the page) the winners.
static func family_for_shot(shot: int, winner: StringName, loser: StringName, shots: Array[Dictionary] = []) -> StringName:
	return loser if set_of(shot, shots) == 0 else winner

## PT12-1 / PT15-15: what is on screen `at` seconds in: {shot, family, captions
## (every caption shown: none over a shot; on the front page the win line as its
## headline and the loss line in its Classifieds)}. `_viewer_won` (a winner's
## machine or a loser's) is taken so the rule is stated for both, and changes
## nothing: every machine shows the same.
static func scene_at(at: float, winner: StringName, loser: StringName, _viewer_won: bool,
		shots: Array[Dictionary] = []) -> Dictionary:
	var shot: int = shot_at(at, shots)
	var shown: Array[StringName] = []
	if shot == PAGE:
		shown = [&"win", &"loss"]
	return {&"shot": shot, &"family": family_for_shot(shot, winner, loser, shots), &"captions": shown}

## The camera `at` seconds in, in its set's frame: {shot, eye, look}. The eye
## eases from the shot's `eye` to `eye_to`; the look point holds; both slide by
## the shot's `shift`. On the front page the camera holds the last shot's end. Pure.
static func push_in(at: float, shots: Array[Dictionary] = []) -> Dictionary:
	var p: Array[Dictionary] = _or_full(shots)
	var shot: int = shot_at(at, p)
	var index: int = p.size() - 1 if shot == PAGE else shot
	var row: Dictionary = p[index]
	var start: float = float(row["from"])
	var stop: float = start + float(row["length"])
	var t: float = 1.0 if shot == PAGE else clampf((at - start) / maxf(stop - start, 0.001), 0.0, 1.0)
	var eased: float = t * t * (3.0 - 2.0 * t)
	var shift: Vector3 = row.get("shift", Vector3.ZERO)
	return {"shot": shot, "eye": (row["eye"] as Vector3).lerp(row["eye_to"], eased) + shift,
		"look": (row["look"] as Vector3) + shift, "fov": float(row.get("fov", FOV))}

# ---- running ----

## The shots this run plays (`plan`).
var shots_plan: Array[Dictionary] = []
var _flash: ColorRect = null
var _photo: Texture2D = null
## PT17-6: the losers on the kerb, for the page's Classifieds (`kerb_at`).
var _kerb: Texture2D = null

## The sounds the front page wants now (&"page_stamp"); EndFlow plays them.
func take_cues() -> Array[StringName]:
	if _page == null:
		return []
	return _page.take_cues()

## Starts the sequence in `viewport`. `sets[0]` / `sets[1]` frame the losers'
## and the winners' sets: {centre (row middle at the feet), out (the way out of
## the house), side (along the row)}. `won_view` is true on a winner's machine.
## `win_line` / `loss_line` go on the front page (headline, Classifieds),
## `pictured` under its photo. `shots` is the run's `plan` (empty: every member).
func begin(viewport: Node, sets: Array[Dictionary], won_view: bool, win_line: String,
		loss_line: String, pictured: String = "", shots: Array[Dictionary] = []) -> void:
	_shots = sets
	shots_plan = _or_full(shots)
	_won_view = won_view
	_win_line = win_line
	_loss_line = loss_line
	_pictured = pictured
	_photo = null
	_kerb = null
	if _camera == null or not is_instance_valid(_camera) or _camera.get_parent() != viewport:
		if _camera != null and is_instance_valid(_camera):
			_camera.queue_free()
		_camera = Camera3D.new()
		_camera.fov = FOV
		_camera.near = ChaseCamera.NEAR_PLANE
		_camera.far = ChaseCamera.FAR_PLANE
		viewport.add_child(_camera)
	_layer.visible = true
	_page.close()
	_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_page_open = false
	_held = false
	_moved = 0.0
	running = true
	finished = false
	elapsed = 0.0
	_place_camera()
	_camera.current = true

## One frame on: the camera cuts and moves; the photo is taken at the flash;
## the page opens at `page_at`; `finished` at the plan's length unless the page
## is held.
func advance(delta: float) -> void:
	if not running:
		return
	var before: float = elapsed
	elapsed += delta
	var flash: float = flash_at(shots_plan)
	if flash >= 0.0 and before < flash and elapsed >= flash:
		# The frame on screen now (the last one drawn, before the flash shows)
		# is the photo.
		_photo = _grab_screen()
	var kerb: float = kerb_at(shots_plan)
	if kerb >= 0.0 and before < kerb and elapsed >= kerb:
		_kerb = _grab_screen()
	_flash.color = Color(1.0, 1.0, 1.0, flash_alpha(elapsed, shots_plan))
	if elapsed >= page_at(shots_plan) and not _page_open:
		_open_page()
	if page_done(elapsed, _held, shots_plan):
		finished = true
	_place_camera()

## Whether the sequence ends by itself `at` seconds in: at the plan's length
## unless the page is `held` (a mouse move or click on it), and PAGE_LIMIT after
## the page opened even when held (PT17-1). Pure.
static func page_done(at: float, held: bool, shots: Array[Dictionary] = []) -> bool:
	var page: float = page_at(shots)
	return (at >= page + PAGE_HOLD and not held) or at >= page + PAGE_LIMIT

## Ends it: the page hides and `chase` is the seat's camera again.
func end(chase: Camera3D) -> void:
	_layer.visible = false
	_page.close()
	_page_open = false
	if _flash != null:
		_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	if not running:
		return
	running = false
	if _camera != null and is_instance_valid(_camera):
		_camera.current = false
	if chase != null and is_instance_valid(chase):
		chase.current = true

## The frame on screen now, or null (the dummy renderer of headless runs has none).
func _grab_screen() -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)

## The front page: the photo taken at the flash (or, with no photo shot, the
## frame on screen now).
func _open_page() -> void:
	_page_open = true
	var photo: Texture2D = _photo if _photo != null else _grab_screen()
	_page.open(photo, _win_line, _loss_line, _pictured, Time.get_datetime_dict_from_system(), _kerb)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Where the camera is `elapsed` seconds in.
func _place_camera() -> void:
	var index: int = frame_at(elapsed, shots_plan)
	if _camera == null or not is_instance_valid(_camera) or index >= _shots.size():
		return
	var frame: Dictionary = _shots[index]
	var centre: Vector3 = frame["centre"]
	var out: Vector3 = (frame["out"] as Vector3).normalized()
	var side: Vector3 = Vector3.UP.cross(out)
	var eye: Vector3 = capture_eye
	var look: Vector3 = capture_look
	if capture_eye == Vector3.INF:
		var now: Dictionary = push_in(elapsed, shots_plan)
		eye = now["eye"]
		look = now["look"]
		_camera.fov = float(now["fov"])
	_camera.global_position = centre + side * eye.x + Vector3.UP * eye.y + out * eye.z
	_camera.look_at(centre + side * look.x + Vector3.UP * look.y + out * look.z, Vector3.UP)

## Whether `event` ends a sequence `at` seconds in (PT10-11): a fresh press of
## Space or a pad's A button once SKIP_AFTER has passed; on the front page Enter
## too (PT15-15).
static func skips(event: InputEvent, at: float, shots: Array[Dictionary] = []) -> bool:
	if at < SKIP_AFTER:
		return false
	var key: InputEventKey = event as InputEventKey
	if key != null:
		if not key.pressed or key.is_echo():
			return false
		return key.keycode == KEY_SPACE \
			or (at >= page_at(shots) and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER))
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
	if skips(event, elapsed, shots_plan):
		finished = true
