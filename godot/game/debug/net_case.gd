extends Node
## PT16-7: one case of the two-instance multiplayer test, on one end.
##
##   godot --headless --path godot -- --menu --net-smoke-case=<case> --net-smoke-role=host
##   godot --headless --path godot -- --menu --net-smoke-case=<case> --net-smoke-role=guest \
##       --net-smoke-code=<code the host printed>
##
## `autobuild/mp_cases.mjs` starts the pair (with `--net-latency-ms` / `--net-loss`
## for 100 ms and 2 % loss) and reads the `MPCASE` lines. Unlike net_smoke (which
## starts a match from the command line and joins it mid-play), this goes the way a
## player does: the host presses Multiplayer > Host (`MenuFlow._on_host`), the guest
## Join with the code (`_on_join`), seats and the bots switch are set through the
## same calls as the lobby's cards (`MatchLink.request_member`, `_on_lobby_bots`),
## Start is the lobby's button (`MenuFlow._lobby_start`), Another feud is the results
## panel's (`GameMain._ask_rematch`), leaving is the pause menu's
## (`MenuFlow._return_to_menu`).
##
## Each end's OWN body is driven by a private bot brain (a BotDirector of its own,
## never the host's crew), whose commands go through `GameMain.autopilot` exactly
## where the keys' commands would, so a bots-off feud still gets scored and ends.
## The host checks, every tick it steps: no bot of the crew drives a person's seat;
## no free body stands still for FROZEN_TICKS during live play; every person's body
## moves in every raid it plays. The guest checks the same on its confirmed world,
## plus that the confirmed world keeps arriving. A failure names the case and tick.
##
## Debug only. It never writes to the simulation; the sim sees ordinary commands.

const CASES: PackedStringArray = [
	"opposite_bots", "same_bots", "opposite_nobots", "same_nobots",
	"reseat_after_fill", "rematch", "guest_rejoin", "host_leaves",
	# PT23-1: the guest types an address with its port on the Join card
	# (--net-smoke-code=127.0.0.1:24545) and presses Join; done when seated.
	"typed_address",
]
## A free body standing still this long during live play is frozen (20 s).
const FROZEN_TICKS: int = 600
## A person's body must cover at least this much ground in a raid it played...
const RAID_MOVE_MIN: float = 200.0
## ...when it was free and live for at least this many ticks of it.
const RAID_FREE_MIN: int = 300
## Live play after the reseat, after the rematch, and after the rejoin.
const PLAY_AFTER_TICKS: int = 1800
const REJOIN_PLAY_TICKS: int = 900
## The first guest of guest_rejoin leaves, and the host of host_leaves, after this
## much live play.
const LEAVE_AFTER_TICKS: int = 600
## same_nobots: how long a refused lobby must stay unstarted.
const REFUSED_HOLD_TICKS: int = 150
const GUEST_HOLD_TICKS: int = 300
## The confirmed world standing still this long (wall ms) on a guest is a stall.
const STALL_MS: int = 8000
const GATHER_DEADLINE_MS: int = 60000
const RUN_DEADLINE_MS: int = 560000
## A host that is done waits this long for its guest to leave first.
const HOST_WAIT_GUEST_MS: int = 30000

var _game: GameMain = null
var case_name: String = ""
var _role: String = ""
var _code: String = ""
## The second guest of guest_rejoin: the actor it must get back.
var _rejoin_actor: int = SimEntity.NO_ENTITY
var _started_ms: int = 0
var _phase_ms: int = 0
var _phase: String = "launch"
var _done: bool = false

## The private brain for this end's own body.
var _pilot: BotDirector = null
var _pilot_profile: BotProfileDef = null

var _last_tick: int = -1
var _last_tick_ms: int = 0
## actor -> [position, tick it last moved] while live and free.
var _still: Dictionary[int, Array] = {}
## This raid: actor -> ground covered while live and free, ticks live and free,
## the last point, and whether the body was a present person every tick.
var _raid_moved: Dictionary[int, float] = {}
var _raid_free: Dictionary[int, int] = {}
var _raid_at: Dictionary[int, Vector3] = {}
var _raid_gap: Dictionary[int, bool] = {}
var _was_live: bool = false
var _checked_tick: int = -1
var _last_span: int = 1
var _raids_checked: int = 0
## Live ticks counted from a mark (the step machine's clock).
var _live_ticks: int = 0
var _first_actor: int = SimEntity.NO_ENTITY
var _guest_actor: int = SimEntity.NO_ENTITY
var _guest_identity: String = ""
var _takeover_seen: bool = false
var _reclaimed: bool = false
var _results_seen: int = 0
var _rematched: bool = false
var _notes: PackedStringArray = PackedStringArray()

