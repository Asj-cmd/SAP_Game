class_name MatchRender
extends RefCounted
## Draws the match for GameMain (moved out of it in PA-4, unchanged): places each
## body and bundle from the predicted and confirmed worlds, drives the figure
## animators, facings, wall nudges and body fades, the team tell and contact
## shadows, the event feedback and the debug route pips.

## The game scene; the state shared with the rest of the match lives there.
var main: GameMain = null

func _init(game: GameMain) -> void:
	main = game

## Edge of the cube a carriable is drawn as.
##
## Named because _view_offset needs it: the simulation treats a carriable as a
## POINT, so a mesh centred on that point buries half of itself in whatever the
## point is resting on.
const CASH_SIZE: float = 50.0

## A held bundle is drawn this far above the top of its carrier's head (see
## _hold_carried).
const CARRY_GAP: float = 12.0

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

## How long a released bundle takes to go from the hands onto its sim arc (P4-2).
const RELEASE_BLEND: float = 0.25
## Farthest an unmoved bundle is drawn down onto the floor under its point (PT15-9).
const SETTLE_REACH: float = 30.0

## Released-bundle blend (`_release_blend`): held last frame, gap, time left.
var _bundle_was_held: Dictionary[int, bool] = {}
var _release_gap: Dictionary[int, Vector3] = {}
var _release_left: Dictionary[int, float] = {}

## Loose-bundle tumble and bounce (P4-5): the spin/hop state, each bundle's drawn
## box in its own view space (the spin is about its middle), and where a
## tumbling bundle's resting point is drawn this frame (its contact shadow).
var _tumble: BundleTumble = BundleTumble.new()
var _bundle_boxes: Dictionary[int, AABB] = {}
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
## PT15-8: per body, the emote_tick and emote_id last seen in the confirmed world.
var _anim_emote_tick: Dictionary[int, int] = {}
var _anim_emote_id: Dictionary[int, int] = {}

## `--anim-log`: print every one-shot as it fires (who, which, sim time), to find
## the moment a follow sheet should catch.
var _anim_log: bool = OS.get_cmdline_user_args().has("--anim-log")

## `--tumble-log`: print a tumbling bundle's sim point and drawn base every frame (P4-5).
var _tumble_log: bool = OS.get_cmdline_user_args().has("--tumble-log")

## How far from a seized or freed body the actor who did it may be, to be
## animated reaching for it. Generous: the victim's last confirmed spot lags.
const INTERACT_REACH: float = 400.0

## Drawn height per actor's figure (its family member's), for the marker.
var _figure_heights: Dictionary[int, float] = {}

## Bot routes, drawn on request.
##
## Behaviour that cannot be seen gets diagnosed by staring at capsules and
## guessing - "the bot is stuck" becomes an argument about pathfinding when it
## is really about following. One marker per waypoint, and the one currently
## being steered towards is picked out, so the difference between a bad route
## and a bad follow is visible at a glance.
var _path_markers: Array[MeshInstance3D] = []
const NUDGE_LANDING: float = 6.0
const NUDGE_SEIZED: float = 12.0
var _fb_scores: Dictionary[StringName, int] = {}
var _fb_air: int = 0

