class_name GreyBoxMain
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
## Edge of the cube a carriable is drawn as.
##
## Named because _view_offset needs it: the simulation treats a carriable as a
## POINT, so a mesh centred on that point buries half of itself in whatever the
## point is resting on.
const CASH_SIZE: float = 50.0
## Where the modelled bundle lives. Absent until Blender has been run, which is
## a supported state - see _cash_model.
const CASH_MODEL: String = "res://art/models/cash.glb"
## A held bundle is drawn this far above the top of its carrier's head (see
## _hold_carried).
const CARRY_GAP: float = 12.0
## The round headline's top edge (PT6-2): this share of the screen's height, but
## never higher than HEADLINE_GAP pixels under the cash bar's block.
const HEADLINE_TOP_SHARE: float = 0.06
const HEADLINE_GAP: float = 8.0
## Per-team character models, absent until Blender has been run.
const ACTOR_MODEL: String = "res://art/models/character_%s.glb"
## How tall a crouched actor is drawn, as a fraction of standing.
##
## PRESENTATION ONLY. The simulation's crouch is a smaller collision sphere
## (MovementSystem._crouch_radius_scale); this is the mesh agreeing with it, so
## a crouched body LOOKS like it fits under the counter it actually fits under.
## Nothing here feeds back into the rules, and a Blender character with a real
## crouch pose replaces this by reading the same SimEntity.stance.
##
## 0.72, not the collider's 0.5. A person who ducks loses about a quarter of
## their height - they bend, they do not halve. Squashing a whole figure to the
## collider's ratio put the head at knee level and read as a body sunk into the
## floor rather than a crouch, which is the complaint this number answers. The
## two do not have to agree: the collider is a sphere and the drawing is a
## person, and only the collider decides what fits.
const CROUCH_VIEW_SCALE: float = 0.72
## How fast the capsule resizes toward its target height, per second.
##
## Smoothed rather than snapped because the stance flips in ONE tick and a mesh
## that halves instantly reads as a glitch rather than as ducking. Fast enough
## to stay honest about what the collider is doing - a body is only ever a few
## frames out of step with its own hitbox.
const CROUCH_VIEW_SPEED: float = 8.0
## How fast a drawn body turns to face its travel, per second. Fast enough that
## a change of direction does not look like drifting, slow enough that the
## turn is visible rather than instant.
const FACE_RATE: float = 12.0
## Drawn speed (units/s) under which a body keeps its facing (`_face`).
const FACE_MIN_SPEED: float = 40.0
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
## How long a released bundle takes to go from the hands onto its sim arc (P4-2).
const RELEASE_BLEND: float = 0.25
## Confirmed states kept for interpolating remote bodies. A second or so: enough
## to ride out a late packet, short enough that nothing stale is ever drawn.
const CONFIRMED_HISTORY: int = 32
## Ceiling on catch-up steps in one frame. Without it a long stall makes the
## next frame simulate the whole gap, which stalls again.
const MAX_STEPS_PER_FRAME: int = 5

var world: SimWorld = null
var level: GreyBoxLevel = null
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
## Released-bundle blend (`_release_blend`): held last frame, gap, time left.
var _bundle_was_held: Dictionary[int, bool] = {}
var _release_gap: Dictionary[int, Vector3] = {}
var _release_left: Dictionary[int, float] = {}
## Loose-bundle tumble and bounce (P4-5): the spin/hop state, each bundle's drawn
## box in its own view space (the spin is about its middle), and where a
## tumbling bundle's resting point is drawn this frame (its contact shadow).
var _tumble: BundleTumble = BundleTumble.new()
var _bundle_boxes: Dictionary[int, AABB] = {}
var _bundle_base: Dictionary[int, Vector3] = {}
## Per drawn figure: its animation driver (P2-3), absent when the figure has no
## animation set (fallback models, capsules), and the confirmed state it was
## last driven from, to spot one-shots (_animate).
var _animators: Dictionary[int, FigureAnimator] = {}
var _anim_carrying: Dictionary[int, int] = {}
## Bundle id -> in flight last frame, from the confirmed world (PT3-2 landing thud).
var _bundle_flying: Dictionary[int, bool] = {}
var _bundle_held: Dictionary[int, bool] = {}
## Bundles let go from a hand and not yet landed (the ones that thud).
var _bundle_let_go: Dictionary[int, bool] = {}
var _anim_captured: Dictionary[int, bool] = {}
var _anim_sentence: Dictionary[int, int] = {}
## Spotted startle (PT2-2), presentation only: per carrier, the bundle it held
## when last spotted and the tick that happened. Re-arms after SPOTTED_COOLDOWN,
## or at once when the carrier holds a different bundle (or none).
var _spotted_bundle: Dictionary[int, int] = {}
var _spotted_tick: Dictionary[int, int] = {}
## A defender of the cash's family this close (horizontal, units) and within
## SPOTTED_HEIGHT vertically spots the carrier. No line of sight test (REVIEW).
const SPOTTED_DISTANCE: float = 600.0
const SPOTTED_HEIGHT: float = 200.0
const SPOTTED_COOLDOWN: float = 8.0
var _anim_last_seen: Dictionary[int, Vector3] = {}
## `--anim-log`: print every one-shot as it fires (who, which, sim time), to find
## the moment a follow sheet should catch.
var _anim_log: bool = OS.get_cmdline_user_args().has("--anim-log")
## `--tumble-log`: print a tumbling bundle's sim point and drawn base every frame (P4-5).
var _tumble_log: bool = OS.get_cmdline_user_args().has("--tumble-log")
## The last figure each one-shot fired on (`throw`, `grab`, `seize`, `free`), for
## `--capture-follow=on:<one-shot>`.
var _anim_fired: Dictionary[StringName, int] = {}
## How far from a seized or freed body the actor who did it may be, to be
## animated reaching for it. Generous: the victim's last confirmed spot lags.
const INTERACT_REACH: float = 400.0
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
var _hud: Label = null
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
## Drawn height per actor's figure (its family member's), for the marker.
var _figure_heights: Dictionary[int, float] = {}
## Enter was pressed on the result screen; sent with the next tick.
var _rematch_asked: bool = false
## Start was pressed (PT14-1): the start command goes out with the next tick.
var _start_asked: bool = false
## Marks that the local player has ASKED for something the host has not answered.
## The animation-on-input half of the split: the reach starts now, the outcome
## arrives when the host says so.
var _reach_marker: MeshInstance3D = null

## Confirmed states, kept so remote bodies can be drawn BETWEEN them.
##
## A guest is told where everyone else was, whenever packets happen to arrive.
## Drawing that straight is visible jitter. Drawing it a couple of ticks in the
## past means there is always a later state to interpolate towards - a few tens
## of milliseconds of staleness on other players, bought with smooth motion.
var _confirmed_frames: Array[Dictionary] = []
var _remote_clock: float = 0.0
var _seat_shown: int = SimEntity.NO_ENTITY

## Bot routes, drawn on request.
##
## Behaviour that cannot be seen gets diagnosed by staring at capsules and
## guessing - "the bot is stuck" becomes an argument about pathfinding when it
## is really about following. One marker per waypoint, and the one currently
## being steered towards is picked out, so the difference between a bad route
## and a bad follow is visible at a glance.
var _path_markers: Array[MeshInstance3D] = []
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
var _team_size: int = GreyBoxLevel.DEFAULT_TEAM_SIZE
var _menu: MainMenu = null
var _pause: PauseMenu = null
var _results: ResultsPanel = null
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
## The drawn-only figures in the shots (PT6-11), each {holder, art, player, clip,
## role, shot, bundle, extras: [{node, bone, rel}], skeleton, heading, phase}.
var _end_cast: Array[Dictionary] = []
## The two sets (EndSet): [squalor, luxury], freed with the sequence.
var _end_sets: Array[EndSet] = []
## Started from the menu rather than from flags, so a failure goes back there
## with its reason instead of leaving a dead screen behind a banner.
var _from_menu: bool = false
## A menu-hosted match waits in the lobby panel until Start is pressed.
var _lobby_wait: bool = false
var _lobby: LobbyPanel = null
## The member this machine's player asks for when seated (PT4-3): a slot of
## their family, or Lobby.RANDOM.
var _wanted_member: int = 0
var _member_asked: bool = false

## Sound (P5-3): presentation only, fed from the confirmed state in `_animate` / `_render`.
var audio: GameAudio = GameAudio.new()

## Deadpan feedback (P5-4): event line, vanish puff, cut, camera nudge. Presentation only.
var feedback: GameFeedback = GameFeedback.new()
const NUDGE_LANDING: float = 6.0
const NUDGE_SEIZED: float = 12.0
var _fb_scores: Dictionary[StringName, int] = {}
var _fb_air: int = 0

func _ready() -> void:
	# PA-2: the log's header (version, OS, GPU, renderer...) before anything is built,
	# so a player's godot.log says what machine it came from.
	ErrorLog.print_header()
	# PT13-6: a Retina Mac gives the window in device pixels (2x the points), so the
	# 2D layer is scaled by the screen's scale and text keeps its size there (Windows
	# reports 1; `--ui-scale=N` forces it, the Retina stand-in); a window smaller than
	# the 1600x900 the screens are laid out for is fitted down to it.
	_apply_ui_scale()
	get_window().size_changed.connect(_apply_ui_scale)
	add_child(audio)
	_build_lighting()
	_build_hud()
	# The debug split can be asked for at startup as well as with F2, so an
	# unattended run can capture a frame of it. A mode nobody can screenshot is
	# a mode that quietly rots.
	_split_screen = OS.get_cmdline_user_args().has("--split")
	_read_command_line()
	# PA-1: this machine's family colours, before anything is built or drawn.
	PlayerSettings.current().apply_palette()
	_menu = MainMenu.new()
	add_child(_menu)
	_menu.solo_chosen.connect(_on_solo)
	_menu.host_chosen.connect(_on_host)
	_menu.join_chosen.connect(_on_join)
	_menu.host_steam_chosen.connect(_on_host_steam)
	SteamTransport.on_join_requested(_on_steam_invite)
	PlayerSettings.current().apply_audio()
	_lobby = LobbyPanel.new()
	add_child(_lobby)
	_lobby.start_pressed.connect(_lobby_start)
	_lobby.cancelled.connect(func() -> void: _return_to_menu(""))
	_lobby.name_edited.connect(_on_family_name_edited)
	_lobby.name_cleared.connect(_on_family_name_cleared)
	_lobby.member_chosen.connect(_on_member_chosen)
	_lobby.bots_toggled.connect(_on_lobby_bots)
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
	_pause = PauseMenu.new()
	add_child(_pause)
	_pause.resumed.connect(func() -> void: _set_paused(false))
	_pause.left.connect(func() -> void: _return_to_menu(""))
	_results = ResultsPanel.new()
	add_child(_results)
	_results.play_again.connect(_ask_rematch)
	_results.main_menu.connect(func() -> void: _return_to_menu(""))
	_results.sound.connect(func(event: StringName) -> void: audio.play_flat(event))
	_end = EndSequence.new()
	add_child(_end)
	# Plays this window through a whole session by injected input (debug).
	if PlaytestPilot.requested(OS.get_cmdline_user_args()):
		add_child(PlaytestPilot.new(self))
	# Hashes this end of a two-process session for autobuild/net_smoke.mjs (debug).
	if NetSmoke.requested(OS.get_cmdline_user_args()):
		add_child(NetSmoke.new(self))
	# Real frame times from the lineup on, then quits (PT6-3, debug).
	_frame_log = FrameLog.requested(OS.get_cmdline_user_args())
	if _frame_log != null:
		add_child(_frame_log)
	# PT13-6 (debug): the on-screen text layout at this window size, then quits.
	var layout_report: GDScript = preload("res://game/debug/layout_report.gd")
	if layout_report.requested(OS.get_cmdline_user_args()):
		add_child(layout_report.new())
	# PT13-3 (debug): the bots drained on the main thread, as before, to compare.
	MatchLink.threaded_bots = not OS.get_cmdline_user_args().has("--bots-on-main")
	if _wants_menu():
		_show_menu_backdrop(true)
		_menu.open()
		_capture_mouse(false)
		# So the menu itself can be photographed (`--menu --capture`).
		_arm_capture()
		return
	_menu.close()
	_capture_mouse(not _split_screen)
	_start(GreyBoxLevel.SafeVariant.B)
	_arm_capture()
	_arm_lineup_capture()

## `--capture-lineup=0.8,2.5,5` (PT6-9, debug): frames of the round-start lineup
## at those seconds into raid 1's countdown, saved as `<--lineup-path>` with _1,
## _2... before the extension; quits after the last. Not a FrameCapture: that one
## hides the lineup on purpose.
var _lineup_shots: Array[float] = []
var _lineup_shot_path: String = ""
var _lineup_shot_count: int = 0

func _arm_lineup_capture() -> void:
	var times: String = _argument("--capture-lineup=", "")
	if times == "":
		return
	for part: String in times.split(","):
		_lineup_shots.append(float(part))
	_lineup_shot_path = _argument("--lineup-path=", "user://lineup.png")

func _take_lineup_shots(elapsed: float) -> void:
	if _lineup_shots.is_empty() or elapsed < _lineup_shots[0]:
		return
	_lineup_shots.pop_front()
	_lineup_shot_count += 1
	var path: String = "%s_%d.%s" % [_lineup_shot_path.get_basename(), _lineup_shot_count,
		_lineup_shot_path.get_extension()]
	await _capture_frame(path)
	if _lineup_shots.is_empty():
		get_tree().quit()

## The menu is for a player starting the game plainly. Any flag that already
## says what to do - a role, a frame capture, the debug split - skips it, which
## is what keeps every tool and unattended capture working unchanged.
## The `--capture-screen` names that are cards of the menu (PT6-14).
const MENU_SCREENS: PackedStringArray = ["menu", "settings", "setup", "multi", "join", "howto", "credits"]

func _wants_menu() -> bool:
	if OS.get_cmdline_user_args().has("--menu"):
		return true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for screen: String in MENU_SCREENS:
		if args.has("--capture-screen=" + screen):
			return true
	if _invite_lobby() != "":
		return false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--host" or arg == "--dedicated" or arg == "--solo" or arg == "--split" \
				or arg.begins_with("--join") or arg.begins_with("--capture"):
			return false
	return true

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
	var invited: String = _invite_lobby()
	if invited != "":
		_join_code = "steam:%s" % invited
		_backend = "steam"
	_team_size = clampi(int(_argument("--team-size=", str(GreyBoxLevel.DEFAULT_TEAM_SIZE))),
		GreyBoxLevel.TEAM_SIZES.front(), GreyBoxLevel.TEAM_SIZES.back())
	# A command-line launch plays member 0 (Dad) unless told otherwise, so tools
	# and captures keep the body they always had; the menu defaults to Random.
	var member: String = _argument("--member=", "0")
	_wanted_member = Lobby.RANDOM if member == "random" else clampi(int(member), 0, _team_size - 1)

## Solo: the names typed in the menu's two boxes are already in FamilyNames;
## `member` is the menu's "Play as" choice (a slot, or Lobby.RANDOM).
func _on_solo(team_size: int, member: int) -> void:
	_team_size = team_size
	_wanted_member = member
	_launch(MatchLink.Role.LOCAL, "", "")

## A hosted or joined game starts with empty name boxes: the lobby types them.
## The member is picked in the lobby; until then the player is on Random.
func _on_host(address: String, team_size: int) -> void:
	FamilyNames.clear_typed()
	_team_size = team_size
	_wanted_member = Lobby.RANDOM
	_backend = _argument("--backend=", "enet") # undo a cancelled Steam host
	_launch(MatchLink.Role.HOST, "", address)

func _on_host_steam(team_size: int) -> void:
	FamilyNames.clear_typed()
	_team_size = team_size
	_wanted_member = Lobby.RANDOM
	_backend = "steam"
	_launch(MatchLink.Role.HOST, "", "")

func _on_join(code: String) -> void:
	FamilyNames.clear_typed()
	_wanted_member = Lobby.RANDOM
	_launch(MatchLink.Role.GUEST, code, "")

## A lobby seat card or Random (PT4-3, PT8-4): the host decides at once, a guest asks.
func _on_member_chosen(team_id: StringName, slot: int) -> void:
	if link != null and link.in_lobby():
		link.request_member(slot, team_id)

## The host's "Fill empty seats with bots" switch (PT8-4): live, so the seat cards
## show bots or empty seats as they will start.
func _on_lobby_bots(on: bool) -> void:
	if link == null or link.role == MatchLink.Role.GUEST or not link.in_lobby():
		return
	_bots_enabled = on
	link.set_bots(on)

## Is the title screen, one of its cards or the lobby up (PT8-4)? Then nothing of
## the match HUD shows: score bar, strips, headline, guide, minimap, hint, banner.
func _menu_or_lobby_open() -> bool:
	return (_menu != null and _menu.visible) or _lobby_wait or (_lobby != null and _lobby.is_open())

## Keeps the open lobby panel's seat cards in step with the lobby state.
func _lobby_members() -> void:
	if link == null or _lobby == null or not _lobby.is_open():
		return
	var mine: int = -1
	var truth: SimWorld = link.outcome_world()
	if truth != null and truth.has_entity(link.actor_id):
		mine = truth.get_entity(link.actor_id).slot
	_lobby.show_members(link.lobby_view(), link.own_team(), mine, link.member_notice,
		PlayerSettings.current().shown_name())

## A name typed in the lobby (PT3-3). Only the player's own family on a guest
## (the host checks that too); the host may type either (PT7-1: a family of bots
## had no one who could name it). Stored here at once, then sent: the host
## broadcasts its copy, a guest asks the host.
func _on_family_name_edited(team_id: StringName, text: String) -> void:
	if link == null:
		return
	if link.role == MatchLink.Role.GUEST and team_id != link.own_team():
		return
	FamilyNames.set_typed(team_id, text)
	link.publish_names()

## The host's Clear button, for either family.
func _on_family_name_cleared(team_id: StringName) -> void:
	if link == null or link.role == MatchLink.Role.GUEST:
		return
	FamilyNames.set_typed(team_id, "")
	link.publish_names()

