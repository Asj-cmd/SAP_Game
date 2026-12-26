extends SceneTree
## The BAKED grey-box arena must pass the load gate and be playable, in BOTH
## safe-room configurations. See godot/CLAUDE.md.
##
## This is the guard on the blockout pipeline: the level is authored visually
## and baked, so nothing stops a dragged box from sealing a doorway. The gate
## catches that, and this suite is what runs the gate.
##
##   godot --headless --path godot --script res://tests/match_level_test.gd
##
## Not a test of the level's data - §7's gate is the decision under test, and
## shipped content that cannot load is the failure it exists to prevent. It
## also drives the sim the way the slice does, so "the grey box runs" is a
## claim with evidence rather than a screenshot nobody kept.

const EXPECTED_CHECKS: int = 188 # +23 PT26-1 maps, +4 PT28-2 the house's starts and end scenes
## PT10-6: rugs and doormats in the baked house (both houses), one row each.
const RUG_COUNT: int = 28

var _passed: int = 0
var _failed: int = 0
var _failures: PackedStringArray = PackedStringArray()

func _initialize() -> void:
	print("=== Grey-box level ===")
	_test_both_variants_load()
	_test_playable()
	_test_spawn_lineup()
	_test_house_starts_unmoved()
	_test_tuning_tracks_defaults()
	_test_minimap_outline()
	_test_rug_gaps()
	_test_real_sizes()
	_test_doorway_zones()
	_test_menu_world()
	_test_maps()
	_test_host_switches_map()

	if _passed + _failed != EXPECTED_CHECKS:
		_failed += 1
		_failures.append("harness: ran %d checks, expected %d - a case was skipped"
			% [_passed + _failed, EXPECTED_CHECKS])
	print("\n%d passed, %d failed" % [_passed, _failed])
	if _failed > 0:
		print("\nFAILURES:")
		for failure: String in _failures:
			print("  - %s" % failure)
	quit(1 if _failed > 0 else 0)

## PT26-1: the list of maps. House is first and the default, and what any unknown
## id or index gives; a map this build has no file for plays House.
func _test_maps() -> void:
	_check("maps/House is first and the default",
		[MatchLevel.MAPS[0]["id"], MatchLevel.DEFAULT_MAP], ["house", 0])
	_check("maps/House is the baked house", MatchLevel.map_path(0), MatchLevel.LEVEL_PATH)
	_check("maps/House is always there", MatchLevel.maps_available().has(0), true)
	var suburban: String = "res://content/levels/suburban.tres"
	for case: Array in [["house", 0, MatchLevel.LEVEL_PATH], ["suburban", 1, suburban],
			[" Suburban ", 1, suburban], ["castle", 0, MatchLevel.LEVEL_PATH], ["", 0, MatchLevel.LEVEL_PATH]]:
		var index: int = MatchLevel.map_named(case[0])
		_check("maps/id '%s'" % case[0], [index, MatchLevel.map_path(index)], [case[1], case[2]])
	for index: int in [-1, 9]:
		_check("maps/index %d is House" % index, [MatchLevel.map_path(index), MatchLevel.playable_map(index)],
			[MatchLevel.LEVEL_PATH, 0])
	_check("maps/a map without its file plays House", MatchLevel.playable_map(1),
		1 if ResourceLoader.exists(suburban) else 0)
	_check("maps/a level says which map it is", MatchLevel.new().map_index, 0)

## PT26-1: a host and a guest over the loopback transport, both on one map (the
## house, labelled as map 1); the host switches to House in the open lobby. The
## guest must ask to rejoin on House, and joining again gives it its own body back.
func _test_host_switches_map() -> void:
	MatchLink.threaded_bots = false
	var old: MatchLevel = MatchLevel.new()
	old.map_index = 1
	var host: MatchLink = MatchLink.host(old, _link_world(old), true, "loopback", "", "map-host")
	host.seat_local("Host", 1)
	host.set_bots(true)
	var code: String = "loopback:" + (host.transport as LoopbackTransport)._token
	var guest: MatchLink = _map_guest(old, code)
	_settle(host, guest)
	var body: int = guest.actor_id
	_check("switch/the guest is seated on the host's map", [guest.is_ready(), guest.rejoin_team_size], [true, 0])
	_check("switch/the guest's lobby shows it", guest.map_index(), 1)

	var next: MatchLevel = MatchLevel.new()
	var world: SimWorld = _link_world(next)
	var tick: int = host.outcome_world().tick
	var bots: int = host.crew.count()
	_check("switch/a guest may not", guest.switch_level(next, world), false)
	_check("switch/the host may", host.switch_level(next, world), true)
	_check("switch/on the new world, at the old tick", [host.outcome_world() == world, world.tick], [true, tick])
	_check("switch/the host keeps its member", world.get_entity(host.actor_id).slot, 1)
	_check("switch/as many bots as before", [host.crew.count(), bots], [bots, 4])
	_settle(host, guest)
	_check("switch/the guest asks to rejoin there", [guest.rejoin_team_size, guest.rejoin_map, guest.failure],
		[next.mode.team_size, 0, ""])
	guest.close()

	var again: MatchLink = _map_guest(next, code)
	_settle(host, again)
	_check("switch/it gets its own body back", [again.actor_id, again.rejoin_team_size], [body, 0])
	_check("switch/and plays the host's world", [again.outcome_world().tick, again.outcome_world().state_hash()],
		[world.tick, world.state_hash()])
	host.start_from_lobby()
	_check("switch/refused once the match starts", host.switch_level(old, _link_world(old)), false)
	again.close()
	host.close()

