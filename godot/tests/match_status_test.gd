extends SceneTree
## The top bar's split (P5-2): a pure function of the two banked cash counts.
##
##   godot --headless --path godot --script res://tests/match_status_test.gd

const EXPECTED_CHECKS: int = 1220 # +16 PT21-8 stamp sync (2 timelines x 30/60 FPS x 4: sound, ink, shake on one frame; not early; tills and shake end; none after Space); -16 PT21-7 (the sign-off, wrap, till and SERVED BY checks went with those lines); +24 PT20-3 receipt grid (the grid functions, the user layout line for line, long names, a third raid, tills, served by; the label parts rows gone, the bill cases now check printed lines);  +6 PT19-8 receipt (Butterfingers pick 5, its one-bundle line 1; the bill cases rewritten for raid times, feud time, Total bundles in the table); +16 PT19-6 (the throne seat rows replace the tub prop rows, the seeded rain and the throne mesh row); -3 PT18-5 taunts (the per-role gesture, arm and weight rows (11) became the taunt table: 3 sizes x 2 local families, every taunt at 4v4, the clips; the shot rows kept); +4 PT18-4 held fan shares the cash material (1), four photo roles in the stride rule (+3; the old gadget rows became rain rows, same count); +4 PT18-1 one naming rule (player_text 8 rows, seat cards 6, paper_name gone); +17 PT17-7 newspaper names (paper_name, paper_roster), saved path on two lines; +38 PT17-5 five shots, drop rule per roster, flash, shutter, stride rule, photo row (rain, lap, cannon and skim checks gone); +25 PT17-1 front page layout per window and scale, 30 s page limit, Space / Enter; +175 PT15-15 shot table, front page, push-ins (0.125 s), three losers' seats, roles by size

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== Cash bar split ===")
	# first, second, expected share of the first family
	var cases: Array[Array] = [
		[0, 0, 0.5], [1, 0, 1.0], [0, 4, 0.0], [3, 1, 0.75], [2, 2, 0.5],
		[1, 3, 0.25], [7, 0, 1.0], [0, 1, 0.0], [5, 3, 0.625],
	]
	for case: Array in cases:
		var got: float = MatchStatus.cash_split(case[0], case[1])
		if is_equal_approx(got, case[2]):
			_passed += 1
		else:
			_failed += 1
			_failures.append("%d/%d: expected %s, got %s" % [case[0], case[1], case[2], got])
	_test_bar_layout()
	_test_map_pointers()
	_test_player_labels()
	_test_minimap()
	_test_family_strip()
	_test_kid_swap_names()
	_test_edge_arrows()
	_test_awards()
	_test_tally()
	_test_mvp_and_raids()
	_test_end_captions()
	_test_stance_mark()
	_test_hud_after_match()
	_test_jail_watch()
	_test_jail_help()
	_test_receipt_picks()
	_test_results_print()
	_test_wall_nudge()
	_test_hint_text()
	_test_lineup_gestures()
	_test_end_clips()
	_test_end_set_clearance()
	_test_end_paths()
	var ran: int = _passed + _failed
	if ran != EXPECTED_CHECKS:
		_failed += 1
		_failures.append("harness: ran %d checks, expected %d" % [ran, EXPECTED_CHECKS])
	print("\n%d passed, %d failed" % [_passed, _failed])
	for failure: String in _failures:
		print("  - %s" % failure)
	quit(1 if _failed > 0 else 0)

## PT4-4: the bar's layout. The first family fills from the left in its own
## colour, the second from the right in its own; both read from the theme.
func _test_bar_layout() -> void:
	print("=== Cash bar layout ===")
	var theme: ArtTheme = ArtTheme.current()
	var first: StringName = &"team_a"
	var second: StringName = &"team_b"
	# first, second, expected split
	var cases: Array[Array] = [[0, 0, 0.5], [0, 6, 0.0], [6, 0, 1.0], [3, 1, 0.75]]
	for case: Array in cases:
		var layout: Dictionary = MatchHud.bar_layout(case[0], case[1], first, second, theme)
		var ok: bool = is_equal_approx(layout[&"split"], case[2]) \
			and layout[&"left"] == theme.family_colour(first) \
			and layout[&"right"] == theme.family_colour(second)
		_count(ok, "layout %d/%d: expected split %s in %s|%s, got %s" % [case[0], case[1], case[2],
			theme.family_colour(first), theme.family_colour(second), layout])
	var plain: Dictionary = MatchHud.bar_layout(0, 0, first, second, theme)
	_count(plain[&"left"] != plain[&"right"], "the two families' colours are the same: %s" % plain[&"left"])
	# The sides follow the level's team order, not the ids: swapped ids swap colours.
	var swapped: Dictionary = MatchHud.bar_layout(0, 6, second, first, theme)
	_count(swapped[&"left"] == theme.family_colour(second) and swapped[&"right"] == theme.family_colour(first),
		"swapped ids did not swap the colours: %s" % swapped)

## PT14-7 (PT4-5): each member's map icon, the HUD head with a facing tick. The
## map here shows world +z at the top (up = (0, 1)), so a body drawn facing +z
## (heading 0) points up the screen, and one facing +x (heading 90) points to
## screen LEFT (looking along +z, +x is on your left).
func _test_map_pointers() -> void:
	print("=== Map head icons ===")
	var up: Vector2 = Vector2(0.0, 1.0)
	# member, expected head kind
	var members: Array[Array] = [
		[&"dad", &"dad"], [&"mom", &"mom"], [&"elder_girl", &"girl"],
		[&"elder_boy", &"boy"], [&"younger_girl", &"girl"], [&"younger_boy", &"boy"],
	]
	# heading, expected map direction
	var headings: Array[Array] = [[0.0, Vector2(0.0, -1.0)], [PI * 0.5, Vector2(-1.0, 0.0)]]
	for row: Array in members:
		for mine: bool in [false, true]:
			var label: String = "%s%s" % [row[0], " (mine)" if mine else ""]
			var got: Dictionary = TeamTellOverlay.pointer(row[0], mine, 0.0, up)
			_count(got[&"kind"] == row[1], "%s: head %s, expected %s" % [label, got[&"kind"], row[1]])
			var radius: float = 7.5 if mine else 6.0
			_count(is_equal_approx(got[&"radius"], radius), "%s: radius %s, expected %s" % [label, got[&"radius"], radius])
			for heading: Array in headings:
				var turned: Dictionary = TeamTellOverlay.pointer(row[0], mine, heading[0], up)
				var tip: Vector2 = turned[&"tip"]
				var tick: PackedVector2Array = turned[&"tick"]
				# The tick leaves the egg (past half the head) and points the facing way.
				var shown: bool = tip.length() > radius * 0.9 and tip.normalized().dot(heading[1]) > 0.99
				var drawn: bool = tick.size() == 2 and tick[0].length() > radius * 0.4 \
					and (tick[1] - tick[0]).normalized().dot(heading[1]) > 0.99
				_count(shown and drawn, "%s at heading %s: tip %s, tick %s, expected toward %s"
					% [label, heading[0], tip, tick, heading[1]])

## PT5-1: how a body is named in the lineup, the lobby and the results, from the
## lobby state by the one naming rule (PT18-1): "<name>", " (you)" for the local player, "<Role> (bot)" for bots.
func _test_player_labels() -> void:
	print("=== Player labels ===")
	var h: LobbyState.Occupant = LobbyState.Occupant.HUMAN
	var b: LobbyState.Occupant = LobbyState.Occupant.BOT
	var e: LobbyState.Occupant = LobbyState.Occupant.EMPTY
	# role, shown name, you?, bot?, expected
	# PT18-1, the one naming rule: role, shown name, you?, bot?, expected
	var texts: Array[Array] = [
		["Dad", "Sam", true, false, "Sam (you)"],
		["Mom", "Alex", false, false, "Alex"],
		["Daughter", "aj", true, false, "Aj (you)"],
		["Mom", "van der berg", false, false, "Van Der Berg"],
		["Daughter", "", false, true, "Daughter (bot)"],
		["Son", "Sam", false, true, "Son (bot)"],
		["Son", "", false, false, "Player"],
		["Son", "", true, false, "Player (you)"],
	]
	for row: Array in texts:
		var got: String = FamilyLineup.player_text(row[0], row[1], row[2], row[3])
		_count(got == row[4], "player_text %s: expected '%s', got '%s'" % [row, row[4], got])
	# The lobby's seat cards say the same: mine, occupant, name, own name, role, expected
	for row: Array in [[true, h, "sam", "sam", "Dad", "Sam (you)"], [true, h, "", "Jo", "Mom", "Jo (you)"],
			[false, h, "alex", "", "Mom", "Alex"], [false, h, "", "", "Son", "Player"],
			[false, b, "", "", "Daughter", "Daughter (bot)"], [false, e, "", "", "Son", "Empty"]]:
		var seat: LobbyState.Seat = LobbyState.Seat.make(&"team_a", 0, row[1], false, row[2])
		var who: String = LobbyPanel.seat_state(seat, true, row[0], row[3], row[4])["who"]
		_count(who == row[5], "seat card %s: expected '%s', got '%s'" % [row, row[5], who])
	# case, team_a seats [occupant, name] in slot order, my slot, own name, expected roster, expected newspaper
	var rosters: Array[Array] = [
		["solo 3v3: you and two bots", [[h, "Sam"], [b, ""], [b, ""]], 0, "Sam",
			["Sam (you)", "Mom (bot)", "Daughter (bot)"], ["Sam (you)", "Mom (bot)", "Daughter (bot)"]],
		["solo with no name typed", [[b, ""], [h, "Player"], [b, ""]], 1, "Player",
			["Dad (bot)", "Player (you)", "Daughter (bot)"], ["Dad (bot)", "Player (you)", "Daughter (bot)"]],
		["3v3 online: two named guests and a bot, seen by the second", [[h, "Sam"], [h, "Alex"], [b, ""]], 1, "Alex",
			["Sam", "Alex (you)", "Daughter (bot)"], ["Sam", "Alex (you)", "Daughter (bot)"]],
		["3v3 online: a duplicate numbered by the host", [[h, "Sam"], [h, "Sam 2"], [b, ""]], 1, "Sam",
			["Sam", "Sam 2 (you)", "Daughter (bot)"], ["Sam", "Sam 2 (you)", "Daughter (bot)"]],
		["a guest before the host's copy names it", [[h, "Sam"], [h, ""], [e, ""]], 1, "Alex",
			["Sam", "Alex (you)", "Daughter (empty)"], ["Sam", "Alex (you)", "Daughter (bot)"]],
		["a rejoined guest, seen by the host", [[h, "Host"], [h, "Sam"], [b, ""], [e, ""]], 0, "Host",
			["Host (you)", "Sam", "Daughter (bot)", "Son (empty)"], ["Host (you)", "Sam", "Daughter (bot)", "Son (bot)"]],
		["a guest away, a bot holding its seat", [[h, "Host"], [b, ""], [b, ""]], 0, "Host",
			["Host (you)", "Mom (bot)", "Daughter (bot)"], ["Host (you)", "Mom (bot)", "Daughter (bot)"]],
	]
	for row: Array in rosters:
		var view: LobbyState = LobbyState.new()
		var seats: Array = row[1]
		for slot: int in seats.size():
			view.seats.append(LobbyState.Seat.make(&"team_a", slot, seats[slot][0], false, seats[slot][1]))
			view.seats.append(LobbyState.Seat.make(&"team_b", slot, LobbyState.Occupant.BOT, false, ""))
		var got: Array[String] = FamilyLineup.roster(view, &"team_a", &"team_a", row[2], row[3])
		_count(str(got) == str(row[4]), "roster, %s: expected %s, got %s" % [row[0], row[4], got])
		var paper: Array[String] = FamilyLineup.paper_roster(view, &"team_a", &"team_a", row[2], row[3])
		_count(str(paper) == str(row[5]), "paper roster, %s: expected %s, got %s" % [row[0], row[5], paper])
		var other: Array[String] = FamilyLineup.roster(view, &"team_b", &"team_a", row[2], row[3])
		_count(not " ".join(PackedStringArray(other)).contains("(you)"),
			"roster, %s: the other family has a (you): %s" % [row[0], other])

## PT5-2: which floor the map shows, and where its icons go on the real level.
func _test_minimap() -> void:
	print("=== Minimap floors and icons ===")
	# feet y, upper floor y, expected floor (0 ground, 1 upstairs)
	var floors: Array[Array] = [
		[300.0, 660.0, 0], [480.0, 660.0, 0], [599.0, 660.0, 0], [600.0, 660.0, 1],
		[660.0, 660.0, 1], [700.0, 660.0, 1], [900.0, INF, 0],
	]
	for row: Array in floors:
		var got: int = MinimapOutline.floor_of(row[0], row[1])
		_count(got == row[2], "floor_of(%s, %s): expected %d, got %d" % [row[0], row[1], row[2], got])
	var outline: MinimapOutline = MinimapOutline.build(MatchLevel.new())
	_count(is_equal_approx(outline.upper_floor_y, 660.0), "upper floor at %s, expected 660" % outline.upper_floor_y)
	# floor, expected vaults, expected jails, per family
	var per_floor: Array[Array] = [[0, 0, 1], [1, 2, 0]]
	for team: StringName in [&"team_a", &"team_b"]:
		for row: Array in per_floor:
			var vaults: int = 0
			var jails: int = 0
			for mark: MinimapOutline.Mark in outline.marks_on(row[0]):
				if mark.team == team:
					vaults += 1 if mark.kind == &"vault" else 0
					jails += 1 if mark.kind == &"jail" else 0
			_count(vaults == row[1] and jails == row[2], "%s floor %d: %d vaults %d jails, expected %d and %d"
				% [team, row[0], vaults, jails, row[1], row[2]])
	var outside: Array[String] = []
	for mark: MinimapOutline.Mark in outline.marks:
		var inside: bool = false
		for foot: MinimapOutline.Footprint in outline.footprints_on(mark.storey):
			inside = inside or (foot.team == mark.team and foot.rect.has_point(mark.at))
		if not inside:
			outside.append("%s %s at %s" % [mark.team, mark.kind, mark.at])
	_count(outside.is_empty() and not outline.marks.is_empty(), "icons outside their own house: %s" % [outside])
	# Mirrored: every team_a icon has a team_b twin of the same kind on the same
	# floor, half a turn about the lot's middle.
	var unmatched: Array[String] = []
	var middle: Vector2 = outline.lot.get_center()
	for mark: MinimapOutline.Mark in outline.marks:
		if mark.team != &"team_a":
			continue
		var twin: bool = false
		for other: MinimapOutline.Mark in outline.marks:
			twin = twin or (other.team == &"team_b" and other.kind == mark.kind
				and other.storey == mark.storey and other.at.distance_to(middle * 2.0 - mark.at) < 1.0)
		if not twin:
			unmatched.append("%s at %s" % [mark.kind, mark.at])
	_count(unmatched.is_empty(), "icons without a mirrored twin: %s" % [unmatched])
	# The card: a fifth of the screen tall, top-right, under the bar; big is centred.
	var screen: Vector2 = Vector2(1920.0, 1080.0)
	var small: Rect2 = TeamTellOverlay.card_rect(screen, outline.lot, false)
	var bar: Rect2 = Rect2(screen.x * 0.22, 0.0, screen.x * 0.56, 120.0)  # bar, names, "YOU"
	_count(is_equal_approx(small.size.y, 216.0) and is_equal_approx(small.end.x, screen.x - 16.0)
		and not small.intersects(bar) and small.size.x > small.size.y,
		"small card %s (bar and names in %s)" % [small, bar])
	var held: Rect2 = TeamTellOverlay.card_rect(screen, outline.lot, true)
	_count(is_equal_approx(held.size.y, 648.0) and held.get_center().distance_to(screen * 0.5) < 1.0,
		"big card %s" % held)
	# Each family's name sits on its own yard, off its house.
	for i: int in outline.houses.size():
		var spot: Vector2 = outline.name_spot(outline.houses[i])
		var yard: bool = false
		for zone: ZoneDef in MatchLevel.new().zones:
			yard = yard or (zone.outdoor and zone.owner_team == outline.house_teams[i]
				and Rect2(zone.bounds.position.x, zone.bounds.position.z, zone.bounds.size.x,
					zone.bounds.size.z).has_point(spot))
		_count(yard and not outline.houses[i].has_point(spot), "%s name at %s (house %s)"
			% [outline.house_teams[i], spot, outline.houses[i]])

## A body for the PT6-8 cases: an actor of `team` in seat `slot`.
func _actor(world: SimWorld, team: StringName, slot: int) -> SimEntity:
	var entity: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.ACTOR)
	entity.team = team
	entity.slot = slot
	return world.add_entity(entity)

## A bundle belonging to `team`, carried by `carrier`.
func _carry(world: SimWorld, carrier: SimEntity, team: StringName) -> void:
	var bundle: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
	bundle.team = team
	world.add_entity(bundle)
	bundle.carried_by = carrier.id
	carrier.carrying_id = bundle.id

func _jail(entity: SimEntity, seconds: float) -> void:
	entity.is_captured = true
	entity.capture_ticks_remaining = SimWorld.seconds_to_ticks(seconds)

## PT15-2: with Kid Swap on or off, every name (`FamilyLineup.slot_words`, the
## lobby / results `roster`) is the member the body draws (the strip's member,
## `ArtTheme.member_of`, which the figures use), for both families at 2v2-4v4;
## and a guest names the seats by the HOST'S Kid Swap, heard in its lobby frame.
func _test_kid_swap_names() -> void:
	print("=== Kid Swap names ===")
	var theme: ArtTheme = ArtTheme.current()
	var standard: Array[String] = ["Dad", "Mom", "Daughter", "Son"]
	var swapped_b: Array[String] = ["Dad", "Mom", "Son", "Daughter"]
	# swap, family, team size, the words expected
	var cases: Array[Array] = [
		[false, &"team_a", 4, standard], [false, &"team_b", 4, standard],
		[true, &"team_a", 4, standard], [true, &"team_b", 4, swapped_b],
		[false, &"team_b", 3, standard.slice(0, 3)], [true, &"team_b", 3, swapped_b.slice(0, 3)],
		[true, &"team_a", 3, standard.slice(0, 3)], [true, &"team_b", 2, standard.slice(0, 2)],
	]
	for row: Array in cases:
		TeamTell.match_kid_swap = 1 if row[0] else 0
		var team: StringName = row[1]
		var size: int = row[2]
		var label: String = "kid swap %s %s %dv%d" % ["on" if row[0] else "off", team, size, size]
		var words: Array[String] = FamilyLineup.slot_words(team, size)
		_count(str(words) == str(row[3]), "%s: words %s, expected %s" % [label, words, row[3]])
		# The bodies: the strip reads the member each seat draws.
		var world: SimWorld = SimWorld.new(1)
		var view: LobbyState = LobbyState.new()
		for slot: int in size:
			_actor(world, team, slot)
			view.seats.append(LobbyState.Seat.make(team, slot, LobbyState.Occupant.BOT, false, ""))
		var drawn: Array[StringName] = []
		for entry: Dictionary in MatchHud.strip_states(world, team, SimEntity.NO_ENTITY, theme):
			drawn.append(entry[&"member"])
		var body_words: Array[String] = FamilyLineup.role_words(drawn)
		_count(str(body_words) == str(words), "%s: bodies are %s, named %s" % [label, body_words, words])
		var lines: Array[String] = FamilyLineup.roster(view, team, &"team_a", -1)
		var named: bool = lines.size() == size
		for slot: int in mini(size, lines.size()):
			named = named and lines[slot].begins_with(words[slot])
		_count(named, "%s: roster %s, expected %s" % [label, lines, words])
	# Host + guest: the guest saved the other value; the host's frame decides.
	for host_swap: bool in [true, false]:
		TeamTell.match_kid_swap = 0 if host_swap else 1
		var frame: LobbyState = LobbyState.new()
		frame.kid_swap = host_swap
		var guest: MatchLink = MatchLink.new()
		guest.role = MatchLink.Role.GUEST
		guest._receive_lobby(SessionTransport.HOST_PEER, frame.encode())
		_count(TeamTell.active_kid_swap() == host_swap, "guest hears host kid swap %s: active %s"
			% [host_swap, TeamTell.active_kid_swap()])
		var expected: Array[String] = swapped_b if host_swap else standard
		var words: Array[String] = FamilyLineup.slot_words(&"team_b", 4)
		_count(str(words) == str(expected), "guest names with host kid swap %s: %s, expected %s"
			% [host_swap, words, expected])
	TeamTell.match_kid_swap = -1