## Draws a seat's own body see-through when the camera is pressed up against
## it (ChaseCamera.FADE_FROM). Presentation only.
func _fade_body(actor_id: int, view: Node3D, opacity: float) -> void:
	if absf(main._body_opacity.get(actor_id, 1.0) - opacity) < 0.01:
		return
	main._body_opacity[actor_id] = opacity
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
	var drawn: SimWorld = main.link.predicted_world()
	var truth: SimWorld = main.link.outcome_world()
	var mine: int = main._local_actor()
	var remote: bool = main.link.role == MatchLink.Role.GUEST

	# PT16-2: a body the match was started without (bots off, an empty seat) is
	# gone from the world; its drawn figure goes too, rather than standing frozen.
	for entity_id: int in main._actor_views:
		if not truth.has_entity(entity_id):
			main._actor_views[entity_id].visible = false

	for entity_id: int in truth.sorted_entity_ids():
		var entity: SimEntity = truth.entities[entity_id]
		var view: MeshInstance3D = main._actor_views.get(entity_id, null)
		if view == null:
			continue

		var target: Vector3
		if remote and entity_id != mine:
			target = main._remote_position(entity_id, entity.position)
		else:
			var local: SimEntity = drawn.get_entity(entity_id)
			target = local.position if local != null else entity.position
			var earlier: SimEntity = main._previous.get(entity_id, null)
			if earlier != null and earlier.position.distance_to(target) < GameMain.SNAP_DISTANCE:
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
		view.visible = not main._end.running and main._lineup_cast.is_empty()

	if not main._cameras.is_empty():
		# PT15-10: fall-off from the camera; left/right from the body its rig
		# follows (the own body, or the teammate a jailed player watches, PT15-7),
		# turned with the camera's yaw.
		var chase: ChaseCamera = main._cameras[0]
		main.audio.set_listener(chase.world_position(), chase.rig.position, chase.right())
		# PT15-11: indoors (a room's zone) or out (a yard, or no zone) at the body the
		# camera follows; the ambience holds a changed answer before it counts. The rig
		# sits at the body's feet: half a metre up keeps a landing dip or a floor-level
		# box edge from reading as outdoors.
		if main.audio.ambience != null:
			var zone: ZoneDef = truth.zone_at(chase.rig.position + Vector3(0.0, 50.0, 0.0))
			main.audio.ambience.set_indoors(zone != null and not zone.outdoor)
	var own_body: SimEntity = truth.get_entity(mine) if mine != SimEntity.NO_ENTITY else null
	main.audio.match_state(truth, own_body.team if own_body != null else &"")
	_feedback_scores(truth)
	# PT10-8: the tally sees every confirmed tick through the link (a frame can run
	# several), so every machine credits the same busts and rescues; this look
	# catches a snapshot jump and the first tick after a new link.
	if main.link != null and not main.link.on_confirmed_tick.is_valid():
		main.link.on_confirmed_tick = main._tally.observe
	main._tally.observe(truth)
	_play_captures(truth, mine)
	_animate(drawn, truth, mine, remote, delta)
	_hold_carried(truth)
	_pre_reach(mine)
	_update_tell(truth, mine)
	_place_contact_shadows(truth)
	_swing_doors(truth, delta)