func _map_guest(level: MatchLevel, code: String) -> MatchLink:
	var worlds: Array[SimWorld] = [_link_world(level), _link_world(level), _link_world(level)]
	return MatchLink.guest(level, worlds, "loopback", code, "map-guest")

## Enough frames for the join, the seat and the lobby state to cross.
func _settle(host: MatchLink, guest: MatchLink) -> void:
	for i: int in 5:
		host.poll_network()
		host.advance([] as Array[SimCommand])
		guest.poll_network()
		if guest.rejoin_team_size > 0:
			return
		guest.advance([] as Array[SimCommand])

func _link_world(level: MatchLevel) -> SimWorld:
	var world: SimWorld = SimWorld.new(20260802)
	world.configure(level.mode, level.tuning, level.zones, level.teams, level.collision, level.surface)
	world.add_system(MovementSystem.new())
	world.add_system(MatchFlowSystem.new())
	world.populate_roster()
	return world

## PT4-4: the minimap's outline, from the baked level.
func _test_minimap_outline() -> void:
	var level: MatchLevel = MatchLevel.new()
	var outline: MinimapOutline = MinimapOutline.build(level)
	_check("map/two houses", outline.houses.size(), 2)
	var outside: PackedStringArray = PackedStringArray()
	for house: Rect2 in outline.houses:
		if not outline.lot.encloses(house):
			outside.append(str(house))
	_check("map/houses inside the lot", ", ".join(outside), "")
	_check("map/the fence has panels", outline.fence_panels.size() > 0, true)
	# A gate is an opening strictly inside the lot's length, not only its ends.
	var inner_gates: int = 0
	for gate: Vector2 in outline.gates:
		if gate.x > outline.lot.position.y + 1.0 and gate.y < outline.lot.end.y - 1.0:
			inner_gates += 1
	_check("map/the fence has a gate", inner_gates >= 1, true)
	var again: MinimapOutline = MinimapOutline.build(MatchLevel.new())
	_check("map/same outline on a second build",
		[again.lot, again.houses, again.yards, again.fence_panels, again.gates],
		[outline.lot, outline.houses, outline.yards, outline.fence_panels, outline.gates])

## PT10-6: every rug and mat in both houses against the floor DRAWN under it, one
## row each. The floor is found here, not asked of the dresser: the blocker whose
## top the rug's base stands on; on the lot ground the shell draws the ground
## floor ShellBuilder.GROUND_LIFT over it, on a slab the floor is the slab top.
## The piece is built as the game builds it and measured. Each row: its lowest
## flat top at least 1.5 over the floor, every layer's top 0.6 over the one under
## it, every top 0.3 clear of the contact-shadow disc (ContactShadows.LIFT over
## the slab), and its edge reaching down to the floor (no gap under it).
func _test_rug_gaps() -> void:
	var level: MatchLevel = MatchLevel.new()
	var blockers: Array[AABB] = level.collision.blockers
	var ground: AABB = WorldBackdrop.widest_blocker(blockers)
	var theme: ArtTheme = ArtTheme.current()
	var count: int = 0
	for placement: PropPlacement in level.level.props:
		var model: String = String(placement.model)
		if not model.begins_with("rug/") and model != "doormat":
			continue
		count += 1
		var base: Vector3 = placement.box.get_center() if placement.box.size.x > 0.0 \
			else placement.box.position
		base.y = placement.box.position.y
		var under: AABB = AABB()
		var found: bool = false
		for box: AABB in blockers:
			if absf(box.end.y - base.y) < 0.5 and base.x >= box.position.x and base.x <= box.end.x \
					and base.z >= box.position.z and base.z <= box.end.z:
				under = box
				found = true
				if box == ground:
					break
		var floor_top: float = base.y + (ShellBuilder.GROUND_LIFT if under == ground else 0.0)
		var built: Node3D = FurnitureDresser.build([placement] as Array[PropPlacement], theme, false,
			ground.end.y)
		var drawn: AABB = FurnitureDresser._bounds(built, Transform3D.IDENTITY)
		built.free()
		var tops: Array[float] = []
		if model == "doormat":
			tops.append(drawn.end.y)
		else:
			for layer: Vector2 in FurnitureDresser.rug_layers(model.get_slice("/", 1),
					FurnitureDresser.floor_lift(base.y, ground.end.y)):
				tops.append(base.y + layer.y)
		var disc: float = base.y + ContactShadows.LIFT
		var problems: PackedStringArray = PackedStringArray()
		if not found:
			problems.append("stands on no blocker top")
		if tops[0] - floor_top < 1.5:
			problems.append("gap %.2f" % (tops[0] - floor_top))
		for i: int in range(1, tops.size()):
			if tops[i] - tops[i - 1] < 0.6 - 0.001:
				problems.append("layer %d only %.2f over the one under it" % [i, tops[i] - tops[i - 1]])
		for top: float in tops:
			if absf(top - disc) < 0.3:
				problems.append("top %.2f by the shadow disc" % top)
		if drawn.position.y > floor_top:
			problems.append("edge %.2f over the floor" % (drawn.position.y - floor_top))
		if absf(drawn.end.y - tops[tops.size() - 1]) > 0.01:
			problems.append("drawn top %.2f, layers say %.2f" % [drawn.end.y, tops[tops.size() - 1]])
		print("  %-10s at (%.0f, %.0f, %.0f): floor top %.1f, edge %.1f, lowest top %.1f, gap %.1f" % [
			model, base.x, base.y, base.z, floor_top, drawn.position.y, tops[0], tops[0] - floor_top])
		_check("rug/%s at (%.0f, %.0f, %.0f)" % [model, base.x, base.y, base.z], ", ".join(problems), "")
	_check("rug/count (rugs and mats in both houses)", count, RUG_COUNT)