## PT6-8: the family strip under the cash bar. One icon per seated member in
## seat order, free / carrying / jailed with whole seconds left, your own marked.
func _test_family_strip() -> void:
	print("=== Family strip ===")
	var theme: ArtTheme = ArtTheme.current()
	# 2v2: seats added out of order; the mom carries the other family's cash; on
	# the other side the dad is jailed with 12 s left.
	var duo: SimWorld = SimWorld.new(1)
	var a_mom: SimEntity = _actor(duo, &"team_a", 1)
	var a_dad: SimEntity = _actor(duo, &"team_a", 0)
	var b_dad: SimEntity = _actor(duo, &"team_b", 0)
	_actor(duo, &"team_b", 1)
	_carry(duo, a_mom, &"team_b")
	_jail(b_dad, 12.0)
	# 4v4: the daughter carries her own family's cash home (still CARRYING), the
	# son is jailed with 0.4 s left (shown as 1), the other dad jailed 30 s.
	var four: SimWorld = SimWorld.new(1)
	var squad: Array[SimEntity] = []
	for slot: int in 4:
		squad.append(_actor(four, &"team_a", slot))
	var rivals: Array[SimEntity] = []
	for slot: int in 4:
		rivals.append(_actor(four, &"team_b", slot))
	_carry(four, squad[2], &"team_a")
	_jail(squad[3], 0.4)
	_jail(rivals[0], 30.0)
	_carry(four, rivals[1], &"team_a")
	# world, team, mine, expected [member, state, seconds, mine] per icon
	var cases: Array[Array] = [
		["2v2 team_a", duo, &"team_a", a_dad.id,
			[[&"dad", &"free", 0, true], [&"mom", &"carrying", 0, false]]],
		["2v2 team_b", duo, &"team_b", a_dad.id,
			[[&"dad", &"jailed", 12, false], [&"mom", &"free", 0, false]]],
		["4v4 team_a", four, &"team_a", squad[1].id,
			[[&"dad", &"free", 0, false], [&"mom", &"free", 0, true],
			[&"elder_girl", &"carrying", 0, false], [&"younger_boy", &"jailed", 1, false]]],
		["4v4 team_b", four, &"team_b", squad[1].id,
			[[&"dad", &"jailed", 30, false], [&"mom", &"carrying", 0, false],
			[&"elder_girl", &"free", 0, false], [&"younger_boy", &"free", 0, false]]],
	]
	TeamTell.match_kid_swap = 0  # Kid Swap off, whatever this machine saved
	for row: Array in cases:
		var got: Array = []
		for entry: Dictionary in MatchHud.strip_states(row[1], row[2], row[3], theme):
			got.append([entry[&"member"], entry[&"state"], entry[&"seconds_left"], entry[&"mine"]])
		_count(str(got) == str(row[4]), "strip %s: expected %s, got %s" % [row[0], row[4], got])
	TeamTell.match_kid_swap = -1
	# The strip sits under the bar, mirrored, and the headline starts below it.
	var bar: Rect2 = Rect2(422.0, 22.0, 1075.0, 28.0)
	var left: Vector2 = MatchHud.strip_icon_at(bar, 0, true)
	var right: Vector2 = MatchHud.strip_icon_at(bar, 0, false)
	_count(is_equal_approx(left.x - bar.position.x, bar.end.x - right.x) and left.y > bar.end.y + 68.0
		and MatchHud.top_block_bottom() > left.y + MatchHud.STRIP_RADIUS + MatchHud.STRIP_SECONDS_SIZE,
		"strip icons at %s / %s, top block ends %s" % [left, right, MatchHud.top_block_bottom()])

## PT6-8: who the edge arrows point at, and that the map is only drawn while
## the map key is held.
func _test_edge_arrows() -> void:
	print("=== Edge arrows ===")
	var world: SimWorld = SimWorld.new(1)
	var me: SimEntity = _actor(world, &"team_a", 0)
	var mate: SimEntity = _actor(world, &"team_a", 1)
	var their: SimEntity = _actor(world, &"team_b", 0)
	var other: SimEntity = _actor(world, &"team_b", 1)
	# case, setup, expected targets
	var cases: Array[Array] = [
		["nothing happening", func() -> void: pass, []],
		["a teammate jailed", func() -> void: _jail(mate, 10.0), [mate.id]],
		["an opponent carrying our cash", func() -> void: _carry(world, their, &"team_a"), [their.id]],
		["an opponent carrying their own cash", func() -> void: _carry(world, other, &"team_b"), []],
		["our own carrier", func() -> void: _carry(world, mate, &"team_b"), []],
		["me jailed (no arrow at myself)", func() -> void: _jail(me, 10.0), []],
		["a jailed opponent with our cash dropped", func() -> void:
			_carry(world, their, &"team_a")
			_jail(their, 10.0), []],
	]
	for row: Array in cases:
		for each: SimEntity in [me, mate, their, other]:
			each.is_captured = false
			each.carrying_id = SimEntity.NO_ENTITY
		(row[1] as Callable).call()
		var got: Array[int] = TeamTellOverlay.arrow_targets(world, me.id)
		_count(str(got) == str(row[2]), "arrows, %s: expected %s, got %s" % [row[0], row[2], got])
	_count(TeamTellOverlay.arrow_targets(world, SimEntity.NO_ENTITY).is_empty(), "arrows with no local body")
	# playing, held, map drawn
	for row: Array in [[true, false, false], [true, true, true], [false, true, false], [false, false, false]]:
		_count(TeamTellOverlay.map_shown(row[0], row[1]) == row[2], "map_shown(%s, %s) != %s" % row)
	# PT13-1: the teammate mark is never a degenerate polygon. A 1600x900 screen,
	# half-width 9 px; only an ordinary point in front gives a triangle.
	var screen: Vector2 = Vector2(1600.0, 900.0)
	# case, projected point, depth in front of the camera, half-width, drawn
	var marks: Array[Array] = [
		["an ordinary point", Vector2(800.0, 400.0), 1500.0, 9.0, true],
		["far, small mark", Vector2(120.0, 80.0), 4000.0, 4.95, true],
		["just inside the off-screen margin", Vector2(-60.0, 960.0), 800.0, 9.0, true],
		["behind the camera", Vector2(800.0, 400.0), -300.0, 9.0, false],
		["at the camera", Vector2(800.0, 400.0), 0.0, 9.0, false],
		["50 cm away", Vector2(800.0, 400.0), 50.0, 9.0, false],
		["far off-screen left", Vector2(-5000.0, 400.0), 1500.0, 9.0, false],
		["far off-screen right", Vector2(1e9, 400.0), 1500.0, 9.0, false],
		["far off-screen up", Vector2(800.0, -3000.0), 1500.0, 9.0, false],
		["far off-screen down", Vector2(800.0, 2e7), 1500.0, 9.0, false],
		["NaN point", Vector2(NAN, 400.0), 1500.0, 9.0, false],
		["INF point", Vector2(800.0, INF), 1500.0, 9.0, false],
		["NaN depth", Vector2(800.0, 400.0), NAN, 9.0, false],
		["INF half-width", Vector2(800.0, 400.0), 1500.0, INF, false],
		["a tiny triangle", Vector2(800.0, 400.0), 1500.0, 0.3, false],
	]
	for row: Array in marks:
		var tri: PackedVector2Array = TeamTellOverlay.mark_points(row[1], row[2], screen, row[3])
		var area: float = 0.0
		var finite: bool = true
		if tri.size() == 3:
			area = absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) * 0.5
			for point: Vector2 in tri:
				finite = finite and point.is_finite()
		var drawn: bool = tri.size() == 3 and area > 1.0 and finite
		_count(drawn == row[4] and (drawn or tri.is_empty()),
			"mark %s: expected drawn %s, got %d points, area %.2f" % [row[0], row[4], tri.size(), area])

## PT6-10: who gets which award on the receipt. Players 1-4 in seat order.
func _test_awards() -> void:
	print("=== Receipt awards ===")
	var list: Array[Dictionary] = MatchTally.parse_awards("")
	var seats: Array[int] = [1, 2, 3, 4]
	# stats per player: [stolen, stashed, caught, rescues, metres]
	var cases: Array[Array] = [
		["clear winners", [[3, 0, 0, 0, 300], [0, 2, 1, 0, 200], [0, 0, 0, 2, 100], [0, 0, 4, 0, 50]],
			[&"sticky_fingers", &"bank_run", &"good_samaritan", &"jailbird"]],
		# Ties go to seat order; a tied award whose first player has one passes on.
		["ties go to seat order", [[2, 0, 1, 0, 10], [2, 0, 1, 0, 20], [0, 0, 1, 0, 40], [0, 0, 1, 0, 30]],
			[&"sticky_fingers", &"jailbird", &"mall_walker", &"homebody"]],
		["a floor not met (nobody stole, stashed or freed)", [[0, 0, 0, 0, 500], [0, 0, 1, 0, 20],
			[0, 0, 0, 0, 120], [0, 0, 0, 0, 120]],
			[&"mall_walker", &"jailbird", &"homebody", &"present"]],
		# Bank Run passes to the runner-up (runner_up = yes, still at least min 1);
		# Good Samaritan's runner-up has 0 (under min); Mall Walker never passes on.
		["nobody twice; runner-up only for counts", [[5, 3, 0, 2, 900], [1, 1, 0, 0, 400], [0, 0, 2, 0, 300],
			[0, 0, 0, 0, 10]],
			[&"sticky_fingers", &"bank_run", &"jailbird", &"couch_potato"]],
		["all zero: everyone still gets one", [[0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0]],
			[&"couch_potato", &"homebody", &"present", &"present"]],
	]
	for row: Array in cases:
		var stats: Dictionary = {}
		for i: int in seats.size():
			var values: Array = row[1][i]
			var entry: Dictionary = {}
			for s: int in MatchTally.STATS.size():
				entry[MatchTally.STATS[s]] = values[s] if s < values.size() else 0
			stats[seats[i]] = entry
		var picked: Dictionary = MatchTally.pick_awards(list, seats, stats)
		var got: Array = []
		for seat: int in seats:
			got.append(picked[seat][&"id"])
		_count(str(got) == str(row[2]), "awards, %s: expected %s, got %s" % [row[0], row[2], got])
	# The file: missing -> the built-in set; the shipped file is that same set; an
	# award with an unknown rule or stat is left out; no fallback -> one is added.
	var built: Array = []
	for award: Dictionary in MatchTally.BUILT_IN:
		built.append(award[&"id"])
	var parsed: Array = []
	for award: Dictionary in MatchTally.parse_awards(FileAccess.get_file_as_string(MatchTally.AWARDS_PATH)):
		parsed.append([award[&"id"], award.get(&"name", ""), award.get(&"line", "") != ""])
	var shipped_ids: Array = parsed.map(func(each: Array) -> StringName: return each[0])
	_count(str(shipped_ids) == str(built) and parsed.all(func(each: Array) -> bool: return each[2]),
		"shipped awards.cfg %s != built-in %s" % [parsed, built])
	_count(MatchTally.parse_awards("").size() == MatchTally.BUILT_IN.size(), "missing file != built-in")
	var odd: Array[Dictionary] = MatchTally.parse_awards(
		"# test\n[a]\nname = A\nstat = stolen\nrule = sometimes\n[b]\nname = B\nstat = shoes\nrule = most\n"
		+ "[c]\n name = Cee \n stat = CAUGHT\nrule = most\nmin = 2\nrunner_up = Yes\n")
	_count(odd.size() == 2 and odd[0][&"id"] == &"c" and odd[0][&"stat"] == &"caught" and odd[0][&"min"] == 2
		and odd[0].get(&"runner_up", false) == true
		and odd[0][&"name"] == "Cee" and odd[1][&"rule"] == &"fallback",
		"odd file parsed to %s" % [odd])

## PT6-10: the counters, diffed from the confirmed world. A seize teleport is
## not walked; a timeout is not a rescue; a let-out inside the jail credits the
## nearest teammate there; a stolen bundle dropped in our cash room is stashed.
func _test_tally() -> void:
	print("=== Receipt tally ===")
	var world: SimWorld = SimWorld.new(1)
	var jail: ZoneDef = ZoneDef.new()
	jail.id = &"jail_b"
	jail.role = ZoneDef.Role.JAIL
	jail.owner_team = &"team_b"
	jail.bounds = AABB(Vector3(5000, -100, 0), Vector3(1000, 1000, 1000))
	var vault: ZoneDef = ZoneDef.new()
	vault.id = &"cash_a"
	vault.role = ZoneDef.Role.CASH_ROOM
	vault.owner_team = &"team_a"
	vault.bounds = AABB(Vector3(-2000, -100, 0), Vector3(1000, 1000, 1000))
	world.configure(null, null, [jail, vault] as Array[ZoneDef], [] as Array[TeamDef])
	world.tuning = TuningDef.new()  # capture_range 164, for who made a bust
	var dad: SimEntity = _actor(world, &"team_a", 0)
	var mom: SimEntity = _actor(world, &"team_a", 1)
	var son: SimEntity = _actor(world, &"team_a", 2)
	var rival: SimEntity = _actor(world, &"team_b", 0)
	var bundle: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
	bundle.team = &"team_b"
	world.add_entity(bundle)
	for each: SimEntity in [dad, mom, son, rival]:
		each.position = Vector3(0, 0, 500)
	world.match_phase = SimWorld.MatchPhase.PLAYING
	var tally: MatchTally = MatchTally.new()
	var step: Callable = func(change: Callable) -> void:
		change.call()
		world.tick += 1
		tally.observe(world)
	tally.observe(world)
	# The dad walks 18 a tick for 10 ticks (1.8 m), then is seized by the rival
	# who steps up to him (30 away: in reach, a bust): teleported to jail.
	for i: int in 10:
		step.call(func() -> void: dad.position.x += 18.0)
	step.call(func() -> void:
		rival.position = Vector3(150, 0, 500)
		dad.position = Vector3(5500, 0, 500)
		_jail(dad, 10.0))
	# PT15-1: one capture record per bust (one thump, one jail sound), with the
	# credited captor and where the victim was last seen free; taking empties it.
	var caught: Array[Dictionary] = tally.take_captures()
	_count(caught.size() == 1 and int(caught[0][&"victim"]) == dad.id
		and int(caught[0][&"captor"]) == rival.id and caught[0][&"at"] == Vector3(180, 0, 500),
		"capture records for the dad's bust: %s" % [caught])
	_count(tally.take_captures().is_empty(), "capture records not emptied by take_captures")
	# The rival walks off; the son is jailed with no rival in reach (nobody's
	# bust), and later his time runs out (a timeout).
	step.call(func() -> void: rival.position = Vector3(1500, 0, 500))
	step.call(func() -> void:
		son.position = Vector3(5600, 0, 500)
		_jail(son, 0.1))
	caught = tally.take_captures()
	_count(caught.size() == 1 and int(caught[0][&"victim"]) == son.id
		and int(caught[0][&"captor"]) == SimEntity.NO_ENTITY and caught[0][&"at"] == Vector3(0, 0, 500),
		"capture record for the son, nobody in reach: %s" % [caught])
	step.call(func() -> void: son.capture_ticks_remaining = 1)
	step.call(func() -> void: son.is_captured = false)
	# The mom walks into the jail (a teleport-sized move in one look is not walked)
	# and lets the dad out early.
	step.call(func() -> void: mom.position = Vector3(5450, 0, 500))
	step.call(func() -> void: dad.is_captured = false)
	_count(tally.take_captures().is_empty(), "a timeout or a rescue left a capture record")
	# The mom lifts the rival's bundle, and the dad lifts it after her (both thefts);
	# he drops it in our cash room: his stash.
	step.call(func() -> void:
		mom.carrying_id = bundle.id
		bundle.carried_by = mom.id)
	step.call(func() -> void:
		mom.carrying_id = SimEntity.NO_ENTITY
		dad.carrying_id = bundle.id
		bundle.carried_by = dad.id)
	step.call(func() -> void:
		dad.carrying_id = SimEntity.NO_ENTITY
		bundle.carried_by = SimEntity.NO_ENTITY
		bundle.position = Vector3(-1500, 0, 500))
	# entity, expected [stolen, stashed, caught, rescues, metres, busts]
	for row: Array in [[dad, [1, 1, 1, 0, 2, 0]], [mom, [1, 0, 0, 1, 0, 0]], [son, [0, 0, 1, 0, 0, 0]],
			[rival, [0, 0, 0, 0, 0, 1]]]:
		var counted: Dictionary = tally.stats_of((row[0] as SimEntity).id)
		var got: Array = MatchTally.STATS.map(func(stat: StringName) -> int: return counted[stat])
		_count(str(got) == str(row[1]), "tally %s:%d: expected %s, got %s"
			% [(row[0] as SimEntity).team, (row[0] as SimEntity).slot, row[1], got])
	# PT15-4: the record counts. The dad was jailed for 5 live looks after his
	# seizure, the son for 1; the dad stashed one look after lifting it.
	# entity, expected [jail_ticks, dropped_busted, best_getaway_ticks]
	for row: Array in [[dad, [5, 0, 1]], [mom, [0, 0, 0]], [son, [1, 0, 0]], [rival, [0, 0, 0]]]:
		var counted: Dictionary = tally.stats_of((row[0] as SimEntity).id)
		var got: Array = MatchTally.RECORDS.map(func(stat: StringName) -> int: return counted[stat])
		_count(str(got) == str(row[1]), "records %s:%d: expected %s, got %s"
			% [(row[0] as SimEntity).team, (row[0] as SimEntity).slot, row[1], got])
	# PT10-8: the raids. Raid 1 won by team_a 5-2 (by 3); raid 2 drawn 3-3 and
	# played again at its number; raid 2 won by team_b 4-3 (by 1). One record per
	# ROUND_END, however many looks it lasts.
	var end_raid: Callable = func(number: int, winner: StringName, a: int, b: int) -> void:
		step.call(func() -> void:
			world.round_number = number
			world.round_winner = winner
			world.scores[&"team_a"] = a
			world.scores[&"team_b"] = b
			world.match_phase = SimWorld.MatchPhase.ROUND_END)
		step.call(func() -> void: pass)
		step.call(func() -> void: world.match_phase = SimWorld.MatchPhase.COUNTDOWN)
		step.call(func() -> void: world.match_phase = SimWorld.MatchPhase.PLAYING)
	end_raid.call(1, &"team_a", 5, 2)
	# PT15-4: in the next raid the son lifts the bundle and is busted carrying it
	# (one dropped when busted); jailed through the raid's end, which is not live.
	step.call(func() -> void:
		son.position = Vector3(0, 0, 500)
		son.carrying_id = bundle.id
		bundle.carried_by = son.id)
	step.call(func() -> void:
		son.carrying_id = SimEntity.NO_ENTITY
		bundle.carried_by = SimEntity.NO_ENTITY
		son.position = Vector3(5600, 0, 500)
		_jail(son, 10.0))
	_count(tally.stats_of(son.id)[&"dropped_busted"] == 1 and tally.stats_of(son.id)[&"jail_ticks"] == 1,
		"busted carrying: %s" % [tally.stats_of(son.id)])
	end_raid.call(2, &"", 3, 3)
	end_raid.call(2, &"team_b", 3, 4)
	var raids: Array = tally.raids().map(func(r: Dictionary) -> Array: return [r[&"raid"], r[&"winner"], r[&"margin"]])
	_count(str(raids) == str([[1, &"team_a", 3], [2, &"", 0], [2, &"team_b", 1]]), "raids: %s" % [raids])
	# Each raid keeps both families' scores (the bill's raid lines).
	var banked: Array = tally.raids().map(func(r: Dictionary) -> Array:
		return [r[&"banked"][&"team_a"], r[&"banked"][&"team_b"]])
	_count(str(banked) == str([[5, 2], [3, 3], [3, 4]]), "raid scores kept: %s" % [banked])
	# A rematch (MATCH_END -> COUNTDOWN) starts the tally again.
	# (The mom is seized on the last look: its record is dropped by the rematch.)
	step.call(func() -> void:
		world.match_phase = SimWorld.MatchPhase.MATCH_END
		_jail(mom, 10.0))
	step.call(func() -> void: world.match_phase = SimWorld.MatchPhase.COUNTDOWN)
	_count(tally.take_captures().is_empty(), "a capture record survived the rematch")
	_count(tally.stats_of(dad.id)[&"caught"] == 0 and tally.stats_of(dad.id)[&"metres"] == 0,
		"tally after a rematch: %s" % [tally.stats_of(dad.id)])
	_count(tally.raids().is_empty() and tally.stats_of(rival.id)[&"busts"] == 0
		and tally.stats_of(dad.id)[&"best_getaway_ticks"] == 0 and tally.stats_of(son.id)[&"dropped_busted"] == 0
		and tally.stats_of(dad.id)[&"jail_ticks"] == 0,
		"raids, busts or records after a rematch: %s %s %s" % [tally.raids(), tally.stats_of(rival.id),
			tally.stats_of(dad.id)])