## PT19-3: the doors open for the bodies as drawn this frame (their feet), and
## for the drawn-only capture stand-ins; never from sim state, so a guest's doors
## follow its own drawing with no network traffic.
func _swing_doors(truth: SimWorld, delta: float) -> void:
	if main._doors == null:
		return
	var feet: PackedVector3Array = PackedVector3Array()
	for entity_id: int in main._actor_views:
		var entity: SimEntity = truth.get_entity(entity_id)
		var view: MeshInstance3D = main._actor_views[entity_id]
		if entity == null or not view.visible or not entity.is_actor():
			continue
		feet.append(view.position - Vector3(0.0,
			main._view_heights.get(entity_id, GameMain.ACTOR_HEIGHT) * 0.5, 0.0))
	for extra: Node3D in main._shadow_extras:
		if is_instance_valid(extra) and extra.is_inside_tree() and extra.visible \
				and extra.has_meta(&"drawn_height"):
			feet.append(extra.global_position)
	main._doors.update(feet, delta)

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
	var sim_radius: float = main.level.tuning.actor_radius
	if entity.stance == SimEntity.Stance.CROUCHED:
		sim_radius *= MovementSystem.CROUCH_RADIUS_SCALE
	if not entity.is_captured:
		var feet: float = centre.y - sim_radius
		# PT18-2: as far as the pose being played reaches (a crouch's arms, a
		# throw's), and off a jamb's corner and a counter too (ContactShadows.body_reach).
		var animator: FigureAnimator = main._animators.get(entity_id, null)
		var reach: Vector3 = ContactShadows.clip_reach(animator.shown_clip()) if animator != null \
			else Vector3.ZERO
		var view: Node3D = main._actor_views.get(entity_id, null)
		wanted = ContactShadows.body_reach(collision, Vector3(centre.x, feet, centre.z), height,
			main.level.tuning.actor_radius, reach, view.basis if view != null else Basis.IDENTITY,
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
		if gap.length() < GameMain.SNAP_DISTANCE:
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
		main._bundle_base.erase(entity_id)
		_settle_unmoved(entity_id, entity, view, placed)
		return
	var spun: Basis = tumble[&"basis"]
	var rest: Basis = Basis(Vector3.UP, _tumble.yaw_of(entity_id))
	var box: AABB = _bundle_boxes.get(entity_id, AABB(Vector3(-CASH_SIZE, 0.0, -CASH_SIZE) * 0.5,
		Vector3(CASH_SIZE, CASH_SIZE * 0.5, CASH_SIZE)))
	var centre: Vector3 = box.get_center()
	var base: Vector3 = placed + Vector3(0.0, tumble[&"lift"], 0.0)
	var origin: Vector3 = base + rest * centre - spun * centre
	var reach: float = Vector2(box.size.x, box.size.z).length() * 0.5
	if not tumble[&"resting"] and main._contact_shadows != null:
		# PT18-2: the floor under the whole drawn footprint, not only its middle
		# (in an upstairs doorway the middle is over the wall below and the bundle
		# sank into the landing's floor beside it).
		var ground: float = main._contact_shadows.floor_under(placed - _view_offset(entity, 0.0), reach)
		if ground > -INF:
			var lowest: float = INF
			for corner: int in 8:
				lowest = minf(lowest, (origin + spun * box.get_endpoint(corner)).y)
			if lowest < ground:
				origin.y += ground - lowest
				base.y += ground - lowest
	# PT18-2: the drawn box out of the walls and jambs beside it (the sim's
	# bundle is a point, its drawing 50 cm across).
	if main._contact_shadows != null:
		var drawn: AABB = AABB(origin + spun * box.get_endpoint(0), Vector3.ZERO)
		for corner: int in range(1, 8):
			drawn = drawn.expand(origin + spun * box.get_endpoint(corner))
		var under: float = main._contact_shadows.floor_under(placed - _view_offset(entity, 0.0), reach)
		var push: Vector3 = main._contact_shadows.push_box_out(drawn, under if under > -INF else drawn.position.y,
			reach)
		origin += push
		base += push
	view.position = origin
	view.basis = spun
	main._bundle_base[entity_id] = base - _view_offset(entity, 0.0)
	if _tumble_log:
		print("tumble id=%d sim=(%.1f,%.1f,%.1f) drawn_base=(%.1f,%.1f,%.1f) lift=%.2f flight=%s resting=%s" % [
			entity_id, placed.x, placed.y, placed.z, base.x, base.y, base.z,
			base.y - placed.y, entity.in_flight, tumble[&"resting"]])

## A bundle that has never moved is drawn where the level put it, and the cash
## points are 20 over the upstairs floor (content the sim reads; untouched), so
## it hovered with its shadow under it (PT15-9). Draw it ON the floor below its
## point instead, never more than SETTLE_REACH down. Presentation only.
func _settle_unmoved(entity_id: int, entity: SimEntity, view: MeshInstance3D, placed: Vector3) -> void:
	if entity.is_held() or entity.in_flight or main._contact_shadows == null or _cash_model() == null:
		return
	var ground: float = main._contact_shadows.floor_below(placed)
	if ground == -INF or ground >= placed.y or placed.y - ground > SETTLE_REACH:
		return
	view.position.y = ground
	main._bundle_base[entity_id] = Vector3(placed.x, ground, placed.z)

## A disc on the floor under every drawn body and every loose bundle, and under
## the capture's stand-ins. Read from where things are DRAWN this frame; a held
## bundle has none (its carrier's covers it).
func _place_contact_shadows(truth: SimWorld) -> void:
	if main._contact_shadows == null:
		return
	var theme: ArtTheme = ArtTheme.current()
	main._contact_shadows.begin()
	for entity_id: int in main._actor_views:
		var entity: SimEntity = truth.get_entity(entity_id)
		var view: MeshInstance3D = main._actor_views[entity_id]
		if entity == null or not view.visible:
			continue
		if entity.is_actor():
			var tall: float = _figure_heights.get(entity_id, GameMain.ACTOR_HEIGHT)
			var feet: Vector3 = view.position - Vector3(0.0, main._view_heights.get(entity_id, GameMain.ACTOR_HEIGHT) * 0.5, 0.0)
			main._contact_shadows.add(feet, theme.contact_shadow_radius * tall / GameMain.ACTOR_HEIGHT)
		elif entity.is_carriable() and not entity.is_held():
			main._contact_shadows.add(main._bundle_base.get(entity_id, view.position - _view_offset(entity, 0.0)),
				theme.contact_shadow_bundle_radius)
	for extra: Node3D in main._shadow_extras:
		if is_instance_valid(extra) and extra.is_inside_tree() and extra.visible:
			main._contact_shadows.add(extra.global_position, float(extra.get_meta(&"shadow_radius",
				theme.contact_shadow_radius)))
	main._contact_shadows.finish()

## Hands the team tell's overlay (marker, minimap) the bodies as drawn this
## frame, and turns its map for this machine's team. Your team is read from the
## confirmed world, like every other outcome.
func _update_tell(truth: SimWorld, mine: int) -> void:
	if main._tell_overlay == null:
		return
	var me: SimEntity = truth.get_entity(mine)
	var team: StringName = me.team if me != null else &""
	if team != main._tell_team and team != &"":
		main._tell_team = team
		main._tell_overlay.set_level(MinimapOutline.build(main.level))
	main._tell_overlay.own_team = team
	# PT5-2: loose cash from the confirmed world, the family names, and the big
	# map while the map key is held (never while a menu has the keyboard).
	var loose: Array[Vector3] = []
	for entity: SimEntity in truth.entities.values():
		if entity.is_carriable() and not entity.is_held():
			loose.append(entity.position)
	main._tell_overlay.loose_cash = loose
	for each: TeamDef in main.level.teams:
		main._tell_overlay.names[each.id] = FamilyNames.name_of(each.id)
	main._tell_overlay.big = (LocalPlayerInput.action_held(&"map") or main._capture_map) \
		and (main._pause == null or not main._pause.is_open())
	main._tell_overlay.camera = main._active_camera()
	# PT6-2: the lineup and the end sequence show their own camera, but the marks
	# would be placed through the chase camera (still turning with the mouse).
	main._tell_overlay.marks_hidden = main._lineup.active or (main._end != null and main._end.running)
	# PT6-8: edge arrows toward a jailed teammate or a thief with our cash.
	main._tell_overlay.arrow_ids = TeamTellOverlay.arrow_targets(truth, mine)
	var bodies: Array[TeamTellOverlay.Body] = []
	var theme: ArtTheme = ArtTheme.current()
	for entity_id: int in main._actor_views:
		var entity: SimEntity = truth.get_entity(entity_id)
		if entity == null or not entity.is_actor():
			continue
		var view: MeshInstance3D = main._actor_views[entity_id]
		var body: TeamTellOverlay.Body = TeamTellOverlay.Body.new()
		body.id = entity_id
		body.feet = view.position - Vector3(0.0, main._view_heights.get(entity_id, GameMain.ACTOR_HEIGHT) * 0.5, 0.0)
		body.height = _figure_heights.get(entity_id, GameMain.ACTOR_HEIGHT)
		body.team = entity.team
		body.mine = entity_id == mine
		# The member as drawn (kid swap honoured, like the figures) and the drawn
		# facing, for the minimap pointer (PT4-5).
		var member: FamilyMember = theme.member_of(entity.team, entity.slot)
		body.member = member.id if member != null else &""
		body.heading = main._facings.get(entity_id, view.rotation.y)
		if main._posing_chase and body.mine:
			# A chase capture: the map follows the stand-in, as play would.
			body.feet = main._posing_feet
			body.heading = main._posing_yaw
		bodies.append(body)
	bodies.append_array(main._tell_extras)
	main._tell_overlay.bodies = bodies

## Flips one team-tell option (F5-F8, the menu) and redraws whatever it changes:
## the wristband and the kid swap are on the figures, so those rebuild them.
func _toggle_tell(option: StringName) -> void:
	var tell: TeamTell = TeamTell.current()
	tell.toggle(option)
	if option == &"wristband" or option == &"kid_swap":
		_rebuild_views()
		main._previous = main._snapshot()
	# PT8-5: the F5-F8 line is debug text, shown only with the debug HUD on.
	if not main._debug_hud_visible:
		return
	main._banner.text = "Team tell: %s" % tell.describe()
	main.get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if main._banner.text.begins_with("Team tell:"):
			main._banner.text = "")