## PT18-7: the imported furniture at real-world size. Each row: the .glb and its
## real width, height and depth in cm as the piece stands in the game (front +z,
## width along x; 0 = that axis not checked). Sketchfab rows are the real
## product's size (a 49" TV, a 24" vanity, a king bed ...); Poly Haven rows are
## Poly Haven's own published dimensions (api.polyhaven.com/info/<slug>). Every
## checked axis must be within 10 %: a wrong unit (x100) or a stretched piece
## fails.
const REAL_SIZES: Array[Array] = [
	["sketchfab/bed", Vector3(195, 0, 210)],
	["sketchfab/wardrobe", Vector3(180, 210, 60)],
	["sketchfab/kitchen_set", Vector3(0, 260, 0)],
	["sketchfab/fridge", Vector3(90, 178, 0)],
	["sketchfab/toilet", Vector3(45, 75, 65)],
	["sketchfab/bathtub", Vector3(170, 0, 80)],
	["sketchfab/vanity", Vector3(61, 0, 46)],
	["sketchfab/washer", Vector3(60, 85, 60)],
	["sketchfab/tv", Vector3(110, 64, 0)],
	["sketchfab/office_chair", Vector3(70, 100, 70)],
	["polyhaven/sofa_02", Vector3(180.7, 70.9, 81.8)],
	["polyhaven/mid_century_lounge_chair", Vector3(100.9, 119.0, 116.9)],
	["polyhaven/modern_arm_chair_01", Vector3(82.0, 102.3, 98.7)],
	["polyhaven/modern_coffee_table_01", Vector3(120.2, 39.0, 60.0)],
	["polyhaven/modern_ceiling_lamp_01", Vector3(43.2, 95.2, 43.2)],
	["polyhaven/ceiling_fan", Vector3(146.3, 51.6, 146.3)],
	# Published footprint 102 x 63 is the pillows spread out; the model's own is
	# 94 x 45, so only the height is held to it (as for the desk lamp's arm).
	["polyhaven/throw_pillows_01", Vector3(0, 45.0, 0)],
	["polyhaven/dining_table", Vector3(225.6, 87.7, 139.0)],
	["polyhaven/dining_chair_02", Vector3(43.4, 97.3, 57.6)],
	["polyhaven/metal_office_desk", Vector3(200.0, 78.8, 94.7)],
	["polyhaven/desk_lamp_arm_01", Vector3(0, 87.9, 0)],
	["polyhaven/steel_frame_shelves_01", Vector3(109.7, 214.1, 50.2)],
	["polyhaven/drawer_cabinet", Vector3(114.1, 188.1, 48.8)],
	["polyhaven/potted_plant_04", Vector3(17.0, 26.8, 18.6)],
	["polyhaven/wall_clock", Vector3(32.0, 32.0, 4.7)],
	["polyhaven/standing_picture_frame_01", Vector3(20.1, 25.0, 10.0)],
	["polyhaven/street_lamp_01", Vector3(70.4, 387.1, 38.6)],
	["polyhaven/outdoor_table_chair_set_01", Vector3(183.1, 85.9, 77.6)],
	["polyhaven/planter_box_01", Vector3(91.3, 41.4, 42.5)],
	# PT19-1. Real products: an 81 x 203 interior door leaf and its 101 x 210
	# frame, a 72" x 82" double entry door, a compact 27" dryer, a round woven
	# hamper, a mid-century nightstand, a 46 cm table lamp, a 165 cm floor lamp,
	# an 80 x 150 wall mirror, a monstera on a plant stand (height only), a 1.6
	# cu ft microwave, a two-slice toaster, a 240 L wheelie bin (its height and
	# depth; the lid and handle overhang its 58 cm body), a post-mount mailbox
	# (box top 120, box 48 long), a ceramic piggy bank, a 33 mm gold coin, a 31 mm
	# silver half dollar, a 26 mm copper coin, the boxes' own labelled sizes
	# (290 mm cube; the set stacks 85 high), a 6' folding table, a young maple and
	# the pack's trees at their own height, a mid-size sedan (184 wide without
	# mirrors). Poly Haven: the published sizes (shrub_03's are its four shrubs in
	# a row, so only the tallest's height).
	["sketchfab/door_interior_a", Vector3(81, 203, 0)],
	["sketchfab/door_interior_b", Vector3(81, 203, 0)],
	["sketchfab/door_frame_a", Vector3(101, 210, 0)],
	["sketchfab/door_frame_b", Vector3(101, 210, 0)],
	["sketchfab/doors_front_double", Vector3(183, 208, 0)],
	["sketchfab/dryer", Vector3(65, 85, 63)],
	["sketchfab/laundry_basket", Vector3(45, 50, 45)],
	["sketchfab/nightstand", Vector3(45, 55, 33)],
	["sketchfab/table_lamp_sf", Vector3(28, 46, 28)],
	["sketchfab/floor_lamp", Vector3(43, 165, 43)],
	["sketchfab/wall_mirror", Vector3(80, 150, 0)],
	["sketchfab/monstera", Vector3(0, 135, 0)],
	["sketchfab/microwave_sf", Vector3(55, 33, 47)],
	["sketchfab/toaster_sf", Vector3(29, 19, 16)],
	["sketchfab/wheelie_bin", Vector3(0, 107, 74)],
	["sketchfab/mailbox", Vector3(0, 120, 48)],
	["sketchfab/piggy_bank", Vector3(16, 18, 22)],
	["sketchfab/coin_gold", Vector3(3.3, 0, 3.3)],
	["sketchfab/coin_silver", Vector3(3.1, 0, 3.1)],
	["sketchfab/coin_copper", Vector3(2.6, 0, 2.6)],
	["sketchfab/cardboard_box", Vector3(29, 29, 29)],
	["sketchfab/cardboard_boxes", Vector3(0, 85, 0)],
	["sketchfab/folding_table", Vector3(183, 74, 76)],
	["sketchfab/tree_maple", Vector3(0, 600, 0)],
	["sketchfab/tree_lowpoly", Vector3(0, 900, 0)],
	["sketchfab/tree_lowpoly_b", Vector3(0, 850, 0)],
	["sketchfab/car_silver", Vector3(184, 145, 482)],
	["polyhaven/shrub_03", Vector3(0, 40.3, 0)],
	["polyhaven/shrub_sorrel_01", Vector3(35.2, 5.8, 14.6)],
	["polyhaven/planter_pot_clay", Vector3(26.6, 22.2, 26.3)],
]

