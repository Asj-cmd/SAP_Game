class_name FrameLog
extends Node
## Real frame times at the start of a match (PT6-3), `--frame-log=N`.
##
## From the moment a match is first on screen (the lineup), every real frame's
## wall-clock interval is recorded for N seconds, with what ran in it: sim ticks
## and their cost split into bots and the world step, the presentation passes,
## first-time loads, and the renderer's own CPU/GPU time for the seat. At the end
## it prints the worst frames with those tags and how many went over 33 / 50 ms,
## split into the lineup and the first 10 s and 20 s of play (PT13-3), and on a
## guest the gaps between host tick messages and each keyframe's snap of the
## drawn bodies (`net_arrival`, `net_snap`, fed by MatchLink). It writes the same report to
## `user://frame_log.txt` and quits.
##
## Debug only, not a verify gate: wall-clock on a laptop is noisy. It works in the
## exported build too (`CashGrab.exe -- --solo --frame-log=15`). Reads clocks and
## prints; changes nothing the rules decide or anything that is drawn.

const TAG: String = "FRAME_LOG"
## Frames listed in the report.
const WORST: int = 15
## The play window the PT6-3 target is about (seconds after the lineup ends).
const PLAY_WINDOW: float = 10.0
## The longer play window PT13-3 reports too (no more than 3 frames over 33 ms).
const PLAY_LONG: float = 20.0

## Collecting this frame's notes. Off (the default) makes every call a return.
static var _on: bool = false
static var _notes: Dictionary[String, float] = {}
## PT13-3, a guest's network timing: the wall clock of every host tick message
## that arrived (usec), and each keyframe's snap of the drawn (predicted) bodies,
## [usec, own body cm, worst other body cm].
static var _arrivals: PackedInt64Array = PackedInt64Array()
static var _snaps: Array[PackedFloat64Array] = []
## PT14-2: MatchLink's network counters as of the last frame (MatchLink.NetStats).
static var net_counters: String = ""

var _seconds: float = 15.0
var _started_usec: int = -1
var _last_usec: int = -1
var _rows: Array[Dictionary] = []
var _play_from: float = -1.0
var _seat_rid: RID = RID()
var _done: bool = false

## The flag, or null when the run did not ask for it.
static func requested(args: PackedStringArray) -> FrameLog:
	for arg: String in args:
		if arg.begins_with("--frame-log"):
			var log: FrameLog = FrameLog.new()
			var value: String = arg.trim_prefix("--frame-log").trim_prefix("=")
			if value.is_valid_float():
				log._seconds = maxf(1.0, float(value))
			_on = true
			return log
	return null

## A microsecond stamp to pass to `add`, or 0 when nothing is logging.
static func now() -> int:
	return Time.get_ticks_usec() if _on else 0

## Adds the time since `since_usec` (from `now`) to `tag` for this frame.
static func add(tag: String, since_usec: int) -> void:
	if not _on or since_usec == 0:
		return
	_notes[tag] = _notes.get(tag, 0.0) + float(Time.get_ticks_usec() - since_usec) / 1000.0

## Adds `ms` already measured elsewhere to `tag` for this frame.
static func note(tag: String, ms: float) -> void:
	if _on:
		_notes[tag] = _notes.get(tag, 0.0) + ms

## A named thing that happened this frame, with no time of its own.
static func mark(tag: String) -> void:
	if _on:
		_notes[tag] = _notes.get(tag, 0.0)

## True while a log is collecting (callers skip work they would only log).
static func logging() -> bool:
	return _on

## A guest received one host tick message (PT13-3).
static func net_arrival() -> void:
	if _on:
		_arrivals.append(Time.get_ticks_usec())

## A guest adopted a keyframe: how far its own drawn body and the worst other
## body jumped, in sim units (cm). PT13-3.
static func net_snap(own_cm: float, other_cm: float) -> void:
	if _on:
		_snaps.append(PackedFloat64Array([float(Time.get_ticks_usec()), own_cm, other_cm]))
		_notes["keyframe snap %.1f/%.1f" % [own_cm, other_cm]] = 0.0

func _ready() -> void:
	process_priority = -1000 # before everything else in the frame
	RenderingServer.frame_post_draw.connect(_on_post_draw)

## Starts the window (idempotent). GreyBoxMain calls it when the lineup is first
## shown; `seat` is the viewport the world is drawn in, timed by the renderer.
func begin(seat: Viewport) -> void:
	if _started_usec >= 0 or _done:
		return
	_started_usec = Time.get_ticks_usec()
	_last_usec = _started_usec
	_notes.clear()
	_arrivals.clear()
	_snaps.clear()
	if seat != null:
		_seat_rid = seat.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(_seat_rid, true)
	print("%s started (%.0f s)" % [TAG, _seconds])

## Play started (the lineup ended): the 10 s target window is counted from here.
func play_started() -> void:
	if _started_usec >= 0 and _play_from < 0.0:
		_play_from = float(Time.get_ticks_usec() - _started_usec) / 1000000.0
		mark("play_start")

func _on_post_draw() -> void:
	if _started_usec < 0 or _done:
		return
	var now_usec: int = Time.get_ticks_usec()
	var row: Dictionary = {
		"at": float(now_usec - _started_usec) / 1000000.0,
		"ms": float(now_usec - _last_usec) / 1000.0,
		"notes": _notes.duplicate(),
		"objects": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
	}
	if _seat_rid.is_valid():
		row["gpu"] = RenderingServer.viewport_get_measured_render_time_gpu(_seat_rid)
		row["cpu"] = RenderingServer.viewport_get_measured_render_time_cpu(_seat_rid)
	_rows.append(row)
	_last_usec = now_usec
	_notes.clear()
	if row["at"] >= _seconds:
		_finish()

