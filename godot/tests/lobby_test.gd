extends SceneTree
## The lobby: joining, dropping, returning, and bots.
##
##   godot --headless --path godot --script res://tests/lobby_test.gd
##
## The cases that matter are the ones about PEOPLE rather than about state:
##
##   a hiccup must not cost anyone their seat
##   a returning player gets THEIR seat, not a new one
##   a seat held for someone is not filled over
##   bots are opt-in and decline rather than tilt the sides
##   the host leaving ends the match, and does so as a decision
##
## Joining is also checked for the thing that actually costs players: a code
## must survive being read aloud, and an invite must need no steps at all.

const EXPECTED_CHECKS: int = 393 #+22 PT26-1 map (v15),+7 PT14-1 match seed (v8), +1 PT14-2 v8 refused, +6 PT14-8 difficulty (v10), +28 PA-3, +10 PT15-2 kid swap (v12), +45 PT15-5 ping (v13), +19 PT16-2 empty seats (v14)
const GRACE: int = 30

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== Lobby ===")
	_test_codes_survive_being_read_aloud()
	_test_seating_stays_even()
	_test_a_hiccup_costs_nothing()
	_test_takeover_and_reclaim()
	_test_bots_are_opt_in()
	_test_host_loss()
	_test_lobby_state()
	_test_member_choice()
	_test_random_is_fair()
	_test_player_names()
	_test_seat_taking()
	_test_host_arranging()
	_test_build_versions()
	_test_drops_and_versions()
	_test_ping()
	_test_empty_seats()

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

# ---- fixture ----

## Four seats, two a side, with actor ids standing in for a world's roster.
func _lobby(allow_bots: bool = false) -> Lobby:
	var lobby: Lobby = Lobby.create(GRACE, allow_bots)
	lobby.seats = [
		LobbySeat.make(&"team_a", 0, 1),
		LobbySeat.make(&"team_a", 1, 2),
		LobbySeat.make(&"team_b", 0, 3),
		LobbySeat.make(&"team_b", 1, 4),
	]
	return lobby

# ---- 1. getting in ----

func _test_codes_survive_being_read_aloud() -> void:
	var address: SessionHandle = SessionHandle.new(&"enet", "192.168.1.40:24545")
	var code: String = LobbyCode.encode(address)
	_check("code/an address becomes a short code", code.length() <= 14, true)
	_check("code/that decodes back", LobbyCode.decode(code).token, address.token)
	_check("code/to the same backend", LobbyCode.decode(code).backend, address.backend)

	# Read back over a call: wrong case, dashes in odd places, a stray space.
	var mangled: String = code.to_lower().replace("-", " ")
	_check("code/read back sloppily still works", LobbyCode.decode(mangled).token, address.token)

	# A Steam lobby id is a bare 64-bit number and must stay short too.
	var lobby_id: SessionHandle = SessionHandle.new(&"steam", "109775241012345678")
	var steam_code: String = LobbyCode.encode(lobby_id)
	_check("code/a steam lobby fits as well", steam_code.length() <= 20, true)
	_check("code/and round-trips", LobbyCode.decode(steam_code).token, lobby_id.token)

	# Nonsense is refused rather than decoded into a plausible session.
	_check("code/nonsense is not a session", LobbyCode.decode("NOT A CODE!!").is_valid(), false)

	# The invite path takes no steps at all: a handle IS the invite payload, so
	# there is nothing between the click and the lobby.
	var invited: SessionHandle = SessionHandle.parse(address.to_text())
	_check("code/an invite needs no code at all", invited.token, address.token)

# ---- 2. seating ----

func _test_seating_stays_even() -> void:
	var lobby: Lobby = _lobby()
	var first: LobbySeat = lobby.admit("p1", 11, "Ana", 0).seat
	var second: LobbySeat = lobby.admit("p2", 12, "Ben", 0).seat
	_check("seat/the first player sits down", first.team, &"team_a")
	_check("seat/the second goes to the other side", second.team, &"team_b")
	_check("seat/so the lobby stays even", lobby.is_balanced(), true)

	lobby.admit("p3", 13, "Cal", 0)
	lobby.admit("p4", 14, "Dee", 0)
	_check("seat/a full lobby is still even", lobby.is_balanced(), true)
	_check("seat/and holds everyone", lobby.humans_present(), 4)

	# A fifth is refused rather than squeezed in.
	_check("seat/a full lobby turns the next away",
		lobby.admit("p5", 15, "Eve", 0).kind, LobbyEvent.Kind.SEAT_FREED)

	# PT10-7: with "fill with bots" on, every seat holds a bot before the guest
	# arrives. Bots do not count: the guest still goes to the family with fewer
	# people, not the host's.
	var filled: Lobby = _lobby()
	filled.admit("host", 1, "Ana", 0)
	_fill_bots(filled)
	_check("seat/filler bots do not pull a guest into the host's family",
		filled.admit("guest", 12, "Ben", 0).seat.team, &"team_b")

# ---- 3. a hiccup is not a departure ----

func _test_a_hiccup_costs_nothing() -> void:
	var lobby: Lobby = _lobby()
	var seat: LobbySeat = lobby.admit("p1", 11, "Ana", 0).seat

	lobby.note_absence(11, 100)
	_check("hiccup/the seat goes quiet", seat.presence, LobbySeat.Presence.HICCUP)
	_check("hiccup/but is still theirs", seat.occupancy, LobbySeat.Occupancy.HUMAN)

	# Most of the way through the grace window, still nothing has happened.
	_check("hiccup/nothing happens while the window lasts",
		lobby.advance(100 + GRACE - 1).size(), 0)

	# Back before it expires: no takeover ever happened, so nothing to undo.
	var back: LobbyEvent = lobby.admit("p1", 99, "Ana", 100 + GRACE - 1)
	_check("hiccup/returning in time is not a reclaim", back.kind, LobbyEvent.Kind.SEAT_TAKEN)
	_check("hiccup/and they have their seat", back.seat, seat)
	_check("hiccup/under their new connection", seat.peer, 99)

# ---- 4. past the window ----

func _test_takeover_and_reclaim() -> void:
	var lobby: Lobby = _lobby()
	var seat: LobbySeat = lobby.admit("p1", 11, "Ana", 0).seat
	lobby.admit("p2", 12, "Ben", 0)

	lobby.note_absence(11, 100)
	var due: Array[LobbyEvent] = lobby.advance(100 + GRACE)
	_check("takeover/grace expiring hands the seat to a bot", due.size(), 1)
	_check("takeover/which is what the caller is told", due[0].kind, LobbyEvent.Kind.TAKEOVER_DUE)
	_check("takeover/the seat is now a bot's", seat.occupancy, LobbySeat.Occupancy.BOT)
	_check("takeover/held for the player who left", seat.is_being_held(), true)
	# It is only reported ONCE. A caller told twice would take the seat over
	# twice, and the second one would be a bot replacing a bot.
	_check("takeover/and only announced once", lobby.advance(100 + GRACE * 3).size(), 0)

	# A held seat still counts as its owner's, so a bot fill will not take it.
	_check("takeover/a held seat is not free to be filled",
		lobby.human_actor_ids().has(seat.actor_id), true)

	# And they come back.
	var reclaimed: LobbyEvent = lobby.admit("p1", 77, "Ana", 500)
	_check("reclaim/returning is recognised", reclaimed.kind, LobbyEvent.Kind.RECLAIMED)
	_check("reclaim/they get their own seat back", reclaimed.seat, seat)
	_check("reclaim/the actor never changed", seat.actor_id, 1)
	_check("reclaim/and the bot lets go", seat.is_being_held(), false)
	_check("reclaim/they are playing again", seat.is_played(), true)

# ---- 5. bots ----

func _test_bots_are_opt_in() -> void:
	var off: Lobby = _lobby()
	_check("bots/off by default", off.bots_enabled, false)

	var on: Lobby = _lobby(true)
	on.admit("p1", 11, "Ana", 0)
	# Reporting a fill that placed nothing, because it could not stay even.
	var declined: Array[LobbyEvent] = on.note_fill([] as Array[int], "one team would be larger")
	_check("bots/declining is reported", declined.size(), 1)
	_check("bots/as a decline, not a silence", declined[0].kind, LobbyEvent.Kind.BOTS_DECLINED)
	_check("bots/with a reason", on.bots_declined.is_empty(), false)

	var filled: Array[LobbyEvent] = on.note_fill([2, 3, 4] as Array[int], "")
	_check("bots/a fill marks the seats", filled.size(), 3)
	_check("bots/and the lobby is even", on.is_balanced(), true)

# ---- 6. the host going ----

func _test_host_loss() -> void:
	var lobby: Lobby = _lobby()
	lobby.authority = 11
	lobby.admit("p1", 11, "Ana", 0)
	lobby.admit("p2", 12, "Ben", 0)
	_check("authority/held by whoever holds the role", lobby.holds_authority(11), true)
	_check("authority/and not by anyone else", lobby.holds_authority(12), false)

	var ended: Array[LobbyEvent] = lobby.note_absence(11, 200)
	_check("authority/the host leaving ends it", lobby.is_ended(), true)
	_check("authority/and says so", ended[0].kind, LobbyEvent.Kind.ENDED)
	# A decision, not an inability: every guest holds an identical confirmed
	# world and could continue. Migration is unbuilt, not precluded.
	_check("authority/nothing else is admitted afterwards",
		lobby.admit("p3", 13, "Cal", 201).kind, LobbyEvent.Kind.ENDED)

# ---- 7. the lobby message (PT3-3 names, PT4-3 seats and requests) ----

