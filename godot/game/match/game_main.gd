class_name GameMain
extends Node3D
## The grey-box playable slice: plain shapes, standard third-person controls.
##
## Purpose is a FEEL TEST, not a demo. It exists to settle safe-room variant A
## against variant B by playing them, and to tune movement before a house is
## modelled around numbers nobody has felt.
##
## SINGLE VIEW is the default, because the real game is online: one player, one
## camera, one mouse. Split-screen survives as a debug mode (F2) for watching
## two bodies at once while tuning, and it cannot be the default because a
## mouse cannot be shared - in that mode both seats need pads.
##
## The contract that matters here is one-directional (ARCHITECTURE.md §1). This
## layer READS simulation state and EMITS commands. It never writes into the
## world. The only physics in the scene belongs to the camera arm, and no rule
## ever consults it (§6).

## Presentation-only collision layer. The spring arm collides with these; the
## simulation has its own geometry and never asks the physics server anything.
const CAMERA_COLLISION_LAYER: int = 2

## Visual height of an actor capsule. The simulation models a body as a sphere
## of tuning.actor_radius, so the mesh is taller than the collider - a known
## simplification, called out because it is why the mesh needs a vertical
## offset to stand ON the floor rather than half-sunk into it.
const ACTOR_HEIGHT: float = 180.0
## Where the modelled bundle lives. Absent until Blender has been run, which is
## a supported state - see _cash_model.
const CASH_MODEL: String = "res://art/models/cash.glb"
## How proud of the floor a team's floor tint sits. Enough to win the depth
## test against the floor it is laid on, little enough not to be a step.
const PATCH_THICKNESS: float = 0.6
## How far under the ground the lot's ground box is DRAWN when the exterior
## lays its lawn over it: below the horizon plane (WorldBackdrop.GROUND_DROP),
## 1.5 clear of it, so no two ground surfaces lie within 1.5 (PT11-3).
const LOT_TOP_DROP: float = 3.0
## How far below the top of a room's zone its ceiling lamp hangs: the slab
## above (40) plus a fitting's drop.
const CEILING_LAMP_DROP: float = 60.0

const SNAP_DISTANCE: float = 400.0
## Confirmed states kept for interpolating remote bodies. A second or so: enough
## to ride out a late packet, short enough that nothing stale is ever drawn.
const CONFIRMED_HISTORY: int = 32
## Ceiling on catch-up steps in one frame. Without it a long stall makes the
## next frame simulate the whole gap, which stalls again.
const MAX_STEPS_PER_FRAME: int = 5

var world: SimWorld = null
var level: MatchLevel = null
## Whichever end of the match this window is. Owns the transport, the lobby and
## the bots; presentation asks it where to draw and what is true.
var link: MatchLink = null
var players: Array[LocalPlayerInput] = []
## Bots filling the seats no local player took. On by default here because
## split-screen is a debug mode now, which makes this the only way to see the
## rules exercised by somebody other than yourself.
var _bots_enabled: bool = true

## The two most recent simulation states. Rendering interpolates between them,
## which lets a 30 Hz simulation drive any refresh rate without the simulation
## knowing a screen exists (§7).
var _previous: Dictionary[int, SimEntity] = {}
var _accumulator: float = 0.0

var _actor_views: Dictionary[int, MeshInstance3D] = {}
var _bundle_base: Dictionary[int, Vector3] = {}
## Per drawn figure: its animation driver (P2-3), absent when the figure has no
## animation set (fallback models, capsules), and the confirmed state it was
## last driven from, to spot one-shots (_animate).
var _animators: Dictionary[int, FigureAnimator] = {}
## The last figure each one-shot fired on (`throw`, `grab`, `seize`, `free`), for
## `--capture-follow=on:<one-shot>`.
var _anim_fired: Dictionary[StringName, int] = {}
## Capsule height currently being drawn per actor, eased toward the stance's
## target. Presentation state, never read by a rule.
var _view_heights: Dictionary[int, float] = {}
## Which way each drawn body is pointing, eased toward its travel direction.
## Presentation state; no rule reads it.
var _facings: Dictionary[int, float] = {}
var _geometry: Node3D = null
var _seats: CanvasLayer = null
var _cameras: Array[ChaseCamera] = []
var _split_screen: bool = false
## Holds every on-screen text label, so a clean capture can hide them in one go.
var _text_layer: CanvasLayer = null
## One line shown while the debug HUD is hidden: how to get it back, plus the
## network status a host or guest cannot do without (the join code, connecting).
var _hud_hint: Label = null
## The debug HUD is a developer's view, not a player's: off by default, [F1]
## toggles it, `--debug-hud` starts with it on.
var _debug_hud_visible: bool = false
var _banner: Label = null
## Round, clock and score, always on (MatchStatus), and the big centred message
## between rounds and at the end of the match.
var _status: Label = null
var _headline: Label = null
var _match_hud: MatchHud = null
var _guide: FirstRunGuide = FirstRunGuide.new()
## The D3 team tell's marker and minimap (TeamTell, P2-4), on their own layer:
## they are the game's HUD, not debug text, so `--capture-hud` keeps them in a
## clean shot.
var _tell_layer: CanvasLayer = null
var _tell_overlay: TeamTellOverlay = null
## The team the overlay's map was turned for (re-set when this machine's seat
## changes team).
var _tell_team: StringName = &""
## Drawn-only capture stand-ins (`--capture-figure=...,team_b:2`), shown by the
## team tell like live bodies.
var _tell_extras: Array[TeamTellOverlay.Body] = []
## The disc under every body and loose bundle (ContactShadows, P3-5), and the
## drawn-only capture stand-ins and props that get one too (their feet are their
## origin; meta `shadow_radius`).
var _contact_shadows: ContactShadows = null
var _shadow_extras: Array[Node3D] = []
## PT19-3: the doors in the doorways, swung from the drawn bodies (MatchRender).
const DOOR_SWINGER := preload("res://game/art/door_swinger.gd")
var _doors: DOOR_SWINGER = null
## Enter was pressed on the result screen; sent with the next tick.
var _rematch_asked: bool = false
## Start was pressed (PT14-1): the start command goes out with the next tick.
var _start_asked: bool = false
## Confirmed states, kept so remote bodies can be drawn BETWEEN them.
##
## A guest is told where everyone else was, whenever packets happen to arrive.
## Drawing that straight is visible jitter. Drawing it a couple of ticks in the
## past means there is always a later state to interpolate towards - a few tens
## of milliseconds of staleness on other players, bought with smooth motion.
var _confirmed_frames: Array[Dictionary] = []
var _remote_clock: float = 0.0
var _seat_shown: int = SimEntity.NO_ENTITY

var _show_paths: bool = false

## How this window takes part in a match, and with what. Filled from the command
## line when one was given, otherwise from the menu - so the tools and the frame
## capture, which pass flags, never see the menu at all.
var _role: MatchLink.Role = MatchLink.Role.LOCAL
var _join_code: String = ""
var _advertise: String = ""
## Dedicated host (`--dedicated`, run with --headless): a host with no player of
## its own. It waits for a first guest, starts the match after a delay (bots
## fill the rest) and rematches by itself so the server keeps serving.
var _dedicated: bool = false
var _dedicated_wait: float = 15.0
var _dedicated_clock: float = -1.0 # counts down once the first guest is seated
var _dedicated_started: bool = false
var _dedicated_results: float = 0.0
var _identity: String = ""
var _backend: String = "enet"
## Bodies a side. From `--team-size=N` or the menu; a guest takes the host's
## (it is told with its seat and rejoins if it guessed wrong, see _rejoin_at).
var _team_size: int = MatchLevel.DEFAULT_TEAM_SIZE
## The map this session plays (PT26-1, MatchLevel.MAPS): `_chosen_map` for a solo
## or hosted game; a guest takes the host's the way it takes the size.
var _map: int = MatchLevel.DEFAULT_MAP
var _menu: MainMenu = null
var _pause: PauseMenu = null
var _results: ResultsPanel = null
## PT15-6: the screen fade (game/match/screen_fade.gd, preloaded: no class_name).
const SCREEN_FADE := preload("res://game/match/screen_fade.gd")
var _fade: SCREEN_FADE = null
## PT16-7 (debug): the two-instance case driver (game/debug/net_case.gd, preloaded).
const NET_CASE := preload("res://game/debug/net_case.gd")
## PT16-7 (debug): when set, this machine's commands each tick come from it (called
## with the drawn world) instead of the local seats' keys. Only `--net-smoke-case=`
## sets it; empty in every normal run.
var autopilot: Callable = Callable()
## PT15-8: the emote wheel (game/match/emote_wheel.gd, preloaded: no class_name),
## shown while seat 0 holds the emote key during live play.
const EMOTE_WHEEL := preload("res://game/match/emote_wheel.gd")
var _emote_wheel: EMOTE_WHEEL = null
## Per-player counts for the results receipt (PT6-10), from the confirmed world.
var _tally: MatchTally = MatchTally.new()
## The match end sequence (PT2-7), between MATCH_END and the results panel.
var _end: EndSequence = null
## The sequence has run (or was skipped, or is not wanted) for this match end:
## the results panel may open. Cleared whenever the match is not over.
var _end_done: bool = false
## This session has seen the match NOT over, so a MATCH_END now is one that
## happened while watching (joining a finished match shows no sequence).
var _end_saw_play: bool = false
## `--capture-screen=end`: the winner the capture pretends (mid-match world).
var _end_forced: StringName = &""
## Started from the menu rather than from flags, so a failure goes back there
## with its reason instead of leaving a dead screen behind a banner.
var _from_menu: bool = false
## A menu-hosted match waits in the lobby panel until Start is pressed.
var _lobby_wait: bool = false
var _lobby: LobbyPanel = null
## The member this machine's player asks for when seated (PT4-3): a slot of
## their family, or Lobby.RANDOM.
var _wanted_member: int = 0
## PA-7: this session is the title screen's Practice (MenuFlow._on_practice);
## cleared on the way back to the menu.
var _practice: bool = false
var _member_asked: bool = false