## A seated guest sees the lobby panel (its own family's name box) while the
## host has not started; it closes when the confirmed world leaves WAITING.
func _guest_lobby() -> void:
	if link.role != MatchLink.Role.GUEST or _lobby == null or _split_screen:
		return
	var waiting: bool = link.actor_id != SimEntity.NO_ENTITY and link.in_lobby()
	if waiting and not _lobby.is_open():
		_lobby.open_guest(_team_size, link.own_team())
		_capture_mouse(false)
	elif not waiting and _lobby.is_open() and _lobby.is_guest():
		_lobby.close()
		if not _pause.is_open():
			_capture_mouse(true)

## A friend's invite accepted while the game is running (Steam overlay).
func _on_steam_invite(lobby_id: int) -> void:
	if link != null:
		return # already in a session or match
	_on_join("steam:%d" % lobby_id)

func _launch(role: MatchLink.Role, code: String, address: String) -> void:
	_role = role
	_join_code = code
	_advertise = address
	_from_menu = true
	_menu.close()
	_lobby_wait = role == MatchLink.Role.HOST
	_capture_mouse(not _split_screen and not _lobby_wait)
	_start(GreyBoxLevel.SafeVariant.B)
	if _lobby_wait:
		if link != null and link.failure == "":
			var steam_token: String = ""
			if _backend == "steam":
				steam_token = LobbyCode.decode(link.session_code()).token
			_lobby.open(link.session_code(), _team_size, steam_token, link.own_team())
			# PT8-4: the switch is live; the seat cards show the bots it will start with.
			_lobby.set_bots(_bots_enabled)
			link.set_bots(_bots_enabled)
		else:
			_lobby_wait = false
		return
	# The code is what the host has to give somebody, and reading fourteen
	# characters off a screen to a friend is where they get mistyped.
	# PT8-5: copied quietly; the "Code copied" banner was debug text over the
	# match (the lobby's Copy button is the player-facing way, PT8-4).
	if link != null and link.failure == "" and link.role == MatchLink.Role.HOST:
		DisplayServer.clipboard_set(link.session_code())

## Back to the menu, closing the session cleanly - a host's port is released
## and a guest's peer goes quiet rather than timing out on the far end.
func _return_to_menu(problem: String) -> void:
	_tear_down()
	audio.reset()
	audio.set_screen(&"menu")
	_capture_mouse(false)
	_show_menu_backdrop(true)
	_menu.open(problem)

## A join that failed (PT11-7): back to the menu ON THE JOIN CARD, the code the
## player typed kept, and the reason in plain words.
func _return_to_join(failure: String) -> void:
	var code: String = _join_code
	_return_to_menu("")
	_menu.show_join_problem(MainMenu.join_problem(failure), code)

## A guest that built its world at a different team size from the host's
## cannot play: the rules (round length, jail time) come from the mode file for
## that size. It is told the host's size with its seat; this closes the session
## and joins again at that size, under the same identity, so the host gives it
## back the seat it was just handed.
func _rejoin_at(team_size: int) -> void:
	_tear_down()
	_team_size = team_size
	_start(GreyBoxLevel.SafeVariant.B)

## Closes the session and drops everything drawn for it.
func _tear_down() -> void:
	_lobby_wait = false
	if _lobby != null:
		_lobby.close()
	if link != null:
		link.close()
	link = null
	world = null
	players.clear()
	for view: MeshInstance3D in _actor_views.values():
		view.queue_free()
	_actor_views.clear()
	_clear_animators()
	_view_heights.clear()
	_facings.clear()
	_body_opacity.clear()
	if _reach_marker != null:
		_reach_marker.visible = false
	_banner.text = ""
	# PT6-14: the hint line is match text; never left over the title screen.
	_hud_hint.text = ""
	_set_paused(false)
	_results.hide_panel()
	# Nothing updates these without a match, so they would sit over the menu.
	_status.visible = false
	_match_hud.visible = false
	_headline.visible = false
	_lineup.hide(null)
	_warmup.cancel()
	_lineup_seconds = 0.0
	_stop_end_sequence()
	_end_done = false
	_end_saw_play = false
	_tell_team = &""
	_tell_overlay.bodies = []
	_tell_overlay.in_match = false
	_tell_overlay.set_level(null)
	_rematch_asked = false
	_start_asked = false

# ---- looking at the screen ----

## For PlaytestPilot, which drives this window from outside.
func menu_screen() -> MainMenu:
	return _menu

func save_frame(to_path: String) -> void:
	await _capture_frame(to_path)

func headline_text() -> String:
	return _headline.text

func banner_text() -> String:
	return _banner.text

## Honours `--capture` on the command line: wait, save a PNG, exit.
##
## An unattended run that can produce a frame is the only way a claim about
## what the game LOOKS like gets checked. See FrameCapture.
func _arm_capture() -> void:
	var request: FrameCapture = FrameCapture.from_command_line(OS.get_cmdline_user_args())
	if not request.requested:
		return
	# A capture shoots what it asked for, never the round-start lineup (PT4-2).
	_capture_requested = true
	_capture_stats = request.stats
	_capture_timing = request.timing_frames
	await get_tree().create_timer(request.delay).timeout
	if request.clean:
		# The menu is its own layer and stays: a clean shot of the menu is still
		# a shot of the menu. Only the in-game text goes.
		_text_layer.visible = false
		# The team tell's marker and minimap are HUD, kept only when asked for.
		_tell_layer.visible = request.hud
		await get_tree().process_frame
	if request.paths:
		_show_paths = true
		_draw_paths()
		await get_tree().process_frame
	var stage: String = _argument("--capture-stage=", "")
	if stage != "":
		_stage_capture(stage)
		# Long enough for the drawn bodies to follow (a seized one into its pen).
		await get_tree().create_timer(1.0).timeout
	_capture_map = OS.get_cmdline_user_args().has("--capture-map")
	if _capture_map:
		await get_tree().process_frame
	if request.screen != "":
		await _pose_screen(request.screen)
	for i: int in request.figures.size():
		var spot: Vector4 = request.figures[i]
		# The fifth field is a model path, or a family member's id (P2-1).
		var model: PackedScene = null
		var named: String = request.figure_models[i]
		var who: FamilyMember = null
		# Or "team_b:2": that team's roster slot, drawn as a live body of it would
		# be (family member, kid swap, wristband) and shown by the team tell.
		var team: StringName = &"team_a"
		var slot: int = 0
		var as_body: bool = named.begins_with("team_") and named.contains(":")
		if as_body:
			team = StringName(named.get_slice(":", 0))
			slot = int(named.get_slice(":", 1))
		elif named.begins_with("team_") and named.contains("/"):
			# "team_b/elder_boy": that member in that family's outfit colours.
			team = StringName(named.get_slice("/", 0))
			who = ArtTheme.current().member(StringName(named.get_slice("/", 1)))
			if who == null:
				push_error("frame capture: no family member %s" % named)
		elif named.begins_with("res://"):
			if ResourceLoader.exists(named):
				model = load(named) as PackedScene
		elif named != "":
			who = ArtTheme.current().member(StringName(named))
			if who == null:
				push_error("frame capture: no family member %s" % named)
		var posed: Node3D = _figure_instance(team, model, slot, who)
		if posed == null:
			push_error("frame capture: no figure model to stand at %s" % spot)
			break
		if as_body:
			var shown: TeamTellOverlay.Body = TeamTellOverlay.Body.new()
			shown.feet = Vector3(spot.x, spot.y, spot.z)
			shown.height = float(posed.get_meta(&"drawn_height", ACTOR_HEIGHT))
			shown.team = team
			_tell_extras.append(shown)
		posed.position = Vector3(spot.x, spot.y, spot.z)
		posed.rotation = Vector3(0.0, deg_to_rad(spot.w), 0.0)
		add_child(posed)
		posed.set_meta(&"shadow_radius", ArtTheme.current().contact_shadow_radius
			* float(posed.get_meta(&"drawn_height", ACTOR_HEIGHT)) / ACTOR_HEIGHT)
		_shadow_extras.append(posed)
		var clip: String = request.figure_clips[i]
		if clip != "":
			# The holder's one child is the shaped model (_figure_instance).
			var art: Node3D = posed.get_child(0) as Node3D
			var at: int = clip.find("@")
			var clip_name: String = clip if at < 0 else clip.substr(0, at)
			var seconds: float = 0.0 if at < 0 else float(clip.substr(at + 1))
			if not FigureAnimation.pose(art, StringName(clip_name), seconds):
				push_error("frame capture: no figure clip %s" % clip_name)
			elif clip_name.begins_with("carry_"):
				_capture_carry(posed, art)
	for i: int in request.props.size():
		var spot: Vector4 = request.props[i]
		var prop: Node3D = ArtTheme.current().prop_instance(request.prop_models[i])
		if prop == null:
			push_error("frame capture: no prop model at %s" % request.prop_models[i])
			continue
		prop.position = Vector3(spot.x, spot.y, spot.z)
		prop.rotation = Vector3(0.0, deg_to_rad(spot.w), 0.0)
		add_child(prop)
		if request.prop_models[i] == CASH_MODEL:
			# A bundle stood for a shot (the cash-at-30-m views) is dressed and
			# shadowed like a loose one in play.
			ArtTheme.current().dress(prop, ArtTheme.current().cash)
			prop.set_meta(&"shadow_radius", ArtTheme.current().contact_shadow_bundle_radius)
			_shadow_extras.append(prop)
	if not request.figures.is_empty() or not request.props.is_empty():
		await get_tree().process_frame
	if request.crouch:
		# Through Input, like the grab below: the same key LocalPlayerInput
		# polls, so the frame shows a real crouch rather than a posed mesh.
		var duck: InputEventKey = InputEventKey.new()
		duck.keycode = KEY_SHIFT
		duck.physical_keycode = KEY_SHIFT  # PT13-6: input reads physical keys
		duck.pressed = true
		Input.parse_input_event(duck)
		# Long enough for the eased capsule to finish shrinking.
		await get_tree().create_timer(0.6).timeout
	if request.grab:
		# Through Input, not around it: the same key LocalPlayerInput polls, so
		# the frame shows the real path rather than a state posed for a photo.
		# Grab is the left mouse button (it was Q once; this pressed Q long after).
		var press: InputEventMouseButton = InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		Input.parse_input_event(press)
		await get_tree().process_frame
		await get_tree().process_frame
	if request.follow != "":
		await _capture_follow(request)
	elif request.shot_count() == 0:
		await _capture_frame(request.path)
	else:
		if not request.eyes.is_empty():
			await _capture_from(request)
		if not request.chase_feet.is_empty():
			await _capture_chase(request)
	if request.quit_after:
		get_tree().quit()

## `--capture-map` (PT6-8): the shot shows the map as if its key were held.
var _capture_map: bool = false

## `--capture-stage=jail:team_a:1,carry:team_b:0` (PT6-8). Debug, solo capture
## runs only, never in play: seizes that roster slot into its jail through
## CaptureSystem's own seize (any opponent as the captor), or hands it a loose
## bundle of the other family the way a pick-up does, so a frame can show the
## family strip and the edge arrows for those states. What follows (release,
## running home) is the ordinary match.
func _stage_capture(spec: String) -> void:
	if link == null or link.role != MatchLink.Role.LOCAL:
		push_error("frame capture: --capture-stage works in a solo match only")
		return
	var truth: SimWorld = link.outcome_world()
	var capture: CaptureSystem = null
	for system: SimSystem in truth.systems:
		if system is CaptureSystem:
			capture = system as CaptureSystem
	for part: String in spec.split(","):
		var bits: PackedStringArray = part.split(":")
		if bits.size() != 3:
			push_error("frame capture: --capture-stage wants jail|carry:team:slot, got %s" % part)
			continue
		var target: SimEntity = null
		var other: SimEntity = null
		for entity_id: int in truth.actor_ids():
			var each: SimEntity = truth.get_entity(entity_id)
			if each.team == StringName(bits[1]) and each.slot == int(bits[2]):
				target = each
			elif each.team != StringName(bits[1]) and other == null:
				other = each
		if target == null or other == null or target.is_captured:
			push_error("frame capture: no free body %s:%s to stage" % [bits[1], bits[2]])
			continue
		if bits[0] == "jail" and capture != null:
			capture._seize(truth, other, target)
		elif bits[0] == "carry" and not target.is_carrying():
			for entity_id: int in truth.sorted_entity_ids():
				var bundle: SimEntity = truth.get_entity(entity_id)
				if bundle.is_carriable() and not bundle.is_held() and bundle.team == other.team:
					target.carrying_id = bundle.id
					bundle.carried_by = target.id
					bundle.in_flight = false
					bundle.position = target.position
					break

## `--capture-screen` (FrameCapture.screen, PT2-6): opens one UI screen the way
## its button or key would, then lets its opening fade finish. Debug only.
var _screen_hold: bool = false

func _pose_screen(screen: String) -> void:
	match screen:
		"settings":
			_menu.show_settings()
		"setup":
			_menu.show_setup()
		"multi":
			_menu.show_multi()
		"join":
			_menu.show_join()
		"howto":
			_menu.show_howto()
		"credits":
			_menu.show_credits()
		"pause":
			_set_paused(true)
		"lobby":
			if level != null:
				_lobby.open("05ZG-0001-W5FG", _team_size)
		"results":
			if world != null and level != null:
				_screen_hold = true
				# PT12-3: a mid-match world has no ended raid, so the capture prints
				# four sample raid lines (raid 2 drawn and replayed); `--capture-results-at=<s>` holds the
				# printing timeline that far in, otherwise the finished screen.
				var a: StringName = level.teams[0].id
				var b: StringName = level.teams[1].id if level.teams.size() > 1 else a
				_results.capture_raids = [
					{&"raid": 1, &"winner": a, &"margin": 2, &"banked": {a: 5, b: 3}},
					{&"raid": 2, &"winner": &"", &"margin": 0, &"banked": {a: 4, b: 4}},
					{&"raid": 2, &"winner": b, &"margin": 1, &"banked": {a: 3, b: 4}},
					{&"raid": 3, &"winner": a, &"margin": 4, &"banked": {a: 6, b: 2}},
				]
				# PT14-6: sample lifts / rescues / busts so the family blocks are full.
				_results.capture_facts = {
					&"lifts": {a: {&"bedroom": 9, &"study": 7, &"kitchen": 2, &"yard": 1},
						b: {&"study": 8, &"bedroom": 6, &"elsewhere": 1}},
					&"rescues": {a: 3, b: 1}, &"busted": {a: 4, b: 6},
				}
				_results.show_for(world, level, true, a, _rosters(), _tally, _receipt_seed())
				var at: float = float(_argument("--capture-results-at=", "-1"))
				if at >= 0.0:
					_results.freeze_at(at)
				else:
					_results.skip()
		"end":
			# The end sequence (PT2-7) over a mid-match world, from this seat's
			# view: `--capture-end-view=win` (default) makes its family the winner,
			# `lose` the other one; the shot is `--capture-end-at=` s in (1.0).
			var own: SimEntity = world.get_entity(_local_actor()) if world != null else null
			if own != null and level != null:
				var losing: bool = _argument("--capture-end-view=", "win") == "lose"
				for team: TeamDef in level.teams:
					if (team.id == own.team) != losing:
						_end_forced = team.id
				_screen_hold = true
				# PT14-3: `--capture-end-eye=x,y,z --capture-end-look=x,y,z` (set frame).
				var eye: PackedFloat64Array = _argument("--capture-end-eye=", "").split_floats(",")
				var look: PackedFloat64Array = _argument("--capture-end-look=", "").split_floats(",")
				if eye.size() == 3 and look.size() == 3:
					EndSequence.capture_eye = Vector3(eye[0], eye[1], eye[2])
					EndSequence.capture_look = Vector3(look[0], look[1], look[2])
				await get_tree().create_timer(float(_argument("--capture-end-at=", "1.0"))).timeout
				return
	await get_tree().create_timer(0.5).timeout

## One shot per viewpoint, through the ordinary render path.
##
## The camera is added to the SAME SubViewport the chase camera lives in and
## made current, rather than rendering a private view: the whole point of a
## capture is what a player would see, and the failures worth catching live
## between a correct scene and the window (FrameCapture). A separate viewport
## would render past all of them.
func _capture_from(request: FrameCapture) -> void:
	var host: Viewport = _active_camera().get_viewport() if _active_camera() != null else null
	if host == null:
		push_error("frame capture: no viewport to place a camera in")
		return
	var eye: Camera3D = Camera3D.new()
	eye.near = ChaseCamera.NEAR_PLANE
	eye.far = ChaseCamera.FAR_PLANE
	host.add_child(eye)
	_capture_camera = eye
	eye.current = true

	for i: int in request.eyes.size():
		eye.global_position = request.eyes[i]
		var target: Vector3 = request.looks[i]
		var direction: Vector3 = target - eye.global_position
		if direction.length_squared() < 1.0:
			direction = Vector3(0.0, 0.0, -1.0)
		# look_at cannot resolve a straight-down gaze against a straight-up
		# reference, which is exactly what an overhead shot of a floor asks for.
		var up: Vector3 = Vector3.UP
		if absf(direction.normalized().dot(Vector3.UP)) > 0.999:
			up = Vector3.FORWARD
		eye.look_at(eye.global_position + direction, up)
		await get_tree().process_frame
		await _capture_frame(request.path_for(i))

	_capture_camera = null
	eye.queue_free()

## One shot per chase pose: a stand-in body at the feet position, the seat's own
## chase rig behind it, photographed through the ordinary seat camera.
##
## The stand-in is drawn, never simulated - the match goes on around it - and
## the rig stops following the seat's real body while the poses are taken.
func _capture_chase(request: FrameCapture) -> void:
	if _cameras.is_empty():
		push_error("frame capture: no chase camera to pose")
		return
	var chase: ChaseCamera = _cameras[0]
	var stand_in: Node3D = _stand_in(request.chase_member)
	add_child(stand_in)
	_shadow_extras.append(stand_in)
	_posing_chase = true
	for i: int in request.chase_feet.size():
		var feet: Vector3 = request.chase_feet[i]
		var yaw: float = FrameCapture.yaw_toward(feet, request.chase_facing[i])
		stand_in.position = feet
		# The body faces where the camera looks, as it does in play.
		stand_in.rotation = Vector3(0.0, yaw + PI, 0.0)
		# The minimap shows the stand-in as this seat's body (PT5-2 frames).
		_posing_feet = feet
		_posing_yaw = yaw + PI
		chase.reset()
		chase.follow(feet, 0.0)
		chase.pose(yaw, request.chase_pitch[i])
		# The spring arm settles in the physics step, and anything that reacts
		# to where the camera ended up reacts in the frame after that.
		for settle: int in 3:
			await get_tree().physics_frame
		# The same fade play applies to the seat's own body.
		_set_opacity(stand_in, chase.body_opacity())
		await get_tree().process_frame
		await get_tree().process_frame
		await _capture_frame(request.path_for(request.eyes.size() + i))
		print("  chase arm %.0f, body opacity %.2f" % [
			chase.world_position().distance_to(feet + Vector3(0.0, ChaseCamera.PIVOT_HEIGHT, 0.0)),
			chase.body_opacity()])
	_posing_chase = false
	stand_in.queue_free()

