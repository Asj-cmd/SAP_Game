class_name MatchLink
extends RefCounted
## Runs the match, whichever end of it you are on.
##
## Three roles behind one interface, so presentation asks the same questions
## regardless: where do I draw this body, what is actually true about it, whose
## body am I driving.
##
##   LOCAL  one machine, no transport. The slice as it always was.
##   HOST   authoritative. Runs the bots, applies everyone's input, broadcasts.
##   GUEST  predicts its own movement, is told everything else.
##
## The split presentation depends on is exposed as two methods, deliberately
## named for what they are FOR rather than for which world they come from:
## predicted_world() is where a body is drawn, outcome_world() is what is true
## about it. On a host they are the same object; on a guest they are not, and
## the day someone collapses them is the day a jailing appears on screen and is
## taken back.

enum Role { LOCAL, HOST, GUEST }

var role: Role = Role.LOCAL
var lobby: Lobby = null
## Read anywhere, and always settled first (PT13-3): the bots may be working out
## the next tick on a worker thread, and nothing on the main thread may touch
## them, their routes or their memos until that is done.
var crew: BotCrew = null:
	get:
		settle_bots()
		return crew
var transport: SessionTransport = null
var session: PredictedSession = null
var failure: String = ""
## When a guest started trying to reach the host, in wall-clock ms; -1 once it
## has a seat. Wall clock is fine here - this is the network layer, not a rule.
var _joining_since: int = -1

## How long a guest waits for a seat before saying it could not reach the host.
##
## The transport's own timeout is about thirty seconds, and it cannot simply be
## shortened: the same timeout decides when an ESTABLISHED player is dropped,
## and the lobby's reconnect grace depends on that staying generous. So the
## deadline is for getting in, and lives here. Ten seconds is far longer than a
## reachable host takes - a seat arrives in well under one - and short enough
## that a wrong code or a host that has not pressed Host yet is reported while
## the player is still looking at the screen.
const JOIN_DEADLINE_MS: int = 10000

## Unreachable rather than gone. Said separately because "the host left" about a
## host that was never there sends people looking for the wrong problem.
const UNREACHABLE: String = "could not reach the host - check the code, and that the host has pressed Host"
## A join code that does not decode (PT11-7: the menu shows its own words for it).
const NOT_A_CODE: String = "that is not a session code"
## The host removed this guest from the lobby (PT11-7, TAG_KICK).
const KICKED: String = "the host removed you from the lobby"
## PA-3: the host closed its session (it left) after this guest was seated.
const HOST_LEFT: String = "the host left"
## PA-3: the host runs another version of the game. The failure is this, then
## "|" and the host's version ("" when only the lobby frame said so).
const WRONG_VERSION: String = "different version"
## PT26-1: the host plays a map whose level file this build does not have.
const NO_MAP: String = "the host is playing a map this build does not have"

## PA-3: one `seat_news` item as the HUD's event line (words.cfg).
static func news_line(item: Array, grace_seconds: int) -> String:
	# PT18-1: a human, named by the one naming rule ("Sam", "Player").
	var who: String = FamilyLineup.player_text("", String(item[1]), false, false)
	match item[0]:
		&"dropped":
			return Words.fill(&"seat_dropped", "%s dropped. A bot takes over in %d s", [who, grace_seconds])
		&"bot_took":
			return Words.fill(&"seat_bot_took", "A bot took %s's place", [who])
		_:
			return Words.fill(&"seat_back", "%s is back", [who])

## The failure for a host on another version (`host_version` "" = not known).
static func version_failure(host_version: String) -> String:
	return "%s|%s" % [WRONG_VERSION, host_version]
## Added to the stored token by a window joining a host on this same computer
## (PT10-7, `joins_this_computer`).
const SAME_PC_SUFFIX: String = "-same-pc"

## Which body this machine drives. Assigned by the host; a guest is told.
var actor_id: int = SimEntity.NO_ENTITY
## This machine's player token, stable across connections (PlayerIdentity).
var identity: String = ""
## Set on a guest whose world was built at a different team size from the
## host's: the size to join again at. 0 = nothing to do. See TAG_SEAT.
var rejoin_team_size: int = 0
## The map to join again on (PT26-1, MatchLevel.MAPS); means something only while
## `rejoin_team_size` is set (a wrong map alone sets both).
var rejoin_map: int = MatchLevel.DEFAULT_MAP

var _level: MatchLevel = null
var _authoritative: SimWorld = null
## Guest input that has arrived at the host but is not yet due (§ input delay).
var _held: Array[SimCommand] = []
## peer -> lobby seat, so a guest's commands can be checked against its own body.
var _seat_of_peer: Dictionary[int, LobbySeat] = {}
var _last_snapshot_tick: int = 0
## The address put into the session code. See host().
var _advertised: String = "127.0.0.1"
var _seeded: bool = false
## Host: the actor last told to each guest by TAG_SEAT, so a member change
## (PT4-3) re-seats exactly the guests whose body moved.
var _sent_actor: Dictionary[int, int] = {}
## Guest: the host's last lobby state (PT4-3), null before the first arrives.
var _lobby_heard: LobbyState = null
## Why this machine's last member request was refused ("" = none). Set by the
## host for itself, or from the notice on the copy the host sent back.
var member_notice: String = ""
## PA-3: players dropping and coming back, as [kind, name] pairs not yet shown
## (`LobbyState.seat_news`); the game takes them for the HUD's event lines.
var seat_news: Array[Array] = []
var _seats_seen: LobbyState = null
## The name this machine's player typed (PT5-1, PlayerSettings), "" for none.
## A guest sends it to the host with every lobby frame; the host's copy decides
## what it is shown as (cleaned, numbered if taken).
var player_name: String = ""
## The host's own generator for Random members (never the sim's RNG).
var _member_rng: RandomNumberGenerator = null
## The host's lineup title seed (PT6-9), sent in the lobby state; see lineup_seed.
var title_seed: int = 0
## The seed of the match this host or solo game starts next or is playing
## (PT14-1): drawn fresh at Start and before every rematch, carried to every
## machine in the start / rematch command (and shown in the lobby state).
var match_seed: int = 0
## `--seed=N` (PT14-1): every match of this session plays seed N, for replays.
## 0 = a fresh draw each match.
var fixed_seed: int = 0
## PT16-2: the bodies this host's match plays with, sent in the start and every
## rematch command (`MatchCommand.roster`); empty = every seat has someone.
var match_roster: Array[int] = []
## Called with outcome_world() after EVERY tick the confirmed world steps
## (PT10-8), so a watcher sees each tick even when a frame runs several (a host
## at speed, a guest receiving a burst). The results tally hangs off it: per-tick
## looks give every machine the same receipt. Presentation only; may be empty.
var on_confirmed_tick: Callable = Callable()

## The bots' commands for the NEXT tick, worked out on a worker thread between
## ticks (PT13-3, REVIEW). A drain is one bot route search of 15-36 ms now and
## then, and on the main thread it was the whole of every frame over 33 ms in the
## first 20 s of play. Started right after a tick has stepped (`_prefetch_bots`),
## from exactly the world the next tick's drain would read, and collected when
## that tick runs (`_drain_bots`), so the commands are the ones the main thread
## would have made. Meanwhile frames render. Off: everything on the main thread.
static var threaded_bots: bool = true

## One drain on a worker thread. Holds what it needs itself, so a link dropped
## mid-drain leaves nothing dangling.
class BotJob extends RefCounted:
	var crew: BotCrew = null
	var world: SimWorld = null
	var tick: int = 0
	var commands: Array[SimCommand] = []
	var ms: float = 0.0
	var costs: Dictionary[String, float] = {}

	func run() -> void:
		var started: int = Time.get_ticks_usec()
		commands = crew.drain(world, tick)
		ms = float(Time.get_ticks_usec() - started) / 1000.0
		if BotDirector.timing:
			costs = BotDirector.costs.duplicate()
			BotDirector.costs.clear()

var _bot_job: BotJob = null
var _bot_task: int = -1