## Round trips, the cleaning on the way in, and bodies that must be ignored: the
## state comes off the wire from other players, so a short, long, foreign or
## future body decodes to nothing rather than to half a state.
func _test_lobby_state() -> void:
	var names: Dictionary[StringName, String] = {&"team_a": "Smith", &"team_b": "O'Neil-Müller"}
	var body: PackedByteArray = LobbyState.of_names(names).encode()
	_check("lobby state/names round trip", LobbyState.decode(body).names, names)
	_check("lobby state/framed under its own tag",
		MatchChannel.tag_of(MatchChannel.frame_lobby(LobbyState.of_names(names))), MatchChannel.TAG_LOBBY)
	_check("lobby state/through the frame", MatchChannel.lobby_state_of(MatchChannel.body_of(
		MatchChannel.frame_lobby(LobbyState.of_names(names)))).names, names)
	var empty: Dictionary[StringName, String] = {&"team_a": "", &"team_b": ""}
	var none: Dictionary[StringName, String] = {}
	_check("lobby state/empty names (defaults) round trip",
		LobbyState.decode(LobbyState.of_names(none).encode()).names, empty)
	var typed: Dictionary[StringName, String] = {&"team_a": " Sm1th!! ", &"team_b": "Abcdefghijklmnopq"}
	_check("lobby state/encode cleans", LobbyState.decode(LobbyState.of_names(typed).encode()).names,
		{&"team_a": "Smth", &"team_b": "Abcdefghijklmnop"})

	# The seats (PT4-3): a picked player, a Random player, a bot, an empty seat.
	var lobby: Lobby = _lobby()
	lobby.admit("p1", 11, "Ana", 0, 1)
	lobby.admit("p2", 12, "Ben" + char(7), 0)
	lobby.note_fill([1] as Array[int], "")
	var sent: LobbyState = LobbyState.of_lobby(lobby, names)
	sent.notice = "taken by Ana"
	var got: LobbyState = LobbyState.decode(sent.encode())
	var seats_seen: Array[String] = []
	for seat: LobbyState.Seat in got.seats:
		seats_seen.append("%s/%d/%d/%s/%s" % [seat.team, seat.slot, seat.occupant, seat.chosen, seat.name])
	_check("lobby state/seats round trip (version 2)", seats_seen, [
		"team_a/0/2/false/", "team_a/1/1/true/Ana", "team_b/0/1/false/Ben", "team_b/1/0/false/"])
	_check("lobby state/notice round trip", got.notice, "taken by Ana")
	_check("lobby state/the host's copy asks for nothing", got.wanted, LobbyState.NO_REQUEST)
	for wanted: int in [0, 3, Lobby.RANDOM]:
		_check("lobby state/request %d round trip" % wanted,
			LobbyState.decode(LobbyState.request(wanted).encode()).wanted, wanted)

	# The host's crouch rule (PT6-5, version 4): carried on the host's copy; a
	# guest's own frames say 0 (the host ignores it).
	for rule: int in [GameModeDef.CrouchRule.SNEAK, GameModeDef.CrouchRule.LOW_CATCH]:
		_check("lobby state/crouch rule %d round trip" % rule,
			LobbyState.decode(LobbyState.of_lobby(lobby, names, rule).encode()).crouch_rule, rule)
	_check("lobby state/the host's copy defaults to Sneak",
		LobbyState.decode(LobbyState.of_lobby(lobby, names).encode()).crouch_rule,
		GameModeDef.CrouchRule.SNEAK)
	_check("lobby state/a guest frame carries no rule",
		LobbyState.decode(LobbyState.request(1, "Sam").encode()).crouch_rule, 0)

	# The host's lineup title seed (PT6-9, version 5): any 32-bit value survives;
	# a guest's own frames say 0.
	for seed: int in [0, 1, 0x12345678, 0xFFFFFFFF]:
		_check("lobby state/title seed %d round trip" % seed,
			LobbyState.decode(LobbyState.of_lobby(lobby, names, 0, seed).encode()).title_seed, seed)
	_check("lobby state/a guest frame carries no title seed",
		LobbyState.decode(LobbyState.request(1, "Sam").encode()).title_seed, 0)
	# PT14-1 (version 8): the host's match seed, any 32-bit value, next to the
	# title seed it must not be confused with; a guest's own frames say 0.
	for seed: int in [0, 1, 0x89ABCDEF, 0xFFFFFFFF]:
		var both: LobbyState = LobbyState.decode(LobbyState.of_lobby(lobby, names, 0, 7, seed).encode())
		_check("lobby state/match seed %d round trip" % seed, [both.match_seed, both.title_seed], [seed, 7])
	_check("lobby state/a guest frame carries no match seed",
		LobbyState.decode(LobbyState.request(1, "Sam").encode()).match_seed, 0)
	# PT14-8 (version 10): the host's bot difficulty; clamped on the way out and
	# on the way in (a newer build's level reads as the hardest).
	for level: int in [0, 1, 2, 9]:
		var host_copy: LobbyState = LobbyState.of_lobby(lobby, names)
		host_copy.bot_difficulty = level
		_check("lobby state/bot difficulty %d round trip" % level,
			LobbyState.decode(host_copy.encode()).bot_difficulty, mini(level, 2))
	var too_hard: PackedByteArray = LobbyState.of_names(names).encode()
	too_hard[too_hard.size() - 5] = 200 # the difficulty byte, before the map, Kid Swap, start blocked and a seat count of 0
	var read_back: LobbyState = LobbyState.decode(too_hard)
	_check("lobby state/an out-of-range difficulty reads as Hard",
		read_back.bot_difficulty if read_back != null else -1, 2)
	_check("lobby state/a guest frame says Medium",
		LobbyState.decode(LobbyState.request(1, "Sam").encode()).bot_difficulty, 1)
	# PT26-1 (version 15): the host's map; one outside the list reads as House, on
	# the way out and on the way in.
	_check("lobby state/the wire knows every map", LobbyState.MAP_COUNT, MatchLevel.MAPS.size())
	for case: Array in [[0, 0], [1, 1], [9, 0], [-1, 0]]:
		var host_copy: LobbyState = LobbyState.of_lobby(lobby, names)
		host_copy.map_index = case[0]
		_check("lobby state/map %d round trip" % case[0], LobbyState.decode(host_copy.encode()).map_index, case[1])
	var no_such_map: PackedByteArray = LobbyState.of_names(names).encode()
	no_such_map[no_such_map.size() - 4] = 200
	var map_back: LobbyState = LobbyState.decode(no_such_map)
	_check("lobby state/an out-of-range map reads as House", map_back.map_index if map_back != null else -1, 0)
	_check("lobby state/a guest frame says House",
		LobbyState.decode(LobbyState.request(1, "Sam").encode()).map_index, 0)
	var map_guest: MatchLink = MatchLink.new()
	map_guest.role = MatchLink.Role.GUEST
	_check("lobby state/a guest that heard no valid state says House", map_guest.map_index(), 0)
	map_guest._lobby_heard = LobbyState.new()
	map_guest._lobby_heard.map_index = 1
	_check("lobby state/a guest says the host's map", map_guest.map_index(), 1)
	# The seat message carries the size and the map; a short one means House.
	for map_index: int in [0, 1, 7]:
		var seat_body: PackedByteArray = MatchChannel.body_of(MatchChannel.frame_seat(5, 3, map_index))
		_check("seat message/map %d" % map_index, [MatchChannel.seat_of(seat_body),
			MatchChannel.team_size_of(seat_body), MatchChannel.map_of(seat_body)], [5, 3, map_index])
	_check("seat message/map not said", MatchChannel.map_of(MatchChannel.body_of(MatchChannel.frame_seat(5, 3))), 0)
	_check("seat message/no map in it",
		MatchChannel.map_of(MatchChannel.body_of(MatchChannel.frame_seat(5, 3, 1)).slice(0, 8)), 0)
	# What a guest does with it: host size, host map, own size, own map, maps it has.
	for case: Array in [
		["the same size and map", 3, 0, 3, 0, [0], &""],
		["another map", 3, 1, 3, 0, [0, 1], &"rejoin"],
		["another size", 2, 0, 3, 0, [0], &"rejoin"],
		["a map it does not have", 3, 1, 3, 0, [0], &"no_map"],
		["a size it does not have", 9, 0, 3, 0, [0], &"no_size"],
		["a full lobby says nothing", 0, 0, 3, 1, [0, 1], &""],
	]:
		var maps_here: Array[int] = []
		maps_here.assign(case[5])
		_check("seat message/%s" % case[0],
			MatchLink.seat_verdict(case[1], case[2], case[3], case[4], maps_here), case[6])
	# PT15-2 (version 12): the host's Kid Swap travels on its copy; a guest's
	# lobby_view is the host's copy, whatever the guest saved; the host's and a
	# solo game's follow the match value.
	for swap: bool in [false, true]:
		var host_copy: LobbyState = LobbyState.of_lobby(lobby, names)
		host_copy.kid_swap = swap
		var heard: LobbyState = LobbyState.decode(host_copy.encode())
		_check("lobby state/kid swap %s round trip" % swap, heard.kid_swap if heard != null else not swap, swap)
		var guest_link: MatchLink = MatchLink.new()
		guest_link.role = MatchLink.Role.GUEST
		guest_link._lobby_heard = heard
		TeamTell.match_kid_swap = 0 if swap else 1 # the guest's own value, the other way
		_check("lobby state/a guest's view says the host's kid swap %s" % swap,
			guest_link.lobby_view().kid_swap, swap)
		var host_link: MatchLink = MatchLink.new()
		host_link.role = MatchLink.Role.HOST
		TeamTell.match_kid_swap = 1 if swap else 0
		_check("lobby state/the host's view says the match kid swap %s" % swap,
			host_link.lobby_view().kid_swap, swap)
	TeamTell.match_kid_swap = -1

	# A hand-built body with dirty names: the decoder cleans what a peer sent.
	var dirty: PackedByteArray = PackedByteArray([LobbyState.VERSION])
	for text: String in ["Sm1th 2000", "   "]:
		var raw: PackedByteArray = text.to_utf8_buffer()
		dirty.append(raw.size())
		dirty.append_array(raw)
	# ... request, family, notice, player, rule, title seed, locked, match seed,
	# difficulty (v10), map (v15), kid swap (v12), start blocked (v14), seat count.
	dirty.append_array(PackedByteArray([255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0]))
	_check("lobby state/decode cleans", LobbyState.decode(dirty).names, {&"team_a": "Smth", &"team_b": ""})

	# Version 7 bodies below carry the request's family byte (0) after the request
	# and (PT11-7) the locked byte after the title seed.
	var v: int = LobbyState.VERSION
	var bad_utf8: PackedByteArray = PackedByteArray([v, 2, 0xC3, 0x28, 0, 255, 0, 0, 0, 0])
	var too_long: PackedByteArray = PackedByteArray([v, LobbyState.MAX_NAME_BYTES + 1])
	too_long.resize(2 + LobbyState.MAX_NAME_BYTES + 1 + 6)
	var long_player: PackedByteArray = PackedByteArray([v, 0, 0, 255, 0, 0, LobbyState.MAX_PLAYER_BYTES + 1])
	long_player.resize(7 + LobbyState.MAX_PLAYER_BYTES + 1 + 1)
	# names, request, family, notice, player, rule, title seed, locked, match seed,
	# difficulty, map (PT26-1)
	var to_swap: PackedByteArray = PackedByteArray([v, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0])
	var before_map: PackedByteArray = to_swap.slice(0, to_swap.size() - 1)
	# The same body with Kid Swap off and no seats decodes (the cases below each break one thing).
	# PT16-2 (version 14): the start-blocked byte follows Kid Swap.
	_check("lobby state/the minimal version-15 body decodes",
		LobbyState.decode(to_swap + PackedByteArray([0, 0, 0])) != null, true)
	# PT15-5: one player seat with a 42 ms ping (little-endian), then one bot seat
	# whose ping bytes say 300: only a player's seat keeps one.
	var one_seat: LobbyState = LobbyState.decode(to_swap + PackedByteArray([0, 0, 2, 0, 0, 1, 0, 42, 0, 0,
		1, 0, 2, 0, 0x2C, 0x01, 0]))
	_check("lobby state/a hand-built seat's ping reads back",
		[one_seat.seats[0].ping_ms, one_seat.seats[1].ping_ms] if one_seat != null else [], [42, -1])
	var malformed: Array[Array] = [
		["empty body", PackedByteArray()],
		["version only", PackedByteArray([v])],
		["version 1 (names only)", PackedByteArray([1, 0, 0])],
		# PT5-1: a version-2 body (no player name) is refused, not half-read.
		["version 2 (no player name)", PackedByteArray([2, 0, 0, 255, 0, 0])],
		# PT6-5: a version-3 body (no crouch rule) is refused too.
		["version 3 (no crouch rule)", PackedByteArray([3, 0, 0, 255, 0, 0, 0])],
		["wrong version", PackedByteArray([v + 1, 0, 0, 255, 0, 0, 0, 0, 0])],
		["version zero", PackedByteArray([0, 0, 0])],
		["length past the end", PackedByteArray([v, 5, 65, 66])],
		["second name missing", PackedByteArray([v, 1, 65])],
		["no request byte", PackedByteArray([v, 0, 0])],
		["request out of range", PackedByteArray([v, 0, 0, 9, 0, 0, 0, 0, 0])],
		# PT8-4: a version-5 body (no request family) is refused, and so is a third family.
		["version 5 (no request family)", PackedByteArray([5, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0])],
		["no request family byte", PackedByteArray([v, 0, 0, 255])],
		["request family out of range", PackedByteArray([v, 0, 0, 1, 3, 0, 0, 0, 0, 0, 0, 0, 0])],
		["no player name", PackedByteArray([v, 0, 0, 255, 0, 0])],
		["player name longer than allowed", long_player],
		["no crouch rule byte", PackedByteArray([v, 0, 0, 255, 0, 0, 0])],
		["crouch rule out of range", PackedByteArray([v, 0, 0, 255, 0, 0, 0, 2, 0])],
		# PT6-9: a version-4 body (no title seed) is refused, and so is a cut seed.
		["version 4 (no title seed)", PackedByteArray([4, 0, 0, 255, 0, 0, 0, 0])],
		["title seed cut short", PackedByteArray([v, 0, 0, 255, 0, 0, 0, 0, 1, 2])],
		["no locked byte", PackedByteArray([v, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0])],
		["locked out of range", PackedByteArray([v, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0])],
		# PT11-7: a version-6 body (no locked byte) is refused.
		["version 6 (no locked byte)", PackedByteArray([6, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0])],
		# PT14-1: a version-7 body (no match seed) is refused, and so is a cut seed.
		["version 7 (no match seed)", PackedByteArray([7, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])],
		["match seed cut short", PackedByteArray([v, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2])],
		# PT14-2: a whole version-8 body (a build before the unreliable tick stream,
		# which could not read this one's ticks) is refused.
		["version 8 (before the tick stream)", PackedByteArray([8, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])],
		# PT15-2: a version-11 body (no Kid Swap byte) is refused, and so is a
		# Kid Swap byte that is not 0 or 1. `to_swap` is a version-12 body up to
		# and including the bot difficulty.
		["version 11 (no kid swap)", PackedByteArray([11, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])],
		["no kid swap byte", to_swap],
		["kid swap out of range", to_swap + PackedByteArray([2, 0])],
		# PT16-2 (version 14): the start-blocked byte, 0 or 1, after Kid Swap.
		["no start blocked byte", to_swap + PackedByteArray([0])],
		["start blocked out of range", to_swap + PackedByteArray([0, 2, 0])],
		["version 13 (no start blocked byte)", PackedByteArray([13]) + to_swap.slice(1) + PackedByteArray([0, 0])],
		# PT26-1: a whole version-14 body (no map) is refused, not read without one.
		["no map byte", before_map],
		["version 14 (no map byte)", PackedByteArray([14]) + before_map.slice(1) + PackedByteArray([0, 0, 0])],
		["no seat count", to_swap + PackedByteArray([0, 0])],
		["too many seats", to_swap + PackedByteArray([0, 0, 9])],
		["seat cut short", to_swap + PackedByteArray([0, 0, 1, 0, 0])],
		# PT15-5 (version 13): a seat is team, slot, occupant, flags, ping (2), name.
		["seat of a third team", to_swap + PackedByteArray([0, 0, 1, 2, 0, 1, 0, 0, 0, 0])],
		["seat occupant unknown", to_swap + PackedByteArray([0, 0, 1, 0, 0, 3, 0, 0, 0, 0])],
		["seat ping cut short", to_swap + PackedByteArray([0, 0, 1, 0, 0, 1, 0, 42])],
		["version 12 (no seat ping)", PackedByteArray([12]) + to_swap.slice(1) + PackedByteArray([0, 1, 0, 0, 1, 0, 0])],
		["trailing bytes", to_swap + PackedByteArray([0, 0, 0, 7])],
		["name longer than allowed", too_long],
		["not UTF-8", bad_utf8],
	]
	for case: Array in malformed:
		_check("lobby state/ignored: %s" % case[0], LobbyState.decode(case[1]) == null, true)

	# PT11-7 (version 7): the host's "Lock teams" travels on its copy; a guest's
	# own frames say unlocked.
	for on: bool in [false, true]:
		lobby.locked = on
		_check("lobby state/locked %s round trip" % on,
			LobbyState.decode(LobbyState.of_lobby(lobby, names).encode()).locked, on)
	lobby.locked = false
	_check("lobby state/a guest frame is not locked",
		LobbyState.decode(LobbyState.request(1, "Sam").encode()).locked, false)