func _init(game: GameMain) -> void:
	_game = game
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--net-smoke-case="):
			case_name = arg.trim_prefix("--net-smoke-case=")
		elif arg.begins_with("--net-smoke-role="):
			_role = arg.trim_prefix("--net-smoke-role=")
		elif arg.begins_with("--net-smoke-code="):
			_code = arg.trim_prefix("--net-smoke-code=")
		elif arg.begins_with("--net-smoke-rejoin-actor="):
			_rejoin_actor = int(arg.trim_prefix("--net-smoke-rejoin-actor="))

static func requested(args: PackedStringArray) -> bool:
	for arg: String in args:
		if arg.begins_with("--net-smoke-case="):
			return true
	return false

func _ready() -> void:
	_started_ms = Time.get_ticks_msec()
	_phase_ms = _started_ms
	_pilot_profile = MatchLevel.load_bot_profile(MatchLevel.DEFAULT_BOT_DIFFICULTY)
	if not CASES.has(case_name):
		_finish(false, "unknown case '%s'" % case_name)
	elif _role != "host" and _role != "guest":
		_finish(false, "unknown role '%s'" % _role)

func _bots_on() -> bool:
	return case_name != "opposite_nobots" and case_name != "same_nobots"

func _set_phase(phase: String) -> void:
	_phase = phase
	_phase_ms = Time.get_ticks_msec()
	_live_ticks = 0

func _process(_delta: float) -> void:
	if _done:
		return
	if Time.get_ticks_msec() - _started_ms > RUN_DEADLINE_MS:
		_finish(false, "ran out of wall-clock time in phase '%s'" % _phase)
		return
	if _role == "host":
		_host_step()
	else:
		_guest_step()

# ---- the host ----

func _host_step() -> void:
	var link: MatchLink = _game.link
	if _phase == "launch":
		_game.menus._on_host("127.0.0.1", _game._team_size)
		link = _game.link
		if link == null or link.failure != "":
			_finish(false, "could not host: %s" % (link.failure if link != null else "no link"))
			return
		_game.menus._on_lobby_bots(_bots_on())
		_game.autopilot = _drive
		print("MPCASE host listening code=%s" % link.session_code())
		_set_phase("gather")
		return
	if _phase == "left":
		if Time.get_ticks_msec() - _phase_ms > 1500:
			_finish(true, "")
		return
	if link == null:
		_finish(false, "the session closed (title: '%s')" % _game._menu._error.text)
		return
	if link.failure != "":
		_finish(false, "session failed: %s" % link.failure)
		return
	var truth: SimWorld = link.outcome_world()
	var new_tick: bool = truth.tick != _last_tick
	if new_tick:
		_last_tick = truth.tick
		if not _host_checks(link, truth):
			return
		if truth.is_live():
			_live_ticks += 1
	match _phase:
		"gather":
			_host_gather(link)
		"refused":
			if truth.match_phase != SimWorld.MatchPhase.WAITING or not _game._lobby_wait:
				_finish(false, "a refused Start started the feud anyway (tick %d)" % truth.tick)
			elif new_tick:
				_live_ticks += 1 # counts lobby ticks here
				if _live_ticks >= REFUSED_HOLD_TICKS:
					_set_phase("wait_guest")
		"play":
			_host_play(link, truth)
		"rematch":
			if truth.match_phase == SimWorld.MatchPhase.MATCH_END and _live_ticks == 0:
				return
			_rematched = true
			if _live_ticks >= PLAY_AFTER_TICKS:
				_set_phase("wait_guest")
		"wait_guest":
			if link.transport.peers().is_empty() or Time.get_ticks_msec() - _phase_ms > HOST_WAIT_GUEST_MS:
				_finish(true, "")