## Watches one live body (FrameCapture.follow, P2-3): a free camera beside it,
## re-placed every shot, `follow_count` shots `follow_every` seconds apart,
## shrunk into one contact sheet, four across. Prints what each cell shows (the
## clip its FigureAnimator was playing, and the state it was drawn from), so the
## sheet can be checked against the driver. The match plays on untouched.
func _capture_follow(request: FrameCapture) -> void:
	var parts: PackedStringArray = request.follow.split(":")
	var team: StringName = StringName(parts[0])
	var slot: int = int(parts[1]) if parts.size() > 1 else 0
	var target: int = SimEntity.NO_ENTITY
	if team == &"on":
		# on:<one-shot>: wait for the next throw / grab / seize / free and follow
		# whoever does it (bot matches drift between windowed runs, so a fixed
		# time catches a different moment each run).
		var what: StringName = StringName(parts[1]) if parts.size() > 1 else &"throw"
		# on:<one-shot>:me waits for YOUR body to fire it (with --pilot=carry).
		var only_mine: bool = parts.size() > 2 and parts[2] == "me"
		_anim_fired.clear()
		var waited: float = 0.0
		while waited < 300.0:
			if _anim_fired.has(what) and (not only_mine or _anim_fired[what] == _local_actor()):
				break
			await get_tree().process_frame
			waited += get_process_delta_time()
		target = _anim_fired.get(what, SimEntity.NO_ENTITY)
		if only_mine and target != _local_actor():
			target = SimEntity.NO_ENTITY
	for entity_id: int in world.sorted_entity_ids():
		var entity: SimEntity = world.entities[entity_id]
		if entity.is_actor() and entity.team == team and entity.slot == slot:
			target = entity_id
	var host: Viewport = _active_camera().get_viewport() if _active_camera() != null else null
	if target == SimEntity.NO_ENTITY or host == null:
		push_error("frame capture: nobody at %s to follow" % request.follow)
		return
	var eye: Camera3D = Camera3D.new()
	eye.near = ChaseCamera.NEAR_PLANE
	eye.far = ChaseCamera.FAR_PLANE
	eye.fov = 50.0
	host.add_child(eye)
	_capture_camera = eye
	eye.current = true
	var cells: Array[Image] = []
	const CELL: Vector2i = Vector2i(480, 270)
	# View "bundle" (P4-5): the camera watches the bundle the body carries, and
	# keeps watching it once let go, from a side fixed at the first shot.
	var bundle_id: int = SimEntity.NO_ENTITY
	var bundle_side: Vector3 = Vector3.ZERO
	for i: int in request.presses.size():
		if request.presses[i] == "LMB" or request.presses[i] == "RMB":
			_click_later(MOUSE_BUTTON_LEFT if request.presses[i] == "LMB" else MOUSE_BUTTON_RIGHT,
				request.press_at[i])
			continue
		_press_later(OS.find_keycode_from_string(request.presses[i]),
			request.press_at[i], request.press_hold[i])
	for shot: int in request.follow_count:
		if shot > 0:
			await get_tree().create_timer(request.follow_every).timeout
		var view: MeshInstance3D = _actor_views.get(target, null)
		if view == null:
			break
		var facing: float = _facings.get(target, 0.0)
		var ahead: Vector3 = Vector3(sin(facing), 0.0, cos(facing))
		var left: Vector3 = Vector3(ahead.z, 0.0, -ahead.x)
		var away: Vector3 = left
		var rise: float = 40.0
		match request.follow_view:
			"front":
				away = ahead
			"back":
				away = -ahead
				rise = 160.0
			"above":
				# Down into an open-topped space (the jail pen): 60 degrees up,
				# from the body's left, `distance` from its middle.
				away = left * 0.5
				rise = request.follow_distance * 0.87
		var middle: Vector3 = view.position
		if request.follow_view.begins_with("bundle"):
			var carrier: SimEntity = link.outcome_world().get_entity(target)
			if carrier != null and carrier.is_carrying():
				bundle_id = carrier.carrying_id
			elif bundle_id == SimEntity.NO_ENTITY and carrier != null:
				# Followed from a throw (on:throw): the bundle already flying
				# nearest the thrower.
				var nearest: float = INF
				for cash_id: int in link.outcome_world().sorted_entity_ids():
					var cash: SimEntity = link.outcome_world().entities[cash_id]
					if cash.is_carriable() and cash.in_flight \
							and cash.position.distance_to(carrier.position) < nearest:
						nearest = cash.position.distance_to(carrier.position)
						bundle_id = cash_id
			if bundle_side == Vector3.ZERO:
				# "bundle_r": from the body's right instead.
				bundle_side = -left if request.follow_view == "bundle_r" else left
			away = bundle_side
			rise = 60.0
			if _actor_views.has(bundle_id):
				middle = _actor_views[bundle_id].position
		eye.global_position = middle + away * request.follow_distance + Vector3(0.0, rise, 0.0)
		eye.look_at(middle, Vector3.UP)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		image.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		cells.append(image)
		var truth: SimEntity = link.outcome_world().get_entity(target)
		var animator: FigureAnimator = _animators.get(target, null)
		print("  cell %d  t=%.1f  clip=%s%s%s%s  motion=%d grounded=%s stance=%d speed=%.0f vy=%.0f carrying=%s captured=%s" % [
			shot + 1, world.tick * SimWorld.SECONDS_PER_TICK,
			animator.clip if animator != null else &"(none)",
			" +arms" if animator != null and bool(animator.tree.get(&"parameters/action/active")) else "",
			" dip=%.1f" % animator.settle_dip() if animator != null and animator.settle_dip() > 0.0 else "",
			" hop=%.0f" % animator.hop_lift() if animator != null and animator.hop_lift() > 0.0 else "",
			truth.motion_state, truth.is_grounded, truth.stance,
			Vector2(truth.velocity.x, truth.velocity.z).length(), truth.velocity.y,
			truth.is_carrying(), truth.is_captured])
		if bundle_id != SimEntity.NO_ENTITY:
			var cash: SimEntity = link.outcome_world().get_entity(bundle_id)
			var drawn_base: Vector3 = _bundle_base.get(bundle_id, Vector3.INF)
			if cash != null:
				print("        bundle %d sim=(%.1f,%.1f,%.1f) in_flight=%s held=%s drawn_base=%s" % [
					bundle_id, cash.position.x, cash.position.y, cash.position.z, cash.in_flight,
					cash.is_held(), "-" if drawn_base == Vector3.INF else "(%.1f,%.1f,%.1f)" % [
						drawn_base.x, drawn_base.y, drawn_base.z]])
	_capture_camera = null
	eye.queue_free()
	if target == _local_actor():
		# Your own body: one more frame, through the seat's own chase camera
		# (what the player sees at the end of the sheet), as <path>_chase.png.
		await get_tree().process_frame
		await _capture_frame("%s_chase.png" % request.path.get_basename())
	if cells.is_empty():
		return
	var across: int = 4
	var down: int = ceili(float(cells.size()) / across)
	var sheet: Image = Image.create(CELL.x * across, CELL.y * down, false, cells[0].get_format())
	for i: int in cells.size():
		sheet.blit_rect(cells[i], Rect2i(Vector2i.ZERO, CELL),
			Vector2i((i % across) * CELL.x, (i / across) * CELL.y))
	var to_path: String = "%s_sheet.png" % request.path.get_basename()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to_path.get_base_dir()))
	if sheet.save_png(to_path) == OK:
		print("frame capture: %s" % ProjectSettings.globalize_path(to_path))

## Presses `key` after `at` seconds and lets go `hold` seconds later (at least a
## frame), through Input like the other injected captures. Not awaited: a follow
## keeps shooting while it runs.
func _press_later(key: Key, at: float, hold: float) -> void:
	if key == KEY_NONE:
		push_error("frame capture: unknown key for --capture-press")
		return
	if at > 0.0:
		await get_tree().create_timer(at).timeout
	var down: InputEventKey = InputEventKey.new()
	down.keycode = key
	down.physical_keycode = key
	down.pressed = true
	Input.parse_input_event(down)
	if hold > 0.0:
		await get_tree().create_timer(hold).timeout
	else:
		await get_tree().process_frame
		await get_tree().process_frame
	var up: InputEventKey = down.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)

## Clicks `button` after `at` seconds (`--capture-press=RMB@1.5`: throw, LMB:
## grab / drop), held three frames like the pilot's click.
func _click_later(button: MouseButton, at: float) -> void:
	if at > 0.0:
		await get_tree().create_timer(at).timeout
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		for frame: int in 3:
			await get_tree().process_frame

## A team_a body for chase shots: the model when it has been built, else the
## capsule the game falls back to. Origin at the feet either way. `member_id`
## (capture only, PT9-5) draws it as that theme member instead of slot 0's.
func _stand_in(member_id: String = "") -> Node3D:
	var root: Node3D = Node3D.new()
	var who: FamilyMember = ArtTheme.current().member(StringName(member_id)) if member_id != "" else null
	var art: Node3D = _figure_instance(&"team_a", null, 0, who)
	if art != null:
		root.add_child(art)
		return root
	var look: StandardMaterial3D = ArtTheme.current().figure_material(&"team_a")
	var body: MeshInstance3D = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = level.tuning.actor_radius
	capsule.height = ACTOR_HEIGHT
	body.mesh = capsule
	body.position = Vector3(0.0, ACTOR_HEIGHT * 0.5, 0.0)
	body.material_override = look
	root.add_child(body)
	return root

## True while chase shots are being posed: the rig is parked on the stand-in.
var _posing_chase: bool = false
var _posing_feet: Vector3 = Vector3.ZERO
var _posing_yaw: float = 0.0

func _capture_frame(to_path: String) -> void:
	# The texture only holds a finished frame after the draw, not after the
	# _process that queued it.
	await RenderingServer.frame_post_draw
	var written: String = FrameCapture.save(get_viewport(), to_path)
	if written == "":
		return
	print("frame capture: %s" % written)
	print("  %s" % FrameCapture.describe(_active_camera(), _actor_views.size()))
	if _capture_stats:
		# Read now: the counters describe the frame just saved, and the timing
		# below draws more frames over them.
		var seat: Viewport = _active_camera().get_viewport() if _active_camera() != null else null
		var stats: Dictionary = RenderStats.counters(seat)
		if _capture_timing > 0:
			stats.merge(await RenderStats.time_frames(get_tree(), seat, _capture_timing))
		print(RenderStats.line(to_path.get_file().get_basename(), stats))
		if OS.get_cmdline_user_args().has("--capture-breakdown"):
			print(RenderStats.breakdown(self, _active_camera()))

## `--capture-stats` / `--capture-timing=N` (FrameCapture): print what the
## renderer did for each command-line shot. Off for F12 and the pilot.
var _capture_stats: bool = false
var _capture_timing: int = 0
## The camera a capture is actually looking through - the placed one while a
## viewpoint shot is being taken, otherwise the first seat's chase camera.
var _capture_camera: Camera3D = null

func _active_camera() -> Camera3D:
	if _capture_camera != null:
		return _capture_camera
	return _cameras[0].camera if not _cameras.is_empty() else null

# ---- setup ----

## Behind the main menu (PT2-6): the two houses, drawn only (no world, no bots),
## seen from a camera circling the lot once every MENU_ORBIT_SECONDS. Built the
## first time the menu opens; after a match the match's own geometry is reused.
const MENU_ORBIT_SECONDS: float = 90.0
const MENU_ORBIT_RADIUS: float = 6200.0
const MENU_ORBIT_HEIGHT: float = 2900.0
const MENU_ORBIT_LOOK_HEIGHT: float = 200.0
var _menu_camera: Camera3D = null
var _menu_orbit: float = 0.35
## PT6-14: the families on the lawns, clouds and a car behind the title screen;
## while it stands, it places the menu camera.
var _menu_backdrop: MenuBackdrop = null

