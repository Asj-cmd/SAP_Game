extends SceneTree
## Plays a match on two worlds joined only by a transport.
##
##   godot --headless --path godot --script res://tools/net_loopback.gd
##   godot --headless --path godot --script res://tools/net_loopback.gd -- --backend=enet
##   (`--level=<path>` plays another baked level than the house)
##
## The reference result, and the bar every backend has to clear. A host running
## bots encodes its commands, hands them to a SessionTransport, and a guest that
## has never seen a director decodes and steps. If the two agree TICK FOR TICK
## then the transport is carrying everything the simulation depends on, and a
## real one that cannot reproduce this is wrong rather than merely slower.
##
## One harness, two backends, deliberately: loopback establishes what correct
## looks like with the wire out of the picture, and ENet then has to match it
## exactly. A separate socket test would only prove that sockets work.
##
## Compared per tick rather than at the end, because two matches that finish
## alike may have diverged and converged, and the tick a disagreement STARTS on
## is the only one that says anything about the cause.
##
## LOCKSTEP is the right shape for a reference and the wrong shape for play:
## the guest waits for each tick's packet, so a real network's latency would be
## felt directly. Prediction and rollback are what remove that, and they are
## next - this establishes the thing they have to preserve.

const DEFAULT_TICKS: int = 30 * 90
var _ticks: int = DEFAULT_TICKS
## How long to wait for a session, and for each tick's packet, before giving up.
## Generous: a relayed session may genuinely take seconds, and a harness that
## times out faster than the transport connects tests nothing.
const SESSION_TIMEOUT_MS: int = 5000
const PACKET_TIMEOUT_MS: int = 5000

var _host_world: SimWorld = null
var _guest_world: SimWorld = null

## `--link` (PT14-2): the virtual clock both ends' LinkConditions read, in ms.
var _clock_ms: float = 0.0
var _host_hashes: Dictionary[int, int] = {}
var _guest_hashes: Dictionary[int, int] = {}
## `--latency-later=MS`: halfway through the measured ticks the link's one-way
## delay becomes MS (the guest's clock must follow it; -1 = unchanged).
var _latency_later: int = -1

func _initialize() -> void:
	var backend: String = "loopback"
	var latency_ms: int = 0
	var jitter_ms: int = 0
	var loss: float = 0.0
	var link_mode: bool = false
	var team_size: int = 3
	var level_path: String = MatchLevel.LEVEL_PATH
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--backend="):
			backend = arg.trim_prefix("--backend=")
		elif arg.begins_with("--latency-ms="):
			latency_ms = int(arg.trim_prefix("--latency-ms="))
		elif arg.begins_with("--jitter-ms="):
			jitter_ms = int(arg.trim_prefix("--jitter-ms="))
		elif arg.begins_with("--loss="):
			loss = float(arg.trim_prefix("--loss="))
		elif arg.begins_with("--ticks="):
			_ticks = maxi(1, int(arg.trim_prefix("--ticks=")))
		elif arg == "--link":
			link_mode = true
		elif arg == "--no-clock":
			MatchLink.pace_clock = false
		elif arg.begins_with("--latency-later="):
			_latency_later = int(arg.trim_prefix("--latency-later="))
		elif arg.begins_with("--team-size="):
			team_size = int(arg.trim_prefix("--team-size="))
		elif arg.begins_with("--level="):
			level_path = arg.trim_prefix("--level=")

	if link_mode:
		var sized: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B, level_path, team_size)
		if not sized.is_loaded():
			print("no baked level - run tools/bake_blockout.gd")
			quit(1)
			return
		quit(_run_link(sized, latency_ms, jitter_ms, loss, mini(_ticks, 3000)))
		return

	var level: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B, level_path)
	if not level.is_loaded():
		print("no baked level - run tools/bake_blockout.gd")
		quit(1)
		return

	var server: SessionTransport = _transport(backend)
	var client: SessionTransport = _transport(backend)
	if server == null or client == null:
		print("unknown backend '%s' - try loopback or enet" % backend)
		quit(1)
		return

	if backend == "loopback" and (latency_ms > 0 or loss > 0.0 or jitter_ms > 0):
		(server as LoopbackTransport).conditions = LinkConditions.new(latency_ms, loss, jitter_ms, 1)
		(client as LoopbackTransport).conditions = LinkConditions.new(latency_ms, loss, jitter_ms, 2)
		print("link: %d ms one way, %d ms jitter, %.1f%% loss" % [latency_ms, jitter_ms, loss * 100.0])

	var handle: SessionHandle = server.host_session()
	if not handle.is_valid():
		print("could not host: %s" % server.failure())
		quit(1)
		return
	client.join_session(handle)

	# Joining says nothing about having joined. Wait for the events.
	if not _await_session(server, client):
		print("session never became ready (server=%s client=%s)"
			% [server.failure(), client.failure()])
		quit(1)
		return

	_host_world = _world(level)
	_guest_world = _world(level)
	if _host_world == null or _guest_world == null:
		quit(1)
		return

	# Only the host has bots. The guest is TOLD what happened, exactly as a
	# client is - if it ran a director of its own the two would agree for the
	# wrong reason and prove nothing.
	var crew: BotCrew = BotCrew.create(
		level.bot_profile, NavGraph.of(_host_world.surface), _host_world.rng.state
	)
	crew.fill_lobby(_host_world, [], _host_world.actor_ids().size())

	var report: Dictionary = _play(server, client, crew)
	server.close()
	client.close()

	var diverged: int = report["diverged_at"]
	print("")
	print("--- %s over %s ---" % ["IN LOCKSTEP" if diverged < 0 else "DIVERGED", backend])
	print("ticks        %d" % _host_world.tick)
	print("commands     %d sent, %d bytes (%.1f bytes/tick)" % [
		report["sent"], report["bytes"],
		float(report["bytes"]) / maxf(1.0, float(_host_world.tick)),
	])
	print("host  score  %s" % _scores(_host_world))
	print("guest score  %s" % _scores(_guest_world))
	if diverged >= 0:
		print("first disagreement at tick %d" % diverged)
		_show_difference(_host_world.state_digest(), _guest_world.state_digest())
	quit(0 if diverged < 0 else 1)