## The network's own counters (PT14-2), for the F1 HUD, `--frame-log` and
## `tools/net_loopback.gd --link`. Debug only: never sent, never read by a rule.
class NetStats extends RefCounted:
	## A drawn body that moved less than this on a rebuild was not corrected, cm.
	const CORRECTION_CM: float = 0.5
	## A move this big is a teleport (jailed, freed, a new round), not a
	## correction: a body walks 15 cm a tick, so even 20 ticks of wrong guessing
	## both ways stays under it. Counted apart.
	const TELEPORT_CM: float = 600.0
	## Guest ticks counted, and those on which the confirmed world had not moved
	## on since the guest's previous tick (waiting for the host), with the
	## longest run of them.
	var guest_ticks: int = 0
	var stall_ticks: int = 0
	var longest_stall: int = 0
	var _stall_run: int = 0
	var _last_confirmed: int = -1
	## How far the prediction ran ahead of the confirmed world, in ticks.
	var lead_sum: int = 0
	var lead_max: int = 0
	## Rebuilds of the prediction that moved this machine's own drawn body (the
	## rubber band), and the size of those moves in cm; the same for every other
	## body (each body that moved counts once).
	var corrections: int = 0
	var correction_sum: float = 0.0
	var correction_max: float = 0.0
	var other_corrections: int = 0
	var other_sum: float = 0.0
	var other_max: float = 0.0
	## Bodies that moved TELEPORT_CM or more on a rebuild.
	var teleports: int = 0
	## Keyframes that arrived behind the confirmed world and were replayed forward.
	var keyframes_replayed: int = 0
	## Host: guest input applied after its stamped tick, and repeats dropped.
	var late_inputs: int = 0
	var duplicate_inputs: int = 0
	## Guest clock (SLACK_TARGET): how early the host last said this guest's input
	## lands, in ticks; jumps ahead (and the ticks they moved), holds back.
	var slack: int = 0
	var clock_jumps: int = 0
	var clock_jumped: int = 0
	var clock_holds: int = 0

	func guest_tick(confirmed_tick: int, lead: int) -> void:
		guest_ticks += 1
		if confirmed_tick == _last_confirmed:
			stall_ticks += 1
			_stall_run += 1
			longest_stall = maxi(longest_stall, _stall_run)
		else:
			_stall_run = 0
		_last_confirmed = confirmed_tick
		lead_sum += lead
		lead_max = maxi(lead_max, lead)

	func rebuilt(own_cm: float, others_cm: Array[float]) -> void:
		if own_cm >= TELEPORT_CM:
			teleports += 1
		elif own_cm > CORRECTION_CM:
			corrections += 1
			correction_sum += own_cm
			correction_max = maxf(correction_max, own_cm)
		for moved: float in others_cm:
			if moved >= TELEPORT_CM:
				teleports += 1
			elif moved > CORRECTION_CM:
				other_corrections += 1
				other_sum += moved
				other_max = maxf(other_max, moved)

	func mean_lead() -> float:
		return float(lead_sum) / maxf(1.0, float(guest_ticks))

	func describe() -> String:
		return "stalls %d/%d (longest %d)  lead %.1f (max %d)  own fixes %d (max %.1f, mean %.1f cm)  others %d (max %.1f, mean %.1f cm)  teleports %d  late keyframes %d  late inputs %d  dup %d  slack %d  clock +%d in %d jumps, %d holds" % [
			stall_ticks, guest_ticks, longest_stall, mean_lead(), lead_max,
			corrections, correction_max, correction_sum / maxf(1.0, float(corrections)),
			other_corrections, other_max, other_sum / maxf(1.0, float(other_corrections)), teleports,
			keyframes_replayed, late_inputs, duplicate_inputs,
			slack, clock_jumped, clock_jumps, clock_holds,
		]

var net_stats: NetStats = NetStats.new()

## Ticks each unreliable packet repeats (PT14-2, DECISIONS): the host's tick
## stream carries the last REDUNDANCY ticks' batches and a guest's input the
## groups of its last REDUNDANCY ticks, so a tick is only lost when that many
## packets in a row are (5 % loss: 1 in 160,000).
const REDUNDANCY: int = 4
## Host: the last REDUNDANCY ticks' batches, encoded, by the tick stepped from.
var _recent_ticks: Dictionary[int, PackedByteArray] = {}
## Guest: its own input of the last REDUNDANCY ticks, encoded, by stamp.
var _input_groups: Dictionary[int, PackedByteArray] = {}
## Host: per guest peer, the input stamps already taken (repeats are dropped)
## and the newest one.
var _input_seen: Dictionary[int, Dictionary] = {}
var _input_newest: Dictionary[int, int] = {}
## Host: per guest peer, the newest "stamp now" it sent and how many ticks
## before the host's tick it arrived (MatchChannel.frame_ticks).
var _input_timing: Dictionary[int, Vector2i] = {}

## The guest's clock (PT14-2, REVIEW). A guest's input is stamped for a tick of
## its own prediction and must reach the host before the host steps that tick,
## or the host applies it late and the guest's own body snaps back when the
## answer comes (measured: 70 cm at 100 ms one way, 116 cm at 150 ms, on every
## change of direction). So the host tells each guest how early its input lands
## and the guest runs its prediction just far enough ahead: SLACK_TARGET ticks
## early (room for one lost packet), jumping ahead at once when input lands late
## or just in time, and easing back one tick at a time when it has been more
## than SLACK_HIGH early for HOLD_AFTER ticks. Only WHEN the guest predicts
## moves; what it predicts (PredictionPolicy) and the confirmed world do not.
## Off: the guest predicts one tick a tick, as before PT14-2 (the switch to
## undo it; `net_loopback --link --no-clock` measures without it).
static var pace_clock: bool = true
const SLACK_TARGET: int = 2
const SLACK_HIGH: int = SLACK_TARGET + 1
const HOLD_AFTER: int = 60
## The most ticks one jump moves the clock (half a second).
const MAX_JUMP: int = 15
## Guest: the host's newest report (stamp heard, slack), and the first stamp
## whose report already reflects the last change to the clock.
var _timing_heard: Vector2i = Vector2i(-1, 0)
var _clock_settled_from: int = 0
var _early_run: int = 0

# ---- construction ----

static func local(level: MatchLevel, world: SimWorld, bots: bool) -> MatchLink:
	var link: MatchLink = MatchLink.new()
	link.role = Role.LOCAL
	# The lobby finds a player's seat by identity (PT4-3 picks), and "" is nobody.
	link.identity = "local"
	link._level = level
	link._authoritative = world
	link._start_lobby(world, bots)
	return link

## `advertise` is the address the code should carry - the one OTHER machines can
## reach this one at, which is not the one it binds to.
##
## Over a mesh VPN this machine answers on 100.x.y.z while still binding every
## interface, and a code containing 127.0.0.1 is a code that only works on the
## desk it was generated on. Steam removes the question entirely by handing out
## a lobby id instead of an address; until then somebody has to say which
## address is the reachable one, and only the person running the host knows.
static func host(
	level: MatchLevel,
	world: SimWorld,
	bots: bool,
	backend: String,
	advertise: String = "",
	as_identity: String = ""
) -> MatchLink:
	var link: MatchLink = MatchLink.new()
	link.role = Role.HOST
	if advertise != "":
		link._advertised = advertise
	link._level = level
	link._authoritative = world
	link._start_lobby(world, bots)
	link.identity = as_identity if as_identity != "" else PlayerIdentity.local()
	link.transport = _transport(backend)
	var handle: SessionHandle = link.transport.host_session()
	if not handle.is_valid():
		link.failure = "could not open a session: %s" % link.transport.failure()
	return link

static func guest(
	level: MatchLevel,
	worlds: Array[SimWorld],
	backend: String,
	code: String,
	as_identity: String = ""
) -> MatchLink:
	var link: MatchLink = MatchLink.new()
	link.role = Role.GUEST
	link._level = level
	link._authoritative = worlds[0]
	link.session = PredictedSession.create(
		worlds[0], worlds[1], level.tuning.input_delay_ticks, worlds[2]
	)
	# Two windows on ONE desktop share a user directory, and therefore share a
	# stored token - which would have the second one reclaiming the first one's
	# seat. --identity is how a local two-window test gives them different
	# people. On two actual machines it is never needed.
	link.identity = as_identity if as_identity != "" else PlayerIdentity.local()
	# A pasted code, a handle from an invite, or nothing at all - which means
	# the session on this machine, which is what makes a two-window test on one
	# desktop a single flag rather than a copy-paste dance.
	var handle: SessionHandle = SessionHandle.new()
	if code == "":
		handle = SessionHandle.new(StringName(backend), "127.0.0.1:24545")
	elif code.contains(":"):
		handle = SessionHandle.parse(code)
	else:
		handle = LobbyCode.decode(code)
	if not handle.is_valid():
		link.transport = _transport(backend)
		link.failure = NOT_A_CODE
		return link
	# PT10-7: joining a host on THIS computer (a second window) with no
	# --identity took the host's own seat, so both windows drove one body. Such a
	# window is a different person; the suffix is fixed, so it still reclaims its
	# own seat after a drop.
	if as_identity == "" and joins_this_computer(handle, IP.get_local_addresses()):
		link.identity = PlayerIdentity.local() + SAME_PC_SUFFIX
	# The backend of a join comes from the handle, never from a menu toggle.
	link.transport = _transport(String(handle.backend))
	link.transport.join_session(handle)
	link._joining_since = Time.get_ticks_msec()
	return link