func _show_menu_backdrop(on: bool) -> void:
	_set_menu_haze(on)
	if not on:
		if _menu_camera != null:
			_menu_camera.queue_free()
			_menu_camera = null
		if _menu_backdrop != null:
			_menu_backdrop.queue_free()
			_menu_backdrop = null
		return
	if level == null:
		level = GreyBoxLevel.new(GreyBoxLevel.SafeVariant.B, GreyBoxLevel.LEVEL_PATH, _team_size)
		if not level.is_loaded():
			level = null
			return
		_build_geometry()
	# The last match's seat views would cover the root viewport, and keep rendering.
	if _seats != null:
		_seats.visible = false
		for view: Node in _seats.find_children("*", "SubViewport", true, false):
			(view as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _menu_camera == null:
		_menu_camera = Camera3D.new()
		_menu_camera.near = ChaseCamera.NEAR_PLANE
		_menu_camera.far = ChaseCamera.FAR_PLANE
		_menu_camera.fov = 50.0
		add_child(_menu_camera)
	_menu_camera.current = true
	if _menu_backdrop == null:
		_menu_backdrop = MenuBackdrop.new()
		add_child(_menu_backdrop)
		_menu_backdrop.build(level, _figure_instance)
	_set_menu_haze(true)
	_orbit_menu_camera(0.0)

## PT4-7 / PT8-2: crisp houses and the warm low sun behind the menu, the
## theme's neutral daylight and haze everywhere else (WorldBackdrop.apply_mood).
func _set_menu_haze(on: bool) -> void:
	for node: Node in get_children():
		if node is WorldEnvironment:
			WorldBackdrop.apply_mood(node as WorldEnvironment, ChaseCamera.FAR_PLANE, ArtTheme.current(),
				WorldBackdrop.Mood.MENU if on else WorldBackdrop.Mood.MATCH)

func _orbit_menu_camera(delta: float) -> void:
	if _menu_camera == null or level == null:
		return
	if _menu_backdrop != null:
		_menu_backdrop.aim(_menu_camera, delta)
		return
	_menu_orbit =fmod(_menu_orbit + delta * TAU / MENU_ORBIT_SECONDS, TAU)
	var middle: Vector3 = level.collision.bounds.get_center()
	middle.y = MENU_ORBIT_LOOK_HEIGHT
	_menu_camera.global_position = middle + Vector3(
		sin(_menu_orbit) * MENU_ORBIT_RADIUS, MENU_ORBIT_HEIGHT, -cos(_menu_orbit) * MENU_ORBIT_RADIUS)
	_menu_camera.look_at(middle, Vector3.UP)

func _start(variant: GreyBoxLevel.SafeVariant) -> void:
	_show_menu_backdrop(false)
	_guide.begin()
	level = GreyBoxLevel.new(variant, GreyBoxLevel.LEVEL_PATH, _team_size)
	if not level.is_loaded():
		_banner.text = "NO BAKED LEVEL\nrun tools/build_house.gd then tools/bake_blockout.gd"
		return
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
		level.bot_profile = GreyBoxLevel.load_bot_profile(level.bot_difficulty)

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
				_return_to_join(link.failure)
			else:
				_return_to_menu("Could not start: %s" % link.failure)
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
	_rebuild_views()
	_previous = _snapshot()
	_accumulator = 0.0

	# Only the authority starts a match, and only the authority fills it with
	# bots. A guest is told that both happened, like everything else.
	if link.role != MatchLink.Role.GUEST:
		if _dedicated:
			print("DEDICATED HOST code=%s" % link.session_code())
		elif not _lobby_wait:
			_begin_match()

## Fills empty seats (when bots are on) and starts the match.
func _begin_match() -> void:
	# Random members are drawn now (PT4-3); this machine's body may have moved.
	link.start_from_lobby()
	_follow_seat()
	if link.lobby.bots_enabled:
		link.lobby.note_fill(
			link.crew.fill_lobby(world, _seated_actors(), world.actor_ids().size()),
			link.crew.declined_reason
		)
	# PT14-1: the start (with this match's seed) goes out with the next tick,
	# through link.advance like every other command, so a seated guest steps it on
	# the same tick. Stepped here on the host world directly, it never reached the
	# guests' tick stream: they stayed in the lobby, a tick behind, until the next
	# keyframe (up to 2 s).
	_start_asked = true

func _lobby_start(bots: bool) -> void:
	if link == null or not _lobby_wait:
		return
	_lobby_wait = false
	_lobby.close()
	_bots_enabled = bots
	link.lobby.bots_enabled = bots
	_capture_mouse(not _split_screen)
	_begin_match()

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
	if _invite_lobby() != "":
		return MatchLink.Role.GUEST
	return MatchLink.Role.LOCAL

## Steam starts the game with `+connect_lobby <id>` from an invite (not after `--`).
func _invite_lobby() -> String:
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	return SteamTransport.lobby_from_args(args)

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
	_orbit_menu_camera(delta)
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
	if link.rejoin_team_size > 0:
		_rejoin_at(link.rejoin_team_size)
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
		if _from_menu and link.role == MatchLink.Role.GUEST and (link.actor_id == SimEntity.NO_ENTITY
				or link.failure == MatchLink.KICKED or link.failure.begins_with(MatchLink.WRONG_VERSION)):
			_return_to_join(link.failure)
			return
		# PA-3: the host left (lobby or match): everyone back to the title, which
		# says so, rather than a frozen last frame.
		if _from_menu and link.role == MatchLink.Role.GUEST and link.failure == MatchLink.HOST_LEFT:
			_return_to_menu(MainMenu.join_problem(link.failure))
			return
		_banner.text = "NETWORK   %s\n[F10] back to the menu" % link.failure
		return
	_follow_seat()
	_guest_lobby()
	_lobby_members()
	_record_confirmed()
	if _dedicated:
		_dedicated_tick(delta)

	for player: LocalPlayerInput in players:
		player.poll(delta)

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
	_draw_paths()
	stamp = FrameLog.now()
	_render(_accumulator / SimWorld.SECONDS_PER_TICK, delta)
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
	_end_after_tick(delta)
	_update_end_sequence(delta)
	_track_cameras(delta)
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
	_update_hud()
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

## PT13-6: the 2D layer's scale for this window (PlayerSettings.ui_scale / ui_fit),
## again on every resize or fullscreen switch; the 3D render scale follows the fit.
func _apply_ui_scale() -> void:
	var window: Window = get_window()
	var screen: float = PlayerSettings.ui_scale(OS.get_cmdline_user_args(), DisplayServer.screen_get_scale())
	var fit: float = PlayerSettings.ui_fit(Vector2(window.size), screen)
	window.content_scale_factor = screen * fit
	if not is_equal_approx(PlayerSettings.render_fit, fit):
		PlayerSettings.render_fit = fit
		PlayerSettings.current().apply_render_scale()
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
		await _capture_frame(path)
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

	var key: String = "%d/%d" % [truth.round_number, size]
	if key != _lineup_key:
		_clear_lineup_cast()
		_lineup_key = key
		for team: TeamDef in level.teams:
			for slot: int in size:
				_cast_lineup_figure(team.id, slot,
					_lineup_foot(stand[team.id], along[team.id], slot, size, spacing), facing[team.id])

	# The rows as labelled: role and who plays it (PT7-4: no title line).
	var rows: Dictionary[StringName, Dictionary] = {}
	for team: TeamDef in level.teams:
		var team_id: StringName = team.id
		var ids: Array[StringName] = []
		for slot: int in size:
			var member: FamilyMember = theme.member_for(team_id, slot, false)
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
	for cast: Dictionary in _lineup_cast:
		var progress: float = FamilyLineup.gesture_progress(int(cast["slot"]),
			into_shot.get(cast["team"], -1.0))
		FamilyLineup.pose_gesture(cast["rig"], cast["group"], progress, cast["facing"])
	_take_lineup_shots(elapsed)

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
	var holder: Node3D = _figure_instance(team, null, slot)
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
	var member: FamilyMember = ArtTheme.current().member_for(team, slot, false)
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

## Who plays a body in the lineup (PT5-1): "<Role> - <name>", with " (you)" for
## this machine's player and "Bot" for a bot. The name is the lobby state's (the
## host's copy on a guest), else this player's own typed name, else "Player".
func _lineup_player(role: String, entity: SimEntity, mine: int) -> String:
	var shown: String = FamilyLineup.seat_name(link.lobby_view(), entity.team, entity.slot)
	if shown == "" and entity.id == mine:
		shown = PlayerSettings.current().shown_name()
	return FamilyLineup.player_text(role, shown, entity.id == mine, entity.is_bot and entity.id != mine)

## Every member of `team_id` and who plays them (PT5-1), "Dad - Sam (you)", from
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

## `_roster_of` for both families, team id -> lines (the results card).
func _rosters() -> Dictionary:
	var out: Dictionary = {}
	if level != null:
		for team: TeamDef in level.teams:
			out[team.id] = _roster_of(team.id)
	return out

## The match end sequence (PT6-11, EndSequence): when the confirmed world first
## shows MATCH_END with a winner, the losers sit with their belongings on the
## kerb outside their own (SOLD) house, then the winners lounge in luxury by the
## pool in their back yard (EndSet), under captions
## from end_captions.cfg; the results panel opens when it ends or is skipped.
## A drawn match, a dedicated host, the debug split and joining a match that had
## already ended go straight to the results. Drawn only: the sim is untouched.
## Where the winners' set stands: in their BACK yard (the front lawn is only 350
## deep, the street railings right behind it), from the middle of its spawn row
## (house-local (675, -150)): END_YARD_SIDE along the row toward the house's
## east end and END_YARD_BACK behind the house, i.e. house-local (1650, 2600),
## 510 off the back wall and clear of the back stair and the yard props.
const END_YARD_SIDE: float = 975.0
const END_YARD_BACK: float = 2750.0
## PT10-11: the losers' kerb set (see `_end_frame`): along the street from the
## spawn row's middle, and out from the railings onto the pavement (220 wide,
## its kerb at 206 .. 220: EndSet.SQUALOR_KERB is measured from here).
const END_KERB_SIDE: float = 1230.0
const END_KERB_OUT: float = 140.0
## Sunglasses: eye level above the head bone, and the band (height, either side
## of the midline) searched for the front of the face, as shares of the body's
## rest height; the head's width for the glasses' size. REVIEW by eye.
const END_EYE_SHARE: float = 0.055
const END_EYE_BAND: float = 0.012
const END_MIDLINE_SHARE: float = 0.025
const END_HEAD_SHARE: float = 0.085

## `--end-after=S` (PT13-1, debug): S seconds into play the end sequence starts as
## if this seat's family had won the feud (as the "end" capture does), and the
## game quits once it has finished. A whole lineup-to-ending run whose console
## log can be read, with no frame saved. Never in a normal run.
var _end_after: float = -2.0
var _end_after_clock: float = 0.0

func _end_after_tick(delta: float) -> void:
	if _end_after == -2.0:
		_end_after = float(_argument("--end-after=", "-1"))
	if _end_after < 0.0 or level == null:
		return
	if _end_forced != &"":
		if _end_done:
			print("END_AFTER: the ending finished, quitting")
			_end_after = -1.0
			get_tree().quit()
		return
	if not link.is_ready() or link.outcome_world().match_phase != SimWorld.MatchPhase.PLAYING:
		return
	_end_after_clock += delta
	var own: SimEntity = link.outcome_world().get_entity(_local_actor())
	if _end_after_clock >= _end_after and own != null:
		_end_forced = own.team
		print("END_AFTER: %.1f s into play, the ending starts (%s win)" % [_end_after_clock, own.team])

func _update_end_sequence(delta: float) -> void:
	var truth: SimWorld = link.outcome_world()
	var over: bool = link.is_ready() and truth.match_phase == SimWorld.MatchPhase.MATCH_END
	if not over and _end_forced == &"":
		if link.is_ready():
			_end_saw_play = true
		_end_done = false
		_stop_end_sequence()
		return
	if _end.running:
		# A skip (Space, `_end.finished` already set) plays nothing more.
		var skipped: bool = _end.finished
		var before: float = _end.elapsed
		_end.advance(delta)
		if not skipped:
			_play_end_jingle(EndSequence.jingle_between(before, _end.elapsed))
		_animate_end_cast()
		if _end.finished:
			print("END_SEQUENCE done after %.1f s; results" % _end.elapsed)
			_stop_end_sequence()
			_end_done = true
		return
	if _end_done:
		return
	var winner: StringName = _end_forced if _end_forced != &"" else truth.match_winner
	var own: SimEntity = truth.get_entity(_local_actor())
	var wanted: bool = winner != &"" and own != null and not _dedicated and not _split_screen \
		and players.size() == 1 and not _cameras.is_empty() and level != null \
		and (_end_saw_play or _end_forced != &"")
	if not wanted:
		_end_done = true
		# Joining a match that had already ended stays silent, as it always did.
		if _end_forced == &"" and _end_saw_play:
			audio.match_end_jingle(winner, own.team if own != null else &"")
		return
	_start_end_sequence(winner, own.team)

func _start_end_sequence(winner: StringName, own_team: StringName) -> void:
	_stop_end_sequence()
	var size: int = level.mode.team_size
	var won: TeamDef = null
	var lost: TeamDef = null
	for team: TeamDef in level.teams:
		if team.id == winner:
			won = team
		else:
			lost = team
	if won == null or lost == null:
		_end_done = true
		return
	var bundle: Mesh = _end_bundle_mesh()
	# Shot 0 the losers' squalor, shot 1 the winners' luxury.
	var shots: Array[Dictionary] = []
	var families: Array[TeamDef] = [lost, won]
	for shot: int in families.size():
		var team: TeamDef = families[shot]
		var kind: EndSet.Kind = EndSet.Kind.SQUALOR if shot == 0 else EndSet.Kind.LUXURY
		var frame: Dictionary = _end_frame(team, kind)
		var made: EndSet = EndSet.build(kind, frame["centre"], frame["out"], bundle, null,
			UiTheme.display_font(), Words.say(&"end_sold", "SOLD"), mini(size, 4))
		add_child(made)
		_end_sets.append(made)
		shots.append({"centre": frame["centre"], "out": frame["out"],
			"side": (frame["out"] as Vector3).cross(Vector3.UP)})
		for slot: int in size:
			_cast_end_figure(team.id, slot, made.spots[slot % made.spots.size()], made, shot, bundle)
	for view: MeshInstance3D in _actor_views.values():
		view.visible = false

	# The captions, by the feud's bundle margin (PT12-1: the receipt's TOTALs; the
	# raid margin if the tally saw no raid), drawn from the host's lineup seed.
	var truth: SimWorld = link.outcome_world()
	var raid_margin: int = maxi(truth.round_wins_for(winner) - truth.round_wins_for(lost.id), 0)
	var close: Dictionary = EndSequence.feud_margin(EndSequence.captions(), _tally.raids(), winner,
		lost.id, raid_margin)
	var margin: int = int(close[&"margin"])
	var picked: Dictionary = EndSequence.pick_captions(EndSequence.captions(), margin,
		link.lineup_seed(), FamilyNames.name_of(winner), FamilyNames.name_of(lost.id),
		int(close[&"close_at_most"]))
	var theme: ArtTheme = ArtTheme.current()
	# PT5-1: the winners by name, under their shot.
	var players: String = "   ".join(PackedStringArray(_roster_of(winner)))
	_end.begin(_cameras[0].rig.get_parent(), shots, winner == own_team, picked[&"win"],
		picked[&"loss"], theme.family_colour(winner), theme.family_colour(lost.id), players)
	_animate_end_cast()
	print("END_SEQUENCE start: %s, margin %d, %d figures, captions %s / %s" % [winner, margin,
		_end_cast.size(), picked[&"win_group"], picked[&"loss_group"]])
	if _pause.is_open():
		_set_paused(false)
	# PT13-2: the jingles follow the scene (`EndSequence.jingle_between`), so every
	# viewer hears the losers' jingle now and the winners' one at the cut.
	_play_end_jingle(EndSequence.jingle_between(-1.0, _end.elapsed))

func _play_end_jingle(event: StringName) -> void:
	if event != &"":
		audio.play_flat(event)

## The receipt's seed (PT14-6): the match seed (the host's, which a guest has from
## the lobby state), or the lineup's title seed while there is none.
func _receipt_seed() -> int:
	if link == null:
		return 0
	var played: int = link.shown_seed()
	return played if played != 0 else link.lineup_seed()

## Where a family's end set goes: {centre (feet), out (toward the camera)}, from
## all four spawn markers so the set sits the same at any team size.
## LUXURY: in the back yard, `out` from the house's back wall into it.
## SQUALOR (PT10-11): on the pavement outside the family's own front railings,
## END_KERB_SIDE along the street from the spawn row's middle (clear of the
## parked near-kerb car and the gate path, between the street's mailbox and
## hydrant), END_KERB_OUT out from the railings' line, at the pavement's top;
## `out` from the lot to the road.
func _end_frame(team: TeamDef, kind: EndSet.Kind = EndSet.Kind.LUXURY) -> Dictionary:
	var feet: Array[Vector3] = []
	for slot: int in 4:
		feet.append(team.spawn_point_for_slot(slot) - Vector3(0.0, level.tuning.actor_radius, 0.0))
	var indoors: Vector3 = Vector3.ZERO
	for point: Vector3 in team.cash_points:
		indoors += point
	if not team.cash_points.is_empty():
		indoors /= float(team.cash_points.size())
	var framed: Array[Vector3] = FamilyLineup.frame(feet, indoors, 0.0)
	var front: Vector3 = framed[1]
	var side: Vector3 = front.cross(Vector3.UP).normalized()
	if kind == EndSet.Kind.SQUALOR:
		# How far the spawn row's middle is from the lot's edge in front of it.
		var bounds: AABB = level.collision.bounds
		var row: Vector3 = framed[0]
		var to_edge: float = 0.0
		if absf(front.z) >= absf(front.x):
			to_edge = row.z - bounds.position.z if front.z < 0.0 else bounds.end.z - row.z
		else:
			to_edge = row.x - bounds.position.x if front.x < 0.0 else bounds.end.x - row.x
		return {"centre": row + side * END_KERB_SIDE + front * (to_edge + END_KERB_OUT)
			+ Vector3.UP * ExteriorBuilder.PAVEMENT_RISE, "out": front}
	return {"centre": framed[0] + side * END_YARD_SIDE - front * END_YARD_BACK, "out": -front}

## The cash bundle as one mesh (its parts' transforms and dressed materials baked
## in) for the end sets' piles and rain; null without the model.
func _end_bundle_mesh() -> Mesh:
	if _cash_model() == null:
		return null
	var prop: Node3D = _cash_model().instantiate() as Node3D
	ArtTheme.current().dress(prop, ArtTheme.current().cash)
	var baked: ArrayMesh = ArrayMesh.new()
	for found: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = found as MeshInstance3D
		if part.mesh == null:
			continue
		var at: Transform3D = Transform3D.IDENTITY
		var walk: Node = part
		while walk != null and walk != prop:
			if walk is Node3D:
				at = (walk as Node3D).transform * at
			walk = walk.get_parent()
		for surface: int in part.mesh.get_surface_count():
			var tool: SurfaceTool = SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tool.append_from(part.mesh, surface, at)
			tool.commit(baked)
			baked.surface_set_material(baked.get_surface_count() - 1, part.get_active_material(surface))
	prop.free()
	return baked if baked.get_surface_count() > 0 else null

## One drawn-only figure for the end sequence at `spot` of `made` (EndSet: where,
## which way, what role), playing its role's clip; a seat fitted under it if it
## sits, sunglasses on every winner (shot 1), and what its role holds (PT13-5:
## the dad's noodle cup, the mom's stack, the cannon, the toasting stick, the
## son's next skim). A moving role is placed at its pose for the scene's start.
func _cast_end_figure(team: StringName, slot: int, spot: Dictionary, made: EndSet, shot: int,
		bundle: Mesh = null) -> void:
	var holder: Node3D = _figure_instance(team, null, slot)
	if holder == null:
		return
	var face: Vector3 = spot["face"]
	var heading: float = atan2(face.x, face.z)
	holder.position = spot["at"]
	holder.rotation = Vector3(0.0, heading, 0.0)
	add_child(holder)
	var height: float = float(holder.get_meta(&"drawn_height", ACTOR_HEIGHT))
	holder.set_meta(&"shadow_radius", ArtTheme.current().contact_shadow_radius * height / ACTOR_HEIGHT)
	_shadow_extras.append(holder)
	var art: Node3D = holder.get_child(0) as Node3D
	var role: StringName = spot["role"]
	var start: Dictionary = EndSet.clip_at(role, 0.0, height)
	var clip: StringName = start["clip"]
	if EndSet.moves(role):
		holder.global_transform = made.global_transform * EndSet.pose_at(role, 0.0, height)
		heading = holder.rotation.y
	var player: AnimationPlayer = FigureAnimation.attach(art)
	if player != null:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.play(clip if player.has_animation(clip) else &"idle")
		player.seek(0.0, true)
	var found: Array[Node] = art.find_children("*", "Skeleton3D", true, false)
	var skeleton: Skeleton3D = found[0] as Skeleton3D if not found.is_empty() else null
	var cast: Dictionary = {"holder": holder, "art": art, "player": player, "role": role,
		"shot": shot, "heading": heading, "skeleton": skeleton, "set": made, "height": height,
		"bundle": null, "extras": [] as Array[Dictionary]}
	_end_cast.append(cast)
	if role == &"money_angel":
		# He ends lying on the pile: a shadow on the lawn would float off him.
		_shadow_extras.erase(holder)
	# The role's prop around it (seat box, armchair, tub), fitted to where this
	# body's hips and knees are when it sits; no contact shadow once it is raised.
	# PT11-4: a sitting role is measured in the `sit` clip, then plays its own.
	var sit: Dictionary = {}
	if EndSet.sits(role) and player != null and skeleton != null and player.has_animation(&"sit"):
		sit = _end_sit_measure(holder, player, skeleton)
		player.play(clip if player.has_animation(clip) else &"sit")
		player.seek(0.0, true)
	var placed: Transform3D = made.dress_role(role, holder.global_transform, height, sit)
	if placed != holder.global_transform:
		holder.global_transform = placed
		_shadow_extras.erase(holder)
	if skeleton == null:
		return
	if shot == 1:
		_end_attach_glasses(cast)
	var palm: Callable = func(side: String) -> Vector3:
		# The middle of a palm (between the wrist and the knuckles), world.
		var wrist: int = skeleton.find_bone("hand_" + side)
		var knuckle: int = skeleton.find_bone("middle_01_" + side)
		if wrist < 0 or knuckle < 0:
			return Vector3.INF
		return skeleton.global_transform * ((skeleton.get_bone_global_pose(wrist).origin
			+ skeleton.get_bone_global_pose(knuckle).origin) * 0.5)
	var to_world: Transform3D = made.global_transform
	match role:
		&"noodle_sob":
			# The cup on the left palm, upright (the clip's sob holds it in the
			# lap, its slurp lifts it to the mouth).
			var at: Vector3 = palm.call("l")
			if at != Vector3.INF:
				_end_attach_at(cast, EndSet.noodle_cup(), &"hand_l",
					Transform3D(Basis(Vector3.UP, heading), at + Vector3.UP * 1.5))
		&"victory_laps":
			# Two bundles on the left palm, the stack she feeds from.
			var at: Vector3 = palm.call("l")
			if at != Vector3.INF:
				_end_attach_at(cast, EndSet.cash_stack(bundle, 2), &"hand_l",
					Transform3D(Basis(Vector3.UP, heading + PI * 0.5), at + Vector3.UP * 2.0))
		&"skim":
			# The next bundle in the right hand, until it leaves it.
			var at: Vector3 = palm.call("r")
			if at != Vector3.INF:
				_end_attach_at(cast, EndSet.cash_stack(bundle, 1), &"hand_r",
					Transform3D(Basis(Vector3.UP, heading), at + Vector3.DOWN * 4.0))
				(cast["extras"] as Array[Dictionary]).back()["skim"] = true
		&"cash_cannon":
			# The tube from the right hand to the muzzle the bundles leave from
			# (EndSet.CANNON_MUZZLE, the flyers' start), riding the right hand.
			var at: Vector3 = palm.call("r")
			var pose: Transform3D = to_world * EndSet.pose_at(role, 0.0, height)
			var share: Vector3 = EndSet.CANNON_MUZZLE
			var muzzle: Vector3 = pose.origin - pose.basis.x * share.x * height + Vector3.UP * share.y * height \
				+ pose.basis.z * share.z * height
			if at != Vector3.INF and at.distance_to(muzzle) > 20.0:
				var back: Vector3 = at - (muzzle - at).normalized() * 12.0
				_end_attach_at(cast, EndSet.cash_cannon(back.distance_to(muzzle)), &"hand_r",
					Transform3D(Basis.looking_at(back - muzzle, Vector3.UP), back))
		&"toast_noodle":
			# The stick from the right hand to just over the bin's flames.
			var at: Vector3 = palm.call("r")
			var fire: Vector3 = to_world * (EndSet.fire_point() + Vector3.UP * 6.0)
			if at != Vector3.INF and at.distance_to(fire) > 20.0:
				_end_attach_at(cast, EndSet.noodle_stick(minf(at.distance_to(fire), 110.0)), &"hand_r",
					Transform3D(Basis.looking_at(at - fire, Vector3.UP), at))

## A cast figure in the `sit` clip, measured in its holder's space (PT7-5, for
## EndSet.dress_role): {hip, knee (the middles of the two thigh / calf joints),
## lift (how far the clip sinks the balls of the feet below the standing pose,
## so the figure is raised that much)}. Leaves the player on `sit` at 0.
func _end_sit_measure(holder: Node3D, player: AnimationPlayer, skeleton: Skeleton3D) -> Dictionary:
	var to_holder: Transform3D = holder.global_transform.affine_inverse() * skeleton.global_transform
	var joint: Callable = func(left: String, right: String) -> Vector3:
		return (to_holder * skeleton.get_bone_global_pose(skeleton.find_bone(left)).origin
			+ to_holder * skeleton.get_bone_global_pose(skeleton.find_bone(right)).origin) * 0.5
	if skeleton.find_bone("thigh_l") < 0 or skeleton.find_bone("calf_l") < 0 or skeleton.find_bone("ball_l") < 0:
		return {}
	player.play(&"idle")
	player.seek(0.0, true)
	var standing: float = (joint.call("ball_l", "ball_r") as Vector3).y
	player.play(&"sit")
	player.seek(0.0, true)
	var sat: Vector3 = joint.call("ball_l", "ball_r")
	return {"hip": joint.call("thigh_l", "thigh_r"), "knee": joint.call("calf_l", "calf_r"),
		"lift": maxf(standing - sat.y, 0.0)}

## Sunglasses on a cast figure's face: the front of the face at eye level is
## found in the body's rest mesh (the nearest-the-front vertex in a band at eye
## height near the midline), and the glasses ride the head bone from there.
func _end_attach_glasses(cast: Dictionary) -> void:
	var skeleton: Skeleton3D = cast["skeleton"]
	var head: int = skeleton.find_bone("Head")
	var meshes: Array[Node] = (cast["art"] as Node3D).find_children("*", "MeshInstance3D", true, false)
	if head < 0 or meshes.is_empty():
		return
	var body: MeshInstance3D = meshes[0] as MeshInstance3D
	if body.mesh == null:
		return
	var to_skeleton: Transform3D = skeleton.global_transform.affine_inverse() * body.global_transform
	var rest: Transform3D = skeleton.get_bone_global_rest(head)
	var tall: float = body.mesh.get_aabb().size.y
	var forward: Vector3 = skeleton.global_transform.basis.inverse() \
		* (cast["holder"] as Node3D).global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var lateral: Vector3 = Vector3.UP.cross(forward)
	var eye: float = rest.origin.y + tall * END_EYE_SHARE
	var front: float = -INF
	for surface: int in body.mesh.get_surface_count():
		var points: PackedVector3Array = body.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for point: Vector3 in points:
			var at: Vector3 = to_skeleton * point - rest.origin
			if absf(at.y + rest.origin.y - eye) > tall * END_EYE_BAND \
					or absf(at.dot(lateral)) > tall * END_MIDLINE_SHARE:
				continue
			front = maxf(front, at.dot(forward))
	if front == -INF:
		front = tall * 0.05
	var placed: Vector3 = Vector3(rest.origin.x, eye, rest.origin.z) + forward * front
	var rel: Transform3D = rest.affine_inverse() * Transform3D(Basis(lateral, Vector3.UP, forward), placed)
	var glasses: Node3D = EndSet.sunglasses(tall * END_HEAD_SHARE)
	add_child(glasses)
	(cast["extras"] as Array[Dictionary]).append({"node": glasses, "bone": head, "rel": rel})

## `prop` held by bone `bone_name` of a cast figure: at `want` (world) as the
## figure stands now, then riding the bone.
func _end_attach_at(cast: Dictionary, prop: Node3D, bone_name: StringName, want: Transform3D) -> void:
	var skeleton: Skeleton3D = cast["skeleton"]
	var bone: int = skeleton.find_bone(bone_name)
	if bone < 0:
		prop.free()
		return
	var held: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	add_child(prop)
	prop.global_transform = want
	(cast["extras"] as Array[Dictionary]).append({"node": prop, "bone": bone,
		"rel": held.affine_inverse() * want})

## One frame of the cast and sets: the shot on screen plays its clips (by the
## scene's clock, `EndSet.clip_at`), the moving bodies go where `EndSet.pose_at`
## puts them (PT13-5), props ride their bones, the fire flickers, the car and the
## board move and the cash flies.
func _animate_end_cast() -> void:
	var t: float = _end.elapsed
	var shot: int = EndSequence.shot_at(t)
	if shot < _end_sets.size():
		_end_sets[shot].advance(t)
	var local: float = t if shot == 0 else t - EndSequence.SPLIT
	for cast: Dictionary in _end_cast:
		if int(cast["shot"]) != shot:
			continue
		var role: StringName = cast["role"]
		var height: float = cast["height"]
		var holder: Node3D = cast["holder"]
		if EndSet.moves(role):
			holder.global_transform = (cast["set"] as EndSet).global_transform * EndSet.pose_at(role, local, height)
		var player: AnimationPlayer = cast["player"]
		if player != null:
			var now: Dictionary = EndSet.clip_at(role, local, height)
			var clip: StringName = now["clip"]
			if player.has_animation(clip) and player.current_animation != clip:
				player.play(clip)
			player.seek(fmod(float(now["at"]), maxf(player.current_animation_length, 0.001)), true)
		# PT12-2: no code sway or shake; every body moves only by its clip.
		var skeleton: Skeleton3D = cast["skeleton"]
		if skeleton == null:
			continue
		for extra: Dictionary in cast["extras"]:
			var node: Node3D = extra["node"]
			node.global_transform = skeleton.global_transform \
				* skeleton.get_bone_global_pose(int(extra["bone"])) * (extra["rel"] as Transform3D)
			if extra.get("skim", false):
				# Gone from the hand at the release, the next one taken up as the
				# arm comes back.
				var into: float = fposmod(local, EndSet.SKIM_EVERY)
				node.visible = into < EndSet.SKIM_RELEASE or into > EndSet.SKIM_RELOAD

## Ends the sequence (if running) and frees its figures, props and sets.
func _stop_end_sequence() -> void:
	if _end != null:
		_end.end(_cameras[0].camera if not _cameras.is_empty() else null)
	for cast: Dictionary in _end_cast:
		var holder: Node3D = cast["holder"]
		_shadow_extras.erase(holder)
		holder.queue_free()
		if cast["bundle"] != null:
			(cast["bundle"] as Node3D).queue_free()
		for extra: Dictionary in cast["extras"]:
			(extra["node"] as Node3D).queue_free()
	_end_cast.clear()
	for made: EndSet in _end_sets:
		made.queue_free()
	_end_sets.clear()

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
	for player: LocalPlayerInput in players:
		commands.append_array(player.drain(drawn, drawn.tick))
	if _start_asked:
		_start_asked = false
		commands.append(MatchCommand.start(drawn.tick, link.match_seed))
	if _rematch_asked:
		_rematch_asked = false
		# PT6-1: Random members are drawn again for every match, not once a session
		# (and PT14-1: a fresh match seed with them).
		link.redraw_members()
		_follow_seat()
		commands.append(MatchCommand.rematch(drawn.tick, link.match_seed))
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
		_cameras[seat].follow(view.position - Vector3(0.0, ACTOR_HEIGHT * 0.5, 0.0), delta)
		# The fade is for the chase camera's view; a free capture camera (a
		# follow sheet) shoots the body as everyone else sees it.
		var own: SimEntity = link.predicted_world().entities.get(players[seat].actor_id, null)
		var jailed: bool = own != null and own.is_captured
		_fade_body(players[seat].actor_id, view,
			1.0 if _capture_camera != null or _lineup.active
				else _cameras[seat].body_opacity(jailed))

## Last opacity drawn per actor, so a body is only re-walked when it changes.
var _body_opacity: Dictionary[int, float] = {}

## Draws a seat's own body see-through when the camera is pressed up against
## it (ChaseCamera.FADE_FROM). Presentation only.
func _fade_body(actor_id: int, view: Node3D, opacity: float) -> void:
	if absf(_body_opacity.get(actor_id, 1.0) - opacity) < 0.01:
		return
	_body_opacity[actor_id] = opacity
	_set_opacity(view, opacity)

## Through MATERIALS, not GeometryInstance3D.transparency: the Compatibility
## renderer ignores that property (P0-6: a body set to 0.25 drew fully solid).
## Each surface gets an alpha copy of its own material while faded and its
## original back at full opacity, so colours and the model's look are kept.
## Blended with a depth pre-pass. ALPHA_HASH (a dither) was tried and drew the
## body solid on the Compatibility renderer. The pre-pass works per mesh, so the
## current box-built placeholder shows its inner box faces when faded; a
## character that is one closed mesh will not.
static func _set_opacity(node: Node, opacity: float) -> void:
	var mesh_view: MeshInstance3D = node as MeshInstance3D
	if mesh_view != null and mesh_view.mesh != null:
		var flat: StandardMaterial3D = mesh_view.material_override as StandardMaterial3D
		if flat != null:
			# A primitive's own flat colour. A dressed body's scaffold capsule is
			# already fully see-through and stays that way.
			if flat.albedo_color.a > 0.0:
				_fade_material(flat, opacity)
		else:
			_fade_surfaces(mesh_view, opacity)
	for child: Node in node.get_children():
		_set_opacity(child, opacity)

static func _fade_surfaces(mesh_view: MeshInstance3D, opacity: float) -> void:
	var copies: Array = mesh_view.get_meta(&"fade_copies", [])
	if copies.is_empty():
		for surface: int in mesh_view.mesh.get_surface_count():
			var own: StandardMaterial3D = mesh_view.mesh.surface_get_material(surface) as StandardMaterial3D
			copies.append(own.duplicate() if own != null else null)
		mesh_view.set_meta(&"fade_copies", copies)
	for surface: int in copies.size():
		var copy: StandardMaterial3D = copies[surface] as StandardMaterial3D
		if copy == null:
			continue
		_fade_material(copy, opacity)
		mesh_view.set_surface_override_material(surface, copy if opacity < 1.0 else null)

static func _fade_material(material: StandardMaterial3D, opacity: float) -> void:
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS \
		if opacity < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	material.albedo_color.a = opacity

# ---- what the network changes about drawing ----

## Picks up the seat the host assigned, once it arrives.
##
## A guest cannot work out which body is its own: the roster is identical on
## both machines and nothing in it says "you". It is told, and until it has been
## told there is nobody to follow and nothing to drive.
##
## The host and a solo game too, since PT4-3: picking a member, or Random being
## drawn at the start, moves this machine's player to another body.
func _follow_seat() -> void:
	if link.actor_id == _seat_shown or (link.actor_id == SimEntity.NO_ENTITY and link.role != MatchLink.Role.GUEST):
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
	_rebuild_views()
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

# ---- rendering ----

## Two sources, deliberately kept apart (MatchLink, PredictionPolicy).
##
##   WHERE a body is drawn comes from the predicted world for your own body,
##   and from interpolated confirmed states for everyone else.
##   WHAT IS TRUE about it - carrying, held, visible at all - always comes from
##   the confirmed world.
##
## Collapsing those into one lookup is one line shorter and puts a capture on
## screen that the host may not have agreed to.
func _render(alpha: float, delta: float) -> void:
	var drawn: SimWorld = link.predicted_world()
	var truth: SimWorld = link.outcome_world()
	var mine: int = _local_actor()
	var remote: bool = link.role == MatchLink.Role.GUEST

	for entity_id: int in truth.sorted_entity_ids():
		var entity: SimEntity = truth.entities[entity_id]
		var view: MeshInstance3D = _actor_views.get(entity_id, null)
		if view == null:
			continue

		var target: Vector3
		if remote and entity_id != mine:
			target = _remote_position(entity_id, entity.position)
		else:
			var local: SimEntity = drawn.get_entity(entity_id)
			target = local.position if local != null else entity.position
			var earlier: SimEntity = _previous.get(entity_id, null)
			if earlier != null and earlier.position.distance_to(target) < SNAP_DISTANCE:
				target = earlier.position.lerp(target, clampf(alpha, 0.0, 1.0))

		var height: float = _drawn_height(entity_id, entity, view, delta)
		var placed: Vector3 = target + _view_offset(entity, height)
		if entity.is_carriable():
			placed += _release_blend(entity_id, entity, view.position, placed, delta)
		# Facing follows the body's own travel, not the wall nudge easing in.
		var pushed_before: Vector3 = _wall_push.get(entity_id, Vector3.ZERO)
		var travelled: Vector3 = placed - (view.position - pushed_before)
		if entity.is_actor():
			placed += _wall_nudge(entity_id, entity, target, height, truth.collision, delta)
		view.position = placed
		if entity.is_carriable():
			_tumble_bundle(entity_id, entity, view, placed, delta)
		if entity.is_actor() and entity.is_captured:
			# Jailed (P4-3): it runs in place, so it turns to the way its keys
			# point, from the world its motion is drawn from; no keys, it holds.
			var keys: SimEntity = entity
			if not remote or entity_id == mine:
				var own: SimEntity = drawn.get_entity(entity_id)
				if own != null:
					keys = own
			travelled = _held_heading(keys, delta)
		_face(entity_id, entity, view, travelled, delta)
		# Held, carrying and captured are read from the CONFIRMED world on every
		# role. A guest never guesses at an outcome. The end sequence (PT2-7)
		# draws its own figures and hides the real bodies.
		view.visible = not _end.running and _lineup_cast.is_empty()

	if not _cameras.is_empty():
		audio.set_listener(_cameras[0].world_position())
	var own_body: SimEntity = truth.get_entity(mine) if mine != SimEntity.NO_ENTITY else null
	audio.match_state(truth, own_body.team if own_body != null else &"")
	_feedback_scores(truth)
	# PT10-8: the tally sees every confirmed tick through the link (a frame can run
	# several), so every machine credits the same busts and rescues; this look
	# catches a snapshot jump and the first tick after a new link.
	if link != null and not link.on_confirmed_tick.is_valid():
		link.on_confirmed_tick = _tally.observe
	_tally.observe(truth)
	_animate(drawn, truth, mine, remote, delta)
	_hold_carried(truth)
	_show_reach(mine)
	_update_tell(truth, mine)
	_place_contact_shadows(truth)

## The drawn body's offset off nearby walls this frame (PT9-2): the figure is
## wider than the sim's 20-radius sphere, so flush against a wall its shoulder
## or elbow showed through. `ContactShadows.wall_nudge` at chest height (60 % of
## the drawn height above the feet), eased so it never pops. Drawn only: the sim
## body, the camera's target rules and every check are untouched. A jailed body
## is not nudged (the pen spot is the sim's). Drawn-only stand-ins (lineup, end
## sequence) never come through here.
const WALL_NUDGE_RATE: float = 12.0
var _wall_push: Dictionary[int, Vector3] = {}

func _wall_nudge(entity_id: int, entity: SimEntity, centre: Vector3, height: float,
		collision: WorldCollisionDef, delta: float) -> Vector3:
	var wanted: Vector3 = Vector3.ZERO
	var sim_radius: float = level.tuning.actor_radius
	if entity.stance == SimEntity.Stance.CROUCHED:
		sim_radius *= MovementSystem.CROUCH_RADIUS_SCALE
	if not entity.is_captured:
		var feet: float = centre.y - sim_radius
		var chest: Vector3 = Vector3(centre.x, feet + height * 0.6, centre.z)
		wanted = ContactShadows.wall_nudge(collision, chest, level.tuning.actor_radius,
			ArtTheme.current().figure_wall_clearance)
	var now: Vector3 = _wall_push.get(entity_id, Vector3.ZERO)
	now = now.lerp(wanted, clampf(delta * WALL_NUDGE_RATE, 0.0, 1.0))
	_wall_push[entity_id] = now
	return now

## A bundle let go (thrown, dropped, or shaken loose by a seizure) starts where the
## sim puts it: the carrier's CENTRE, about a body's half-height below the hands
## it was drawn on. Drawn straight there, it dropped that far in one frame. So
## the gap between where it was last drawn (the hands) and where it is now is
## carried and eased out over RELEASE_BLEND (P4-2), smoothstep, so it leaves the
## hands moving with its arc and arrives on it without a kink. Drawn only; the
## sim's bundle is untouched. Returns the offset to add this frame.
func _release_blend(entity_id: int, entity: SimEntity, drawn_before: Vector3,
		placed: Vector3, delta: float) -> Vector3:
	var held: bool = entity.is_held()
	var was_held: bool = _bundle_was_held.get(entity_id, held)
	_bundle_was_held[entity_id] = held
	if held:
		_release_left.erase(entity_id)
		return Vector3.ZERO
	if was_held:
		var gap: Vector3 = drawn_before - placed
		if gap.length() < SNAP_DISTANCE:
			_release_gap[entity_id] = gap
			_release_left[entity_id] = RELEASE_BLEND
	if not _release_left.has(entity_id):
		return Vector3.ZERO
	var left: float = _release_left[entity_id] - delta
	if left <= 0.0:
		_release_left.erase(entity_id)
		return Vector3.ZERO
	_release_left[entity_id] = left
	var k: float = left / RELEASE_BLEND
	return _release_gap[entity_id] * (k * k * (3.0 - 2.0 * k))

## A loose bundle in flight spins end over end, and on landing hops twice while
## the spin eases to the nearest flat pose (P4-5, `BundleTumble`). The spin is
## about the bundle's middle, so its drawn origin moves by the difference; it is
## lifted (never sunk) so no corner goes under the floor beneath the sim's point.
## x and z are the sim's (plus the P4-2 release blend); at rest it lies exactly
## on the sim's point. A bundle with no tumble state is left as it was drawn.
func _tumble_bundle(entity_id: int, entity: SimEntity, view: MeshInstance3D,
		placed: Vector3, delta: float) -> void:
	var tumble: Dictionary = _tumble.update(entity_id, entity, view.rotation.y, delta,
		_release_left.has(entity_id))
	if not tumble[&"active"]:
		_bundle_base.erase(entity_id)
		return
	var spun: Basis = tumble[&"basis"]
	var rest: Basis = Basis(Vector3.UP, _tumble.yaw_of(entity_id))
	var box: AABB = _bundle_boxes.get(entity_id, AABB(Vector3(-CASH_SIZE, 0.0, -CASH_SIZE) * 0.5,
		Vector3(CASH_SIZE, CASH_SIZE * 0.5, CASH_SIZE)))
	var centre: Vector3 = box.get_center()
	var base: Vector3 = placed + Vector3(0.0, tumble[&"lift"], 0.0)
	var origin: Vector3 = base + rest * centre - spun * centre
	if not tumble[&"resting"] and _contact_shadows != null:
		var ground: float = _contact_shadows.floor_below(placed - _view_offset(entity, 0.0))
		if ground > -INF:
			var lowest: float = INF
			for corner: int in 8:
				lowest = minf(lowest, (origin + spun * box.get_endpoint(corner)).y)
			if lowest < ground:
				origin.y += ground - lowest
				base.y += ground - lowest
	view.position = origin
	view.basis = spun
	_bundle_base[entity_id] = base - _view_offset(entity, 0.0)
	if _tumble_log:
		print("tumble id=%d sim=(%.1f,%.1f,%.1f) drawn_base=(%.1f,%.1f,%.1f) lift=%.2f flight=%s resting=%s" % [
			entity_id, placed.x, placed.y, placed.z, base.x, base.y, base.z,
			base.y - placed.y, entity.in_flight, tumble[&"resting"]])

## A disc on the floor under every drawn body and every loose bundle, and under
## the capture's stand-ins. Read from where things are DRAWN this frame; a held
## bundle has none (its carrier's covers it).
func _place_contact_shadows(truth: SimWorld) -> void:
	if _contact_shadows == null:
		return
	var theme: ArtTheme = ArtTheme.current()
	_contact_shadows.begin()
	for entity_id: int in _actor_views:
		var entity: SimEntity = truth.get_entity(entity_id)
		var view: MeshInstance3D = _actor_views[entity_id]
		if entity == null or not view.visible:
			continue
		if entity.is_actor():
			var tall: float = _figure_heights.get(entity_id, ACTOR_HEIGHT)
			var feet: Vector3 = view.position - Vector3(0.0, _view_heights.get(entity_id, ACTOR_HEIGHT) * 0.5, 0.0)
			_contact_shadows.add(feet, theme.contact_shadow_radius * tall / ACTOR_HEIGHT)
		elif entity.is_carriable() and not entity.is_held():
			_contact_shadows.add(_bundle_base.get(entity_id, view.position - _view_offset(entity, 0.0)),
				theme.contact_shadow_bundle_radius)
	for extra: Node3D in _shadow_extras:
		if is_instance_valid(extra) and extra.is_inside_tree() and extra.visible:
			_contact_shadows.add(extra.global_position, float(extra.get_meta(&"shadow_radius",
				theme.contact_shadow_radius)))
	_contact_shadows.finish()

## Hands the team tell's overlay (marker, minimap) the bodies as drawn this
## frame, and turns its map for this machine's team. Your team is read from the
## confirmed world, like every other outcome.
func _update_tell(truth: SimWorld, mine: int) -> void:
	if _tell_overlay == null:
		return
	var me: SimEntity = truth.get_entity(mine)
	var team: StringName = me.team if me != null else &""
	if team != _tell_team and team != &"":
		_tell_team = team
		_tell_overlay.set_level(MinimapOutline.build(level))
	_tell_overlay.own_team = team
	# PT5-2: loose cash from the confirmed world, the family names, and the big
	# map while the map key is held (never while a menu has the keyboard).
	var loose: Array[Vector3] = []
	for entity: SimEntity in truth.entities.values():
		if entity.is_carriable() and not entity.is_held():
			loose.append(entity.position)
	_tell_overlay.loose_cash = loose
	for each: TeamDef in level.teams:
		_tell_overlay.names[each.id] = FamilyNames.name_of(each.id)
	_tell_overlay.big = (Input.is_physical_key_pressed(PlayerSettings.current().key_for(&"map") as Key) or _capture_map) \
		and (_pause == null or not _pause.is_open())
	_tell_overlay.camera = _active_camera()
	# PT6-2: the lineup and the end sequence show their own camera, but the marks
	# would be placed through the chase camera (still turning with the mouse).
	_tell_overlay.marks_hidden = _lineup.active or (_end != null and _end.running)
	# PT6-8: edge arrows toward a jailed teammate or a thief with our cash.
	_tell_overlay.arrow_ids = TeamTellOverlay.arrow_targets(truth, mine)
	var bodies: Array[TeamTellOverlay.Body] = []
	var theme: ArtTheme = ArtTheme.current()
	var kid_swap: bool = TeamTell.current().kid_swap
	for entity_id: int in _actor_views:
		var entity: SimEntity = truth.get_entity(entity_id)
		if entity == null or not entity.is_actor():
			continue
		var view: MeshInstance3D = _actor_views[entity_id]
		var body: TeamTellOverlay.Body = TeamTellOverlay.Body.new()
		body.id = entity_id
		body.feet = view.position - Vector3(0.0, _view_heights.get(entity_id, ACTOR_HEIGHT) * 0.5, 0.0)
		body.height = _figure_heights.get(entity_id, ACTOR_HEIGHT)
		body.team = entity.team
		body.mine = entity_id == mine
		# The member as drawn (kid swap honoured, like the figures) and the drawn
		# facing, for the minimap pointer (PT4-5).
		var member: FamilyMember = theme.member_for(entity.team, entity.slot, kid_swap)
		body.member = member.id if member != null else &""
		body.heading = _facings.get(entity_id, view.rotation.y)
		if _posing_chase and body.mine:
			# A chase capture: the map follows the stand-in, as play would.
			body.feet = _posing_feet
			body.heading = _posing_yaw
		bodies.append(body)
	bodies.append_array(_tell_extras)
	_tell_overlay.bodies = bodies

## Flips one team-tell option (F5-F8, the menu) and redraws whatever it changes:
## the wristband and the kid swap are on the figures, so those rebuild them.
func _toggle_tell(option: StringName) -> void:
	var tell: TeamTell = TeamTell.current()
	tell.toggle(option)
	if option == &"wristband" or option == &"kid_swap":
		_rebuild_views()
		_previous = _snapshot()
	# PT8-5: the F5-F8 line is debug text, shown only with the debug HUD on.
	if not _debug_hud_visible:
		return
	_banner.text = "Team tell: %s" % tell.describe()
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if _banner.text.begins_with("Team tell:"):
			_banner.text = "")

