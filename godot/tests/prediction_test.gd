extends SceneTree
## Prediction, rollback, and the policy that limits both.
##
##   godot --headless --path godot --script res://tests/prediction_test.gd
##
## The load-bearing cases:
##
##   1. Only movement is predicted. Asserted against EVERY command kind the
##      codec can carry, so a new kind is not silently predictable and moving an
##      outcome into the policy fails the build.
##   2. Rollback restores exactly. A world that adopts another's state must
##      digest identically - "almost restored" is a desync with extra steps.
##   3. At zero latency, prediction changes nothing. This is the invariant the
##      lockstep harness established, and prediction that cannot reproduce it is
##      wrong however good it feels.

const EXPECTED_CHECKS: int = 66 # +3 PT14-1 start on time, +5 PT14-2 unreliable ticks, +1 PT15-8 emote, +6 PT16-3 waiting clears

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== Prediction + rollback ===")
	_test_policy()
	_test_rollback_restores_exactly()
	_test_zero_latency_matches_lockstep()
	_test_outcomes_wait()
	_test_waiting_always_clears()
	_test_delayed_input_is_not_lost()
	_test_float_drift_is_corrected()
	_test_seeded_start_on_time()
	_test_unreliable_ticks()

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

## `team_size` bodies a side (spawns 60 apart), and `loot` carriables in the room.
func _world(team_size: int = 1, loot: int = 0) -> SimWorld:
	var room: ZoneDef = ZoneDef.new()
	room.id = &"room"
	room.role = ZoneDef.Role.CASH_ROOM
	room.owner_team = &"team_a"
	room.bounds = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))

	var team_a: TeamDef = TeamDef.new()
	team_a.id = &"team_a"
	team_a.spawn_points = [Vector3(0, 0, 0)] as Array[Vector3]
	var team_b: TeamDef = TeamDef.new()
	team_b.id = &"team_b"
	team_b.spawn_points = [Vector3(100, 0, 0)] as Array[Vector3]
	for i: int in range(1, team_size):
		team_a.spawn_points.append(Vector3(0, 0, 60 * i))
		team_b.spawn_points.append(Vector3(100, 0, 60 * i))

	var tuning: TuningDef = TuningDef.new()
	tuning.gravity = 0.0
	tuning.actor_radius = 10.0

	var mode: GameModeDef = GameModeDef.new()
	mode.team_size = team_size

	var world: SimWorld = SimWorld.new(4242)
	var zones: Array[ZoneDef] = [room]
	var teams: Array[TeamDef] = [team_a, team_b]
	world.configure(mode, tuning, zones, teams, null)
	world.add_system(MovementSystem.new())
	world.add_system(CarrySystem.new())
	world.add_system(CaptureSystem.new())
	world.add_system(ScoringSystem.new())
	world.match_phase = SimWorld.MatchPhase.PLAYING
	world.populate_roster()
	for i: int in loot:
		var bundle: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
		bundle.position = Vector3(-200 + 50 * i, 0, -300)
		world.add_entity(bundle)
	return world

# ---- 1. the policy ----

## Checked against every kind the wire can carry, rather than against a list
## written here - a new command kind must be a deliberate decision to predict,
## not an omission.
func _test_policy() -> void:
	_check("policy/movement is predicted", PredictionPolicy.may_predict(MoveCommand.KIND_MOVE), true)
	# Stance too: a mispredicted crouch is a few centimetres of your own body,
	# not a consequence inflicted on somebody else. See PredictionPolicy.
	_check("policy/stance is predicted",
		PredictionPolicy.may_predict(StanceCommand.KIND_STANCE), true)
	# And jump: an impulse to your own body, resolved against geometry.
	_check("policy/jump is predicted",
		PredictionPolicy.may_predict(JumpCommand.KIND_JUMP), true)

	# Every outcome, named individually so the failure says which one leaked.
	var outcomes: Array[StringName] = [
		CarryCommand.KIND_PICK_UP, CarryCommand.KIND_DROP,
		ThrowCommand.KIND_THROW,
		CaptureCommand.KIND_CAPTURE, CaptureCommand.KIND_RELEASE,
		MatchCommand.KIND_START_MATCH, MatchCommand.KIND_REMATCH,
		# PT15-8: an emote is drawn from the confirmed world on every machine.
		EmoteCommand.KIND_EMOTE,
	]
	for kind: StringName in outcomes:
		_check("policy/%s waits for the host" % kind, PredictionPolicy.may_predict(kind), false)

	# And nothing the codec can carry escaped the list above.
	var predicted: Array[StringName] = [
		MoveCommand.KIND_MOVE, StanceCommand.KIND_STANCE, JumpCommand.KIND_JUMP,
	]
	var unaccounted: int = 0
	for kind: StringName in CommandCodec.KINDS:
		if not predicted.has(kind) and not outcomes.has(kind):
			unaccounted += 1
	_check("policy/every command kind is accounted for", unaccounted, 0)

	# Splitting a batch keeps order and loses nothing.
	var mixed: Array[SimCommand] = [
		MoveCommand.move(1, Vector3.RIGHT, 1),
		CarryCommand.pick_up(1, 2, 1),
		MoveCommand.stop(1, 2),
	]
	_check("policy/the predictable half is movement only",
		PredictionPolicy.predictable(mixed).size(), 2)
	_check("policy/and the rest waits", PredictionPolicy.confirmed_only(mixed).size(), 1)