## Drives every figure's animation (FigureAnimator, P2-3) after the bodies have
## been placed. Motion (stance, airborne, speed) comes from the world the body is
## DRAWN from: the predicted one for your own body, the confirmed one for every
## other (a guest's remote bodies have no prediction). Carrying and captured are
## outcomes and always come from the confirmed world.
##
## One-shots are spotted from changes in that confirmed state between frames,
## never from drawn positions: a bundle let go and flying sideways is a throw; an
## actor that becomes captured was seized by the captor the tally credits
## (`_play_captures`, PT15-1), one released before its sentence ran out was freed
## by the nearest teammate.
func _animate(drawn: SimWorld, truth: SimWorld, mine: int, remote: bool, delta: float) -> void:
	if main._animators.is_empty():
		return
	var move_speed: float = main.level.tuning.move_speed
	# Before a raid the sim holds the bodies unstepped, so nothing has set their
	# is_grounded: they stand, they do not fall (PT28-3).
	var placed: bool = truth.match_phase == SimWorld.MatchPhase.WAITING \
		or truth.match_phase == SimWorld.MatchPhase.COUNTDOWN
	var seized: Array[int] = []
	var freed: Array[int] = []
	for entity_id: int in main._animators:
		var entity: SimEntity = truth.get_entity(entity_id)
		if entity == null:
			continue
		var motion: SimEntity = entity
		if not remote or entity_id == mine:
			var local: SimEntity = drawn.get_entity(entity_id)
			if local != null:
				motion = local
		var animator: FigureAnimator = main._animators[entity_id]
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
				main.audio.play(&"drop", entity.position, entity_id == mine)
				if _anim_log:
					print("anim drop  %s:%d  t=%.1f" % [entity.team, entity.slot,
						truth.tick * SimWorld.SECONDS_PER_TICK])
		if was_carrying == SimEntity.NO_ENTITY and entity.is_carrying():
			main._anim_fired[&"grab"] = entity_id
			main.audio.play(&"grab", entity.position, entity_id == mine)
			var ground: ZoneDef = truth.zone_at(entity.position)
			if ground != null and ground.owner_team != &"" and ground.owner_team != entity.team:
				main.feedback.add_line(Words.fill(&"took", "%s took cash", [_who_text(entity, mine)]),
					_who_tint(entity))
			if _anim_log:
				print("anim grab  %s:%d  t=%.1f" % [entity.team, entity.slot,
					truth.tick * SimWorld.SECONDS_PER_TICK])
		_anim_carrying[entity_id] = entity.carrying_id
		var was_captured: bool = _anim_captured.get(entity_id, entity.is_captured)
		if entity.is_captured and not was_captured:
			seized.append(entity_id)
			# `--capture-follow=on:jailed` follows the one seized, not the seizer.
			main._anim_fired[&"jailed"] = entity_id
		elif was_captured and not entity.is_captured and _anim_sentence.get(entity_id, 0) > 1:
			freed.append(entity_id)
		_anim_captured[entity_id] = entity.is_captured
		_anim_sentence[entity_id] = entity.capture_ticks_remaining
		if entity_id == mine:
			if motion.is_grounded or placed:
				if _fb_air > 8 and not entity.is_captured and not main._cameras.is_empty():
					main._cameras[0].nudge(NUDGE_LANDING)
				_fb_air = 0
			else:
				_fb_air += 1
		# Sneaking (PT6-5): a crouched body's footsteps are silent.
		var silent: bool = motion.stance == SimEntity.Stance.CROUCHED \
			and GameModeDef.rule_of(truth.mode) == GameModeDef.CrouchRule.SNEAK
		main.audio.body(entity_id, motion.position, motion.is_grounded or placed,
			not entity.is_captured and motion.velocity.length() > 1.0, entity_id == mine, silent)
		animator.update(motion, entity.is_carrying(), entity.is_captured, move_speed, delta,
			main.level.tuning.crouch_speed_scale, placed)
		_emote(animator, entity)
	for victim: int in seized:
		# The jail sound, the seize thump and the captor's reach are played from the
		# tally's capture records (`_play_captures`, PT15-1), once per bust.
		_feedback_body(truth, victim, mine, true)
	for victim: int in freed:
		_act_nearest(truth, victim, true)
		_feedback_body(truth, victim, mine, false)
	_spot_carriers(truth, mine)
	_bundle_landings(truth)
	for entity_id: int in main._animators:
		var seen: SimEntity = truth.get_entity(entity_id)
		if seen != null:
			_anim_last_seen[entity_id] = seen.position