func _finish() -> void:
	_done = true
	_on = false
	if _seat_rid.is_valid():
		RenderingServer.viewport_set_measure_render_time(_seat_rid, false)
	var text: String = report()
	print(text)
	var file: FileAccess = FileAccess.open("user://frame_log.txt", FileAccess.WRITE)
	if file != null:
		file.store_string(text + "\n")
		file.close()
		print("%s written %s" % [TAG, ProjectSettings.globalize_path("user://frame_log.txt")])
	get_tree().quit()

func report() -> String:
	var lines: PackedStringArray = PackedStringArray()
	var play_from: float = _play_from if _play_from >= 0.0 else INF
	var lineup: Array[Dictionary] = []
	var play: Array[Dictionary] = []
	var play_long: Array[Dictionary] = []
	for row: Dictionary in _rows:
		var at: float = row["at"]
		if at < play_from:
			lineup.append(row)
		else:
			if at < play_from + PLAY_WINDOW:
				play.append(row)
			if at < play_from + PLAY_LONG:
				play_long.append(row)
	lines.append("%s build=%s frames=%d play_from=%.2f s" % [TAG,
		"debug" if OS.is_debug_build() else "release", _rows.size(), _play_from])
	lines.append("%s lineup: %s" % [TAG, _summary(lineup)])
	lines.append("%s play (first %.0f s): %s" % [TAG, PLAY_WINDOW, _summary(play)])
	lines.append("%s play (first %.0f s): %s" % [TAG, PLAY_LONG, _summary(play_long)])
	if not _arrivals.is_empty():
		lines.append("%s net lineup: %s" % [TAG, _net_summary(-INF, play_from)])
		lines.append("%s net play (first %.0f s): %s" % [TAG, PLAY_LONG,
			_net_summary(play_from, play_from + PLAY_LONG)])
	if net_counters != "":
		lines.append("%s net counters: %s" % [TAG, net_counters])
	var worst: Array[Dictionary] = _rows.duplicate()
	worst.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ms"] > b["ms"])
	lines.append("%s worst %d frames (at = s since the lineup started):" % [TAG, WORST])
	for row: Dictionary in worst.slice(0, WORST):
		lines.append("%s   %s" % [TAG, _describe(row, play_from)])
	return "\n".join(lines)

## Host tick messages that arrived between `from` and `to` (seconds since the log
## started): the gaps between arrivals, and the keyframe snaps in the same span.
func _net_summary(from: float, to: float) -> String:
	var gaps: PackedFloat64Array = PackedFloat64Array()
	var last: int = -1
	var count: int = 0
	for usec: int in _arrivals:
		var at: float = float(usec - _started_usec) / 1000000.0
		if at < from or at >= to:
			continue
		count += 1
		if last >= 0:
			gaps.append(float(usec - last) / 1000.0)
		last = usec
	var text: String = "%d host ticks" % count
	if not gaps.is_empty():
		gaps.sort()
		var over100: int = 0
		for gap: float in gaps:
			if gap > 100.0:
				over100 += 1
		text += ", arrival gap p50 %.1f ms, p99 %.1f ms, max %.1f ms, over 100 ms: %d" % [
			gaps[gaps.size() / 2], gaps[mini(gaps.size() - 1, int(gaps.size() * 0.99))],
			gaps[gaps.size() - 1], over100]
	var snaps: int = 0
	var own: float = 0.0
	var other: float = 0.0
	for snap: PackedFloat64Array in _snaps:
		var at: float = (snap[0] - float(_started_usec)) / 1000000.0
		if at < from or at >= to:
			continue
		snaps += 1
		own = maxf(own, snap[1])
		other = maxf(other, snap[2])
	text += "; %d keyframes, worst snap own body %.1f cm, other bodies %.1f cm" % [snaps, own, other]
	return text

static func _summary(rows: Array[Dictionary]) -> String:
	if rows.is_empty():
		return "no frames"
	var times: PackedFloat64Array = PackedFloat64Array()
	var over33: int = 0
	var over50: int = 0
	for row: Dictionary in rows:
		var ms: float = row["ms"]
		times.append(ms)
		if ms > 33.0:
			over33 += 1
		if ms > 50.0:
			over50 += 1
	times.sort()
	return "%d frames, median %.1f ms, worst %.1f ms, over 33 ms: %d, over 50 ms: %d" % [
		rows.size(), times[times.size() / 2], times[times.size() - 1], over33, over50]

static func _describe(row: Dictionary, play_from: float) -> String:
	var at: float = row["at"]
	var where: String = "lineup" if at < play_from else "play+%.2f" % (at - play_from)
	var parts: PackedStringArray = PackedStringArray()
	var notes: Dictionary = row["notes"]
	var keys: Array = notes.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return notes[a] > notes[b])
	for key: String in keys:
		var ms: float = notes[key]
		parts.append(key if ms < 0.05 else "%s %.1f" % [key, ms])
	return "%7.1f ms  at %6.2f (%s)  gpu %.1f cpu %.1f  draws %d  | %s" % [
		row["ms"], at, where, row.get("gpu", 0.0), row.get("cpu", 0.0), row["draws"],
		", ".join(parts)]