## PT10-8: the MVP pick (weights from awards.cfg's [mvp]: bust 2, rescue 2, bundle
## stashed 1), the note under it, and the raid lines.
func _test_mvp_and_raids() -> void:
	print("=== Receipt MVP and raids ===")
	var weights: Dictionary[StringName, int] = MatchTally.parse_mvp("")
	# players in seat order, per player [busts, rescues, stashed, stolen], expected MVP
	var cases: Array[Array] = [
		["clear leader", [1, 2, 3], [[1, 0, 0, 0], [0, 2, 0, 0], [0, 0, 3, 0]], 2],
		["tie goes to seat order", [1, 2, 3], [[0, 0, 2, 0], [1, 0, 0, 0], [0, 0, 0, 0]], 1],
		["nothing counted: none", [1, 2], [[0, 0, 0, 5], [0, 0, 0, 0]], SimEntity.NO_ENTITY],
		["seat order, not id order", [7, 3], [[1, 0, 0, 0], [1, 0, 0, 0]], 7],
	]
	for case: Array in cases:
		var stats: Dictionary = {}
		for i: int in (case[1] as Array).size():
			var v: Array = case[2][i]
			stats[case[1][i]] = {&"busts": v[0], &"rescues": v[1], &"stashed": v[2], &"stolen": v[3]}
		var got: int = MatchTally.pick_mvp(weights, case[1], stats)
		_count(got == case[3], "mvp, %s: expected %d, got %d" % [case[0], case[3], got])
	var shipped: Dictionary = MatchTally.parse_mvp(FileAccess.get_file_as_string(MatchTally.AWARDS_PATH))
	_count(str(shipped) == str(MatchTally.MVP_BUILT_IN) and str(weights) == str(MatchTally.MVP_BUILT_IN),
		"mvp weights: shipped %s, missing %s, built-in %s" % [shipped, weights, MatchTally.MVP_BUILT_IN])
	var odd: Dictionary = MatchTally.parse_mvp("[mvp]\n BUSTS = 3\nshoes = 2\nrescues = 0\n[other]\nstashed = 9\n")
	_count(str(odd) == str({&"busts": 3}), "odd mvp section parsed to %s" % [odd])
	_count(MatchTally.parse_awards(FileAccess.get_file_as_string(MatchTally.AWARDS_PATH)).all(
		func(award: Dictionary) -> bool: return award[&"id"] != &"mvp"), "the [mvp] section was read as an award")
	# The note: the scoring counts above 0, in the weights' order, singular for 1.
	for case: Array in [[{&"busts": 2, &"rescues": 1, &"stashed": 0, &"stolen": 4}, "2 busts · 1 rescue"],
			[{&"stashed": 1}, "1 bundle moved"]]:
		_count(ResultsPanel.mvp_note(case[0], weights) == case[1],
			"mvp note: expected %s, got %s" % [case[1], ResultsPanel.mvp_note(case[0], weights)])