func _host_gather(link: MatchLink) -> void:
	if Time.get_ticks_msec() - _phase_ms > GATHER_DEADLINE_MS:
		_finish(false, "the guest never sat down as the case needs (lobby: %s)" % _describe_lobby(link))
		return
	var host_seat: LobbySeat = link.lobby.seat_of(link.identity)
	var guest: LobbySeat = null
	for seat: LobbySeat in link.lobby.seats:
		if seat.occupancy == LobbySeat.Occupancy.HUMAN and seat.identity != link.identity:
			guest = seat
	if guest == null or host_seat == null:
		return
	if _first_actor == SimEntity.NO_ENTITY:
		_first_actor = guest.actor_id
		print("MPCASE host guest in lobby actor=%d %s[%d]" % [guest.actor_id, guest.team, guest.slot])
	var same: bool = guest.team == host_seat.team
	if case_name == "typed_address":
		_guest_identity = guest.identity
		_guest_actor = guest.actor_id
		_set_phase("wait_guest")
		return
	match case_name:
		"same_bots", "same_nobots":
			if not same:
				return
		"reseat_after_fill":
			if guest.actor_id == _first_actor:
				return
			if not link.crew.drives(_first_actor):
				_finish(false, "the guest's old seat got no bot after it moved (actor %d)" % _first_actor)
				return
		_:
			if same:
				_finish(false, "the guest was seated in the host's family")
				return
	_guest_identity = guest.identity
	print("MPCASE host starting lobby=%s" % _describe_lobby(link))
	_game.menus._lobby_start(_bots_on())
	# Start draws Random players' members, so the guest's body may move here.
	_guest_actor = _guest_body(link)
	if case_name == "same_nobots":
		if link.start_refusal() != Lobby.START_EMPTY_FAMILY:
			_finish(false, "Start with an empty family was not refused (refusal '%s')" % link.start_refusal())
			return
		_set_phase("refused")
		return
	if _game._lobby_wait:
		_finish(false, "Start was refused: %s" % link.start_refusal())
		return
	_set_phase("play")

func _host_play(link: MatchLink, truth: SimWorld) -> void:
	if _game._results.visible and _results_seen == 0:
		_results_seen = 1
		print("MPCASE host results tick=%d winner=%s rounds=%s" % [truth.tick, truth.match_winner, truth.round_wins])
		if case_name == "rematch":
			_game._ask_rematch()
			_set_phase("rematch")
			return
		if case_name in ["opposite_bots", "same_bots", "opposite_nobots", "reseat_after_fill"]:
			_set_phase("wait_guest")
			return
	match case_name:
		"reseat_after_fill":
			if _live_ticks >= PLAY_AFTER_TICKS:
				_set_phase("wait_guest")
		"host_leaves":
			if _live_ticks >= LEAVE_AFTER_TICKS:
				print("MPCASE host leaving tick=%d" % truth.tick)
				_game.autopilot = Callable()
				_game.menus._return_to_menu("")
				_set_phase("left")
		"guest_rejoin":
			var seat: LobbySeat = link.lobby.seat_for_actor(_guest_actor)
			if seat == null:
				_finish(false, "the guest's seat is gone")
				return
			if not _takeover_seen and seat.is_being_held() and link.crew.drives(_guest_actor):
				_takeover_seen = true
				print("MPCASE host takeover actor=%d tick=%d" % [_guest_actor, truth.tick])
			elif _takeover_seen and not _reclaimed and seat.is_played():
				_reclaimed = true
				_live_ticks = 0
				print("MPCASE host reclaimed actor=%d tick=%d" % [_guest_actor, truth.tick])
			elif _reclaimed and _live_ticks >= REJOIN_PLAY_TICKS:
				_set_phase("wait_guest")

## Every tick the host steps. False when the case has failed.
func _host_checks(link: MatchLink, truth: SimWorld) -> bool:
	var crew: BotCrew = link.crew
	for seat: LobbySeat in link.lobby.seats:
		if seat.occupancy == LobbySeat.Occupancy.HUMAN and crew.drives(seat.actor_id):
			_finish(false, "tick %d: a bot drives %s's body (%s[%d], actor %d)" % [
				truth.tick, seat.display_name, seat.team, seat.slot, seat.actor_id])
			return false
	var people: Array[int] = []
	for seat: LobbySeat in link.lobby.seats:
		if seat.is_played():
			people.append(seat.actor_id)
	return _body_checks(truth, people, crew)