## PT15-8: an emote plays when the CONFIRMED world gives a body a new emote_tick
## with an emote set (host and guests alike, a guest's own body too), and stops
## when the sim clears it (moved, jumped, seized, or its length ran out).
func _emote(animator: FigureAnimator, entity: SimEntity) -> void:
	var seen_tick: int = _anim_emote_tick.get(entity.id, entity.emote_tick)
	if entity.emote_id != SimEntity.NO_EMOTE and entity.emote_tick != seen_tick:
		animator.act(FigureAnimator.emote_clip(entity.emote_id))
		main._anim_fired[&"emote"] = entity.id
		if _anim_log:
			print("anim emote %d  %s:%d" % [entity.emote_id, entity.team, entity.slot])
	elif entity.emote_id == SimEntity.NO_EMOTE and _anim_emote_id.get(entity.id, SimEntity.NO_EMOTE) != SimEntity.NO_EMOTE:
		animator.stop_emote()
	_anim_emote_tick[entity.id] = entity.emote_tick
	_anim_emote_id[entity.id] = entity.emote_id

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
			main.audio.play(&"bundle_land", bundle.position)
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
			noticed_within = minf(SPOTTED_DISTANCE, main.level.tuning.sneak_notice_distance)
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
		if main._animators.has(carrier_id):
			main._animators[carrier_id].startle()
		if carrier_id == mine and not main._cameras.is_empty():
			main._cameras[0].nudge(NUDGE_LANDING)
		if carrier_id == mine or spotter == mine:
			main.audio.play_flat(&"spotted")
		if _anim_log:
			print("anim spotted  %s:%d by %d  t=%.1f" % [carrier.team, carrier.slot, spotter,
				truth.tick * SimWorld.SECONDS_PER_TICK])