# ---- 8. choosing a family member (PT4-3) ----

## `size` seats a family, actor ids 1.. in seat order (team_a first).
func _sized(size: int, allow_bots: bool = false) -> Lobby:
	var lobby: Lobby = Lobby.create(GRACE, allow_bots)
	var actor: int = 1
	for team_id: StringName in [&"team_a", &"team_b"]:
		for slot: int in size:
			lobby.seats.append(LobbySeat.make(team_id, slot, actor))
			actor += 1
	return lobby

## Where a player sits: the slot, plus "!" when they picked it; "-" when unseated.
func _where(lobby: Lobby, identity: String) -> String:
	var seat: LobbySeat = lobby.seat_of(identity)
	if seat == null:
		return "-"
	return "%d%s" % [seat.slot, "!" if seat.chosen else ""]

## Players arrive in order (p1 team_a, p2 team_b, p3 team_a, ...), each asking
## for a member or Random on arrival; then the `choose` steps run in order. The
## last step's answer and where everyone ends up are checked.
func _test_member_choice() -> void:
	var r: int = Lobby.RANDOM
	var cases: Array[Dictionary] = [
		{"name": "a picked member is refused to the next, naming the taker", "size": 2,
			"admit": [["p1", r], ["p2", r], ["p3", r]], "choose": [["p1", 1], ["p3", 1]],
			"answer": "taken by P1", "where": {"p1": "1!", "p3": "0"}},
		{"name": "a pick displaces a Random player, who swaps", "size": 2,
			"admit": [["p1", r], ["p2", r], ["p3", r]], "choose": [["p1", 1]],
			"answer": "", "where": {"p1": "1!", "p3": "0"}},
		{"name": "an empty member is simply taken", "size": 3,
			"admit": [["p1", r]], "choose": [["p1", 2]],
			"answer": "", "where": {"p1": "2!"}},
		{"name": "a member the size does not have is refused", "size": 2,
			"admit": [["p1", r]], "choose": [["p1", 2]],
			"answer": "there is no such member at this team size", "where": {"p1": "0"}},
		{"name": "asked for on arrival", "size": 4,
			"admit": [["p1", 3]], "choose": [],
			"answer": "", "where": {"p1": "3!"}},
		{"name": "asked for on arrival but taken: seated on Random", "size": 2,
			"admit": [["p1", 1], ["p2", r], ["p3", 1]], "choose": [],
			"answer": "", "where": {"p1": "1!", "p3": "0"}},
		{"name": "back to Random keeps the seat, unpicked", "size": 3,
			"admit": [["p1", 2]], "choose": [["p1", r]],
			"answer": "", "where": {"p1": "2"}},
		{"name": "two players, two picks, no clash", "size": 4,
			"admit": [["p1", r], ["p2", r], ["p3", r]], "choose": [["p1", 3], ["p3", 2]],
			"answer": "", "where": {"p1": "3!", "p3": "2!"}},
	]
	for case: Dictionary in cases:
		var lobby: Lobby = _sized(case["size"])
		for arrival: Array in case["admit"]:
			lobby.admit(arrival[0], 0, String(arrival[0]).to_upper(), 0, arrival[1])
		var answer: String = ""
		for step: Array in case["choose"]:
			answer = lobby.choose(step[0], step[1])
		_check("member/%s: answer" % case["name"], answer, case["answer"])
		var where: Dictionary = {}
		for identity: String in case["where"]:
			where[identity] = _where(lobby, identity)
		_check("member/%s: seats" % case["name"], where, case["where"])

	# Every team size offers exactly its own members.
	for size: int in [1, 2, 3, 4]:
		var expected: Array[int] = []
		for slot: int in size:
			expected.append(slot)
		_check("member/%dv%d offers its own slots" % [size, size],
			_sized(size).offered_slots(&"team_a"), expected)

	# Random never draws a member somebody picked, and is a real draw (solo no
	# longer always plays Dad).
	var clashes: int = 0
	var drawn: Dictionary[int, bool] = {}
	for seed_value: int in 24:
		var lobby: Lobby = _sized(4)
		lobby.admit("p1", 0, "P1", 0)
		lobby.admit("p2", 0, "P2", 0)
		lobby.admit("p3", 0, "P3", 0, 2)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_value
		lobby.resolve_random(rng)
		var p1: LobbySeat = lobby.seat_of("p1")
		var p3: LobbySeat = lobby.seat_of("p3")
		if p1 == null or p3 == null or p3.slot != 2 or p1.slot == 2 or p1.team != &"team_a":
			clashes += 1
		elif p1 != null:
			drawn[p1.slot] = true
	_check("member/Random never takes a picked member (24 draws)", clashes, 0)
	_check("member/Random is a draw, not always the first member", drawn.size() > 1, true)

	# Bots take only what is left: a pick takes a filler bot's seat, and after
	# the draw only the players' seats count as human for the bot fill.
	var bots: Lobby = _sized(3, true)
	bots.admit("p1", 0, "P1", 0)
	bots.note_fill([2, 3] as Array[int], "")
	_check("member/a pick takes a filler bot's member", bots.choose("p1", 2), "")
	_check("member/that seat is the player's now",
		bots.seat_at(&"team_a", 2).occupancy, LobbySeat.Occupancy.HUMAN)
	bots.resolve_random(RandomNumberGenerator.new())
	_check("member/after the draw the bots fill the rest", bots.human_actor_ids(), [3])

	# After the start nothing moves, and a returning player has their member.
	var started: Lobby = _sized(3)
	started.admit("p1", 11, "P1", 0, 1)
	started.begin()
	_check("member/refused once the match has started", started.choose("p1", 0), "the match has started")
	started.note_absence(11, 100)
	started.advance(100 + GRACE)
	var back: LobbyEvent = started.admit("p1", 21, "P1", 500, 0)
	_check("member/a rejoin keeps the member", back.seat.slot, 1)
	_check("member/and the pick", back.seat.chosen, true)