## The body the guest's seat holds now (by its identity), or NO_ENTITY.
func _guest_body(link: MatchLink) -> int:
	if link == null or link.lobby == null or _guest_identity == "":
		return SimEntity.NO_ENTITY
	var seat: LobbySeat = link.lobby.seat_of(_guest_identity)
	return seat.actor_id if seat != null else SimEntity.NO_ENTITY

# ---- the guest ----

func _guest_step() -> void:
	var link: MatchLink = _game.link
	if _phase == "launch":
		if case_name == "typed_address":
			# The Join card's own path: the text in the box, then its Join button.
			_game._menu.show_join()
			_game._menu._code.text = _code
			_game._menu._join_pressed()
			if _game.link == null:
				_finish(false, "the Join card refused '%s': '%s'" % [_code, _game._menu._join_error.text])
				return
			print("MPCASE guest typed '%s', joining %s" % [_code, _game._join_code])
		else:
			_game.menus._on_join(_code)
		_game.autopilot = _drive
		_set_phase("seat")
		return
	if link == null:
		var said: String = _game._menu._error.text
		if case_name == "host_leaves" and _phase == "play":
			var want: String = MainMenu.join_problem(MatchLink.HOST_LEFT)
			if _game._menu.visible and said == want:
				print("MPCASE guest back on the title: '%s'" % said)
				_finish(true, "")
			else:
				_finish(false, "after the host left: title shown %s, says '%s' (want '%s')" % [
					_game._menu.visible, said, want])
			return
		if _phase == "leaving":
			_finish(true, "")
			return
		_finish(false, "back on the title in phase '%s': '%s'" % [_phase, said])
		return
	if link.failure != "":
		_finish(false, "session failed: %s" % link.failure)
		return
	if _phase == "seat":
		if not link.is_ready():
			if Time.get_ticks_msec() - _phase_ms > GATHER_DEADLINE_MS:
				_finish(false, "never seated")
			return
		var truth_now: SimWorld = link.outcome_world()
		_first_actor = link.actor_id
		var own: SimEntity = truth_now.get_entity(link.actor_id)
		print("MPCASE guest seated actor=%d %s[%d] tick=%d" % [link.actor_id, own.team, own.slot, truth_now.tick])
		if _rejoin_actor != SimEntity.NO_ENTITY and link.actor_id != _rejoin_actor:
			_finish(false, "rejoined on actor %d, not its own %d" % [link.actor_id, _rejoin_actor])
			return
		if case_name == "typed_address":
			_finish(true, "")
			return
		match case_name:
			"same_bots", "same_nobots":
				var other: StringName = _other_team(truth_now, own.team)
				link.request_member(truth_now.mode.team_size - 1, other)
			"reseat_after_fill":
				link.request_member((own.slot + 1) % truth_now.mode.team_size)
		_set_phase("arrange")
		return
	var truth: SimWorld = link.outcome_world()
	var now_ms: int = Time.get_ticks_msec()
	if truth.tick != _last_tick:
		_last_tick = truth.tick
		_last_tick_ms = now_ms
		var mine: Array[int] = [link.actor_id]
		if not _body_checks(truth, mine):
			return
		# Every tick the confirmed world stepped this frame, not one per frame.
		if truth.is_live() or _phase == "refused":
			_live_ticks += _last_span
	elif _last_tick_ms > 0 and now_ms - _last_tick_ms > STALL_MS:
		_finish(false, "tick %d: the confirmed world stood still for %d ms" % [truth.tick, now_ms - _last_tick_ms])
		return
	match _phase:
		"arrange":
			_guest_arrange(link, truth)
		"refused":
			if truth.match_phase != SimWorld.MatchPhase.WAITING:
				_finish(false, "tick %d: the feud started though Start was refused" % truth.tick)
			elif _live_ticks >= GUEST_HOLD_TICKS:
				print("MPCASE guest saw the refusal and no start")
				_finish(true, "")
		"play":
			_guest_play(link, truth)