## Is `handle` an ENet session on one of `local_addresses` (this computer's,
## IP.get_local_addresses) or the loopback? Steam sessions never are.
static func joins_this_computer(handle: SessionHandle, local_addresses: PackedStringArray) -> bool:
	if not handle.is_for(&"enet"):
		return false
	var host_part: String = handle.token.get_slice(":", 0)
	return host_part.begins_with("127.") or host_part == "localhost" or local_addresses.has(host_part)

static func _transport(backend: String) -> SessionTransport:
	match backend:
		"loopback":
			return LoopbackTransport.new()
		"steam":
			return SteamTransport.new()
	return ENetTransport.new()

func _start_lobby(world: SimWorld, bots: bool) -> void:
	lobby = Lobby.create(
		SimWorld.seconds_to_ticks(_level.tuning.reconnect_grace_seconds), bots
	)
	lobby.seat_roster(world)
	# PT15-2: from here on every name and body follows this match's Kid Swap.
	TeamTell.match_kid_swap = 1 if TeamTell.current().kid_swap else 0
	crew =BotCrew.create(_level.bot_profile, NavGraph.of(world.surface), world.rng.state)

## Claims a seat for the player sitting at this machine.
##
## The host has to sit down BEFORE anyone else arrives. It was not doing so, and
## the lobby - correctly, knowing only what it had been told - handed the host's
## own body to the first guest, so both machines drove one actor and each drew
## the other's corrections as jitter on itself.
##
## `wanted` (PT4-3) is the member this player asked for on the menu: a slot of
## their family, or `Lobby.RANDOM` (resolved at the start, `start_from_lobby`).
func seat_local(display_name: String, wanted: int = Lobby.RANDOM) -> int:
	if role == Role.GUEST or lobby == null:
		return SimEntity.NO_ENTITY
	var seated: LobbyEvent = lobby.admit(
		identity, SessionTransport.HOST_PEER, display_name, 0, wanted
	)
	if seated.seat == null:
		return SimEntity.NO_ENTITY
	lobby.rename(identity, display_name)
	_seat_of_peer[SessionTransport.HOST_PEER] = seated.seat
	actor_id = seated.seat.actor_id
	return actor_id

# ---- what presentation asks ----

## Where a body is DRAWN. Predicted on a guest, so your own movement is
## immediate; authoritative everywhere else, where there is nothing to predict.
func predicted_world() -> SimWorld:
	return session.predicted if role == Role.GUEST else _authoritative

## What is TRUE about a body: carrying, captured, sheltered, and the score.
## Never predicted, on any role.
func outcome_world() -> SimWorld:
	return session.confirmed if role == Role.GUEST else _authoritative

## Actions asked for and not yet answered, for presentation to start an
## animation on. Empty on a host, which has nothing to wait for.
func awaiting() -> Array[SimCommand]:
	return session.pending_actions() if role == Role.GUEST else [] as Array[SimCommand]

func is_ready() -> bool:
	if failure != "":
		return false
	if role == Role.GUEST:
		return actor_id != SimEntity.NO_ENTITY
	return true

func session_code() -> String:
	if role != Role.HOST or transport == null:
		return ""
	return LobbyCode.encode(SessionHandle.new(
		transport.backend_name(), _host_token()
	))

func _host_token() -> String:
	return "%s:24545" % _advertised

# ---- the tick ----

## Advances the match one simulation tick with this machine's own input.
func advance(local_commands: Array[SimCommand]) -> void:
	match role:
		Role.LOCAL:
			var batch: Array[SimCommand] = local_commands.duplicate()
			batch.append_array(_drain_bots())
			var stamp: int = FrameLog.now()
			_authoritative.step(batch)
			FrameLog.add("step", stamp)
			_confirmed_ticked()
			_reseed_bots(batch)
			_prefetch_bots()
		Role.HOST:
			_advance_host(local_commands)
		Role.GUEST:
			_advance_guest(local_commands)

func _advance_host(local_commands: Array[SimCommand]) -> void:
	var batch: Array[SimCommand] = local_commands.duplicate()

	# Guest input waits for the tick it was stamped with, so both machines apply
	# it on the same one. Anything that arrived late is applied now rather than
	# dropped - a correction beats a lost input.
	var not_yet: Array[SimCommand] = []
	for command: SimCommand in _held:
		if command.issued_tick <= _authoritative.tick:
			if command.issued_tick < _authoritative.tick:
				net_stats.late_inputs += 1
			batch.append(command)
		else:
			not_yet.append(command)
	_held = not_yet

	batch.append_array(_drain_bots())
	var stepped_from: int = _authoritative.tick
	var stamp: int = FrameLog.now()
	_authoritative.step(batch)
	FrameLog.add("step", stamp)
	_confirmed_ticked()

	var taken_over: bool = false
	for event: LobbyEvent in lobby.advance(_authoritative.tick):
		if event.kind == LobbyEvent.Kind.TAKEOVER_DUE:
			crew.take_over(_authoritative, event.seat.actor_id)
			taken_over = true
	# PA-3: the seat now reads as a bot everywhere.
	if taken_over:
		publish_lobby()

	# PT14-2: unreliable, with the previous ticks repeated (see REDUNDANCY). On the
	# reliable channel one lost packet held up every tick behind it for a round
	# trip, and the guest's world stood still and then jumped.
	_recent_ticks[stepped_from] = CommandCodec.encode_batch(batch)
	_recent_ticks.erase(stepped_from - REDUNDANCY)
	var ticks: PackedByteArray = CommandCodec.encode_ticks(_recent_ticks)
	for peer: int in transport.peers():
		var heard: Vector2i = _input_timing.get(peer, Vector2i(-1, 0))
		transport.send(peer, MatchChannel.frame_ticks(heard.x, heard.y, ticks),
			SessionTransport.Delivery.UNRELIABLE)

	# A keyframe, for anyone who has quietly fallen behind.
	var interval: int = maxi(1, _level.tuning.snapshot_interval_ticks)
	if _authoritative.tick - _last_snapshot_tick >= interval:
		_last_snapshot_tick = _authoritative.tick
		transport.broadcast(MatchChannel.frame(
			MatchChannel.TAG_SNAPSHOT, WorldSnapshot.capture(_authoritative)
		))
	_reseed_bots(batch)
	_prefetch_bots()

## After a tick whose start or rematch carried a seed (PT14-1) and took effect:
## the bots start again from that seed, before the next tick's drain begins. Host
## and solo only (a guest has no bots); the world was reseeded by the command.
## (No system draws from the world's generator, so it still holds the seed on the
## tick it was applied; a refused command left it as it was.)
func _reseed_bots(batch: Array[SimCommand]) -> void:
	for command: SimCommand in batch:
		var seeded: MatchCommand = command as MatchCommand
		if seeded != null and seeded.seed_value != 0 \
				and _authoritative.rng.state == seeded.seed_value:
			crew.reseed(seeded.seed_value)

## This tick's bot commands: the worker's, when it was started for exactly this
## crew, world and tick (PT13-3), else drained here as before. A body the crew
## gave back to a player since the worker started (a guest took its seat) keeps
## no bot command; a bot added since starts next tick. Both are one tick of a
## seat change, which happens between ticks anyway, on the host only.
func _drain_bots() -> Array[SimCommand]:
	settle_bots()
	var job: BotJob = _bot_job
	_bot_job = null
	var team: BotCrew = crew
	if job != null and job.crew == team and job.world == _authoritative and job.tick == _authoritative.tick:
		var kept: Array[SimCommand] = []
		for command: SimCommand in job.commands:
			if team.drives(command.actor_id):
				kept.append(command)
		FrameLog.note("bots (thread)", job.ms)
		for tag: String in job.costs:
			FrameLog.note("bot %s (thread)" % tag, job.costs[tag])
		return kept
	BotDirector.timing = FrameLog.logging()
	var stamp: int = FrameLog.now()
	var commands: Array[SimCommand] = team.drain(_authoritative, _authoritative.tick)
	FrameLog.add("bots", stamp)
	_log_bot_costs()
	return commands

## Starts the next tick's drain on a worker thread (PT13-3). Only with bots to
## run; a guest has none.
func _prefetch_bots() -> void:
	if not threaded_bots or _bot_task >= 0 or _bot_job != null:
		return
	var team: BotCrew = crew
	if team == null or team.count() == 0 or _authoritative == null:
		return
	BotDirector.timing = FrameLog.logging()
	var job: BotJob = BotJob.new()
	job.crew = team
	job.world = _authoritative
	job.tick = _authoritative.tick
	_bot_job = job
	_bot_task = WorkerThreadPool.add_task(job.run, true, "bot drain")