## `--link` (PT14-2): a real host MatchLink and a real guest MatchLink (the
## game's own code: prediction, keyframes, the tick stream, the input stream) over
## LoopbackTransport with LinkConditions on both ends, on a virtual clock that
## moves one tick (33.3 ms) per frame, so a run is the same every time and takes
## no wall-clock waiting. The host's bots play every seat but the guest's; the
## guest walks a square (a new direction every 2 s). After the start, `ticks`
## ticks are measured: the guest's NetStats (stalls, prediction lead, corrections
## of its own and the other drawn bodies) and the host's late inputs. Every tick
## the guest confirmed must hash like the host's. Exit 0 when they agree.
func _run_link(level: MatchLevel, latency_ms: int, jitter_ms: int, loss: float, ticks: int) -> int:
	MatchLink.threaded_bots = false
	var host_world: SimWorld = _world(level)
	var host: MatchLink = MatchLink.host(level, host_world, true, "loopback")
	if host.failure != "":
		print("could not host: %s" % host.failure)
		return 1
	# The same match every run (PT14-1's --seed), so before and after compare.
	host.fixed_seed = 20261210
	var token: String = (host.transport as LoopbackTransport)._token
	var guest_worlds: Array[SimWorld] = [_world(level), _world(level), _world(level)]
	var guest: MatchLink = MatchLink.guest(level, guest_worlds, "loopback", "loopback:" + token, "netloop-guest")
	guest.player_name = "Guest"
	var clock: Callable = func() -> int: return int(_clock_ms)
	var host_link: LinkConditions = LinkConditions.new(latency_ms, loss, jitter_ms, 1)
	var guest_link: LinkConditions = LinkConditions.new(latency_ms, loss, jitter_ms, 2)
	host_link.clock = clock
	guest_link.clock = clock
	(host.transport as LoopbackTransport).conditions = host_link
	(guest.transport as LoopbackTransport).conditions = guest_link
	guest.on_confirmed_tick = func(world: SimWorld) -> void:
		if not _guest_hashes.has(world.tick):
			_guest_hashes[world.tick] = world.state_hash()
	print("link: %d ms one way, %d ms jitter, %.1f%% loss, %dv%d, %d ticks measured" % [
		latency_ms, jitter_ms, loss * 100.0, level.mode.team_size, level.mode.team_size, ticks])

	var directions: Array[Vector3] = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	var started_at: int = -1
	var seated_frames: int = 0
	var frame: int = 0
	var heading: int = -1
	var guest_ms: PackedFloat64Array = PackedFloat64Array()
	while true:
		frame += 1
		if frame > 600 + ticks * 2:
			print("--- LINK FAILED: ran out of frames (seated %s, started %d)" % [guest.is_ready(), started_at])
			return 1
		_clock_ms += 1000.0 / 30.0
		host.poll_network()
		if host.failure != "" or guest.failure != "":
			print("--- LINK FAILED: host '%s' guest '%s'" % [host.failure, guest.failure])
			return 1
		var host_commands: Array[SimCommand] = []
		if started_at < 0 and guest.is_ready():
			seated_frames += 1
			if seated_frames == 30:
				host.start_from_lobby()
				host_commands.append(MatchCommand.start(host_world.tick, host.match_seed))
				started_at = host_world.tick
				print("lobby  %s" % guest.net_stats.describe())
				host.net_stats = MatchLink.NetStats.new()
				guest.net_stats = MatchLink.NetStats.new()
		if started_at >= 0 and _latency_later >= 0 and host_world.tick == started_at + ticks / 2:
			host_link.latency_ms = _latency_later
			guest_link.latency_ms = _latency_later
			print("half way: guest %s" % guest.net_stats.describe())
			print("half way: %d ms one way from now" % _latency_later)
		host.advance(host_commands)
		_host_hashes[host_world.tick] = host_world.state_hash()

		var guest_started: int = Time.get_ticks_usec()
		guest.poll_network()
		var guest_commands: Array[SimCommand] = []
		if started_at >= 0 and guest.is_ready():
			var want: int = (frame / 60) % directions.size()
			if want != heading:
				heading = want
				guest_commands.append(MoveCommand.move(guest.actor_id, directions[want], 0))
		guest.advance(guest_commands)
		if started_at >= 0:
			# The guest's own cost per frame: the rebuild replays `lead` ticks.
			var spent: float = float(Time.get_ticks_usec() - guest_started) / 1000.0
			guest_ms.append(spent)
		if started_at >= 0 and host_world.tick >= started_at + ticks:
			break

	var compared: int = 0
	var differ: int = -1
	for tick: int in _guest_hashes:
		if tick <= started_at or not _host_hashes.has(tick):
			continue
		compared += 1
		if _guest_hashes[tick] != _host_hashes[tick] and (differ < 0 or tick < differ):
			differ = tick
	var stats: MatchLink.NetStats = guest.net_stats
	stats.late_inputs = host.net_stats.late_inputs
	stats.duplicate_inputs = host.net_stats.duplicate_inputs
	print("LINK stats %s" % JSON.stringify({
		"latency_ms": latency_ms, "loss": loss, "ticks": stats.guest_ticks,
		"stall_ticks": stats.stall_ticks, "longest_stall": stats.longest_stall,
		"lead_mean": snappedf(stats.mean_lead(), 0.01), "lead_max": stats.lead_max,
		"own_corrections": stats.corrections, "own_max_cm": snappedf(stats.correction_max, 0.1),
		"own_mean_cm": snappedf(stats.correction_sum / maxf(1.0, float(stats.corrections)), 0.1),
		"other_corrections": stats.other_corrections, "other_max_cm": snappedf(stats.other_max, 0.1),
		"other_mean_cm": snappedf(stats.other_sum / maxf(1.0, float(stats.other_corrections)), 0.1),
		"teleports": stats.teleports, "late_keyframes": stats.keyframes_replayed, "late_inputs": stats.late_inputs,
		"duplicate_inputs": stats.duplicate_inputs, "compared": compared,
		"slack": stats.slack, "clock_jumps": stats.clock_jumps, "clock_holds": stats.clock_holds,
	}))
	print("guest  %s" % stats.describe())
	guest_ms.sort()
	if not guest_ms.is_empty():
		print("guest cost per frame: median %.2f ms, p99 %.2f ms, worst %.2f ms" % [
			guest_ms[guest_ms.size() / 2], guest_ms[int(guest_ms.size() * 0.99)], guest_ms[-1]])
	host.close()
	guest.close()
	if differ >= 0:
		print("--- LINK DIVERGED at tick %d (%d ticks compared)" % [differ, compared])
		return 1
	if compared < ticks / 2:
		print("--- LINK FAILED: only %d ticks compared" % compared)
		return 1
	print("--- LINK AGREES (%d ticks compared)" % compared)
	return 0