## Drives every figure's animation (FigureAnimator, P2-3) after the bodies have
## been placed. Motion (stance, airborne, speed) comes from the world the body is
## DRAWN from: the predicted one for your own body, the confirmed one for every
## other (a guest's remote bodies have no prediction). Carrying and captured are
## outcomes and always come from the confirmed world.
##
## One-shots are spotted from changes in that confirmed state between frames,
## never from drawn positions: a bundle let go and flying sideways is a throw; an
## actor that becomes captured was seized by the nearest enemy, one released
## before its sentence ran out was freed by the nearest teammate.
func _animate(drawn: SimWorld, truth: SimWorld, mine: int, remote: bool, delta: float) -> void:
	if _animators.is_empty():
		return
	var move_speed: float = level.tuning.move_speed
	var seized: Array[int] = []
	var freed: Array[int] = []
	for entity_id: int in _animators:
		var entity: SimEntity = truth.get_entity(entity_id)
		if entity == null:
			continue
		var motion: SimEntity = entity
		if not remote or entity_id == mine:
			var local: SimEntity = drawn.get_entity(entity_id)
			if local != null:
				motion = local
		var animator: FigureAnimator = _animators[entity_id]
		var was_carrying: int = _anim_carrying.get(entity_id, SimEntity.NO_ENTITY)
		if was_carrying != SimEntity.NO_ENTITY and entity.carrying_id != was_carrying:
			var bundle: SimEntity = truth.get_entity(was_carrying)
			# A drop (or a seized carrier's bundle) also goes in_flight, but falls
			# straight down: only a throw leaves the hand moving sideways.
			if bundle != null and bundle.in_flight \
					and Vector2(bundle.velocity.x, bundle.velocity.z).length() > 1.0:
				_act(truth, entity_id, &"throw")
			elif bundle != null and bundle.in_flight:
				# Let go straight down (PT3-2): a soft paper thud at the carrier.
				audio.play(&"drop", entity.position, entity_id == mine)
				if _anim_log:
					print("anim drop  %s:%d  t=%.1f" % [entity.team, entity.slot,
						truth.tick * SimWorld.SECONDS_PER_TICK])
		if was_carrying == SimEntity.NO_ENTITY and entity.is_carrying():
			_anim_fired[&"grab"] = entity_id
			audio.play(&"grab", entity.position, entity_id == mine)
			var ground: ZoneDef = truth.zone_at(entity.position)
			if ground != null and ground.owner_team != &"" and ground.owner_team != entity.team:
				feedback.add_line(Words.fill(&"took", "%s took cash", [_who_text(entity, mine)]))
			if _anim_log:
				print("anim grab  %s:%d  t=%.1f" % [entity.team, entity.slot,
					truth.tick * SimWorld.SECONDS_PER_TICK])
		_anim_carrying[entity_id] = entity.carrying_id
		var was_captured: bool = _anim_captured.get(entity_id, entity.is_captured)
		if entity.is_captured and not was_captured:
			seized.append(entity_id)
			# `--capture-follow=on:jailed` follows the one seized, not the seizer.
			_anim_fired[&"jailed"] = entity_id
		elif was_captured and not entity.is_captured and _anim_sentence.get(entity_id, 0) > 1:
			freed.append(entity_id)
		_anim_captured[entity_id] = entity.is_captured
		_anim_sentence[entity_id] = entity.capture_ticks_remaining
		if entity_id == mine:
			if motion.is_grounded:
				if _fb_air > 8 and not entity.is_captured and not _cameras.is_empty():
					_cameras[0].nudge(NUDGE_LANDING)
				_fb_air = 0
			else:
				_fb_air += 1
		# Sneaking (PT6-5): a crouched body's footsteps are silent.
		var silent: bool = motion.stance == SimEntity.Stance.CROUCHED \
			and GameModeDef.rule_of(truth.mode) == GameModeDef.CrouchRule.SNEAK
		audio.body(entity_id, motion.position, motion.is_grounded,
			not entity.is_captured and motion.velocity.length() > 1.0, entity_id == mine, silent)
		animator.update(motion, entity.is_carrying(), entity.is_captured, move_speed, delta,
			level.tuning.crouch_speed_scale)
	for victim: int in seized:
		# PT2-4: the jail "boink", where the victim was caught (it is already in jail
		# in `truth`), so the captor hears it too; full level for the local victim.
		var caught_at: Vector3 = _anim_last_seen.get(victim, truth.get_entity(victim).position)
		audio.play(&"jailed", caught_at, victim == mine)
		_act_nearest(truth, victim, false)
		_feedback_body(truth, victim, mine, true)
	for victim: int in freed:
		_act_nearest(truth, victim, true)
		_feedback_body(truth, victim, mine, false)
	_spot_carriers(truth, mine)
	_bundle_landings(truth)
	for entity_id: int in _animators:
		var seen: SimEntity = truth.get_entity(entity_id)
		if seen != null:
			_anim_last_seen[entity_id] = seen.position