## Who an event line names, by the one naming rule (PT18-1, `FamilyLineup.
## player_text` through the lobby roster): "Sam", "Sam (you)", "Daughter (bot)".
## The line is tinted in the family's colour (`_who_tint`), which says the side.
func _who_text(entity: SimEntity, _mine: int) -> String:
	var roster: Array[String] = main._roster_of(entity.team)
	if entity.slot >= 0 and entity.slot < roster.size():
		return roster[entity.slot]
	var words: Array[String] = FamilyLineup.slot_words(entity.team, entity.slot + 1)
	return FamilyLineup.player_text(words[entity.slot] if entity.slot >= 0 and entity.slot < words.size()
		else "Player", "", false, entity.is_bot)

## The family colour an event line about `entity` is drawn in (PT18-1).
func _who_tint(entity: SimEntity) -> Color:
	return ArtTheme.current().family_colours.get(entity.team, Color.WHITE)

## Event line, puff, and for your own body the cut and the camera nudge (P5-4).
func _feedback_body(truth: SimWorld, victim: int, mine: int, caught: bool) -> void:
	var entity: SimEntity = truth.get_entity(victim)
	if entity == null:
		return
	var own: bool = victim == mine
	var who: String = _who_text(entity, mine)
	# Words from words.cfg (PT6-7): "You got busted" / "<who> busted out".
	if own:
		main.feedback.add_line(Words.say(&"busted_you", "You were caught") if caught
			else Words.say(&"freed_you", "You were freed"))
	else:
		main.feedback.add_line(Words.fill(&"busted", "%s was caught", [who]) if caught
			else Words.fill(&"freed", "%s was freed", [who]), _who_tint(entity))
	var at: Vector3 = _anim_last_seen.get(victim, entity.position) if caught else entity.position
	main.feedback.puff(main, at, GameFeedback.PUFF_COUNT if caught else GameFeedback.PUFF_COUNT_SMALL)
	if own:
		main.feedback.cut(GameFeedback.CUT_SECONDS_SEIZED if caught else GameFeedback.CUT_SECONDS_FREED)
		if caught and not main._cameras.is_empty():
			main._cameras[0].nudge(NUDGE_SEIZED)

## "<family> stashed cash" (words.cfg) when a team's score rises.
func _feedback_scores(truth: SimWorld) -> void:
	for team_id: StringName in truth.teams:
		var score: int = truth.score_for(team_id)
		if _fb_scores.has(team_id) and score > _fb_scores[team_id]:
			main.feedback.add_line(Words.fill(&"stashed", "%s banked cash", [FamilyNames.name_of(team_id)]))
		_fb_scores[team_id] = score

## Plays `interact` on the actor nearest `victim` (where it was last drawn) on
## its own team (`ally`, a free) or the other (a seize), within reach.
func _act_nearest(truth: SimWorld, victim: int, ally: bool) -> void:
	var who: SimEntity = truth.get_entity(victim)
	var at: Vector3 = _anim_last_seen.get(victim, who.position if who != null else Vector3.ZERO)
	var best: int = SimEntity.NO_ENTITY
	var best_distance: float = INTERACT_REACH
	for entity_id: int in main._animators:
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

## Every capture the tally saw since the last frame (PT15-1), each once: the jail
## "boink" where the victim was caught (PT2-4: it is already in jail in `truth`, so
## the captor hears it too; full level for the local victim), the seize thump at
## the captor the tally credits with the bust (at the catch spot when nobody is
## credited; full level when the captor or the victim is mine), and the captor's
## `interact` one-shot. Every machine's tally sees the same confirmed ticks, so all
## of them credit the same captor.
func _play_captures(truth: SimWorld, mine: int) -> void:
	for record: Dictionary in main._tally.take_captures():
		var victim: int = int(record[&"victim"])
		var captor: int = int(record[&"captor"])
		var at: Vector3 = record[&"at"]
		main.audio.play(&"jailed", at, victim == mine)
		var thump_at: Vector3 = at
		var seizer: SimEntity = truth.get_entity(captor) if captor != SimEntity.NO_ENTITY else null
		if seizer != null:
			thump_at = seizer.position
		main.audio.play(&"seize", thump_at, victim == mine or (seizer != null and captor == mine))
		if seizer != null and main._animators.has(captor):
			_act_anim(truth, captor, &"seize")

## Fires a one-shot on `entity_id`'s figure: `throw`, or `seize` / `free` (both
## play `interact`), with its sound at the actor. Logged under --anim-log.
func _act(truth: SimWorld, entity_id: int, what: StringName) -> void:
	_act_anim(truth, entity_id, what)
	var actor: SimEntity = truth.get_entity(entity_id)
	if actor != null:
		main.audio.play(what, actor.position, entity_id == main._local_actor())

