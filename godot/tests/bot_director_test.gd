extends SceneTree
## Rule regressions for BotDirector and BotCrew. See godot/CLAUDE.md.
##
##   godot --headless --path godot --script res://tests/bot_director_test.gd
##
## Three properties are load-bearing and everything else here is ordinary:
##
##   1. Bots are REMOVABLE WITHOUT TRACE. A match with none must be
##      indistinguishable from one where they were never written. Proved by
##      digest equality, and by a scan asserting no rule mentions is_bot.
##   2. Behaviour is CONTENT. Two profiles must produce two different bots from
##      the same code and the same situation.
##   3. Filling a lobby is FAIR. A bot may never be the reason one side is
##      bigger, and declining to add one is a legitimate outcome.

const EXPECTED_CHECKS: int = 134 # 87 + 9 PT14-1 match seed + 14 PT14-8 plans + 12 difficulty + 12 PT16-1

const RADIUS: float = 10.0
const FLOOR_TOP: float = 10.0

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== BotDirector + BotCrew ===")
	_test_removability()
	_test_symmetric_fill()
	_test_profile_drives_choice()
	_test_decisions()
	_test_arrival()
	_test_takeover()
	_test_intent_survives_a_countdown()
	_test_pursuit()
	_test_match_seed()
	_test_team_plans()
	_test_difficulty()
	_test_people_keep_their_bodies()

	# Counted BEFORE the guard's own failure is added, or a suite that skipped a
	# case reports the total it was supposed to reach and reads as a paradox.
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

## An open hall with a cash room at each end, plus any extra walls a case wants.
func _world(team_size: int = 1, extra: Array[AABB] = []) -> SimWorld:
	var collision: WorldCollisionDef = WorldCollisionDef.new()
	collision.is_fixture = true # a rig, not a level
	collision.bounds = AABB(Vector3(0, 0, 0), Vector3(400, 100, 200))
	var blockers: Array[AABB] = [AABB(Vector3(0, 0, 0), Vector3(400, FLOOR_TOP, 200))]
	blockers.append_array(extra)
	collision.blockers = blockers

	var vault_a: ZoneDef = _zone(&"vault_a", ZoneDef.Role.CASH_ROOM, &"team_a",
		AABB(Vector3(0, 0, 0), Vector3(100, 100, 200)))
	var yard: ZoneDef = _zone(&"yard", ZoneDef.Role.HOME, &"team_a",
		AABB(Vector3(100, 0, 0), Vector3(200, 100, 200)))
	var vault_b: ZoneDef = _zone(&"vault_b", ZoneDef.Role.CASH_ROOM, &"team_b",
		AABB(Vector3(300, 0, 0), Vector3(100, 100, 200)))

	var team_a: TeamDef = TeamDef.new()
	team_a.id = &"team_a"
	team_a.home_zone = &"vault_a"
	team_a.spawn_points = _spawns(50.0)
	var team_b: TeamDef = TeamDef.new()
	team_b.id = &"team_b"
	team_b.home_zone = &"vault_b"
	team_b.spawn_points = _spawns(350.0)

	var tuning: TuningDef = TuningDef.new()
	tuning.actor_radius = RADIUS
	tuning.step_up_height = 30.0
	tuning.gravity = 0.0

	var mode: GameModeDef = GameModeDef.new()
	mode.team_size = team_size

	var zones: Array[ZoneDef] = [vault_a, yard, vault_b]
	var teams: Array[TeamDef] = [team_a, team_b]
	var world: SimWorld = SimWorld.new(20260802)
	if not world.configure(mode, tuning, zones, teams, collision):
		_failed += 1
		_failures.append("fixture: world refused its content - %s"
			% ", ".join(world.content_failures))
	world.add_system(MovementSystem.new())
	world.match_phase = SimWorld.MatchPhase.PLAYING
	world.populate_roster()
	return world

func _zone(id: StringName, role: ZoneDef.Role, owner: StringName, bounds: AABB) -> ZoneDef:
	var zone: ZoneDef = ZoneDef.new()
	zone.id = id
	zone.role = role
	zone.owner_team = owner
	zone.bounds = bounds
	return zone

func _spawns(x: float) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for slot: int in 3:
		points.append(Vector3(x, FLOOR_TOP + RADIUS, 40.0 + 40.0 * float(slot)))
	return points

func _profile() -> BotProfileDef:
	var profile: BotProfileDef = BotProfileDef.new()
	# No hesitation, so a case can read a decision on the tick it is made rather
	# than stepping the world far enough for the reaction delay to elapse.
	profile.reaction_delay_seconds = 0.0
	profile.choice_noise = 0.0
	profile.steer_wobble = 0.0
	return profile

func _crew(world: SimWorld) -> BotCrew:
	return BotCrew.create(_profile(), NavGraph.of(world.surface), 99)

# ---- 1. removable without trace ----

func _test_removability() -> void:
	# The whole claim, stated as an equality: a world driven by an empty crew is
	# byte-identical to one that never heard of BotCrew.
	var bare: SimWorld = _world()
	for i: int in 30:
		bare.step([])

	var crewed: SimWorld = _world()
	var empty: BotCrew = _crew(crewed)
	for i: int in 30:
		crewed.step(empty.drain(crewed, crewed.tick))
	_check("removable/an empty crew changes nothing", crewed.state_digest(), bare.state_digest())
	_check("removable/and really is empty", empty.is_empty(), true)

	# Teeth. If a filled crew also produced an identical digest, the check above
	# would be measuring nothing.
	var driven: SimWorld = _world()
	var manned: BotCrew = _crew(driven)
	manned.fill_lobby(driven, [], 2)
	for i: int in 30:
		driven.step(manned.drain(driven, driven.tick))
	_check("removable/while a bot present does change it",
		driven.state_digest() != bare.state_digest(), true)

	# is_bot is a label, not state. Its absence from the digest is what lets a
	# takeover happen mid-match without a desync.
	var labelled: SimWorld = _world()
	var before: String = labelled.state_digest()
	for actor_id: int in labelled.actor_ids():
		labelled.get_entity(actor_id).is_bot = true
	_check("removable/is_bot is invisible to the digest", labelled.state_digest(), before)

	# Constructing a director must not draw from the world's stream. fork()
	# would have, and every roll in the match after it would shift.
	var untouched: SimWorld = _world()
	var rng_before: int = untouched.rng.state
	BotDirector.for_actor(untouched.actor_ids()[0], _profile(), NavGraph.of(untouched.surface), 7)
	_check("removable/a director does not disturb the world rng",
		untouched.rng.state, rng_before)

	_check("removable/no rule branches on is_bot", _rules_mentioning_is_bot(), PackedStringArray())

