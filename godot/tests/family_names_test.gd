extends SceneTree
## The family display names (P5-0, PT3-3).
##
##   godot --headless --path godot --script res://tests/family_names_test.gd
##
## One of the few tests of `game/`: the defaults file is edited by hand and the
## typed names arrive from other players, so the rules for both are pinned.
## Names in the parse cases are made up; the shipped defaults are compared with
## what the loader reads from the file rather than with written-out text.
##
## PT3-3: the one cleaning rule for a typed name (`FamilyNames.clean`), how a
## typed name is shown ("<Name> Family"), and that an empty box falls back to the
## default.
##
## PT6-7: the in-game words file (`Words`, `content/words.cfg`), also edited by
## hand: comments, spaces, fallbacks and placeholders.
##
## PT7-1: typed names keep their case; headlines and captions that name a family
## use a plural verb.
##
## PT10-5: raid 1's countdown is the lineup, every later one the "RAID N" card
## over the live view.

const EXPECTED_CHECKS: int = 109

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== Family display names ===")
	_test_parse()
	_test_files()
	_test_clean()
	_test_shown()
	_test_words()
	_test_titles()
	_test_case_and_verbs()
	_test_countdown_kind()

	var ran: int = _passed + _failed
	if ran != EXPECTED_CHECKS:
		_failed += 1
		_failures.append("harness: ran %d checks, expected %d - a case was skipped"
			% [ran, EXPECTED_CHECKS])
	print("\n%d passed, %d failed" % [_passed, _failed])
	if _failed > 0:
		print("\nFAILURES:")
		for failure: String in _failures:
			print("  - %s" % failure)
	quit(1 if _failed > 0 else 0)

func _check(case_name: String, actual: Variant, expected: Variant) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		_failures.append("%s: expected %s, got %s" % [case_name, expected, actual])

# Each case: text, then what the two teams read after the fallbacks.
func _test_parse() -> void:
	var cases: Array[Array] = [
		["both lines", "team_a_name=Alpha Test\nteam_b_name=Beta Test\n",
			"Alpha Test", "Beta Test"],
		["spaces round key and value", "  team_a_name =   Alpha Test  \n\tteam_b_name\t=Beta Test\t\n",
			"Alpha Test", "Beta Test"],
		["double quotes", "team_a_name=\"Alpha Test\"\nteam_b_name= \" Beta Test \" \n",
			"Alpha Test", "Beta Test"],
		["single quotes", "team_a_name='Alpha Test'\nteam_b_name='Beta'\n",
			"Alpha Test", "Beta"],
		["unmatched quote kept", "team_a_name=\"Alpha\nteam_b_name=Beta'\n",
			"\"Alpha", "Beta'"],
		["empty value falls back", "team_a_name=\nteam_b_name=   \n",
			"Green Family", "Orange Family"],
		["empty quotes fall back", "team_a_name=\"\"\nteam_b_name=Beta Test\n",
			"Green Family", "Beta Test"],
		["one line missing", "team_b_name=Beta Test\n",
			"Green Family", "Beta Test"],
		["comments and blank lines", "# team_a_name=Not This\n\n   # note\nteam_a_name=Alpha Test\n\n",
			"Alpha Test", "Orange Family"],
		["value containing =", "team_a_name=A=B Test\nteam_b_name==Beta\n",
			"A=B Test", "=Beta"],
		["windows line ends, unknown keys", "team_c_name=Gamma\r\nteam_a_name=Alpha Test\r\nnonsense\r\n",
			"Alpha Test", "Orange Family"],
	]
	for case: Array in cases:
		var names: Dictionary[StringName, String] = _with_fallbacks(FamilyNames.parse(case[1]))
		_check("%s: team_a" % case[0], names.get(&"team_a", ""), case[2])
		_check("%s: team_b" % case[0], names.get(&"team_b", ""), case[3])