func _transport(backend: String) -> SessionTransport:
	match backend:
		"loopback":
			return LoopbackTransport.new()
		"enet":
			return ENetTransport.new()
		"steam":
			return SteamTransport.new()
	return null

## Waits for both ends to report themselves usable.
##
## Polls rather than assuming, because that is the contract: join_session
## returned nothing and a relayed session is not ready when it is asked for.
func _await_session(server: SessionTransport, client: SessionTransport) -> bool:
	var deadline: int = Time.get_ticks_msec() + SESSION_TIMEOUT_MS
	while Time.get_ticks_msec() < deadline:
		for transport: SessionTransport in [server, client]:
			for event: NetEvent in transport.poll():
				if event.kind == NetEvent.Kind.SESSION_FAILED:
					return false
		if server.state() == SessionTransport.State.READY \
			and client.state() == SessionTransport.State.READY \
			and not server.peers().is_empty():
			return true
		OS.delay_msec(1)
	return false

func _play(server: SessionTransport, client: SessionTransport, crew: BotCrew) -> Dictionary:
	var sent: int = 0
	var bytes: int = 0
	var diverged_at: int = -1

	# The opening command goes over the wire like everything else.
	if not _exchange(server, client, [MatchCommand.start()] as Array[SimCommand]):
		return {"sent": 0, "bytes": 0, "diverged_at": 0}

	for tick: int in _ticks:
		var commands: Array[SimCommand] = crew.drain(_host_world, _host_world.tick)
		sent += commands.size()
		bytes += CommandCodec.encode_batch(commands).size()
		if not _exchange(server, client, commands):
			diverged_at = tick
			break
		if _host_world.state_hash() != _guest_world.state_hash():
			diverged_at = tick
			break
	return {"sent": sent, "bytes": bytes, "diverged_at": diverged_at}