## The one-shot of `_act` without its sound.
func _act_anim(truth: SimWorld, entity_id: int, what: StringName) -> void:
	# PT16-3: a guest's own seize / free already reached on the press.
	if what == &"throw" or not _pre_reach_fresh(entity_id):
		main._animators[entity_id].act(&"throw" if what == &"throw" else &"interact")
	main._anim_fired[what] = entity_id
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
		var view: MeshInstance3D = main._actor_views.get(entity_id, null)
		var carrier: MeshInstance3D = main._actor_views.get(entity.carried_by, null)
		if view == null or carrier == null:
			continue
		view.rotation = Vector3(0.0, main._facings.get(entity.carried_by, 0.0), 0.0)
		# An animated figure holds it up on its palms (PT11-1, CarryIK): the
		# bundle's bottom (its origin) sits where this frame's solve put it.
		var animator: FigureAnimator = main._animators.get(entity.carried_by, null)
		if animator != null:
			var on_palms: Vector3 = animator.bundle_point()
			if on_palms != Vector3.INF:
				view.position = on_palms
				continue
		# The carrier's view sits at the middle of the height drawn for it, so
		# half that height up is the top of its head, crouched or not.
		var drawn: float = main._view_heights.get(entity.carried_by, GameMain.ACTOR_HEIGHT)
		view.position = carrier.position + Vector3(0.0, drawn * 0.5 + CARRY_GAP, 0.0)

## The animation-on-input half of the split (PT16-3; it replaces a yellow ball
## drawn over the head while waiting).
##
## A guest's seize or free starts its `interact` reach the instant the command
## is issued, before the host answers - which covers the latency on an outcome
## without ever predicting one. The confirmed bust or rescue then does not fire
## the reach again on this body (`PRE_REACH_HOLD`). Empty on a host, which has
## nothing to wait for.
func _pre_reach(mine: int) -> void:
	if not main._animators.has(mine):
		return
	var newest: SimCommand = null
	for command: SimCommand in main.link.awaiting():
		if command.actor_id == mine and (command.kind == CaptureCommand.KIND_CAPTURE
				or command.kind == CaptureCommand.KIND_RELEASE):
			newest = command
	if newest == null or newest == _pre_reached:
		return
	_pre_reached = newest
	_pre_reached_ms = Time.get_ticks_msec()
	main._animators[mine].act(&"interact")

## The last waiting seize / free `_pre_reach` played, and when (msec).
var _pre_reached: SimCommand = null
var _pre_reached_ms: int = -100000
## How long after a pre-reach the confirmed seize / free leaves this body's
## reach alone: longer than a round trip, shorter than the clip.
const PRE_REACH_HOLD_MS: int = 700

func _pre_reach_fresh(entity_id: int) -> bool:
	return entity_id == main._local_actor() \
		and Time.get_ticks_msec() - _pre_reached_ms < PRE_REACH_HOLD_MS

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
	if travel.length() < FACE_MIN_SPEED * delta or travel.length() > GameMain.SNAP_DISTANCE:
		return
	var wanted: float = atan2(travel.x, travel.z)
	var now: float = main._facings.get(entity_id, wanted)
	# Shortest way round, so crossing the -PI seam does not spin the long way.
	var gap: float = wrapf(wanted - now, -PI, PI)
	var turned: float = wrapf(now + gap * minf(1.0, FACE_RATE * delta), -PI, PI)
	main._facings[entity_id] = turned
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
	var radius: float = main.level.tuning.actor_radius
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
		return GameMain.ACTOR_HEIGHT
	var wanted: float = GameMain.ACTOR_HEIGHT
	if entity.is_actor() and entity.stance == SimEntity.Stance.CROUCHED:
		wanted = GameMain.ACTOR_HEIGHT * CROUCH_VIEW_SCALE
	var current: float = main._view_heights.get(entity_id, wanted)
	# Exponential ease, framerate-independent: the same motion at 30 fps and
	# 144, rather than a per-frame fraction that is faster on a better machine.
	var eased: float = current + (wanted - current) * minf(
		1.0, CROUCH_VIEW_SPEED * delta)
	if absf(wanted - eased) < 0.5:
		eased = wanted
	main._view_heights[entity_id] = eased
	body.height = eased
	# A capsule's height includes its two hemispherical caps, so the radius has
	# to come down with it or Godot clamps the height and the crouch stops
	# short of what was asked for.
	body.radius = minf(main.level.tuning.actor_radius, eased * 0.5)

	# A MODEL PARENTED TO THIS VIEW DOES NOT FOLLOW THE MESH. Resizing a
	# CapsuleMesh changes the shape this node draws and nothing about its
	# children, so a character model kept its full height while the offset
	# below dropped it - which read as the body sinking knee-deep into the
	# floor rather than ducking. Scaling the NODE squashes the model with it.
	#
	# Vertical only. A crouching body gets shorter, not narrower; scaling all
	# three axes would pinch it inward and make it read as shrinking.
	var squash: float = eased / GameMain.ACTOR_HEIGHT
	if main._animators.has(entity_id):
		# An animated figure crouches by its own pose (crouch_* clips), so it is
		# not squashed; it stands with its feet on the sim's feet, which are half
		# the drawn height below the view (_view_offset), crouched or not. The
		# landing settle (P4-2) dips it a few units for a moment after a landing;
		# the view itself, its contact shadow and the camera do not move.
		# A jail hop (P4-3) lifts it the same way: drawn only, the sim's body
		# stays on the holding spot, and so do its shadow and the camera.
		# The spotted startle (PT2-2) lifts it and leans it back about the feet
		# (forward is local +z, so back is a negative x turn); drawn only too.
		var figure_anim: FigureAnimator = main._animators[entity_id]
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
		member = theme.member_of(team, slot)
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
		if member != null else GameMain.ACTOR_HEIGHT)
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
		float(posed.get_meta(&"drawn_height", GameMain.ACTOR_HEIGHT)))
	if carry == null:
		return
	carry.apply(1.0)
	var at: Vector3 = carry.base_point()
	if at == Vector3.INF:
		return
	var prop: Node3D = _cash_model().instantiate() as Node3D
	ArtTheme.current().dress(prop, ArtTheme.current().cash)
	main.add_child(prop)
	prop.position = at
	prop.rotation = Vector3(0.0, posed.rotation.y, 0.0)