# ---- the start, on time (PT14-1) ----

## A guest seated in a lobby the host started: the seeded start goes out in the
## host's tick batch (MatchLink.advance), so the guest steps it on the host's own
## tick, through the wire format, with the host's seed. Before PT14-1 the host
## stepped it outside the batch stream and the guest sat in the lobby a tick
## behind until the next keyframe.
func _test_seeded_start_on_time() -> void:
	var host: SimWorld = _world()
	var session: PredictedSession = PredictedSession.create(_world(), _world(), 2)
	for world: SimWorld in [host, session.confirmed, session.predicted]:
		world.add_system(MatchFlowSystem.new())
		world.match_phase = SimWorld.MatchPhase.WAITING
	for i: int in 5:
		host.step([])
		session.confirm([] as Array[SimCommand])
	var batch: Array[SimCommand] = [MatchCommand.start(host.tick, 0x5EED1234)]
	host.step(batch)
	session.confirm(CommandCodec.decode_batch(CommandCodec.encode_batch(batch)))
	_check("start/the guest steps it on the host's tick",
		[session.confirmed.tick, session.confirmed.match_phase], [host.tick, SimWorld.MatchPhase.COUNTDOWN])
	_check("start/with the host's seed", session.confirmed.rng.state, 0x5EED1234)
	_check("start/and agrees with the host", session.confirmed.state_digest(), host.state_digest())

# ---- the unreliable tick stream (PT14-2) ----

## The host's ticks now arrive unreliable, repeated in several packets: out of
## order, twice, or not at all. The guest keeps them by tick and steps strictly
## in order, so it ends exactly where the host is; a gap waits; a keyframe that
## lands BEHIND the confirmed world (it came on the reliable channel) is adopted
## and the ticks since replayed, so it still corrects drift; one AHEAD covers a
## gap.
func _test_unreliable_ticks() -> void:
	var host: SimWorld = _world(2)
	var session: PredictedSession = PredictedSession.create(_world(2), _world(2), 0, _world(2))
	var actors: Array[int] = host.actor_ids()
	var batches: Array[Array] = []
	var digests: Dictionary[int, String] = {0: host.state_digest()}
	var keyframes: Dictionary[int, PackedByteArray] = {}
	for t: int in 12:
		var batch: Array[SimCommand] = []
		for i: int in actors.size():
			var angle: float = i * 1.3 + t * 0.4
			batch.append(MoveCommand.move(actors[i], Vector3(cos(angle), 0.0, sin(angle)), host.tick))
		batches.append(batch)
		host.step(batch)
		digests[host.tick] = host.state_digest()
		keyframes[host.tick] = WorldSnapshot.capture(host)
	var wire: Callable = func(t: int) -> Array[SimCommand]:
		return CommandCodec.decode_batch(CommandCodec.encode_batch(batches[t]))
	for t: int in [2, 0, 0, 1, 5, 3, 4, 4, 6, 7]:
		session.offer(t, wire.call(t))
		while session.step_next():
			pass
	session.settle()
	_check("unreliable/out of order and twice: stepped 0..7 in order, as the host",
		[session.confirmed.tick, session.confirmed.state_digest() == digests[8]], [8, true])
	_check("unreliable/a repeat or a stepped tick is dropped",
		[session.offer(7, wire.call(7)), session.offer(3, wire.call(3))], [false, false])
	session.offer(9, wire.call(9))
	while session.step_next():
		pass
	_check("unreliable/a gap waits", [session.confirmed.tick, session.waiting()], [8, 1])
	# Drift (as on another CPU), then the tick-5 keyframe lands late.
	session.confirmed.get_entity(actors[0]).position += Vector3(3.0, 0.0, -3.0)
	var adopted: bool = session.reconcile(keyframes[5])
	_check("unreliable/a keyframe behind is replayed forward and corrects the drift",
		[adopted, session.confirmed.tick, session.confirmed.state_digest() == digests[8],
			session.predicted.state_digest() == digests[8], session.keyframes_replayed], [true, 8, true, true, 1])
	session.reconcile(keyframes[10])
	for t: int in [10, 11]:
		session.offer(t, wire.call(t))
	while session.step_next():
		pass
	session.settle()
	_check("unreliable/a keyframe ahead covers the gap and the stream goes on",
		[session.confirmed.tick, session.confirmed.state_digest() == digests[12], session.waiting()], [12, true, 0])