# ---- 8b. Random is fair (PT6-1) ----

## The fair band per family size (DECISIONS.md, PT6-1): 4 members 20-30 % of
## 400 draws, 3 members 26.7-40 %, 2 members 40-60 %.
const FAIR_BAND: Dictionary = {4: [80, 120], 3: [107, 160], 2: [160, 240]}
const DRAWS: int = 400

## Counts per slot are each in the band for `size` members.
func _in_band(counts: Dictionary, size: int) -> bool:
	var band: Array = FAIR_BAND[size]
	for slot: int in size:
		var n: int = counts.get(slot, 0)
		if n < band[0] or n > band[1]:
			return false
	return counts.size() == size

## Every seat in order as "<a|b><slot>=<who>": "-" empty, "bot", or the
## player's identity with "!" when they picked it.
func _seats_line(lobby: Lobby) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for seat: LobbySeat in lobby.seats:
		var who: String = "-"
		if seat.occupancy == LobbySeat.Occupancy.BOT:
			who = "bot"
		elif seat.occupancy == LobbySeat.Occupancy.HUMAN:
			who = seat.identity + ("!" if seat.chosen else "")
		parts.append("%s%d=%s" % [String(seat.team).right(1), seat.slot, who])
	return " ".join(parts)

## PT8-4: the lobby's seat cards. Players arrive on Random (p1 team_a, p2
## team_b, p3 team_a, ...); "fill" runs the bot fill first; the `choose` steps
## [identity, slot, family] run in order; then the host's refill runs, which only
## places bots while the switch ("bots") is on. The last answer and every seat
## are checked.
func _test_seat_taking() -> void:
	var r: int = Lobby.RANDOM
	var cases: Array[Dictionary] = [
		{"name": "an empty seat is taken", "size": 2, "players": 1, "fill": false, "bots": false,
			"choose": [["p1", 1, &"team_a"]],
			"answer": "", "seats": "a0=- a1=p1! b0=- b1=-"},
		{"name": "a bot-held seat is taken, a bot refills the old one", "size": 2, "players": 1,
			"fill": true, "bots": true, "choose": [["p1", 1, &"team_a"]],
			"answer": "", "seats": "a0=bot a1=p1! b0=bot b1=bot"},
		{"name": "a bot-held seat is taken with the switch off: nothing refills", "size": 2,
			"players": 1, "fill": true, "bots": false, "choose": [["p1", 1, &"team_a"]],
			"answer": "", "seats": "a0=- a1=p1! b0=bot b1=bot"},
		{"name": "a picked seat is refused, naming its holder", "size": 2, "players": 3,
			"fill": false, "bots": false, "choose": [["p1", 1, &"team_a"], ["p3", 1, &"team_a"]],
			"answer": "taken by P1", "seats": "a0=p3 a1=p1! b0=p2 b1=-"},
		{"name": "a Random holder swaps", "size": 2, "players": 3, "fill": false, "bots": false,
			"choose": [["p1", 1, &"team_a"]],
			"answer": "", "seats": "a0=p3 a1=p1! b0=p2 b1=-"},
		{"name": "back to Random keeps the seat", "size": 2, "players": 1, "fill": false,
			"bots": false, "choose": [["p1", 1, &"team_a"], ["p1", r, &""]],
			"answer": "", "seats": "a0=- a1=p1 b0=- b1=-"},
		{"name": "across: an empty seat of the other family", "size": 2, "players": 2,
			"fill": false, "bots": false, "choose": [["p1", 1, &"team_b"]],
			"answer": "", "seats": "a0=- a1=- b0=p2 b1=p1!"},
		{"name": "across: a bot's seat, a bot refills the old one", "size": 2, "players": 1,
			"fill": true, "bots": true, "choose": [["p1", 0, &"team_b"]],
			"answer": "", "seats": "a0=bot a1=bot b0=p1! b1=bot"},
		{"name": "across: never onto a Random player", "size": 2, "players": 2, "fill": false,
			"bots": false, "choose": [["p1", 0, &"team_b"]],
			"answer": "taken by P2", "seats": "a0=p1 a1=- b0=p2 b1=-"},
		{"name": "across: never onto a picked player", "size": 3, "players": 2, "fill": false,
			"bots": false, "choose": [["p2", 2, &"team_b"], ["p1", 2, &"team_b"]],
			"answer": "taken by P2", "seats": "a0=p1 a1=- a2=- b0=- b1=- b2=p2!"},
		{"name": "across: a member the size does not have", "size": 2, "players": 1,
			"fill": false, "bots": false, "choose": [["p1", 3, &"team_b"]],
			"answer": "there is no such member at this team size", "seats": "a0=p1 a1=- b0=- b1=-"},
		{"name": "across and back home", "size": 2, "players": 1, "fill": false, "bots": false,
			"choose": [["p1", 1, &"team_b"], ["p1", 0, &"team_a"]],
			"answer": "", "seats": "a0=p1! a1=- b0=- b1=-"},
	]
	for case: Dictionary in cases:
		var lobby: Lobby = _sized(case["size"], true)
		for i: int in case["players"]:
			var who: String = "p%d" % (i + 1)
			lobby.admit(who, 0, who.to_upper(), 0, r)
		if case["fill"]:
			_fill_bots(lobby)
		lobby.bots_enabled = case["bots"]
		var answer: String = ""
		for step: Array in case["choose"]:
			answer = lobby.choose(step[0], step[1], step[2])
		if lobby.bots_enabled:
			_fill_bots(lobby)
		_check("seats/%s: answer" % case["name"], answer, case["answer"])
		_check("seats/%s: seats" % case["name"], _seats_line(lobby), case["seats"])

	# Not once the match has started, across or not.
	var started: Lobby = _sized(2)
	started.admit("p1", 0, "P1", 0)
	started.begin()
	_check("seats/across refused once started", started.choose("p1", 1, &"team_b"),
		"the match has started")

	# The request on the wire (version 6): the family travels with the member;
	# a plain request and the host's copy say "own family".
	var across: LobbyState = LobbyState.decode(LobbyState.request(1, "Sam", &"team_b").encode())
	_check("seats/v6 request across round trip", [across.wanted, across.wanted_team, across.player],
		[1, &"team_b", "Sam"])
	_check("seats/v6 plain request is own family",
		LobbyState.decode(LobbyState.request(0, "Sam").encode()).wanted_team, &"")
	var no_names: Dictionary[StringName, String] = {}
	_check("seats/v6 host copy is own family",
		LobbyState.decode(LobbyState.of_lobby(started, no_names).encode()).wanted_team, &"")
	_check("seats/v6 an unknown family is not sent",
		LobbyState.decode(LobbyState.request(0, "", &"team_c").encode()).wanted_team, &"")