func _test_files() -> void:
	var missing: Dictionary[StringName, String] = FamilyNames.load_from("res://tests/no_such_family_names.cfg")
	_check("missing file: team_a", missing.get(&"team_a", ""), "Green Family")
	_check("missing file: team_b", missing.get(&"team_b", ""), "Orange Family")
	var real: Dictionary[StringName, String] = FamilyNames.load_from(FamilyNames.PATH)
	FamilyNames.clear_typed()
	_check("name_of reads the shipped file", FamilyNames.name_of(&"team_a"), real[&"team_a"])
	_check("unknown id", FamilyNames.name_of(&"team_c"), "Family")

# Each case: what was typed, what is kept.
func _test_clean() -> void:
	var cases: Array[Array] = [
		["empty", "", ""],
		["16 characters kept", "Abcdefghijklmnop", "Abcdefghijklmnop"],
		["17 characters cut to 16", "Abcdefghijklmnopq", "Abcdefghijklmnop"],
		["cut lands on a space, trimmed", "Abcdefghijklmno pq", "Abcdefghijklmno"],
		["digits removed", "Smith 2000", "Smith"],
		["digits inside removed", "Sm1th", "Smth"],
		["symbols removed", "Sm!th@#$%^&*()_+=.,;:/\\|<>?\"", "Smth"],
		["emoji removed", "Smith \U01F4B0", "Smith"],
		["tab and newline removed", "Van\tDer\nBerg", "VanDerBerg"],
		["accents kept", "Élodie Müller", "Élodie Müller"],
		["other alphabets kept", "Петров", "Петров"],
		["only spaces", "     ", ""],
		["ends trimmed", "  Smith  ", "Smith"],
		["space runs collapsed", "Van    der   Berg", "Van der Berg"],
		["hyphen and apostrophe kept", "O'Neil-Smith", "O'Neil-Smith"],
		["symbol between spaces leaves one space", "Smith & Jones", "Smith Jones"],
	]
	for case: Array in cases:
		_check("clean/%s" % case[0], FamilyNames.clean(case[1]), case[2])

func _test_shown() -> void:
	# Each case: typed for team_a, then what name_of shows.
	var cases: Array[Array] = [
		["typed name gets Family", "Smith", "Smith Family"],
		["already ends in family", "Smith family", "Smith Family"],
		["the word alone", "FAMILY", "FAMILY"],
		["family inside a word is not the word", "Smithfamily", "Smithfamily Family"],
		["typed is cleaned when stored", "  Sm1th!! ", "Smth Family"],
	]
	for case: Array in cases:
		FamilyNames.set_typed(&"team_a", case[1])
		_check("shown/%s" % case[0], FamilyNames.name_of(&"team_a"), case[2])
	var defaults: Dictionary[StringName, String] = FamilyNames.load_from(FamilyNames.PATH)
	FamilyNames.set_typed(&"team_a", "!!!")
	_check("shown/nothing left after cleaning = the default", FamilyNames.name_of(&"team_a"), defaults[&"team_a"])
	FamilyNames.set_typed(&"team_a", "Smith")
	_check("shown/other family keeps its default", FamilyNames.name_of(&"team_b"), defaults[&"team_b"])
	FamilyNames.set_typed(&"team_c", "Nobody")
	_check("shown/unknown team is not stored", FamilyNames.typed_of(&"team_c"), "")
	FamilyNames.clear_typed()
	_check("shown/cleared = the default", FamilyNames.name_of(&"team_a"), defaults[&"team_a"])
	_check("shown/shipped defaults are the colour names", [defaults[&"team_a"], defaults[&"team_b"]],
		["Green Family", "Orange Family"])