## A thrown or dropped bundle that comes to rest makes a soft thud where it lies
## (PT3-2). Read from the CONFIRMED world: a bundle that left somebody's hands
## (`_bundle_let_go`) and then stops being in flight, unless someone caught it.
## Only let-go bundles: a round start also settles every bundle on its marker,
## which would be eight thuds at once. Presentation only.
func _bundle_landings(truth: SimWorld) -> void:
	for bundle_id: int in truth.entities:
		var bundle: SimEntity = truth.entities[bundle_id]
		if not bundle.is_carriable():
			continue
		if _bundle_held.get(bundle_id, false) and not bundle.is_held() and bundle.in_flight:
			_bundle_let_go[bundle_id] = true
		elif bundle.is_held():
			_bundle_let_go.erase(bundle_id)
		_bundle_held[bundle_id] = bundle.is_held()
		var was_flying: bool = _bundle_flying.get(bundle_id, bundle.in_flight)
		if was_flying and not bundle.in_flight and _bundle_let_go.has(bundle_id):
			_bundle_let_go.erase(bundle_id)
			audio.play(&"bundle_land", bundle.position)
			if _anim_log:
				print("anim bundle_land  %d  t=%.1f" % [bundle_id, truth.tick * SimWorld.SECONDS_PER_TICK])
		_bundle_flying[bundle_id] = bundle.in_flight

## The spotted startle (PT2-2). From the CONFIRMED world, each frame: a body
## carrying another family's cash, with a free member of that family within
## SPOTTED_DISTANCE (and SPOTTED_HEIGHT), is spotted - once per carry, then not
## again for SPOTTED_COOLDOWN while it holds the same bundle. The carrier's figure
## jolts and both of them hear the sting. Presentation only: nothing here reaches
## the sim, the bots or the network; every machine works it out for itself.
func _spot_carriers(truth: SimWorld, mine: int) -> void:
	var cooldown: int = SimWorld.seconds_to_ticks(SPOTTED_COOLDOWN)
	var actors: Array[int] = truth.actor_ids()
	for carrier_id: int in actors:
		var carrier: SimEntity = truth.get_entity(carrier_id)
		if carrier == null or not carrier.is_carrying() or carrier.is_captured:
			_spotted_bundle.erase(carrier_id)
			continue
		var bundle: SimEntity = truth.get_entity(carrier.carrying_id)
		if bundle == null or bundle.team == &"" or bundle.team == carrier.team:
			continue
		if _spotted_bundle.get(carrier_id, SimEntity.NO_ENTITY) == bundle.id:
			var since: int = truth.tick - _spotted_tick.get(carrier_id, truth.tick)
			if since >= 0 and since < cooldown:
				continue
		var spotter: int = SimEntity.NO_ENTITY
		# Sneaking (PT6-5): a crouched carrier is noticed only within the
		# notice distance, the same number the bots use.
		var noticed_within: float = SPOTTED_DISTANCE
		if carrier.stance == SimEntity.Stance.CROUCHED \
				and GameModeDef.rule_of(truth.mode) == GameModeDef.CrouchRule.SNEAK:
			noticed_within = minf(SPOTTED_DISTANCE, level.tuning.sneak_notice_distance)
		for other_id: int in actors:
			var other: SimEntity = truth.get_entity(other_id)
			if other == null or other.team != bundle.team or other.is_captured:
				continue
			var gap: Vector3 = other.position - carrier.position
			if absf(gap.y) < SPOTTED_HEIGHT and Vector2(gap.x, gap.z).length() <= noticed_within:
				spotter = other_id
				break
		if spotter == SimEntity.NO_ENTITY:
			continue
		_spotted_bundle[carrier_id] = bundle.id
		_spotted_tick[carrier_id] = truth.tick
		if _animators.has(carrier_id):
			_animators[carrier_id].startle()
		if carrier_id == mine and not _cameras.is_empty():
			_cameras[0].nudge(NUDGE_LANDING)
		if carrier_id == mine or spotter == mine:
			audio.play_flat(&"spotted")
		if _anim_log:
			print("anim spotted  %s:%d by %d  t=%.1f" % [carrier.team, carrier.slot, spotter,
				truth.tick * SimWorld.SECONDS_PER_TICK])

## "You", or "<family> <member>" (for example "<family> dad").
func _who_text(entity: SimEntity, mine: int) -> String:
	if entity.id == mine:
		return "You"
	var member: FamilyMember = ArtTheme.current().member_for(entity.team, entity.slot,
		TeamTell.current().kid_swap)
	var word: String = GameFeedback.member_words(member.id) if member != null else "player"
	return "%s %s" % [FamilyNames.name_of(entity.team), word]

## Event line, puff, and for your own body the cut and the camera nudge (P5-4).
func _feedback_body(truth: SimWorld, victim: int, mine: int, caught: bool) -> void:
	var entity: SimEntity = truth.get_entity(victim)
	if entity == null:
		return
	var own: bool = victim == mine
	var who: String = _who_text(entity, mine)
	# Words from words.cfg (PT6-7): "You got busted" / "<who> busted out".
	if own:
		feedback.add_line(Words.say(&"busted_you", "You were caught") if caught
			else Words.say(&"freed_you", "You were freed"))
	else:
		feedback.add_line(Words.fill(&"busted", "%s was caught", [who]) if caught
			else Words.fill(&"freed", "%s was freed", [who]))
	var at: Vector3 = _anim_last_seen.get(victim, entity.position) if caught else entity.position
	feedback.puff(self, at, GameFeedback.PUFF_COUNT if caught else GameFeedback.PUFF_COUNT_SMALL)
	if own:
		feedback.cut(GameFeedback.CUT_SECONDS_SEIZED if caught else GameFeedback.CUT_SECONDS_FREED)
		if caught and not _cameras.is_empty():
			_cameras[0].nudge(NUDGE_SEIZED)

## "<family> stashed cash" (words.cfg) when a team's score rises.
func _feedback_scores(truth: SimWorld) -> void:
	for team_id: StringName in truth.teams:
		var score: int = truth.score_for(team_id)
		if _fb_scores.has(team_id) and score > _fb_scores[team_id]:
			feedback.add_line(Words.fill(&"stashed", "%s banked cash", [FamilyNames.name_of(team_id)]))
		_fb_scores[team_id] = score