## Sound (P5-3): presentation only, fed from the confirmed state in `_animate` / `_render`.
var audio: GameAudio = GameAudio.new()

## Deadpan feedback (P5-4): event line, vanish puff, cut, camera nudge. Presentation only.
var feedback: GameFeedback = GameFeedback.new()

## Debug frame captures: staging, posing screens, chase / follow shots (PA-4 split).
var posing: CapturePosing = CapturePosing.new(self)

## Draws the match: bodies, bundles, animation, facings, fades (PA-4 split).
var drawing: MatchRender = MatchRender.new(self)

## The match end: end sequence, its cast and sets, the receipt seed (PA-4 split).
var ending: EndFlow = EndFlow.new(self)

## Builds and refreshes the match HUD and its text lines (PA-4 split).
var hud_driver: MatchHudDriver = MatchHudDriver.new(self)

## Menus, lobby, launching and leaving a session (PA-4 split).
var menus: MenuFlow = MenuFlow.new(self)

func _ready() -> void:
	# PA-2: the log's header (version, OS, GPU, renderer...) before anything is built,
	# so a player's godot.log says what machine it came from.
	ErrorLog.print_header()
	# PT13-6: a Retina Mac gives the window in device pixels (2x the points), so the
	# 2D layer is scaled by the screen's scale and text keeps its size there (Windows
	# reports 1; `--ui-scale=N` forces it, the Retina stand-in); a window smaller than
	# the 1600x900 the screens are laid out for is fitted down to it.
	hud_driver._apply_ui_scale()
	get_window().size_changed.connect(hud_driver._apply_ui_scale)
	add_child(audio)
	Input.joy_connection_changed.connect(_on_joy_changed)
	LocalPlayerInput.add_pad_menu_buttons()
	_build_lighting()
	hud_driver._build_hud()
	_emote_wheel = EMOTE_WHEEL.new()
	_emote_wheel.visible = false
	_text_layer.add_child(_emote_wheel)
	# The debug split can be asked for at startup as well as with F2, so an
	# unattended run can capture a frame of it. A mode nobody can screenshot is
	# a mode that quietly rots.
	_split_screen = OS.get_cmdline_user_args().has("--split")
	_read_command_line()
	# PA-1: this machine's family colours, before anything is built or drawn.
	PlayerSettings.current().apply_palette()
	_menu = MainMenu.new()
	add_child(_menu)
	_menu.solo_chosen.connect(menus._on_solo)
	_menu.practice_chosen.connect(menus._on_practice)
	_menu.host_chosen.connect(menus._on_host)
	_menu.join_chosen.connect(menus._on_join)
	_menu.connect_cancelled.connect(menus.cancel_connecting)
	_menu.host_steam_chosen.connect(menus._on_host_steam)
	SteamTransport.on_join_requested(menus._on_steam_invite)
	PlayerSettings.current().apply_audio()
	# PT16-6: the FPS counter, only when Settings "Show FPS" is on.
	FpsCounter.sync()
	_lobby = LobbyPanel.new()
	add_child(_lobby)
	_lobby.start_pressed.connect(menus._lobby_start)
	_lobby.cancelled.connect(func() -> void: menus._return_to_menu(""))
	_lobby.name_edited.connect(menus._on_family_name_edited)
	_lobby.name_cleared.connect(menus._on_family_name_cleared)
	_lobby.member_chosen.connect(menus._on_member_chosen)
	_lobby.bots_toggled.connect(menus._on_lobby_bots)
	# PT11-7: the host arranges the teams (MatchLink checks it is the host).
	_lobby.seat_moved.connect(func(ft: StringName, fs: int, tt: StringName, ts: int) -> void:
		if link != null and link.in_lobby():
			link.host_move(ft, fs, tt, ts))
	_lobby.seats_swapped.connect(func(ta: StringName, sa: int, tb: StringName, sb: int) -> void:
		if link != null and link.in_lobby():
			link.host_swap(ta, sa, tb, sb))
	_lobby.kick_pressed.connect(func(team_id: StringName, slot: int) -> void:
		if link != null and link.in_lobby():
			link.kick(team_id, slot))
	_lobby.lock_toggled.connect(func(on: bool) -> void:
		if link != null and link.in_lobby():
			link.set_locked(on))
	# PT14-8: the host's bot difficulty, saved as this player's setting too.
	_lobby.difficulty_chosen.connect(func(index: int) -> void:
		PlayerSettings.current().set_bot_difficulty(index)
		if link != null and link.in_lobby():
			link.set_bot_difficulty(index))
	# PT26-1: the map, from the Single player card and from the host's lobby.
	_menu.map_chosen.connect(menus._on_menu_map)
	_lobby.map_chosen.connect(menus._on_lobby_map)
	_pause = PauseMenu.new()
	add_child(_pause)
	_pause.resumed.connect(func() -> void: _set_paused(false))
	_pause.left.connect(func() -> void: menus._return_to_menu(""))
	_results = ResultsPanel.new()
	add_child(_results)
	_results.play_again.connect(_ask_rematch)
	_results.main_menu.connect(func() -> void: menus._return_to_menu(""))
	_results.sound.connect(func(event: StringName) -> void: audio.play_flat(event))
	_results.prepare_sounds.connect(func(events: Array[StringName]) -> void: audio.prepare(events))
	_end = EndSequence.new()
	add_child(_end)
	# PT15-6: a quick fade-in whenever the screen changes (never in a capture or
	# pilot run, whose frames must show the screen itself).
	_fade = SCREEN_FADE.new()
	add_child(_fade)
	if not _fade_off():
		_fade.source = _screen_key
	# Plays this window through a whole session by injected input (debug).
	if PlaytestPilot.requested(OS.get_cmdline_user_args()):
		add_child(PlaytestPilot.new(self))
	# Hashes this end of a two-process session for autobuild/net_smoke.mjs (debug).
	if NetSmoke.requested(OS.get_cmdline_user_args()):
		add_child(NetSmoke.new(self))
	# PT16-7 (debug): one two-instance case through the menu and lobby, for
	# autobuild/mp_cases.mjs.
	if NET_CASE.requested(OS.get_cmdline_user_args()):
		add_child(NET_CASE.new(self))
	# Real frame times from the lineup on, then quits (PT6-3, debug).
	_frame_log = FrameLog.requested(OS.get_cmdline_user_args())
	if _frame_log != null:
		add_child(_frame_log)
	# PT13-6 (debug): the on-screen text layout at this window size, then quits.
	var layout_report: GDScript = preload("res://game/debug/layout_report.gd")
	if layout_report.requested(OS.get_cmdline_user_args()):
		add_child(layout_report.new())
	# PT19-9 (debug): switch the window away and back N times, checking sound each time.
	var focus_cycle: GDScript = preload("res://game/debug/audio_focus_cycle.gd")
	if focus_cycle.requested(OS.get_cmdline_user_args()):
		add_child(focus_cycle.new())
	# PT13-3 (debug): the bots drained on the main thread, as before, to compare.
	MatchLink.threaded_bots = not OS.get_cmdline_user_args().has("--bots-on-main")
	if menus._wants_menu():
		menus._show_menu_backdrop(true)
		_menu.open()
		_capture_mouse(false)
		# So the menu itself can be photographed (`--menu --capture`).
		posing._arm_capture()
		return
	_menu.close()
	_capture_mouse(not _split_screen)
	_start(MatchLevel.SafeVariant.B)
	posing._arm_capture()
	posing._arm_lineup_capture()

func _read_command_line() -> void:
	_role = _role_from_command_line()
	_join_code = _argument("--join=", "")
	_advertise = _argument("--advertise=", "")
	_dedicated = OS.get_cmdline_user_args().has("--dedicated")
	_dedicated_wait = float(_argument("--dedicated-wait=", "15"))
	# Debug: a headless run that has to reach the match end (PT2-7) gets there faster.
	var speed_up: float = float(_argument("--time-scale=", "1"))
	if speed_up > 1.0:
		Engine.time_scale = minf(speed_up, 8.0)
	_identity = _argument("--identity=", "")
	_backend = _argument("--backend=", "enet")
	var invited: String = menus._invite_lobby()
	if invited != "":
		_join_code = "steam:%s" % invited
		_backend = "steam"
	_team_size = clampi(int(_argument("--team-size=", str(MatchLevel.DEFAULT_TEAM_SIZE))),
		MatchLevel.TEAM_SIZES.front(), MatchLevel.TEAM_SIZES.back())
	# A guest's first guess; the host's seat message corrects it (PT26-1).
	_map = MatchLevel.playable_map(MatchLevel.map_named(_argument("--map=", "")))
	# A command-line launch plays member 0 (Dad) unless told otherwise, so tools
	# and captures keep the body they always had; the menu defaults to Random.
	# PA-7 (debug, tools): `--practice` starts the title screen's Practice directly.
	if OS.get_cmdline_user_args().has("--practice"):
		_practice = true
		_team_size = MenuFlow.PRACTICE_TEAM_SIZE
	var member: String = _argument("--member=", "0")
	_wanted_member = Lobby.RANDOM if member == "random" else clampi(int(member), 0, _team_size - 1)

# ---- looking at the screen ----

## For PlaytestPilot, which drives this window from outside.
func menu_screen() -> MainMenu:
	return _menu

func save_frame(to_path: String) -> void:
	await posing._capture_frame(to_path)

func headline_text() -> String:
	return _headline.text

func banner_text() -> String:
	return _banner.text

## `--capture-map` (PT6-8): the shot shows the map as if its key were held.
var _capture_map: bool = false

## `--capture-screen` (FrameCapture.screen, PT2-6): opens one UI screen the way
## its button or key would, then lets its opening fade finish. Debug only.
var _screen_hold: bool = false

## True while chase shots are being posed: the rig is parked on the stand-in.
var _posing_chase: bool = false
var _posing_feet: Vector3 = Vector3.ZERO
var _posing_yaw: float = 0.0

## The camera a capture is actually looking through - the placed one while a
## viewpoint shot is being taken, otherwise the first seat's chase camera.
var _capture_camera: Camera3D = null

func _active_camera() -> Camera3D:
	if _capture_camera != null:
		return _capture_camera
	return _cameras[0].camera if not _cameras.is_empty() else null