## Waits for the worker's drain, if one is running (PT13-3). Its commands stay
## for the tick they were made for. Called before anything on the main thread
## reads or changes the bots or writes the world outside a tick (the `crew`
## getter does it on every read).
func settle_bots() -> void:
	if _bot_task < 0:
		return
	var stamp: int = FrameLog.now()
	WorkerThreadPool.wait_for_task_completion(_bot_task)
	_bot_task = -1
	FrameLog.add("bots wait", stamp)

## Every worker task must be waited for; a link dropped mid-drain waits here.
## (No method calls: the instance is already going.)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _bot_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_bot_task)
		_bot_task = -1

func _advance_guest(local_commands: Array[SimCommand]) -> void:
	# PT14-2: the clock first, so this tick's input is stamped on the new one.
	var steps: int = _pace_clock(not local_commands.is_empty())
	for i: int in steps - 1:
		session.predict()
	var stamped: Array[SimCommand] = []
	for command: SimCommand in local_commands:
		stamped.append(session.submit(command))
	# PT14-2: this tick's input joins the groups of the last REDUNDANCY ticks, and
	# all of them go every tick, unreliable; the host drops the stamps it has.
	# Once seated it goes every tick even with no groups: the stamp in front is
	# how the host measures how early this guest's input lands.
	var now_stamp: int = session.predicted.tick + session.input_delay
	if not stamped.is_empty():
		_input_groups[stamped[0].issued_tick] = CommandCodec.encode_batch(stamped)
	for old: int in _input_groups.keys():
		if old <= now_stamp - REDUNDANCY:
			_input_groups.erase(old)
	if _seeded and actor_id != SimEntity.NO_ENTITY:
		transport.send(SessionTransport.HOST_PEER, MatchChannel.frame_inputs(
			now_stamp, CommandCodec.encode_ticks(_input_groups)
		), SessionTransport.Delivery.UNRELIABLE)
	if steps > 0:
		session.predict()
	if _seeded:
		net_stats.guest_tick(session.confirmed.tick, session.lead())

# ---- the wire ----

func poll_network() -> void:
	if transport == null:
		return
	if role == Role.GUEST and _joining_since >= 0 and failure == "":
		if actor_id != SimEntity.NO_ENTITY:
			_joining_since = -1
		elif Time.get_ticks_msec() - _joining_since > JOIN_DEADLINE_MS:
			failure = UNREACHABLE
			return
	# PT14-2: where every body was drawn before this frame's confirmations, so the
	# rebuild's jump (the rubber band) can be counted.
	var drawn_tick: int = -1
	var drawn: Dictionary[int, Vector3] = {}
	if role == Role.GUEST and session != null and _seeded:
		drawn_tick = session.predicted.tick
		for id: int in session.predicted.actor_ids():
			drawn[id] = session.predicted.get_entity(id).position
	for event: NetEvent in transport.poll():
		match event.kind:
			NetEvent.Kind.SESSION_READY:
				# A guest announces itself the moment the session is usable. It
				# cannot be seated before this, because until the host knows the
				# token it cannot tell a new player from a returning one.
				if role == Role.GUEST:
					transport.send(
						SessionTransport.HOST_PEER,
						MatchChannel.frame_hello(identity, player_name)
					)
			NetEvent.Kind.PEER_JOINED:
				pass # nothing to do until they say who they are
			NetEvent.Kind.PEER_LEFT:
				_depart(event.peer)
			NetEvent.Kind.PAYLOAD:
				_receive(event.peer, event.payload)
			NetEvent.Kind.SESSION_FAILED:
				failure = UNREACHABLE if role == Role.GUEST and actor_id == SimEntity.NO_ENTITY \
					else event.reason
	# Every confirmation that arrived this frame, rebuilt into the prediction once.
	if role == Role.GUEST and session != null:
		session.settle()
		if drawn_tick >= 0 and session.predicted.tick == drawn_tick:
			_count_rebuild(drawn)
	if FrameLog.logging():
		FrameLog.net_counters = net_stats.describe()

## How far the rebuild just done moved each drawn body (PT14-2, debug).
func _count_rebuild(drawn: Dictionary[int, Vector3]) -> void:
	var own: float = 0.0
	var others: Array[float] = []
	for id: int in drawn:
		var now: SimEntity = session.predicted.get_entity(id)
		if now == null:
			continue
		var moved: float = now.position.distance_to(drawn[id])
		if id == actor_id:
			own = moved
		else:
			others.append(moved)
	net_stats.rebuilt(own, others)

## Seats an arriving player under the identity THEY supplied.
##
## Keyed on the token rather than on the peer id, which is what makes a
## reconnect a reclaim. Keyed on the peer id, a player who dropped for longer
## than the grace window would come back to find themselves a stranger, a bot
## in their seat, and no way to say otherwise - and it would happen most often
## to whoever had the worst connection.
func _admit(peer: int, token: String, typed: String = "") -> void:
	if role != Role.HOST:
		return
	if not PlayerIdentity.is_acceptable(token):
		return # not an identity; not seated
	# A guest claiming the HOST'S OWN identity is a second copy of the game on
	# the same machine - both read the same user://player.cfg - and never the
	# host reconnecting, because the host is the server and cannot leave its
	# own session. Taken at its word, the lobby treated it as the host
	# returning and handed it the host's body: the guest drove it and the
	# person at the host's keyboard lost control of their own character, with
	# nothing on screen to say why. Seen on a two-window test on one PC.
	#
	# So it is seated as somebody new. The derived token is stable for this
	# connection only, which costs exactly one thing: a second window that
	# drops and reconnects comes back as a fresh player rather than to its old
	# seat. Every other player's reconnect is untouched.
	if token == identity:
		token = "%s:%d" % [token.left(PlayerIdentity.MAX_LENGTH - 8), peer]
	# PT11-7: removed by the host in this lobby; told again, never seated.
	if lobby.kicked.has(token):
		transport.send(peer, MatchChannel.frame_kick())
		return
	# PT11-7: the name the guest typed comes with its HELLO, so its seat shows it
	# in the same frame it is seated ("Player", numbered if taken, when it typed
	# none). A returning player with no name in its HELLO keeps the one it had.
	var returning: bool = lobby.seat_of(token) != null
	var seated: LobbyEvent = lobby.admit(token, peer, "" if returning else LobbyState.DEFAULT_PLAYER,
		_authoritative.tick)
	if seated.seat != null and (not returning or typed != ""):
		lobby.rename(token, typed)
	if seated.seat == null:
		# Genuinely full. Told rather than left guessing - a client that hears
		# nothing cannot tell a full lobby from a broken connection.
		transport.send(peer, MatchChannel.frame_seat(SimEntity.NO_ENTITY))
		return
	_seat_of_peer[peer] = seated.seat
	# Whether they reclaimed a held seat or displaced a filler bot, a human
	# sitting down means the bot lets go.
	if crew.drives(seated.seat.actor_id):
		crew.release(_authoritative, seated.seat.actor_id)

	# The world first, then who they are in it. Both are needed before a guest
	# can draw anything, and the seat is meaningless without the world.
	transport.send(peer, MatchChannel.frame(
		MatchChannel.TAG_SNAPSHOT, WorldSnapshot.capture(_authoritative)
	))
	transport.send(peer, _seat_frame(seated.seat.actor_id))
	_sent_actor[peer] = seated.seat.actor_id

	# Bots re-fill around whoever is now seated: still opt-in, still symmetric,
	# still declining rather than tilting the sides.
	_refill()
	# The lobby state (PT3-3 names, PT4-3 members) to everyone: a joining or
	# returning player sees the current one at once, the others see them arrive.
	publish_lobby()

func _depart(peer: int) -> void:
	if role != Role.HOST:
		if peer == SessionTransport.HOST_PEER:
			# Never seated means never really there: the session closed while
			# still knocking, which is an unreachable host, not a departed one.
			# A refusal (another version) already said why; the close that follows it
			# must not overwrite that.
			if failure == "":
				failure = UNREACHABLE if actor_id == SimEntity.NO_ENTITY else HOST_LEFT
		return
	var gone_quiet: bool = false
	for event: LobbyEvent in lobby.note_absence(peer, _authoritative.tick):
		if event.kind == LobbyEvent.Kind.ENDED:
			failure = event.reason
		elif event.seat != null:
			_stop_absent(event.seat.actor_id)
			gone_quiet = true
	_seat_of_peer.erase(peer)
	# PA-3: everyone sees the seat go away (and says who dropped).
	if gone_quiet:
		publish_lobby()
	_input_seen.erase(peer)
	_input_newest.erase(peer)
	_input_timing.erase(peer)