func _guest_arrange(link: MatchLink, truth: SimWorld) -> void:
	if Time.get_ticks_msec() - _phase_ms > GATHER_DEADLINE_MS:
		_finish(false, "the seat request never came through (actor %d)" % link.actor_id)
		return
	var own: SimEntity = truth.get_entity(link.actor_id)
	if own == null:
		return
	match case_name:
		"same_bots", "same_nobots":
			var host_team: StringName = _other_team(truth, truth.get_entity(_first_actor).team)
			if own.team != host_team:
				return
			print("MPCASE guest moved to the host's family actor=%d %s[%d]" % [link.actor_id, own.team, own.slot])
			if case_name == "same_nobots":
				if link.start_refusal() != Lobby.START_EMPTY_FAMILY:
					return # the host's lobby state has not said so yet
				print("MPCASE guest sees Start blocked")
				_set_phase("refused")
				return
		"reseat_after_fill":
			if link.actor_id == _first_actor:
				return
			print("MPCASE guest reseated from=%d to=%d %s[%d]" % [_first_actor, link.actor_id, own.team, own.slot])
	_set_phase("play")

func _guest_play(link: MatchLink, truth: SimWorld) -> void:
	if _game._results.visible and _results_seen == 0:
		_results_seen = 1
		print("MPCASE guest results tick=%d winner=%s" % [truth.tick, truth.match_winner])
		if case_name in ["opposite_bots", "same_bots", "opposite_nobots", "reseat_after_fill"]:
			_finish(true, "")
			return
		if case_name == "rematch":
			_live_ticks = 0
	match case_name:
		"rematch":
			if _results_seen > 0 and truth.match_phase != SimWorld.MatchPhase.MATCH_END:
				_rematched = true
			if _rematched and _live_ticks >= PLAY_AFTER_TICKS:
				_finish(true, "")
		"reseat_after_fill":
			if _live_ticks >= PLAY_AFTER_TICKS:
				_finish(true, "")
		"guest_rejoin":
			var limit: int = REJOIN_PLAY_TICKS if _rejoin_actor != SimEntity.NO_ENTITY else LEAVE_AFTER_TICKS
			if _live_ticks >= limit:
				if _rejoin_actor != SimEntity.NO_ENTITY:
					_finish(true, "")
					return
				print("MPCASE guest leaving actor=%d tick=%d" % [link.actor_id, truth.tick])
				_game.autopilot = Callable()
				_set_phase("leaving")
				_game.menus._return_to_menu("")

static func _other_team(world: SimWorld, team: StringName) -> StringName:
	for team_id: StringName in world.sorted_team_ids():
		if team_id != team:
			return team_id
	return &""

# ---- checks on bodies (both ends) ----

## Frozen bodies (any free body standing still FROZEN_TICKS in live play) and the
## raid check for `people` (the bodies persons drive: each covers RAID_MOVE_MIN in
## a raid it was free in for RAID_FREE_MIN ticks). False when the case failed.
func _body_checks(truth: SimWorld, people: Array[int], crew: BotCrew = null) -> bool:
	var live: bool = truth.is_live()
	# A guest's confirmed world can step several ticks in one frame: count them all.
	var span: int = clampi(truth.tick - _checked_tick, 1, 30) if _checked_tick >= 0 else 1
	_checked_tick = truth.tick
	_last_span = span
	for actor_id: int in truth.actor_ids():
		var body: SimEntity = truth.get_entity(actor_id)
		var free: bool = live and not body.is_captured
		# Only bodies this end can judge: every person's; on the host also every bot
		# except one holding a post on purpose (its family plan's vault guard or an
		# ambusher waits there). A guest judges its own body; the rest of its world
		# is the host's (net_smoke compares them) and its arrival is the stall check.
		if not people.has(actor_id):
			var brain: BotDirector = crew.director_for(actor_id) if crew != null else null
			if crew == null or (brain != null and (brain.guard or brain.role == TeamPlan.Role.AMBUSHER)):
				free = false
		var seen: Array = _still.get(actor_id, [])
		if not free or seen.is_empty() or (seen[0] as Vector3).distance_to(body.position) > 1.0:
			_still[actor_id] = [body.position, truth.tick]
		elif truth.tick - int(seen[1]) > FROZEN_TICKS:
			var doing: String = ""
			var bot: BotDirector = crew.director_for(actor_id) if crew != null else null
			if bot != null:
				doing = " (bot role %d, task %s)" % [bot.role, BotTask.Kind.keys()[bot.current_task().kind]]
			_finish(false, "tick %d: %s body %d (%s[%d]) stood still for %d s while free in play%s" % [
				truth.tick, "a person's" if people.has(actor_id) else "a bot's", actor_id, body.team,
				body.slot, roundi(FROZEN_TICKS * SimWorld.SECONDS_PER_TICK), doing])
			return false
	if live:
		for actor_id: int in people:
			var body: SimEntity = truth.get_entity(actor_id)
			if body == null:
				continue
			if not _raid_at.has(actor_id):
				_raid_at[actor_id] = body.position
				_raid_moved[actor_id] = 0.0
				_raid_free[actor_id] = 0
				_raid_gap[actor_id] = _was_live # joined mid-raid: not judged this raid
			if not body.is_captured:
				var step: Vector3 = body.position - _raid_at[actor_id]
				_raid_moved[actor_id] += Vector2(step.x, step.z).length()
				_raid_free[actor_id] += span
			_raid_at[actor_id] = body.position
		for actor_id: int in _raid_at.keys():
			if not people.has(actor_id):
				_raid_gap[actor_id] = true
	elif _was_live:
		for actor_id: int in _raid_at.keys():
			if _raid_gap[actor_id] or _raid_free[actor_id] < RAID_FREE_MIN:
				continue
			if _raid_moved[actor_id] < RAID_MOVE_MIN:
				_finish(false, "tick %d: person's body %d moved only %d cm in raid %d (free %d ticks)" % [
					truth.tick, actor_id, roundi(_raid_moved[actor_id]), truth.round_number,
					_raid_free[actor_id]])
				return false
			_notes.append("raid %d body %d %d m" % [truth.round_number, actor_id, roundi(_raid_moved[actor_id] / 100.0)])
		_raids_checked += 1
		_raid_at.clear()
		_raid_moved.clear()
		_raid_free.clear()
		_raid_gap.clear()
	_was_live = live
	return true