## Scans every rule module for the flag. Automated because the guarantee is
## exactly the kind that decays quietly: one `if actor.is_bot` inside a system
## would give bots a privilege, and nothing else in this suite would notice.
func _rules_mentioning_is_bot() -> PackedStringArray:
	var offenders: PackedStringArray = PackedStringArray()
	for directory: String in ["res://sim/systems", "res://sim/core", "res://content"]:
		for path: String in _scripts_under(directory):
			# sim_entity.gd declares the field and copies it; that is the
			# storage, not a decision made on it.
			if path.ends_with("sim_entity.gd"):
				continue
			var text: String = FileAccess.get_file_as_string(path)
			if text.contains("is_bot"):
				offenders.append(path)
	return offenders

func _scripts_under(directory: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for entry: String in DirAccess.get_files_at(directory):
		if entry.ends_with(".gd"):
			found.append("%s/%s" % [directory, entry])
	for entry: String in DirAccess.get_directories_at(directory):
		found.append_array(_scripts_under("%s/%s" % [directory, entry]))
	return found

# ---- PT16-1: a seat with a person is never driven ----

## A host link over a 2v2 fixture world: the host and one guest admitted, bots on
## or off. Returns [link, host actor, guest actor].
func _hosted(bots: bool) -> Array:
	var world: SimWorld = _world(2)
	var lobby: Lobby = Lobby.create(0, bots)
	lobby.seat_roster(world)
	var host_seat: LobbySeat = lobby.admit("host", SessionTransport.HOST_PEER, "Host", 0).seat
	var guest_seat: LobbySeat = lobby.admit("guest", 7, "Ana", 0).seat
	var link: MatchLink = MatchLink.new()
	link.role = MatchLink.Role.HOST
	link.identity = "host"
	link.lobby = lobby
	link.crew = _crew(world)
	link._authoritative = world
	return [link, host_seat.actor_id if host_seat != null else -1,
		guest_seat.actor_id if guest_seat != null else -1]

## Who drives what, as "host:<bot?> guest:<bot?> bots:<n>".
func _driven(link: MatchLink, host_actor: int, guest_actor: int) -> String:
	return "host:%s guest:%s bots:%d" % [link.crew.drives(host_actor), link.crew.drives(guest_actor),
		link.crew.count()]

## The user's playtest 16: with "Fill empty seats with bots" on, a bot drove the
## guest's body all match, because the game's own fill listed only the host's seats.
func _test_people_keep_their_bodies() -> void:
	# Teeth: the raw fill handed only the host's seat takes the guest's body.
	var raw: Array = _hosted(true)
	var raw_link: MatchLink = raw[0]
	raw_link.crew.fill_lobby(raw_link._authoritative, [raw[1]] as Array[int], 4)
	_check("people/teeth: a fill told only of the host's seat takes the guest's body",
		raw_link.crew.drives(raw[2]), true)

	# The game's fill at Start (host's own seats only), through the link.
	var start: Array = _hosted(true)
	var link: MatchLink = start[0]
	_check("people/guest seated on the other family", link._authoritative.get_entity(start[1]).team
		!= link._authoritative.get_entity(start[2]).team, true)
	link.fill_bots([start[1]] as Array[int])
	_check("people/the Start fill leaves both people's bodies alone",
		_driven(link, start[1], start[2]), "host:false guest:false bots:2")
	# A second fill (the F3 switch, or Start after the lobby's own refill) adds none.
	link.fill_bots([start[1]] as Array[int])
	_check("people/a second fill adds nothing", _driven(link, start[1], start[2]),
		"host:false guest:false bots:2")
	# Even the raw fill, once the link has reserved the seats.
	link.crew.fill_lobby(link._authoritative, [] as Array[int], 4)
	_check("people/a raw fill after the link reserved the seats", link.crew.drives(start[2]), false)

	# After the fill the guest moves onto a bot's seat on the host's family: the bot
	# lets go, and the seat the guest left gets one.
	var host_team: StringName = link._authoritative.get_entity(start[1]).team
	var guest_team: StringName = link._authoritative.get_entity(start[2]).team
	var guest_slot: int = link._authoritative.get_entity(start[2]).slot
	var bot_seat: LobbySeat = null
	for seat: LobbySeat in link.lobby.seats:
		if seat.team == host_team and seat.actor_id != start[1]:
			bot_seat = seat
	_check("people/the host's family has a bot seat after the fill",
		bot_seat != null and link.crew.drives(bot_seat.actor_id), true)
	if bot_seat != null:
		link.host_move(guest_team, guest_slot, host_team, bot_seat.slot)
		var moved: LobbySeat = link.lobby.seat_of("guest")
		var now_at: int = moved.actor_id if moved != null else -1
		_check("people/the guest is on the new seat", now_at, bot_seat.actor_id)
		_check("people/its bot let go", link.crew.drives(now_at), false)
		_check("people/the seat it left is filled", link.crew.drives(start[2]), true)
		_check("people/two people, two bots", [link.crew.drives(start[1]), link.crew.count()], [false, 2])

	# Bots off while the guest sat down, then the lobby switch turned on.
	var late: Array = _hosted(false)
	var late_link: MatchLink = late[0]
	_check("people/bots off: no bot", late_link.crew.count(), 0)
	late_link.set_bots(true)
	_check("people/the switch turned on after the guest sat leaves it alone",
		_driven(late_link, late[1], late[2]), "host:false guest:false bots:2")

# ---- 2. filling a lobby fairly ----

## Each row: how many humans sit on each team, how many bots are allowed, and
## the occupancy every team must end up with. -1 means no bots may be placed.
func _test_symmetric_fill() -> void:
	var cases: Array[Dictionary] = [
		{"name": "an empty lobby fills both sides", "humans": [0, 0], "budget": 4, "each": 2},
		{"name": "one human is matched three ways", "humans": [1, 0], "budget": 3, "each": 2},
		{"name": "a lopsided lobby is levelled up", "humans": [2, 1], "budget": 1, "each": 2},
		# The case worth having. Two humans on one side, none on the other, and
		# only one bot: filling greedily gives 2v1. Declining is correct.
		{"name": "too few bots to level up places none", "humans": [2, 0], "budget": 1, "each": -1},
	]

	for case: Dictionary in cases:
		var world: SimWorld = _world(2)
		var humans: Array[int] = _seat_humans(world, case["humans"])
		var crew: BotCrew = _crew(world)
		var added: Array[int] = crew.fill_lobby(world, humans, case["budget"])

		var expected: int = case["each"]
		if expected < 0:
			_check("fill/%s" % case["name"], added.size(), 0)
			_check("fill/%s says why" % case["name"], crew.declined_reason != "", true)
			continue

		var per_team: Dictionary[StringName, int] = {}
		for team_id: StringName in world.sorted_team_ids():
			per_team[team_id] = 0
		for actor_id: int in humans + added:
			var team: StringName = world.get_entity(actor_id).team
			per_team[team] = per_team[team] + 1

		var even: bool = true
		for team_id: StringName in per_team:
			if per_team[team_id] != expected:
				even = false
		_check("fill/%s" % case["name"], even, true)
		_check("fill/%s stays within budget" % case["name"], added.size() <= case["budget"], true)

## Seats `counts[i]` humans on the i-th team, in sorted team order.
func _seat_humans(world: SimWorld, counts: Array) -> Array[int]:
	var humans: Array[int] = []
	var team_ids: Array[StringName] = world.sorted_team_ids()
	for i: int in team_ids.size():
		var wanted: int = counts[i]
		for actor_id: int in world.actor_ids():
			if wanted <= 0:
				break
			if world.get_entity(actor_id).team != team_ids[i] or humans.has(actor_id):
				continue
			humans.append(actor_id)
			wanted -= 1
	return humans

# ---- 3. behaviour is content ----

## The same code, the same situation, two profiles, two different bots. If this
## ever stops holding, a difficulty tier has become a build.
func _test_profile_drives_choice() -> void:
	var defender: BotProfileDef = _profile()
	defender.value_defend = 90000.0
	defender.value_steal = 100.0

	var thief: BotProfileDef = _profile()
	defender.value_patrol = 0.0
	thief.value_defend = 100.0
	thief.value_steal = 90000.0

	_check("content/a defend-weighted profile defends",
		_choice_with(defender), BotTask.Kind.DEFEND)
	_check("content/a steal-weighted one goes for the cash",
		_choice_with(thief), BotTask.Kind.STEAL)

## Puts a bot on team_a with both an intruder on its own ground and loose cash
## in the far vault, then reports which it picks.
func _choice_with(profile: BotProfileDef) -> BotTask.Kind:
	var world: SimWorld = _world()
	var mine: SimEntity = world.get_entity(world.actor_ids()[0])
	mine.position = Vector3(150, FLOOR_TOP + RADIUS, 100)

	var intruder: SimEntity = world.get_entity(world.actor_ids()[1])
	intruder.position = Vector3(200, FLOOR_TOP + RADIUS, 100) # in team_a's yard

	var loot: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
	loot.team = &"team_b"
	loot.position = Vector3(350, FLOOR_TOP + RADIUS, 100)
	world.add_entity(loot)

	var director: BotDirector = BotDirector.for_actor(
		mine.id, profile, NavGraph.of(world.surface), 5
	)
	director.drain(world, world.tick, {})
	return director.current_task().kind

# ---- 4. ordinary decisions ----

func _test_decisions() -> void:
	# Carrying something, the only sensible errand is banking it.
	var world: SimWorld = _world()
	var mine: SimEntity = world.get_entity(world.actor_ids()[0])
	mine.position = Vector3(200, FLOOR_TOP + RADIUS, 100)
	var loot: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
	loot.team = &"team_b"
	world.add_entity(loot)
	mine.carrying_id = loot.id
	loot.carried_by = mine.id

	var carrying: BotDirector = BotDirector.for_actor(
		mine.id, _profile(), NavGraph.of(world.surface), 5
	)
	var commands: Array[SimCommand] = carrying.drain(world, world.tick, {})
	_check("decide/carrying means depositing", carrying.current_task().kind, BotTask.Kind.DEPOSIT)

	# Whatever it decided, what comes out is the ordinary command vocabulary. A
	# bot with a command kind of its own would be a bot with a privilege.
	var ordinary: bool = true
	for command: SimCommand in commands:
		if command.kind != MoveCommand.KIND_MOVE and command.kind != CarryCommand.KIND_PICK_UP \
			and command.kind != CarryCommand.KIND_DROP:
			ordinary = false
	_check("decide/emits only the commands a player emits", ordinary, true)

	# Cash sealed behind a wall scores as impossible, not as distant. A bot that
	# merely finds it expensive will still pick it when nothing else is going on
	# and spend the round walking into masonry.
	#
	# Sealed as a CLOSET inside the yard rather than by walling off the far end
	# of the level, because walling off the far end is content the load gate
	# refuses outright - which it should, and which is why the first attempt at
	# this case could not be built. Every zone and every spawn stays reachable;
	# only the cash inside the closet is not.
	var closet: Array[AABB] = [
		AABB(Vector3(150, FLOOR_TOP, 50), Vector3(10, 60, 100)),
		AABB(Vector3(240, FLOOR_TOP, 50), Vector3(10, 60, 100)),
		AABB(Vector3(160, FLOOR_TOP, 50), Vector3(80, 60, 10)),
		AABB(Vector3(160, FLOOR_TOP, 140), Vector3(80, 60, 10)),
	]
	var walled: SimWorld = _world(1, closet)
	var seeker: SimEntity = walled.get_entity(walled.actor_ids()[0])
	seeker.position = Vector3(120, FLOOR_TOP + RADIUS, 100)
	var sealed_loot: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
	sealed_loot.team = &"team_b"
	sealed_loot.position = Vector3(200, FLOOR_TOP + RADIUS, 100)
	walled.add_entity(sealed_loot)
	var blocked: BotDirector = BotDirector.for_actor(
		seeker.id, _profile(), NavGraph.of(walled.surface), 5
	)
	blocked.drain(walled, walled.tick, {})
	_check("decide/unreachable cash is never chosen",
		blocked.current_task().kind != BotTask.Kind.STEAL, true)

	# A held actor decides nothing and pushes nowhere.
	var jailed: SimWorld = _world()
	var held: SimEntity = jailed.get_entity(jailed.actor_ids()[0])
	held.is_captured = true
	var idle: BotDirector = BotDirector.for_actor(
		held.id, _profile(), NavGraph.of(jailed.surface), 5
	)
	idle.drain(jailed, jailed.tick, {})
	_check("decide/a captured bot holds no task", idle.current_task().is_none(), true)

## Has a body got to a waypoint, and is it over a drop it has yet to finish?
##
## Arrival is judged flat, except that a waypoint more than two steps BELOW the
## body is a drop still to make (P3-3c: at a stairwell lip the landing spot and
## the waypoint after it are both within the radius, underneath). `up` is how
## far the body is above the waypoint, `out` how far from it on the flat.
func _test_arrival() -> void:
	var world: SimWorld = _world()
	var me: SimEntity = world.get_entity(world.actor_ids()[0])
	var director: BotDirector = BotDirector.for_actor(me.id, _profile(), NavGraph.of(world.surface), 5)
	var radius: float = director.profile.arrive_radius
	var step: float = world.surface.step_up_height
	var waypoint: Vector3 = Vector3(200, FLOOR_TOP + RADIUS, 100)
	var cases: Array[Dictionary] = [
		{"name": "level, within the radius", "up": 0.0, "out": radius - 1.0, "grounded": true, "reached": true, "pending": false},
		{"name": "level, outside the radius", "up": 0.0, "out": radius + 1.0, "grounded": true, "reached": false, "pending": false},
		{"name": "waypoint in mid-air above", "up": -160.0, "out": 0.0, "grounded": true, "reached": true, "pending": false},
		{"name": "one tread below", "up": step, "out": radius - 1.0, "grounded": true, "reached": true, "pending": false},
		{"name": "two treads below", "up": step * 2.0, "out": radius - 1.0, "grounded": true, "reached": true, "pending": false},
		{"name": "a drop below, at the lip", "up": step * 3.0, "out": radius - 1.0, "grounded": true, "reached": false, "pending": true},
		{"name": "a drop below, directly over it", "up": step * 12.0, "out": 0.0, "grounded": true, "reached": false, "pending": true},
		{"name": "a drop below, not there yet", "up": step * 3.0, "out": radius + 1.0, "grounded": true, "reached": false, "pending": false},
		{"name": "falling toward it from further out", "up": step * 3.0, "out": radius * 3.0, "grounded": false, "reached": false, "pending": true},
		{"name": "in the air level with it", "up": 0.0, "out": radius - 1.0, "grounded": false, "reached": true, "pending": false},
	]
	for case: Dictionary in cases:
		me.position = waypoint + Vector3(case["out"], case["up"], 0.0)
		me.is_grounded = case["grounded"]
		_check("arrival/%s: reached" % case["name"], director._has_reached(me, waypoint), case["reached"])
		_check("arrival/%s: drop pending" % case["name"], director._drop_pending(me, waypoint), case["pending"])

# ---- 5. the two seats ----

func _test_takeover() -> void:
	var world: SimWorld = _world(2)
	var crew: BotCrew = _crew(world)
	var humans: Array[int] = _seat_humans(world, [2, 2])
	for i: int in 20:
		world.step([])

	# Mid-match, with the world already running. The capability the disconnect
	# path will need, exercised at the point it will be needed from.
	var abandoned: int = humans[0]
	var before: String = world.state_digest()
	crew.take_over(world, abandoned)
	_check("seat/taking over mid-match perturbs nothing", world.state_digest(), before)
	_check("seat/and is recorded as a takeover", crew.seat_of(abandoned), BotCrew.Seat.TAKEOVER)

	# The other seat kind stays distinguishable, which is the point of having
	# two: one is optional and fair, the other is neither.
	var lobby: SimWorld = _world(2)
	var lobby_crew: BotCrew = _crew(lobby)
	var filled: Array[int] = lobby_crew.fill_lobby(lobby, [], 4)
	_check("seat/lobby fill is recorded as a lobby fill",
		lobby_crew.seat_of(filled[0]), BotCrew.Seat.LOBBY_FILL)

# ---- the latched-intent trap ----

## A sender that only speaks when its intent CHANGES, plus a phase that
## DISCARDS what it says, equals an actor that never moves again.
##
## This cost an entire match of bots standing still while every unit test in
## this file passed, so the case exists at the seam rather than in either half:
## the world invalidates intent on entering play, and anything that emits
## MoveCommands re-declares. A player holding one direction through the whistle
## had the same bug and would have blamed the controls.
func _test_intent_survives_a_countdown() -> void:
	var world: SimWorld = _world()
	world.add_system(MatchFlowSystem.new())
	world.match_phase = SimWorld.MatchPhase.WAITING
	var crew: BotCrew = _crew(world)
	crew.fill_lobby(world, [], 2)

	var before: int = world.intent_epoch
	world.step([MatchCommand.start()])
	# Through the countdown, where a dormant movement system throws commands away.
	var spoke_while_paused: int = 0
	while world.match_phase == SimWorld.MatchPhase.COUNTDOWN:
		spoke_while_paused += crew.drain(world, world.tick).size()
		world.step([])
	_check("intent/nothing is said into a dormant phase", spoke_while_paused, 0)
	_check("intent/entering play invalidates what stood", world.intent_epoch > before, true)

	# The tick play begins, every bot must re-declare rather than assume the
	# world still holds an intent it discarded.
	var declared: int = 0
	for command: SimCommand in crew.drain(world, world.tick):
		if command.kind == MoveCommand.KIND_MOVE:
			declared += 1
	_check("intent/and every bot re-declares", declared, crew.count())

# ---- the match seed (PT14-1) ----

## A seeded start restarts the world's generator from the seed, and the host then
## restarts the crew from it (MatchLink._reseed_bots): two seeds make the bots say
## different things, the same seed says exactly the same, and seed 0 (every tool)
## changes nothing.
func _test_match_seed() -> void:
	var unseeded: Dictionary = _seeded_run(0)
	var a: Dictionary = _seeded_run(1111)
	var again: Dictionary = _seeded_run(1111)
	var b: Dictionary = _seeded_run(2222)
	_check("seed/0 keeps the world's generator", unseeded["rng"], 20260802)
	_check("seed/0 keeps the crew's seed", unseeded["crew_seed"], 20260802)
	_check("seed/a seeded start restarts the generator", a["rng"], 1111)
	_check("seed/and the crew", a["crew_seed"], 1111)
	_check("seed/the bots keep their seats", a["seats"], [BotCrew.Seat.LOBBY_FILL, BotCrew.Seat.LOBBY_FILL,
		BotCrew.Seat.LOBBY_FILL, BotCrew.Seat.LOBBY_FILL])
	_check("seed/the bots did say something", (a["said"] as String).length() > 0, true)
	_check("seed/the same seed replays identically", again["said"], a["said"])
	_check("seed/another seed, other choices", b["said"] != a["said"], true)

	# A start the flow refuses (the match is already on) reseeds nothing.
	var playing: SimWorld = _world()
	playing.add_system(MatchFlowSystem.new())
	playing.step([MatchCommand.start(0, 5)])
	_check("seed/a refused start leaves the generator", playing.rng.state, 20260802)

## 2v2 of default-profile bots (choice noise and steering wobble on), started on
## `seed_value`, cash on both sides, then 90 ticks of play. Returns the world's
## generator just after the start, the crew's seed, its seats and every command.
func _seeded_run(seed_value: int) -> Dictionary:
	var world: SimWorld = _world(2)
	world.add_system(MatchFlowSystem.new())
	world.match_phase = SimWorld.MatchPhase.WAITING
	var crew: BotCrew = BotCrew.create(BotProfileDef.new(), NavGraph.of(world.surface), world.rng.state)
	crew.fill_lobby(world, [], 4)
	world.step([MatchCommand.start(0, seed_value)])
	var rng_after: int = world.rng.state
	if rng_after == seed_value:
		crew.reseed(seed_value)
	# Straight into a long raid: the fixture's mode has no clock of its own.
	world.match_phase = SimWorld.MatchPhase.PLAYING
	world.phase_ticks_remaining = 100000
	for x: float in [40.0, 60.0, 340.0, 360.0]:
		var loot: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
		loot.team = &"team_a" if x < 200.0 else &"team_b"
		loot.position = Vector3(x, FLOOR_TOP + RADIUS, 180.0)
		world.add_entity(loot)
	var said: PackedStringArray = PackedStringArray()
	for i: int in 90:
		var batch: Array[SimCommand] = crew.drain(world, world.tick)
		for command: SimCommand in batch:
			said.append(command.to_digest_string())
		world.step(batch)
	var seats: Array = []
	for actor_id: int in crew.actor_ids():
		seats.append(crew.seat_of(actor_id))
	return {"rng": rng_after, "crew_seed": crew.match_seed, "seats": seats, "said": ";".join(said)}

# ---- 5b. family plans and difficulty (PT14-8) ----

func _test_team_plans() -> void:
	# The pick: the same for one seed and family, spread over seeds and families.
	var same: bool = true
	var seen: Dictionary = {}
	var families_differ: bool = false
	for seed_value: int in 40:
		var a: TeamPlan = TeamPlan.for_team(seed_value * 7919 + 1, &"team_a")
		var b: TeamPlan = TeamPlan.for_team(seed_value * 7919 + 1, &"team_b")
		same = same and a.plan == TeamPlan.for_team(seed_value * 7919 + 1, &"team_a").plan
		seen[a.plan] = true
		families_differ = families_differ or a.plan != b.plan
	_check("plan/one seed, one plan", same, true)
	_check("plan/four or more plans over 40 seeds", seen.size() >= 4, true)
	_check("plan/the two families pick apart", families_differ, true)
	_check("plan/split raids two, defends two", TeamPlan.roles_of(TeamPlan.Plan.SPLIT),
		[TeamPlan.Role.RAIDER, TeamPlan.Role.DEFENDER, TeamPlan.Role.RAIDER, TeamPlan.Role.DEFENDER])

	# The switch rule: [mine, theirs, ticks left, round ticks, reason].
	var cases: Array = [
		[0, 2, 5000, 5400, TeamPlan.Reason.BEHIND],
		[1, 2, 5000, 5400, TeamPlan.Reason.NONE],
		[3, 3, 2000, 5400, TeamPlan.Reason.LATE],
		[3, 3, 2200, 5400, TeamPlan.Reason.NONE],
		[0, 3, 100, 5400, TeamPlan.Reason.BEHIND],
		[5, 1, 100, 5400, TeamPlan.Reason.LATE],
		[0, 0, 100, 0, TeamPlan.Reason.NONE],
	]
	for case: Array in cases:
		_check("plan/reason %d-%d, %d of %d left" % [case[0], case[1], case[2], case[3]],
			TeamPlan.reason_for(case[0], case[1], case[2], case[3]), case[4])

	# Ahead: a defensive plan; behind: an aggressive one; never the same plan.
	var rng: SimRandom = SimRandom.new(42)
	var sound: bool = true
	for current: int in TeamPlan.PLAN_NAMES.size():
		for ahead: bool in [true, false]:
			var next: int = TeamPlan.next_plan(current, ahead, rng)
			var pool: Array[int] = TeamPlan.DEFENSIVE if ahead else TeamPlan.AGGRESSIVE
			sound = sound and next != current and pool.has(next)
	_check("plan/switches to the right kind of plan", sound, true)

	# Behind by two: one switch this raid, another in the next.
	var world: SimWorld = _world(2)
	world.phase_ticks_remaining = 100000
	world.scores[&"team_b"] = 2
	var plan: TeamPlan = TeamPlan.for_team(5, &"team_a")
	var first: bool = plan.review(world)
	var again: bool = plan.review(world)
	world.round_number += 1
	var next_raid: bool = plan.review(world)
	_check("plan/behind switches once a raid", [first, again, next_raid, plan.switches], [true, false, true, 2])

	# The crew hands each bot its role by its place in the family.
	var crewed: SimWorld = _world(2)
	var planned: BotProfileDef = _profile()
	planned.team_plans = true
	var crew: BotCrew = BotCrew.create(planned, NavGraph.of(crewed.surface), 77)
	crew.fill_lobby(crewed, [], 4)
	crew.drain(crewed, crewed.tick)
	var family: TeamPlan = crew.plan_of(&"team_a")
	var roles: Array = []
	var expected: Array = []
	for actor_id: int in crew.actor_ids():
		if crewed.get_entity(actor_id).team == &"team_a":
			expected.append(TeamPlan.role_for(family.plan, expected.size()))
			roles.append(crew.director_for(actor_id).role)
	_check("plan/the crew hands out the family's roles", roles, expected)

func _test_difficulty() -> void:
	# Perception: everyone with no radius, only within it with one.
	var world: SimWorld = _world()
	var me: SimEntity = _actor_of(world, &"team_a", 0)
	me.position = Vector3(0, FLOOR_TOP + RADIUS, 0)
	var looking: BotProfileDef = _profile()
	var eyes: BotDirector = BotDirector.for_actor(me.id, looking, NavGraph.of(world.surface), 5)
	_check("difficulty/no radius sees everyone", eyes.perceives(me, Vector3(5000, 0, 0)), true)
	looking.perception_radius = 1200.0
	_check("difficulty/sees inside its radius", eyes.perceives(me, Vector3(1100, 0, 0)), true)
	_check("difficulty/never past it", eyes.perceives(me, Vector3(0, 0, 1300)), false)

	# An intruder 170 away on our ground: defended, unless past the radius.
	for radius: float in [0.0, 100.0]:
		var hall: SimWorld = _world()
		var guard: SimEntity = _actor_of(hall, &"team_a", 0)
		guard.position = Vector3(120, FLOOR_TOP + RADIUS, 100)
		_actor_of(hall, &"team_b", 0).position = Vector3(290, FLOOR_TOP + RADIUS, 100)
		var profile: BotProfileDef = _profile()
		profile.perception_radius = radius
		var bot: BotDirector = BotDirector.for_actor(guard.id, profile, NavGraph.of(hall.surface), 5)
		bot.drain(hall, hall.tick, {})
		_check("difficulty/radius %d, intruder at 170" % int(radius),
			bot.current_task().kind == BotTask.Kind.DEFEND, radius == 0.0)

	# Vault cover: with cash banked, the last bot of the family stays by it.
	for banked: bool in [true, false]:
		var home: SimWorld = _world(2)
		home.phase_ticks_remaining = 100000
		var covering: BotProfileDef = _profile()
		covering.vault_guard_bonus = 6000.0
		var crew: BotCrew = BotCrew.create(covering, NavGraph.of(home.surface), 31)
		crew.fill_lobby(home, [], 4)
		_loot(home, &"team_b", Vector3(350, FLOOR_TOP + RADIUS, 180))
		if banked:
			_loot(home, &"team_b", Vector3(50, FLOOR_TOP + RADIUS, 180)).scored_for_team = &"team_a"
		crew.drain(home, home.tick)
		var first: BotDirector = crew.director_for(_actor_of(home, &"team_a", 0).id)
		var last: BotDirector = crew.director_for(_actor_of(home, &"team_a", 1).id)
		if banked:
			_check("difficulty/the guard stays in the vault",
				[last.guard, last.current_task().kind, last.current_task().zone_id],
				[true, BotTask.Kind.PATROL, &"vault_a"])
			_check("difficulty/the other one raids", first.current_task().kind, BotTask.Kind.STEAL)
		else:
			_check("difficulty/nothing banked, nobody guards", [first.guard, last.guard], [false, false])

	# Roles: a defender keeps to its own cash room where a flex bot raids; a
	# mistake takes the second best instead of the raid.
	for case: Array in [[TeamPlan.Role.DEFENDER, 0.0, BotTask.Kind.PATROL],
			[TeamPlan.Role.FLEX, 0.0, BotTask.Kind.STEAL], [TeamPlan.Role.FLEX, 1.0, -1]]:
		var room: SimWorld = _world()
		var mine: SimEntity = _actor_of(room, &"team_a", 0)
		mine.position = Vector3(120, FLOOR_TOP + RADIUS, 100)
		_loot(room, &"team_b", Vector3(350, FLOOR_TOP + RADIUS, 180))
		var profile: BotProfileDef = _profile()
		profile.mistake_rate = case[1]
		var bot: BotDirector = BotDirector.for_actor(mine.id, profile, NavGraph.of(room.surface), 5)
		bot.role = case[0]
		bot.drain(room, room.tick, {})
		var kind: int = bot.current_task().kind
		if case[2] < 0:
			_check("difficulty/a mistake skips the best errand", kind != BotTask.Kind.STEAL, true)
		else:
			_check("difficulty/role %s" % TeamPlan.ROLE_NAMES[case[0]], kind, case[2])

	# Memory: the room a human raider stepped into from outdoors.
	var house: SimWorld = _world()
	house.zones[&"yard"].outdoor = true
	var remembering: BotProfileDef = _profile()
	remembering.route_memory_bonus = 1000.0
	var crew: BotCrew = BotCrew.create(remembering, NavGraph.of(house.surface), 3)
	var raider: SimEntity = _actor_of(house, &"team_b", 0)
	crew.fill_lobby(house, [raider.id], 1)
	raider.position = Vector3(200, FLOOR_TOP + RADIUS, 100)
	crew.drain(house, house.tick)
	raider.position = Vector3(50, FLOOR_TOP + RADIUS, 100)
	crew.drain(house, house.tick)
	_check("difficulty/remembers the way in", str(crew.entries_of(&"team_a")), str([&"vault_a"]))

## The `index`-th actor of `team_id`, in actor order.
func _actor_of(world: SimWorld, team_id: StringName, index: int) -> SimEntity:
	var found: Array[SimEntity] = []
	for actor_id: int in world.actor_ids():
		if world.get_entity(actor_id).team == team_id:
			found.append(world.get_entity(actor_id))
	return found[index]

func _loot(world: SimWorld, team_id: StringName, at: Vector3) -> SimEntity:
	var loot: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
	loot.team = team_id
	loot.position = at
	world.add_entity(loot)
	return loot

# ---- 6. catching thieves (PT4-8) ----

## Who a defender goes for, and where it runs. A team_a bot stands at `me` (x),
## a team_b body at `other` (x; the yard 100..300 is team_a's ground, 300+ is
## team_b's vault). `loot` is whose cash the team_b body carries ("" = none),
## `mine` whether the bot itself carries cash, `mate` the x of a captured
## teammate (-1 = none), `alert` an alert_radius override (-1 = profile default).
func _test_pursuit() -> void:
	var cases: Array[Dictionary] = [
		{"name": "a thief with our cash outranks a rescue", "me": 150.0, "other": 250.0,
			"loot": "team_a", "mine": false, "mate": 170.0, "alert": 1.0, "want": BotTask.Kind.DEFEND},
		{"name": "the same runner with its own cash does not", "me": 150.0, "other": 250.0,
			"loot": "team_b", "mine": false, "mate": 170.0, "alert": 1.0, "want": BotTask.Kind.RESCUE},
		{"name": "a carrier deals with an intruder inside alert_radius", "me": 150.0, "other": 250.0,
			"loot": "", "mine": true, "mate": -1.0, "alert": -1.0, "want": BotTask.Kind.DEFEND},
		{"name": "a carrier banks when the intruder is outside it", "me": 150.0, "other": 250.0,
			"loot": "", "mine": true, "mate": -1.0, "alert": 50.0, "want": BotTask.Kind.DEPOSIT},
		{"name": "a carrier banks when the near body is on their ground", "me": 290.0, "other": 330.0,
			"loot": "", "mine": true, "mate": -1.0, "alert": -1.0, "want": BotTask.Kind.DEPOSIT},
		# PT6-5, the crouch rule: the thief 100 away is crouched. `notice` is the
		# sneak notice distance for the case.
		{"name": "sneak: a crouched thief beyond notice goes unseen", "me": 150.0, "other": 250.0,
			"loot": "team_a", "mine": false, "mate": 170.0, "alert": 1.0, "crouch": true,
			"rule": GameModeDef.CrouchRule.SNEAK, "notice": 60.0, "want": BotTask.Kind.RESCUE},
		{"name": "sneak: a crouched thief within notice is chased", "me": 150.0, "other": 250.0,
			"loot": "team_a", "mine": false, "mate": 170.0, "alert": 1.0, "crouch": true,
			"rule": GameModeDef.CrouchRule.SNEAK, "notice": 150.0, "want": BotTask.Kind.DEFEND},
		{"name": "low catch: a crouched thief is seen at any distance", "me": 150.0, "other": 250.0,
			"loot": "team_a", "mine": false, "mate": 170.0, "alert": 1.0, "crouch": true,
			"rule": GameModeDef.CrouchRule.LOW_CATCH, "notice": 60.0, "want": BotTask.Kind.DEFEND},
	]
	for case: Dictionary in cases:
		_check("pursuit/%s" % case["name"], _pursuit_choice(case), case["want"])

	# The lead point: ahead of a runner, never more than lead_max_seconds of its
	# run ahead, and the body itself when it stands still. `speed` is the
	# chaser's; a slow chaser far away would lead by seconds without the cap.
	var world: SimWorld = _world()
	var me: SimEntity = world.get_entity(world.actor_ids()[0])
	var runner: SimEntity = world.get_entity(world.actor_ids()[1])
	var director: BotDirector = BotDirector.for_actor(me.id, _profile(), NavGraph.of(world.surface), 5)
	var cap: float = director.profile.lead_max_seconds
	var slack: float = 20.0 # snapping the lead to a stance moves it by under a cell
	var leads: Array[Dictionary] = [
		# 180 apart at 540: a third of a second, about 67 ahead.
		{"name": "a runner is led", "me": 20.0, "at": 200.0, "run": 200.0, "speed": 540.0,
			"least": 67.0 - slack, "most": 67.0 + slack},
		{"name": "the lead is capped", "me": 50.0, "at": 150.0, "run": 200.0, "speed": 20.0,
			"least": 200.0 * cap - slack, "most": 200.0 * cap + slack},
		{"name": "a body standing still is its own lead", "me": 100.0, "at": 150.0, "run": 0.0, "speed": 540.0,
			"least": 0.0, "most": 0.0},
	]
	for lead: Dictionary in leads:
		me.position = Vector3(lead["me"], FLOOR_TOP + RADIUS, 100)
		runner.position = Vector3(lead["at"], FLOOR_TOP + RADIUS, 100)
		runner.velocity = Vector3(lead["run"], 0.0, 0.0)
		var ahead: float = director._lead_point(me, runner, lead["speed"]).x - runner.position.x
		_check("pursuit/lead: %s (%.1f ahead)" % [lead["name"], ahead],
			ahead >= lead["least"] and ahead <= lead["most"], true)

	_test_noticing()
	_test_bot_crouch()
	_test_defend_beside_a_prop()

## PT10-4: a DEFEND on a raider standing on the real house's yard table (top 120,
## one per yard). The table top is no walk's stance, so the bot goes to the floor
## beside it (NavGraph.foot_spot_near): a spot on foot, within capture_range plus
## one grid cell across the floor of the raider, no wall between, and a route
## there from the defending family's spawn that ends there. The two houses are
## half-turned twins, so both spots are as far from their raider. Then played
## live (movement and capture): a defend-minded bot from its spawn seizes a raider
## standing 15 off the table's middle, toward its side, within 20 s.
func _test_defend_beside_a_prop() -> void:
	var level: MatchLevel = MatchLevel.new()
	var gaps: Array[float] = []
	for prop: PropPlacement in level.level.props:
		if prop.model != &"yard_table":
			continue
		var world: SimWorld = SimWorld.new(7)
		world.configure(level.mode, level.tuning, level.zones, level.teams, level.collision, level.surface)
		world.add_system(MovementSystem.new())
		world.add_system(CaptureSystem.new())
		world.match_phase = SimWorld.MatchPhase.PLAYING
		var nav: NavGraph = NavGraph.of(world.surface)
		var box: AABB = prop.box
		var top: Vector3 = Vector3(box.get_center().x, box.end.y + world.tuning.actor_radius, box.get_center().z)
		var owner: StringName = world.zone_at(Vector3(top.x, box.position.y + world.tuning.actor_radius, top.z)).owner_team
		var spawn: Vector3 = Vector3.ZERO
		for team: TeamDef in level.teams:
			if team.id == owner:
				spawn = team.spawn_points[0]
		var raider: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.ACTOR)
		raider.team = &"team_b" if owner == &"team_a" else &"team_a"
		raider.position = top
		world.add_entity(raider)
		var me: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.ACTOR)
		me.team = owner
		me.position = spawn
		world.add_entity(me)
		var profile: BotProfileDef = _profile()
		profile.value_defend = 90000.0
		profile.value_steal = 0.0
		profile.value_patrol = 0.0
		var director: BotDirector = BotDirector.for_actor(me.id, profile, nav, 5)
		var spot: Vector3 = director._defend_spot(world, me, raider.position)
		var flat: float = Vector2(spot.x - top.x, spot.z - top.z).length()
		var route: PackedVector3Array = nav.route(spawn, spot)
		var label: String = "defend on a prop/%s table" % owner
		_check("%s: the table top is not on foot" % label, nav.is_on_foot(world, top), false)
		_check("%s: the spot is on foot" % label, nav.is_on_foot(world, spot), true)
		_check("%s: the spot is beside it (%.0f flat)" % [label, flat],
			flat <= world.tuning.capture_range + nav.surface.cell_size
			and not CaptureSystem.reach_blocked(world, spot, top), true)
		_check("%s: a route there" % label, route.size() > 0, true)
		_check("%s: the route ends at the spot" % label,
			route.size() > 0 and route[route.size() - 1].distance_to(spot) < 1.0, true)
		gaps.append(flat)

		var toward: Vector3 = Vector3(spot.x - top.x, 0.0, spot.z - top.z).normalized()
		raider.position = top + toward * 15.0
		var limit: int = SimWorld.seconds_to_ticks(20.0)
		var ticks: int = 0
		while ticks < limit and not raider.is_captured:
			world.step(director.drain(world, world.tick, {}))
			ticks += 1
		_check("%s: the bot seizes the raider on it (%d ticks, raider at %s)" % [label, ticks, raider.position],
			raider.is_captured, true)
	_check("defend on a prop/two tables, twin spots", gaps.size() == 2 and absf(gaps[0] - gaps[1]) < 0.01, true)

