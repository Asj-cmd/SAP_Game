class_name Words
extends RefCounted
## The words a player reads while playing (PT6-7), from one plain text file that
## anyone can edit: `content/words.cfg`.
##
## Format (HOW_TO_PLAY.md, "Changing the game's words"): one `key = text` per line;
## lines starting with `#` or `;` are comments; blank lines are ignored; spaces at
## the ends and round the `=` are trimmed; the text is used as typed (no quotes
## needed, `'` and `=` allowed). `%s` / `%d` mark where a name or number goes.
## A key that is missing, or left empty, falls back to the standard word that the
## code passes in, so a broken file never blanks the screen. The last line for a
## key wins.
##
## Not a localisation system: only in-game words (HUD, headlines, event lines,
## pause menu, results, and the title and setup screens since PT6-14). The Settings
## screen and lobby keep standard wording, and the family names still come only from the lobby /
## `family_names.cfg`. Presentation only: never in the sim.

const PATH: String = "res://content/words.cfg"

static var _cache: Dictionary[StringName, String] = {}
static var _loaded: bool = false

## The text for `key` from the file, or `fallback` when the key is missing or empty.
## Reads the file on the first call only.
static func say(key: StringName, fallback: String) -> String:
	return pick(_words(), key, fallback, [])

## `say` with `%` arguments filled in. If the edited text does not take the
## arguments (a `%d` removed or added), the standard word is used instead of an
## error on screen.
static func fill(key: StringName, fallback: String, args: Array) -> String:
	return pick(_words(), key, fallback, args)

## The rule both use, on already-parsed words: the text for `key`, else
## `fallback`; with `args` (non-empty) filled in, falling back when the text's
## placeholders do not match them.
static func pick(words: Dictionary[StringName, String], key: StringName, fallback: String,
		args: Array) -> String:
	var text: String = words.get(key, "")
	if text == "":
		text = fallback
	if args.is_empty():
		return text
	if _count_placeholders(text) != args.size():
		return fallback % args
	return text % args

static func _words() -> Dictionary[StringName, String]:
	if not _loaded:
		_cache = load_from(PATH)
		_loaded = true
	return _cache

## The words in `text`, without fallbacks: an empty value is left out; the last
## line for a key wins.
static func parse(text: String) -> Dictionary[StringName, String]:
	var found: Dictionary[StringName, String] = {}
	for raw: String in text.split("\n"):
		var line: String = raw.strip_edges()
		if line == "" or line.begins_with("#") or line.begins_with(";"):
			continue
		var at: int = line.find("=")
		if at <= 0:
			continue
		var key: String = line.substr(0, at).strip_edges()
		if key == "":
			continue
		var value: String = line.substr(at + 1).strip_edges()
		if value == "":
			found.erase(StringName(key))
		else:
			found[StringName(key)] = value
	return found

## The words in the file at `path` (empty when the file is missing).
static func load_from(path: String) -> Dictionary[StringName, String]:
	if not FileAccess.file_exists(path):
		return {}
	return parse(FileAccess.get_file_as_string(path))

## What a crouch rule does, in one line (PT7-2): the one source for the pause
## Rules page, the Settings note and the title screen's controls help.
static func crouch_rule_line(rule: int) -> String:
	if rule == GameModeDef.CrouchRule.LOW_CATCH:
		return say(&"rule_low_catch",
			"Low catch: only a crouched defender can catch a crouched player; no crouching with cash.")
	return say(&"rule_sneak", "Sneak: crouched, you are noticed only up close and your steps are silent.")

## The bot difficulties as shown (PT14-8), in MatchLevel.BOT_DIFFICULTIES order.
static func bot_difficulty_names() -> Array[String]:
	return [say(&"bots_easy", "Easy"), say(&"bots_medium", "Medium"), say(&"bots_hard", "Hard")]

## The maps as shown (PT26-1), in MatchLevel.MAPS order.
static func map_names() -> Array[String]:
	var names: Array[String] = []
	for map: Dictionary in MatchLevel.MAPS:
		names.append(say(StringName("map_%s" % map["id"]), map["name"]))
	return names

## The HUD's stance mark for a crouched body under `rule` (PT7-2).
static func stance_mark(rule: int) -> String:
	if rule == GameModeDef.CrouchRule.LOW_CATCH:
		return say(&"stance_protected", "CROUCHED · SAFE FROM STANDERS")
	return say(&"stance_crouched", "CROUCHED")

## Forgets the cached file (a test, or after an edit while running).
static func reload() -> void:
	_loaded = false
	_cache.clear()

## How many `%s` / `%d` / `%.0f`-style placeholders `text` has (`%%` is a literal).
static func _count_placeholders(text: String) -> int:
	var count: int = 0
	var i: int = 0
	while i < text.length():
		if text[i] == "%":
			if i + 1 < text.length() and text[i + 1] == "%":
				i += 2
				continue
			count += 1
		i += 1
	return count