func _cash_model() -> PackedScene:
	if not _cash_looked:
		_cash_looked = true
		if ResourceLoader.exists(GameMain.CASH_MODEL):
			_cash_scene = load(GameMain.CASH_MODEL) as PackedScene
	return _cash_scene

func _clear_animators() -> void:
	main._animators.clear()
	_anim_carrying.clear()
	_bundle_flying.clear()
	_bundle_held.clear()
	_bundle_let_go.clear()
	_anim_captured.clear()
	_anim_sentence.clear()
	_anim_last_seen.clear()
	_anim_emote_tick.clear()
	_anim_emote_id.clear()
	_spotted_bundle.clear()
	_spotted_tick.clear()
	_fb_scores.clear()
	_fb_air = 0
	main.feedback.clear_lines()
	# The loose-bundle tumble state goes with the views it drew (P4-5).
	_tumble = BundleTumble.new()
	_bundle_boxes.clear()
	main._bundle_base.clear()

## The Kid Swap the bodies were last built with (PT15-2): GameMain rebuilds them
## when the match's changes.
var kid_swap_drawn: bool = false

func _rebuild_views() -> void:
	kid_swap_drawn = TeamTell.active_kid_swap()
	for view: MeshInstance3D in main._actor_views.values():
		view.queue_free()
	main._actor_views.clear()
	_clear_animators()
	main._view_heights.clear()
	main._facings.clear()
	main._body_opacity.clear()
	_figure_heights.clear()

	var theme: ArtTheme = ArtTheme.current()
	for entity_id: int in main.world.sorted_entity_ids():
		var entity: SimEntity = main.world.entities[entity_id]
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
			body.radius = main.level.tuning.actor_radius
			body.height = GameMain.ACTOR_HEIGHT
			view.mesh = body
			# Whatever the model came with, it is drawn in the theme's one
			# figure material (STYLE.md §2.3), a copy per body for the fade.
			var art: Node3D = _figure_instance(entity.team, null, entity.slot)
			if art != null:
				_figure_heights[entity_id] = float(art.get_meta(&"drawn_height", GameMain.ACTOR_HEIGHT))
				# The model's origin is its FEET and the capsule's is its
				# middle, so the figure drops half a body to stand in it.
				art.position = Vector3(0.0, -GameMain.ACTOR_HEIGHT * 0.5, 0.0)
				view.add_child(art)
				# The holder's one child is the shaped model (_figure_instance).
				var animator: FigureAnimator = FigureAnimator.attach(art.get_child(0) as Node3D)
				if animator != null:
					main._animators[entity_id] = animator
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
		main.add_child(view)
		main._actor_views[entity_id] = view

## Draws every bot's current route as a line of pips.
##
## Only the authority has directors to ask - a guest sees bots as ordinary
## remote players and has no idea what they intend, which is the point.
func _draw_paths() -> void:
	var wanted: int = 0
	if main._show_paths and main.link != null and main.link.crew != null:
		for actor_id: int in main.link.crew.actor_ids():
			var director: BotDirector = main.link.crew.director_for(actor_id)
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
		main.add_child(pip)
		_path_markers.append(pip)
	return _path_markers[index]

func _flat(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	return material