# ---- setup ----

## The map a solo or hosted game starts on (PT26-1): `--map=house|suburban` wins
## over the saved pick; Practice is always House; a map this build lacks is House.
func _chosen_map() -> int:
	if _practice:
		return MatchLevel.DEFAULT_MAP
	var named: String = _argument("--map=", "")
	return MatchLevel.playable_map(MatchLevel.map_named(named) if named != ""
		else PlayerSettings.current().map_index)

func _start(variant: MatchLevel.SafeVariant) -> void:
	menus._show_menu_backdrop(false)
	_guide.begin(_practice)
	if _role != MatchLink.Role.GUEST:
		_map = _chosen_map()
	level = MatchLevel.new(variant, MatchLevel.map_path(_map), _team_size)
	if not level.is_loaded():
		_banner.text = "NO BAKED LEVEL\nrun tools/build_house.gd then tools/bake_blockout.gd"
		return
	# PA-7: Practice plays its own rules file (one 120 s raid); the cash count is the level's.
	if _practice:
		level.mode = MatchLevel.build_mode(level.mode.cash_per_team, _team_size, MatchLevel.PRACTICE_MODE_PATH)
	_build_geometry()

	var role: MatchLink.Role = _role
	var backend: String = _backend

	# PT6-5: the crouch rule is the player's setting in a solo or hosted game
	# (`--crouch-rule=sneak|low_catch` wins, for tools); a guest takes the host's
	# from the lobby state (MatchLink._receive_lobby). Every world built below
	# shares this mode, so stamping it once covers them all.
	if role != MatchLink.Role.GUEST:
		var rule_arg: String = _argument("--crouch-rule=", "")
		level.mode.crouch_rule = PlayerSettings.crouch_rule_named(rule_arg) if rule_arg != "" \
			else PlayerSettings.current().crouch_rule
		# PT14-8: the bots' difficulty likewise (`--bot-difficulty=easy|medium|hard`
		# wins); a guest runs no bots and shows the host's from the lobby state.
		var bots_arg: String = _argument("--bot-difficulty=", "")
		level.bot_difficulty = PlayerSettings.bot_difficulty_named(bots_arg) if bots_arg != "" \
			else PlayerSettings.current().bot_difficulty
		# PA-7: Practice is always against Easy bots (the saved setting is kept).
		if _practice:
			level.bot_difficulty = MenuFlow.PRACTICE_BOT_DIFFICULTY
			print("PRACTICE: %s, %dv%d, %d s, first to %d raid(s), %s bots" % [level.mode.id,
				level.mode.team_size, level.mode.team_size, int(level.mode.round_seconds),
				level.mode.rounds_to_win, MatchLevel.BOT_DIFFICULTIES[level.bot_difficulty]])
		level.bot_profile = MatchLevel.load_bot_profile(level.bot_difficulty)

	# A guest needs three worlds: what the host confirmed, what it is guessing,
	# and somewhere to decode snapshots into before trusting them.
	var worlds: Array[SimWorld] = []
	for i: int in (3 if role == MatchLink.Role.GUEST else 1):
		var made: SimWorld = _build_world()
		if made == null:
			return
		worlds.append(made)

	match role:
		MatchLink.Role.HOST:
			link = MatchLink.host(
				level, worlds[0], _bots_enabled, backend, _advertise, _identity
			)
		MatchLink.Role.GUEST:
			link = MatchLink.guest(level, worlds, backend, _join_code, _identity)
		_:
			link = MatchLink.local(level, worlds[0], _bots_enabled)
	# PT14-1: `--seed=N` plays every match of this session on seed N (replays).
	link.fixed_seed = int(_argument("--seed=", "0"))
	if link.failure != "":
		if _from_menu:
			if role == MatchLink.Role.GUEST:
				menus._return_to_join(link.failure)
			else:
				menus._return_to_menu("Could not start: %s" % link.failure)
			return
		_banner.text = "NETWORK\n%s" % link.failure
		return

	world = link.outcome_world()
	link.player_name = PlayerSettings.current().player_name
	# Sit down before opening the door, or the first guest is given this body.
	if not _dedicated:
		# PT5-1: the name typed on the menu ("Player" when none) travels to
		# guests (lineup, lobby, "taken by <name>").
		link.seat_local(PlayerSettings.current().shown_name(), _wanted_member)
	_confirmed_frames.clear()
	_seat_shown = SimEntity.NO_ENTITY
	_build_seats()
	if link.role != MatchLink.Role.GUEST:
		_seat_shown = link.actor_id
	drawing._rebuild_views()
	_previous = _snapshot()
	_accumulator = 0.0
	# PT16-4: a guest shows the connecting card, not the world, until seated.
	if link.role == MatchLink.Role.GUEST and not link.is_ready():
		menus.begin_connecting()

	# Only the authority starts a match, and only the authority fills it with
	# bots. A guest is told that both happened, like everything else.
	if link.role != MatchLink.Role.GUEST:
		if _dedicated:
			print("DEDICATED HOST code=%s" % link.session_code())
		elif not _lobby_wait:
			_begin_match()

## The host's lobby moved to another map (PT26-1): the level, the world and what is
## drawn are built again, the session and its seats stay (MatchLink.switch_level).
## False = refused or the level did not load; the old map plays on.
func _switch_map(index: int) -> bool:
	if link == null or level == null or not link.can_switch_level():
		return false
	var was: MatchLevel = level
	var next: MatchLevel = MatchLevel.new(was.variant, MatchLevel.map_path(index), _team_size)
	if not next.is_loaded():
		return false
	next.mode.crouch_rule = was.mode.crouch_rule
	next.bot_difficulty = was.bot_difficulty
	next.bot_profile = was.bot_profile
	link.settle_bots()
	level = next
	var made: SimWorld = _build_world()
	if made == null or not link.switch_level(next, made):
		level = was
		return false
	_map = index
	_build_geometry()
	world = link.outcome_world()
	_confirmed_frames.clear()
	_build_seats()
	_seat_shown = link.actor_id
	drawing._rebuild_views()
	_previous = _snapshot()
	_accumulator = 0.0
	_tell_team = &"" # the minimap's outline is the level's
	return true

## Fills empty seats (when bots are on) and starts the match.
func _begin_match() -> void:
	# Random members are drawn now (PT4-3); this machine's body may have moved.
	link.start_from_lobby()
	_follow_seat()
	# PT16-1: through the link, which reserves every person's seat (a guest's too;
	# `_seated_actors` lists only this machine's).
	link.fill_bots(_seated_actors())
	# PT16-2: the bodies the match keeps (seated people and bots), carried in the
	# start command; with bots off the empty seats' bodies are removed in the sim.
	link.settle_roster()
	# PT14-1: the start (with this match's seed) goes out with the next tick,
	# through link.advance like every other command, so a seated guest steps it on
	# the same tick. Stepped here on the host world directly, it never reached the
	# guests' tick stream: they stayed in the lobby, a tick behind, until the next
	# keyframe (up to 2 s).
	_start_asked = true

## One configured, gated world. Null when the content was refused.
func _build_world() -> SimWorld:
	var made: SimWorld = SimWorld.new(20260802)
	# Gated: broken content does not install and the world will not step
	# (WORLD_AUTHORING.md 7).
	if not made.configure(
		level.mode, level.tuning, level.zones, level.teams, level.collision, level.surface
	):
		_banner.text = "CONTENT REJECTED\n%s" % "\n".join(made.content_failures)
		push_error("grey box: level content failed validation, refusing to run")
		return null
	# Registration order is irrelevant - each system declares its phase.
	made.add_system(MovementSystem.new())
	made.add_system(CarrySystem.new())
	made.add_system(CaptureSystem.new())
	made.add_system(ScoringSystem.new())
	made.add_system(MatchFlowSystem.new())
	made.populate_roster()
	return made

func _role_from_command_line() -> MatchLink.Role:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--host") or args.has("--dedicated"):
		return MatchLink.Role.HOST
	for arg: String in args:
		if arg == "--join" or arg.begins_with("--join="):
			return MatchLink.Role.GUEST
	if menus._invite_lobby() != "":
		return MatchLink.Role.GUEST
	return MatchLink.Role.LOCAL

func _argument(prefix: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.trim_prefix(prefix)
	return fallback

func _seated_actors() -> Array[int]:
	var seated: Array[int] = []
	for player: LocalPlayerInput in players:
		if player.actor_id != SimEntity.NO_ENTITY:
			seated.append(player.actor_id)
	return seated

## One seat normally, two in the debug split. Each seat owns a viewport, a
## chase camera and a device.
func _build_seats() -> void:
	if _seats != null:
		_seats.queue_free()
	for chase: ChaseCamera in _cameras:
		if chase.rig != null:
			chase.rig.queue_free()
	_cameras = []
	players = []

	_seats = CanvasLayer.new()
	_seats.layer = -1 # behind the HUD
	add_child(_seats)

	var split: HBoxContainer = HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 4)
	_seats.add_child(split)

	var pads: Array[int] = Input.get_connected_joypads()
	var seat_count: int = 2 if _split_screen else 1

	for seat: int in seat_count:
		var container: SubViewportContainer = SubViewportContainer.new()
		container.stretch = true
		container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		container.size_flags_vertical = Control.SIZE_EXPAND_FILL
		split.add_child(container)

		var viewport: SubViewport = SubViewport.new()
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.handle_input_locally = false
		container.add_child(viewport)
		# Every seat renders THIS node's world, so geometry and bodies exist
		# once and are seen from as many places as there are seats.
		viewport.world_3d = get_world_3d()
		viewport.add_to_group(&"seat_viewport")
		# PT13-6: the preset's render scale (Low 0.75) and MSAA, times the window's
		# fit. These viewports are built per match, after the settings were first
		# applied, so the Low scale never reached them before.
		PlayerSettings.current().apply_render_scale()

		var chase: ChaseCamera = ChaseCamera.new(CAMERA_COLLISION_LAYER)
		# The WHOLE RIG goes inside the seat's viewport, not just the camera.
		#
		# A Camera3D renders the viewport it sits under, and it cannot be lifted
		# out of the spring arm to get there - it already has a parent, so the
		# add is refused and the arm ends up driving a camera that belongs to
		# somewhere else. The seat then has no camera, draws its clear colour,
		# and covers the view with a flat rectangle. That reads as "nothing
		# renders" while every rule underneath is working perfectly.
		#
		# Safe because world_3d above is shared: the rig is in this viewport's
		# tree but in the SAME 3D world as the geometry and the bodies, which is
		# also what lets the spring arm probe collide with anything.
		viewport.add_child(chase.rig)
		chase.camera.current = true
		_cameras.append(chase)

		# Seat 0 gets mouse and keys in single view. In the split both seats
		# need pads: there is one mouse and it cannot be halved.
		var input: LocalPlayerInput
		if _split_screen:
			input = LocalPlayerInput.new(
				LocalPlayerInput.Device.GAMEPAD,
				pads[seat] if seat < pads.size() else 0
			)
		else:
			input = LocalPlayerInput.new(LocalPlayerInput.Device.KEYBOARD_MOUSE)
		input.camera = chase
		players.append(input)

	# A guest is TOLD which body is its own and has nothing to drive until it
	# has been; taking the first actor would put two machines on one body.
	if link != null and link.role == MatchLink.Role.GUEST:
		for player: LocalPlayerInput in players:
			player.actor_id = link.actor_id
		return
	var seats: Array[int] = world.actor_ids()
	for seat: int in mini(players.size(), seats.size()):
		players[seat].actor_id = seats[seat]
	# The lobby decides which body is this machine's, so that a host and its
	# guests cannot be handed the same one.
	if link != null and link.actor_id != SimEntity.NO_ENTITY:
		players[0].actor_id = link.actor_id