# ---- the private brain ----

## This end's commands for one tick (GameMain.autopilot): its own body, driven by a
## BotDirector of its own on the world this end draws. On the host the crew's
## worker is settled first: both read the shared NavGraph's caches.
func _drive(drawn: SimWorld) -> Array[SimCommand]:
	var commands: Array[SimCommand] = []
	var link: MatchLink = _game.link
	if link == null or link.actor_id == SimEntity.NO_ENTITY or _pilot_profile == null:
		return commands
	if _pilot == null or _pilot.actor_id != link.actor_id:
		_pilot = BotDirector.for_actor(link.actor_id, _pilot_profile, NavGraph.of(drawn.surface),
			7919 if _role == "host" else 104729)
	if link.role != MatchLink.Role.GUEST:
		link.settle_bots()
	var claims: Dictionary[String, int] = {}
	return _pilot.drain(drawn, drawn.tick, claims)

# ---- the end ----

func _describe_lobby(link: MatchLink) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for seat: LobbySeat in link.lobby.seats:
		parts.append("%s[%d]=%s" % [seat.team, seat.slot, LobbySeat.Occupancy.keys()[seat.occupancy][0]])
	return " ".join(parts)

func _finish(ok: bool, problem: String) -> void:
	if _done:
		return
	_done = true
	_game.autopilot = Callable()
	var link: MatchLink = _game.link
	var truth: SimWorld = link.outcome_world() if link != null else null
	if _role == "host" and _guest_body(link) != SimEntity.NO_ENTITY:
		_guest_actor = _guest_body(link)
	var summary: Dictionary = {
		"role": _role, "case": case_name, "ok": ok, "problem": problem, "phase": _phase,
		"tick": truth.tick if truth != null else _last_tick,
		"actor": link.actor_id if link != null else _first_actor,
		"first_actor": _first_actor, "guest_actor": _guest_actor,
		"raids_checked": _raids_checked, "results": _results_seen > 0, "rematched": _rematched,
		"takeover": _takeover_seen, "reclaimed": _reclaimed,
		"wall_ms": Time.get_ticks_msec() - _started_ms, "notes": " / ".join(_notes),
	}
	if _game.level != null:
		# The level this end really built, not the flag it was given (PT26-4).
		summary["map"] = MatchLevel.MAPS[_game.level.map_index]["id"]
	if truth != null:
		summary["match_phase"] = SimWorld.MatchPhase.keys()[truth.match_phase]
		summary["round"] = truth.round_number
		summary["round_wins"] = truth.round_wins
	print("MPCASE end %s" % JSON.stringify(summary))
	# Closed before quitting, so the far end sees a departure, not a timeout.
	if link != null:
		link.close()
	get_tree().quit(0 if ok else 1)