## PA-3: a dropped guest's body stops where it is for the grace, instead of
## walking on with the last intent it sent (intent persists between ticks). Its
## input still waiting for a later tick is dropped; the stop travels to every
## guest in the next tick's batch like any command, so the worlds stay identical.
func _stop_absent(actor: int) -> void:
	if actor != SimEntity.NO_ENTITY:
		_held = stopped_for_absence(_held, actor, _authoritative.tick)

## The waiting commands with `actor`'s taken out and a stop for it at `tick`.
static func stopped_for_absence(held: Array[SimCommand], actor: int, tick: int) -> Array[SimCommand]:
	var kept: Array[SimCommand] = []
	for command: SimCommand in held:
		if command.actor_id != actor:
			kept.append(command)
	kept.append(MoveCommand.stop(actor, tick))
	return kept

func _confirmed_ticked() -> void:
	if on_confirmed_tick.is_valid():
		on_confirmed_tick.call(outcome_world())

## `--frame-log` (PT13-3, debug): the bots' cost split by part (flood, decide,
## repath, steer, route search) into this frame's notes, as "bot <part>".
func _log_bot_costs() -> void:
	BotDirector.timing = FrameLog.logging()
	if BotDirector.costs.is_empty():
		return
	for tag: String in BotDirector.costs:
		FrameLog.note("bot " + tag, BotDirector.costs[tag])
	BotDirector.costs.clear()

## `--frame-log` on a guest (PT13-3, debug): the keyframe adopted as usual, plus
## how far it moved the drawn bodies. Deferred confirmations are settled first so
## the before and after are the same tick of the prediction.
func _reconcile_logged(body: PackedByteArray) -> void:
	session.settle()
	var view: SimWorld = session.predicted
	var tick: int = view.tick
	var before: Dictionary[int, Vector3] = {}
	for id: int in view.actor_ids():
		before[id] = view.get_entity(id).position
	session.reconcile(body)
	if view.tick != tick:
		return
	var own: float = 0.0
	var other: float = 0.0
	for id: int in before:
		var now: SimEntity = view.get_entity(id)
		if now == null:
			continue
		var moved: float = now.position.distance_to(before[id])
		if id == actor_id:
			own = moved
		else:
			other = maxf(other, moved)
	FrameLog.net_snap(own, other)

## Guest: how many ticks to predict this tick (PT14-2, see SLACK_TARGET): 1 as a
## rule; more to jump ahead when the host says this guest's input lands late or
## just in time; 0 (hold one tick) after a long run of landing far too early,
## but never on a tick with input of its own (two ticks would share one stamp).
func _pace_clock(has_input: bool) -> int:
	if not pace_clock or not _seeded or _timing_heard.x < 0 or _timing_heard.x < _clock_settled_from:
		return 1
	var slack: int = _timing_heard.y
	var now_stamp: int = session.predicted.tick + session.input_delay
	if slack < 1:
		var jump: int = mini(SLACK_TARGET - slack, MAX_JUMP)
		_clock_settled_from = now_stamp + jump
		_early_run = 0
		net_stats.clock_jumps += 1
		net_stats.clock_jumped += jump
		return 1 + jump
	if slack <= SLACK_HIGH:
		_early_run = 0
		return 1
	_early_run += 1
	if _early_run < HOLD_AFTER or has_input:
		return 1
	_early_run = 0
	_clock_settled_from = now_stamp + 1
	net_stats.clock_holds += 1
	return 0

## Guest: steps the confirmed world through every host tick that has arrived in
## order (PT14-2), stopping at the first gap. Nothing before the first keyframe
## (until then the confirmed world is not the host's). The prediction is rebuilt
## once after the whole poll (`poll_network`), PT10-7.
func _step_confirmed() -> void:
	if not _seeded:
		return
	while session.step_next():
		_confirmed_ticked()

func _receive(peer: int, payload: PackedByteArray) -> void:
	var body: PackedByteArray = MatchChannel.body_of(payload)
	match MatchChannel.tag_of(payload):
		MatchChannel.TAG_TICKS:
			if role == Role.GUEST:
				FrameLog.net_arrival()
				var timing: Vector2i = MatchChannel.timing_of(body)
				if timing.x > _timing_heard.x:
					_timing_heard = timing
					net_stats.slack = timing.y
				var ticks: Dictionary[int, Array] = CommandCodec.decode_ticks(MatchChannel.ticks_of(body))
				for tick: int in ticks:
					session.offer(tick, ticks[tick])
				_step_confirmed()
		MatchChannel.TAG_SNAPSHOT:
			if role == Role.GUEST:
				if FrameLog.logging():
					_reconcile_logged(body)
				else:
					session.reconcile(body)
				_seeded = true
				net_stats.keyframes_replayed = session.keyframes_replayed
				_step_confirmed()
		MatchChannel.TAG_SEAT:
			if role == Role.GUEST:
				var host_size: int = MatchChannel.team_size_of(body)
				var host_map: int = MatchChannel.map_of(body)
				var verdict: StringName = seat_verdict(host_size, host_map, _level.mode.team_size,
					_level.map_index, MatchLevel.maps_available())
				# The newest seat message decides: a host that switched its map and back
				# before this guest left it needs no rejoin.
				rejoin_team_size = host_size if verdict == &"rejoin" else 0
				rejoin_map = host_map
				if verdict == &"no_size":
					failure = "the host is playing %dv%d, which this build does not have" \
						% [host_size, host_size]
				elif verdict == &"no_map":
					failure = NO_MAP
				if verdict != &"":
					return
				var was_seated: bool = actor_id != SimEntity.NO_ENTITY
				var old_actor: int = actor_id
				actor_id = MatchChannel.seat_of(body)
				# PT16-3: nothing asked for by the old body stays waiting.
				if session != null and was_seated and actor_id != old_actor:
					session.reseat(actor_id)
				# PT5-1: say what this player is called once seated (also after
				# a reconnect, which is a new link).
				if not was_seated and actor_id != SimEntity.NO_ENTITY and transport != null:
					transport.send(SessionTransport.HOST_PEER,
						MatchChannel.frame_lobby(LobbyState.introduce(player_name)))
		MatchChannel.TAG_INPUTS:
			if role == Role.HOST:
				_accept_input(peer, body)
		MatchChannel.TAG_HELLO:
			if role == Role.HOST:
				# PA-3: another version of the game is told so and never seated.
				if not MatchChannel.hello_matches(body):
					transport.send(peer, MatchChannel.frame_refuse())
					return
				_admit(peer, MatchChannel.token_of(body), MatchChannel.player_of(body))
		MatchChannel.TAG_LOBBY:
			_receive_lobby(peer, body)
		MatchChannel.TAG_KICK:
			# The guest closes its own session; the game returns it to the menu.
			if role == Role.GUEST and peer == SessionTransport.HOST_PEER:
				failure = KICKED
		MatchChannel.TAG_REFUSE:
			# PA-3: as a kick, the guest closes its own session.
			if role == Role.GUEST and peer == SessionTransport.HOST_PEER:
				failure = version_failure(MatchChannel.refused_version_of(body))

## What a guest does with a seat message (PT26-1): &"" = take the seat, its worlds
## are the host's; &"rejoin" = join again at the host's size and map; &"no_size" /
## &"no_map" = this build does not have it. `maps_here` = MatchLevel.maps_available().
## A message that says no size (a full lobby's refusal) says nothing about the map.
static func seat_verdict(host_size: int, host_map: int, my_size: int, my_map: int,
		maps_here: Array[int]) -> StringName:
	if host_size <= 0 or (host_size == my_size and host_map == my_map):
		return &""
	if host_size != my_size and not MatchLevel.TEAM_SIZES.has(host_size):
		return &"no_size"
	if host_map != my_map and not maps_here.has(host_map):
		return &"no_map"
	return &"rejoin"

# ---- the lobby state (PT3-3) ----

## The family this machine's body belongs to, or &"" before it has one.
func own_team() -> StringName:
	var world: SimWorld = outcome_world()
	if world == null or not world.has_entity(actor_id):
		return &""
	return world.get_entity(actor_id).team

## Has the match not started yet, so the lobby may still change names?
func in_lobby() -> bool:
	var world: SimWorld = outcome_world()
	return world != null and world.match_phase == SimWorld.MatchPhase.WAITING

## Tells the other machines this one's typed names changed. The host sends its
## copy (the truth) to everyone; a guest sends its view to the host, which takes
## only the guest's own family from it. Nothing to do in a solo game.
func publish_names() -> void:
	if transport == null:
		return
	match role:
		Role.HOST:
			publish_lobby()
		Role.GUEST:
			if actor_id != SimEntity.NO_ENTITY:
				transport.send(SessionTransport.HOST_PEER,
					MatchChannel.frame_lobby(LobbyState.of_names(FamilyNames.typed_all(), player_name)))