func _test_real_sizes() -> void:
	for row: Array in REAL_SIZES:
		var path: String = "res://art/props/%s.glb" % row[0]
		var real: Vector3 = row[1]
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			_check("size/%s" % row[0], "does not load", "")
			continue
		var piece: Node3D = scene.instantiate() as Node3D
		var size: Vector3 = FurnitureDresser._bounds(piece, Transform3D.IDENTITY).size
		piece.free()
		var problems: PackedStringArray = PackedStringArray()
		for axis: int in 3:
			if real[axis] > 0.0 and absf(size[axis] - real[axis]) > real[axis] * 0.1:
				problems.append("%s %.1f, real %.1f" % ["xyz"[axis], size[axis], real[axis]])
		print("  %-40s %.1f x %.1f x %.1f cm" % [row[0], size.x, size.y, size.z])
		_check("size/%s" % row[0], ", ".join(problems), "")

## PT19-3: the baked openings (12 doors and 3 walk-through windows a house), and
## per house no blocker (level.furniture) and no drawn piece (level.props, a
## point grown by DOORWAY_POINT_REACH) in any opening's clear zone. A box planted
## in front of the first opening must be seen, or the check proves nothing.
func _test_doorway_zones() -> void:
	var level: MatchLevel = MatchLevel.new()
	var openings: Array[AABB] = level.level.doorways
	var kinds: Dictionary[StringName, int] = {}
	for kind: StringName in level.level.doorway_kinds:
		kinds[kind] = kinds.get(kind, 0) + 1
	_check("doorways/openings and kinds", [openings.size(), level.level.doorway_kinds.size(),
		kinds.get(&"interior", 0), kinds.get(&"outer", 0), kinds.get(&"front", 0), kinds.get(&"window", 0)],
		[30, 30, 16, 6, 2, 6])
	var zones: Array[AABB] = []
	for opening: AABB in openings:
		zones.append(LevelDef.doorway_zone(opening))
	for house: Array in [["a", 0.0, LOT_CENTRE.x], ["b", LOT_CENTRE.x, INF]]:
		var blocked: PackedStringArray = PackedStringArray()
		for box: AABB in level.level.furniture:
			if box.get_center().x < house[1] or box.get_center().x >= house[2]:
				continue
			var hit: int = LevelDef.doorway_clash(&"blocker", box, zones)
			if hit >= 0:
				blocked.append("%s in %s" % [box, openings[hit]])
		_check("doorways/house %s no blocker in a clear zone" % house[0], ", ".join(blocked), "")
		var crowded: PackedStringArray = PackedStringArray()
		for placement: PropPlacement in level.level.props:
			var at: Vector3 = placement.box.get_center()
			if at.x < house[1] or at.x >= house[2]:
				continue
			var hit_prop: int = LevelDef.doorway_clash(placement.model, placement.box, zones)
			if hit_prop >= 0:
				crowded.append("%s %s in %s" % [placement.model, placement.box, openings[hit_prop]])
		_check("doorways/house %s no prop in a clear zone" % house[0], ", ".join(crowded), "")
	var planted: AABB = AABB(zones[0].get_center() - Vector3(20.0, 20.0, 20.0), Vector3(40.0, 40.0, 40.0))
	_check("doorways/a planted box is seen", LevelDef.doorway_clash(&"blocker", planted, zones), 0)
	_test_door_leaves(level.level, zones)
	_test_landing_zones(level.level)
	_test_balconies(level)