# PT6-7: the in-game words file (`Words`). Each case: name, file text, key, the
# standard word passed in, arguments, what is shown.
func _test_words() -> void:
	var cases: Array[Array] = [
		["key read", "hud_round = RAID %d\n", &"hud_round", "ROUND %d", [2], "RAID 2"],
		["missing key falls back", "other = X\n", &"hud_round", "ROUND %d", [2], "ROUND 2"],
		["empty value falls back", "hud_round =   \n", &"hud_round", "ROUND %d", [3], "ROUND 3"],
		["# comment ignored", "# hud_round = NOPE %d\n", &"hud_round", "ROUND %d", [1], "ROUND 1"],
		["; comment ignored", "  ; hud_round = NOPE %d\n", &"hud_round", "ROUND %d", [1], "ROUND 1"],
		["spaces round key, = and value", "\t  resume   =   Back to it  \r\n", &"resume", "Resume", [],
			"Back to it"],
		["value with = and '", "leave = Don't = leave\n", &"leave", "Leave", [], "Don't = leave"],
		["%d kept", "hud_goal = FIRST TO %d BUNDLES\n", &"hud_goal", "FIRST TO %d", [7],
			"FIRST TO 7 BUNDLES"],
		["%s and %d in new words", "round_won = %s TAKES RAID %d\n", &"round_won", "%s WINS ROUND %d",
			["A", 2], "A TAKES RAID 2"],
		["duplicate key, last wins", "resume = One\nresume = Two\n", &"resume", "Resume", [], "Two"],
		["duplicate then empty = fallback", "resume = One\nresume =\n", &"resume", "Resume", [], "Resume"],
		["wrong placeholder count falls back", "busted = got busted\n", &"busted", "%s was caught", ["Al"],
			"Al was caught"],
		["no key before =", "= orphan\nresume = Ok\n", &"resume", "Resume", [], "Ok"],
		["%% is not a placeholder", "hud_goal = %d%% done\n", &"hud_goal", "FIRST TO %d", [5], "5% done"],
	]
	for case: Array in cases:
		_check("words/%s" % case[0], Words.pick(Words.parse(case[1]), case[2], case[3], case[4]), case[5])
	_check("words/missing file is empty", Words.load_from("res://tests/no_such_words.cfg").size(), 0)
	# The shipped file: read through the real lookup, every key has a value.
	Words.reload()
	var shipped: Dictionary[StringName, String] = Words.load_from(Words.PATH)
	_check("words/shipped file has words", shipped.size() >= 20, true)
	_check("words/say reads the shipped file", Words.say(&"resume", "Resume"), shipped.get(&"resume", "Resume"))
	_check("words/say falls back on an unknown key", Words.say(&"no_such_key", "Standard"), "Standard")
	_check("words/fill fills the shipped text", Words.fill(&"hud_goal", "FIRST TO %d", [7]),
		shipped.get(&"hud_goal", "FIRST TO %d") % [7])