## The host's lobby state (names and seats) to every guest. `notice_for` and
## `notice` send a refusal to that one peer instead of the plain copy.
func publish_lobby(notice_for: int = 0, notice: String = "") -> void:
	if role != Role.HOST or transport == null:
		return
	var state: LobbyState = lobby_view()
	_hear_seats(state)
	transport.broadcast(MatchChannel.frame_lobby(state))
	if notice_for != 0 and notice != "":
		state.notice = notice
		transport.send(notice_for, MatchChannel.frame_lobby(state))

## PA-3: compares the seats with the last copy this machine saw and queues the
## news (`LobbyState.seat_news`) for the HUD.
func _hear_seats(state: LobbyState) -> void:
	seat_news.append_array(LobbyState.seat_news(_seats_seen, state))
	_seats_seen = state

## The lobby as this machine knows it: built from the lobby on the host or in a
## solo game, the host's last copy on a guest (null before it arrives).
func lobby_view() -> LobbyState:
	if role == Role.GUEST:
		return _lobby_heard
	var state: LobbyState = LobbyState.of_lobby(lobby, FamilyNames.typed_all(), crouch_rule(),
		title_seed, match_seed)
	state.bot_difficulty = bot_difficulty()
	state.map_index = map_index()
	state.kid_swap = TeamTell.active_kid_swap()
	# PT16-2: a guest sees why the host's Start is refused.
	state.start_blocked = lobby != null and lobby.phase == Lobby.Phase.GATHERING \
		and lobby.start_refusal() != &""
	# PT15-5: each guest's ping as this host measures it; the host's own seat,
	# bots and empty seats stay unknown.
	if role == Role.HOST and transport != null and lobby != null:
		for seat: LobbySeat in lobby.seats:
			if seat.occupancy != LobbySeat.Occupancy.HUMAN or seat.identity == identity or seat.peer == 0:
				continue
			var shown: LobbyState.Seat = state.seat_at(seat.team, seat.slot)
			if shown != null:
				shown.ping_ms = transport.round_trip_ms(seat.peer)
	return state

# ---- ping (PT15-5) ----
# Display only: nothing here reaches the sim, a digest or a rule. ENet measures
# the round trip itself; the host shares each guest's in the lobby state, a guest
# reads its own to the host.

enum PingBand { UNKNOWN, GOOD, FAIR, POOR }
## Under this many ms a ping is good (green), under PING_FAIR_UNDER fair (yellow).
const PING_GOOD_UNDER: int = 80
const PING_FAIR_UNDER: int = 150
## The in-match notice: a ping over PING_SLOW_MS, or more than LOSS_NOTICE of
## packets lost, held for NOTICE_HOLD_S, at most once every NOTICE_GAP_S.
const PING_SLOW_MS: int = 200
const LOSS_NOTICE: float = 0.02
const NOTICE_HOLD_S: float = 2.0
const NOTICE_GAP_S: float = 10.0
## The host looks at the lobby's pings this often, and sends a lobby frame only
## when one moved by PING_RESEND_MS or more, or changed band.
const PING_REFRESH_MS: int = 1000
const PING_RESEND_MS: int = 5

static func ping_band(ms: int) -> PingBand:
	if ms < 0:
		return PingBand.UNKNOWN
	if ms < PING_GOOD_UNDER:
		return PingBand.GOOD
	if ms < PING_FAIR_UNDER:
		return PingBand.FAIR
	return PingBand.POOR

## The colour a band is shown in (the UiTheme palette).
static func ping_colour(band: PingBand) -> Color:
	match band:
		PingBand.GOOD:
			return UiTheme.CASH_GREEN
		PingBand.FAIR:
			return UiTheme.MUSTARD
		PingBand.POOR:
			return UiTheme.ERROR
	return UiTheme.GREY

## "42 ms", or "—" when nobody knows.
static func ping_text(ms: int) -> String:
	return "—" if ms < 0 else Words.fill(&"ping_ms", "%d ms", [ms])

## Is the ping shown at all? Only in a game with another machine in it: never
## solo or in practice (both LOCAL).
static func ping_shows(link_role: Role) -> bool:
	return link_role != Role.LOCAL

## Is the connection bad enough to say so (before the hold)?
static func ping_bad(ms: int, loss: float) -> bool:
	return ms > PING_SLOW_MS or loss > LOSS_NOTICE

## Is a notice due: bad for `bad_for_s`, the last notice `since_last_s` ago
## (negative = never shown)?
static func ping_notice_due(bad_for_s: float, since_last_s: float) -> bool:
	return bad_for_s >= NOTICE_HOLD_S and (since_last_s < 0.0 or since_last_s >= NOTICE_GAP_S)

## The notice's words: a slow ping names the ms; else the loss.
static func ping_notice_text(ms: int, loss: float) -> String:
	if ms > PING_SLOW_MS:
		return Words.fill(&"ping_slow", "Slow connection (%d ms)", [ms])
	if loss > LOSS_NOTICE:
		return Words.say(&"ping_loss", "Losing packets")
	return ""

## Does the lobby need sending again for its pings: some seat's moved by
## PING_RESEND_MS or more, or changed band (known <-> unknown too)? Seats are
## matched by family and slot; a seat missing from `before` counts as changed.
static func ping_needs_resend(before: LobbyState, after: LobbyState) -> bool:
	if after == null:
		return false
	if before == null:
		return true
	for seat: LobbyState.Seat in after.seats:
		var was: LobbyState.Seat = before.seat_at(seat.team, seat.slot)
		if was == null:
			return true
		if ping_band(was.ping_ms) != ping_band(seat.ping_ms):
			return true
		if seat.ping_ms >= 0 and absi(seat.ping_ms - was.ping_ms) >= PING_RESEND_MS:
			return true
	return false

## This machine's ping as the HUD shows it: a guest's round trip to the host; a
## host's worst guest's. -1 = unknown (solo, nobody there yet).
func shown_ping_ms() -> int:
	if not ping_shows(role) or transport == null:
		return -1
	if role == Role.GUEST:
		return transport.round_trip_ms(SessionTransport.HOST_PEER)
	var worst: int = -1
	for peer: int in transport.peers():
		worst = maxi(worst, transport.round_trip_ms(peer))
	return worst

## As shown_ping_ms, for the share of packets lost (0 when unknown).
func shown_packet_loss() -> float:
	if not ping_shows(role) or transport == null:
		return 0.0
	if role == Role.GUEST:
		return transport.packet_loss(SessionTransport.HOST_PEER)
	var worst: float = 0.0
	for peer: int in transport.peers():
		worst = maxf(worst, transport.packet_loss(peer))
	return worst

var _ping_checked_ms: int = -PING_REFRESH_MS
var _ping_bad_since_ms: int = -1
var _ping_notice_ms: int = -1

## Called every frame with the frame's clock. The host, while the lobby gathers,
## looks at the pings once a second and sends the lobby again if one moved
## (`ping_needs_resend`). During a raid, returns the notice line when one is due
## ("" otherwise). Nothing at all solo.
func follow_ping(now_ms: int) -> String:
	if not ping_shows(role) or transport == null:
		return ""
	var world: SimWorld = outcome_world()
	if world == null:
		return ""
	if world.match_phase == SimWorld.MatchPhase.WAITING:
		_ping_bad_since_ms = -1
		if role == Role.HOST and now_ms - _ping_checked_ms >= PING_REFRESH_MS:
			_ping_checked_ms = now_ms
			if ping_needs_resend(_seats_seen, lobby_view()):
				publish_lobby()
		return ""
	if world.match_phase == SimWorld.MatchPhase.MATCH_END:
		_ping_bad_since_ms = -1
		return ""
	var ms: int = shown_ping_ms()
	var loss: float = shown_packet_loss()
	if not ping_bad(ms, loss):
		_ping_bad_since_ms = -1
		return ""
	if _ping_bad_since_ms < 0:
		_ping_bad_since_ms = now_ms
	var since_last: float = -1.0 if _ping_notice_ms < 0 else (now_ms - _ping_notice_ms) / 1000.0
	if not ping_notice_due((now_ms - _ping_bad_since_ms) / 1000.0, since_last):
		return ""
	_ping_notice_ms = now_ms
	return ping_notice_text(ms, loss)

## PT15-2: Kid Swap changes who a seat is, so it is the host's choice in a match.
## The host and a solo game follow their own saved setting (F8 and the Settings
## box change it) and tell guests when it changes; a guest takes the host's from
## each lobby frame (`_receive_lobby`) and never from its own setting. Called
## every frame by GameMain.
func follow_kid_swap() -> void:
	if role == Role.GUEST:
		return
	var want: int = 1 if TeamTell.current().kid_swap else 0
	if TeamTell.match_kid_swap == want:
		return
	TeamTell.match_kid_swap = want
	publish_lobby()