## PT21-4: each house's study balcony (a `balcony` prop over its blocker column):
## a body on it reaches the landing zone (the drop through the railing's gap),
## nothing walked from the landing zone gets back onto it, and no stance beside
## it (the lawn, the bench's top) is within a jump of its floor. A spot planted a
## step under a jump below the floor beside it must be seen.
func _test_balconies(level: MatchLevel) -> void:
	var surface: WalkableSurface = WalkableSurface.from_def(level.surface, level.collision)
	var landings: Array[AABB] = level.level.landing_zones()
	var jump: float = level.tuning.jump_height()
	var balconies: Array[AABB] = []
	for placement: PropPlacement in level.level.props:
		if placement.model == FurnitureDresser.BALCONY:
			balconies.append(placement.box)
	_check("balcony/one per house, one landing zone each", [balconies.size(), landings.size()], [2, 2])
	# A stance is a resting body's centre: its feet are a radius under it.
	var feet: Array[Vector3] = []
	for n: Vector3 in surface.nodes:
		feet.append(n - Vector3(0.0, surface.radius, 0.0))
	for balcony: AABB in balconies:
		var on: int = -1
		for i: int in feet.size():
			if absf(feet[i].y - balcony.end.y) < 5.0 and _within(balcony, feet[i], 0.0):
				on = i
				break
		var landing: AABB = landings[0] if landings[0].intersects(balcony.grow(5.0)) else landings[1]
		var below: int = surface.stance_under(landing.get_center(), 400.0)
		var name: String = "balcony/%.0f,%.0f" % [balcony.position.x, balcony.position.z]
		_check(name + " has a stance, its landing zone one", [on >= 0, below >= 0], [true, true])
		if on < 0 or below < 0:
			continue
		var down: Dictionary[int, bool] = surface.component_from(on)
		var lands: bool = false
		for i: int in down:
			if landing.has_point(surface.nodes[i] + Vector3(0.0, 1.0, 0.0)):
				lands = true
				break
		_check(name + " drops into its landing zone", lands, true)
		# Onto the balcony only from its own floor's height (the study, through
		# the window): no edge leads up onto it from anything lower.
		var back: PackedStringArray = PackedStringArray()
		for i: int in feet.size():
			if absf(feet[i].y - balcony.end.y) >= 5.0 or not _within(balcony, feet[i], 0.0):
				continue
			for from: int in surface.neighbours_into(i):
				if feet[from].y < balcony.end.y - 5.0:
					back.append("%s -> %s" % [feet[from], feet[i]])
		_check(name + " no way up onto it from below", ", ".join(back), "")
		_check(name + " nothing beside it within a jump of its floor",
			", ".join(_climb_spots(feet, balcony, jump)), "")
		var planted: Vector3 = Vector3(balcony.position.x - 40.0, balcony.end.y - jump + 20.0, balcony.get_center().z)
		_check(name + " a spot planted a jump under it is seen",
			_climb_spots([planted] as Array[Vector3], balcony, jump).size(), 1)

## Horizontal reach (cm) from a balcony's footprint within which a stance could
## jump onto it: a body's radius past the edge and a stride.
const CLIMB_REACH: float = 150.0

## Stances lower than `balcony`'s floor, outside its footprint and within
## CLIMB_REACH of it, whose height under the floor is a jump or less.
static func _climb_spots(spots: Array[Vector3], balcony: AABB, jump: float) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for p: Vector3 in spots:
		var under: float = balcony.end.y - p.y
		if under < 1.0 or under > jump or _within(balcony, p, 0.0) or not _within(balcony, p, CLIMB_REACH):
			continue
		found.append("%.0f,%.0f,%.0f" % [p.x, p.y, p.z])
	return found

static func _within(box: AABB, p: Vector3, reach: float) -> bool:
	return p.x > box.position.x - reach and p.x < box.end.x + reach \
		and p.z > box.position.z - reach and p.z < box.end.z + reach

## PT20-4: each house's drop window (the study's U4) has a landing zone on the
## ground outside it; it lies outdoors, no blocker and no standing prop is in it
## (the patio's flat floor is), and a box planted in one is seen.
func _test_landing_zones(def: LevelDef) -> void:
	var landings: Array[AABB] = def.landing_zones()
	_check("landing/one zone per house", landings.size(), 2)
	var indoors: PackedStringArray = PackedStringArray()
	for landing: AABB in landings:
		for zone: ZoneDef in def.zones:
			if not zone.outdoor and zone.bounds.intersects(landing.grow(-1.0)):
				indoors.append("%s in %s" % [landing, zone.id])
	_check("landing/zones lie outdoors", ", ".join(indoors), "")
	var crowded: PackedStringArray = PackedStringArray()
	for box: AABB in def.furniture:
		if LevelDef.doorway_clash(&"blocker", box, landings) >= 0:
			crowded.append("blocker %s" % box)
	for placement: PropPlacement in def.props:
		if LevelDef.doorway_clash(placement.model, placement.box, landings) >= 0:
			crowded.append("%s %s" % [placement.model, placement.box])
	_check("landing/nothing stands in a landing zone", ", ".join(crowded), "")
	var dropped: AABB = AABB(landings[0].get_center() - Vector3(30.0, 30.0, 30.0), Vector3(60.0, 60.0, 60.0)) \
		if not landings.is_empty() else AABB()
	_check("landing/a table planted in one is seen", LevelDef.doorway_clash(&"patio_set", dropped, landings), 0)

