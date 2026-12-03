extends SceneTree
## The top bar's split (P5-2): a pure function of the two banked cash counts.
##
##   godot --headless --path godot --script res://tests/match_status_test.gd

const EXPECTED_CHECKS: int = 117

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
	_test_edge_arrows()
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

## PT4-5: each member's minimap pointer. The map here shows world +z at the top
## (up = (0, 1)), so a body drawn facing +z (heading 0) points up the screen,
## and one facing +x (heading 90) points to screen LEFT (looking along +z, +x
## is on your left).
func _test_map_pointers() -> void:
	print("=== Minimap pointers ===")
	var up: Vector2 = Vector2(0.0, 1.0)
	# member, expected shape
	var members: Array[Array] = [
		[&"dad", &"square"], [&"mom", &"diamond"], [&"elder_girl", &"circle"],
		[&"elder_boy", &"triangle"], [&"younger_girl", &"circle"], [&"younger_boy", &"triangle"],
	]
	# heading, expected map direction
	var headings: Array[Array] = [[0.0, Vector2(0.0, -1.0)], [PI * 0.5, Vector2(-1.0, 0.0)]]
	for row: Array in members:
		for mine: bool in [false, true]:
			var label: String = "%s%s" % [row[0], " (mine)" if mine else ""]
			var got: Dictionary = TeamTellOverlay.pointer(row[0], mine, 0.0, up)
			_count(got[&"shape"] == row[1], "%s: shape %s, expected %s" % [label, got[&"shape"], row[1]])
			var radius: float = 6.5 if mine else 5.0
			_count(is_equal_approx(got[&"radius"], radius), "%s: radius %s, expected %s" % [label, got[&"radius"], radius])
			for heading: Array in headings:
				var turned: Dictionary = TeamTellOverlay.pointer(row[0], mine, heading[0], up)
				var tip: Vector2 = turned[&"tip"]
				var shown: bool = tip.length() > radius * 0.9 and tip.normalized().dot(heading[1]) > 0.99
				# The triangle points with its apex; the others with a notch.
				var how: bool = (turned[&"notch"] as PackedVector2Array).is_empty() == (row[1] == &"triangle")
				_count(shown and how, "%s at heading %s: tip %s, notch %s, expected toward %s"
					% [label, heading[0], tip, turned[&"notch"], heading[1]])

## PT5-1: how a body is named in the lineup, the lobby and the results, from the
## lobby state: "<Role> - <name>", " (you)" for the local player, "Bot" for bots.
func _test_player_labels() -> void:
	print("=== Player labels ===")
	var h: LobbyState.Occupant = LobbyState.Occupant.HUMAN
	var b: LobbyState.Occupant = LobbyState.Occupant.BOT
	var e: LobbyState.Occupant = LobbyState.Occupant.EMPTY
	# role, shown name, you?, bot?, expected
	var texts: Array[Array] = [
		["Dad", "Sam", true, false, "Dad - Sam (you)"],
		["Mom", "Alex", false, false, "Mom - Alex"],
		["Daughter", "", false, true, "Daughter - Bot"],
		["Son", "", false, false, "Son - Player"],
		["Son", "", true, false, "Son - Player (you)"],
	]
	for row: Array in texts:
		var got: String = FamilyLineup.player_text(row[0], row[1], row[2], row[3])
		_count(got == row[4], "player_text %s: expected '%s', got '%s'" % [row, row[4], got])
	# case, team_a seats [occupant, name] in slot order, my slot, own name, expected roster
	var rosters: Array[Array] = [
		["solo 3v3: you and two bots", [[h, "Sam"], [b, ""], [b, ""]], 0, "Sam",
			["Dad - Sam (you)", "Mom - Bot", "Daughter - Bot"]],
		["solo with no name typed", [[b, ""], [h, "Player"], [b, ""]], 1, "Player",
			["Dad - Bot", "Mom - Player (you)", "Daughter - Bot"]],
		["3v3 online: two named guests and a bot, seen by the second", [[h, "Sam"], [h, "Alex"], [b, ""]], 1, "Alex",
			["Dad - Sam", "Mom - Alex (you)", "Daughter - Bot"]],
		["3v3 online: a duplicate numbered by the host", [[h, "Sam"], [h, "Sam 2"], [b, ""]], 1, "Sam",
			["Dad - Sam", "Mom - Sam 2 (you)", "Daughter - Bot"]],
		["a guest before the host's copy names it", [[h, "Sam"], [h, ""], [e, ""]], 1, "Alex",
			["Dad - Sam", "Mom - Alex (you)", "Daughter - (empty)"]],
		["a rejoined guest, seen by the host", [[h, "Host"], [h, "Sam"], [b, ""], [e, ""]], 0, "Host",
			["Dad - Host (you)", "Mom - Sam", "Daughter - Bot", "Son - (empty)"]],
		["a guest away, a bot holding its seat", [[h, "Host"], [b, ""], [b, ""]], 0, "Host",
			["Dad - Host (you)", "Mom - Bot", "Daughter - Bot"]],
	]
	for row: Array in rosters:
		var view: LobbyState = LobbyState.new()
		var seats: Array = row[1]
		for slot: int in seats.size():
			view.seats.append(LobbyState.Seat.make(&"team_a", slot, seats[slot][0], false, seats[slot][1]))
			view.seats.append(LobbyState.Seat.make(&"team_b", slot, LobbyState.Occupant.BOT, false, ""))
		var got: Array[String] = FamilyLineup.roster(view, &"team_a", &"team_a", row[2], row[3])
		_count(str(got) == str(row[4]), "roster, %s: expected %s, got %s" % [row[0], row[4], got])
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
	var outline: MinimapOutline = MinimapOutline.build(GreyBoxLevel.new())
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
		for zone: ZoneDef in GreyBoxLevel.new().zones:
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
	for row: Array in cases:
		var got: Array = []
		for entry: Dictionary in MatchHud.strip_states(row[1], row[2], row[3], theme, false):
			got.append([entry[&"member"], entry[&"state"], entry[&"seconds_left"], entry[&"mine"]])
		_count(str(got) == str(row[4]), "strip %s: expected %s, got %s" % [row[0], row[4], got])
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

func _count(ok: bool, failure: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		_failures.append(failure)