## The bots' difficulty (PT14-8): on the host and solo the player's choice; on a
## guest the host's, from the lobby state.
func bot_difficulty() -> int:
	if role == Role.GUEST:
		return _lobby_heard.bot_difficulty if _lobby_heard != null else MatchLevel.DEFAULT_BOT_DIFFICULTY
	return _level.bot_difficulty if _level != null else MatchLevel.DEFAULT_BOT_DIFFICULTY

## The host (or solo) picks the bots' difficulty in the lobby (PT14-8): every bot
## starts again from a fresh director on the new profile, and guests are told.
func set_bot_difficulty(index: int) -> void:
	if role == Role.GUEST or _level == null or crew == null:
		return
	var level: int = clampi(index, 0, MatchLevel.BOT_DIFFICULTIES.size() - 1)
	var loaded: BotProfileDef = MatchLevel.load_bot_profile(level)
	if loaded == null or level == _level.bot_difficulty:
		return
	settle_bots()
	_level.bot_difficulty = level
	_level.bot_profile = loaded
	crew.use_profile(loaded)
	publish_lobby()

## The map (PT26-1): on the host and solo the one being played; on a guest the
## host's, from the lobby state (House before it arrives).
func map_index() -> int:
	if role == Role.GUEST:
		return _lobby_heard.map_index if _lobby_heard != null else MatchLevel.DEFAULT_MAP
	return _level.map_index if _level != null else MatchLevel.DEFAULT_MAP

## The seat message for a body: which one, and the size and map it plays at.
func _seat_frame(actor: int) -> PackedByteArray:
	return MatchChannel.frame_seat(actor, _level.mode.team_size, _level.map_index)

## May the host (or solo) still change the map? Only before the match starts.
func can_switch_level() -> bool:
	return role != Role.GUEST and lobby != null and lobby.phase == Lobby.Phase.GATHERING and in_lobby()

## The host picked another map in the open lobby (PT26-1, REVIEW). The transport,
## the lobby and everyone's seat stay; the level, the world and the bots are new
## (`world` freshly built from `level`, at the same team size). Every guest is sent
## the new world and its seat again, sees another map than its own there, and
## rejoins on it under its identity, which gives it back this seat. False =
## refused (a guest, or the match has started), nothing changed.
func switch_level(level: MatchLevel, world: SimWorld) -> bool:
	if level == null or world == null or not can_switch_level():
		return false
	settle_bots()
	_bot_job = null
	# The clock runs on: the reconnect grace and the guests' stamps count in ticks.
	world.tick = _authoritative.tick
	_level = level
	_authoritative = world
	_held.clear()
	_recent_ticks.clear()
	_last_snapshot_tick = world.tick
	for id: int in world.actor_ids():
		var actor: SimEntity = world.get_entity(id)
		var seat: LobbySeat = lobby.seat_at(actor.team, actor.slot)
		if seat != null:
			seat.actor_id = id
	crew = BotCrew.create(level.bot_profile, NavGraph.of(world.surface), world.rng.state)
	for seat: LobbySeat in lobby.seats:
		if seat.occupancy == LobbySeat.Occupancy.BOT and seat.is_being_held():
			crew.take_over(world, seat.actor_id)
	_sent_actor.clear()
	_after_seats_moved()
	if transport != null:
		for peer: int in _seat_of_peer:
			if peer == SessionTransport.HOST_PEER:
				continue
			transport.send(peer, MatchChannel.frame(MatchChannel.TAG_SNAPSHOT, WorldSnapshot.capture(world)))
			transport.send(peer, _seat_frame(_seat_of_peer[peer].actor_id))
			_sent_actor[peer] = _seat_of_peer[peer].actor_id
	return true

## The lineup title seed (PT6-9) every machine picks the lineup titles from: on
## the host and solo drawn at Start and before every rematch (the members'
## generator, never a world's); on a guest the host's, from the lobby state.
func lineup_seed() -> int:
	var view: LobbyState = lobby_view()
	return view.title_seed if view != null else 0

## The crouch rule this machine's match plays (PT6-5): on the host and solo the
## player's setting, stamped on at launch; on a guest the host's, from the lobby.
func crouch_rule() -> int:
	return int(_level.mode.crouch_rule) if _level != null and _level.mode != null else 0

## This machine's player asks to play member `slot` of their family, or
## `Lobby.RANDOM` (PT4-3). On the host it is decided at once (a refusal lands in
## `member_notice`); a guest asks the host, whose answer comes back as the state.
## `team` (PT8-4): a member of that family (an empty or bot-held seat of the
## other family may be taken); &"" = the player's own.
func request_member(slot: int, team: StringName = &"") -> void:
	member_notice = ""
	match role:
		Role.GUEST:
			if transport != null and actor_id != SimEntity.NO_ENTITY:
				transport.send(SessionTransport.HOST_PEER,
					MatchChannel.frame_lobby(LobbyState.request(slot, player_name, team)))
		_:
			if lobby == null:
				return
			member_notice = lobby.choose(identity, slot, team)
			if member_notice == "":
				_after_seats_moved()

## The lobby's "Fill empty seats with bots" switch (PT8-4), host and solo, while
## gathering: on fills the empty seats now; off lets every filler bot go and
## empties its seat (a bot holding a seat for an absent player stays). Everyone
## hears the new state.
func set_bots(on: bool) -> void:
	if role == Role.GUEST or lobby == null or lobby.phase != Lobby.Phase.GATHERING:
		return
	lobby.bots_enabled = on
	if on:
		_refill()
	else:
		for seat: LobbySeat in lobby.seats:
			if seat.occupancy == LobbySeat.Occupancy.BOT and seat.held_for == "":
				if crew.drives(seat.actor_id):
					crew.release(_authoritative, seat.actor_id)
				seat.clear_occupant()
	publish_lobby()

# ---- the host arranging the teams (PT11-7) ----
# Seats are named by family and slot, as the lobby panel's cards are. Host only,
# while gathering; a refusal lands in `member_notice` (shown under the cards).

## The player on `from_team`/`from_slot` to the empty or bot seat `to_team`/`to_slot`.
func host_move(from_team: StringName, from_slot: int, to_team: StringName, to_slot: int) -> void:
	var who: LobbySeat = _arranged_seat(from_team, from_slot)
	if who == null:
		return
	_arranged(lobby.host_move(who.identity, to_team, to_slot))

## The players on two seats exchange seats.
func host_swap(team_a: StringName, slot_a: int, team_b: StringName, slot_b: int) -> void:
	var a: LobbySeat = _arranged_seat(team_a, slot_a)
	var b: LobbySeat = _arranged_seat(team_b, slot_b)
	if a == null or b == null:
		return
	_arranged(lobby.host_swap(a.identity, b.identity))

## Removes the player on that seat from the lobby: they are told (TAG_KICK) and
## close their own session; their seat empties and the bot fill runs.
func kick(team_id: StringName, slot: int) -> void:
	var who: LobbySeat = _arranged_seat(team_id, slot)
	if who == null:
		return
	var peer: int = who.peer
	member_notice = lobby.kick(who.identity)
	if member_notice != "":
		return
	if transport != null and peer != 0:
		transport.send(peer, MatchChannel.frame_kick())
	_sent_actor.erase(peer)
	_after_seats_moved()

## The "Lock teams" switch. Everyone hears it (LobbyState.locked).
func set_locked(on: bool) -> void:
	if role == Role.GUEST or lobby == null:
		return
	member_notice = lobby.set_locked(on)
	publish_lobby()

func is_locked() -> bool:
	var view: LobbyState = lobby_view()
	return view != null and view.locked

## The person's seat at `team_id`/`slot` for the host to arrange, else null.
func _arranged_seat(team_id: StringName, slot: int) -> LobbySeat:
	member_notice = ""
	if role == Role.GUEST or lobby == null:
		return null
	var seat: LobbySeat = lobby.seat_at(team_id, slot)
	if seat == null or not seat.is_persons() or seat.identity == "":
		return null
	return seat

func _arranged(refused: String) -> void:
	member_notice = refused
	if refused == "":
		_after_seats_moved()

## Start: Random players draw their members (the host's own generator), seats
## settle, and choices are fixed. Called by the game just before the bot fill
## and the start command, on the host and in a solo game.
func start_from_lobby() -> void:
	if role == Role.GUEST or lobby == null:
		return
	lobby.resolve_random(_member_draws())
	title_seed = _member_draws().randi()
	_draw_match_seed()
	_after_seats_moved()
	lobby.begin()