# ---- the loop ----

## Explicitly accumulated, and explicitly NOT _physics_process.
##
## The simulation runs at its own fixed rate and must stay there. Jolt will
## want 60 Hz for ragdoll work later while the rules stay at 30, and tying the
## two together now would make that a migration instead of a setting.
func _process(delta: float) -> void:
	menus._orbit_menu_camera(delta)
	audio.set_screen(_music_screen())
	if link == null or world == null or not world.has_valid_content():
		return

	# Drained every FRAME, not every tick. Packets arrive when they arrive, and
	# holding one until the next simulation step adds latency nobody asked for.
	link.poll_network()
	# PA-3: a player dropping, a bot taking their seat, a player coming back.
	for item: Array in link.seat_news:
		feedback.add_line(MatchLink.news_line(item, roundi(level.tuning.reconnect_grace_seconds)))
	link.seat_news.clear()
	# PT15-5: the host re-sends the lobby when a ping moved; a slow or lossy
	# connection during a raid says so once in a while.
	var ping_notice: String = link.follow_ping(Time.get_ticks_msec())
	if ping_notice != "":
		feedback.add_line(ping_notice)
	if link.rejoin_team_size > 0:
		menus._rejoin_at(link.rejoin_team_size, link.rejoin_map)
		return
	# A session can die mid-match - the host quits, the connection drops for
	# good - and that used to be silent: the world simply stopped. Say so, and
	# say how to get out.
	if link.failure != "":
		# A join that never got in has nothing on screen worth staying for, so
		# it goes straight back to the menu with the reason and the code still
		# typed. A match that WAS running keeps its last frame, so the player
		# can see where it ended.
		# PT11-7: back on the Join card, with the code kept and clear words; a
		# guest the host removed from the lobby goes there too.
		# PA-3: another version is said on the Join card too, seated or not.
		# PT16-4: a command-line `--join` that showed the connecting card too.
		if (_from_menu or menus.connecting) and link.role == MatchLink.Role.GUEST and (link.actor_id == SimEntity.NO_ENTITY
				or link.failure == MatchLink.KICKED or link.failure == MatchLink.NO_MAP or link.failure.begins_with(MatchLink.WRONG_VERSION)):
			menus._return_to_join(link.failure)
			return
		# PA-3: the host left (lobby or match): everyone back to the title, which
		# says so, rather than a frozen last frame.
		if _from_menu and link.role == MatchLink.Role.GUEST and link.failure == MatchLink.HOST_LEFT:
			menus._return_to_menu(MainMenu.join_problem(link.failure))
			return
		_banner.text = "NETWORK   %s\n[F10] back to the menu" % link.failure
		return
	_follow_seat()
	menus.connecting_tick()
	menus._guest_lobby()
	menus._lobby_members()
	_record_confirmed()
	if _dedicated:
		_dedicated_tick(delta)

	for player: LocalPlayerInput in players:
		player.poll(delta)
	if _emote_wheel != null:
		var wheel: bool = not players.is_empty() and players[0].wheel_open and link.outcome_world().is_live()
		_emote_wheel.show_wheel(wheel, players[0].wheel_aim if wheel else Vector2.ZERO)

	_accumulator += delta
	var steps: int = 0
	var stamp: int = FrameLog.now()
	while _accumulator >= SimWorld.SECONDS_PER_TICK and steps < MAX_STEPS_PER_FRAME:
		_accumulator -= SimWorld.SECONDS_PER_TICK
		steps += 1
		_advance_one_tick()
	if steps > 0:
		FrameLog.add("ticks x%d" % steps, stamp)
	if steps == MAX_STEPS_PER_FRAME:
		# Dropped time rather than chased it. A visible skip beats a frame that
		# takes longer to simulate than it took to arrive.
		_accumulator = 0.0

	_advance_remote_clock(delta)
	drawing._draw_paths()
	stamp = FrameLog.now()
	drawing._render(_accumulator / SimWorld.SECONDS_PER_TICK, delta)
	FrameLog.add("render", stamp)
	stamp = FrameLog.now()
	_jump_to_raid()
	var was_lineup: bool = _lineup.active
	_update_lineup()
	FrameLog.add("lineup", stamp)
	if _frame_log != null:
		if _lineup.active:
			_frame_log.begin(_cameras[0].rig.get_parent() as Viewport)
		elif was_lineup:
			_frame_log.play_started()
	stamp = FrameLog.now()
	ending._end_after_tick(delta)
	ending._update_end_sequence(delta)
	menus._practice_tick(delta)
	if link == null:
		return # PA-7: the practice ended and the title screen is back
	# PT15-7: a jailed player's press moves seat 0's camera to the next free
	# teammate; freed (or that teammate jailed) it is back on the own body. A new
	# body snaps the camera rather than sliding it across the house.
	var watch_press: bool = not players.is_empty() and players[0].take_watch_press()
	if hud_driver.follow_jail(delta, watch_press) and not _cameras.is_empty():
		_cameras[0].reset()
	_track_cameras(delta)
	if was_lineup and not _lineup.active:
		posing._shoot_play_start()
	# PT13-1: again here, after the lineup and the end sequence have started or
	# stopped this frame. Set only in `_render` (which runs first), the flag was a
	# frame late, so the first frame of each cut-away drew teammate marks through
	# the chase camera it had just snapped, and the triangles blew up.
	if _tell_overlay != null:
		_tell_overlay.marks_hidden = _lineup.active or (_end != null and _end.running)
	FrameLog.add("cameras", stamp)
	stamp = FrameLog.now()
	_warm_during_lineup(delta)
	FrameLog.add("warm", stamp)
	stamp = FrameLog.now()
	hud_driver._update_hud()
	FrameLog.add("hud", stamp)

## The round-start lineup (PT4-2, FamilyLineup): while the confirmed world counts
## down raid 1, seat 0 looks at the families through the lineup cameras, every
## body is drawn facing out of its own house, and the names show. Later raids
## (PT10-5) keep the chase view under the "RAID N" headline. Single view only,
## never in a capture. Drawn only: the countdown is the sim's own.
var _lineup: FamilyLineup = FamilyLineup.new()
var _capture_requested: bool = false
## `--frame-log=N` (PT6-3), else null.
var _frame_log: FrameLog = null

## Start-of-match warm-up (PT6-3): seconds the lineup has been up, and the
## off-screen draw of the chase view.
var _lineup_seconds: float = 0.0
var _warmup: RenderWarmup = RenderWarmup.new()
## The chase view is drawn off screen this far into the lineup: after the
## lineup's own first frames have compiled what IT shows, well before play.
const WARM_CHASE_AT: float = 0.6

## The lineup is the loading screen (PT6-3): the sounds a match plays are loaded
## in the background as soon as it is up, and the chase camera's view is drawn
## once off screen before play starts (RenderWarmup). The bots walk their first
## distance tables in the same countdown (BotDirector._warm_distances).
func _warm_during_lineup(delta: float) -> void:
	_warmup.update()
	if not _lineup.active:
		_lineup_seconds = 0.0
		return
	if _lineup_seconds == 0.0:
		audio.warm()
	_lineup_seconds += delta
	if _lineup_seconds >= WARM_CHASE_AT and not _warmup.done and not _cameras.is_empty():
		_warmup.start(self, get_world_3d(), _cameras[0].camera)
		FrameLog.mark("warm_chase_view")

## `--start-raid=N` (PT10-5, debug, solo or host only): the first countdown of the
## feud becomes raid N's short one, as if the families had won N - 1 raids between
## them (team_a first), so a later raid's start can be seen without playing to
## it. Writes to the host's world once, before play: a debug jump, never in a
## normal run. `--capture-raid-start=<path>` then saves one frame of the real view
## RAID_SHOT_AT seconds into that countdown and quits.
const RAID_SHOT_AT: float = 1.5
var _start_raid: int = -1
## The chase camera has been turned for this countdown (PT10-5).
var _countdown_framed: bool = false