# ---- 2. rollback ----

func _test_rollback_restores_exactly() -> void:
	var host: SimWorld = _world()
	var guest: SimWorld = _world()
	var actor: int = host.actor_ids()[0]

	for i: int in 20:
		host.step([MoveCommand.move(actor, Vector3(1, 0, 0), host.tick)] as Array[SimCommand])

	# Guest wandered off predicting something else entirely.
	for i: int in 12:
		guest.step([MoveCommand.move(actor, Vector3(0, 0, -1), guest.tick)] as Array[SimCommand])
	_check("rollback/the two disagree first", guest.state_digest() != host.state_digest(), true)

	guest.adopt_state(host)
	_check("rollback/adopting restores the digest exactly",
		guest.state_digest(), host.state_digest())

	# And they stay together: an adopted world must be able to continue, not
	# merely look right for one tick. A shallow copy passes the check above and
	# fails this one.
	for i: int in 10:
		var command: Array[SimCommand] = [
			MoveCommand.move(actor, Vector3(0, 0, 1), host.tick)
		] as Array[SimCommand]
		host.step(command)
		guest.step(command)
	_check("rollback/and keeps agreeing afterwards", guest.state_digest(), host.state_digest())

	# Entities must be copies, not aliases, or the "restored" world tracks the
	# one it was restored from and every comparison passes for the wrong reason.
	guest.get_entity(actor).position = Vector3(999, 0, 0)
	_check("rollback/entities were copied, not aliased",
		host.get_entity(actor).position != Vector3(999, 0, 0), true)

# ---- 3. the invariant ----

## At zero latency a predicting guest must land exactly where the lockstep
## harness said it would. Prediction is allowed to hide latency; it is not
## allowed to change the match.
func _test_zero_latency_matches_lockstep() -> void:
	var host: SimWorld = _world()
	var session: PredictedSession = PredictedSession.create(_world(), _world(), 0)
	var actor: int = host.actor_ids()[0]

	for tick: int in 60:
		var command: SimCommand = session.submit(MoveCommand.move(actor, Vector3(1, 0, 0), 0))
		# Predict locally, then the host applies the very same command and
		# confirms it in the same breath: zero latency.
		session.predict()
		session.confirm([command] as Array[SimCommand])
		host.step([command] as Array[SimCommand])

	_check("zero/confirmed matches the host", session.confirmed.state_digest(), host.state_digest())
	_check("zero/and so does the prediction", session.predicted.state_digest(), host.state_digest())
	_check("zero/with nothing left pending", session.pending_actions().size(), 0)

# ---- 4. outcomes wait ----