## PT11-7: the host arranging the teams. p1 is the host (the authority's peer),
## then p2 (team_b), p3 (team_a), p4 (team_b) arrive on Random; "fill" runs the
## bot fill first; the steps run in order, each [op, ...]:
##   ["move", who, family, slot]  ["swap", a, b]  ["kick", who]  ["lock", on]
##   ["choose", who, slot, family]  ["admit", who]  ["begin"]  ["draw"]
## The host's refill runs after (bots on when "fill"). The last answer ("" or a
## refusal; "seated" / "refused" for admit; "" for begin and draw) and every
## seat are checked.
# PT13-6: a Windows and a Mac friend run builds from the two export presets. Both
# must carry the one version string (`application/config/version`; Windows wants
# four parts, so "<version>.0"). The lobby's compatibility check is the int
# LobbyState.VERSION in the bytes, which no platform touches.
func _test_build_versions() -> void:
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	_check("versions: project version set", version != "", true)
	var presets: ConfigFile = ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var seen: Dictionary[String, String] = {}
	for section: String in presets.get_sections():
		if section.ends_with(".options") or not presets.has_section_key(section, "platform"):
			continue
		var options: String = section + ".options"
		match str(presets.get_value(section, "platform")):
			"Windows Desktop":
				seen["win file"] = str(presets.get_value(options, "application/file_version", ""))
				seen["win product"] = str(presets.get_value(options, "application/product_version", ""))
			"macOS":
				seen["mac short"] = str(presets.get_value(options, "application/short_version", ""))
				seen["mac version"] = str(presets.get_value(options, "application/version", ""))
	_check("versions: Windows file version", seen.get("win file", "missing"), version + ".0")
	_check("versions: Windows product version", seen.get("win product", "missing"), version + ".0")
	_check("versions: Mac short version", seen.get("mac short", "missing"), version)
	_check("versions: Mac version", seen.get("mac version", "missing"), version)

# PA-3: the HELLO's version, a lobby frame of another version, the seat flags of
# a dropped player, the news lines, and a dropped body's stop.
func _test_drops_and_versions() -> void:
	var mine: String = MatchChannel.game_version()
	var old_layout: PackedByteArray = PackedByteArray([7])
	old_layout.append_array("tok-123Sam".to_utf8_buffer())
	var hellos: Array[Array] = [
		["same version", MatchChannel.frame_hello("tok-123", "Sam"), true],
		["another version", MatchChannel.frame_hello("tok-123", "Sam", "0.0.0-older"), false],
		["another protocol", MatchChannel.frame_hello("tok-123", "Sam", mine, MatchChannel.PROTOCOL + 1), false],
	]
	for case: Array in hellos:
		_check("version/hello %s" % case[0], MatchChannel.hello_matches(MatchChannel.body_of(case[1])), case[2])
	_check("version/hello without a version (older build)", MatchChannel.hello_matches(old_layout), false)
	_check("version/the old layout still reads its token", MatchChannel.token_of(old_layout), "tok-123")
	var older: PackedByteArray = MatchChannel.body_of(MatchChannel.frame_hello("tok-123", "Sam", "0.0.0-older"))
	_check("version/hello carries it", [MatchChannel.version_of(older), MatchChannel.player_of(older)],
		["0.0.0-older", "Sam"])
	var refuse: PackedByteArray = MatchChannel.frame_refuse("9.9.9")
	_check("version/refusal is its own tag", MatchChannel.tag_of(refuse), MatchChannel.TAG_REFUSE)
	_check("version/refusal names the host's", MatchChannel.refused_version_of(MatchChannel.body_of(refuse)), "9.9.9")
	var other: PackedByteArray = LobbyState.new().encode()
	other[0] = LobbyState.VERSION - 1
	_check("version/a lobby frame of another version", [LobbyState.other_version(other), LobbyState.decode(other)],
		[true, null])
	_check("version/our own lobby frame", LobbyState.other_version(LobbyState.new().encode()), false)
	var problems: Array[Array] = [
		["host's version known", MatchLink.version_failure("0.2.0"),
			"Different version: you have %s, the host has 0.2.0. Both players need the same version." % mine],
		["host's version unknown", MatchLink.version_failure(""),
			"Different version: you have %s, the host has another. Both players need the same version." % mine],
		["the host left", MatchLink.HOST_LEFT, "The host left."],
	]
	for case: Array in problems:
		_check("version/words: %s" % case[0], MainMenu.join_problem(case[1]), case[2])

	# A dropped player: away inside the grace, a held bot with no name after it.
	var lobby: Lobby = _lobby()
	lobby.admit("ana", 5, "Ana", 0)
	var seat: LobbySeat = lobby.seat_of("ana")
	var playing: LobbyState = LobbyState.of_lobby(lobby, {})
	lobby.note_absence(5, 10)
	var away: LobbyState = LobbyState.of_lobby(lobby, {})
	var shown: LobbyState.Seat = away.seat_at(seat.team, seat.slot)
	_check("drop/inside the grace: a player, away", [shown.occupant, shown.away, shown.name],
		[LobbyState.Occupant.HUMAN, true, "Ana"])
	lobby.advance(10 + GRACE)
	var held: LobbyState = LobbyState.of_lobby(lobby, {})
	shown = held.seat_at(seat.team, seat.slot)
	_check("drop/past the grace: a bot keeping it", [shown.occupant, shown.held, shown.name],
		[LobbyState.Occupant.BOT, true, ""])
	var wire: LobbyState = LobbyState.decode(away.encode())
	_check("drop/away survives the wire", wire.seat_at(seat.team, seat.slot).away, true)
	wire = LobbyState.decode(held.encode())
	_check("drop/held survives the wire", wire.seat_at(seat.team, seat.slot).held, true)
	lobby.admit("ana", 9, "Ana", 200)
	var back: LobbyState = LobbyState.of_lobby(lobby, {})

	# Each case: name, before, after, the news.
	var filler: Lobby = _lobby(true)
	_fill_bots(filler)
	var filled: LobbyState = LobbyState.of_lobby(filler, {})
	filler.admit("bo", 6, "Bo", 0)
	var news_cases: Array[Array] = [
		["playing -> away", playing, away, [[&"dropped", "Ana"]]],
		["away -> a bot took it", away, held, [[&"bot_took", "Ana"]]],
		["away -> back in time", away, playing, [[&"back", "Ana"]]],
		["held -> back", held, back, [[&"back", "Ana"]]],
		["a filler bot -> a new player", filled, LobbyState.of_lobby(filler, {}), []],
		["nothing changed", playing, playing, []],
		["the first state heard", null, playing, []],
	]
	for case: Array in news_cases:
		_check("news/%s" % case[0], LobbyState.seat_news(case[1], case[2]), case[3])
	var lines: Array[Array] = [
		[[&"dropped", "Ana"], "Ana dropped. A bot takes over in 8 s"],
		[[&"bot_took", "Ana"], "A bot took Ana's place"],
		[[&"back", "Ana"], "Ana is back"],
	]
	for case: Array in lines:
		_check("news/line %s" % case[0][0], MatchLink.news_line(case[0], 8), case[1])

	# The dropped body's waiting input is replaced by a stop at the next tick.
	var waiting: Array[SimCommand] = [
		MoveCommand.move(3, Vector3(1.0, 0.0, 0.0), 41), MoveCommand.move(4, Vector3(0.0, 0.0, 1.0), 41),
		JumpCommand.jump(3, 42),
	]
	var stopped: Array[SimCommand] = MatchLink.stopped_for_absence(waiting, 3, 40)
	var described: Array[String] = []
	for command: SimCommand in stopped:
		var move: MoveCommand = command as MoveCommand
		described.append("%d %s %d" % [command.actor_id, move.intent if move != null else "jump", command.issued_tick])
	_check("drop/the absent body stops; others untouched", described,
		["4 (0.0, 0.0, 1.0) 41", "3 (0.0, 0.0, 0.0) 40"] as Array[String])