## One tick across the wire: send, wait for arrival, step both.
##
## The guest steps only what actually arrived. Reconstructing a missing tick
## from what the host did would be the harness quietly repairing the thing it
## exists to detect.
func _exchange(
	server: SessionTransport,
	client: SessionTransport,
	commands: Array[SimCommand]
) -> bool:
	server.broadcast(CommandCodec.encode_batch(commands))
	var arrived: PackedByteArray = _await_packet(server, client)
	if arrived.is_empty():
		return false
	_host_world.step(commands)
	_guest_world.step(CommandCodec.decode_batch(arrived))
	return true

## An empty batch is still a batch - a tick where nobody did anything must
## arrive, or the guest cannot tell "nothing happened" from "nothing came".
func _await_packet(server: SessionTransport, client: SessionTransport) -> PackedByteArray:
	var deadline: int = Time.get_ticks_msec() + PACKET_TIMEOUT_MS
	while Time.get_ticks_msec() < deadline:
		server.poll()
		for event: NetEvent in client.poll():
			if event.kind == NetEvent.Kind.PAYLOAD:
				return event.payload
			if event.kind == NetEvent.Kind.PEER_LEFT:
				return PackedByteArray()
		OS.delay_msec(0)
	return PackedByteArray()

func _world(level: MatchLevel) -> SimWorld:
	var world: SimWorld = SimWorld.new(20260802)
	if not world.configure(
		level.mode, level.tuning, level.zones, level.teams, level.collision, level.surface
	):
		for failure: String in world.content_failures:
			print("content rejected: %s" % failure)
		return null
	world.add_system(MovementSystem.new())
	world.add_system(CarrySystem.new())
	world.add_system(CaptureSystem.new())
	world.add_system(ScoringSystem.new())
	world.add_system(MatchFlowSystem.new())
	world.populate_roster()
	return world

func _scores(world: SimWorld) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for team_id: StringName in world.sorted_team_ids():
		parts.append("%s %d/%d" % [
			team_id, world.score_for(team_id), world.round_wins_for(team_id),
		])
	return "  ".join(parts)

func _show_difference(left: String, right: String) -> void:
	var a: PackedStringArray = left.split(";")
	var b: PackedStringArray = right.split(";")
	var shown: int = 0
	for i: int in mini(a.size(), b.size()):
		if a[i] == b[i] or shown >= 4:
			continue
		print("  host : %s" % a[i])
		print("  guest: %s" % b[i])
		shown += 1