## The rule that this whole policy exists for: an outcome must never appear
## locally and then be taken back.
func _test_outcomes_wait() -> void:
	var session: PredictedSession = PredictedSession.create(_world(), _world(), 2)
	var actor: int = session.confirmed.actor_ids()[0]
	var loot: SimEntity = SimEntity.new(SimEntity.NO_ENTITY, SimEntity.Kind.CARRIABLE)
	loot.position = Vector3.ZERO
	session.confirmed.add_entity(loot)
	session.predicted.adopt_state(session.confirmed)

	var grab: SimCommand = session.submit(CarryCommand.pick_up(actor, loot.id, 0))
	for i: int in 4:
		session.predict()

	# Predicted several ticks past the grab, and still not carrying: the local
	# world has not guessed the outcome.
	_check("outcome/a grab is not predicted",
		session.predicted.get_entity(actor).is_carrying(), false)
	_check("outcome/but presentation is told it was asked for",
		session.pending_actions().size(), 1)
	_check("outcome/which is what covers the latency", session.is_awaiting_outcome(), true)

	# The host confirms it. Only now does it become true, and it becomes true in
	# the world outcomes are read from.
	while session.confirmed.tick < grab.issued_tick:
		session.confirm([] as Array[SimCommand])
	session.confirm([grab] as Array[SimCommand])
	_check("outcome/the host's answer is what makes it real",
		session.outcome_state(actor).is_carrying(), true)
	_check("outcome/and nothing is left waiting", session.is_awaiting_outcome(), false)

## PT16-3: a waiting action always stops waiting. A guest's seize made with
## input delay 2 (and a move of its own body, which is not an action) goes
## through one of these, then the waiting actions and everything pending are
## counted: [case, waiting actions, pending].
func _test_waiting_always_clears() -> void:
	var cases: Array = [
		["confirmed by the host", 0, 0],
		["refused or dropped (its tick passed without it)", 0, 0],
		["still waiting while its tick is ahead", 1, 2],
		["the guest re-seated on another body", 0, 0],
		["re-seated: the new body's own move stays", 0, 1],
		["the match ended before the host answered", 0, 1],
	]
	for case: Array in cases:
		var session: PredictedSession = PredictedSession.create(_world(), _world(), 2)
		var mine: int = session.confirmed.actor_ids()[1]
		var other: int = session.confirmed.actor_ids()[0]
		var seize: SimCommand = session.submit(CaptureCommand.capture(mine, other))
		session.submit(MoveCommand.move(mine, Vector3(1, 0, 0), 0))
		match case[0]:
			"confirmed by the host":
				while session.confirmed.tick < seize.issued_tick:
					session.confirm([] as Array[SimCommand])
				session.confirm([seize] as Array[SimCommand])
			"refused or dropped (its tick passed without it)":
				while session.confirmed.tick <= seize.issued_tick:
					session.confirm([] as Array[SimCommand])
			"still waiting while its tick is ahead":
				session.confirm([] as Array[SimCommand])
			"the guest re-seated on another body":
				session.reseat(other)
			"re-seated: the new body's own move stays":
				session.reseat(other)
				session.submit(MoveCommand.move(other, Vector3(0, 0, 1), 0))
			"the match ended before the host answered":
				session.confirmed.match_phase = SimWorld.MatchPhase.MATCH_END
				session.confirm([] as Array[SimCommand])
		_check("waiting/%s" % case[0],
			[session.pending_actions().size(), session.pending().size()], [case[1], case[2]])

# ---- 5. input delay ----

## A command is applied during the step FROM its stamped tick, so it is still
## owed when that tick is merely REACHED.
##
## Pruning at the wrong side of that boundary silently drops one tick of input
## per command. Everything looks correct - the confirmed world is authoritative
## and stays right, the prediction re-converges immediately - and the only
## symptom is a misprediction of exactly one tick of travel on a small
## percentage of ticks. It was found by measuring against the host rather than
## by any assertion, which is why the boundary is pinned here now.
func _test_delayed_input_is_not_lost() -> void:
	var session: PredictedSession = PredictedSession.create(_world(), _world(), 3)
	var actor: int = session.confirmed.actor_ids()[0]
	var command: SimCommand = session.submit(MoveCommand.move(actor, Vector3(1, 0, 0), 0))
	_check("delay/the stamp is the local tick plus the delay", command.issued_tick, 3)

	# Confirm up to, but not through, its tick.
	while session.confirmed.tick < command.issued_tick:
		session.confirm([] as Array[SimCommand])
	_check("delay/still owed when its tick is merely reached",
		session.pending().has(command), true)

	# One more, and the host has had its turn.
	session.confirm([] as Array[SimCommand])
	_check("delay/and released once its tick has passed",
		session.pending().has(command), false)