## Plays `interact` on the actor nearest `victim` (where it was last drawn) on
## its own team (`ally`, a free) or the other (a seize), within reach.
func _act_nearest(truth: SimWorld, victim: int, ally: bool) -> void:
	var who: SimEntity = truth.get_entity(victim)
	var at: Vector3 = _anim_last_seen.get(victim, who.position if who != null else Vector3.ZERO)
	var best: int = SimEntity.NO_ENTITY
	var best_distance: float = INTERACT_REACH
	for entity_id: int in _animators:
		var other: SimEntity = truth.get_entity(entity_id)
		if other == null or entity_id == victim or other.is_captured or who == null:
			continue
		if (other.team == who.team) != ally:
			continue
		var gap: float = other.position.distance_to(at)
		if gap < best_distance:
			best_distance = gap
			best = entity_id
	if best != SimEntity.NO_ENTITY:
		_act(truth, best, &"free" if ally else &"seize")

## Fires a one-shot on `entity_id`'s figure: `throw`, or `seize` / `free` (both
## play `interact`). Logged under --anim-log.
func _act(truth: SimWorld, entity_id: int, what: StringName) -> void:
	_animators[entity_id].act(&"throw" if what == &"throw" else &"interact")
	_anim_fired[what] = entity_id
	var actor: SimEntity = truth.get_entity(entity_id)
	if actor != null:
		audio.play(what, actor.position, entity_id == _local_actor())
	if _anim_log:
		var who: SimEntity = truth.get_entity(entity_id)
		print("anim %s  %s:%d  t=%.1f" % [what, who.team, who.slot,
			truth.tick * SimWorld.SECONDS_PER_TICK])

## A held bundle is drawn over its carrier's head.
##
## It used to be hidden while held (the simulation puts it at the carrier's
## centre, inside the mesh), so from the chair nobody could see who had the cash
## - including the player carrying it (P0-8 walkthrough). In front of the chest
## was tried first: the chase camera sits behind, so the body hid it. Overhead
## reads from every side. Placed after every body has been, so it follows the
## carrier drawn THIS frame. An animated figure (P2-3) holds it on its hands in
## the carry pose; the fixed gap over the head is for the fallback bodies.
func _hold_carried(truth: SimWorld) -> void:
	for entity_id: int in truth.sorted_entity_ids():
		var entity: SimEntity = truth.entities[entity_id]
		if not entity.is_carriable() or not entity.is_held():
			continue
		var view: MeshInstance3D = _actor_views.get(entity_id, null)
		var carrier: MeshInstance3D = _actor_views.get(entity.carried_by, null)
		if view == null or carrier == null:
			continue
		view.rotation = Vector3(0.0, _facings.get(entity.carried_by, 0.0), 0.0)
		# An animated figure holds it up on its palms (PT11-1, CarryIK): the
		# bundle's bottom (its origin) sits where this frame's solve put it.
		var animator: FigureAnimator = _animators.get(entity.carried_by, null)
		if animator != null:
			var on_palms: Vector3 = animator.bundle_point()
			if on_palms != Vector3.INF:
				view.position = on_palms
				continue
		# The carrier's view sits at the middle of the height drawn for it, so
		# half that height up is the top of its head, crouched or not.
		var drawn: float = _view_heights.get(entity.carried_by, ACTOR_HEIGHT)
		view.position = carrier.position + Vector3(0.0, drawn * 0.5 + CARRY_GAP, 0.0)

## The animation-on-input half of the split.
##
## The reach starts the instant the button is pressed and stops when the host
## answers - which is what covers the latency on an outcome without ever
## predicting one. The player sees an immediate response to their input, and
## never sees a consequence undone.
func _show_reach(mine: int) -> void:
	if _reach_marker == null:
		return
	var view: MeshInstance3D = _actor_views.get(mine, null)
	var waiting: bool = not link.awaiting().is_empty()
	_reach_marker.visible = waiting and view != null
	if _reach_marker.visible:
		_reach_marker.position = view.position + Vector3(0.0, ACTOR_HEIGHT * 0.75, 0.0)

## Turns a drawn body to face the way it is travelling.
##
## PRESENTATION ONLY, and it has to be: the simulation has no notion of facing
## at all - an actor is a sphere with a velocity, and every rule that could care
## about direction (capture range, pickup range) is a distance instead. So this
## is the mesh being polite about which way it points, and nothing reads it.
##
## Needed once the camera sits behind the body. A character that runs forward
## while pointing north looks like it is sliding, and that reads as a bug rather
## than as a simplification.
##
## Falls back to holding the last facing when stopped, rather than snapping to
## a default: a body that has come to rest is still facing wherever it arrived.
##
## Faces the way the body was DRAWN moving this frame (`travelled`), not its
## velocity (P4-2). The sim's velocity is the intent times the speed, kept while
## a wall turns the move into a slide along it, so a body run diagonally into a
## wall faced into it and was drawn with its face and arm inside the brick.
## Tiny drawn moves (under FACE_MIN_SPEED) and jumps of a teleport (a round reset,
## a snap) keep the facing.
func _face(entity_id: int, entity: SimEntity, view: Node3D, travelled: Vector3,
		delta: float) -> void:
	if not entity.is_actor() or delta <= 0.0:
		return
	var travel: Vector3 = Vector3(travelled.x, 0.0, travelled.z)
	if travel.length() < FACE_MIN_SPEED * delta or travel.length() > SNAP_DISTANCE:
		return
	var wanted: float = atan2(travel.x, travel.z)
	var now: float = _facings.get(entity_id, wanted)
	# Shortest way round, so crossing the -PI seam does not spin the long way.
	var gap: float = wrapf(wanted - now, -PI, PI)
	var turned: float = wrapf(now + gap * minf(1.0, FACE_RATE * delta), -PI, PI)
	_facings[entity_id] = turned
	view.rotation = Vector3(0.0, turned, 0.0)

## The "travel" a jailed body faces: its intent's direction, as a drawn step
## just over `_face`'s minimum, or zero (facing held) below the deadzone.
func _held_heading(entity: SimEntity, delta: float) -> Vector3:
	var intent: Vector3 = Vector3(entity.move_intent.x, 0.0, entity.move_intent.z)
	if intent.length() < MovementSystem.INTENT_DEADZONE:
		return Vector3.ZERO
	return intent.normalized() * FACE_MIN_SPEED * 2.0 * delta

## Lifts an actor's mesh so it stands ON the floor. The simulation's position
## is the centre of a body one radius tall; the capsule is taller than that.
##
## Takes the height being DRAWN rather than ACTOR_HEIGHT, so a crouched capsule
## keeps its feet on the ground while its head comes down. Offsetting a
## shortened mesh by the standing half-height would sink it into the floor,
## which is the same bug this function exists to prevent for the standing case.
func _view_offset(entity: SimEntity, drawn_height: float) -> Vector3:
	if entity.is_carriable():
		# A carriable is a POINT to the simulation, and CarrySystem rests it
		# exactly ON the surface it lands on - so a cube centred there has half
		# its depth below the floor. Reported from a playtest as the cash
		# sinking into the ground; it was never sinking, it was being drawn
		# through its own resting point.
		#
		# Only while it is loose. A held bundle takes the carrier's position,
		# which is a body centre rather than a point on the ground, and lifting
		# it there would float it above the hand.
		if entity.is_held():
			return Vector3.ZERO
		# THE MODEL NEEDS NO LIFT. It is authored with its origin at its bottom
		# face, so it already rests on the point the simulation put it at. Only
		# the fallback CUBE is centred on its own middle and needs raising -
		# lifting both by half a cube floated the bundle 8 units off the floor,
		# because the model is 17 tall and the cube is 50.
		if _cash_model() != null:
			return Vector3.ZERO
		return Vector3(0.0, CASH_SIZE * 0.5, 0.0)
	if not entity.is_actor():
		return Vector3.ZERO
	var radius: float = level.tuning.actor_radius
	if entity.stance == SimEntity.Stance.CROUCHED:
		# The simulation drops the body's centre when it crouches, so the feet
		# are already where they should be - the mesh only has to stop being
		# offset for a body it is no longer the size of.
		radius *= MovementSystem.CROUCH_RADIUS_SCALE
	return Vector3(0.0, drawn_height * 0.5 - radius, 0.0)

## Eases an actor's capsule toward the height its stance calls for, and returns
## the height actually drawn this frame.
func _drawn_height(entity_id: int, entity: SimEntity, view: MeshInstance3D,
		delta: float) -> float:
	var body: CapsuleMesh = view.mesh as CapsuleMesh
	if body == null:
		return ACTOR_HEIGHT
	var wanted: float = ACTOR_HEIGHT
	if entity.is_actor() and entity.stance == SimEntity.Stance.CROUCHED:
		wanted = ACTOR_HEIGHT * CROUCH_VIEW_SCALE
	var current: float = _view_heights.get(entity_id, wanted)
	# Exponential ease, framerate-independent: the same motion at 30 fps and
	# 144, rather than a per-frame fraction that is faster on a better machine.
	var eased: float = current + (wanted - current) * minf(
		1.0, CROUCH_VIEW_SPEED * delta)
	if absf(wanted - eased) < 0.5:
		eased = wanted
	_view_heights[entity_id] = eased
	body.height = eased
	# A capsule's height includes its two hemispherical caps, so the radius has
	# to come down with it or Godot clamps the height and the crouch stops
	# short of what was asked for.
	body.radius = minf(level.tuning.actor_radius, eased * 0.5)

	# A MODEL PARENTED TO THIS VIEW DOES NOT FOLLOW THE MESH. Resizing a
	# CapsuleMesh changes the shape this node draws and nothing about its
	# children, so a character model kept its full height while the offset
	# below dropped it - which read as the body sinking knee-deep into the
	# floor rather than ducking. Scaling the NODE squashes the model with it.
	#
	# Vertical only. A crouching body gets shorter, not narrower; scaling all
	# three axes would pinch it inward and make it read as shrinking.
	var squash: float = eased / ACTOR_HEIGHT
	if _animators.has(entity_id):
		# An animated figure crouches by its own pose (crouch_* clips), so it is
		# not squashed; it stands with its feet on the sim's feet, which are half
		# the drawn height below the view (_view_offset), crouched or not. The
		# landing settle (P4-2) dips it a few units for a moment after a landing;
		# the view itself, its contact shadow and the camera do not move.
		# A jail hop (P4-3) lifts it the same way: drawn only, the sim's body
		# stays on the holding spot, and so do its shadow and the camera.
		# The spotted startle (PT2-2) lifts it and leans it back about the feet
		# (forward is local +z, so back is a negative x turn); drawn only too.
		var figure_anim: FigureAnimator = _animators[entity_id]
		var dip: float = figure_anim.settle_dip() - figure_anim.hop_lift() - figure_anim.startle_lift()
		var lean: float = -figure_anim.startle_lean()
		for child: Node in view.get_children():
			var held: Node3D = child as Node3D
			if held != null:
				held.scale = Vector3.ONE
				held.position = Vector3(0.0, -eased * 0.5 - dip, 0.0)
				held.rotation.x = lean
		return eased
	for child: Node in view.get_children():
		var figure: Node3D = child as Node3D
		if figure != null:
			figure.scale = Vector3(1.0, squash, 1.0)
	return eased

## The cash bundle model, or null when it has not been built.
##
## Cached rather than loaded per entity: eight bundles in a match, one model.
static var _cash_scene: PackedScene = null
static var _cash_looked: bool = false

## Per-team character models, cached. Null until Blender has been run, which is
## a supported state - the capsule shows through and the game still plays.
static var _actor_scenes: Dictionary[StringName, PackedScene] = {}
static var _actor_looked: Dictionary[StringName, bool] = {}

## A drawn figure for one body of `team`, origin at its feet, in the theme's
## figure material (a copy per body, for the fade) and sized/nudged by the
## theme; null when no model exists (the capsule shows instead). Wrapped in a
## holder so the crouch squash (_drawn_height) does not undo the theme's scale.
## `slot` picks the family member (ArtTheme.member_for, P2-1); `who` names one
## outright (the capture tool's stand-ins).
func _figure_instance(team: StringName, model: PackedScene = null, slot: int = 0,
		who: FamilyMember = null) -> Node3D:
	var theme: ArtTheme = ArtTheme.current()
	var tell: TeamTell = TeamTell.current()
	# A model given outright is drawn as itself unless a member is named too.
	var member: FamilyMember = who
	if member == null and model == null:
		member = theme.member_for(team, slot, tell.kid_swap)
	var figure: PackedScene = model
	if figure == null and member != null:
		figure = theme.member_scene(member)
	if figure == null:
		figure = _actor_model(team)
	if figure == null:
		return null
	var art: Node3D = figure.instantiate() as Node3D
	ArtTheme.dress_whole(art, theme.figure_material(team))
	# D3 default: the member's outfit in its family's colours (P2-1b). Option
	# (c) puts everyone back in the same plain clothes, told apart by the band.
	# The member's hair colour goes on with or without a team (P2-6).
	theme.outfit_figure(art, team, member, tell.wristband)
	if model != null or member != null or theme.figure_scene() != null:
		theme.shape_figure(art, member)
	# D3 (c): the one coloured thing on a figure (TeamTell, P2-4).
	if tell.wristband and team != &"":
		theme.add_wristband(art, team)
	var holder: Node3D = Node3D.new()
	holder.add_child(art)
	holder.set_meta(&"drawn_height", minf(member.height, theme.figure_height)
		if member != null else ACTOR_HEIGHT)
	return holder

func _actor_model(team: StringName) -> PackedScene:
	if team == &"":
		return null
	var themed: PackedScene = ArtTheme.current().figure_scene()
	if themed != null:
		return themed
	if not _actor_looked.get(team, false):
		_actor_looked[team] = true
		# team_a -> "a", so one model serves whatever the team is called.
		var suffix: String = String(team).replace("team_", "")
		var path: String = ACTOR_MODEL % suffix
		if ResourceLoader.exists(path):
			_actor_scenes[team] = load(path) as PackedScene
	return _actor_scenes.get(team, null)

## A material that draws nothing, for the crouch scaffold under a real model.
func _invisible() -> StandardMaterial3D:
	var hide: StandardMaterial3D = StandardMaterial3D.new()
	hide.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hide.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	hide.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return hide

## PT11-1: a capture stand-in held in a carry clip holds a bundle on its palms,
## solved as in play (CarryIK). Debug capture path only.
func _capture_carry(posed: Node3D, art: Node3D) -> void:
	var found: Array[Node] = art.find_children("*", "Skeleton3D", true, false)
	if found.is_empty() or _cash_model() == null:
		return
	var carry: CarryIK = CarryIK.make(art, found[0] as Skeleton3D,
		float(posed.get_meta(&"drawn_height", ACTOR_HEIGHT)))
	if carry == null:
		return
	carry.apply(1.0)
	var at: Vector3 = carry.base_point()
	if at == Vector3.INF:
		return
	var prop: Node3D = _cash_model().instantiate() as Node3D
	ArtTheme.current().dress(prop, ArtTheme.current().cash)
	add_child(prop)
	prop.position = at
	prop.rotation = Vector3(0.0, posed.rotation.y, 0.0)

func _cash_model() -> PackedScene:
	if not _cash_looked:
		_cash_looked = true
		if ResourceLoader.exists(CASH_MODEL):
			_cash_scene = load(CASH_MODEL) as PackedScene
	return _cash_scene

func _clear_animators() -> void:
	_animators.clear()
	_anim_carrying.clear()
	_bundle_flying.clear()
	_bundle_held.clear()
	_bundle_let_go.clear()
	_anim_captured.clear()
	_anim_sentence.clear()
	_anim_last_seen.clear()
	_spotted_bundle.clear()
	_spotted_tick.clear()
	_fb_scores.clear()
	_fb_air = 0
	feedback.clear_lines()
	# The loose-bundle tumble state goes with the views it drew (P4-5).
	_tumble = BundleTumble.new()
	_bundle_boxes.clear()
	_bundle_base.clear()

func _rebuild_views() -> void:
	for view: MeshInstance3D in _actor_views.values():
		view.queue_free()
	_actor_views.clear()
	_clear_animators()
	_view_heights.clear()
	_facings.clear()
	_body_opacity.clear()
	_figure_heights.clear()

	if _reach_marker == null:
		_reach_marker = MeshInstance3D.new()
		var pip: SphereMesh = SphereMesh.new()
		pip.radius = 22.0
		pip.height = 44.0
		_reach_marker.mesh = pip
		_reach_marker.material_override = _flat(Color(1.0, 0.85, 0.2))
		_reach_marker.visible = false
		add_child(_reach_marker)

	var theme: ArtTheme = ArtTheme.current()
	for entity_id: int in world.sorted_entity_ids():
		var entity: SimEntity = world.entities[entity_id]
		var view: MeshInstance3D = MeshInstance3D.new()
		## Whether a model was parented onto this view, in which case the
		## primitive under it must not be painted over the top of it.
		var dressed: bool = false
		if entity.is_actor():
			# A capsule always, model on top of it when one exists. The capsule
			# stays because _drawn_height resizes it for the crouch and the rest
			# of presentation measures against it; the model is parented so it
			# inherits that squash rather than needing its own crouch pose.
			var body: CapsuleMesh = CapsuleMesh.new()
			body.radius = level.tuning.actor_radius
			body.height = ACTOR_HEIGHT
			view.mesh = body
			# Whatever the model came with, it is drawn in the theme's one
			# figure material (STYLE.md §2.3), a copy per body for the fade.
			var art: Node3D = _figure_instance(entity.team, null, entity.slot)
			if art != null:
				_figure_heights[entity_id] = float(art.get_meta(&"drawn_height", ACTOR_HEIGHT))
				# The model's origin is its FEET and the capsule's is its
				# middle, so the figure drops half a body to stand in it.
				art.position = Vector3(0.0, -ACTOR_HEIGHT * 0.5, 0.0)
				view.add_child(art)
				# The holder's one child is the shaped model (_figure_instance).
				var animator: FigureAnimator = FigureAnimator.attach(art.get_child(0) as Node3D)
				if animator != null:
					_animators[entity_id] = animator
				# The capsule becomes the crouch scaffold rather than the thing
				# seen - see the material choice below.
				dressed = true
		else:
			# The modelled bundle if it has been built, the placeholder cube if
			# not. Art is optional by design: the game has to stay playable and
			# screenshot-able from a clean checkout before anything is modelled,
			# and a missing .glb is a cosmetic gap rather than a broken build.
			var art: PackedScene = _cash_model()
			if art != null:
				var bundle: Node = art.instantiate()
				theme.dress(bundle, theme.cash)
				# The bundle model is several boxes: one mesh, a surface per
				# material, so it is two draws and not seven (P3-6).
				var merged: ArrayMesh = MeshMerge.of_tree(bundle as Node3D) if bundle is Node3D else null
				if merged != null:
					var one: MeshInstance3D = MeshInstance3D.new()
					one.name = "cash"
					one.mesh = merged
					one.transform = (bundle as Node3D).transform
					bundle.free()
					bundle = one
					_bundle_boxes[entity_id] = one.transform * merged.get_aabb()
				view.add_child(bundle)
				dressed = true
			else:
				var box: BoxMesh = BoxMesh.new()
				box.size = Vector3(CASH_SIZE, CASH_SIZE, CASH_SIZE)
				view.mesh = box
				_bundle_boxes[entity_id] = box.get_aabb()
		# A dressed view keeps its model's own materials and hides the primitive
		# it was built around; an undressed one is the flat team-coloured shape
		# the game has always drawn. Hidden by a transparent material rather
		# than by `visible`, because _drawn_height still resizes the capsule to
		# carry the crouch and a hidden node would stop being measured.
		if dressed:
			view.material_override = _invisible()
			# Still a transparent draw per body and per bundle if it stays on a
			# render layer; on none, it is measured but never drawn (P3-6).
			view.layers = 0
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif entity.is_actor():
			view.material_override = theme.figure_material(entity.team)
		else:
			view.material_override = theme.cash
		add_child(view)
		_actor_views[entity_id] = view