## When a bot crouches (PT10-1, REVIEW): only under LOW_CATCH, on a DEFEND task
## whose target is crouched within low_catch_crouch_distance (300, flat), never
## while carrying. Plus the drain: a bot body left crouched under SNEAK (a
## player's old body) is stood up, and an unchanged stance sends nothing.
func _test_bot_crouch() -> void:
	var world: SimWorld = _world()
	var me: SimEntity = world.get_entity(world.actor_ids()[0])
	var other: SimEntity = world.get_entity(world.actor_ids()[1])
	var sneak: int = GameModeDef.CrouchRule.SNEAK
	var low: int = GameModeDef.CrouchRule.LOW_CATCH
	var reach: float = _profile().low_catch_crouch_distance
	_check("bot crouch/distance is 300", reach, 300.0)
	var defend: BotTask = BotTask.make(BotTask.Kind.DEFEND, other.id, other.position, &"")
	var steal: BotTask = BotTask.make(BotTask.Kind.STEAL, other.id, other.position, &"")
	var cases: Array[Dictionary] = [
		{"name": "low: defending a crouched target at 250", "rule": low, "task": defend, "crouch": true, "gap": 250.0, "want": true},
		{"name": "low: crouched target at 300, a storey up", "rule": low, "task": defend, "crouch": true, "gap": 300.0, "rise": 300.0, "want": true},
		{"name": "low: crouched target at 350", "rule": low, "task": defend, "crouch": true, "gap": 350.0, "want": false},
		{"name": "low: standing target at 100", "rule": low, "task": defend, "crouch": false, "gap": 100.0, "want": false},
		{"name": "low: carrying, crouched target at 100", "rule": low, "task": defend, "crouch": true, "gap": 100.0, "carry": true, "want": false},
		{"name": "low: not defending", "rule": low, "task": steal, "crouch": true, "gap": 100.0, "want": false},
		{"name": "low: no task", "rule": low, "task": BotTask.none(), "crouch": true, "gap": 100.0, "want": false},
		{"name": "sneak: defending a crouched target at 100", "rule": sneak, "task": defend, "crouch": true, "gap": 100.0, "want": false},
	]
	for case: Dictionary in cases:
		world.mode.crouch_rule = int(case["rule"]) as GameModeDef.CrouchRule
		me.position = Vector3(0, 0, 0)
		other.position = Vector3(case["gap"], case.get("rise", 0.0), 0)
		other.stance = SimEntity.Stance.CROUCHED if case["crouch"] else SimEntity.Stance.STANDING
		me.carrying_id = 999 if case.get("carry", false) else SimEntity.NO_ENTITY
		_check("bot crouch/%s" % case["name"],
			BotDirector.wants_crouch(world, me, case["task"], reach), case["want"])
	me.carrying_id = SimEntity.NO_ENTITY
	other.stance = SimEntity.Stance.STANDING

	# The drain, under SNEAK: a stale crouch is stood up once; a standing body hears nothing.
	var fresh: SimWorld = _world()
	fresh.mode.crouch_rule = GameModeDef.CrouchRule.SNEAK
	var body: SimEntity = fresh.get_entity(fresh.actor_ids()[0])
	var director: BotDirector = BotDirector.for_actor(body.id, _profile(), NavGraph.of(fresh.surface), 5)
	body.crouch_intent = true
	_check("bot crouch/drain stands up a body left crouched",
		_stance_said(director.drain(fresh, fresh.tick, {})), [false])
	body.crouch_intent = false
	_check("bot crouch/drain says nothing when the stance is right",
		_stance_said(director.drain(fresh, fresh.tick, {})), [])