## PT20-1: (a) the front door's leaves (half the opening each, hinged at the
## jambs at the wall's middle, opening square to either side) sweep and come to
## rest inside the opening's clear zone: the square round each quarter circle
## must be in it. (b) PT21-3: every other opening's leaves or sliding panels lie
## flat on ONE face of the wall (LevelDef.rest_strips): per house no blocker and
## no prop in any of those strips, and a box planted in one must be seen.
func _test_door_leaves(def: LevelDef, zones: Array[AABB]) -> void:
	var outside: PackedStringArray = PackedStringArray()
	var owner: Array[int] = []
	var rests: Array[AABB] = def.rest_strips(owner)
	for i: int in def.doorways.size():
		var opening: AABB = def.doorways[i]
		if owner.has(i):
			continue
		var thin: int = 0 if opening.size.x < opening.size.z else 2
		var along: int = 2 - thin
		var leaf: float = opening.size[along] * 0.5
		for jamb: float in [opening.position[along], opening.end[along] - leaf]:
			for side: float in [-1.0, 1.0]:
				var sweep: AABB = opening
				sweep.position[along] = jamb
				sweep.size[along] = leaf
				sweep.position[thin] = opening.get_center()[thin] + minf(side * leaf, 0.0)
				sweep.size[thin] = leaf
				if not zones[i].grow(0.01).encloses(sweep):
					outside.append("%s side %d" % [opening, int(side)])
	_check("doorways/door leaves sweep and rest inside the clear zone", ", ".join(outside), "")
	# 2 per inside door; a window's or outside door's only where its panels go
	# (per house: the study window 2, the rest 0). PT22-7: the back door and the
	# kitchen side door open a quarter turn inside the clear zone (checked above),
	# and Landing B's door lost its panels (they hung over stair B's well).
	_check("doorways/rest strips (inside doors 2, sliding doors where their panels lie)",
		rests.size(), 36)
	for house: Array in [["a", 0.0, LOT_CENTRE.x], ["b", LOT_CENTRE.x, INF]]:
		var blocked: PackedStringArray = PackedStringArray()
		for box: AABB in def.furniture:
			if box.get_center().x < house[1] or box.get_center().x >= house[2]:
				continue
			var hit: int = LevelDef.doorway_clash(&"blocker", box, rests)
			if hit >= 0:
				blocked.append("%s on %s" % [box, def.doorways[owner[hit]]])
		_check("doorways/house %s no blocker in a leaf's rest strip" % house[0], ", ".join(blocked), "")
		var crowded: PackedStringArray = PackedStringArray()
		for placement: PropPlacement in def.props:
			var at: Vector3 = placement.box.get_center()
			if at.x < house[1] or at.x >= house[2]:
				continue
			var hit_prop: int = LevelDef.doorway_clash(placement.model, placement.box, rests)
			if hit_prop >= 0:
				crowded.append("%s %s on %s" % [placement.model, placement.box, def.doorways[owner[hit_prop]]])
		_check("doorways/house %s no prop in a leaf's rest strip" % house[0], ", ".join(crowded), "")
	# A shelf hung in the first strip: must be seen.
	var hung: AABB = rests[0]
	hung.position.y += 150.0
	hung.size.y = 40.0
	_check("doorways/a shelf planted in a rest strip is seen",
		LevelDef.doorway_clash(&"shelf/trophies", hung, rests), 0)

## PT22-4: the menu shows the match's world. (a) No game script loads a Kenney
## car: every car is ExteriorBuilder.car_pieces. (b) The exterior parts and the
## doors built for the menu's level (menu_flow: variant B at the menu's team
## size) are the same, by name and count, as for a match's levels (either
## variant, any size).
func _test_menu_world() -> void:
	var kenney_cars: PackedStringArray = PackedStringArray()
	var folders: Array[String] = ["res://game"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub: String in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() == "gd" and FileAccess.get_file_as_string(folder.path_join(file)) \
					.contains("res://art/props/kenney/car_"):
				kenney_cars.append(folder.path_join(file))
	_check("menu world/no game script loads a Kenney car", ", ".join(kenney_cars), "")
	var theme: ArtTheme = ArtTheme.current()
	var menu: Array[String] = _world_parts(MatchLevel.new(MatchLevel.SafeVariant.B,
		MatchLevel.LEVEL_PATH, 3), theme)
	_check("menu world/the exterior has parked cars", menu.has("exterior_car_silver x6"), true)
	for case: Array in [[MatchLevel.SafeVariant.B, 3], [MatchLevel.SafeVariant.A, 2],
			[MatchLevel.SafeVariant.B, 4]]:
		var label: String = "%s %dv%d" % ["A" if case[0] == MatchLevel.SafeVariant.A else "B", case[1], case[1]]
		_check("menu world/same parts as a match, %s" % label,
			_world_parts(MatchLevel.new(case[0], MatchLevel.LEVEL_PATH, case[1]), theme), menu)

## The exterior's parts and the door set as "name xcount" lines, names without
## their trailing numbers, sorted.
func _world_parts(level: MatchLevel, theme: ArtTheme) -> Array[String]:
	var counts: Dictionary[String, int] = {}
	var ground_y: float = WorldBackdrop.widest_blocker(level.collision.blockers).end.y
	var roots: Array[Node] = []
	for part: Node3D in ExteriorBuilder.build(level, theme, ground_y):
		roots.append(part)
	var doors: Node3D = GameMain.DOOR_SWINGER.build(level, theme) as Node3D
	if doors != null:
		roots.append(doors)
	var parts: Array[Node] = roots.duplicate()
	if doors != null:
		parts.append_array(doors.find_children("*", "GeometryInstance3D", true, false))
	for part: Node in parts:
		var key: String = String(part.name).rstrip("0123456789_")
		counts[key] = counts.get(key, 0) + 1
	var lines: Array[String] = []
	for key: String in counts:
		lines.append("%s x%d" % [key, counts[key]])
	lines.sort()
	for root: Node in roots:
		root.free()
	return lines

func _check(case_name: String, actual: Variant, expected: Variant) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		_failures.append("%s: expected %s, got %s" % [case_name, expected, actual])

func _world_for(variant: MatchLevel.SafeVariant) -> Array:
	var level: MatchLevel = MatchLevel.new(variant)
	var world: SimWorld = SimWorld.new(7)
	var ok: bool = world.configure(level.mode, level.tuning, level.zones, level.teams, level.collision)
	return [level, world, ok]

# ---- the gate ----

func _test_both_variants_load() -> void:
	for variant: MatchLevel.SafeVariant in [MatchLevel.SafeVariant.A, MatchLevel.SafeVariant.B]:
		var built: Array = _world_for(variant)
		var level: MatchLevel = built[0]
		var world: SimWorld = built[1]
		var label: String = "A" if variant == MatchLevel.SafeVariant.A else "B"
		_check("gate/variant %s is accepted" % label, built[2], true)
		_check("gate/variant %s reports no failures" % label, world.content_failures.size(), 0)
		# The variant must actually differ, or the comparison is theatre.
		var zone: ZoneDef = level.sheltered_zone()
		_check("gate/variant %s shelters somewhere" % label, zone != null and zone.grants_safety(), true)

	# The two configurations must be distinguishable as content alone.
	var a: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.A)
	var b: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B)
	_check("gate/A has no timer", a.sheltered_zone().safety_is_timed(), false)
	_check("gate/A ends on the grab", a.sheltered_zone().safe_ends_on_pickup, true)
	_check("gate/B is timed", b.sheltered_zone().safety_is_timed(), true)
	_check("gate/B ignores the grab", b.sheltered_zone().safe_ends_on_pickup, false)