# PT6-9: the lineup titles file (`FamilyLineup.parse_titles` / `pick_titles`),
# edited by hand and drawn from the host's seed on every machine.
func _test_titles() -> void:
	var text: String = "# a note\n[dad]\nOne\n  Two  \n\n# [mom]\n[mom]\nM1\n[nobody]\nLost\n[SON]\nS1\nS2\n"
	var parsed: Dictionary[StringName, PackedStringArray] = FamilyLineup.parse_titles(text)
	_check("titles/section read, ends trimmed, comments skipped", parsed[&"dad"],
		PackedStringArray(["One", "Two"]))
	_check("titles/a commented header is not a header", parsed[&"mom"], PackedStringArray(["M1"]))
	_check("titles/header case ignored", parsed[&"son"], PackedStringArray(["S1", "S2"]))
	_check("titles/missing section gets its built-in line", parsed[&"daughter"],
		PackedStringArray([FamilyLineup.FALLBACK_TITLES[&"daughter"]]))
	_check("titles/unknown section ignored", parsed.has(&"nobody"), false)
	_check("titles/empty text is all built-in", FamilyLineup.parse_titles("")[&"mom"],
		PackedStringArray([FamilyLineup.FALLBACK_TITLES[&"mom"]]))
	_check("titles/member ids to sections", [FamilyLineup.title_group(&"dad"),
		FamilyLineup.title_group(&"mom"), FamilyLineup.title_group(&"elder_boy"),
		FamilyLineup.title_group(&"younger_girl"), FamilyLineup.title_group(&"player")],
		[&"dad", &"mom", &"son", &"daughter", &""])
	# Picks: a family of dad, mom and two sons, drawn from a short file.
	var groups: Array[StringName] = [&"dad", &"mom", &"son", &"son"]
	var first: Array[String] = FamilyLineup.pick_titles(parsed, groups, 42)
	_check("titles/same seed, same picks", FamilyLineup.pick_titles(parsed, groups, 42), first)
	_check("titles/two sons never share a line", first[2] != first[3], true)
	_check("titles/fewer lines than members: a repeat only when they run out",
		FamilyLineup.pick_titles(parsed, [&"mom", &"mom"] as Array[StringName], 7), ["M1", "M1"])
	var differs: bool = false
	for seed: int in range(1, 20):
		if FamilyLineup.pick_titles(parsed, groups, seed) != first:
			differs = true
	_check("titles/other seeds draw other titles", differs, true)
	var both: Array[String] = FamilyLineup.pick_titles(parsed,
		[&"dad", &"son", &"dad", &"son"] as Array[StringName], 3)
	_check("titles/the two families never share a line", both[0] != both[2] and both[1] != both[3], true)
	# The shipped file: every section has at least 8 lines, none repeated.
	var shipped: Dictionary[StringName, PackedStringArray] = FamilyLineup.parse_titles(
		FileAccess.get_file_as_string(FamilyLineup.TITLES_PATH))
	for key: StringName in FamilyLineup.FALLBACK_TITLES:
		var lines: PackedStringArray = shipped[key]
		var unique: Dictionary = {}
		for line: String in lines:
			unique[line] = true
		_check("titles/shipped [%s] has 8+ distinct lines" % key,
			lines.size() >= 8 and unique.size() == lines.size(), true)

# PT7-1: typed names keep their case exactly (only the all-caps headlines change
# it), and a family name is plural: "KUMAR FAMILY WIN", "The Kumar Family have".
# PT10-5: what each raid's countdown shows (`FamilyLineup.kind_for`), fed the way
# greybox_main feeds it: the first countdown is the one longer than the mode's
# `pre_round_seconds` (MatchFlowSystem.countdown_seconds). Each case: name,
# round number, team_a wins, team_b wins, number of families, expected kind.
func _test_countdown_kind() -> void:
	var mode: GameModeDef = load("res://content/modes/house_3v3.tres") as GameModeDef
	var cases: Array[Array] = [
		["raid 1 of a feud", 1, 0, 0, 2, &"lineup"],
		["raid 2", 2, 1, 0, 2, &"raid_card"],
		["raid 2, other family won raid 1", 2, 0, 1, 2, &"raid_card"],
		["raid 3", 3, 1, 1, 2, &"raid_card"],
		["drawn raid 1 replayed", 1, 0, 0, 2, &"lineup"],
		["raid 2 after a drawn raid 2", 2, 1, 0, 2, &"raid_card"],
		["three families, raid 1", 1, 0, 0, 3, &"raid_card"],
	]
	for case: Array in cases:
		var world: SimWorld = SimWorld.new()
		world.mode = mode
		world.round_number = case[1]
		world.round_wins = {&"team_a": case[2], &"team_b": case[3]} as Dictionary[StringName, int]
		var first: bool = MatchFlowSystem.countdown_seconds(world) > mode.pre_round_seconds
		_check("countdown kind/%s" % case[0], FamilyLineup.kind_for(first, case[4]), case[5])
	# Raid 1 of a rematch: the world a finished feud leaves (2-1, raid 3), sent
	# through the sim's own rematch, which starts raid 1's countdown again.
	var ended: SimWorld = SimWorld.new()
	ended.mode = mode
	ended.round_number = 3
	ended.round_wins = {&"team_a": 2, &"team_b": 1} as Dictionary[StringName, int]
	ended.match_phase = SimWorld.MatchPhase.MATCH_END
	MatchFlowSystem.new().handle(ended, MatchCommand.rematch(0))
	_check("countdown kind/rematch is a countdown", ended.match_phase, SimWorld.MatchPhase.COUNTDOWN)
	var again: bool = MatchFlowSystem.countdown_seconds(ended) > mode.pre_round_seconds
	_check("countdown kind/raid 1 of a rematch", FamilyLineup.kind_for(again, 2), &"lineup")

