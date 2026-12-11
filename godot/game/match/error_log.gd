class_name ErrorLog
extends RefCounted
## PA-2: the player's error log. Godot's own rotating file log
## (`user://logs/godot.log`, 5 files, set in project.godot so exported builds keep
## it) is the log; this only prints a short header at the start of each run and
## gives the Settings buttons the folder and the text to copy.
##
## The header names the machine (version, OS, CPU, GPU, renderer, window, locale,
## time) but never the player or a path with their account name in it.

const LOG_PATH: String = "user://logs/godot.log"
## "Copy log" copies at most this much of the end of the current run's file.
const COPY_CAP: int = 64 * 1024

## One line each: the version line first, then `name: value`; an empty value is
## `unknown` (headless has no GPU name).
static func header_lines() -> PackedStringArray:
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	var window: Vector2i = DisplayServer.window_get_size()
	var fields: Array[Array] = [
		["Godot", Engine.get_version_info().get("string", "")],
		["OS", "%s %s" % [OS.get_name(), OS.get_version()]],
		["CPU", OS.get_processor_name()],
		["GPU", _gpu()],
		["Renderer", "%s / %s" % [RenderingServer.get_current_rendering_method(),
			RenderingServer.get_current_rendering_driver_name()]],
		["Window", "%dx%d" % [window.x, window.y] if window.x > 0 and window.y > 0 else ""],
		["Locale", OS.get_locale()],
		["Started", Time.get_datetime_string_from_system(false, true)],
		["Log", LOG_PATH],
	]
	var lines: PackedStringArray = PackedStringArray(["=== Cash Grab %s ===" % _known(version)])
	for field: Array in fields:
		lines.append("%s: %s" % [field[0], _known(str(field[1]))])
	return lines

## Prints the header, one print per line (the file log takes every print).
static func print_header() -> void:
	for line: String in header_lines():
		print(line)

## The log folder as the operating system names it (absolute).
static func log_dir() -> String:
	return ProjectSettings.globalize_path(LOG_PATH.get_base_dir())

static func log_file() -> String:
	return ProjectSettings.globalize_path(LOG_PATH)

## The last `max_bytes` of the log at `path` (the current run's file by default),
## starting at the start of a line; "" if there is no file.
static func copy_text(max_bytes: int = COPY_CAP, path: String = LOG_PATH) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var length: int = file.get_length()
	var start: int = maxi(length - max_bytes, 0)
	# From one byte early, so a start exactly at a line's beginning keeps that line.
	file.seek(maxi(start - 1, 0))
	var bytes: PackedByteArray = file.get_buffer(length - maxi(start - 1, 0))
	file.close()
	if start > 0:
		# Cut to the first whole line, so the copy never opens mid-line (or mid-character).
		var newline: int = bytes.find(10)
		bytes = bytes.slice(newline + 1) if newline >= 0 else PackedByteArray()
	return bytes.get_string_from_utf8()

## True when nobody is at the keyboard (captures, pilot, net smoke, headless):
## the buttons then never open a window or touch the clipboard.
static func unattended() -> bool:
	return PlayerSettings._transient() or DisplayServer.get_name() == "headless"

## "Open log folder": the folder in the file manager. Returns false if nothing opened.
static func open_folder() -> bool:
	if unattended():
		return false
	DirAccess.make_dir_recursive_absolute(log_dir())
	if OS.shell_show_in_file_manager(log_dir()) == OK:
		return true
	return OS.shell_open(log_dir()) == OK

## "Copy log": the end of the current run's log onto the clipboard. Returns the
## number of characters copied (0 = nothing).
static func copy_to_clipboard() -> int:
	if unattended():
		return 0
	var text: String = copy_text()
	if text != "":
		DisplayServer.clipboard_set(text)
	return text.length()

static func _known(value: String) -> String:
	var trimmed: String = value.strip_edges()
	return "unknown" if trimmed == "" else trimmed

## "name (vendor)", either part left out when empty.
static func _gpu() -> String:
	var adapter: String = RenderingServer.get_video_adapter_name().strip_edges()
	var vendor: String = RenderingServer.get_video_adapter_vendor().strip_edges()
	if adapter == "" or vendor == "":
		return adapter + vendor
	return "%s (%s)" % [adapter, vendor]