func _stance_said(commands: Array[SimCommand]) -> Array[bool]:
	var said: Array[bool] = []
	for command: SimCommand in commands:
		var stance: StanceCommand = command as StanceCommand
		if stance != null:
			said.append(stance.wants_crouch)
	return said

## Who a bot notices at all (PT6-5), at the shipped notice distance (300): a
## standing body always; a crouched one under SNEAK only within it (across the
## floor, height ignored); under LOW_CATCH always.
func _test_noticing() -> void:
	var world: SimWorld = _world()
	var me: SimEntity = world.get_entity(world.actor_ids()[0])
	var other: SimEntity = world.get_entity(world.actor_ids()[1])
	var sneak: int = GameModeDef.CrouchRule.SNEAK
	var low: int = GameModeDef.CrouchRule.LOW_CATCH
	var cases: Array[Dictionary] = [
		{"name": "sneak: standing at 400", "rule": sneak, "crouch": false, "gap": 400.0, "want": true},
		{"name": "sneak: crouched at 400", "rule": sneak, "crouch": true, "gap": 400.0, "want": false},
		{"name": "sneak: crouched at 250", "rule": sneak, "crouch": true, "gap": 250.0, "want": true},
		{"name": "sneak: crouched at 250, a storey up", "rule": sneak, "crouch": true, "gap": 250.0,
			"rise": 300.0, "want": true},
		{"name": "low catch: crouched at 400", "rule": low, "crouch": true, "gap": 400.0, "want": true},
		{"name": "low catch: standing at 400", "rule": low, "crouch": false, "gap": 400.0, "want": true},
	]
	for case: Dictionary in cases:
		world.mode.crouch_rule = int(case["rule"]) as GameModeDef.CrouchRule
		me.position = Vector3(0, 0, 0)
		other.position = Vector3(case["gap"], case.get("rise", 0.0), 0)
		other.stance = SimEntity.Stance.CROUCHED if case["crouch"] else SimEntity.Stance.STANDING
		_check("notice/%s" % case["name"], BotDirector.notices(world, me, other), case["want"])