## A rematch (PT6-1): Random players draw their members again before it starts,
## so each match of a session is its own draw. Host and solo only; a guest whose
## body moved is re-seated by TAG_SEAT, and the bot fill follows, as at Start.
func redraw_members() -> void:
	if role == Role.GUEST or lobby == null or lobby.phase != Lobby.Phase.IN_MATCH:
		return
	lobby.redraw_random(_member_draws())
	title_seed = _member_draws().randi()
	_draw_match_seed()
	_after_seats_moved()

## The next match's seed (PT14-1): `--seed=N` when given, else a fresh non-zero
## draw from the host's own generator (never a world's).
func _draw_match_seed() -> void:
	match_seed = fixed_seed
	while match_seed == 0:
		match_seed = _member_draws().randi()

## The seed of the match this machine plays (PT14-1): the host's and solo's own;
## on a guest the host's, from the lobby state (0 before it arrives).
func shown_seed() -> int:
	var view: LobbyState = lobby_view()
	return view.match_seed if view != null else 0

func _member_draws() -> RandomNumberGenerator:
	if _member_rng == null:
		_member_rng = RandomNumberGenerator.new()
		_member_rng.randomize()
	return _member_rng

## After players moved between seats: who holds which body follows the lobby.
## Bots let go of every seat a person now holds, the peer table is rebuilt, the
## host's own body and any guest whose body moved are re-seated (a fresh
## TAG_SEAT), the bot fill runs again for the seats left behind, and everyone
## hears the new state.
func _after_seats_moved() -> void:
	_seat_of_peer.clear()
	for seat: LobbySeat in lobby.seats:
		if seat.occupancy != LobbySeat.Occupancy.HUMAN:
			continue
		if crew.drives(seat.actor_id):
			crew.release(_authoritative, seat.actor_id)
		if seat.presence == LobbySeat.Presence.PRESENT and seat.identity != "":
			_seat_of_peer[seat.peer] = seat
		if seat.identity == identity:
			actor_id = seat.actor_id
		elif _sent_actor.has(seat.peer) and _sent_actor[seat.peer] != seat.actor_id \
				and transport != null:
			transport.send(seat.peer, _seat_frame(seat.actor_id))
			_sent_actor[seat.peer] = seat.actor_id
	# A seat nobody sits in any more must not keep a person's bot label.
	for seat: LobbySeat in lobby.seats:
		if seat.is_open() and crew.drives(seat.actor_id):
			crew.release(_authoritative, seat.actor_id)
	_refill()
	publish_lobby()

func _refill() -> void:
	fill_bots()

## PT16-2: Start's refusal for this lobby (a words key), &"" when it may start.
## Only while gathering; a guest's comes from the host's state.
func start_refusal() -> StringName:
	if role == Role.GUEST:
		var view: LobbyState = lobby_view()
		return Lobby.START_EMPTY_FAMILY if view != null and view.start_blocked else &""
	if lobby == null or lobby.phase != Lobby.Phase.GATHERING:
		return &""
	return lobby.start_refusal()

## PT16-2: after Start's fill, which bodies the match keeps: the seated people and
## the bots (`Lobby.body_roster`). Host and solo; the start command carries it.
func settle_roster() -> void:
	match_roster = []
	if role == Role.GUEST or lobby == null or crew == null:
		return
	match_roster = lobby.body_roster(crew.actor_ids())

## The bot fill (PT16-1), the one way any caller fills seats: bots (when on) take
## only seats no person holds. Every human seat of the lobby, a guest's included,
## is reserved on the crew first, plus `local_seats` (this machine's own seats, e.g.
## the debug split's second player), so a caller that knows only its own seats
## can no longer hand a guest's body to a bot.
func fill_bots(local_seats: Array[int] = []) -> void:
	if lobby == null or crew == null or _authoritative == null:
		return
	crew.reserved = lobby.human_actor_ids()
	if lobby.bots_enabled:
		lobby.note_fill(
			crew.fill_lobby(_authoritative, local_seats, _authoritative.actor_ids().size()),
			crew.declined_reason
		)

## A TAG_LOBBY frame. On the host, from a seated guest before the match starts:
## a request for a member (decided, refused with a reason to that guest only),
## or the guest's name for its OWN family (last typed wins); either way everyone
## then hears the host's copy. On a guest: the host's copy, applied as it is.
## A malformed body decodes to null and is ignored; every text in one that
## decodes is already cleaned.
func _receive_lobby(peer: int, body: PackedByteArray) -> void:
	var state: LobbyState = MatchChannel.lobby_state_of(body)
	if state == null:
		# PA-3: the host's lobby frame in another layout = another version of the
		# game (an older host that does not check the HELLO's version).
		if role == Role.GUEST and peer == SessionTransport.HOST_PEER and failure == "" \
				and LobbyState.other_version(body):
			failure = version_failure("")
		return
	match role:
		Role.HOST:
			var seat: LobbySeat = _seat_of_peer.get(peer, null)
			if seat == null:
				return
			# PT5-1: every guest frame says what the guest is called; the host
			# cleans and numbers it. A name is not a lobby-only thing (a guest
			# rejoining mid-match says it again), so it is taken before the check.
			var was_called: String = seat.display_name
			lobby.rename(seat.identity, state.player)
			if state.wanted == LobbyState.PLAYER_ONLY or not in_lobby():
				if seat.display_name != was_called:
					publish_lobby()
				return
			if state.wanted != LobbyState.NO_REQUEST:
				var refused: String = lobby.choose(seat.identity, state.wanted, state.wanted_team)
				if refused != "":
					publish_lobby(peer, refused)
				else:
					_after_seats_moved()
				return
			if not state.names.has(seat.team):
				return
			FamilyNames.set_typed(seat.team, state.names[seat.team])
			publish_lobby()
		Role.GUEST:
			if peer != SessionTransport.HOST_PEER:
				return
			for team_id: StringName in state.names:
				FamilyNames.set_typed(team_id, state.names[team_id])
			# PT6-5: the host's crouch rule, into the mode every world of this
			# machine shares (SimWorld keeps the reference). The host sends it on
			# join and on reconnect, before this guest's first live tick.
			if _level != null and _level.mode != null:
				_level.mode.crouch_rule = state.crouch_rule as GameModeDef.CrouchRule
			_hear_seats(state)
			_lobby_heard = state
			# PT15-2: the host's Kid Swap names and draws every seat here too.
			TeamTell.match_kid_swap = 1 if state.kid_swap else 0
			# Only the copy sent back to this player carries a notice; the
			# plain broadcasts that follow do not clear it (a new request does).
			if state.notice != "":
				member_notice = state.notice

## Takes a guest's input, having checked it is theirs to give.
##
## A client may only move its OWN body. Nothing downstream would catch this -
## the simulation validates whether a command is legal, not whether the person
## sending it is entitled to - so it is checked at the only place that knows
## which seat a connection belongs to.
##
## PT14-2: the input comes as the guest's groups of its last few ticks, by stamp,
## repeated in every packet; a stamp already taken is a repeat and dropped. A
## group older than one already taken arrived out of order: its movement and
## stance are stale by then (the newer group's are in force) and are dropped,
## its actions (grab, seize, throw...) are kept.
func _accept_input(peer: int, body: PackedByteArray) -> void:
	var seat: LobbySeat = _seat_of_peer.get(peer, null)
	if seat == null:
		return
	# PT14-2: how early this guest's input lands (its stamp now vs the tick this
	# host steps next); sent back with every tick packet (SLACK_TARGET).
	var now_stamp: int = MatchChannel.stamp_of(body)
	if now_stamp > _input_timing.get(peer, Vector2i(-1, 0)).x:
		_input_timing[peer] = Vector2i(now_stamp, now_stamp - _authoritative.tick)
	var groups: Dictionary[int, Array] = CommandCodec.decode_ticks(MatchChannel.groups_of(body))
	var stamps: Array[int] = []
	stamps.assign(groups.keys())
	stamps.sort()
	var seen: Dictionary = _input_seen.get_or_add(peer, {})
	var newest: int = _input_newest.get(peer, -1)
	for stamp: int in stamps:
		# Past the window `seen` remembers, a stamp can only be a repeat that
		# wandered (every group rides in REDUNDANCY packets in a row).
		if seen.has(stamp) or stamp <= newest - 2 * REDUNDANCY:
			net_stats.duplicate_inputs += 1
			continue
		seen[stamp] = true
		for command: SimCommand in groups[stamp]:
			if command.actor_id != seat.actor_id or command.issued_tick != stamp:
				continue # not their body, or not this group's; dropped without comment
			if stamp < newest and (command is MoveCommand or command is StanceCommand):
				continue
			_held.append(command)
		newest = maxi(newest, stamp)
	_input_newest[peer] = newest
	if seen.size() > 4 * REDUNDANCY:
		for old: int in seen.keys():
			if old <= newest - 2 * REDUNDANCY:
				seen.erase(old)

func close() -> void:
	if transport != null:
		transport.close()