# ---- playability ----

## Drives the arena the way the slice does: same systems, same commands, same
## fixed step. If an actor cannot stand up and walk here, nobody can play it.
func _test_playable() -> void:
	var built: Array = _world_for(MatchLevel.SafeVariant.B)
	var level: MatchLevel = built[0]
	var world: SimWorld = built[1]
	world.add_system(MovementSystem.new())
	world.add_system(CarrySystem.new())
	world.add_system(CaptureSystem.new())
	world.add_system(ScoringSystem.new())
	world.add_system(MatchFlowSystem.new())

	world.populate_roster()

	world.step([MatchCommand.start()])
	# Through the countdown (raid 1's is 7 s since PT7-4) and into play.
	for i: int in SimWorld.seconds_to_ticks(MatchFlowSystem.countdown_seconds(world)) + 60:
		world.step([])
	_check("play/reaches the live phase", world.is_live(), true)
	# The win target is derived from the level, so a vault that lost a cash
	# marker in the blockout cannot silently describe a different game.
	var expected_cash: int = level.mode.cash_per_team
	_check("play/cash target came from the level", expected_cash > 0, true)
	_check("play/both vaults are stocked",
		[world.score_for(&"team_a"), world.score_for(&"team_b")],
		[expected_cash, expected_cash])

	var walker: SimEntity = world.get_entity(world.actor_ids()[0])
	_check("play/actor is standing on the floor", walker.is_grounded, true)
	# Standing height comes from the authored spawn, not a constant here.
	var spawn_y: float = level.teams[0].spawn_point_for_slot(0).y
	_check("play/at body height above it", is_equal_approx(walker.position.y, spawn_y), true)

	var started_at: float = walker.position.x
	for i: int in 15:
		world.step([MoveCommand.move(walker.id, Vector3(1, 0, 0), world.tick)])
	_check("play/walks when told to", walker.position.x > started_at, true)
	_check("play/stays on the floor while walking", walker.is_grounded, true)

	world.step([MoveCommand.stop(walker.id, world.tick)])
	var halted_at: float = walker.position.x
	world.step([])
	_check("play/stops when released", is_equal_approx(walker.position.x, halted_at), true)

## PT4-2: each family starts in one row on its own front lawn. Per team size the
## spawns must be the turned twin of the other house's (about the lot centre),
## keep every body two radii from every other, start no body inside a blocker,
## and come out the same on a second load.
const LOT_CENTRE: Vector2 = Vector2(3640.0, 1860.0)

func _spawns(team_size: int) -> Dictionary[StringName, Array]:
	var level: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B,
		MatchLevel.LEVEL_PATH, team_size)
	var out: Dictionary[StringName, Array] = {}
	for team: TeamDef in level.teams:
		var points: Array = []
		for slot: int in team_size:
			points.append(team.spawn_point_for_slot(slot))
		out[team.id] = points
	return out