func _pursuit_choice(case: Dictionary) -> BotTask.Kind:
	var world: SimWorld = _world(2)
	var ours: Array[SimEntity] = []
	var theirs: Array[SimEntity] = []
	for actor_id: int in world.actor_ids():
		var body: SimEntity = world.get_entity(actor_id)
		(ours if body.team == &"team_a" else theirs).append(body)
	var me: SimEntity = ours[0]
	me.position = Vector3(case["me"], FLOOR_TOP + RADIUS, 100)
	var other: SimEntity = theirs[0]
	other.position = Vector3(case["other"], FLOOR_TOP + RADIUS, 100)
	# The other pair out of the way: our second in team_a's vault (or captured,
	# as the prisoner), their second in their own vault, on their ground.
	ours[1].position = Vector3(30, FLOOR_TOP + RADIUS, 40)
	theirs[1].position = Vector3(370, FLOOR_TOP + RADIUS, 160)
	if case["mate"] >= 0.0:
		ours[1].position = Vector3(case["mate"], FLOOR_TOP + RADIUS, 100)
		ours[1].is_captured = true
	if case["loot"] != "":
		var stolen: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
		stolen.team = StringName(case["loot"])
		world.add_entity(stolen)
		other.carrying_id = stolen.id
		stolen.carried_by = other.id
	if case["mine"]:
		var held: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
		held.team = &"team_b"
		world.add_entity(held)
		me.carrying_id = held.id
		held.carried_by = me.id
	if case.get("crouch", false):
		other.stance = SimEntity.Stance.CROUCHED
	world.mode.crouch_rule = int(case.get("rule", GameModeDef.CrouchRule.SNEAK)) as GameModeDef.CrouchRule
	world.tuning.sneak_notice_distance = case.get("notice", world.tuning.sneak_notice_distance)
	var profile: BotProfileDef = _profile()
	if case["alert"] >= 0.0:
		profile.alert_radius = case["alert"]
	var director: BotDirector = BotDirector.for_actor(me.id, profile, NavGraph.of(world.surface), 5)
	director.drain(world, world.tick, {})
	return director.current_task().kind