func _test_case_and_verbs() -> void:
	# Each case: typed for team_a, then what name_of shows. PT10-8: the first
	# letter of each word is capitalised; the rest is kept as typed.
	var cases: Array[Array] = [
		["all lower capitalised", "patel", "Patel Family"],
		["mixed case kept", "McKumar", "McKumar Family"],
		["all caps kept", "DE LA CRUZ", "DE LA CRUZ Family"],
		["hyphen, apostrophe and case kept", "o'Brien-SMITH", "O'Brien-SMITH Family"],
		["each word capitalised", "van der berg", "Van Der Berg Family"],
		["only the first letter", "O'neil", "O'neil Family"],
		["already capitalised", "Kumar", "Kumar Family"],
	]
	for case: Array in cases:
		FamilyNames.set_typed(&"team_a", case[1])
		_check("case/%s" % case[0], FamilyNames.name_of(&"team_a"), case[2])
	Words.reload()
	FamilyNames.set_typed(&"team_a", "patel")
	FamilyNames.set_typed(&"team_b", "McKumar")
	# An event line (words.cfg "stashed") shows the name capitalised.
	_check("case/event line capitalises the name",
		Words.fill(&"stashed", "%s banked cash", [FamilyNames.name_of(&"team_a")]).begins_with("Patel Family "), true)
	var title: String = ResultsPanel.title_for(&"team_b")
	_check("verbs/results title: the name in caps", title.begins_with("MCKUMAR FAMILY "), true)
	_check("verbs/results title: plural verb", title.contains(" WIN ") and not title.contains("WINS"), true)
	FamilyNames.clear_typed()
	var defaults: Dictionary[StringName, String] = FamilyNames.load_from(FamilyNames.PATH)
	_check("verbs/results title with the default name",
		ResultsPanel.title_for(&"team_a").begins_with(defaults[&"team_a"].to_upper() + " WIN "), true)
	# Every shipped headline that names a family says WIN, never WINS.
	var singular: PackedStringArray = PackedStringArray()
	var shipped: Dictionary[StringName, String] = Words.load_from(Words.PATH)
	for key: StringName in [&"round_won", &"match_won", &"results_won"]:
		var line: String = shipped.get(key, "")
		if line == "" or line.contains("WINS") or not line.contains("WIN"):
			singular.append(String(key))
	_check("verbs/shipped headlines are plural", singular, PackedStringArray())
	# Captions: "{family}" (or the older "{name}") is never followed by a singular
	# verb, in the file or built in.
	var verb: RegEx = RegEx.create_from_string("\\{(name|family)\\} (is|was|has|wins|loses|gets|lives|does)\\b")
	var offenders: PackedStringArray = PackedStringArray()
	var sections: Dictionary = EndSequence.captions()
	for group: StringName in EndSequence.GROUPS:
		var lines: PackedStringArray = PackedStringArray(sections.get(group, PackedStringArray()))
		lines.append_array(EndSequence.built_in(group))
		for line: String in lines:
			if verb.search(line) != null:
				offenders.append(line)
	_check("verbs/captions are plural", offenders, PackedStringArray())

func _with_fallbacks(parsed: Dictionary[StringName, String]) -> Dictionary[StringName, String]:
	for team_id: StringName in FamilyNames.FALLBACK:
		if not parsed.has(team_id):
			parsed[team_id] = FamilyNames.FALLBACK[team_id]
	return parsed