## Draws every bot's current route as a line of pips.
##
## Only the authority has directors to ask - a guest sees bots as ordinary
## remote players and has no idea what they intend, which is the point.
func _draw_paths() -> void:
	var wanted: int = 0
	if _show_paths and link != null and link.crew != null:
		for actor_id: int in link.crew.actor_ids():
			var director: BotDirector = link.crew.director_for(actor_id)
			if director == null:
				continue
			var route: PackedVector3Array = director.route()
			for i: int in route.size():
				var pip: MeshInstance3D = _path_pip(wanted)
				pip.position = route[i] + Vector3(0.0, 40.0, 0.0)
				# The waypoint being steered towards, picked out: a route that
				# threads the doorway while the aim point sits on the frame is a
				# following problem, and looks nothing like a routing problem.
				var aiming: bool = i == director.leg()
				pip.scale = Vector3.ONE * (2.0 if aiming else 1.0)
				pip.material_override = _flat(
					Color(1.0, 0.4, 0.1) if aiming else Color(0.2, 1.0, 0.4)
				)
				pip.visible = true
				wanted += 1
	for i: int in range(wanted, _path_markers.size()):
		_path_markers[i].visible = false

func _path_pip(index: int) -> MeshInstance3D:
	while _path_markers.size() <= index:
		var pip: MeshInstance3D = MeshInstance3D.new()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 10.0
		ball.height = 20.0
		pip.mesh = ball
		add_child(pip)
		_path_markers.append(pip)
	return _path_markers[index]

func _flat(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	return material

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
	if theme.shell:
		var started: int = Time.get_ticks_usec()
		var shells: Array[MeshInstance3D] = ShellBuilder.build(level, theme, blockers.find(lot_ground))
		for shell: MeshInstance3D in shells:
			_geometry.add_child(shell)
		print("shell: %d meshes in %.0f ms" % [shells.size(),
			float(Time.get_ticks_usec() - started) / 1000.0])

	# What surrounds the houses (P3-4): fences, streets, neighbours, trees, and
	# the lot's flat finishes. Drawn only; the bounds are still the wall.
	var lawn_laid: bool = theme.exterior and not blockers.is_empty() \
		and level.collision.bounds.size.x > 0.0
	if lawn_laid:
		for part: Node3D in ExteriorBuilder.build(level, theme, lot_ground.end.y):
			_geometry.add_child(part)

	# Furniture (P3-3): drawn by FurnitureDresser from the level's props, never
	# as a blockout box or shell. Its blockers still get camera bodies below.
	var furniture: Dictionary[AABB, bool] = {}
	if level.level != null:
		for box: AABB in level.level.furniture:
			furniture[box] = true
		if not level.level.props.is_empty():
			_geometry.add_child(FurnitureDresser.build(level.level.props, theme, true,
				lot_ground.end.y if not blockers.is_empty() else INF))

	for blocker: AABB in blockers:
		if (not theme.shell or blocker == lot_ground) and not furniture.has(blocker):
			_blockout_solid(blocker, theme, lot_ground, roof_top, lawn_laid)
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

func _build_hud() -> void:
	_text_layer = CanvasLayer.new()
	add_child(_text_layer)
	_debug_hud_visible = OS.get_cmdline_user_args().has("--debug-hud")
	# Every text here is in the shared UI theme (PT2-6): cream on a charcoal outline.
	var ui: Theme = UiTheme.current()
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.theme = ui
	_hud.theme_type_variation = UiTheme.HUD
	_hud.add_theme_font_size_override("font_size", 15)
	_text_layer.add_child(_hud)
	_hud_hint = Label.new()
	_hud_hint.position = Vector2(16, 12)
	_hud_hint.modulate = Color(1.0, 1.0, 1.0, 0.6)
	_hud_hint.theme = ui
	_hud_hint.theme_type_variation = UiTheme.HUD
	_hud_hint.add_theme_font_size_override("font_size", 13)
	_text_layer.add_child(_hud_hint)
	_banner = Label.new()
	_banner.position = Vector2(16, 300)
	_banner.theme = ui
	_banner.theme_type_variation = UiTheme.HUD
	_text_layer.add_child(_banner)
	_status = Label.new()
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_status.offset_top = 36.0
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.theme = ui
	_status.theme_type_variation = UiTheme.HUD
	_text_layer.add_child(_status)
	_status.visible = false  # the line stays for the debug HUD only
	_match_hud = MatchHud.new()
	_text_layer.add_child(_match_hud)
	_text_layer.add_child(_guide)
	_text_layer.add_child(feedback)
	_headline = Label.new()
	_headline.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_headline.offset_top = MatchHud.top_block_bottom() + HEADLINE_GAP
	_headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_headline.theme = ui
	_headline.theme_type_variation = UiTheme.HUD_BIG
	UiTheme.word_art(_headline)  # PT7-6: raid countdown and win headlines
	_text_layer.add_child(_headline)
	_lineup.attach(_text_layer)
	_tell_layer = CanvasLayer.new()
	add_child(_tell_layer)
	_tell_overlay = TeamTellOverlay.new()
	_tell_overlay.tell = TeamTell.current()
	_tell_overlay.colours = ArtTheme.current().family_colours
	_tell_layer.add_child(_tell_overlay)

# ---- HUD ----

## Every tuned number here is READ from content (WORLD_AUTHORING.md §9).
## Nothing states how long shelter lasts, or that a grab ends it.
func _update_hud() -> void:
	var truth: SimWorld = link.outcome_world()
	# The debug HUD carries the same numbers, on the same rows of screen.
	# The end sequence (PT2-7) has the screen to itself: no HUD, no headline.
	var sequence: bool = _end.running
	# PT8-4: nothing of the match behind the title, a menu card or the lobby.
	var behind: bool = _menu_or_lobby_open()
	_status.visible = link.is_ready() and _debug_hud_visible and not sequence and not behind
	_match_hud.visible = link.is_ready() and not _debug_hud_visible and not sequence and not behind
	_headline.visible = link.is_ready() and not sequence and not behind
	_banner.visible = not behind
	# PT6-2: in the top band, just under the cash bar's block, not a fixed 180 px
	# down (that put a two-line round result over the lineup's heads on a 720p
	# window). 6 % of the screen's height on a tall screen, never over the bar.
	_headline.offset_top = maxf(get_viewport().get_visible_rect().size.y * HEADLINE_TOP_SHARE,
		MatchHud.top_block_bottom() + HEADLINE_GAP)
	var ended: bool = link.is_ready() and truth.match_phase == SimWorld.MatchPhase.MATCH_END and not _split_screen
	if sequence:
		ended = false
		if _pause.is_open():
			_set_paused(false)
	elif ended and not _end_done:
		ended = false
	if ended:
		_results.show_for(truth, level, link.role != MatchLink.Role.GUEST, &"", _rosters(), _tally,
			_receipt_seed())
		if _pause.is_open():
			_set_paused(false)
		_headline.visible = false  # the panel says it; the text stays for the pilot
		_capture_mouse(false)
	elif _results.visible and not _screen_hold:
		_results.hide_panel()
		if not _pause.is_open():
			_capture_mouse(not _split_screen)
	# PT6-11 REDO: the receipt has the screen below the bar; no clock, strips or event lines over it.
	_match_hud.compact = _results.visible
	# PT7-1 (c): nor over the lineup, whose labels sit at the bottom left too.
	feedback.show_lines(not _results.visible and not _lineup.active and not behind)
	if link.is_ready():
		var mine: SimEntity = truth.get_entity(_local_actor())
		_status.text = MatchStatus.line(truth, level, mine)
		if _match_hud.visible:
			_match_hud.refresh(truth, level, mine, players[0] if not players.is_empty() else null,
				link.predicted_world().get_entity(_local_actor()))
		_guide.visible = not _debug_hud_visible and not behind and not sequence
		if _guide.visible:
			_guide.refresh(truth, mine, get_process_delta_time())
		_headline.text = MatchStatus.headline(truth, level, link.role != MatchLink.Role.GUEST)
	# The minimap is match HUD: not under the lobby, the results or a match that ended.
	_tell_overlay.in_match = link.is_ready() and not ended and not _results.visible \
		and not behind and not sequence \
		and truth.match_phase != SimWorld.MatchPhase.MATCH_END
	_hud.visible = _debug_hud_visible and not behind
	_hud_hint.visible = not _debug_hud_visible and not behind
	if not _debug_hud_visible:
		# PT8-5: no debug text unless F1 is on, in every build; only a guest still
		# connecting sees its line (MatchStatus.hint_text).
		_hud_hint.text = MatchStatus.hint_text(false, link.role, link.is_ready(), _network_line())
		return
	var zone: ZoneDef = level.sheltered_zone()
	var lines: PackedStringArray = PackedStringArray()

	lines.append(_network_line())
	lines.append("SAFE ROOM: %s     [1]/[2] restart with the other configuration" % _describe_shelter(zone))
	# PT14-1: the match seed, so a match can be replayed with --seed=N.
	lines.append("%s   round %d   %s   seed %d" % [
		_phase_name(world.match_phase),
		world.round_number,
		"%.1fs" % SimWorld.ticks_to_seconds(world.phase_ticks_remaining),
		link.shown_seed(),
	])
	for team: TeamDef in level.teams:
		lines.append("%s  cash %d  rounds %d" % [
			FamilyNames.name_of(team.id), world.score_for(team.id), world.round_wins_for(team.id),
		])
		# PT5-1: who plays whom, as the lobby has it.
		lines.append("    " + ", ".join(PackedStringArray(_roster_of(team.id))))

	lines.append("")
	for seat: int in players.size():
		var actor: SimEntity = world.get_entity(players[seat].actor_id)
		if actor == null:
			continue
		lines.append("P%d %s  %s%s%s" % [
			seat + 1,
			players[seat].device_name(),
			"HELD %.1fs" % SimWorld.ticks_to_seconds(actor.capture_ticks_remaining) if actor.is_captured else "free",
			"  carrying" if actor.is_carrying() else "",
			"  sheltered%s" % _shelter_remaining(actor) if actor.is_protected() else "",
		])

	# What each bot thinks it is doing. Behaviour that cannot be read off the
	# screen gets debugged by staring at capsules and guessing.
	if link.crew != null:
		for actor_id: int in link.crew.actor_ids():
			var bot: SimEntity = world.get_entity(actor_id)
			var task: BotTask = link.crew.director_for(actor_id).current_task()
			if bot == null:
				continue
			lines.append("BOT %s  %s  %s%s" % [
				FamilyNames.name_of(bot.team),
				BotCrew.Seat.keys()[link.crew.seat_of(actor_id)],
				BotTask.Kind.keys()[task.kind],
				"  carrying" if bot.is_carrying() else "",
			])

	# Where the camera IS, not where it should be. A blank window has several
	# causes that look identical from the outside - no camera in the viewport, a
	# rig stranded at the origin, a near plane swallowing the level - and this
	# line separates the ones about position from the ones that are not.
	lines.append("")
	for seat: int in _cameras.size():
		lines.append("cam%d %s  near %.0f far %.0f" % [
			seat + 1,
			_cameras[seat].world_position().round(),
			_cameras[seat].camera.near,
			_cameras[seat].camera.far,
		])

	lines.append("")
	lines.append("move WASD / left stick    look mouse / right stick")
	lines.append("jump SPACE or A    crouch SHIFT or LS (hold)")
	lines.append("seize / free ally E or B    grab-drop LMB / X    throw RMB / RB")
	lines.append("[F1] hide this    [F4] bot paths %s" % ("on" if _show_paths else "off"))
	lines.append("team tell: %s    [F5] marker  [F6] minimap  [F7] wristband  [F8] kid swap"
		% TeamTell.current().describe())
	lines.append("[F10] leave to menu    [F2] split-screen debug    [F3] bots %s    [F12] save a frame    [Esc] release mouse"
		% ("on" if _bots_enabled else "off"))
	if _split_screen and Input.get_connected_joypads().size() < 2:
		lines.append("!! split-screen wants two pads - both seats are on one")
	_hud.text = "\n".join(lines)

## Which end of the match this window is, and what a second machine needs.
##
## The code is on screen because that is where somebody reads it from. Anything
## that makes a player go and find it is friction the invite path exists to
## remove, and the fallback should not be worse than it has to be.
func _network_line() -> String:
	match link.role:
		MatchLink.Role.HOST:
			return "HOSTING   code %s   %d connected   tick %d   late inputs %d   repeats %d" % [
				link.session_code(), link.transport.peers().size(), world.tick,
				link.net_stats.late_inputs, link.net_stats.duplicate_inputs,
			]
		MatchLink.Role.GUEST:
			if not link.is_ready():
				return "CONNECTING to the host...   [F10] cancel"
			var waiting: String = "  REACHING..." if not link.awaiting().is_empty() else ""
			return "JOINED   confirmed %d   predicting %+d   remote -%d ticks%s\n  net %s" % [
				link.outcome_world().tick,
				link.predicted_world().tick - link.outcome_world().tick,
				level.tuning.interpolation_delay_ticks,
				waiting,
				link.net_stats.describe(),
			]
	return "LOCAL   one machine, no network"

func _describe_shelter(zone: ZoneDef) -> String:
	if zone == null or not zone.grants_safety():
		return "none"
	var parts: PackedStringArray = PackedStringArray()
	parts.append("%.1fs" % zone.safe_duration_seconds if zone.safety_is_timed() else "no timer")
	if zone.safe_ends_on_pickup:
		parts.append("ends on pickup")
	return " + ".join(parts)

func _shelter_remaining(actor: SimEntity) -> String:
	if actor.safe_ticks_remaining == SimEntity.SAFE_UNLIMITED:
		return ""
	return " %.1fs" % SimWorld.ticks_to_seconds(actor.safe_ticks_remaining)

func _phase_name(phase: SimWorld.MatchPhase) -> String:
	return SimWorld.MatchPhase.keys()[phase]

# ---- input that is not a player's ----

func _unhandled_input(event: InputEvent) -> void:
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
	match key.keycode:
		KEY_F9:
			_guide.skip()
		KEY_F10:
			_return_to_menu("")
		KEY_ENTER, KEY_KP_ENTER:
			# Only the authority restarts a match; a guest is told it happened.
			if link.role != MatchLink.Role.GUEST \
					and link.outcome_world().match_phase == SimWorld.MatchPhase.MATCH_END:
				_rematch_asked = true
		KEY_F1:
			_debug_hud_visible = not _debug_hud_visible
		KEY_F5, KEY_F6, KEY_F7, KEY_F8:
			# The D3 team tell, one option a key, combinable (TeamTell.OPTIONS order:
			# marker, minimap, wristband, kid swap). Saved for next time.
			_toggle_tell(TeamTell.OPTIONS[key.keycode - KEY_F5])
		KEY_1:
			# Switching variant rebuilds the session. Only a local match can do
			# that - a host would be re-opening a port it already holds, and a
			# guest has no say over the rules. Debug builds only (PT6-6): in the
			# exe a stray 1 would restart the match under rules the Rules page
			# does not describe.
			if link.role == MatchLink.Role.LOCAL and OS.is_debug_build():
				_reset(GreyBoxLevel.SafeVariant.A)
		KEY_2:
			if link.role == MatchLink.Role.LOCAL and OS.is_debug_build():
				_reset(GreyBoxLevel.SafeVariant.B)
		KEY_F2:
			# Debug only. The real game is online - one player, one camera, one
			# mouse - so a second seat here is for watching two bodies while
			# tuning, never for how the game is played.
			_split_screen = not _split_screen
			_capture_mouse(not _split_screen)
			_build_seats()
		KEY_ESCAPE:
			if _split_screen:
				_capture_mouse(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED)
			elif not _results.visible and link.is_ready() and not _pause.is_rebinding():
				_set_paused(not _pause.is_open())
		KEY_F12:
			_capture_frame(FrameCapture.DEFAULT_PATH)
		KEY_F4:
			_show_paths = not _show_paths
			_draw_paths()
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
				link.lobby.note_fill(
					link.crew.fill_lobby(world, _seated_actors(), world.actor_ids().size()),
					link.crew.declined_reason
				)
			else:
				for actor_id: int in link.crew.actor_ids():
					link.crew.release(world, actor_id)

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
func _reset(variant: GreyBoxLevel.SafeVariant) -> void:
	for view: MeshInstance3D in _actor_views.values():
		view.queue_free()
	_actor_views.clear()
	_clear_animators()
	_view_heights.clear()
	_facings.clear()
	_body_opacity.clear()
	_banner.text = ""
	_start(variant)