func _test_host_arranging() -> void:
	var locked_refusal: String = Lobby.LOCKED_REFUSAL
	var started: String = Lobby.STARTED_REFUSAL
	var cases: Array[Dictionary] = [
		{"name": "move to an empty seat", "players": 2, "fill": false,
			"steps": [["move", "p2", &"team_b", 1]], "answer": "", "seats": "a0=p1 a1=- b0=- b1=p2!"},
		{"name": "move to a bot seat, a bot refills the old one", "players": 2, "fill": true,
			"steps": [["move", "p2", &"team_b", 1]], "answer": "", "seats": "a0=p1 a1=bot b0=bot b1=p2!"},
		{"name": "move across families", "players": 2, "fill": false,
			"steps": [["move", "p2", &"team_a", 1]], "answer": "", "seats": "a0=p1 a1=p2! b0=- b1=-"},
		{"name": "move onto a person is refused", "players": 3, "fill": false,
			"steps": [["move", "p2", &"team_a", 1]], "answer": "taken by P3",
			"seats": "a0=p1 a1=p3 b0=p2 b1=-"},
		{"name": "move to a member the size does not have", "players": 2, "fill": false,
			"steps": [["move", "p2", &"team_b", 3]], "answer": "there is no such member at this team size",
			"seats": "a0=p1 a1=- b0=p2 b1=-"},
		{"name": "swap two players across families", "players": 3, "fill": false,
			"steps": [["swap", "p2", "p3"]], "answer": "", "seats": "a0=p1 a1=p2! b0=p3! b1=-"},
		{"name": "swap the host with a guest", "players": 2, "fill": false,
			"steps": [["swap", "p1", "p2"]], "answer": "", "seats": "a0=p2! a1=- b0=p1! b1=-"},
		{"name": "kick empties the seat", "players": 2, "fill": false,
			"steps": [["kick", "p2"]], "answer": "", "seats": "a0=p1 a1=- b0=- b1=-"},
		{"name": "a kicked player is not admitted again", "players": 2, "fill": false,
			"steps": [["kick", "p2"], ["admit", "p2"]], "answer": "refused", "seats": "a0=p1 a1=- b0=- b1=-"},
		{"name": "kick with bots on: a bot refills the seat", "players": 2, "fill": true,
			"steps": [["kick", "p2"]], "answer": "", "seats": "a0=p1 a1=bot b0=bot b1=bot"},
		{"name": "the host cannot kick itself", "players": 2, "fill": false,
			"steps": [["kick", "p1"]], "answer": "the host cannot be removed", "seats": "a0=p1 a1=- b0=p2 b1=-"},
		{"name": "lock marks every seated person picked", "players": 3, "fill": false,
			"steps": [["lock", true]], "answer": "", "seats": "a0=p1! a1=p3! b0=p2! b1=-"},
		{"name": "locked: a player's pick is refused", "players": 3, "fill": false,
			"steps": [["lock", true], ["choose", "p3", 1, &"team_b"]], "answer": locked_refusal,
			"seats": "a0=p1! a1=p3! b0=p2! b1=-"},
		{"name": "locked: a move is refused", "players": 2, "fill": false,
			"steps": [["lock", true], ["move", "p2", &"team_b", 1]], "answer": locked_refusal,
			"seats": "a0=p1! a1=- b0=p2! b1=-"},
		{"name": "locked: a swap is refused", "players": 2, "fill": false,
			"steps": [["lock", true], ["swap", "p1", "p2"]], "answer": locked_refusal,
			"seats": "a0=p1! a1=- b0=p2! b1=-"},
		{"name": "unlock lets a move through", "players": 2, "fill": false,
			"steps": [["lock", true], ["lock", false], ["move", "p2", &"team_b", 1]], "answer": "",
			"seats": "a0=p1! a1=- b0=- b1=p2!"},
		{"name": "locked: a new player may still join", "players": 1, "fill": false,
			"steps": [["lock", true], ["admit", "p2"]], "answer": "seated", "seats": "a0=p1! a1=- b0=p2 b1=-"},
		{"name": "locked: the Random draw at Start moves nobody", "players": 4, "fill": false,
			"steps": [["lock", true], ["draw"]], "answer": "", "seats": "a0=p1! a1=p3! b0=p2! b1=p4!"},
		{"name": "started: move refused", "players": 2, "fill": false,
			"steps": [["begin"], ["move", "p2", &"team_b", 1]], "answer": started, "seats": "a0=p1 a1=- b0=p2 b1=-"},
		{"name": "started: swap refused", "players": 2, "fill": false,
			"steps": [["begin"], ["swap", "p1", "p2"]], "answer": started, "seats": "a0=p1 a1=- b0=p2 b1=-"},
		{"name": "started: kick refused", "players": 2, "fill": false,
			"steps": [["begin"], ["kick", "p2"]], "answer": started, "seats": "a0=p1 a1=- b0=p2 b1=-"},
		{"name": "started: lock refused", "players": 2, "fill": false,
			"steps": [["begin"], ["lock", true]], "answer": started, "seats": "a0=p1 a1=- b0=p2 b1=-"},
	]
	for case: Dictionary in cases:
		var lobby: Lobby = _sized(2, true)
		for i: int in case["players"]:
			var who: String = "p%d" % (i + 1)
			lobby.admit(who, SessionTransport.HOST_PEER if i == 0 else 10 + i, who.to_upper(), 0)
		if case["fill"]:
			_fill_bots(lobby)
		lobby.bots_enabled = case["fill"]
		var answer: String = ""
		for step: Array in case["steps"]:
			match String(step[0]):
				"move":
					answer = lobby.host_move(step[1], step[2], step[3])
				"swap":
					answer = lobby.host_swap(step[1], step[2])
				"kick":
					answer = lobby.kick(step[1])
				"lock":
					answer = lobby.set_locked(step[1])
				"choose":
					answer = lobby.choose(step[1], step[2], step[3])
				"admit":
					var who: String = step[1]
					answer = "seated" if lobby.admit(who, 40, who.to_upper(), 0).seat != null else "refused"
				"begin":
					lobby.begin()
					answer = ""
				"draw":
					var rng: RandomNumberGenerator = RandomNumberGenerator.new()
					rng.seed = 7
					lobby.resolve_random(rng)
					answer = ""
		if lobby.bots_enabled:
			_fill_bots(lobby)
		_check("arrange/%s: answer" % case["name"], answer, case["answer"])
		_check("arrange/%s: seats" % case["name"], _seats_line(lobby), case["seats"])

	# The Join box's clipboard check (`LobbyCode.looks_valid`).
	var real: String = LobbyCode.encode(SessionHandle.new(&"enet", "192.168.1.20:24545"))
	var bad_char: String = real.left(real.length() - 1) + "U"
	var sloppy: String = "  %s  " % real.to_lower().replace("-", " - ")
	var codes: Array[Array] = [
		["a real code", real, true],
		["the same, lower case, spaced dashes, padded", sloppy, true],
		["without its dashes", real.replace("-", ""), true],
		["empty", "", false],
		["a word", "hello", false],
		["one character outside the alphabet", bad_char, false],
		["a sentence pasted by mistake", "see you at 8!", false],
	]
	for case: Array in codes:
		_check("clipboard/%s" % case[0], LobbyCode.looks_valid(case[1]), case[2])

	# The HELLO frame carries the typed name (PT11-7), cleaned; the old layout
	# (the bare token) and a name past the limit are refused.
	var hello: PackedByteArray = MatchChannel.body_of(MatchChannel.frame_hello("tok-123", " Sam!2 "))
	_check("hello/token", MatchChannel.token_of(hello), "tok-123")
	_check("hello/name cleaned", MatchChannel.player_of(hello), "Sam2")
	var nameless: PackedByteArray = MatchChannel.body_of(MatchChannel.frame_hello("tok-123"))
	_check("hello/no name", [MatchChannel.token_of(nameless), MatchChannel.player_of(nameless)], ["tok-123", ""])
	_check("hello/the bare old token is refused", MatchChannel.token_of("tok-123".to_utf8_buffer()), "")
	var long_name: PackedByteArray = nameless.duplicate()
	long_name.resize(nameless.size() + LobbyState.MAX_PLAYER_BYTES + 1)
	_check("hello/a name past the limit is refused", MatchChannel.token_of(long_name), "")
	_check("hello/kick is its own tag", MatchChannel.tag_of(MatchChannel.frame_kick()), MatchChannel.TAG_KICK)

## Fills every open seat with a filler bot, as the host's bot fill does.
func _fill_bots(lobby: Lobby) -> void:
	var open: Array[int] = []
	for seat: LobbySeat in lobby.seats:
		if seat.is_open():
			open.append(seat.actor_id)
	lobby.note_fill(open, "")

## 400 draws per case, each case deterministic (seeded), so a band miss is a
## real bias and never a flake. "start": a fresh lobby and generator per draw,
## seeded 1..400, as each solo game or hosted lobby does. "rematch": one lobby
## and one generator through 400 rematches, as one session of "Play again" does
## (before PT6-1 a rematch never drew again: the same member 400 times).
func _test_random_is_fair() -> void:
	# One player on Random, at every size: each member about as often.
	for size: int in [2, 3, 4]:
		var counts: Dictionary = {}
		for seed_value: int in range(1, DRAWS + 1):
			var lobby: Lobby = _sized(size, true)
			lobby.admit("p1", 0, "P1", 0)
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = seed_value
			lobby.resolve_random(rng)
			lobby.begin()
			var slot: int = lobby.seat_of("p1").slot
			counts[slot] = counts.get(slot, 0) + 1
		_check("random/start %dv%d: each member in band %s (%s)" % [size, size, FAIR_BAND[size], counts],
			_in_band(counts, size), true)

	# Two players on Random in one family (p1 and p3 on team_a): each in band,
	# never on one seat.
	var first: Dictionary = {}
	var second: Dictionary = {}
	var shared: int = 0
	for seed_value: int in range(1, DRAWS + 1):
		var lobby: Lobby = _sized(4, true)
		for identity: String in ["p1", "p2", "p3"]:
			lobby.admit(identity, 0, identity.to_upper(), 0)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_value
		lobby.resolve_random(rng)
		var a: LobbySeat = lobby.seat_of("p1")
		var b: LobbySeat = lobby.seat_of("p3")
		if a == b or a.team != &"team_a" or b.team != &"team_a":
			shared += 1
		first[a.slot] = first.get(a.slot, 0) + 1
		second[b.slot] = second.get(b.slot, 0) + 1
	_check("random/two on one family: never one seat", shared, 0)
	_check("random/two on one family: first in band (%s)" % first, _in_band(first, 4), true)
	_check("random/two on one family: second in band (%s)" % second, _in_band(second, 4), true)

	# One session of rematches, solo with bots: every rematch is a new draw, the
	# player stays the family's one human and the bots refill the rest.
	var session: Lobby = _sized(4, true)
	session.admit("p1", 0, "P1", 0)
	var draws: RandomNumberGenerator = RandomNumberGenerator.new()
	draws.seed = 20261202
	session.resolve_random(draws)
	session.begin()
	_fill_bots(session)
	var by_rematch: Dictionary = {}
	var broken: int = 0
	for rematch: int in DRAWS:
		session.redraw_random(draws)
		_fill_bots(session)
		var humans: int = 0
		var bots: int = 0
		for seat: LobbySeat in session.seats:
			humans += 1 if seat.occupancy == LobbySeat.Occupancy.HUMAN else 0
			bots += 1 if seat.occupancy == LobbySeat.Occupancy.BOT else 0
		var mine: LobbySeat = session.seat_of("p1")
		if humans != 1 or bots != 7 or mine == null or mine.team != &"team_a":
			broken += 1
			continue
		by_rematch[mine.slot] = by_rematch.get(mine.slot, 0) + 1
	_check("random/rematches: one human, seven bots, every time", broken, 0)
	_check("random/rematches: each member in band (%s)" % by_rematch, _in_band(by_rematch, 4), true)

	# A rematch never moves a picked member or a seat held for an absent player,
	# and only draws between matches (never while gathering).
	var kept: Lobby = _sized(4, true)
	kept.admit("p1", 11, "P1", 0)
	kept.admit("p2", 12, "P2", 0)
	kept.admit("p3", 13, "P3", 0, 2)
	kept.admit("p5", 15, "P5", 0)
	var rng_kept: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_kept.seed = 7
	kept.redraw_random(rng_kept)
	_check("random/no rematch draw while gathering", _where(kept, "p1"), "0")
	kept.resolve_random(rng_kept)
	kept.begin()
	var held_slot: int = kept.seat_of("p5").slot
	kept.note_absence(15, 100)
	kept.advance(100 + GRACE)
	var moved_pick: int = 0
	var moved_held: int = 0
	for rematch: int in 50:
		kept.redraw_random(rng_kept)
		_fill_bots(kept)
		moved_pick += 0 if _where(kept, "p3") == "2!" else 1
		var held: LobbySeat = kept.seat_of("p5")
		moved_held += 0 if held != null and held.slot == held_slot and held.is_being_held() else 1
	_check("random/a rematch keeps a picked member", moved_pick, 0)
	_check("random/a rematch keeps a seat held for an absent player", moved_held, 0)

