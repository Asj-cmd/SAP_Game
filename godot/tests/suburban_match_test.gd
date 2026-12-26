extends SceneTree
## PT26-3: a 1v1 and a 4v4 bot match on the baked "Suburban (grey)" level play out
## to a decision or the time limit, with cash banked, somebody jailed and no bot
## stuck (tools/match_counters.gd says what stuck means). See godot/CLAUDE.md.
##
##   godot --headless --path godot --script res://tests/suburban_match_test.gd

const EXPECTED_CHECKS: int = 9
const PATH: String = "res://content/levels/suburban.tres"
const Counters: GDScript = preload("res://tools/match_counters.gd")

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== Suburban matches ===")
	for size: int in [1, 4]:
		var tally: Dictionary[StringName, int] = {}
		var found: Dictionary = _play(size, tally)
		var rounds: Dictionary = found["rounds"]
		# 1v1 is a test setup (D8) and verify asks no winner of it: a drawn round counts there.
		_check("%dv%d/rounds were won" % [size, size],
			rounds["a"] + rounds["b"] + (rounds["draw"] if size == 1 else 0) > 0, true)
		_check("%dv%d/cash was banked" % [size, size], tally.get(CarryEvent.KIND_DROPPED, 0) > 0, true)
		_check("%dv%d/raiders were jailed" % [size, size], tally.get(CaptureEvent.KIND_CAPTURED, 0) > 0, true)
		_check("%dv%d/no bot got stuck" % [size, size], found["stuck"], [] as Array[String])
		if size > 1:
			_check("%dv%d/team-mates were freed" % [size, size], found["rescues"] > 0, true)
	if _passed + _failed != EXPECTED_CHECKS:
		_failed += 1
		_failures.append("harness: ran %d checks, expected %d - a case was skipped"
			% [_passed + _failed, EXPECTED_CHECKS])
	print("\n%d passed, %d failed" % [_passed, _failed])
	for failure: String in _failures:
		print("  - %s" % failure)
	quit(1 if _failed > 0 else 0)

func _play(size: int, tally: Dictionary[StringName, int]) -> Dictionary:
	var level: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B, PATH, size)
	var world: SimWorld = SimWorld.new(20260802)
	world.configure(level.mode, level.tuning, level.zones, level.teams, level.collision, level.surface)
	world.add_system(MovementSystem.new())
	world.add_system(CarrySystem.new())
	world.add_system(CaptureSystem.new())
	world.add_system(ScoringSystem.new())
	world.add_system(MatchFlowSystem.new())
	world.populate_roster()
	var crew: BotCrew = BotCrew.create(level.bot_profile, NavGraph.of(world.surface), world.rng.state)
	crew.fill_lobby(world, [] as Array[int], world.actor_ids().size())
	var counters: Counters = Counters.new()
	counters.begin(world)
	world.step([MatchCommand.start()])
	var mode: GameModeDef = level.mode
	var limit: int = SimWorld.seconds_to_ticks(float(2 * mode.rounds_to_win - 1)
		* (mode.pre_round_seconds + mode.round_seconds + mode.round_end_seconds))
	while world.match_phase != SimWorld.MatchPhase.MATCH_END and world.tick < limit:
		var events: Array[SimEvent] = world.step(crew.drain(world, world.tick))
		counters.watch(world, crew, events)
		for event: SimEvent in events:
			tally[event.kind] = tally.get(event.kind, 0) + 1
	return counters.report()

func _check(case_name: String, actual: Variant, expected: Variant) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		_failures.append("%s: expected %s, got %s" % [case_name, expected, actual])