func _jump_to_raid() -> void:
	if _start_raid < 0:
		_start_raid = int(_argument("--start-raid=", "0"))
	if _start_raid < 2 or link == null or link.role == MatchLink.Role.GUEST or level == null:
		return
	var truth: SimWorld = link.outcome_world()
	if truth.match_phase != SimWorld.MatchPhase.COUNTDOWN or truth.round_number != 1:
		return
	var raid: int = _start_raid
	_start_raid = 0
	link.settle_bots() # a write outside a tick: no bot drain may be reading (PT13-3)
	truth.round_number = raid
	var teams: Array[StringName] = truth.sorted_team_ids()
	for i: int in teams.size():
		truth.round_wins[teams[i]] = floori(float(raid - 1 + teams.size() - 1 - i)
			/ float(teams.size()))
	truth.phase_ticks_remaining = int(ceilf(MatchFlowSystem.countdown_seconds(truth)
		/ SimWorld.SECONDS_PER_TICK))
	print("start-raid: raid %d, wins %s, countdown %.1f s" % [raid, truth.round_wins,
		MatchFlowSystem.countdown_seconds(truth)])
	var path: String = _argument("--capture-raid-start=", "")
	if path != "":
		await get_tree().create_timer(RAID_SHOT_AT).timeout
		await posing._capture_frame(path)
		get_tree().quit()

func _update_lineup() -> void:
	var truth: SimWorld = link.outcome_world()
	var mine: int = _local_actor()
	var own: SimEntity = truth.get_entity(mine) if mine != SimEntity.NO_ENTITY else null
	var wanted: bool = link.is_ready() and truth.match_phase == SimWorld.MatchPhase.COUNTDOWN \
		and own != null and players.size() == 1 and not _cameras.is_empty() \
		and not _capture_requested and _capture_camera == null and not _posing_chase \
		and level != null
	if not wanted:
		_lineup.hide(_cameras[0].camera if not _cameras.is_empty() else null)
		_clear_lineup_cast()
		_countdown_framed = false
		return
	var size: int = level.mode.team_size
	var ground_lift: float = level.tuning.actor_radius
	var theme: ArtTheme = ArtTheme.current()
	# Each family's row on its front lawn (PT4-2): its middle at the feet and the
	# way out of its house.
	var outward: Dictionary[StringName, Vector3] = {}
	var middles: Dictionary[StringName, Vector3] = {}
	var spacing: float = 250.0
	for team: TeamDef in level.teams:
		var spawns: Array[Vector3] = []
		for slot: int in size:
			spawns.append(team.spawn_point_for_slot(slot))
		if spawns.size() > 1:
			spacing = spawns[0].distance_to(spawns[1])
		var indoors: Vector3 = Vector3.ZERO
		for point: Vector3 in team.cash_points:
			indoors += point
		if not team.cash_points.is_empty():
			indoors /= float(team.cash_points.size())
		var framed: Array[Vector3] = FamilyLineup.frame(spawns, indoors, ground_lift)
		middles[team.id] = framed[0]
		outward[team.id] = framed[1]

	# The real bodies face out of their houses through every countdown (they start
	# play facing that way, as PT4-2 had them).
	for entity_id: int in truth.sorted_entity_ids():
		var body: SimEntity = truth.entities[entity_id]
		if not body.is_actor() or not outward.has(body.team):
			continue
		var out: Vector3 = outward[body.team]
		_facings[entity_id] = atan2(out.x, out.z)
		var view: MeshInstance3D = _actor_views.get(entity_id, null)
		if view != null:
			view.rotation = Vector3(0.0, _facings[entity_id], 0.0)

	# PT10-5: once per countdown the chase camera snaps onto the body (no glide
	# across the lot from where the last raid ended) and looks toward the other
	# family's house; at the default yaw its arm was pressed into the house wall
	# behind the spawn and the own body filled the screen, faded.
	if not _countdown_framed:
		_countdown_framed = true
		for team: TeamDef in level.teams:
			if team.id != own.team and middles.has(own.team):
				var toward: Vector3 = middles[team.id] - middles[own.team]
				_cameras[0].face_at_start(atan2(-toward.x, -toward.z))

	# PT6-9: raid 1's long countdown stages both families at the main gate.
	# PT10-5: every later countdown keeps the live chase view under the "RAID N"
	# headline (the old later-raid shot of the family's row drew a dark blank).
	var total: float = MatchFlowSystem.countdown_seconds(truth)
	var first: bool = total > level.mode.pre_round_seconds
	if FamilyLineup.kind_for(first, level.teams.size()) != &"lineup":
		_lineup.hide(_cameras[0].camera)
		_clear_lineup_cast()
		return
	var elapsed: float = total - float(truth.phase_ticks_remaining) * SimWorld.SECONDS_PER_TICK
	var other: StringName = &""
	for team: TeamDef in level.teams:
		if team.id != own.team:
			other = team.id
	# Per family: the middle of the row as drawn (at the feet), the way it faces,
	# and the row's direction (slot order).
	var stand: Dictionary[StringName, Vector3] = {}
	var facing: Dictionary[StringName, Vector3] = {}
	var along: Dictionary[StringName, Vector3] = {}
	var a: Vector3 = middles[level.teams[0].id]
	var b: Vector3 = middles[level.teams[1].id]
	var centre: Vector3 = (a + b) * 0.5
	var apart: Vector3 = a - b
	# The fence runs across the lot's longer way between the two houses.
	var normal: Vector3 = Vector3(1.0, 0.0, 0.0) if absf(apart.x) > absf(apart.z) \
		else Vector3(0.0, 0.0, 1.0)
	var fence_along: Vector3 = normal.cross(Vector3.UP)
	for team: TeamDef in level.teams:
		var side: float = signf((middles[team.id] - centre).dot(normal))
		stand[team.id] = centre + normal * side * FamilyLineup.STAGE_OUT
		facing[team.id] = -normal * side
		along[team.id] = facing[team.id].cross(Vector3.UP)

	# Who stands where: every actor by family and slot.
	var by_slot: Dictionary[StringName, Array] = {}
	for team: TeamDef in level.teams:
		var empty: Array = []
		empty.resize(size)
		by_slot[team.id] = empty
	for entity_id: int in truth.sorted_entity_ids():
		var entity: SimEntity = truth.entities[entity_id]
		if entity.is_actor() and by_slot.has(entity.team) and entity.slot < size:
			by_slot[entity.team][entity.slot] = entity

	# PT15-2: the stand-ins are cast again if the match's Kid Swap changes.
	# PT16-2: only members with a body (bots off leaves empty seats without one).
	var key: String = "%d/%d/%s/%d" % [truth.round_number, size, TeamTell.active_kid_swap(),
		truth.actor_ids().size()]
	if key != _lineup_key:
		_clear_lineup_cast()
		_lineup_key = key
		for team: TeamDef in level.teams:
			for slot: int in size:
				if by_slot[team.id][slot] == null:
					continue
				_cast_lineup_figure(team.id, slot,
					_lineup_foot(stand[team.id], along[team.id], slot, size, spacing), facing[team.id])

	# The rows as labelled: role and who plays it (PT7-4: no title line).
	var rows: Dictionary[StringName, Dictionary] = {}
	for team: TeamDef in level.teams:
		var team_id: StringName = team.id
		var ids: Array[StringName] = []
		for slot: int in size:
			var member: FamilyMember = theme.member_of(team_id, slot)
			ids.append(member.id if member != null else &"player")
		var words: Array[String] = FamilyLineup.role_words(ids)
		var bodies: Array[Dictionary] = []
		for slot: int in size:
			var entity: SimEntity = by_slot[team_id][slot]
			if entity == null:
				continue
			bodies.append({
				"foot": _lineup_foot(stand[team_id], along[team_id], slot, size, spacing),
				"text": _lineup_player(words[slot], entity, mine),
			})
		rows[team_id] = {"middle": stand[team_id], "name": FamilyNames.name_of(team_id),
			"colour": theme.family_colour(team_id), "bodies": bodies}

	# The shot, and how far into its gesture clock each family is (PT9-4: both
	# families gesture in the wide shot, the own family again in its close shot).
	var viewport: Node = _cameras[0].rig.get_parent()
	var wide: float = level.mode.lineup_wide_seconds
	var into_shot: Dictionary[StringName, float] = {
		own.team: FamilyLineup.gesture_into(true, elapsed, wide, true),
		other: FamilyLineup.gesture_into(false, elapsed, wide, true)}
	if FamilyLineup.shot_at(elapsed, wide) == 0:
		var back: Vector3 = fence_along * signf(fence_along.dot(along[own.team]))
		_lineup.shoot(viewport, centre - back * FamilyLineup.WIDE_BACK
			+ Vector3.UP * FamilyLineup.WIDE_EYE, centre + Vector3.UP * FamilyLineup.WIDE_LOOK)
		_lineup.label([rows[own.team], rows[other]] as Array[Dictionary], false)
	else:
		_lineup.shoot_row(viewport, stand[own.team], facing[own.team])
		_lineup.label([rows[own.team]] as Array[Dictionary], true)
	# PT18-5: every member taunts (FamilyLineup.taunt_at); the second family's
	# taunts are offset from the first's on every machine.
	for cast: Dictionary in _lineup_cast:
		FamilyLineup.pose_taunt(cast["rig"], FamilyLineup.taunt_at(int(cast["slot"]),
			cast["team"] == level.teams[0].id, into_shot.get(cast["team"], -1.0)))
	posing._take_lineup_shots(elapsed)

## Where member `slot` of a row stands in the lineup, at its feet: on a staged
## row (raid 1, PT6-9) its place along the row.
func _lineup_foot(middle: Vector3, row_along: Vector3, slot: int, size: int,
		spacing: float) -> Vector3:
	return middle + row_along * (float(slot) - float(size - 1) * 0.5) * spacing

## Raid 1's stand-ins and the real bodies they replace while the lineup is up.
var _lineup_cast: Array[Dictionary] = []
var _lineup_key: String = ""