func _test_spawn_lineup() -> void:
	var level: MatchLevel = MatchLevel.new()
	var radius: float = level.tuning.actor_radius
	var height: float = level.tuning.actor_height
	for team_size: int in [2, 3, 4]:
		var label: String = "spawn/%dv%d" % [team_size, team_size]
		var spawns: Dictionary[StringName, Array] = _spawns(team_size)
		var a: Array = spawns.get(&"team_a", [])
		var b: Array = spawns.get(&"team_b", [])
		var unmirrored: PackedStringArray = PackedStringArray()
		for slot: int in mini(a.size(), b.size()):
			var pa: Vector3 = a[slot]
			var pb: Vector3 = b[slot]
			var twin: Vector3 = Vector3(2.0 * LOT_CENTRE.x - pa.x, pa.y, 2.0 * LOT_CENTRE.y - pa.z)
			if not pb.is_equal_approx(twin):
				unmirrored.append("slot %d: %s vs %s" % [slot, pa, pb])
		_check("%s one point per seat" % label, [a.size(), b.size()], [team_size, team_size])
		_check("%s mirrored" % label, ", ".join(unmirrored), "")
		var everyone: Array = a + b
		var crowded: PackedStringArray = PackedStringArray()
		var walled: PackedStringArray = PackedStringArray()
		for i: int in everyone.size():
			var p: Vector3 = everyone[i]
			for j: int in range(i + 1, everyone.size()):
				var q: Vector3 = everyone[j]
				if Vector2(p.x, p.z).distance_to(Vector2(q.x, q.z)) < 2.0 * radius:
					crowded.append("%s / %s" % [p, q])
			var body: AABB = AABB(Vector3(p.x - radius, p.y, p.z - radius),
				Vector3(2.0 * radius, height, 2.0 * radius))
			for box: AABB in level.collision.blockers:
				if box.intersects(body):
					walled.append("%s in %s" % [p, box])
			if not level.collision.contains(p, radius):
				walled.append("%s outside the shell" % p)
		_check("%s no two bodies overlap" % label, ", ".join(crowded), "")
		_check("%s no body starts in a blocker" % label, ", ".join(walled), "")
		_check("%s same points on a second load" % label, _spawns(team_size), spawns)

## PT28-2 moved the other map's starts and end scenes; the house keeps its own: the
## first places of the row at every size, facing the street, and the same two sets.
func _test_house_starts_unmoved() -> void:
	for t: int in 2:
		var front: Vector3 = Vector3.BACK if t == 1 else Vector3.FORWARD
		var rows: Array[Array] = []
		var fronts: Array[Vector3] = []
		for size: int in [1, 2, 3, 4]:
			var team: TeamDef = MatchLevel.new(MatchLevel.SafeVariant.B, MatchLevel.LEVEL_PATH, size).teams[t]
			rows.append(team.spawn_points)
			fronts.append(FamilyLineup.frame(team.spawn_points.slice(0, size), team.cash_points[0], 20.0)[1])
		var baked: TeamDef = (load(MatchLevel.LEVEL_PATH) as LevelDef).teams[t]
		_check("house starts/%s: the baked row at every size, facing its street" % baked.id, [rows, fronts],
			[[baked.spawn_points, baked.spawn_points, baked.spawn_points, baked.spawn_points],
			[front, front, front, front]])
		var level: MatchLevel = MatchLevel.new()
		var yard: Vector3 = EndFlow.end_frame(level, level.teams[t], EndSet.Kind.LUXURY)["centre"]
		var kerb: Vector3 = EndFlow.end_frame(level, level.teams[t], EndSet.Kind.SQUALOR)["centre"]
		var at: Array[Vector2] = [Vector2(yard.x, yard.z), Vector2(kerb.x, kerb.z)]
		var wanted: Array[Vector2] = [Vector2(2000.0, 2950.0), Vector2(2255.0, -140.0)]
		if t == 1:
			for i: int in 2:
				wanted[i] = 2.0 * LOT_CENTRE - wanted[i]
		_check("house starts/%s: end scenes where they were" % baked.id, at, wanted)

## The grey box may only DIFFER from TuningDef's defaults on purpose.
##
## A restated value silently stops tracking the thing it restates, and this one
## did: carry_speed_scale sat at 1.0 here for months after the default became
## 0.85, so carrying cash cost nothing and the tuning file said otherwise. The
## test names the intended exceptions, so adding a fourth is a deliberate act
## and re-stating a matching value fails.
func _test_tuning_tracks_defaults() -> void:
	var live: TuningDef = MatchLevel.build_tuning()
	var stock: TuningDef = TuningDef.new()
	# Deliberately tighter: the grey box is a small, dense space.
	var intended: Dictionary[String, float] = {
		"pickup_range": 70.0, "capture_range": 80.0, "rescue_range": 80.0,
	}
	var checked: PackedStringArray = PackedStringArray([
		"move_speed", "carry_speed_scale", "actor_radius", "actor_height",
		"crouch_speed_scale", "jump_speed", "throw_speed", "throw_lift",
		"gravity", "terminal_fall_speed", "step_up_height",
		"vault_height", "crouch_gap", "max_drop_height",
		"pickup_range", "capture_range", "rescue_range",
	])
	var unexpected: PackedStringArray = PackedStringArray()
	for field: String in checked:
		var mine: float = live.get(field)
		if intended.has(field):
			if mine != intended[field]:
				unexpected.append("%s should be %s, is %s" % [field, intended[field], mine])
			continue
		if mine != stock.get(field):
			unexpected.append("%s drifted from the default %s, is %s" % [
				field, stock.get(field), mine])
	_check("tuning/only the intended values differ", ", ".join(unexpected), "")
	_check("tuning/carrying actually costs something", live.carry_speed_scale < 1.0, true)