## PT6-11: the end sequence's captions. The group by the raid margin; the file
## (the shipped one equals the built-in lines, a missing or empty group falls
## back, a bad margin keeps the default); the pick is the same for one seed and
## fills the names.
func _test_end_captions() -> void:
	print("=== End captions ===")
	# won, margin, close_at_most, expected group
	var groups: Array[Array] = [
		[true, 1, 1, &"close_win"], [true, 2, 1, &"easy_win"], [false, 1, 1, &"close_loss"],
		[false, 2, 1, &"big_loss"], [true, 0, 1, &"close_win"], [false, 2, 2, &"close_loss"],
		[true, 1, 0, &"easy_win"],
	]
	for row: Array in groups:
		var got: StringName = EndSequence.group_for(row[0], row[1], row[2])
		_count(got == row[3], "caption group won=%s margin %d close<=%d: expected %s, got %s"
			% [row[0], row[1], row[2], row[3], got])
	var shipped: Dictionary = EndSequence.parse_captions(FileAccess.get_file_as_string(EndSequence.CAPTIONS_PATH))
	# PT11-5: the built-in fallback is three lines per group, each from the shipped file.
	var same: bool = int(shipped[&"close_at_most"]) == EndSequence.CLOSE_AT_MOST
	for group: StringName in EndSequence.GROUPS:
		same = same and EndSequence.built_in(group).size() == 3
		for line: String in EndSequence.built_in(group):
			same = same and PackedStringArray(shipped[group]).has(line)
	_count(same, "EndSequence.BUILT_IN is not 3 lines per group taken from end_captions.cfg")
	for group: StringName in EndSequence.GROUPS:
		var lines: PackedStringArray = shipped[group]
		_count(lines.size() == 15, "%s has %d captions, wants 15" % [group, lines.size()])
	# PT11-5 / PT15-15: every shipped line, filled with a long name, has no
	# placeholder left and wraps to at most FrontPage.HEADLINE_LINES lines as the
	# front page's headline at 1600x900 (the display font at HEADLINE_SIZE).
	var font: Font = UiTheme.display_font()
	var box: float = FrontPage.headline_width()
	var size: int = FrontPage.HEADLINE_SIZE
	var lines_at_most: float = float(FrontPage.HEADLINE_LINES)
	var line_height: float = font.get_height(size)
	var by_chars: bool = line_height <= 0.0
	if by_chars:
		print("  (no font metrics headless: captions capped at 95 characters)")
	for group: StringName in EndSequence.GROUPS:
		for line: String in PackedStringArray(shipped[group]):
			var filled: String = EndSequence.fill(line, "Featherstonehaugh Family")
			var fits: bool = filled.length() <= 95
			var wide: float = 0.0
			var tall: float = 0.0
			if not by_chars:
				wide = font.get_string_size(filled, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
				tall = font.get_multiline_string_size(filled, HORIZONTAL_ALIGNMENT_CENTER, box, size).y
				fits = wide <= lines_at_most * box * 0.9 and tall <= line_height * lines_at_most + 0.5
			_count(not filled.contains("{") and fits, "%s caption '%s': %.0f px wide (cap %.0f), %.0f px tall (%.0f a line)"
				% [group, filled, wide, lines_at_most * box * 0.9, tall, line_height])
	var missing: Dictionary = EndSequence.parse_captions("")
	var fell_back: bool = int(missing[&"close_at_most"]) == EndSequence.CLOSE_AT_MOST
	for group: StringName in EndSequence.GROUPS:
		fell_back = fell_back and missing[group] == EndSequence.built_in(group)
	_count(fell_back, "a missing caption file is not the built-in set")
	var odd: Dictionary = EndSequence.parse_captions(
		"[close_win]\n  A {name}  \n# no\n\n[margins]\nclose_at_most = x\n[nope]\nZ\n[big_loss]\n")
	_count(odd[&"close_win"] == PackedStringArray(["A {name}"])
		and odd[&"easy_win"] == EndSequence.built_in(&"easy_win")
		and odd[&"big_loss"] == EndSequence.built_in(&"big_loss")
		and int(odd[&"close_at_most"]) == EndSequence.CLOSE_AT_MOST, "odd caption file parsed to %s" % [odd])
	_count(int(EndSequence.parse_captions("[margins]\n close_at_most = 0 \n")[&"close_at_most"]) == 0,
		"close_at_most = 0 not read")
	var first: Dictionary = EndSequence.pick_captions(shipped, 2, 42, "Green Family", "Orange Family")
	var again: Dictionary = EndSequence.pick_captions(shipped, 2, 42, "Green Family", "Orange Family")
	_count(first == again and first[&"win_group"] == &"easy_win" and first[&"loss_group"] == &"big_loss",
		"pick for one seed: %s then %s" % [first, again])
	# Both placeholders fill: {family} (PT11-5) and the older {name}.
	var named: Dictionary = EndSequence.pick_captions(
		{&"close_win": PackedStringArray(["The {name} won."]), &"close_loss": PackedStringArray(["The {family} lost."])},
		1, 7, "Green Family", "Orange Family")
	_count(named[&"win"] == "The Green Family won." and named[&"loss"] == "The Orange Family lost.",
		"placeholders not filled: %s" % [named])
	var seen: Dictionary = {}
	for seed_value: int in 20:
		seen[EndSequence.pick_captions(shipped, 1, seed_value, "A", "B")[&"win"]] = true
	_count(seen.size() >= 4, "20 seeds picked only %d different win captions" % seen.size())
	_test_end_scenes()
	_test_end_margin(shipped)

## PT12-1 / PT15-15 / PT17-5: the shot table, the same for every viewer. L-A and
## L-B show the losers, W-A, W-B and the photo the winners, with no caption over
## any of them; the front page (from PAGE_AT) shows the winners with both
## captions (headline and Classifieds), for both winners and on a winner's and a
## loser's machine alike.
func _test_end_scenes() -> void:
	var page: int = EndSequence.PAGE
	for winner: StringName in [&"team_a", &"team_b"]:
		var loser: StringName = &"team_b" if winner == &"team_a" else &"team_a"
		# at, expected shot, expected set, expected captions
		for row: Array in [[0.0, 0, 0, []], [2.99, 0, 0, []], [3.0, 1, 0, []], [5.99, 1, 0, []],
				[6.0, 2, 1, []], [8.99, 2, 1, []], [9.0, 3, 1, []], [11.99, 3, 1, []],
				[12.0, 4, 1, []], [12.99, 4, 1, []],
				[13.0, page, 1, [&"win", &"loss"]], [15.9, page, 1, [&"win", &"loss"]]]:
			var seen_by: Array[Dictionary] = []
			for viewer_won: bool in [true, false]:
				var scene: Dictionary = EndSequence.scene_at(row[0], winner, loser, viewer_won)
				var family: StringName = loser if int(row[2]) == 0 else winner
				var shown: Array = scene[&"captions"]
				_count(int(scene[&"shot"]) == row[1] and scene[&"family"] == family
					and EndSequence.set_at(row[0]) == row[2] and shown == row[3],
					"end scene at %.2f s, %s won, viewer won=%s: expected shot %d / %s / captions %s, got %s"
					% [row[0], winner, viewer_won, row[1], family, row[3], scene])
				seen_by.append(scene)
			_count(seen_by[0] == seen_by[1], "end scene at %.1f s, %s won: a winner sees %s, a loser %s"
				% [row[0], winner, seen_by[0], seen_by[1]])
	# PT17-5: five shots (3 s each, the photo 1 s), then the page for PAGE_HOLD;
	# the constants are the whole family's plan; the set clocks.
	var full: Array[Dictionary] = EndSequence.full_plan()
	var starts: Array[float] = []
	var names: Array[StringName] = []
	for row: Dictionary in full:
		starts.append(float(row["from"]))
		names.append(row["name"])
	_count(starts == [0.0, 3.0, 6.0, 9.0, 12.0] and names == [&"L-A", &"L-B", &"W-A", &"W-B", &"PHOTO"]
		and EndSequence.PAGE_AT == 13.0 and EndSequence.page_at(full) == EndSequence.PAGE_AT
		and EndSequence.LENGTH == 16.0 and EndSequence.WIN_AT == 6.0 and EndSequence.win_at(full) == EndSequence.WIN_AT
		and is_equal_approx(EndSequence.flash_at(full), 12.5) and EndSet.WIN_SCENE == 7.0,
		"shot table %s starts %s, page at %.1f, length %.1f, flash %.2f" % [names, starts, EndSequence.PAGE_AT,
		EndSequence.LENGTH, EndSequence.flash_at(full)])
	# at, the scene clock of the set on screen
	for row: Array in [[0.0, 0.0], [5.0, 5.0], [6.0, 0.0], [10.5, 4.5], [12.6, 6.6], [14.0, 8.0]]:
		_count(is_equal_approx(EndSequence.scene_time(row[0]), row[1]), "scene time at %.1f s: %.2f, expected %.2f"
			% [row[0], EndSequence.scene_time(row[0]), row[1]])
	# PT17-5 (the drop rule): the roster's slots per family -> the shots kept, the
	# page time, the winners' start; a shot with one member there slides its
	# camera onto that one (`shift`), with every member there not at all.
	# losers, winners, expected names, page at, win at
	for row: Array in [
			[[0, 1, 2, 3], [0, 1, 2, 3], [&"L-A", &"L-B", &"W-A", &"W-B", &"PHOTO"], 13.0, 6.0],
			[[0, 1, 2], [0, 1, 2], [&"L-A", &"L-B", &"W-A", &"W-B", &"PHOTO"], 13.0, 6.0],
			[[0, 1], [0, 1], [&"L-A", &"W-A", &"PHOTO"], 7.0, 3.0],
			[[0], [0], [&"L-A", &"W-A", &"PHOTO"], 7.0, 3.0],
			[[0, 1], [0, 1, 2], [&"L-A", &"W-A", &"W-B", &"PHOTO"], 10.0, 3.0]]:
		var losers: Array[int] = []
		losers.assign(row[0])
		var winners: Array[int] = []
		winners.assign(row[1])
		var made: Array[Dictionary] = EndSequence.plan(losers, winners)
		var got: Array[StringName] = []
		var bad: String = ""
		for shot: Dictionary in made:
			got.append(shot["name"])
			var family: Array[int] = losers if int(shot["set"]) == 0 else winners
			var present: Array = shot["present"]
			var focus: Dictionary = shot["focus"]
			var shift: Vector3 = shot["shift"]
			if present.size() == (shot["slots"] as Array).size():
				if shift.length() > 0.001 and bad == "":
					bad = "%s shifts %s with everyone there" % [shot["name"], shift]
			elif present.size() == 1:
				var mean: Vector3 = Vector3.ZERO
				for slot: int in shot["slots"]:
					mean += focus[slot]
				mean /= (shot["slots"] as Array).size()
				if not (focus[present[0]] - mean).is_equal_approx(shift) and bad == "":
					bad = "%s shift %s, not onto slot %d" % [shot["name"], shift, present[0]]
			for slot: int in present:
				if not family.has(slot) and bad == "":
					bad = "%s shows slot %d, not in the roster" % [shot["name"], slot]
		_count(got == row[2] and EndSequence.page_at(made) == row[3] and EndSequence.win_at(made) == row[4]
			and bad == "", "plan for losers %s, winners %s: %s, page %.1f, win %.1f %s" % [row[0], row[1], got,
			EndSequence.page_at(made), EndSequence.win_at(made), bad])
	# The photo shows every winner of the roster.
	var photo_row: Dictionary = EndSequence.plan([0, 1, 2], [0, 1, 2])[4]
	_count(photo_row["name"] == &"PHOTO" and str(photo_row["present"]) == "[0, 1, 2]",
		"photo at 3v3 shows %s" % [photo_row.get("present")])
	# The flash: white at the flash, gone FLASH_FADE later, nothing before.
	var flash: float = EndSequence.flash_at(full)
	for row: Array in [[flash - 0.01, 0.0], [flash, 1.0], [flash + EndSequence.FLASH_FADE * 0.5, 0.5],
			[flash + EndSequence.FLASH_FADE, 0.0], [EndSequence.PAGE_AT, 0.0]]:
		_count(is_equal_approx(EndSequence.flash_alpha(row[0], full), row[1]), "flash at %.2f s: %.2f, expected %.2f"
			% [row[0], EndSequence.flash_alpha(row[0], full), row[1]])
	# PT13-2 / PT15-15 / PT17-5: the sounds follow the shots. prev, now, expected.
	# The sequence starts with a call from -1 to 0; a skip stops the clock, so it
	# is a frame from t to t.
	var split: float = EndSequence.WIN_AT
	var paper: float = EndSequence.PAGE_AT
	for row: Array in [
		[-1.0, 0.0, &"lose"], [-1.0, 0.016, &"lose"], [0.0, 0.016, &""], [2.0, 2.016, &""],
		[2.99, 3.01, &""],
		[split - 0.01, split + 0.006, &"win_scene"], [split - 0.016, split, &"win_scene"],
		[split, split + 0.016, &""], [split + 1.0, split + 1.016, &""], [8.99, 9.01, &""],
		[flash - 0.01, flash + 0.006, &"shutter"], [flash, flash + 0.016, &""],
		[paper - 0.01, paper + 0.006, &"front_page"], [paper, paper + 0.016, &""],
		[EndSequence.LENGTH - 0.01, EndSequence.LENGTH + 0.006, &""],
		[3.5, 3.5, &""], [split - 0.001, split - 0.001, &""],
	]:
		var got: StringName = EndSequence.jingle_between(row[0], row[1])
		_count(got == row[2], "jingle from %.3f to %.3f s: expected '%s', got '%s'" % [row[0], row[1], row[2], got])
	# Over a whole run at 60 fps: exactly lose, win_scene, shutter, front_page.
	var heard: Array[StringName] = []
	var at: float = -1.0
	var next: float = 0.0
	while at < EndSequence.LENGTH:
		var jingle: StringName = EndSequence.jingle_between(at, next)
		if jingle != &"":
			heard.append(jingle)
		at = next
		next += 1.0 / 60.0
	_count(heard == [&"lose", &"win_scene", &"shutter", &"front_page"], "jingles over a whole run: %s" % [heard])
	_test_stride_rule()
	# The photo caption names the winners who played.
	for row: Array in [[[] as Array[String], "Pictured: the Kumar Family."],
			[["Ana (you)"] as Array[String], "Pictured: the Kumar Family - Ana (you)."],
			[["Ana", "Mom (bot)", "Jo"] as Array[String],
				"Pictured: the Kumar Family - Ana, Mom (bot) and Jo."]]:
		var got: String = FrontPage.pictured_line("Kumar Family", row[0])
		_count(got == row[1], "pictured line for %s: '%s'" % [row[0], got])
	# PT17-7: the saved path on two lines, the folder shortened to its last two parts.
	for row: Array in [["C:/Users/Sam/Pictures/Cash Grab/cash-grab-1.png", "Saved to Pictures/Cash Grab/\ncash-grab-1.png"],
			["C:\\Users\\Sam\\Pictures\\Cash Grab\\a.png", "Saved to Pictures/Cash Grab/\na.png"],
			["/home/sam/Cash Grab/a.png", "Saved to sam/Cash Grab/\na.png"],
			["Cash Grab/a.png", "Saved to Cash Grab/\na.png"],
			["a.png", "Saved to\na.png"]]:
		var said: String = FrontPage.saved_text("Saved to", row[0])
		_count(said == row[1], "saved text for %s: '%s'" % [row[0], said])

## PT17-5: the one stride rule (`FigureAnimator.rate_for`): a walk or run clip
## plays at ground speed / (its stride x the figure's scale), so the feet hold,
## held to MIN_RATE..MAX_RATE; a clip with no stride at 1. At the match's own
## speeds the jog plays near x1 for every member's scale (no slow motion), and no
## end-sequence role (nor the photo) plays a walk or run clip.
func _test_stride_rule() -> void:
	var library: AnimationLibrary = load("res://art/characters/figure_anims.res") as AnimationLibrary
	if library == null:
		_count(false, "stride rule: figure_anims.res missing")
		return
	var stride: Callable = func(clip: StringName) -> float:
		return float(library.get_animation(clip).get_meta(&"stride_speed", 0.0)) if library.has_animation(clip) else -1.0
	# clip, ground speed (cm/s), figure scale, expected rate (-1: speed / (stride x scale))
	for row: Array in [[&"jog", 440.0, 1.0, -1.0], [&"jog", 440.0, 0.8, -1.0], [&"walk", 150.0, 1.0, -1.0],
			[&"walk", 90.0, 0.85, -1.0], [&"crouch_walk", 242.0, 1.0, -1.0], [&"carry_jog", 374.0, 0.9, -1.0],
			[&"jog", 5000.0, 1.0, FigureAnimator.MAX_RATE], [&"jog", 20.0, 1.0, FigureAnimator.MIN_RATE],
			[&"idle", 300.0, 1.0, 1.0], [&"angel", 0.0, 1.0, 1.0]]:
		var own: float = stride.call(row[0])
		var want: float = row[3]
		if want < 0.0:
			want = float(row[1]) / (own * float(row[2]))
		var got: float = FigureAnimator.rate_for(own, row[1], row[2])
		_count(own >= 0.0 and is_equal_approx(got, want), "stride rule %s at %.0f, scale %.2f (stride %.1f): x%.3f, expected x%.3f"
			% [row[0], row[1], row[2], own, got, want])
	for scale: float in [145.0 / 180.0, 1.0]:
		var rate: float = FigureAnimator.rate_for(stride.call(&"jog"), 440.0, scale)
		_count(rate > 0.6 and rate < 1.4, "stride rule: the match jog at scale %.2f plays x%.2f" % [scale, rate])
	var every_role: Array[StringName] = EndSet.PHOTO_ROLES.duplicate()
	every_role.append_array(EndSet.SQUALOR_ROLES)
	every_role.append_array(EndSet.LUXURY_ROLES)
	for role: StringName in every_role:
		var clip: StringName = EndSet.clip_for(role)
		_count(stride.call(clip) == 0.0, "stride rule: end role %s plays %s, a walk or run (stride %.1f)"
			% [role, clip, stride.call(clip)])

## PT12-1: close vs easy by the feud's bundle margin (the receipt's TOTALs), with
## the raid margin only when the tally has no raid.
func _test_end_margin(shipped: Dictionary) -> void:
	_count(int(shipped[&"close_bundles_at_most"]) == EndSequence.CLOSE_BUNDLES_AT_MOST,
		"shipped close_bundles_at_most is %s" % [shipped[&"close_bundles_at_most"]])
	var no_bundle_line: Dictionary = EndSequence.parse_captions("[margins]\nclose_at_most = 0\n")
	_count(int(no_bundle_line[&"close_bundles_at_most"]) == EndSequence.CLOSE_BUNDLES_AT_MOST
		and int(no_bundle_line[&"close_at_most"]) == 0, "a file without close_bundles_at_most: %s" % [no_bundle_line])
	_count(int(EndSequence.parse_captions("[margins]\nclose_bundles_at_most = 7\n")[&"close_bundles_at_most"]) == 7,
		"close_bundles_at_most = 7 not read")
	var raid: Callable = func(a: int, b: int) -> Dictionary:
		return {&"raid": 1, &"winner": &"team_a" if a > b else (&"team_b" if b > a else &""),
			&"banked": {&"team_a": a, &"team_b": b}}
	# sections, raids, winner, raid margin, expected margin, expected win / loss groups
	var cases: Array[Array] = [
		[shipped, [raid.call(3, 2), raid.call(4, 5)], &"team_a", 1, 0, &"close_win", &"close_loss"],
		[shipped, [raid.call(7, 1), raid.call(5, 7)], &"team_a", 1, 4, &"close_win", &"close_loss"],
		[shipped, [raid.call(7, 1), raid.call(6, 7)], &"team_a", 1, 5, &"easy_win", &"big_loss"],
		[shipped, [raid.call(7, 0), raid.call(7, 2)], &"team_a", 2, 12, &"easy_win", &"big_loss"],
		[shipped, [raid.call(2, 7), raid.call(7, 6), raid.call(7, 5)], &"team_a", 1, -2, &"close_win", &"close_loss"],
		[shipped, [raid.call(1, 7), raid.call(0, 7)], &"team_b", 2, 13, &"easy_win", &"big_loss"],
		# The file leaves close_bundles_at_most out: the built-in 4 holds, not close_at_most's 0.
		[no_bundle_line, [raid.call(7, 1), raid.call(5, 7)], &"team_a", 1, 4, &"close_win", &"close_loss"],
		[no_bundle_line, [raid.call(7, 1), raid.call(6, 7)], &"team_a", 1, 5, &"easy_win", &"big_loss"],
		# No raid in the tally: the raid margin against close_at_most (1 shipped, 0 above).
		[shipped, [], &"team_a", 1, 1, &"close_win", &"close_loss"],
		[shipped, [], &"team_b", 2, 2, &"easy_win", &"big_loss"],
		[no_bundle_line, [], &"team_a", 1, 1, &"easy_win", &"big_loss"],
	]
	for case: Array in cases:
		var winner: StringName = case[2]
		var loser: StringName = &"team_b" if winner == &"team_a" else &"team_a"
		var close: Dictionary = EndSequence.feud_margin(case[0], case[1], winner, loser, case[3])
		var picked: Dictionary = EndSequence.pick_captions(case[0], int(close[&"margin"]), 3, "W", "L",
			int(close[&"close_at_most"]))
		_count(int(close[&"margin"]) == case[4] and picked[&"win_group"] == case[5]
			and picked[&"loss_group"] == case[6], "feud %s won %s (raid margin %d): expected margin %d, %s / %s; got %s, %s / %s"
			% [winner, case[1], case[3], case[4], case[5], case[6], close, picked[&"win_group"], picked[&"loss_group"]])
	# PT10-11: only a fresh Space (or pad A) skips, and only after 3 s.
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	var enter: InputEventKey = InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	var held: InputEventKey = space.duplicate() as InputEventKey
	held.echo = true
	var pad_a: InputEventJoypadButton = InputEventJoypadButton.new()
	pad_a.button_index = JOY_BUTTON_A
	pad_a.pressed = true
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	# PT15-15: Enter skips too, but only on the front page.
	for row: Array in [[space, 2.9, false], [space, 3.0, true], [enter, 5.0, false], [held, 5.0, false],
			[pad_a, 4.0, true], [click, 5.0, false], [enter, EndSequence.PAGE_AT - 0.1, false],
			[enter, EndSequence.PAGE_AT + 0.5, true], [click, EndSequence.PAGE_AT + 0.5, false]]:
		_count(EndSequence.skips(row[0], row[1]) == row[2], "skip %s at %.1f s: expected %s"
			% [(row[0] as InputEvent).as_text(), row[1], row[2]])
	# PT17-1: Space, Enter and keypad Enter always continue on the page, however late.
	var kp_enter: InputEventKey = enter.duplicate() as InputEventKey
	kp_enter.keycode = KEY_KP_ENTER
	for row: Array in [[space, EndSequence.PAGE_AT + 25.0, true], [enter, EndSequence.PAGE_AT + 25.0, true],
			[kp_enter, EndSequence.PAGE_AT + 0.5, true]]:
		_count(EndSequence.skips(row[0], row[1]) == row[2], "skip %s at %.1f s: expected %s"
			% [(row[0] as InputEvent).as_text(), row[1], row[2]])
	# PT17-1: the page goes on by itself at LENGTH unless held, and PAGE_LIMIT (30 s)
	# after it opened even when held.
	for row: Array in [[EndSequence.LENGTH - 0.01, false, false], [EndSequence.LENGTH, false, true],
			[EndSequence.LENGTH, true, false], [EndSequence.PAGE_AT + 29.9, true, false],
			[EndSequence.PAGE_AT + 30.0, true, true], [EndSequence.PAGE_AT + 30.0, false, true]]:
		_count(EndSequence.page_done(row[0], row[1]) == row[2], "page done at %.2f s, held %s: expected %s"
			% [row[0], row[1], row[2]])
	_test_front_page_layout()

## PT17-1: the front page on every window: 1366x768, 1600x900, 1920x1080 and
## 2560x1440 (windowed or fullscreen alike: the page sees only the canvas), at
## screen scale 1 and 2 (Retina). The canvas is the window's pixels over its
## content scale (PlayerSettings.ui_scale x ui_fit, as MatchHudDriver sets it):
## the tilted sheet and the buttons inside it and apart, the buttons right of the
## sheet, the sheet PAPER_HEIGHT_SHARE of the height. An unfitted view (pixels /
## scale) still keeps both inside it (the buttons' fallback corner).
func _test_front_page_layout() -> void:
	var column: Vector2 = Vector2(FrontPage.BUTTONS_WIDTH, 132.0)
	for pixels: Vector2 in [Vector2(1366.0, 768.0), Vector2(1600.0, 900.0), Vector2(1920.0, 1080.0),
			Vector2(2560.0, 1440.0)]:
		for scale: float in [1.0, 2.0]:
			var factor: float = PlayerSettings.ui_scale(PackedStringArray(), scale) * PlayerSettings.ui_fit(pixels, scale)
			var view: Vector2 = pixels / factor
			var placed: Dictionary = FrontPage.layout_for(view, column)
			var sheet: Rect2 = _tilted_bounds(placed[&"paper"])
			var buttons: Rect2 = placed[&"buttons"]
			var screen: Rect2 = Rect2(Vector2.ZERO, view)
			var share: float = (placed[&"paper"] as Rect2).size.y / view.y
			_count(screen.encloses(sheet) and screen.encloses(buttons) and not sheet.intersects(buttons)
				and buttons.position.x > sheet.end.x and absf(share - FrontPage.PAPER_HEIGHT_SHARE) < 0.005,
				"front page %s at x%d (view %s): sheet %s, buttons %s, height share %.3f"
				% [pixels, scale, view, sheet, buttons, share])
			var raw: Vector2 = pixels / scale
			var loose: Dictionary = FrontPage.layout_for(raw, column)
			var raw_screen: Rect2 = Rect2(Vector2.ZERO, raw)
			_count(raw_screen.encloses(_tilted_bounds(loose[&"paper"])) and raw_screen.encloses(loose[&"buttons"]),
				"front page unfitted %s: sheet %s, buttons %s" % [raw, loose[&"paper"], loose[&"buttons"]])

## The screen box of a sheet drawn tilted FrontPage.TILT_DEG about its centre.
func _tilted_bounds(sheet: Rect2) -> Rect2:
	var turn: Transform2D = Transform2D(deg_to_rad(FrontPage.TILT_DEG), sheet.get_center()) \
		* Transform2D(0.0, -sheet.get_center())
	var box: Rect2 = Rect2(turn * sheet.position, Vector2.ZERO)
	for corner: Vector2 in [Vector2(sheet.end.x, sheet.position.y), sheet.end, Vector2(sheet.position.x, sheet.end.y)]:
		box = box.expand(turn * corner)
	return box

## The receipt's picks from the match seed (PT7-3's closing line went in PT21-7):
## the same seed the same picks on every machine.
func _test_receipt_picks() -> void:
	print("=== Receipt picks ===")
	_count(ResultsPanel.RECEIPT_MIX != EndSequence.SEED_MIX, "the receipt's seed mix equals the end sequence's")
	# The picks from the match seed (PT14-6; PT15-4: the charge draw is the record's tie-break).
	var picks: Dictionary = ResultsPanel.receipt_picks(42)
	_count(str(picks) == str(ResultsPanel.receipt_picks(42)) and str(picks) != str(ResultsPanel.receipt_picks(43)),
		"picks: seed 42 %s, again %s, seed 43 %s" % [picks, ResultsPanel.receipt_picks(42), ResultsPanel.receipt_picks(43)])
	var numbers: Dictionary = {}
	var ties: Dictionary = {}
	var in_range: bool = true
	for seed_value: int in 20:
		var number: int = int(ResultsPanel.receipt_picks(seed_value)[&"number"])
		in_range = in_range and number >= 1 and number <= 999999
		numbers[number] = true
		ties[int(ResultsPanel.receipt_picks(seed_value)[&"tie"]) % 2] = true
	_count(in_range and numbers.size() >= 18 and ties.size() == 2,
		"20 seeds: numbers in range %s, %d different numbers, %d tie sides" % [in_range, numbers.size(), ties.size()])

## PT15-4: the results screen as ONE bill. Its rows in order (the shop header, one
## line per raid with both scores in column order, the table head, Busts made /
## Rescues / Time in jail per family, TOTAL BUNDLES, the stamp once, the MVP, the
## record, the footer); every TOTAL is the sum of its family's raid scores, every
## table value the sum of the members' counts; none of PT14-6's rooms, bail, fines,
## charge, change or cashier. The record pick. The timeline's steps in order with
## rising times, `state_at` at its key moments, and Space landing on the finish.
func _test_results_print() -> void:
	print("=== Results bill ===")
	var order: Array[StringName] = [&"team_a", &"team_b"]
	# The receipt's date line: datetime, expected.
	for row: Array in [[{"year": 2026, "month": 12, "day": 6, "hour": 18, "minute": 42}, "06 DEC 2026  18:42"],
			[{"year": 2027, "month": 1, "day": 9, "hour": 7, "minute": 5}, "09 JAN 2027  07:05"]]:
		var got: String = ResultsPanel.meta_text(row[0])
		_count(got == row[1], "bill meta: expected '%s', got '%s'" % [row[1], got])
	# PT20-3: the character grid. [got, expected]; every expected line is its exact width.
	var dots := func(n: int) -> String: return ".".repeat(n)
	var grid_cases: Array[Array] = [
		[ResultsPanel.receipt_line("FEUD TIME", "2:08", 38), "FEUD TIME                         2:08"],
		[ResultsPanel.receipt_line("A very long left label", "No. 000042", 20), "A very l… No. 000042"],
		[ResultsPanel.receipt_line("", "X", 5), "    X"],
		[ResultsPanel.receipt_line("LEFT", "", 6), "LEFT  "],
		[ResultsPanel.fit("Featherstonehaugh", 8), "Feather…"],
		[ResultsPanel.fit("abc", 3), "abc"],
		[ResultsPanel.fit("abcd", 0), ""],
		[ResultsPanel.pad_left("7", 4), "   7"],
		[ResultsPanel.pad_right("RAID 1", 9), "RAID 1   "],
		[ResultsPanel.pad_left("■ FEATHERSTONE", 10), "■ FEATHER…"],
		[ResultsPanel.centred("ab", 6), "  ab  "],
		[ResultsPanel.centred("abc", 6), " abc  "],
		[ResultsPanel.leader("MVP", "DAUGHTER (BOT)", 38), "MVP " + dots.call(19) + " DAUGHTER (BOT)"],
		[ResultsPanel.leader("BUTTERFINGERS", "A REALLY VERY LONG PLAYER NAME (BOT)", 38),
			"BUTTERFINGERS .. A REALLY VERY LONG P…"],
		[ResultsPanel.short_family("Green Family"), "GREEN"],
		[ResultsPanel.short_family("Van Der Berg Family"), "VAN DER BERG"],
		[ResultsPanel.short_family("Family"), "FAMILY"],
	]
	for case: Array in grid_cases:
		_count(str(case[0]) == str(case[1]), "receipt grid: expected '%s', got '%s'" % [case[1], case[0]])
	_count(ResultsPanel.pad_left("■ FEATHERSTONE", 10).length() == 10
		and ResultsPanel.leader("BUTTERFINGERS", "A REALLY VERY LONG PLAYER NAME (BOT)", 38).length() == 38,
		"grid widths: %d, %d" % [ResultsPanel.pad_left("■ FEATHERSTONE", 10).length(),
			ResultsPanel.leader("BUTTERFINGERS", "A REALLY VERY LONG PLAYER NAME (BOT)", 38).length()])
	var printed := func(rows: Array[Dictionary]) -> PackedStringArray:
		var lines: PackedStringArray = PackedStringArray()
		for row: Dictionary in rows:
			for line: String in ResultsPanel.row_text(row).split("\n"):
				lines.append(line.strip_edges(false, true))
		return lines
	# Every printed line of a receipt fits the grid (the shop name and the stamp are
	# printed at their own sizes); returns the lines that do not.
	var off_grid := func(rows: Array[Dictionary]) -> Array[String]:
		var bad: Array[String] = []
		for row: Dictionary in rows:
			if row[&"kind"] == ResultsPanel.ROW_SHOP or row[&"kind"] == ResultsPanel.ROW_STAMP:
				continue
			for line: String in ResultsPanel.row_text(row).split("\n"):
				if line.length() > ResultsPanel.RECEIPT_COLUMNS or (line.length() != ResultsPanel.RECEIPT_COLUMNS
						and not (row[&"kind"] in [ResultsPanel.ROW_MVP, ResultsPanel.ROW_RECORD])):
					bad.append(line)
		return bad
	# PT19-8: `seconds` the raid's playing time (0: no ticks, the line has no time).
	var raid := func(number: int, winner: StringName, a: int, b: int, seconds: float = 0.0) -> Dictionary:
		var entry: Dictionary = {&"raid": number, &"winner": winner, &"margin": absi(a - b),
			&"banked": {&"team_a": a, &"team_b": b}}
		if seconds > 0.0:
			entry[&"ticks"] = roundi(seconds * SimWorld.TICKS_PER_SECOND)
		return entry
	var stat := func(caught: int, rescues: int, jail_s: float, busts: int, stashed: int, dropped: int = 0,
			getaway_s: float = 0.0) -> Dictionary:
		return {&"stolen": 0, &"stashed": stashed, &"caught": caught, &"rescues": rescues, &"metres": 9,
			&"busts": busts, &"jail_ticks": roundi(jail_s * SimWorld.TICKS_PER_SECOND), &"dropped_busted": dropped,
			&"best_getaway_ticks": roundi(getaway_s * SimWorld.TICKS_PER_SECOND)}
	var weights: Dictionary[StringName, int] = MatchTally.parse_mvp("")

	# The user's layout (PLAN PT21-7, was PT20-3), line for line: two raids won 7-0
	# (1:09 and 0:58 of ticks, 2:08 added up), the daughter the MVP, mom Butterfingers.
	FamilyNames.clear_typed()
	FamilyNames.set_typed(&"team_a", "green")
	FamilyNames.set_typed(&"team_b", "orange")
	var user_members: Dictionary = {&"team_a": [1, 2], &"team_b": [3, 4]}
	var user_stats: Dictionary = {1: stat.call(3, 2, 20.0, 14, 0), 2: stat.call(2, 3, 19.0, 6, 0, 2),
		3: stat.call(12, 4, 150.0, 3, 0), 4: stat.call(8, 6, 120.0, 2, 0)}
	var user_rows: Array[Dictionary] = ResultsPanel.bill_rows(order, [raid.call(1, &"team_a", 7, 0, 69.5),
		raid.call(2, &"team_a", 7, 0, 58.6)], "19 DEC 2026  21:09", &"team_a", user_members, user_stats,
		{1: "Daughter (bot)", 2: "Mom (bot)"}, weights, 186879)
	var user_want: PackedStringArray = PackedStringArray([
		"CASH GRAB",
		"19 DEC 2026  21:09          No. 186879",
		"--------------------------------------",
		"RAID 1   GREEN FAMILY     7-0     1:09",
		"RAID 2   GREEN FAMILY     7-0     0:58",
		"FEUD TIME                         2:08",
		"======================================",
		"                     ■ GREEN  ■ ORANGE",
		"BUSTS                     20         5",
		"RESCUES                    5        10",
		"TIME IN JAIL            0:39      4:30",
		"--------------------------------------",
		"TOTAL BUNDLES             14         0",
		"======================================",
		"WINNER · GREEN FAMILY",
		"MVP " + dots.call(19) + " DAUGHTER (BOT)",
		"BUTTERFINGERS .............. MOM (BOT)",
		"--------------------------------------",
		"  NO REFUNDS · NO RETURNS · NO MERCY",
	])
	var user_got: PackedStringArray = printed.call(user_rows)
	_count(user_got == user_want, "the user's receipt layout:\n%s\nexpected:\n%s" % ["\n".join(user_got),
		"\n".join(user_want)])
	_count((off_grid.call(user_rows) as Array).is_empty(), "off the grid: %s" % [off_grid.call(user_rows)])

	# A long family name (typed past the lobby's 16 characters, cut there as typing
	# would be) and a long player name: cut with "…", the columns unbroken.
	FamilyNames.set_typed(&"team_a", "featherstonehaugh-smythe")
	var long_rows: Array[Dictionary] = ResultsPanel.bill_rows(order, [raid.call(1, &"team_a", 7, 0, 69.5),
		raid.call(2, &"team_b", 2, 5, 99.0), raid.call(3, &"team_a", 6, 1, 80.0)], "19 DEC 2026  21:09", &"team_a",
		user_members, user_stats, {1: "Daughter - Bartholomew-Fitzgerald (bot)"}, weights, 186879)
	var long_got: PackedStringArray = printed.call(long_rows)
	var long_name: String = FamilyNames.name_of(&"team_a").to_upper()
	for want: String in ["RAID 1   " + long_name.substr(0, 13) + "…   7-0     1:09",
			"RAID 2   ORANGE FAMILY    2-5     1:39",
			" ".repeat(18) + "■ FEATHER…  ■ ORANGE",
			"MVP .. DAUGHTER - BARTHOLOMEW-FITZGER…"]:
		_count(long_got.has(want), "long names: no line '%s' in\n%s" % [want, "\n".join(long_got)])
	_count(long_name.length() > ResultsPanel.RAID_NAME_COLUMNS and (off_grid.call(long_rows) as Array).is_empty(),
		"long names off the grid (%s): %s" % [long_name, off_grid.call(long_rows)])
	# A third raid adds exactly one line (and one row); the totals follow it.
	var two: Array[Dictionary] = ResultsPanel.bill_rows(order, [raid.call(1, &"team_a", 7, 0, 69.5),
		raid.call(2, &"team_b", 2, 5, 99.0)], "m", &"team_a", user_members, user_stats, {}, weights, 7)
	_count(long_rows.size() == two.size() + 1 and long_got.size() == (printed.call(two) as PackedStringArray).size() + 1,
		"a third raid: %d -> %d rows, %d -> %d lines" % [two.size(), long_rows.size(),
			(printed.call(two) as PackedStringArray).size(), long_got.size()])
	var d_a: String = FamilyNames.default_of(&"team_a")
	var d_b: String = FamilyNames.default_of(&"team_b")
	# typed a, typed b, members, stats, names, raids, winner, expected row kinds (S
	# shop, D date, R rule, E double, A raid, F feud, H head, T table, B total, X
	# stamp, M mvp, C record, Z footer), expected [raid lines], expected stamp,
	# expected mvp line
	var cases: Array[Array] = [
		# 2v2 won by b; a drawn raid replayed (its own line, DRAW); the feud time;
		# the MVP over both families (3: 3 busts, 2 rescues, 4 stashed = 14 points);
		# Butterfingers the one who dropped 2.
		["patel", "McKumar", {&"team_a": [1, 2], &"team_b": [3, 4]},
			{1: stat.call(2, 0, 40.0, 0, 2), 2: stat.call(2, 1, 35.5, 1, 0, 2), 3: stat.call(1, 2, 20.0, 3, 4, 0, 8.0),
				4: stat.call(0, 0, 0.0, 1, 1)},
			{3: "Raj"},
			[raid.call(1, &"team_b", 3, 5, 150), raid.call(2, &"", 2, 2, 180), raid.call(2, &"team_b", 1, 6, 95)],
			&"team_b",
			"SDRAAAFEHTTTRBEXMCRZ",
			["RAID 1   MCKUMAR FAMILY   3-5     2:30", "RAID 2   DRAW             2-2     3:00",
				"RAID 3   MCKUMAR FAMILY   1-6     1:35", "FEUD TIME                         7:05",
				" ".repeat(21) + "■ PATEL ■ MCKUMAR", "BUSTS" + " ".repeat(22) + "1" + " ".repeat(9) + "4",
				"TIME IN JAIL            1:15      0:20", "TOTAL BUNDLES" + " ".repeat(14) + "6" + " ".repeat(8) + "13",
				"BUTTERFINGERS " + dots.call(15) + " MEMBER 2"],
			"WINNER · MCKUMAR FAMILY",
			"MVP " + dots.call(30) + " RAJ"],
		# 3v3, default names; a raid without ticks has no time; one dropped bundle is
		# a Butterfingers.
		["", "", {&"team_a": [1, 2, 3], &"team_b": [4, 5, 6]},
			{1: stat.call(1, 0, 90.0, 2, 0), 2: stat.call(0, 0, 0.0, 0, 0), 3: stat.call(0, 1, 0.0, 0, 0),
				4: stat.call(0, 0, 0.0, 1, 0), 5: stat.call(2, 0, 10.0, 0, 0, 1), 6: stat.call(1, 0, 12.0, 0, 0, 0, 16.0)},
			{1: "Dad (bot)", 6: "Son (bot)"},
			[raid.call(1, &"team_a", 7, 2, 120), raid.call(2, &"", 4, 4, 180), raid.call(2, &"team_a", 7, 6)], &"team_a",
			"SDRAAAFEHTTTRBEXMCRZ",
			["RAID 3   " + ResultsPanel.pad_right(d_a.to_upper(), 14) + "   7-6", "FEUD TIME                         5:00",
				"BUTTERFINGERS " + dots.call(15) + " MEMBER 2"],
			"WINNER · " + d_a.to_upper(),
			"MVP " + dots.call(24) + " DAD (BOT)"],
		# 4v4 where nobody scored and no raid ended: no raid lines or feud time,
		# zeros, DRAWN, NOBODY SCORED, no Butterfingers.
		["A", "b", {&"team_a": [1, 2, 3, 4], &"team_b": [5, 6, 7, 8]}, {}, {}, [], &"",
			"SDEHTTTRBEXMRZ",
			[" ".repeat(25) + "■ A" + " ".repeat(7) + "■ B", "BUSTS" + " ".repeat(22) + "0" + " ".repeat(9) + "0",
				"TIME IN JAIL            0:00      0:00", "TOTAL BUNDLES" + " ".repeat(14) + "0" + " ".repeat(9) + "0"],
			"DRAWN",
			"MVP " + dots.call(20) + " NOBODY SCORED"],
	]
	var letters: Dictionary = {ResultsPanel.ROW_SHOP: "S", ResultsPanel.ROW_META: "D",
		ResultsPanel.ROW_RULE: "R", ResultsPanel.ROW_DOUBLE: "E",
		ResultsPanel.ROW_RAID: "A", ResultsPanel.ROW_FEUD: "F", ResultsPanel.ROW_HEAD: "H",
		ResultsPanel.ROW_TABLE: "T", ResultsPanel.ROW_TOTAL: "B", ResultsPanel.ROW_STAMP: "X",
		ResultsPanel.ROW_MVP: "M", ResultsPanel.ROW_RECORD: "C", ResultsPanel.ROW_FOOTER: "Z"}
	# PT21-7: the cut lines must not come back.
	var banned: Array[String] = ["room", "Bail", "Fine", "Change", "Cashier", "SUBTOTAL", "lifted", "×", "{", "%",
		"BRANCH", "SERVED", "TILL", "THANK YOU", "dropped", "busts ·", "Reluctantly"]
	var built: Array = []
	for case: Array in cases:
		FamilyNames.clear_typed()
		FamilyNames.set_typed(&"team_a", case[0])
		FamilyNames.set_typed(&"team_b", case[1])
		var members: Dictionary = case[2]
		var stats: Dictionary = case[3]
		var rows: Array[Dictionary] = ResultsPanel.bill_rows(order, case[5], "06 DEC 2026  18:42", case[6], members,
			stats, case[4], weights, 42)
		built.append(rows)
		var kinds: String = "".join(PackedStringArray(rows.map(func(row: Dictionary) -> String:
			return str(letters.get(row[&"kind"], "?")))))
		var lines: PackedStringArray = printed.call(rows)
		var missing: Array[String] = []
		for want: String in case[8]:
			if not lines.has(want):
				missing.append(want)
		var stamp: String = ""
		var mvp: String = ""
		for row: Dictionary in rows:
			if row[&"kind"] == ResultsPanel.ROW_STAMP:
				stamp = str(row[&"label"])
			elif row[&"kind"] == ResultsPanel.ROW_MVP:
				mvp = ResultsPanel.row_text(row)
		var stray: Array[String] = []
		for line: String in lines:
			for word: String in banned:
				if line.contains(word):
					stray.append(line)
		_count(kinds == case[7] and missing.is_empty() and stamp == case[9] and mvp == case[10]
			and stray.is_empty() and (off_grid.call(rows) as Array).is_empty(),
			"bill %s v %s: kinds %s (want %s), missing %s, stamp %s, mvp %s, stray %s, off grid %s, lines:\n%s" % [
				case[0], case[1], kinds, case[7], missing, stamp, mvp.c_escape(), stray, off_grid.call(rows),
				"\n".join(lines)])
		# Every total adds up: TOTAL = the family's raid scores; the table = its members' counts.
		var raid_sum: Array[int] = [0, 0]
		for row: Dictionary in rows:
			if row[&"kind"] == ResultsPanel.ROW_RAID:
				raid_sum[0] += int(row[&"scores"][0])
				raid_sum[1] += int(row[&"scores"][1])
		var by_label: Dictionary = {}
		for row: Dictionary in rows:
			by_label[str(row[&"label"])] = row[&"values"]
		var sum := func(team: StringName, key: StringName) -> int:
			var total: int = 0
			for id: int in members[team]:
				total += int((stats.get(id, {}) as Dictionary).get(key, 0))
			return total
		var want_table: Array = [
			[sum.call(&"team_b", &"caught"), sum.call(&"team_a", &"caught")],
			[sum.call(&"team_a", &"rescues"), sum.call(&"team_b", &"rescues")],
			[int(sum.call(&"team_a", &"jail_ticks") / 30), int(sum.call(&"team_b", &"jail_ticks") / 30)],
		]
		var got_table: Array = [by_label.get("BUSTS", []), by_label.get("RESCUES", []), by_label.get("TIME IN JAIL", [])]
		_count(str(by_label.get("TOTAL BUNDLES", [])) == str(raid_sum)
			and str(by_label.get("TOTAL BUNDLES", [])) == str([MatchTally.total_banked(case[5], &"team_a"),
				MatchTally.total_banked(case[5], &"team_b")])
			and str(got_table) == str(want_table),
			"bill %s v %s does not add up: TOTAL %s, raids %s, table %s, members %s" % [case[0], case[1],
				by_label.get("TOTAL BUNDLES", []), raid_sum, got_table, want_table])
	FamilyNames.clear_typed()

	# The record pick. stats per player in seat order [jail s, dropped, getaway s],
	# tie draw, expected [kind, player index] or [] for none.
	var record_cases: Array[Array] = [
		["nothing happened", [[0.0, 0, 0.0], [0.0, 0, 0.0]], 0, []],
		["one dropped never counts", [[0.0, 1, 0.0]], 0, []],
		["20 s getaway ties 60 s in jail: draw 0", [[60.0, 0, 0.0], [0.0, 0, 20.0]], 0, [&"getaway", 1]],
		["20 s getaway ties 60 s in jail: draw 1", [[60.0, 0, 0.0], [0.0, 0, 20.0]], 1, [&"jail", 0]],
		["3 dropped beats 60 s in jail", [[60.0, 0, 0.0], [0.0, 3, 0.0]], 0, [&"dropped", 1]],
		["the quickest getaway, not the slowest", [[0.0, 0, 30.0], [0.0, 0, 12.0]], 0, [&"getaway", 1]],
		["the same stay in jail: first in seat order", [[45.0, 0, 0.0], [45.0, 0, 0.0]], 0, [&"jail", 0]],
	]
	for case: Array in record_cases:
		var players: Array = []
		var stats: Dictionary = {}
		for i: int in (case[1] as Array).size():
			var v: Array = case[1][i]
			players.append(10 + i)
			stats[10 + i] = stat.call(0, 0, v[0], 0, 0, v[1], v[2])
		var picked: Dictionary = ResultsPanel.pick_record(players, stats, case[2])
		var got: Array = [] if picked.is_empty() else [picked[&"kind"], int(picked[&"player"]) - 10]
		_count(str(got) == str(case[3]), "record, %s: expected %s, got %s" % [case[0], case[3], picked])
	for row: Array in [[{&"kind": &"getaway", &"value": 9.44}, "Fastest getaway · Mom · 9.4 s"],
			[{&"kind": &"jail", &"value": 75.9}, "Longest in jail · Mom · 1:15"],
			[{&"kind": &"dropped", &"value": 3.0}, "BUTTERFINGERS · Mom · dropped 3 bundles when busted"],
			[{&"kind": &"dropped", &"value": 1.0}, "BUTTERFINGERS · Mom · dropped 1 bundle when busted"]]:
		_count(ResultsPanel.record_text(row[0], "Mom") == row[1],
			"record text: expected %s, got %s" % [row[1], ResultsPanel.record_text(row[0], "Mom")])
	# PT19-8: Butterfingers. dropped per player in seat order, expected player index or -1.
	for row: Array in [[[0, 0], -1], [[0, 1], 1], [[2, 2], 0], [[1, 3, 2], 1], [[], -1]]:
		var players: Array = []
		var stats: Dictionary = {}
		for i: int in (row[0] as Array).size():
			players.append(20 + i)
			stats[20 + i] = stat.call(0, 0, 0.0, 0, 0, row[0][i])
		var picked: Dictionary = ResultsPanel.butterfingers(players, stats)
		var who: int = -1 if picked.is_empty() else int(picked[&"player"]) - 20
		_count(who == row[1] and (picked.is_empty() or picked[&"kind"] == ResultsPanel.RECORD_DROPPED),
			"butterfingers %s: expected %d, got %s" % [row[0], row[1], picked])

	# The timeline, for the first case's rows: 3 raid lines, FEUD TIME and 3 table
	# lines, the TOTAL, the stamp, the notes.
	var rows_one: Array[Dictionary] = built[0]
	var steps: Array[Dictionary] = ResultsPanel.print_steps(rows_one)
	var kinds: Array = steps.map(func(step: Dictionary) -> String: return "%s%d" % [step[&"kind"], step[&"index"]])
	var want: Array = ["paper0"]
	for i: int in 7:
		want.append("line%d" % i)
	want.append_array(["total0", "stamp0", "notes0", "done0"])
	_count(str(kinds) == str(want), "print steps: %s" % [kinds])
	var rising: bool = true
	for i: int in range(1, steps.size()):
		rising = rising and float(steps[i][&"at"]) > float(steps[i - 1][&"at"])
	_count(rising, "print step times do not rise: %s" % [steps.map(func(step: Dictionary) -> float: return step[&"at"])])
	var bells: Array = steps.filter(func(step: Dictionary) -> bool: return step[&"bell"]).map(
		func(step: Dictionary) -> String: return "%s%d" % [step[&"kind"], step[&"index"]])
	_count(str(bells) == str(["total0"]), "bells on %s" % [bells])
	# Whole print within 7 s: this case at full gaps, and a long feud (12 raids, gaps shrunk).
	var long_feud: Array = []
	for i: int in 12:
		long_feud.append(raid.call(1 + (i >> 1), &"", 3, 3))
	var worst: Array[Dictionary] = ResultsPanel.bill_rows(order, long_feud, "m", &"", {}, {})
	var gap: float = float(steps[2][&"at"]) - float(steps[1][&"at"])
	_count(ResultsPanel.finish_time(steps) <= 7.0 + 0.0001
		and ResultsPanel.finish_time(ResultsPanel.print_steps(worst)) <= 7.0 + 0.0001
		and is_equal_approx(gap, ResultsPanel.LINE_GAP_SECONDS),
		"print lengths: %.2f s, worst %.2f s, gap %.2f" % [ResultsPanel.finish_time(steps),
			ResultsPanel.finish_time(ResultsPanel.print_steps(worst)), gap])
	var end: float = ResultsPanel.finish_time(steps)
	var stamp_at: float = float(steps[9][&"at"])
	var second_at: float = float(steps[2][&"at"])
	var second_len: float = float(steps[2][&"length"])
	var start: Dictionary = ResultsPanel.state_at(0.0, steps)
	var none_lines: Array = []
	for i: int in 7:
		none_lines.append(-1.0)
	_count(start[&"paper"] == 0.0 and str(start[&"lines"]) == str(none_lines)
		and str(start[&"totals"]) == str([-1.0]) and start[&"stamp"] < 0.0 and start[&"notes"] == 0.0
		and not start[&"done"], "state at 0: %s" % [start])
	# Mid second line: the paper up, the first line done, the second counting, nothing after.
	var mid: Dictionary = ResultsPanel.state_at(second_at + second_len * 0.5, steps)
	var counting: int = ResultsPanel.shown(6, float(mid[&"lines"][1]))
	_count(mid[&"paper"] == 1.0 and mid[&"lines"][0] == 1.0 and counting > 0 and counting < 6
		and mid[&"lines"][2] < 0.0 and str(mid[&"totals"]) == str([-1.0]) and mid[&"stamp"] < 0.0
		and mid[&"notes"] == 0.0, "state mid line 2: %s (6 shows %d)" % [mid, counting])
	var before: Dictionary = ResultsPanel.state_at(stamp_at - 0.01, steps)
	var after: Dictionary = ResultsPanel.state_at(stamp_at + ResultsPanel.STAMP_SECONDS * 0.5, steps)
	_count(before[&"stamp"] < 0.0 and str(before[&"totals"]) == str([1.0]) and before[&"notes"] == 0.0
		and after[&"stamp"] > 0.0 and after[&"stamp"] < 1.0 and after[&"notes"] == 0.0,
		"around the stamp: before %s, after %s" % [before, after])
	var finished: Dictionary = ResultsPanel.state_at(end, steps)
	var all_lines: Array = []
	for i: int in 7:
		all_lines.append(1.0)
	_count(finished[&"done"] and finished[&"notes"] == 1.0 and finished[&"stamp"] == 1.0
		and str(finished[&"lines"]) == str(all_lines) and str(finished[&"totals"]) == str([1.0]),
		"state at the end: %s" % [finished])
	# Space at any moment lands on the finished state; past the end it stays put.
	var later: String = str(ResultsPanel.state_at(end + 5.0, steps))
	for elapsed: float in [0.0, second_at + 0.1, stamp_at + 0.05, end - 0.01]:
		var skipped: float = ResultsPanel.after_skip(elapsed, steps)
		_count(str(ResultsPanel.state_at(skipped, steps)) == later and skipped == end,
			"Space at %.2f s lands at %.2f: %s" % [elapsed, skipped, ResultsPanel.state_at(skipped, steps)])
	_count(ResultsPanel.after_skip(end + 3.0, steps) == end + 3.0, "Space after the end moved the time")
	# A rule or the table head shows with the line under it; the MVP and footer
	# with the notes; the buttons hide until the stamp has landed.
	var bill: Array[Dictionary] = built[2]
	var bill_steps: Array[Dictionary] = ResultsPanel.print_steps(bill)
	var bill_end: float = ResultsPanel.finish_time(bill_steps)
	var line1_at: float = float(bill_steps[2][&"at"])
	var rule_cases: Array = [
		# [time, expected alpha per row: shop, date, double, head, table x3, rule,
		#  total, double, stamp, mvp, rule, footer] (PT21-7)
		[line1_at, [1.0, 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]],
		[0.0, [1.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]],
		[bill_end, [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]],
	]
	for case: Array in rule_cases:
		var alphas: Array[float] = ResultsPanel.row_alphas(bill, ResultsPanel.state_at(case[0], bill_steps))
		_count(str(alphas) == str(case[1]), "row alphas at %.2f s: expected %s, got %s" % [case[0], case[1], alphas])
	var button_cases: Array = [
		[0.0, 0.0], [second_at + 0.1, 0.0], [stamp_at + ResultsPanel.STAMP_SECONDS * 0.5, 0.0], [end, 1.0],
		[ResultsPanel.after_skip(second_at + 0.1, steps), 1.0], [ResultsPanel.after_skip(0.0, steps), 1.0],
	]
	for case: Array in button_cases:
		var shown_a: float = ResultsPanel.button_alpha(ResultsPanel.state_at(case[0], steps))
		_count(shown_a == case[1], "buttons at %.2f s: expected alpha %s, got %s" % [case[0], case[1], shown_a])
	# Numbers counting up: a raid's both scores (PT20-3: on its printed line), a clock
	# cell m:ss, 0 before printing.
	var tie: Dictionary = {&"kind": ResultsPanel.ROW_RAID, &"label": "RAID 1", &"who": "DRAW", &"values": [4, 4]}
	var clock: Dictionary = {&"kind": ResultsPanel.ROW_TABLE, &"values": [75, 605], &"clock": true}
	var plain: Dictionary = {&"kind": ResultsPanel.ROW_TABLE, &"values": [5], &"clock": false}
	var texts: Array = [ResultsPanel.row_text(tie, 0.5).strip_edges(false, true), ResultsPanel.cell_text(clock, 0, 1.0),
		ResultsPanel.cell_text(clock, 1, 1.0), ResultsPanel.cell_text(clock, 0, -1.0), ResultsPanel.cell_text(plain, 0, 0.0),
		ResultsPanel.cell_text(plain, 0, 1.0), ResultsPanel.cell_text(plain, 1, 1.0)]
	_count(str(texts) == str(["RAID 1   DRAW" + " ".repeat(13) + "2-2", "1:15", "10:05", "0:00", "0", "5", ""]), "counting texts: %s" % [texts])
	_test_stamp_sync([[rows_one, steps], [bill, bill_steps]])

## PT21-8: the stamp's sound, its ink and the paper's shake fall on the same frame,
## the first frame at or after the stamp lands, at 30 and 60 FPS, stepping the clock
## (PT22-2: with the newspaper's drop, full size on that frame and full alpha a
## third of the way down; the newspaper's own sound)
## the way `_process` does (adding the frame time). The till bells keep their time,
## and after Space jumps past the land no stamp sound plays. 4 checks per case.
func _test_stamp_sync(timelines: Array) -> void:
	for timeline: Array in timelines:
		var rows: Array[Dictionary] = timeline[0]
		var steps: Array[Dictionary] = timeline[1]
		var stamp_row: int = -1
		for r: int in rows.size():
			if rows[r][&"kind"] == ResultsPanel.ROW_STAMP:
				stamp_row = r
		var land: float = -1.0
		var bells: Array[float] = []
		for step: Dictionary in steps:
			if step[&"kind"] == ResultsPanel.STEP_STAMP:
				land = float(step[&"at"]) + float(step[&"length"])
			elif bool(step[&"bell"]):
				bells.append(float(step[&"at"]))
		var end: float = ResultsPanel.finish_time(steps)
		for fps: float in [30.0, 60.0]:
			var frame: float = 1.0 / fps
			var t: float = 0.0
			var k: int = 0
			var stamp_frames: Array[int] = []
			var till_times: Array[float] = []
			var first_ink: int = -1
			var first_shake: int = -1
			var first_size: int = -1
			var first_full_t: float = -1.0
			var cue_t: float = -1.0
			var cue_before: float = -1.0
			var before_state: Dictionary = {}
			var prev_state: Dictionary = ResultsPanel.state_at(0.0, steps)
			while t < end + 0.5:
				var before: float = t
				t += frame
				k += 1
				var state: Dictionary = ResultsPanel.state_at(t, steps)
				for cue: StringName in ResultsPanel.cues_between(before, t, steps):
					if cue == ResultsPanel.STAMP_CUE:
						stamp_frames.append(k)
						cue_t = t
						cue_before = before
						before_state = prev_state
					else:
						till_times.append(t)
				if first_ink < 0 and bool(state[&"ink"]):
					first_ink = k
				if first_shake < 0 and float(state[&"shake"]) > 0.0 \
						and ResultsPanel.shake_offset(float(state[&"shake"])) != Vector2.ZERO:
					first_shake = k
				if first_size < 0 and float(state[&"stamp"]) == 1.0:
					first_size = k
				if first_full_t < 0.0 and ResultsPanel.row_alphas(rows, state)[stamp_row] == 1.0:
					first_full_t = t
				prev_state = state
			# PT22-2: as the newspaper's: one sound, on the frame it reaches full size
			# (the ink and the shake on the same frame), and fully visible a third of
			# the way down, so on the first frame at or after that (well before the land).
			var third: float = land - ResultsPanel.STAMP_SECONDS * 2.0 / 3.0
			_count(stamp_frames.size() == 1 and first_ink == stamp_frames[0] and first_shake == first_ink
				and first_size == first_ink and first_full_t >= third and first_full_t < third + frame + 0.0001,
				"%d FPS: stamp sound on frames %s, ink first on %d, shake on %d, full size on %d, full alpha at %.4f (a third down %.4f)"
				% [int(fps), stamp_frames, first_ink, first_shake, first_size, first_full_t, third])
			_count(cue_t >= land and cue_before < land and not bool(before_state.get(&"ink", true))
				and float(before_state.get(&"shake", 1.0)) == 0.0 and float(before_state.get(&"stamp", 1.0)) < 1.0
				and ResultsPanel.STAMP_SECONDS == FrontPage.STAMP_DROP
				and ResultsPanel.STAMP_FROM_SCALE == FrontPage.STAMP_FROM,
				"%d FPS: stamp lands at %.4f s, sound at %.4f (frame before %.4f, its state %s); drop %.2f s from %.1f (newspaper %.2f from %.1f)"
				% [int(fps), land, cue_t, cue_before, before_state, ResultsPanel.STAMP_SECONDS,
				ResultsPanel.STAMP_FROM_SCALE, FrontPage.STAMP_DROP, FrontPage.STAMP_FROM])
			var bells_ok: bool = till_times.size() == bells.size()
			for i: int in mini(till_times.size(), bells.size()):
				bells_ok = bells_ok and till_times[i] >= bells[i] and till_times[i] - frame < bells[i]
			var shaken: float = float(ResultsPanel.state_at(land + ResultsPanel.STAMP_SHAKE_SECONDS, steps)[&"shake"])
			_count(bells_ok and shaken == 0.0, "%d FPS: tills at %s for bells at %s; shake left %.2f after %.2f s"
				% [int(fps), till_times, bells, shaken, ResultsPanel.STAMP_SHAKE_SECONDS])
			var skipped: float = ResultsPanel.after_skip(land - frame * 0.5, steps)
			var next: Array[StringName] = ResultsPanel.cues_between(skipped, skipped + frame, steps)
			var done: Dictionary = ResultsPanel.state_at(skipped, steps)
			_count(next.is_empty() and bool(done[&"ink"]) and float(done[&"shake"]) == 0.0,
				"%d FPS: after Space, next frame cues %s, state %s" % [int(fps), next, done])

## PT7-2: the HUD's stance mark and the pause Rules page's first line. The mark
## shows only for a free, crouched body in a live raid; its words follow the
## rule, from words.cfg (the same lines the Rules page and Settings show).
func _test_stance_mark() -> void:
	print("=== Stance mark ===")
	var sneak: int = GameModeDef.CrouchRule.SNEAK
	var low: int = GameModeDef.CrouchRule.LOW_CATCH
	var live: SimWorld.MatchPhase = SimWorld.MatchPhase.PLAYING
	var countdown: SimWorld.MatchPhase = SimWorld.MatchPhase.COUNTDOWN
	var protected: String = Words.stance_mark(low)
	var crouched: String = Words.stance_mark(sneak)
	_count(protected == "CROUCHED · SAFE FROM STANDERS" and crouched == "CROUCHED",
		"shipped marks are %s / %s" % [protected, crouched])
	# name, phase, rule, body: "" none, "stand", "crouch", "jailed"; expected text
	var cases: Array[Array] = [
		["low, crouched, live", live, low, "crouch", protected],
		["sneak, crouched, live", live, sneak, "crouch", crouched],
		["low, standing", live, low, "stand", ""],
		["low, jailed", live, low, "jailed", ""],
		["low, no body", live, low, "", ""],
		["low, crouched in the lineup's countdown", countdown, low, "crouch", ""],
	]
	for case: Array in cases:
		var body: SimEntity = null
		if case[3] != "":
			body = SimEntity.new(1, SimEntity.Kind.ACTOR)
			body.stance = SimEntity.Stance.STANDING if case[3] == "stand" else SimEntity.Stance.CROUCHED
			body.is_captured = case[3] == "jailed"
		var got: String = MatchHud.stance_mark_text(case[1], case[2], body)
		_count(got == case[4], "mark %s: expected '%s', got '%s'" % [case[0], case[4], got])
	for rule: int in [sneak, low]:
		var line: String = PauseMenu.rule_line(rule)
		_count(line.contains(Words.crouch_rule_line(rule)) and line != Words.crouch_rule_line(rule),
			"rules line for %d: %s" % [rule, line])
	_count(Words.crouch_rule_line(low).begins_with("Low catch") and Words.crouch_rule_line(sneak).begins_with("Sneak"),
		"rule lines name their rule: %s / %s" % [Words.crouch_rule_line(sneak), Words.crouch_rule_line(low)])

## PT15-3: the match HUD is off from the first MATCH_END frame, through the end
## sequence and the receipt, and back once the rematch leaves MATCH_END. Rows in
## the order a feud ends and the next one starts: name, phase, sequence running,
## receipt up, expected hidden.
func _test_hud_after_match() -> void:
	print("=== HUD after the match ===")
	var p: Dictionary = {
		&"wait": SimWorld.MatchPhase.WAITING, &"count": SimWorld.MatchPhase.COUNTDOWN,
		&"play": SimWorld.MatchPhase.PLAYING, &"round": SimWorld.MatchPhase.ROUND_END,
		&"end": SimWorld.MatchPhase.MATCH_END,
	}
	var cases: Array[Array] = [
		["raid live", p[&"play"], false, false, false],
		["between raids", p[&"round"], false, false, false],
		["first MATCH_END frame, before the sequence", p[&"end"], false, false, true],
		["end sequence running", p[&"end"], true, false, true],
		["between the sequence and the receipt", p[&"end"], false, false, true],
		["receipt up", p[&"end"], false, true, true],
		["rematch frame, receipt still up", p[&"count"], false, true, true],
		["rematch countdown / lineup", p[&"count"], false, false, false],
		["rematch waiting", p[&"wait"], false, false, false],
		["next feud live", p[&"play"], false, false, false],
		["debug --end-after sequence while the raid plays", p[&"play"], true, false, true],
	]
	for case: Array in cases:
		var got: bool = MatchHudDriver.hud_hidden_after_match(case[1], case[2], case[3])
		_count(got == case[4], "hud after match, %s: expected hidden %s, got %s" % [case[0], case[4], got])

## PT15-7: a jailed player's watch. `next_watch` cycles own -> free teammates by
## entity id -> own; `watch_target` drops back to own when I am freed or the one
## watched is jailed, an enemy or gone. Rows: name, team size, my slot, jailed
## family-A slots (mine included or not), current (-1 own, -2 an enemy, else a
## family-A slot), use next_watch (else watch_target), expected (-1 own, else slot).
func _test_jail_watch() -> void:
	print("=== Jail watch ===")
	var cases: Array[Array] = [
		["3v3 own -> first free", 3, 0, [0], -1, true, 1],
		["3v3 first -> second", 3, 0, [0], 1, true, 2],
		["3v3 last -> own", 3, 0, [0], 2, true, -1],
		["3v3 one teammate jailed: own -> the free one", 3, 0, [0, 1], -1, true, 2],
		["3v3 one teammate jailed: it -> own", 3, 0, [0, 1], 2, true, -1],
		["3v3 all teammates jailed: own", 3, 0, [0, 1, 2], -1, true, -1],
		["3v3 me free: a press stays own", 3, 0, [], -1, true, -1],
		["4v4 middle slot: own -> slot 0", 4, 2, [2], -1, true, 0],
		["4v4 slot 1 -> slot 3 (skips me)", 4, 2, [2], 1, true, 3],
		["4v4 slot 3 -> own", 4, 2, [2], 3, true, -1],
		["watched one jailed: a press starts again", 4, 2, [2, 1], 1, true, 0],
		["no press: watching a free teammate holds", 3, 0, [0], 2, false, 2],
		["no press: me freed -> own", 3, 0, [], 1, false, -1],
		["no press: watched one jailed -> own", 3, 0, [0, 1], 1, false, -1],
		["no press: an enemy -> own", 3, 0, [0], -2, false, -1],
	]
	for row: Array in cases:
		var world: SimWorld = SimWorld.new(1)
		var mine: Array[SimEntity] = []
		var rivals: Array[SimEntity] = []
		for slot: int in row[1]:
			mine.append(_actor(world, &"team_a", slot))
		for slot: int in row[1]:
			rivals.append(_actor(world, &"team_b", slot))
		for slot: int in row[3]:
			_jail(mine[slot], 20.0)
		var me: int = mine[row[2]].id
		var current: int = me if row[4] == -1 else (rivals[0].id if row[4] == -2 else mine[row[4]].id)
		var got: int = MatchHudDriver.next_watch(world, me, current) if row[5] \
			else MatchHudDriver.watch_target(world, me, current)
		var expected: int = me if row[6] == -1 else mine[row[6]].id
		_count(got == expected, "jail watch, %s: expected %d, got %d" % [row[0], expected, got])

## PT15-7: "Help is coming". Me jailed at the origin; each body is looked at at
## 0 s (first x) and 0.1 s (second x), then again where it stands until the
## query time. Rows: name, me jailed, bodies [team, slot, first x, second x],
## query time, expected body index (-1 none). Flat distance, 1500 range, 10 band,
## held 0.5 s after the last step closer.
func _test_jail_help() -> void:
	print("=== Help is coming ===")
	var cases: Array[Array] = [
		["approaching to 1499", true, [[&"team_a", 1, 1600.0, 1499.0]], 0.1, 0],
		["approaching to 1501", true, [[&"team_a", 1, 1700.0, 1501.0]], 0.1, -1],
		["leaving", true, [[&"team_a", 1, 1000.0, 1100.0]], 0.1, -1],
		["standing", true, [[&"team_a", 1, 1000.0, 1000.0]], 0.1, -1],
		["jitter inside the band", true, [[&"team_a", 1, 1000.0, 995.0]], 0.1, -1],
		["nearest of two approaching", true,
			[[&"team_a", 1, 1400.0, 1300.0], [&"team_a", 2, 900.0, 800.0]], 0.1, 1],
		["the nearer leaves, the farther comes", true,
			[[&"team_a", 1, 900.0, 950.0], [&"team_a", 2, 1400.0, 1300.0]], 0.1, 1],
		["a bot's seat counts by distance alone", true, [[&"team_a", 3, 1200.0, 1100.0]], 0.1, 0],
		["an enemy approaching", true, [[&"team_b", 0, 1000.0, 800.0]], 0.1, -1],
		["held 0.45 s after the last step", true, [[&"team_a", 1, 1000.0, 900.0]], 0.55, 0],
		["gone 0.55 s after the last step", true, [[&"team_a", 1, 1000.0, 900.0]], 0.65, -1],
		["me free", false, [[&"team_a", 1, 1000.0, 800.0]], 0.1, -1],
	]
	for row: Array in cases:
		var world: SimWorld = SimWorld.new(1)
		var me: SimEntity = _actor(world, &"team_a", 0)
		if row[1]:
			_jail(me, 20.0)
		var bodies: Array[SimEntity] = []
		for spec: Array in row[2]:
			var body: SimEntity = _actor(world, spec[0], spec[1])
			body.position = Vector3(spec[2], 0.0, 0.0)
			bodies.append(body)
		var track: Dictionary[int, Vector2] = MatchHudDriver.help_track(world, me.id, {} as Dictionary[int, Vector2], 0.0)
		for i: int in bodies.size():
			bodies[i].position = Vector3(row[2][i][3], 0.0, 0.0)
		track = MatchHudDriver.help_track(world, me.id, track, 0.1)
		if row[3] > 0.1:
			track = MatchHudDriver.help_track(world, me.id, track, row[3])
		var got: int = MatchHudDriver.help_coming(world, me.id, track, row[3])
		var expected: int = SimEntity.NO_ENTITY if row[4] == -1 else bodies[row[4]].id
		_count(got == expected, "help coming, %s: expected %d, got %d" % [row[0], expected, got])

## PT9-2: the drawn body's nudge off walls (`ContactShadows.wall_nudge`). The
## sim sphere is 20, the drawn figure 30 wide at the chest, so the push is what
## the chest probe is missing in each axis direction, capped at 10 per axis.
## Each row: name, wall boxes as [side, free distance from the chest], expected
## push. Sides: "+x" "-x" "+z" "-z". Walls are 40 thick, 300 tall, 400 long.
func _test_wall_nudge() -> void:
	print("=== Wall nudge ===")
	var chest: Vector3 = Vector3(0.0, 110.0, 0.0)
	var cases: Array[Array] = [
		["open floor", [], Vector3.ZERO],
		["+x wall at 25", [["+x", 25.0]], Vector3(-5, 0, 0)],
		["-x wall at 25", [["-x", 25.0]], Vector3(5, 0, 0)],
		["+z wall at 25", [["+z", 25.0]], Vector3(0, 0, -5)],
		["-z wall at 25", [["-z", 25.0]], Vector3(0, 0, 5)],
		["flush (sim radius)", [["+x", 20.0]], Vector3(-10, 0, 0)],
		["closer than the cap", [["-z", 12.0]], Vector3(0, 0, 10)],
		["wall beyond reach", [["+x", 35.0]], Vector3.ZERO],
		["corner", [["+x", 22.0], ["+z", 22.0]], Vector3(-8, 0, -8)],
		["narrow gap cancels", [["+x", 22.0], ["-x", 22.0]], Vector3.ZERO],
	]
	for case: Array in cases:
		var collision: WorldCollisionDef = WorldCollisionDef.new()
		var boxes: Array[AABB] = []
		for wall: Array in case[1]:
			var gap: float = wall[1]
			match String(wall[0]):
				"+x": boxes.append(AABB(Vector3(gap, 0, -200), Vector3(40, 300, 400)))
				"-x": boxes.append(AABB(Vector3(-gap - 40.0, 0, -200), Vector3(40, 300, 400)))
				"+z": boxes.append(AABB(Vector3(-200, 0, gap), Vector3(400, 300, 40)))
				"-z": boxes.append(AABB(Vector3(-200, 0, -gap - 40.0), Vector3(400, 300, 40)))
		collision.blockers = boxes
		var got: Vector3 = ContactShadows.wall_nudge(collision, chest, 20.0, 30.0)
		_count(got.distance_to(case[2]) < 0.25,
			"wall nudge %s: expected %s, got %s" % [case[0], case[2], got])
	_count(ContactShadows.wall_nudge(null, chest, 20.0, 30.0) == Vector3.ZERO
		and ContactShadows.wall_nudge(WorldCollisionDef.new(), chest, 20.0, 20.0) == Vector3.ZERO,
		"wall nudge: no collision, or clearance = radius, gives zero")

## PT8-5: the top-left hint. With F1 off it is empty in every role except a
## guest still connecting; with F1 on it is always empty (the debug HUD carries
## the network line). No F1-off case may show debug words.
func _test_hint_text() -> void:
	print("=== Hint line ===")
	var connecting: String = "CONNECTING to the host"
	var local: MatchLink.Role = MatchLink.Role.LOCAL
	var host: MatchLink.Role = MatchLink.Role.HOST
	var guest: MatchLink.Role = MatchLink.Role.GUEST
	# name, debug on, role, link ready, network line given, expected
	var cases: Array[Array] = [
		["F1 off, local", false, local, true, "LOCAL   one machine, no network", ""],
		["F1 off, host", false, host, true, "HOSTING   code 05ZG-0001-W5FG   1 connected   tick 900", ""],
		["F1 off, host before ready", false, host, false, "HOSTING   code 05ZG-0001-W5FG   0 connected   tick 0", ""],
		["F1 off, guest ready", false, guest, true, "JOINED   confirmed 880   predicting +4   remote -6 ticks", ""],
		["F1 off, guest connecting (PT16-4: the card says it)", false, guest, false, connecting, ""],
		["F1 on, local", true, local, true, "LOCAL   one machine, no network", ""],
		["F1 on, host", true, host, true, "HOSTING   code 05ZG-0001-W5FG   1 connected   tick 900", ""],
		["F1 on, guest ready", true, guest, true, "JOINED   confirmed 880   predicting +4   remote -6 ticks", ""],
		["F1 on, guest connecting", true, guest, false, connecting, ""],
	]
	for case: Array in cases:
		var got: String = MatchStatus.hint_text(case[1], case[2], case[3], case[4])
		_count(got == case[5], "hint %s: expected '%s', got '%s'" % [case[0], case[5], got])
		if not case[1]:
			_count(not got.contains("tick") and not got.contains("HOSTING") and not got.contains("[F1]"),
				"hint %s shows debug words: '%s'" % [case[0], got])

## PT9-4 / PT18-5: every member taunts in the lineup. Raid 1 (staged): both
## families part-way through a taunt during the wide shot, only the own family
## during its close shot; a later raid's single shot: the own family. Within a
## family the members start at different times. PT18-5: at 2v2, 3v3 and 4v4,
## whichever family is the local one, sampled every 0.05 s over raid 1's lineup,
## no two neighbours in a row share a taunt, nor two members facing each other
## across the fence in the wide shot; every taunt shows at 4v4; every taunt is a
## shipped clip TAUNT_TIME long.
func _test_lineup_gestures() -> void:
	print("=== Lineup taunts ===")
	var mode: GameModeDef = load("res://content/modes/house_4v4.tres") as GameModeDef
	var wide: float = mode.lineup_wide_seconds
	# name, staged, lineup length
	var shots: Array[Array] = [["raid 1", true, mode.first_pre_round_seconds],
		["later raid", false, mode.pre_round_seconds]]
	for shot: Array in shots:
		var staged: bool = shot[1]
		var length: float = shot[2]
		for own: bool in [true, false]:
			var family: String = "%s %s" % [shot[0], "own" if own else "other"]
			var starts_wide: Array[float] = []
			var starts_close: Array[float] = []
			for slot: int in 4:
				var moved_wide: bool = false
				var moved_close: bool = false
				var start_wide: float = -1.0
				var start_close: float = -1.0
				var steps: int = int(round(length / 0.05))
				for i: int in steps + 1:
					var t: float = 0.05 * float(i)
					var taunt: Dictionary = FamilyLineup.taunt_at(slot, own,
						FamilyLineup.gesture_into(own, t, wide, staged))
					var moving: bool = taunt["kind"] != &"" and float(taunt["progress"]) > 0.0
					var in_wide: bool = staged and t < wide
					if in_wide and moving:
						moved_wide = true
						if start_wide < 0.0:
							start_wide = t
					elif not in_wide and moving:
						moved_close = true
						if start_close < 0.0:
							start_close = t
				starts_wide.append(start_wide)
				starts_close.append(start_close)
				if staged:
					_count(moved_wide, "taunt %s slot %d: never moves in the wide shot" % [family, slot])
				_count(moved_close == own, "taunt %s slot %d: moves in its close shot %s, expected %s" % [
					family, slot, moved_close, own])
			for starts: Array[float] in [starts_wide, starts_close]:
				if starts.has(-1.0):
					continue
				var distinct: Dictionary = {}
				for start: float in starts:
					distinct[snappedf(start, 0.01)] = true
				_count(distinct.size() == starts.size(), "taunt %s: members start together %s" % [
					family, starts])
	# The cycle rule (FamilyLineup.taunt_at) as GameMain plays it: the local family
	# (`own_first`: the level's first family or the second) on its own clock, the
	# other OTHER_LAG behind in the wide shot and off screen in the close shot.
	# Rows face each other, so own slot s stands opposite other slot size-1-s.
	var seen_at_4: Dictionary = {}
	for size: int in [2, 3, 4]:
		for own_first: bool in [true, false]:
			var bad: String = ""
			var steps: int = int(round(mode.first_pre_round_seconds / 0.05))
			for i: int in steps + 1:
				var t: float = 0.05 * float(i)
				var kinds: Dictionary = {}
				for own: bool in [true, false]:
					var row: Array[StringName] = []
					for slot: int in size:
						var into: float = FamilyLineup.gesture_into(own, t, wide, true)
						var kind: StringName = FamilyLineup.taunt_at(slot, own == own_first, into)["kind"]
						row.append(kind)
						if size == 4 and kind != &"":
							seen_at_4[kind] = true
					kinds[own] = row
					for slot: int in size - 1:
						if row[slot] != &"" and row[slot] == row[slot + 1] and bad == "":
							bad = "%s slots %d and %d both %s at %.2f s" % ["own" if own else "other", slot,
								slot + 1, row[slot], t]
				for slot: int in size:
					var mine: StringName = (kinds[true] as Array[StringName])[slot]
					var facing: StringName = (kinds[false] as Array[StringName])[size - 1 - slot]
					if mine != &"" and mine == facing and bad == "":
						bad = "own slot %d and the other's slot %d face each other, both %s at %.2f s" % [
							slot, size - 1 - slot, mine, t]
			_count(bad == "", "taunts at %dv%d (own family %s): %s" % [size, size,
				"first" if own_first else "second", bad])
	var missing: Array[StringName] = []
	for kind: StringName in FamilyLineup.TAUNTS:
		if not seen_at_4.has(kind):
			missing.append(kind)
	_count(missing.is_empty(), "taunts at 4v4: never shown %s" % [missing])
	var library: AnimationLibrary = load("res://art/characters/figure_anims.res") as AnimationLibrary
	var wrong: Array[String] = []
	for kind: StringName in FamilyLineup.TAUNTS:
		var clip: Animation = library.get_animation(kind) if library != null and library.has_animation(kind) else null
		if clip == null or absf(clip.length - FamilyLineup.TAUNT_TIME) > 0.01 or clip.loop_mode != Animation.LOOP_NONE:
			wrong.append(String(kind))
	_count(wrong.is_empty() and FamilyLineup.TAUNT_TIME < FamilyLineup.TAUNT_CYCLE,
		"taunt clips missing / not TAUNT_TIME long / looping: %s" % [wrong])

## PT11-4: every end-sequence role plays a shipped clip that loops and moves;
## the four winners' clips all differ; exactly one loser cries.
func _test_end_clips() -> void:
	print("=== End-sequence clips ===")
	var library: AnimationLibrary = load("res://art/characters/figure_anims.res") as AnimationLibrary
	_count(library != null, "end clips: figure_anims.res missing")
	if library == null:
		return
	for roles: Array[StringName] in [EndSet.SQUALOR_ROLES, EndSet.LUXURY_ROLES]:
		for role: StringName in roles:
			var clip: StringName = EndSet.clip_for(role)
			var made: Animation = library.get_animation(clip) if library.has_animation(clip) else null
			_count(made != null, "end clips: %s plays %s, not in the library" % [role, clip])
			if made == null:
				continue
			_count(made.loop_mode != Animation.LOOP_NONE, "end clips: %s (%s) does not loop" % [role, clip])
			var moves: bool = false
			for track: int in made.get_track_count():
				if made.track_get_type(track) != Animation.TYPE_ROTATION_3D:
					continue
				var first: Quaternion = made.track_get_key_value(track, 0)
				for key: int in range(1, made.track_get_key_count(track)):
					if not (made.track_get_key_value(track, key) as Quaternion).is_equal_approx(first):
						moves = true
						break
				if moves:
					break
			_count(moves, "end clips: %s (%s) is still" % [role, clip])
	var winners: Dictionary = {}
	for role: StringName in EndSet.LUXURY_ROLES:
		winners[EndSet.clip_for(role)] = true
	_count(winners.size() == EndSet.LUXURY_ROLES.size(), "end clips: winners share a clip %s" % [winners.keys()])
	var criers: int = 0
	for role: StringName in EndSet.SQUALOR_ROLES:
		criers += 1 if EndSet.clip_for(role) == &"noodle_sob" else 0
	_count(criers == 1, "end clips: %d losers cry, expected 1" % criers)
	_count(EndSet.clip_for(EndSet.SQUALOR_ROLES[0]) == &"noodle_sob", "end clips: slot 0 (every size) does not cry")
	# PT13-5: the run, dive and lap play other library clips on the way
	# (`clip_at`); every one of them is shipped too.
	for roles: Array[StringName] in [EndSet.SQUALOR_ROLES, EndSet.LUXURY_ROLES]:
		for role: StringName in roles:
			for at: float in [0.0, 0.5, 1.0, 1.5, 3.0, 5.0]:
				var clip: StringName = EndSet.clip_at(role, at, 180.0)["clip"]
				_count(library.has_animation(clip), "end clips: %s at %.1f s plays %s, not in the library" % [
					role, at, clip])
	# PT12-2 / PT13-5: every role's clip row in the builder is a library clip
	# played as authored, its arms ONE held pose or held poses keyed in time
	# ([[seconds, pose], ...], eased between): never a {cycle} or a sine.
	var tool: GDScript = load("res://tools/build_figure_anims.gd") as GDScript
	_count(tool != null, "end clips: build_figure_anims.gd missing")
	if tool == null:
		return
	var rows: Array = tool.get_script_constant_map().get("CLIPS", [])
	for roles: Array[StringName] in [EndSet.SQUALOR_ROLES, EndSet.LUXURY_ROLES]:
		for role: StringName in roles:
			var clip: String = String(EndSet.clip_for(role))
			var row: Dictionary = {}
			for each: Dictionary in rows:
				if String(each.get("name", "")) == clip:
					row = each
			_count(not row.is_empty(), "end clips: no builder row for %s" % clip)
			var arms: Variant = row.get("arms", "")
			var held: bool = arms is String
			if arms is Array:
				held = not (arms as Array).is_empty()
				for key: Variant in arms:
					held = held and key is Array and (key as Array).size() == 2 and (key as Array)[1] is String
			_count(held and not row.has("cycle"), "end clips: %s (%s) moves its arms by code: %s" % [
				role, clip, arms])

## PT12-2: nothing in the end sets clips. Every family spot (at the drawn
## body's half width) and every role's seat / tub stays outside every prop it
## does not use (and the street's hydrant and mailbox, the noodle cups); every
## cash pile and every rain landing point is outside the pool and its coping;
## the cash on the spare armchair lies on its seat. The camera's two shots are
## straight push-ins (only the distance changes, never growing).
func _test_end_set_clearance() -> void:
	print("=== End-set clearance ===")
	var street: Array[Vector2] = [EndSet.SQUALOR_HYDRANT, EndSet.SQUALOR_MAILBOX]
	const STREET_RADIUS: float = 14.0
	const CUP_RADIUS: float = 6.0
	for kind: EndSet.Kind in [EndSet.Kind.SQUALOR, EndSet.Kind.LUXURY]:
		var label: String = "squalor" if kind == EndSet.Kind.SQUALOR else "luxury"
		var spots: Array[Vector2] = EndSet.SQUALOR_SPOTS if kind == EndSet.Kind.SQUALOR else EndSet.LUXURY_SPOTS
		# Below 4v4 the SOLD post stands too (PT14-3).
		var things: Array[Dictionary] = EndSet.footprints(kind, EndSet.BUNDLE_SIZE, 3)
		_count(things.size() >= 3, "%s: only %d footprints" % [label, things.size()])
		for height: float in [EndSet.RAIN_ROLE_HEIGHT, 145.0]:
			var seats: Array[Dictionary] = EndSet.role_footprints(kind, height)
			for slot: int in spots.size():
				var spot: Vector2 = spots[slot]
				for box: Dictionary in things:
					if _end_uses(kind, slot, box["name"]):
						continue
					var gap: float = EndSet.outside_by(box, spot)
					_count(gap >= EndSet.FIGURE_RADIUS, "%s slot %d (%d cm): %.0f into %s" % [
						label, slot, int(height), EndSet.FIGURE_RADIUS - gap, box["name"]])
				for seat: Dictionary in seats:
					if int(seat["slot"]) == slot:
						continue
					var gap: float = EndSet.outside_by(seat, spot)
					_count(gap >= EndSet.FIGURE_RADIUS, "%s slot %d (%d cm): %.0f into slot %d's %s" % [
						label, slot, int(height), EndSet.FIGURE_RADIUS - gap, seat["slot"], seat["name"]])
			for seat: Dictionary in seats:
				for box: Dictionary in things:
					_count(not _footprints_overlap(seat, box), "%s (%d cm): slot %d's %s overlaps %s" % [
						label, int(height), seat["slot"], seat["name"], box["name"]])
				for other: Dictionary in seats:
					if int(other["slot"]) > int(seat["slot"]):
						_count(not _footprints_overlap(seat, other), "%s (%d cm): slot %d's and %d's seats overlap" % [
							label, int(height), seat["slot"], other["slot"]])
				if kind == EndSet.Kind.SQUALOR:
					for point: Vector2 in street:
						_count(EndSet.outside_by(seat, point) >= STREET_RADIUS, "squalor (%d cm): slot %d's %s on the street furniture at %s" % [
							int(height), seat["slot"], seat["name"], point])
		if kind == EndSet.Kind.SQUALOR:
			for slot: int in spots.size():
				for point: Vector2 in street:
					_count(spots[slot].distance_to(point) >= EndSet.FIGURE_RADIUS + STREET_RADIUS,
						"squalor slot %d stands on the street furniture at %s" % [slot, point])
				for cup: Vector2 in EndSet.CUPS:
					_count(spots[slot].distance_to(cup) >= EndSet.FIGURE_RADIUS + CUP_RADIUS,
						"squalor slot %d stands on the noodle cup at %s" % [slot, cup])
			for box: Dictionary in things:
				for point: Vector2 in street:
					_count(EndSet.outside_by(box, point) >= STREET_RADIUS, "squalor: %s on the street furniture at %s" % [
						box["name"], point])
				for cup: Vector2 in EndSet.CUPS:
					_count(EndSet.outside_by(box, cup) >= CUP_RADIUS, "squalor: noodle cup at %s inside %s" % [cup, box["name"]])
	# The cash: piles off the pool, the seat pile on its seat.
	var luxury: Array[Dictionary] = EndSet.footprints(EndSet.Kind.LUXURY)
	var pool: Dictionary = {}
	var chair: Dictionary = {}
	for box: Dictionary in luxury:
		if box["name"] == "pool":
			pool = box
		elif box["name"] == "spare_chair":
			chair = box
	_count(not pool.is_empty() and not chair.is_empty(), "luxury: no pool or spare chair footprint")
	if pool.is_empty() or chair.is_empty():
		return
	var lawn_piles: int = 0
	for box: Dictionary in luxury:
		if box["name"] != "pile" and box["name"] != "bed":
			continue
		_count(not _footprints_overlap(box, pool), "luxury: a cash pile at %s reaches the pool" % [box["centre"]])
		if float(box["bottom"]) > 1.0:
			# On the spare armchair: inside its footprint, its bottom on the seat.
			var seat_top: float = float(chair["bottom"]) + (float(chair["top"]) - float(chair["bottom"])) * EndSet.CHAIR_SEAT_SHARE
			_count(absf(float(box["bottom"]) - seat_top) < 0.5, "luxury: the seat pile's bottom %.1f, seat top %.1f" % [
				box["bottom"], seat_top])
			for corner: Vector2 in _footprint_corners(box):
				_count(EndSet.outside_by(chair, corner) <= 0.0, "luxury: the seat pile hangs off the chair at %s" % [corner])
		else:
			lawn_piles += 1
			_count(absf(float(box["bottom"])) < 0.01, "luxury: a lawn pile's bottom at %.1f" % box["bottom"])
	_count(lawn_piles == 2, "luxury: %d piles on the lawn, expected 2" % lawn_piles)
	# PT17-5: the family photo's row: every winner's spot FIGURE_RADIUS clear of
	# every prop, pile and the pool, two radii from the next, all facing the camera.
	var photo_bad: String = ""
	for slot: int in EndSet.PHOTO_SPOTS.size():
		var pose: Transform3D = EndSet.photo_pose(slot)
		var spot: Vector2 = Vector2(pose.origin.x, pose.origin.z)
		if pose.basis.z.dot(Vector3.BACK) < 0.99 and photo_bad == "":
			photo_bad = "slot %d faces %s" % [slot, pose.basis.z]
		for box: Dictionary in luxury:
			if EndSet.outside_by(box, spot) < EndSet.FIGURE_RADIUS and photo_bad == "":
				photo_bad = "slot %d in %s" % [slot, box["name"]]
		for other: int in range(slot + 1, EndSet.PHOTO_SPOTS.size()):
			if EndSet.PHOTO_SPOTS[other].distance_to(EndSet.PHOTO_SPOTS[slot]) < EndSet.FIGURE_RADIUS * 2.0 and photo_bad == "":
				photo_bad = "slots %d and %d touch" % [slot, other]
	_count(photo_bad == "", "luxury photo row: %s" % photo_bad)
	# PT15-15: the camera: in each shot a slow push-in on a fixed look point (the
	# eye only nears it), a hard cut between shots, held still on the page.
	var before: Dictionary = EndSequence.push_in(0.0)
	var step: float = 0.125
	var at: float = step
	while at <= EndSequence.LENGTH + 0.001:
		var now: Dictionary = EndSequence.push_in(at)
		if int(now["shot"]) == int(before["shot"]):
			var near_before: float = (before["eye"] as Vector3).distance_to(before["look"])
			var near_now: float = (now["eye"] as Vector3).distance_to(now["look"])
			_count(near_now <= near_before + 0.001 and now["look"] == before["look"]
				and (now["eye"] as Vector3).distance_to(before["eye"]) < 15.0,
				"camera at %.2f s: not a slow push-in (%s -> %s)" % [at, before, now])
		else:
			_count((now["eye"] as Vector3).distance_to(before["eye"]) > 20.0 or int(now["shot"]) == EndSequence.PAGE,
				"camera at %.2f s: shot %d -> %d is not a cut" % [at, before["shot"], now["shot"]])
		before = now
		at += step
	for row: Dictionary in EndSequence.SHOTS:
		var push: float = (row["eye"] as Vector3).distance_to(row["eye_to"])
		_count(push >= 10.0 and push <= 80.0, "camera shot %s pushes in %.0f" % [row["name"], push])

## PT13-5 / PT17-5: the one prop a role's body is meant to be on or in: the
## winners' dad on his bed pile. (PT19-6: the daughter's cash throne replaced the
## gold tub; it is her role's seat, `role_footprints`, not a set prop.)
func _end_uses(kind: EndSet.Kind, slot: int, thing: String) -> bool:
	if kind != EndSet.Kind.LUXURY:
		return false
	return slot == 0 and thing == "bed"

## PT13-5: the moving bodies never clip. Every role's path (`EndSet.pose_at`)
## sampled at 30 points over its scene, at 180 and 145 cm, at 2v2 / 3v3 / 4v4:
## each body stays FIGURE_RADIUS outside every prop (but the one it is on:
## `_end_uses`) and every other role's seat; two bodies at the same time stay
## two radii apart (PT15-15: the roles each size plays, `roles_for`). The mom's lap
## stays out of the pool, and the bundles in flight are thrown by the slots
## there (none by a missing one), in the scene, ending in the water or clear.
func _test_end_paths() -> void:
	print("=== End-sequence paths ===")
	const SAMPLES: int = 30
	for kind: EndSet.Kind in [EndSet.Kind.SQUALOR, EndSet.Kind.LUXURY]:
		var label: String = "squalor" if kind == EndSet.Kind.SQUALOR else "luxury"
		var roles: Array[StringName] = EndSet.SQUALOR_ROLES if kind == EndSet.Kind.SQUALOR else EndSet.LUXURY_ROLES
		var scene: float = EndSequence.WIN_AT if kind == EndSet.Kind.SQUALOR else EndSet.WIN_SCENE
		for height: float in [180.0, 145.0]:
			var seats: Array[Dictionary] = EndSet.role_footprints(kind, height)
			for slots: int in [2, 3, 4]:
				# PT15-15: role indices played at this size (2v2: the mom takes the
				# elder child's gag).
				var playing: Array[int] = EndSet.roles_for(slots)
				var things: Array[Dictionary] = EndSet.footprints(kind, EndSet.BUNDLE_SIZE, slots)
				var worst: String = ""
				for n: int in SAMPLES:
					var t: float = scene * n / float(SAMPLES - 1)
					var bodies: Array[Vector2] = []
					for role: int in playing:
						var at: Vector3 = EndSet.pose_at(roles[role], EndSet.role_time(roles[role], t), height).origin
						bodies.append(Vector2(at.x, at.z))
					for i: int in playing.size():
						var role: int = playing[i]
						var body: Vector2 = bodies[i]
						for box: Dictionary in things:
							if _end_uses(kind, role, box["name"]):
								continue
							var gap: float = EndSet.outside_by(box, body)
							if gap < EndSet.FIGURE_RADIUS and worst == "":
								worst = "role %d at %.2f s %.0f into %s" % [role, t, EndSet.FIGURE_RADIUS - gap, box["name"]]
						for seat: Dictionary in seats:
							if int(seat["slot"]) == role or not playing.has(int(seat["slot"])):
								continue
							var gap: float = EndSet.outside_by(seat, body)
							if gap < EndSet.FIGURE_RADIUS and worst == "":
								worst = "role %d at %.2f s %.0f into role %d's %s" % [role, t,
									EndSet.FIGURE_RADIUS - gap, seat["slot"], seat["name"]]
						for other: int in range(i + 1, playing.size()):
							var apart: float = body.distance_to(bodies[other])
							if apart < EndSet.FIGURE_RADIUS * 2.0 and worst == "":
								worst = "roles %d and %d at %.2f s only %.0f apart" % [role, playing[other], t, apart]
				_count(worst == "", "%s paths (%d cm, %dv%d): %s" % [label, int(height), slots, slots, worst])
	# PT15-15: who plays what at each size.
	for row: Array in [[1, [0]], [2, [0, 1]], [3, [0, 1, 2]], [4, [0, 1, 2, 3]]]:
		_count(EndSet.roles_for(row[0]) == row[1], "roles for %d: %s" % [row[0], EndSet.roles_for(row[0])])
	_test_end_bodies()
	# PT18-4: what flies, per family size: only the single notes the winners'
	# son flicks off his bundle (slot 3, 4v4), every one thrown in the scene and
	# staying where it lands, flat, once it has landed. PT19-6: they land in a
	# pile round his feet (RAIN_FEET_CLEAR from them, within the pile's reach), on the lawn (not
	# in the pool, not on a prop, pile or seat), each lying on the lawn or on
	# the notes under it, never more than one step over the highest it overlaps.
	var expect: Dictionary = {2: [], 3: [], 4: ["rain"]}
	var keep: Array[Dictionary] = EndSet.footprints(EndSet.Kind.LUXURY)
	keep.append_array(EndSet.role_footprints(EndSet.Kind.LUXURY, EndSet.SLOT_HEIGHTS[2]))
	var son: Transform3D = EndSet.pose_at(&"make_rain", 0.0, EndSet.role_height(3))
	var feet: Vector2 = Vector2(son.origin.x, son.origin.z)
	var reach: float = Vector2(EndSet.RAIN_PILE_SIDE, EndSet.RAIN_PILE_AHEAD).length() + EndSet.RAIN_PILE_RADIUS + 0.01
	for slots: int in [2, 3, 4]:
		var seen: Dictionary = {}
		var bad: String = ""
		for plan: Dictionary in EndSet.flyers(EndSet.Kind.LUXURY, slots, 1234567):
			seen[plan["who"]] = true
			var legs: Array = plan["legs"]
			var start: float = float((legs[0] as Array)[0])
			var end: Vector3 = (legs[legs.size() - 1] as Array)[3]
			var flat_end: Vector2 = Vector2(end.x, end.z)
			if (start < 0.0 or start > EndSet.WIN_SCENE) and bad == "":
				bad = "%s's thrown at %.2f s" % [plan["who"], start]
			var from_feet: float = flat_end.distance_to(feet)
			if (from_feet < EndSet.RAIN_FEET_CLEAR - 0.01 or from_feet > reach) and bad == "":
				bad = "%s's lands %.0f cm from his feet at %s" % [plan["who"], from_feet, end]
			for box: Dictionary in keep:
				if EndSet.outside_by(box, flat_end) < EndSet.NOTE_SIZE.x * 0.5 and bad == "":
					bad = "%s's lands on %s at %s" % [plan["who"], box["name"], end]
			if EndSet.landing(flat_end, []) == 2 and bad == "":
				bad = "%s's lands in the pool at %s" % [plan["who"], end]
			var level: float = (end.y - EndSet.RAIN_NOTE_LIFT) / EndSet.RAIN_NOTE_STEP
			if (level < -0.001 or absf(level - roundf(level)) > 0.001) and bad == "":
				bad = "%s's lies %.2f over the lawn (not a whole step)" % [plan["who"], end.y]
			if (bool(plan["sink"]) or bool(plan.get("gone", false))) and bad == "":
				bad = "%s's sinks %s / is gone %s" % [plan["who"], plan["sink"], plan.get("gone", false)]
			var landed: Dictionary = EndSet.flyer_at(plan, start + EndSet.RAIN_POP_TIME + float(plan["fall"]) + 0.5)
			var lying: Transform3D = landed.get("at", Transform3D())
			if (not landed["shown"] or absf(lying.origin.y - end.y) > 0.01 or lying.basis.y.dot(Vector3.UP) < 0.999) \
					and bad == "":
				bad = "%s's not lying flat where it landed: %s" % [plan["who"], lying]
		var who: Array = seen.keys()
		who.sort()
		var want: Array = expect[slots]
		want.sort()
		_count(who == want and bad == "", "luxury flyers at %dv%d: thrown by %s (expected %s) %s" % [
			slots, slots, who, want, bad])
	_count(EndSet.flyers(EndSet.Kind.SQUALOR, 4).is_empty(), "squalor: bundles fly")
	# PT19-6: the rain comes from the match seed (the same seed, the same rain on
	# every machine; another seed, another rain) and the notes pile up (some lie
	# on others).
	var ends: Callable = func(seed_value: int) -> Array:
		var out: Array = []
		for plan: Dictionary in EndSet.flyers(EndSet.Kind.LUXURY, 4, seed_value):
			out.append([((plan["legs"] as Array)[0] as Array)[3], plan["fall"], plan["spin"]])
		return out
	var once: Array = ends.call(1234567)
	var stacked: int = 0
	for row: Array in once:
		stacked += 1 if float((row[0] as Vector3).y) > EndSet.RAIN_NOTE_LIFT + 0.01 else 0
	_count(once.size() > 20 and once == ends.call(1234567) and once != ends.call(7654321) and stacked >= 5,
		"luxury rain: %d notes, same seed same rain %s, other seed differs %s, %d lying on others" % [once.size(),
		once == ends.call(1234567), once != ends.call(7654321), stacked])

## PT14-3: the drawn bodies (`EndSet.role_body`), not only the feet. The
## winners' dad (PT15-16 REDO: no run or dive): face up on the bed pile, his
## soles and the top of his head each just past an end of the top layer, the
## same pose all scene, and nothing of him in a bundle or a prop while he
## sweeps. No two bundles of a pile touch.
## PT17-5: the winners' mom and son 5 cm clear of every prop, pile, the pool and
## the dad at every sample. PT15-15: the dad lies
## on the pile through all of W1 and W2 (back 0-1 cm over the top layer); the
## SOLD post at every size.
func _test_end_bodies() -> void:
	const H: float = 180.0
	var scene: float = EndSet.WIN_SCENE
	var placed: Array[Dictionary] = EndSet.footprints(EndSet.Kind.LUXURY)
	var props: Array[Dictionary] = []
	for box: Dictionary in placed:
		if box["name"] != "pile" and box["name"] != "bed":
			props.append(box)
	var bundles: Array[Dictionary] = []
	var size: Vector3 = EndSet.BUNDLE_SIZE
	var touching: String = ""
	var bed_top: float = -INF
	for pile: Dictionary in EndSet.piles(EndSet.Kind.LUXURY):
		var at: Transform3D = pile["at"]
		var bottoms: Array[Vector3] = EndSet.pile_bundles(int(pile["base"]), int(pile["layers"]), size, int(pile["wide"]))
		for i: int in bottoms.size():
			var middle: Vector3 = at * (bottoms[i] + Vector3.UP * size.y * 0.5)
			var made: Dictionary = EndSet._footprint("bundle", at.basis, middle, size, middle.y - size.y * 0.5)
			bundles.append(made)
			if pile["name"] == "bed":
				bed_top = maxf(bed_top, float(made["top"]))
			for j: int in range(i + 1, bottoms.size()):
				var d: Vector3 = (bottoms[j] - bottoms[i]).abs()
				var apart: float = maxf(d.x - size.x, maxf(d.y - size.y, d.z - size.z))
				if apart < 0.4 and touching == "":
					touching = "%s: bundles %d and %d %.2f apart" % [pile["name"], i, j, apart]
	# PT17-7: the bed is 6 x 4 (was 5 x 4): 46 -> 53.
	_count(bundles.size() == 53 and touching == "", "luxury piles: %d bundles; %s" % [bundles.size(), touching])
	_count(absf(bed_top - EndSet.bed_top().y) < 0.01, "luxury: bed top %.2f, EndSet says %.2f" % [bed_top, EndSet.bed_top().y])
	var solid: Array[Dictionary] = props.duplicate()
	solid.append_array(bundles)
	# PT15-16 REDO: no run or dive; he lies on his BACK on the bed from the
	# scene's start: his front (the body's +Z) up, his head (+Y) toward his
	# facing, the same pose at every time.
	var head: Vector3 = Vector3(EndSet.LUXURY_FACES[0].x, 0.0, EndSet.LUXURY_FACES[0].y).normalized()
	var flat: Transform3D = EndSet.pose_at(&"money_angel", 0.0, H)
	_count(flat.basis.z.normalized().dot(Vector3.UP) > 0.999 and flat.basis.y.normalized().dot(head) > 0.999,
		"luxury: the dad lies face up, head along his facing (front %s, head %s)" % [flat.basis.z, flat.basis.y])
	# His soles just past the top layer's back end, the top of his head (his
	# measured box) just past its front end: 0-10 cm each. PT17-7: the top layer
	# is one bundle longer, so he lies wholly on it: both ends 0-25 cm inside.
	var half: float = 0.0
	var bed: Dictionary = EndSet.LUXURY_PILES[0]
	for bottom: Vector3 in EndSet.pile_bundles(int(bed["base"]), int(bed["layers"]), size, int(bed["wide"])):
		if bottom.y > 0.0:
			half = maxf(half, absf(bottom.x) + size.x * 0.5)
	var middle_x: Vector3 = EndSet.bed_top()
	var soles: float = (flat.origin - middle_x).dot(-head) - half
	var crown: float = (flat * Vector3(0.0, EndSet.ANGEL_LYING_BODY[0].end.y, 0.0) - middle_x).dot(head) - half
	_count(soles >= -25.0 and soles <= 0.0 and crown >= -25.0 and crown <= 0.0,
		"luxury: his soles %.1f past the top layer, his head %.1f past its other end" % [soles, crown])
	var later: Transform3D = EndSet.pose_at(&"money_angel", 7.3, H)
	_count(later.is_equal_approx(flat) and EndSet.clip_at(&"money_angel", 2.0, H)["clip"] == &"angel",
		"luxury: the dad moves off his pile (%s -> %s) or does not play angel" % [flat.origin, later.origin])
	_count(is_equal_approx(EndSet.role_time(&"money_angel", 2.0), 2.0), "luxury: the dad starts W1 at %.2f s of his role"
		% EndSet.role_time(&"money_angel", 0.0))
	# Through the whole winners' scene his back rests on the top layer: never
	# below it, never more than 1 cm over it, and nothing of him in a bundle or a prop.
	var lying: String = ""
	for n: int in 30:
		var t: float = EndSet.role_time(&"money_angel", scene * n / 29.0)
		# PT17-7: he sinks ANGEL_REST (-2.5) into the bundles' loose top notes, so
		# the band is -3..-2 and the bundles' boxes count 3 cm lower for the meet.
		var back: float = float(EndSet.role_body(&"money_angel", t, H)[0]["bottom"]) - bed_top
		if (back < -3.0 or back > -2.0) and lying == "":
			lying = "at %.2f s his back %.2f over the bed's top" % [t, back]
		for body: Dictionary in EndSet.role_body(&"money_angel", t, H):
			for each: Dictionary in solid:
				var thing: Dictionary = each
				if each["name"] == "bundle":
					thing = each.duplicate()
					thing["top"] = float(each["top"]) - 3.0
				if _boxes_meet(body, thing, 0.0) and lying == "":
					lying = "at %.2f s his %s box meets %s at %s" % [t, body["name"], thing["name"], thing["centre"]]
	_count(lying == "", "luxury: lying on the pile %s" % lying)
	# PT17-5: the fanning mom and the son making it rain (PT18-4) 5 cm clear of
	# every prop, pile, the pool and the dad at every sample (the daughter sits
	# on her throne: `_test_end_paths`).
	var worst: String = ""
	for n: int in 61:
		var t: float = scene * n / 60.0
		var others: Array[Dictionary] = placed.duplicate()
		others.append_array(EndSet.role_body(&"money_angel", EndSet.role_time(&"money_angel", t), H))
		for role: StringName in [&"fan_dance", &"make_rain"]:
			var slot: int = EndSet.LUXURY_ROLES.find(role)
			for body: Dictionary in EndSet.role_body(role, t, EndSet.SLOT_HEIGHTS[slot]):
				for thing: Dictionary in others:
					if _footprints_within(body, thing, 5.0) and worst == "":
						worst = "at %.2f s %s's %s within 5 cm of %s at %s" % [t, role, body["name"], thing["name"],
							thing["centre"]]
	_count(worst == "", "luxury bodies: %s" % worst)
	# PT15-15: the SOLD board stays on its post at every size (no sledge).
	var posts: Array[int] = []
	for slots: int in [2, 3, 4]:
		var found: int = 0
		for box: Dictionary in EndSet.footprints(EndSet.Kind.SQUALOR, size, slots):
			found += 1 if box["name"] == "sold_post" else 0
		posts.append(found)
	_count(posts == [1, 1, 1], "squalor: SOLD posts at 2v2 / 3v3 / 4v4: %s, expected [1, 1, 1]" % [posts])
	# PT18-4: held notes wear the very material every bundle wears (no copy, so
	# no other shade of green).
	var fan: Node3D = EndSet.note_fan(ArtTheme.current().cash)
	var fan_view: MeshInstance3D = fan.get_child(0) as MeshInstance3D
	_count(fan_view != null and fan_view.material_override == ArtTheme.current().cash,
		"held note fan: its material is the shared cash material")
	fan.free()
	# PT19-6: the daughter's throne is the gameplay bundle itself (the mesh the
	# set is given, in its own materials: no other cash look), stacked
	# `throne_bundles` high, with nothing else gold or tub-like in the set.
	var cash_mesh: BoxMesh = BoxMesh.new()
	cash_mesh.size = EndSet.BUNDLE_SIZE
	var lux: EndSet = EndSet.build(EndSet.Kind.LUXURY, Vector3.ZERO, Vector3.BACK, cash_mesh, null)
	var stand: Transform3D = Transform3D(Basis(), Vector3(EndSet.LUXURY_SPOTS[2].x, 0.0, EndSet.LUXURY_SPOTS[2].y))
	lux.dress_role(&"throne", stand, 160.0)
	var throne: MultiMeshInstance3D = lux.get_node_or_null(^"Throne") as MultiMeshInstance3D
	var want_count: int = EndSet.throne_bundles(EndSet.seat_for({}, 160.0)).size()
	_count(throne != null and throne.multimesh.mesh == cash_mesh and throne.material_override == null
		and throne.multimesh.instance_count == want_count and lux.get_node_or_null(^"TubCash") == null,
		"throne: the gameplay bundle mesh x %d (expected %d), no tub" % [
		throne.multimesh.instance_count if throne != null else -1, want_count])
	lux.free()

## Whether two footprints with heights (`EndSet.footprints` form) meet: their
## heights overlap and they overlap on the ground.
func _boxes_meet(a: Dictionary, b: Dictionary, gap: float) -> bool:
	if float(a["bottom"]) >= float(b["top"]) or float(b["bottom"]) >= float(a["top"]):
		return false
	return _footprints_within(a, b, gap)

## Whether two footprints come within `gap` of each other on the ground
## (points along each one's edges, and its middle, against the other).
func _footprints_within(a: Dictionary, b: Dictionary, gap: float) -> bool:
	for pair: Array in [[a, b], [b, a]]:
		var corners: Array[Vector2] = _footprint_corners(pair[0])
		var points: Array[Vector2] = [pair[0]["centre"]]
		for i: int in 4:
			for k: int in 8:
				points.append(corners[i].lerp(corners[(i + 1) % 4], k / 8.0))
		for point: Vector2 in points:
			if EndSet.outside_by(pair[1], point) < gap:
				return true
	return false

## The four corners (x, z) of a footprint (EndSet.footprints).
func _footprint_corners(box: Dictionary) -> Array[Vector2]:
	var half: Vector2 = box["half"]
	var out: Array[Vector2] = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append((box["centre"] as Vector2) + Vector2(s.x * half.x, s.y * half.y).rotated(-float(box["turn"])))
	return out

## Whether two footprints overlap on the ground: points along each one's edges
## (and its middle) tested inside the other.
func _footprints_overlap(a: Dictionary, b: Dictionary) -> bool:
	for pair: Array in [[a, b], [b, a]]:
		var corners: Array[Vector2] = _footprint_corners(pair[0])
		var points: Array[Vector2] = [pair[0]["centre"]]
		for i: int in 4:
			for k: int in 8:
				points.append(corners[i].lerp(corners[(i + 1) % 4], k / 8.0))
		for point: Vector2 in points:
			if EndSet.outside_by(pair[1], point) < 0.0:
				return true
	return false

func _count(ok: bool, failure: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		_failures.append(failure)