## One drawn-only lineup figure (PT6-9), held in the idle pose, facing `face`;
## the real bodies are hidden while any stand.
func _cast_lineup_figure(team: StringName, slot: int, foot: Vector3, face: Vector3) -> void:
	var holder: Node3D = drawing._figure_instance(team, null, slot)
	if holder == null:
		return
	holder.position = foot
	holder.rotation = Vector3(0.0, atan2(face.x, face.z), 0.0)
	add_child(holder)
	holder.set_meta(&"shadow_radius", ArtTheme.current().contact_shadow_radius
		* float(holder.get_meta(&"drawn_height", ACTOR_HEIGHT)) / ACTOR_HEIGHT)
	_shadow_extras.append(holder)
	var art: Node3D = holder.get_child(0) as Node3D
	var player: AnimationPlayer = FigureAnimation.attach(art)
	if player != null and player.has_animation(&"idle"):
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.play(&"idle")
		player.seek(0.5, true)
	else:
		player = null
	var member: FamilyMember = ArtTheme.current().member_of(team, slot)
	_lineup_cast.append({
		"holder": holder, "team": team, "slot": slot, "facing": face,
		"group": FamilyLineup.title_group(member.id if member != null else &""),
		"rig": FamilyLineup.rig_for(art, player),
	})
	for view: MeshInstance3D in _actor_views.values():
		view.visible = false

func _clear_lineup_cast() -> void:
	_lineup_key = ""
	if _lineup_cast.is_empty():
		return
	for cast: Dictionary in _lineup_cast:
		var holder: Node3D = cast["holder"]
		_shadow_extras.erase(holder)
		holder.queue_free()
	_lineup_cast.clear()
	var hidden: bool = _end != null and _end.running
	for view: MeshInstance3D in _actor_views.values():
		view.visible = not hidden

## Who plays a body in the lineup, by the one naming rule (PT18-1,
## `FamilyLineup.player_text`): "Sam", "Sam (you)", "Daughter (bot)". The name is
## the lobby state's (the host's copy on a guest), else this player's own typed
## name, else "Player".
func _lineup_player(role: String, entity: SimEntity, mine: int) -> String:
	var shown: String = FamilyLineup.seat_name(link.lobby_view(), entity.team, entity.slot)
	if shown == "" and entity.id == mine:
		shown = PlayerSettings.current().shown_name()
	return FamilyLineup.player_text(role, shown, entity.id == mine, entity.is_bot and entity.id != mine)

## Every member of `team_id` and who plays them (PT5-1), "Sam (you)", from
## the lobby state; for the lobby panel, the results card and the debug HUD.
func _roster_of(team_id: StringName) -> Array[String]:
	if link == null:
		return [] as Array[String]
	var my_team: StringName = &""
	var my_slot: int = -1
	var truth: SimWorld = link.outcome_world()
	if truth != null and truth.has_entity(link.actor_id):
		my_team = truth.get_entity(link.actor_id).team
		my_slot = truth.get_entity(link.actor_id).slot
	return FamilyLineup.roster(link.lobby_view(), team_id, my_team, my_slot,
		PlayerSettings.current().shown_name())

## Every member of `team_id` as the newspaper names them (PT17-7): "Dad (Sam)",
## or the bare role for a bot or an unnamed player.
func _paper_roster_of(team_id: StringName) -> Array[String]:
	if link == null:
		return [] as Array[String]
	var my_team: StringName = &""
	var my_slot: int = -1
	var truth: SimWorld = link.outcome_world()
	if truth != null and truth.has_entity(link.actor_id):
		my_team = truth.get_entity(link.actor_id).team
		my_slot = truth.get_entity(link.actor_id).slot
	return FamilyLineup.paper_roster(link.lobby_view(), team_id, my_team, my_slot,
		PlayerSettings.current().player_name)

## `_roster_of` for both families, team id -> lines (the results card).
func _rosters() -> Dictionary:
	var out: Dictionary = {}
	if level != null:
		for team: TeamDef in level.teams:
			out[team.id] = _roster_of(team.id)
	return out

## Which screen the music rule (`GameAudio.music_wanted`, PT3-1) sees this frame,
## read from what is open rather than set at each place a screen opens. The end
## sequence (PT2-7) is silent apart from its jingle, between match and results.
func _music_screen() -> StringName:
	if _lobby != null and _lobby.is_open():
		return &"lobby"
	if _end != null and _end.running:
		return &"end_sequence"
	if _results != null and _results.visible:
		return &"results"
	if link != null and link.is_ready():
		return &"match"
	return &"menu"

## PT15-6: what is on screen, for the screen fade: a new key fades the new screen
## in. Between raids, round to round, jail and the countdown keep `match`, so no
## fade happens inside a match.
func _screen_key() -> StringName:
	if _lobby != null and _lobby.is_open():
		return &"lobby"
	if _end != null and _end.running:
		return &"end_sequence"
	if _results != null and _results.visible:
		return &"results"
	if link != null and link.is_ready():
		return &"lineup" if _lineup.active else &"match"
	if _menu != null and _menu.visible:
		return _menu.card_name()
	return &"none"

## Capture and pilot runs shoot frames of screens: no fade over them.
static func _fade_off() -> bool:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture") or arg.begins_with("--pilot"):
			return true
	return false

## The dedicated host's whole job: start `--dedicated-wait=` seconds (15) after
## the first guest sits down, and rematch 12 s after each match result.
func _dedicated_tick(delta: float) -> void:
	if not _dedicated_started:
		if _dedicated_clock < 0.0 and link.transport.peers().size() > 0:
			_dedicated_clock = _dedicated_wait
			print("DEDICATED first guest seated; starting in %.0f s" % _dedicated_wait)
		elif _dedicated_clock >= 0.0:
			_dedicated_clock -= delta
			if _dedicated_clock <= 0.0:
				_dedicated_started = true
				_begin_match()
		return
	if link.outcome_world().match_phase == SimWorld.MatchPhase.MATCH_END:
		_dedicated_results += delta
		if _dedicated_results >= 12.0:
			_dedicated_results = 0.0
			_rematch_asked = true
	else:
		_dedicated_results = 0.0

func _advance_one_tick() -> void:
	_previous = _snapshot()
	var drawn: SimWorld = link.predicted_world()
	var commands: Array[SimCommand] = []
	if autopilot.is_valid():
		commands.append_array(autopilot.call(drawn))
	else:
		for player: LocalPlayerInput in players:
			commands.append_array(player.drain(drawn, drawn.tick))
	if _start_asked:
		_start_asked = false
		commands.append(MatchCommand.start(drawn.tick, link.match_seed, link.match_roster))
	if _rematch_asked:
		_rematch_asked = false
		# PT6-1: Random members are drawn again for every match, not once a session
		# (and PT14-1: a fresh match seed with them).
		link.redraw_members()
		_follow_seat()
		commands.append(MatchCommand.rematch(drawn.tick, link.match_seed, link.match_roster))
	# Handed over whole. Bots, remote players and this one all end up in one
	# list with no marker and no precedence - which is exactly the guarantee
	# that none of them can be given a privilege by accident.
	link.advance(commands)

## A frozen copy of every entity, taken before the world moves on.
##
## duplicate_entity() rather than a reference: an aliased snapshot would track
## the live world and interpolate a value against itself, which looks exactly
## like no interpolation and is maddening to diagnose.
func _snapshot() -> Dictionary[int, SimEntity]:
	var drawn: SimWorld = link.predicted_world()
	var frame: Dictionary[int, SimEntity] = {}
	for entity_id: int in drawn.sorted_entity_ids():
		frame[entity_id] = drawn.entities[entity_id].duplicate_entity()
	return frame

## Cameras track the RENDERED position, not the simulation's - otherwise they
## would step 30 times a second while the world they are watching moves
## smoothly, and the judder would be blamed on the movement code.
func _track_cameras(delta: float) -> void:
	if _posing_chase:
		return
	for seat: int in mini(_cameras.size(), players.size()):
		var view: MeshInstance3D = _actor_views.get(players[seat].actor_id, null)
		if view == null:
			continue
		# PT15-7: seat 0 may be watching a free teammate from jail; both bodies
		# are drawn whole then (the own one is in the pen, far from this camera).
		var watched: MeshInstance3D = view
		if seat == 0 and hud_driver.watched != players[seat].actor_id:
			watched = _actor_views.get(hud_driver.watched, view)
		_cameras[seat].follow(watched.position - Vector3(0.0, ACTOR_HEIGHT * 0.5, 0.0), delta)
		# The fade is for the chase camera's view; a free capture camera (a
		# follow sheet) shoots the body as everyone else sees it.
		var own: SimEntity = link.predicted_world().entities.get(players[seat].actor_id, null)
		var jailed: bool = own != null and own.is_captured
		drawing._fade_body(players[seat].actor_id, view,
			1.0 if _capture_camera != null or _lineup.active or watched != view
				else _cameras[seat].body_opacity(jailed))

## Last opacity drawn per actor, so a body is only re-walked when it changes.
var _body_opacity: Dictionary[int, float] = {}

# ---- what the network changes about drawing ----

## Picks up the seat the host assigned, once it arrives.
##
## A guest cannot work out which body is its own: the roster is identical on
## both machines and nothing in it says "you". It is told, and until it has been
## told there is nobody to follow and nothing to drive.
##
## The host and a solo game too, since PT4-3: picking a member, or Random being
## drawn at the start, moves this machine's player to another body.
##
## PT15-2: also when the match's Kid Swap changes (the host's F8 or Settings box,
## heard by a guest in the host's lobby frame): every body is redrawn as the
## member its seat now is.
func _follow_seat() -> void:
	link.follow_kid_swap()
	var swap_changed: bool = TeamTell.active_kid_swap() != drawing.kid_swap_drawn
	if link.actor_id == _seat_shown or (link.actor_id == SimEntity.NO_ENTITY and link.role != MatchLink.Role.GUEST):
		if swap_changed:
			drawing._rebuild_views()
			_previous = _snapshot()
		return
	_seat_shown = link.actor_id
	if link.role == MatchLink.Role.GUEST:
		for player: LocalPlayerInput in players:
			player.actor_id = link.actor_id
		# A command-line guest given `--member=` asks for it once seated (tools).
		if not _member_asked and not _from_menu and _argument("--member=", "") != "" \
				and _wanted_member != Lobby.RANDOM:
			_member_asked = true
			link.request_member(_wanted_member)
	elif not players.is_empty():
		players[0].actor_id = link.actor_id
	drawing._rebuild_views()
	_previous = _snapshot()