# ---- 6. different CPUs (PT12-0) ----

## A Mac guest and a Windows host may round a float differently. The guest's
## confirmed world is a command replica, so such a difference would grow there
## unseen; the host's keyframe (WorldSnapshot every snapshot_interval_ticks,
## adopted unconditionally by reconcile) is what puts it right. Stand-in for the
## different float results: every body's position in the guest's CONFIRMED world
## nudged by `amount` (+ for even ids, - for odd, so the error adds up), every
## tick or once. 4v4 with 8 bundles, the shipped keyframe interval.
##   right after every keyframe, the guest's confirmed and predicted bytes equal
##     the host's, and so do the outcomes (score, carrying, jailed);
##   between keyframes the worst position error stays under `bound`;
##   the nudge did move the guest (not a vacuous pass);
##   a one-off error, once corrected, stays corrected to the end.
func _test_float_drift_is_corrected() -> void:
	var interval: int = maxi(1, TuningDef.new().snapshot_interval_ticks)
	var size: int = WorldSnapshot.capture(_world(4, 8)).size()
	print("  4v4 keyframe: %d bytes every %d ticks" % [size, interval])
	_check("drift/a 4v4 keyframe is at most 6 KB", size <= 6144, true)
	var cases: Array = [
		# [name, amount, every tick, bound]
		["0.001 every tick", 0.001, true, 5.0],
		["0.01 every tick", 0.01, true, 5.0],
		["0.1 every tick", 0.1, true, 60.0],
		["0.01 once", 0.01, false, 5.0],
		["0.1 once", 0.1, false, 5.0],
	]
	var ticks: int = interval * 3 + (interval >> 1)
	for case: Array in cases:
		var host: SimWorld = _world(4, 8)
		var session: PredictedSession = PredictedSession.create(_world(4, 8), _world(4, 8), 0, _world(4, 8))
		var actors: Array[int] = host.actor_ids()
		var local: int = actors[0]
		var synced: bool = true
		var outcomes: bool = true
		var worst: float = 0.0
		for t: int in ticks:
			var batch: Array[SimCommand] = []
			for i: int in actors.size():
				var angle: float = i * 0.7 + floorf(t / 40.0)
				var dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
				if actors[i] == local:
					batch.append(session.submit(MoveCommand.move(local, dir, 0)))
				else:
					batch.append(MoveCommand.move(actors[i], dir, host.tick))
			session.predict()
			session.confirm(batch)
			host.step(batch)
			if case[2] or t == 10:
				for id: int in actors:
					var sign: float = 1.0 if id % 2 == 0 else -1.0
					session.confirmed.get_entity(id).position += Vector3(sign * case[1], 0.0, -sign * case[1])
			for id: int in actors:
				worst = maxf(worst, session.confirmed.get_entity(id).position.distance_to(host.get_entity(id).position))
			if host.tick % interval == 0:
				var keyframe: PackedByteArray = WorldSnapshot.capture(host)
				session.reconcile(keyframe)
				synced = synced and WorldSnapshot.capture(session.confirmed) == keyframe \
					and WorldSnapshot.capture(session.predicted) == keyframe
				for team: StringName in [&"team_a", &"team_b"]:
					outcomes = outcomes and session.confirmed.score_for(team) == host.score_for(team)
				for id: int in actors:
					var mine: SimEntity = session.outcome_state(id)
					var theirs: SimEntity = host.get_entity(id)
					outcomes = outcomes and mine.is_carrying() == theirs.is_carrying() \
						and mine.is_captured == theirs.is_captured
		print("  drift %s: worst error between keyframes %.3f" % [case[0], worst])
		_check("drift/%s: equal to the host after every keyframe" % case[0], synced, true)
		_check("drift/%s: outcomes equal after every keyframe" % case[0], outcomes, true)
		_check("drift/%s: worst error %.3f under %.1f" % [case[0], worst, case[3]], worst < case[3], true)
		_check("drift/%s: the nudge moved the guest" % case[0], worst > 0.0, true)
		if not case[2]:
			_check("drift/%s: stays corrected to the end" % case[0],
				WorldSnapshot.capture(session.confirmed) == WorldSnapshot.capture(host), true)