# ---- 9. player names (PT5-1) ----

## The one cleaning rule, numbering a name another player already shows, the
## name in a guest's lobby frame, and a returning player keeping theirs.
func _test_player_names() -> void:
	# typed, cleaned
	var cleaning: Array[Array] = [
		["", ""],
		["Sam", "Sam"],
		["Abcdefghijklmnop", "Abcdefghijklmnop"],  # 16: kept whole
		["Abcdefghijklmnopq", "Abcdefghijklmnop"],  # 17: cut to 16
		["Sam2 4ever", "Sam2 4ever"],  # digits kept
		["S@m!#$%^&*()_+=", "Sm"],  # symbols stripped
		["Sam" + char(0x1F600), "Sam"],  # emoji stripped
		["Zoë Ångström", "Zoë Ångström"],  # accents kept
		["     ", ""],  # only spaces
		["O'Neil-Smith", "O'Neil-Smith"],  # apostrophe and hyphen kept
		["  Sam    Lee  ", "Sam Lee"],  # runs collapsed, ends trimmed
		["Abcdefghijklmno pq", "Abcdefghijklmno"],  # the cut lands on a space: trimmed
	]
	for case: Array in cleaning:
		_check("player name/clean '%s'" % case[0], LobbyState.clean_player(case[0]), case[1])

	# typed in arrival order, shown names afterwards (the host numbers them)
	var dupes: Array[Array] = [
		["two Sams", ["Sam", "Sam"], ["Sam", "Sam 2"]],
		["three Sams", ["Sam", "Sam", "Sam"], ["Sam", "Sam 2", "Sam 3"]],
		["case does not matter", ["Sam", "SAM"], ["Sam", "SAM 2"]],
		["empty is Player", ["", "", "Ana"], ["Player", "Player 2", "Ana"]],
		["cleaned before comparing", ["Sam", " S@am "], ["Sam", "Sam 2"]],
	]
	for case: Array in dupes:
		var lobby: Lobby = _lobby()
		var typed: Array = case[1]
		var shown: Array = []
		for i: int in typed.size():
			lobby.admit("p%d" % (i + 1), 11 + i, LobbyState.DEFAULT_PLAYER, 0)
			lobby.rename("p%d" % (i + 1), typed[i])
		for i: int in typed.size():
			shown.append(lobby.seat_of("p%d" % (i + 1)).display_name)
		_check("player name/%s" % case[0], shown, case[2])
	var self_rename: Lobby = _lobby()
	self_rename.admit("p1", 11, "Sam", 0)
	_check("player name/saying your own name again is not a duplicate", self_rename.rename("p1", "Sam"), "Sam")
	_check("player name/an unseated identity is not renamed", self_rename.rename("nobody", "Sam"), "")

	# Version 3 frames carry the guest's name (a request, a names update, a hello).
	var asked: LobbyState = LobbyState.decode(LobbyState.request(1, "Sam").encode())
	_check("player name/a request carries the name", [asked.wanted, asked.player], [1, "Sam"])
	var said: LobbyState = LobbyState.decode(LobbyState.introduce("Alex").encode())
	_check("player name/an introduction asks for nothing else",
		[said.wanted, said.player], [LobbyState.PLAYER_ONLY, "Alex"])
	var family: Dictionary[StringName, String] = {&"team_a": "Smith"}
	var named: LobbyState = LobbyState.decode(LobbyState.of_names(family, "B0b!!").encode())
	_check("player name/a names update carries the name, cleaned", named.player, "B0b")
	var host_copy: Lobby = _lobby()
	host_copy.admit("p1", 11, "Sam", 0)
	host_copy.admit("p2", 12, "Player", 0)
	host_copy.rename("p2", "Sam")
	var no_names: Dictionary[StringName, String] = {}
	var heard: LobbyState = LobbyState.decode(LobbyState.of_lobby(host_copy, no_names).encode())
	_check("player name/the host's copy shows the numbered name",
		heard.seat_at(&"team_b", 0).name, "Sam 2")
	_check("player name/the host's copy carries no player of its own", heard.player, "")

	# A rejoin keeps the name: the host re-admits a returning identity with no
	# name, and the guest saying it again is not a duplicate of itself.
	var rejoin: Lobby = _lobby()
	rejoin.admit("p1", 11, "Player", 0)
	rejoin.rename("p1", "Sam")
	rejoin.admit("p2", 12, "Player", 0)
	rejoin.note_absence(11, 100)
	rejoin.advance(100 + GRACE)
	_check("player name/a name held for an absent player is taken", rejoin.rename("p2", "sam"), "sam 2")
	rejoin.admit("p1", 31, "", 500)
	_check("player name/a rejoin keeps the name", rejoin.seat_of("p1").display_name, "Sam")
	_check("player name/and saying it again keeps it", rejoin.rename("p1", "Sam"), "Sam")

# ---- 12. ping (PT15-5) ----