## Keeps the last few confirmed states, so remote bodies have something to be
## interpolated BETWEEN.
func _record_confirmed() -> void:
	if link.role != MatchLink.Role.GUEST:
		return
	var truth: SimWorld = link.outcome_world()
	if not _confirmed_frames.is_empty() and _confirmed_frames[-1]["tick"] >= truth.tick:
		return
	var frame: Dictionary[int, SimEntity] = {}
	for entity_id: int in truth.sorted_entity_ids():
		frame[entity_id] = truth.entities[entity_id].duplicate_entity()
	_confirmed_frames.append({"tick": truth.tick, "entities": frame})
	while _confirmed_frames.size() > CONFIRMED_HISTORY:
		_confirmed_frames.pop_front()

## Advances the clock that remote bodies are drawn on.
##
## Deliberately BEHIND the newest confirmed state. Packets do not arrive on a
## metronome, so drawing the newest state the moment it lands means every
## remote body stutters at the rate the network happens to deliver. Sitting a
## couple of ticks in the past means there is always a later state to move
## towards, and motion becomes continuous.
##
## Eased toward the target rather than snapped to it, because a burst of late
## packets would otherwise jerk everyone sideways at once.
func _advance_remote_clock(delta: float) -> void:
	if _confirmed_frames.is_empty():
		return
	var newest: float = float(_confirmed_frames[-1]["tick"])
	var oldest: float = float(_confirmed_frames[0]["tick"])
	var target: float = newest - float(level.tuning.interpolation_delay_ticks)

	_remote_clock += delta / SimWorld.SECONDS_PER_TICK
	_remote_clock += (target - _remote_clock) * clampf(delta * 4.0, 0.0, 1.0)
	_remote_clock = clampf(_remote_clock, oldest, newest)

## Where a remote body should be drawn right now: between the two confirmed
## states straddling the remote clock.
func _remote_position(entity_id: int, fallback: Vector3) -> Vector3:
	if _confirmed_frames.size() < 2:
		return fallback
	for i: int in range(_confirmed_frames.size() - 1, 0, -1):
		var later: Dictionary = _confirmed_frames[i]
		var earlier: Dictionary = _confirmed_frames[i - 1]
		if float(earlier["tick"]) > _remote_clock:
			continue
		var from: SimEntity = earlier["entities"].get(entity_id, null)
		var to: SimEntity = later["entities"].get(entity_id, null)
		if from == null or to == null:
			return fallback
		# A teleport is not motion. Interpolating a jailing would slide the body
		# across the map instead of putting it in the cell.
		if from.position.distance_to(to.position) >= SNAP_DISTANCE:
			return to.position
		var span: float = float(later["tick"]) - float(earlier["tick"])
		var blend: float = 0.0 if span <= 0.0 else (_remote_clock - float(earlier["tick"])) / span
		return from.position.lerp(to.position, clampf(blend, 0.0, 1.0))
	return fallback

func _local_actor() -> int:
	return players[0].actor_id if not players.is_empty() else SimEntity.NO_ENTITY

# ---- the level (the bodies are drawn by MatchRender) ----

func _build_lighting() -> void:
	for node: Node in WorldBackdrop.environment(ChaseCamera.FAR_PLANE, ArtTheme.current()):
		add_child(node)
	PlayerSettings.current().apply_video()

## The level's blockers as plain boxes, plus a static body per box for the
## camera arm to slide along.
##
## Those bodies are the ONLY physics in the project, they live on their own
## layer, and no rule reads them. Movement collides against the same AABBs
## deterministically inside sim/ (§6).
func _build_geometry() -> void:
	if _geometry != null:
		_geometry.queue_free()
	_geometry = Node3D.new()
	add_child(_geometry)
	var theme: ArtTheme = ArtTheme.current()
	var blockers: Array[AABB] = level.collision.blockers
	# PT26-2: a grey test level is drawn by one plain builder, with no dressing.
	if level.level != null and level.level.plain:
		_doors = null
		for part: MeshInstance3D in PlainBoxBuilder.build(level, ChaseCamera.FAR_PLANE):
			_geometry.add_child(part)
		# PT29-3: a finished one has the same street, gardens and doors as the house.
		if RoomArt.whole(level):
			var leaves: bool = PlayerSettings.current().shows_small_props()
			for part: Node3D in ExteriorBuilder.build(level, theme, PlainBoxBuilder.ground_top(level.zones)):
				if not leaves and String(part.name).begins_with(ExteriorBuilder.CREST_NODE_PREFIX):
					part.free()
					continue
				_geometry.add_child(part)
			_doors = DOOR_SWINGER.build(level, theme) as DOOR_SWINGER
			if _doors != null:
				_geometry.add_child(_doors)
			var culler: RoomCuller = RoomCuller.make(level, _geometry.get_children(), _doors, _actor_views)
			if culler != null:
				_geometry.add_child(culler)
		for blocker: AABB in blockers:
			_camera_body(blocker)
		_contact_shadows = ContactShadows.make(blockers, theme)
		_geometry.add_child(_contact_shadows)
		return
	var outside: MeshInstance3D = WorldBackdrop.ground(blockers, ChaseCamera.FAR_PLANE, theme)
	if outside != null:
		outside.layers = WorldBackdrop.OUTDOOR_LAYER
		_geometry.add_child(outside)
	var lot_ground: AABB = WorldBackdrop.widest_blocker(blockers) if not blockers.is_empty() else AABB()
	var roof_top: float = -INF
	for blocker: AABB in blockers:
		roof_top = maxf(roof_top, blocker.end.y)

	# The textured shell (P3-2): every blocker but the lot's ground, merged per
	# house and material. The ground keeps its lawn box below.
	# PT15-14: the Rich lighting's fake layers, fed by the shell (seams, openings)
	# and the furniture boxes; hidden while the lighting is Standard.
	var shading: RoomShading = null
	var door_lights: Array[MeshInstance3D] = []
	if theme.shell:
		var started: int = Time.get_ticks_usec()
		shading = RoomShading.new()
		var shells: Array[MeshInstance3D] = ShellBuilder.build(level, theme, blockers.find(lot_ground),
			shading)
		for shell: MeshInstance3D in shells:
			_geometry.add_child(shell)
		if level.level != null:
			shading.furniture(level.level.furniture, level.zones, lot_ground.end.y,
				ShellBuilder.GROUND_LIFT)
			shading.lamp_glow(level.level.props, level.level.furniture, level.zones,
				lot_ground.end.y, ShellBuilder.GROUND_LIFT)
		for layer: MeshInstance3D in shading.nodes():
			_geometry.add_child(layer)
			if layer.has_meta(&"doorway"):
				door_lights.append(layer)
		print("shell: %d meshes in %.0f ms (room shading: %d seams, %d furniture, %d windows, %d sunlit, %d lamps, %d on a top, %d by a wall)" % [
			shells.size(), float(Time.get_ticks_usec() - started) / 1000.0,
			shading.seams, shading.patches, shading.windows, shading.sunlit, shading.lamps,
			shading.lamp_tops, shading.lamp_walls])

	# What surrounds the houses (P3-4): fences, streets, neighbours, trees, and
	# the lot's flat finishes. Drawn only; the bounds are still the wall.
	var lawn_laid: bool = theme.exterior and not blockers.is_empty() \
		and level.collision.bounds.size.x > 0.0
	if lawn_laid:
		var leaf_crest: bool = PlayerSettings.current().shows_small_props()
		for part: Node3D in ExteriorBuilder.build(level, theme, lot_ground.end.y):
			# PT22-5: the hedges' leafy crest is left out on Low, with the small decor.
			if not leaf_crest and String(part.name).begins_with(ExteriorBuilder.CREST_NODE_PREFIX):
				part.free()
				continue
			_geometry.add_child(part)

	# Furniture (P3-3): drawn by FurnitureDresser from the level's props, never
	# as a blockout box or shell. Its blockers still get camera bodies below.
	var furniture: Dictionary[AABB, bool] = {}
	if level.level != null:
		for box: AABB in level.level.furniture:
			furniture[box] = true
		if not level.level.props.is_empty():
			_geometry.add_child(FurnitureDresser.build(level.level.props, theme, true,
				lot_ground.end.y if not blockers.is_empty() else INF,
				PlayerSettings.current().shows_small_props(),
				PlayerSettings.current().prop_lod_bias(FurnitureDresser.OWN_LOD_BIAS)))
		# PT19-3: the doors (drawn only, no collision and no camera body).
		_doors = DOOR_SWINGER.build(level, theme) as DOOR_SWINGER
		if _doors != null:
			_geometry.add_child(_doors)
			# PT21-6: the light inside a swinging door follows the door.
			print("doors: %d light patches follow their door" % _doors.follow_lights(door_lights))

	for blocker: AABB in blockers:
		if (not theme.shell or blocker == lot_ground) and not furniture.has(blocker):
			_blockout_solid(blocker, theme, lot_ground, roof_top, lawn_laid)
		_camera_body(blocker)

	# A floor finish per room (oak, tile, carpet, concrete, lawn: the theme's
	# `floors`, by room kind). Laid on the floor the SIMULATION found (the
	# walkable surface), never the zone box's bottom - that once floated every
	# patch 41 units up. Where else it goes, and why, is FloorTint. Who owns a
	# room is not painted on the floor any more (STYLE.md §3.4). One mesh
	# indoors and one out (the outdoor render layer), a surface per finish, with
	# world UVs so a textured finish is true size.
	var indoor_patches: Array[FloorTint.Patch] = []
	var outdoor_patches: Array[FloorTint.Patch] = []
	var lawn: StandardMaterial3D = theme.floors.get(&"yard", null)
	for patch: FloorTint.Patch in FloorTint.patches(level):
		if patch.zone.outdoor:
			# With the exterior on, its lot lawn (same material, same world UVs)
			# already lies under the whole lot: a lawn patch on the ground there
			# would only be a second identical lawn 0.3 above it (PT11-3).
			if lawn_laid and lawn != null \
					and theme.floors.get(ArtTheme.room_kind(patch.zone.id), null) == lawn \
					and absf(patch.floor_y - lot_ground.end.y) < 1.0:
				continue
			outdoor_patches.append(patch)
		elif not theme.shell:
			# With the shell on, the shell lays every indoor floor itself, from
			# the geometry (`ShellBuilder`: out to the walls, through the sills).
			indoor_patches.append(patch)
	for outdoor: bool in [false, true]:
		var mesh: ArrayMesh = ShellBuilder.floor_mesh(
			outdoor_patches if outdoor else indoor_patches, theme, PATCH_THICKNESS)
		if mesh == null:
			continue
		var floors: MeshInstance3D = MeshInstance3D.new()
		floors.mesh = mesh
		if outdoor:
			floors.layers = WorldBackdrop.OUTDOOR_LAYER
		_geometry.add_child(floors)

	for lamp: Node in WorldBackdrop.interior_lights(level.zones, theme, CEILING_LAMP_DROP):
		_geometry.add_child(lamp)

	_contact_shadows = ContactShadows.make(blockers, theme)
	_geometry.add_child(_contact_shadows)

## The static body the camera arm slides along for one blocker.
func _camera_body(blocker: AABB) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = blocker.get_center()
	body.collision_layer = CAMERA_COLLISION_LAYER
	body.collision_mask = 0
	var collider: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = blocker.size
	collider.shape = shape
	body.add_child(collider)
	_geometry.add_child(body)

## One blocker as a P1-4 blockout box: walls, floor and ceiling colours by face
## direction, in one material and one draw call (ArtTheme.blockout_box).
func _blockout_solid(blocker: AABB, theme: ArtTheme, lot_ground: AABB, roof_top: float,
		lawn_laid: bool = false) -> void:
	var solid: MeshInstance3D = MeshInstance3D.new()
	# The lot's ground box has a lawn on top, the highest boxes (the roofs) roof tile.
	var top: Color = theme.floor_colour
	if blocker == lot_ground:
		top = theme.lawn_colour
	elif is_equal_approx(blocker.end.y, roof_top):
		top = theme.roof_colour
	var drawn: AABB = blocker
	if blocker == lot_ground and lawn_laid:
		# The exterior's textured lot lawn covers this box's top, 0.3 above it;
		# drawn there too, the flat colour won wherever depth ran short (PT11-3:
		# a pale flat lawn with banded lines). Drawn only: the sim's box is
		# unchanged.
		drawn.size.y -= LOT_TOP_DROP
	solid.mesh = theme.blockout_box(drawn.size, top)
	solid.position = drawn.get_center()
	if blocker == lot_ground:
		# Out of the room lamps' reach: it fills the screen outdoors, and on
		# Compatibility every lamp touching it draws it all again.
		solid.layers = WorldBackdrop.OUTDOOR_LAYER
	_geometry.add_child(solid)

# ---- input that is not a player's ----

func _unhandled_input(event: InputEvent) -> void:
	# PT16-4: Esc, the pad's B (ui_cancel) or F10 cancel a join still connecting.
	if menus.connecting:
		var pressed: InputEventKey = event as InputEventKey
		if event.is_action_pressed(&"ui_cancel") or (pressed != null and pressed.pressed
				and not pressed.is_echo() and pressed.keycode == KEY_F10):
			menus.cancel_connecting()
			get_viewport().set_input_as_handled()
			return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		if not players.is_empty() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			players[0].add_mouse_motion(motion.relative)
		return

	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.is_echo():
		return
	# The menu owns the keyboard while it is up, and with no match there is
	# nothing for the in-game keys to act on.
	if _menu != null and _menu.visible:
		return
	if link == null:
		return
	# PT15-8: 1-4 pick an emote while the emote key is held; the debug variant
	# switches on 1 and 2 must not fire then.
	if (key.keycode == KEY_1 or key.keycode == KEY_2) \
			and LocalPlayerInput.binding_down(PlayerSettings.current().key_for(&"emote")):
		return
	match key.keycode:
		KEY_F9:
			_guide.skip()
		KEY_F10:
			menus._return_to_menu("")
		KEY_ENTER, KEY_KP_ENTER:
			# Only the authority restarts a match; a guest is told it happened.
			if link.role != MatchLink.Role.GUEST and not _practice \
					and link.outcome_world().match_phase == SimWorld.MatchPhase.MATCH_END:
				_rematch_asked = true
		KEY_F1:
			_debug_hud_visible = not _debug_hud_visible
		KEY_F5, KEY_F6, KEY_F7, KEY_F8:
			# The D3 team tell, one option a key, combinable (TeamTell.OPTIONS order:
			# marker, minimap, wristband, kid swap). Saved for next time.
			drawing._toggle_tell(TeamTell.OPTIONS[key.keycode - KEY_F5])
		KEY_1:
			# Switching variant rebuilds the session. Only a local match can do
			# that - a host would be re-opening a port it already holds, and a
			# guest has no say over the rules. Debug builds only (PT6-6): in the
			# exe a stray 1 would restart the match under rules the Rules page
			# does not describe.
			if link.role == MatchLink.Role.LOCAL and OS.is_debug_build():
				_reset(MatchLevel.SafeVariant.A)
		KEY_2:
			if link.role == MatchLink.Role.LOCAL and OS.is_debug_build():
				_reset(MatchLevel.SafeVariant.B)
		KEY_F2:
			# Debug only. The real game is online - one player, one camera, one
			# mouse - so a second seat here is for watching two bodies while
			# tuning, never for how the game is played. PA-5: debug builds only, as
			# KEY_1 (`--split` still works anywhere).
			if not OS.is_debug_build():
				return
			_split_screen = not _split_screen
			_capture_mouse(not _split_screen)
			_build_seats()
		KEY_ESCAPE:
			if _split_screen:
				_capture_mouse(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED)
			else:
				_toggle_pause()
		KEY_F12:
			posing._capture_frame(FrameCapture.DEFAULT_PATH)
		KEY_F4:
			_show_paths = not _show_paths
			drawing._draw_paths()
		KEY_F3:
			# Proving the claim as much as offering the option: with bots off,
			# every seat they held goes back to being an actor nobody is
			# driving, and the match runs exactly as it did before they existed.
			# Only the authority has bots to toggle. A guest asking would be
			# asking about somebody else's machine.
			if link.role == MatchLink.Role.GUEST:
				return
			_bots_enabled = not _bots_enabled
			link.lobby.bots_enabled = _bots_enabled
			if _bots_enabled:
				link.fill_bots(_seated_actors())
			else:
				for actor_id: int in link.crew.actor_ids():
					link.crew.release(world, actor_id)

## Esc, or Start on a pad (PA-5): the pause panel opens or closes.
func _toggle_pause() -> void:
	if not _results.visible and link.is_ready() and not _pause.is_rebinding():
		_set_paused(not _pause.is_open())

## PA-5: every event first notes which device it came from (the help text names
## that device's buttons). A pad's Start is Esc in a match; a pad pressed while
## a menu shows with nothing focused puts the focus on its first button.
func _input(event: InputEvent) -> void:
	LocalPlayerInput.note_event(event)
	var pad_button: InputEventJoypadButton = event as InputEventJoypadButton
	var pad_motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	var pad_used: bool = (pad_button != null and pad_button.pressed) \
		or (pad_motion != null and absf(pad_motion.axis_value) >= LocalPlayerInput.USED_AXIS)
	if not pad_used:
		return
	if pad_button != null and pad_button.button_index == JOY_BUTTON_START:
		if (_menu == null or not _menu.visible) and link != null and not _split_screen:
			_toggle_pause()
			get_viewport().set_input_as_handled()
		return
	if get_viewport().gui_get_focus_owner() == null:
		_focus_menu()

## Puts the focus on the first button of whatever menu is showing (PA-5).
func _focus_menu() -> void:
	for layer: Control in _menu_roots():
		if UiTheme.focus_first(layer):
			return

## The menus a pad can drive, the one on top first.
func _menu_roots() -> Array[Control]:
	var roots: Array[Control] = []
	if _pause != null and _pause.is_open():
		roots.append(_pause.root())
	if _results != null and _results.visible:
		roots.append(_results.root())
	if _lobby != null and _lobby.is_open():
		roots.append(_lobby.root())
	if _menu != null and _menu.visible:
		roots.append(_menu.root())
	return roots

## PA-5: a pad plugged in or pulled out. The split's seats take the pads in the
## order they are connected; an event line says what happened.
func _on_joy_changed(pad: int, connected: bool) -> void:
	if not connected and LocalPlayerInput.last_pad == pad:
		LocalPlayerInput.last_pad = -1
		LocalPlayerInput.last_device = LocalPlayerInput.Device.KEYBOARD_MOUSE
	var pads: Array[int] = Input.get_connected_joypads()
	if _split_screen:
		for seat: int in players.size():
			players[seat].pad_id = pads[seat] if seat < pads.size() else 0
	feedback.add_line(Words.say(&"pad_connected", "Controller connected") if connected
		else Words.say(&"pad_disconnected", "Controller disconnected"))

## Only the authority restarts a match; a guest is told it happened.
func _ask_rematch() -> void:
	if link != null and link.role != MatchLink.Role.GUEST and link.outcome_world().match_phase == SimWorld.MatchPhase.MATCH_END:
		_rematch_asked = true

## The pause panel. The sim keeps running; the local seats stand still.
func _set_paused(paused: bool) -> void:
	if _pause == null or paused == _pause.is_open():
		return
	if paused:
		# PT7-2: the Rules page names the rule this match plays (a guest's is the host's).
		_pause.crouch_rule = link.crouch_rule() if link != null else GameModeDef.CrouchRule.SNEAK
		_pause.open()
	else:
		_pause.close()
	for player: LocalPlayerInput in players:
		player.suspended = paused
	_capture_mouse(not paused and not _split_screen)

func _capture_mouse(captured: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE

## Switching variant rebuilds rather than editing content in place: a runtime
## edit would be presentation writing into the layer the rules read.
func _reset(variant: MatchLevel.SafeVariant) -> void:
	for view: MeshInstance3D in _actor_views.values():
		view.queue_free()
	_actor_views.clear()
	drawing._clear_animators()
	_view_heights.clear()
	_facings.clear()
	_body_opacity.clear()
	_banner.text = ""
	_start(variant)