## The ping rules (bands, the in-match notice, when the host sends the lobby
## again), the seat tag in the lobby, and the host's lobby_view reading the
## loopback's set round trips per seat, through the wire and back.
func _test_ping() -> void:
	var bands: Array[Array] = [
		[-1, MatchLink.PingBand.UNKNOWN], [0, MatchLink.PingBand.GOOD], [79, MatchLink.PingBand.GOOD],
		[80, MatchLink.PingBand.FAIR], [149, MatchLink.PingBand.FAIR], [150, MatchLink.PingBand.POOR],
		[900, MatchLink.PingBand.POOR],
	]
	for row: Array in bands:
		_check("ping/band of %d ms" % row[0], MatchLink.ping_band(row[0]), row[1])
	_check("ping/band colours", [MatchLink.ping_colour(MatchLink.PingBand.GOOD), MatchLink.ping_colour(
		MatchLink.PingBand.FAIR), MatchLink.ping_colour(MatchLink.PingBand.POOR),
		MatchLink.ping_colour(MatchLink.PingBand.UNKNOWN)],
		[UiTheme.CASH_GREEN, UiTheme.MUSTARD, UiTheme.ERROR, UiTheme.GREY])
	_check("ping/texts", [MatchLink.ping_text(42), MatchLink.ping_text(-1)], ["42 ms", "—"])
	_check("ping/shown only with another machine",
		[MatchLink.ping_shows(MatchLink.Role.LOCAL), MatchLink.ping_shows(MatchLink.Role.HOST),
		MatchLink.ping_shows(MatchLink.Role.GUEST)], [false, true, true])
	# [ms, loss, bad?]
	var bad: Array[Array] = [[199, 0.0, false], [200, 0.0, false], [201, 0.0, true], [-1, 0.0, false],
		[50, 0.01, false], [50, 0.02, false], [50, 0.03, true]]
	for row: Array in bad:
		_check("ping/bad at %d ms, %.2f lost" % [row[0], row[1]], MatchLink.ping_bad(row[0], row[1]), row[2])
	# [bad for s, last notice s ago (-1 never), due?]
	var due: Array[Array] = [[1.9, -1.0, false], [2.0, -1.0, true], [2.1, -1.0, true], [2.1, 9.9, false],
		[2.1, 10.0, true], [0.0, 30.0, false]]
	for row: Array in due:
		_check("ping/notice due after %.1f s bad, last %.1f s ago" % [row[0], row[1]],
			MatchLink.ping_notice_due(row[0], row[1]), row[2])
	_check("ping/notice words", [MatchLink.ping_notice_text(240, 0.0), MatchLink.ping_notice_text(60, 0.05),
		MatchLink.ping_notice_text(240, 0.05), MatchLink.ping_notice_text(60, 0.0)],
		["Slow connection (240 ms)", "Losing packets", "Slow connection (240 ms)", ""])

	# The resend rule: seats matched by family and slot.
	var before: LobbyState = LobbyState.new()
	var after: LobbyState = LobbyState.new()
	for state: LobbyState in [before, after]:
		state.seats.append(LobbyState.Seat.make(&"team_a", 0, LobbyState.Occupant.HUMAN, true, "Host"))
		state.seats.append(LobbyState.Seat.make(&"team_b", 0, LobbyState.Occupant.HUMAN, true, "Sam"))
		state.seats.append(LobbyState.Seat.make(&"team_b", 1, LobbyState.Occupant.BOT, false, ""))
	before.seats[1].ping_ms = 60
	# [Sam's ping now, resend?]
	var resend: Array[Array] = [[60, false], [63, false], [64, false], [65, true], [56, false], [55, true],
		[79, true], [-1, true]]
	for row: Array in resend:
		after.seats[1].ping_ms = row[0]
		_check("ping/resend when 60 ms becomes %d" % row[0], MatchLink.ping_needs_resend(before, after), row[1])
	before.seats[1].ping_ms = 78
	after.seats[1].ping_ms = 81
	_check("ping/resend on a band change under 5 ms", MatchLink.ping_needs_resend(before, after), true)
	_check("ping/resend with nothing sent before", MatchLink.ping_needs_resend(null, after), true)
	_check("ping/no resend of nothing", MatchLink.ping_needs_resend(before, null), false)

	# The seat tag in the lobby panel.
	var human: LobbyState.Seat = LobbyState.Seat.make(&"team_a", 1, LobbyState.Occupant.HUMAN, true, "Sam")
	human.ping_ms = 160
	var tags: Array = [
		LobbyPanel.seat_ping(human, false, -1),
		LobbyPanel.seat_ping(human, true, 30),
		LobbyPanel.seat_ping(human, true, -1),
		LobbyPanel.seat_ping(LobbyState.Seat.make(&"team_a", 0, LobbyState.Occupant.BOT, false, ""), false, 30),
		LobbyPanel.seat_ping(LobbyState.Seat.make(&"team_a", 2, LobbyState.Occupant.EMPTY, false, ""), false, 30),
	]
	var tags_seen: Array[String] = []
	for tag: Dictionary in tags:
		tags_seen.append("%s/%s" % [tag["text"], (tag["colour"] as Color).to_html(false)])
	_check("ping/seat tags (other player, mine as a guest, mine as the host, bot, empty)", tags_seen, [
		"160 ms/%s" % UiTheme.ERROR.to_html(false), "30 ms/%s" % UiTheme.CASH_GREEN.to_html(false),
		"/%s" % UiTheme.GREY.to_html(false), "BOT/%s" % UiTheme.GREY.to_html(false),
		"/%s" % UiTheme.GREY.to_html(false)])

	# The host's lobby_view: each guest's round trip from the transport, the host's
	# own seat and the bot unknown; through the wire as a guest hears it.
	var host_end: LoopbackTransport = LoopbackTransport.new()
	var handle: SessionHandle = host_end.host_session()
	var guest_one: LoopbackTransport = LoopbackTransport.new()
	var guest_two: LoopbackTransport = LoopbackTransport.new()
	guest_one.join_session(handle)
	guest_two.join_session(handle)
	for end: LoopbackTransport in [host_end, guest_one, guest_two]:
		end.poll()
	_check("ping/the loopback reads 0 ms when nothing is set", host_end.round_trip_ms(guest_one.local_peer()), 0)
	_check("ping/the loopback knows no stranger", host_end.round_trip_ms(9), -1)
	host_end.fake_round_trip_ms[guest_one.local_peer()] = 42
	host_end.fake_round_trip_ms[guest_two.local_peer()] = 180
	host_end.fake_packet_loss[guest_two.local_peer()] = 0.04
	guest_one.fake_round_trip_ms[SessionTransport.HOST_PEER] = 95
	var lobby: Lobby = _lobby(true)
	lobby.admit("host", SessionTransport.HOST_PEER, "Host", 0, 0)
	# Families alternate as players arrive: host team_a, Ana team_b, Ben team_a.
	lobby.admit("p2", guest_one.local_peer(), "Ana", 0, 0)
	lobby.admit("p3", guest_two.local_peer(), "Ben", 0, 1)
	lobby.note_fill([4] as Array[int], "")
	var host_link: MatchLink = MatchLink.new()
	host_link.role = MatchLink.Role.HOST
	host_link.identity = "host"
	host_link.lobby = lobby
	host_link.transport = host_end
	var heard: LobbyState = LobbyState.decode(host_link.lobby_view().encode())
	var pings: Array[String] = []
	if heard != null:
		for seat: LobbyState.Seat in heard.seats:
			pings.append("%s/%d:%s:%d" % [seat.team, seat.slot, seat.name, seat.ping_ms])
	_check("ping/the host's lobby view through the wire", pings, [
		"team_a/0:Host:-1", "team_a/1:Ben:180", "team_b/0:Ana:42", "team_b/1::-1"])
	_check("ping/the host's HUD shows its worst guest",
		[host_link.shown_ping_ms(), snappedf(host_link.shown_packet_loss(), 0.001)], [180, 0.04])
	var guest_link: MatchLink = MatchLink.new()
	guest_link.role = MatchLink.Role.GUEST
	guest_link.transport = guest_one
	_check("ping/a guest's HUD shows its own to the host", guest_link.shown_ping_ms(), 95)
	var solo: MatchLink = MatchLink.new()
	_check("ping/nothing solo", [solo.shown_ping_ms(), solo.follow_ping(5000)], [-1, ""])
	for end: LoopbackTransport in [guest_one, guest_two, host_end]:
		end.close()

# ---- 13. empty seats and empty families (PT16-2) ----

## A 4v4's eight bodies, two families of four, and a lobby seated from them.
func _four_a_side(allow_bots: bool) -> Array:
	var world: SimWorld = SimWorld.new(1)
	for team_id: StringName in [&"team_a", &"team_b"]:
		for slot: int in 4:
			var actor: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.ACTOR)
			actor.team = team_id
			actor.slot = slot
			world.add_entity(actor)
	var lobby: Lobby = Lobby.create(GRACE, allow_bots)
	lobby.seat_roster(world)
	return [world, lobby]

## Start is refused while a family has nobody (bots off), allowed once someone
## moves or bots are on; with bots off only the seated people's bodies stay; no
## draw and no late arrival lands on a body the match started without.
func _test_empty_seats() -> void:
	var refused: StringName = Lobby.START_EMPTY_FAMILY
	# [case, bots on, host moves after joining as [identity, team, slot], refusal]
	var starts: Array[Array] = [
		["one per family", false, [], &""],
		["both on one family", false, [["p2", &"team_a", 1]], refused],
		["both on one family, bots on", true, [["p2", &"team_a", 1]], &""],
		["moved back", false, [["p2", &"team_a", 1], ["p2", &"team_b", 2]], &""],
	]
	for row: Array in starts:
		var lobby: Lobby = _four_a_side(row[1])[1]
		lobby.admit("p1", 11, "Ana", 0)
		lobby.admit("p2", 12, "Ben", 0)
		for move: Array in row[2]:
			lobby.host_move(move[0], move[1], move[2])
		_check("empty seats/start: %s" % row[0], lobby.start_refusal(), row[3])
	var alone: Lobby = _four_a_side(false)[1]
	alone.admit("p1", 11, "Ana", 0)
	_check("empty seats/start: the host alone, bots off", alone.start_refusal(), refused)
	alone.bots_enabled = true
	_check("empty seats/start: the host alone, bots on", alone.start_refusal(), &"")
	# A seat a bot holds for a player who dropped still counts as theirs.
	var held: Lobby = _four_a_side(false)[1]
	held.admit("p1", 11, "Ana", 0)
	held.admit("p2", 12, "Ben", 0)
	held.note_absence(12, 0)
	held.advance(GRACE)
	_check("empty seats/start: a held seat counts", held.start_refusal(), &"")
	# The guest hears it: the host's view says so, through the wire.
	var host_link: MatchLink = MatchLink.new()
	host_link.role = MatchLink.Role.HOST
	for blocked: bool in [false, true]:
		var shown: Lobby = _four_a_side(false)[1]
		shown.admit("p1", 11, "Ana", 0)
		if not blocked:
			shown.admit("p2", 12, "Ben", 0)
		host_link.lobby = shown
		var heard: LobbyState = LobbyState.decode(host_link.lobby_view().encode())
		_check("empty seats/a guest hears start blocked %s" % blocked,
			heard.start_blocked if heard != null else null, blocked)

	# Bots off, one person a family in a 4v4: two bodies, six removed at the start.
	var made: Array = _four_a_side(false)
	var world: SimWorld = made[0]
	var lobby: Lobby = made[1]
	lobby.admit("p1", 11, "Ana", 0)
	lobby.admit("p2", 12, "Ben", 0)
	var seated: Array[int] = [lobby.seat_of("p1").actor_id, lobby.seat_of("p2").actor_id]
	seated.sort()
	var roster: Array[int] = lobby.body_roster([])
	_check("empty seats/the roster is the seated people", roster, seated)
	_check("empty seats/the rest have no body", lobby.bodiless.size(), 6)
	MatchFlowSystem.keep_roster(world, MatchCommand.start(0, 0, roster))
	_check("empty seats/bots off spawns only seated bodies", world.actor_ids(), seated)
	var everyone: Lobby = _four_a_side(true)[1]
	everyone.admit("p1", 11, "Ana", 0)
	var bots: Array[int] = []
	for seat: LobbySeat in everyone.seats:
		if seat.identity == "":
			bots.append(seat.actor_id)
	_check("empty seats/a full match carries no roster", [everyone.body_roster(bots), everyone.bodiless],
		[[], []])
	var untouched: SimWorld = _four_a_side(true)[0]
	MatchFlowSystem.keep_roster(untouched, MatchCommand.start(0, 0, [] as Array[int]))
	_check("empty seats/no roster keeps every body", untouched.actor_ids().size(), 8)

	# Rematches: a Random player is never drawn onto a body that is gone.
	lobby.begin()
	var draws: RandomNumberGenerator = RandomNumberGenerator.new()
	var stayed: bool = true
	for draw_seed: int in 30:
		draws.seed = draw_seed
		lobby.redraw_random(draws)
		stayed = stayed and roster.has(lobby.seat_of("p1").actor_id) \
			and roster.has(lobby.seat_of("p2").actor_id)
	_check("empty seats/a rematch draw stays on bodies", stayed, true)
	# Nor does a player arriving mid-match.
	var late: LobbyEvent = lobby.admit("p3", 13, "Cal", 0)
	_check("empty seats/a late arrival gets no bodiless seat", [late.kind, late.reason],
		[LobbyEvent.Kind.SEAT_FREED, Lobby.NO_BODY_REFUSAL])
