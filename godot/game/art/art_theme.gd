class_name ArtTheme
extends Resource
## The whole look in one resource: the figures' material, the house's materials,
## the sky and the lights (STYLE.md; PLAN P1-4).
##
## Every imported mesh has its materials REPLACED from here, so models from
## different sources come out as one game, and changing the look later is an
## edit to `default_theme.tres`, not to code. Presentation only: nothing here is
## read by a rule, has collision, or changes what a body walks through.
##
## Everything is chosen for the Compatibility renderer (D1, D6): StandardMaterial3D,
## vertex colour, omni/spot/directional lights. No outline shader (D2).

const DEFAULT_PATH: String = "res://art/theme/default_theme.tres"

@export_group("Figures")
## Every family member in both families (STYLE §2.3): one smooth satin putty
## grey. Each figure gets its own copy, because the camera fades the local body
## through its material (ChaseCamera fade, P0-6).
@export var figure: StandardMaterial3D = null
## Family colours by team id (STYLE §2.4): wristband (D3 c), HUD, front door.
@export var family_colours: Dictionary[StringName, Color] = {}
## STOPGAP until the D3 team tell exists (P2-4): how far a figure's colour leans
## toward its family colour. 0 is the target (identical families, D3); above 0
## only so a playtest before P2-4 can tell the sides apart.
@export_range(0.0, 1.0) var figure_family_tint: float = 0.0
## PA-1: the colour-blind safe set (Okabe-Ito blue for team_a, orange for
## team_b), swapped in for `family_colours`, `family_palettes` and
## `family_roof_colours` by `use_palette(true)` (Settings "Colours", per machine).
## Empty = the built-in SAFE_* sets.
@export var safe_family_colours: Dictionary[StringName, Color] = {}
@export var safe_family_palettes: Dictionary[StringName, Dictionary] = {}
@export var safe_family_roof_colours: Dictionary[StringName, Color] = {}
## The figure every body is drawn as (STYLE §2; `autobuild/figure_bake.mjs`
## makes them from the Quaternius bodies). Empty, or a path that does not exist,
## falls back to the old per-team `character_<team>.glb` and then the capsule.
@export var figure_model: String = ""
## Tallest a figure is drawn: a taller model is scaled down to it, a shorter one
## keeps its height (STYLE §2.2: never above the 180 sim body).
@export var figure_height: float = 180.0
## "Slightly off" (STYLE §2.2): a scale per bone, set as the bone's pose scale.
## A bone's scale carries to everything below it, so "Head" enlarges the head and
## "hand_l"/"hand_r" the hands. Empty = proportions as modelled.
@export var figure_bone_scales: Dictionary[StringName, Vector3] = {}
## The family (STYLE §2.2, P2-1): every member both families can draw. Empty =
## every body is the one `figure_model`, as before P2-1.
@export var family: Array[FamilyMember] = []
## Which member each roster slot is drawn as (slot 0 first; a slot past the end
## wraps). The same for both families unless the kid swap is on.
@export var family_order: PackedStringArray = PackedStringArray(
	["dad", "mom", "elder_girl", "younger_boy"])
## Per team, the order used INSTEAD while the D3 (d) kid swap is on (TeamTell,
## P2-4): family B's children are the other way round.
@export var family_order_by_team: Dictionary[StringName, PackedStringArray] = {}
## Family outfits (D3 default since 2026-11-14, P2-1b): each family's colour
## scheme, team id -> {role: Color}. A member's `outfit` says which role each
## painted region of its body wears, so a family reads as one family in matching
## clothes and each member as itself. Off, or a team with no palette, leaves the
## bodies in their baked plain clothes (the same for everyone: D3 option c).
@export var family_outfits: bool = true
@export var family_palettes: Dictionary[StringName, Dictionary] = {}
## D3 (c) wristband (TeamTell, P2-4; STYLE §2.4): a band on the left wrist in
## the family colour, the one coloured thing on a figure. Width along the arm in
## model units; its radius is measured from the forearm's own vertices, plus
## `wristband_clearance`, so it hugs a thin kid's wrist and an adult's alike.
@export var wristband_width: float = 7.0
@export var wristband_clearance: float = 0.6
## Where along the forearm the band sits, 0 = elbow, 1 = the wrist joint.
@export_range(0.0, 1.0) var wristband_along: float = 0.86
## Used when the radius cannot be measured (no skin, no forearm vertices).
@export var wristband_radius: float = 4.0
## PT6-12: the colours of the painted regions that are the same in both
## families (OUTFIT_REGIONS): mom's blond streaks, dad's glasses and mustache.
@export var accessory_colours: Dictionary[StringName, Color] = {
	&"hair_hi": Color(0.9, 0.78, 0.48),
	&"glasses": Color(0.07, 0.07, 0.08),
	&"mustache": Color(0.17, 0.12, 0.09),
}
## PT9-1: the colour of the bare parts (head, neck, hands) on every member of
## both families: a warm putty leaning toward skin, so the figures do not read
## ghost-white under the neutral daylight (PT8-2). Recoloured like an outfit
## region, so the shared `figure` albedo and the outfits stay as they are; the
## red channel clips at the albedo's (vertex colour cannot exceed 1). Alpha 0 =
## the plain putty albedo, as before PT9-1.
@export var figure_skin: Color = Color(0.80, 0.68, 0.57)
## Half the drawn figure's width at the chest, for keeping it out of walls
## (PT9-2, `ContactShadows.wall_nudge`): a body is drawn up to this minus the
## sim's actor_radius away from a wall it stands against. A presentation number,
## not tuning; the sim body is untouched. 20 (= actor_radius) turns it off.
@export var figure_wall_clearance: float = 30.0

@export_group("Imported materials")
## Materials replaced BY NAME when a model is dressed (`dress`): the name the
## source file gave a material -> the theme's material. A model surface whose
## material is not listed gets the dressing role's default instead.
@export var by_source_name: Dictionary[String, StandardMaterial3D] = {}
## Default for a carriable's surfaces not named in `by_source_name`.
@export var cash: StandardMaterial3D = null
## Default for an imported prop's surfaces not named in `by_source_name`
## (`prop_instance`). The import pipeline (godot/art/README.md, P1-6) renames a
## pack's materials to the theme's generic names - wood, fabric, steel, painted
## - so this only shows on a surface nobody mapped.
@export var prop: StandardMaterial3D = null

@export_group("House")
## Blockout boxes are drawn in ONE material with a colour per face direction
## (vertex colour), so every box is still one draw call but a room reads as
## walls, floor and ceiling. The material's own albedo is ignored.
@export var blockout: StandardMaterial3D = null
@export var wall_colour: Color = Color(0.86, 0.83, 0.77)
@export var floor_colour: Color = Color(0.55, 0.4, 0.27)
@export var ceiling_colour: Color = Color(0.92, 0.91, 0.88)
## The lot's ground box (the widest blocker): its top is lawn, not floor.
@export var lawn_colour: Color = Color(0.36, 0.5, 0.3)
## The top of the highest boxes (the roofs): STYLE §3.3 roof tile.
@export var roof_colour: Color = Color(0.3, 0.3, 0.32)
## Floor finish per room KIND (zone id without its team suffix: "kitchen",
## "jail", "landing_a" ...). Laid on the walkable floor of each zone, clipped to
## it (FloorTint). A zone kind not listed shows the slab's own floor colour.
@export var floors: Dictionary[StringName, StandardMaterial3D] = {}

@export_group("Shell")
## The house drawn by `ShellBuilder` (P3-2): textured walls, floors, ceilings,
## stairs, casings, open doors and a pitched roof, merged per house. Off = the
## P1-4 vertex-coloured blockout boxes. Textures use world UVs in units, so a
## material's `uv1_scale` is 1 / (the texture's size in cm).
@export var shell: bool = true
## Interior wall finish, and per room kind (the jail's painted block).
@export var wall_inside: StandardMaterial3D = null
@export var walls: Dictionary[StringName, StandardMaterial3D] = {}
## PT2-5: interior wall faces carry a vertex colour that runs from this (at the
## room's floor) up to 1.0 (at its ceiling), a cheap stand-in for the light that
## falls off toward the floor without room lamps. Linear; it shows only where the
## wall material has `vertex_color_use_as_albedo`. 1.0 = flat walls as before.
@export_range(0.0, 1.0) var wall_shade_floor: float = 1.0
## Outside faces of the houses.
@export var wall_outside: StandardMaterial3D = null
@export var ceiling: StandardMaterial3D = null
## Painted wood: skirting, casings, risers, fascia, soffit (STYLE §3.3 trim).
## The family colour's paint on exterior casings and door leaves is a copy of it.
@export var trim: StandardMaterial3D = null
@export var stair_tread: StandardMaterial3D = null
@export var roof: StandardMaterial3D = null
## P3-7: each family's roof is `roof` in its own colour (team id -> the tile's
## albedo, which tints the texture). A team not listed keeps `roof` as it is.
## The fascia round the eaves takes the family colour, like the door casings.
@export var family_roof_colours: Dictionary[StringName, Color] = {}
@export var glass: StandardMaterial3D = null
@export var roof_pitch_deg: float = 24.0
@export var roof_overhang: float = 45.0
@export var roof_fascia: float = 18.0
@export var casing_width: float = 10.0
@export var casing_depth: float = 2.0
@export var skirting_height: float = 12.0
@export var skirting_depth: float = 1.5
@export var leaf_depth: float = 4.0
## A door leaf's frame round its pane, and the bottom rail's height.
@export var leaf_frame: float = 12.0
@export var leaf_rail: float = 90.0
## Stairs (P3-5): an oak handrail on brackets along a flight's walled side, its
## top this far above the nosing line (about 1.3x a real 85-90, like the
## furniture); a painted string board along the open side. No collision.
@export var handrail_height: float = 110.0
@export var handrail_width: float = 7.0
@export var handrail_depth: float = 6.0
@export var handrail_wall_gap: float = 7.0
@export var handrail_bracket_spacing: float = 120.0
@export var string_height: float = 28.0

@export_group("Furniture")
## The model drawn for each furniture id in the level (LevelDef.props, P3-3):
## id -> an imported prop under res://art/props/. An id not listed, or a file
## that is missing, is drawn as a plain box of `prop` filling its collision box
## (art stays optional). `safe` and `jail_pen` are built in code
## (FurnitureDresser) from the three materials below.
@export var furniture_models: Dictionary[StringName, String] = {}
## Turn added to every furniture model so its front faces +z at yaw 0 (the
## level's facings are "which way the front looks").
@export var furniture_front_yaw: float = 0.0
## For a piece whose standable top is not its highest point (a bed: the
## mattress, below the headboard): the surface whose top is fitted to the
## collision box's top. The rest of the model rises above the box.
@export var furniture_top_surface: Dictionary[StringName, String] = {}
## PT18-8: the same, by height: the model's standable top in its own units over
## its base (a washer's lid under its control panel, a table top under its
## lip). Wins over `furniture_top_surface`.
@export var furniture_top_height: Dictionary[StringName, float] = {}
## PT18-8: a turn added to one model only (a piece modelled long along its
## front, like the outdoor table set, to lie along its box's long side).
@export var furniture_turn: Dictionary[StringName, float] = {}
## PT22-8: fitted models listed here keep their plan shape: one scale for width
## and depth (the smaller of the two the box allows, centred in it), the height
## still fitted to the box's top (the surface a body stands on). The rest are
## fitted to the box on each axis.
@export var furniture_keep_plan: Array[StringName] = []
## PT19-2: a size for one decor model only (an unfitted piece, `_decor`): the
## counter plants are the floor monstera drawn small.
@export var furniture_decor_scale: Dictionary[StringName, float] = {}
## P3-8 yard props: what each family has in each yard slot, keyed
## "<team>/<slot>" (slots from tools/build_house.gd `_yard`). The collision box
## is the same in both yards; only the drawing differs, so each house is its
## own. Kinds are built in code by FurnitureDresser (picnic_table, barbecue,
## shed, outhouse, compost_bin, planter; PT20-6 garden_bin, the green wheelie
## bin). Empty = the built-in table below.
@export var yard_models: Dictionary[StringName, StringName] = {}
@export var safe_body: StandardMaterial3D = null
@export var safe_trim: StandardMaterial3D = null
@export var pen_bars: StandardMaterial3D = null
## PT6-13 dressing built in code (FurnitureDresser._dressing: wall art,
## curtains, shelves, rugs, the cash rooms' family band and banner): every piece
## is painted by vertex colour into one of these two materials, so all of a
## house's dressing is two draws. `dressing_cloth` keeps the fabric weave.
## Null = built from `prop` / the `fabric` source material.
@export var dressing_paint: StandardMaterial3D = null
@export var dressing_cloth: StandardMaterial3D = null
## The dressing's named colours (sRGB); a cash-room piece uses its family's
## palette instead (`family_palettes`: main, second, dark, light). Empty = the
## built-in table in `_fill_missing`.
@export var dressing_colours: Dictionary[StringName, Color] = {}

@export_group("Exterior")
## What is drawn round the houses (ExteriorBuilder, P3-4): the lot's fences,
## paths and gravel, the two short streets, the enclosing hedges and trees
## (P3-7: no other house).
## Off = the bare lawn out to the horizon.
@export var exterior: bool = true
## The exterior's materials by name: pavement, asphalt, road_line, kerb,
## gravel, soil, fence_wood, fence_post, fence_steel, fence_cap, hedge, crown,
## bark, render, door. A name not listed is a plain colour built into
## ExteriorBuilder (art stays optional). Brick, roof tile, trim and glass are
## the house's own (`wall_outside`, `roof`, `trim`, `glass`).
@export var exterior_materials: Dictionary[StringName, StandardMaterial3D] = {}
## Both boundary fences stand this tall: over the 210 "blocks, looks tall"
## threshold (WORLD_AUTHORING §12), because the level's bounds stop a body there.
@export var fence_height: float = 210.0
## PT9-6: the Kenney cars' paint (sRGB). Unused since PT22-4 (every car is the
## Sketchfab car in `parked_car_paints`); kept so old theme files still load.
@export var car_colours: Array[Color] = [Color(0.66, 0.67, 0.68), Color(0.86, 0.86, 0.84),
	Color(0.14, 0.18, 0.3), Color(0.26, 0.27, 0.28), Color(0.48, 0.15, 0.13), Color(0.72, 0.66, 0.55)]
## PT20-6: the parked Sketchfab cars' paint (sRGB), by street: [near, far 1,
## far 2] for the south street, then the same for the north one. Silver, deep
## blue, maroon / silver, dark green, maroon. Glossy, a touch metallic
## (ExteriorBuilder.paint_material). REVIEW. PT22-4: the green (0.09, 0.33,
## 0.18) drew dark teal beside the blue (the clear coat's blue sky outweighed
## so dark a paint), so it is lighter and leans yellow now. Also: its distinct colours are
## also the menu's passing car's paints (ExteriorBuilder.car_paints).
@export var parked_car_paints: Array[Color] = [Color(0.62, 0.64, 0.66), Color(0.1, 0.2, 0.5),
	Color(0.55, 0.08, 0.1), Color(0.62, 0.64, 0.66), Color(0.16, 0.42, 0.14), Color(0.55, 0.08, 0.1)]
## PT20-6: the green garden-waste wheelie bin by House A's front railings (sRGB).
@export var garden_bin_paint: Color = Color(0.24, 0.55, 0.26)
## PT9-6: the street furniture's and the cars' fixed colours (sRGB), by name:
## tyre, street_metal (lamp posts, sign post), lamp_glass, bin, bin_lid,
## mailbox, mailbox_post, hydrant. A name not listed uses the built-in
## table in ExteriorBuilder.
@export var street_colours: Dictionary[StringName, Color] = {}
## Soft cloud cover on the sky, 0 = clear.
@export_range(0.0, 1.0) var sky_clouds: float = 0.5
## Distance haze in the sky's horizon colour: it starts this far from the eye
## (units) and is complete just short of the camera's far plane.
@export var haze_from: float = 5000.0
## How the haze builds between the two: 1 = evenly, higher = clear for longer
## and thick only near the far plane (the amount is the distance fraction to
## this power).
@export var haze_curve: float = 2.5

@export_group("Daylight")
@export var sky_top: Color = Color(0.33, 0.56, 0.86)
@export var sky_horizon: Color = Color(0.78, 0.85, 0.92)
@export var grass: Color = Color(0.36, 0.5, 0.3)
@export var sun_colour: Color = Color(1.0, 0.98, 0.95)
@export var sun_energy: float = 1.15
## One shadowed light at most (STYLE §4, budgets). Without it the sun lights
## every upward face inside the house exactly as it lights the lawn, so an
## interior cannot read as an interior.
@export var sun_shadows: bool = true
## How far from the camera the sun's shadow reaches, in units.
@export var sun_shadow_distance: float = 4000.0
## 1 = one orthogonal shadow map (cheapest: the shadow pass draws each caster
## once), 2 or 4 = that many cascades (sharper near the camera, a pass each).
@export_range(1, 4) var sun_shadow_splits: int = 1
## The directional shadow map's side in texels (the engine default is 4096).
## Over `sun_shadow_distance` this sets how sharp the sun's shadows are, and
## filling it is a fixed GPU cost every frame (P3-6).
@export var sun_shadow_size: int = 4096
## Soft-shadow filter quality, RenderingServer.ShadowQuality: 0 hard, 1 very
## soft low ... 5 ultra. The engine default is 2 (soft low).
@export_range(0, 5) var sun_shadow_filter: int = 2
@export var fill_colour: Color = Color(0.85, 0.9, 1.0)
@export var fill_energy: float = 0.45
## Light from straight above, no shadow: the sky and the bounce off floors,
## faked as a third directional light (base pass on Compatibility, so nearly
## free). Inside the sun's shadow it is what keeps floors brighter than walls and
## ceilings darkest (STYLE §4) where flat ambient would light all six alike.
@export var sky_fill_colour: Color = Color(0.95, 0.96, 1.0)
@export var sky_fill_energy: float = 0.35
## Where it comes FROM. Tilted off vertical so the two wall directions the
## cool fill misses (-x, +z) get a little of it too, and every wall stays
## brighter than the ceiling, which gets none.
@export var sky_fill_from: Vector3 = Vector3(-1.0, 3.0, 1.0)
@export var ambient_colour: Color = Color(0.76, 0.76, 0.76)
@export var ambient_energy: float = 0.65
@export var tonemap: Environment.ToneMapper = Environment.TONE_MAPPER_LINEAR
@export var exposure: float = 1.0
## The tonemapper's white point. Godot's default of 1.0 makes Filmic lift every
## mid-tone toward white (P1-4 frame: the sunlit lawn went lime); 4-6 is usual.
@export var tonemap_white: float = 1.0
## PT24-5: the colour adjustments of the one grade (brightness, contrast,
## saturation; 1 = unchanged), applied with the tonemap above by
## `WorldBackdrop.apply_grade` to every Environment: match, menu and ending alike.
## `grade_adjust` false skips the adjustment pass entirely.
@export var grade_adjust: bool = false
@export var grade_brightness: float = 1.0
@export var grade_contrast: float = 1.0
@export var grade_saturation: float = 1.0

@export_group("Contact shadows")
## A soft dark disc on the floor under every figure and loose cash bundle
## (ContactShadows, P3-5). Alpha at its centre; 0 = off.
@export_range(0.0, 1.0) var contact_shadow_alpha: float = 0.35
## The disc's radius under a 180-tall figure (scaled with a member's height),
## and under a bundle.
@export var contact_shadow_radius: float = 30.0
@export var contact_shadow_bundle_radius: float = 45.0
## Gone at this height above the floor (a jump), widening and fading on the way.
@export var contact_shadow_fade_height: float = 160.0

@export_group("Interior light")
## One warm ceiling light per indoor room, pointing down (STYLE §4: 2700-3000 K,
## no shadows, at most two touching any object). A spot rather than an omni so
## the cone stops at the room's own walls instead of lighting the house's
## outside faces through them.
##
## OFF by default (P1-4, measured on the GT 730M): Compatibility draws every
## object again for each lamp touching it, and the blockout's walls are long
## boxes every nearby lamp touches - 16 lamps cost ~3.7 ms of GPU in the kitchen
## view, and with the sun's shadow that is 10.2 ms against a 9 ms budget. Indoors
## is warm through the ambient instead. P3-5 turns lamps on room by room once
## fittings and merged meshes exist (STYLE §4).
@export var interior_lamps: bool = false
## Draw the ceiling fitting (a lit drum shade) in the listed rooms even when
## `interior_lamps` is off: it costs one small unshaded draw, a lamp a whole pass.
@export var interior_fittings: bool = true
## Room kinds that get a lamp when `interior_lamps` is on; empty = every room.
@export var interior_lamp_kinds: Array[StringName] = []
@export var interior_colour: Color = Color(1.0, 0.84, 0.66)
@export var interior_energy: float = 1.2
@export var interior_range: float = 650.0
## The spot's distance falloff exponent. Godot applies it to the distance in
## units (cm), so anything much above 0 makes a lamp vanish at room scale.
@export var interior_attenuation: float = 0.0
@export var interior_angle_deg: float = 62.0
## Per room kind; a kind not listed gets `interior_energy`.
@export var interior_energy_by_kind: Dictionary[StringName, float] = {}
@export var interior_colour_by_kind: Dictionary[StringName, Color] = {}

static var _loaded: ArtTheme = null

## The game's theme: `default_theme.tres` when it exists, else built-in
## defaults, so a checkout without the file still draws (art stays optional).
## `--art-theme=res://...tres` on the command line swaps in another one (the
## P1-5 style slice variants), with no code change.
static func current() -> ArtTheme:
	if _loaded == null:
		var wanted: String = DEFAULT_PATH
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--art-theme="):
				wanted = arg.trim_prefix("--art-theme=")
		if ResourceLoader.exists(wanted):
			_loaded = load(wanted) as ArtTheme
		if _loaded == null and wanted != DEFAULT_PATH:
			push_error("art theme: cannot load %s, using the default" % wanted)
			if ResourceLoader.exists(DEFAULT_PATH):
				_loaded = load(DEFAULT_PATH) as ArtTheme
		if _loaded == null:
			_loaded = ArtTheme.new()
		_loaded._fill_missing()
		_loaded._apply_overrides(OS.get_cmdline_user_args())
	return _loaded

## `--theme.<field>=<value>` sets one plain field (bool, int, float) for this run
## only, e.g. `--theme.sun_shadows=false`: a measurement compares settings as
## arguments, without a theme file per variant (P3-6). Never saved.
func _apply_overrides(args: PackedStringArray) -> void:
	for arg: String in args:
		if not arg.begins_with("--theme.") or not arg.contains("="):
			continue
		var field: String = arg.trim_prefix("--theme.").get_slice("=", 0)
		var text: String = arg.get_slice("=", 1)
		var now: Variant = get(field)
		match typeof(now):
			TYPE_BOOL: set(field, text == "true" or text == "1")
			TYPE_INT: set(field, int(text))
			TYPE_FLOAT: set(field, float(text))
			_: push_error("art theme: --theme.%s is not a bool, int or float field" % field)

func _fill_missing() -> void:
	if figure == null:
		figure = _material(Color(0.72, 0.69, 0.64), 0.55)
	if cash == null:
		cash = _material(Color(0.45, 0.62, 0.42), 0.7)
	if prop == null:
		prop = _material(Color(0.6, 0.57, 0.52), 0.8)
	if blockout == null:
		blockout = _material(Color.WHITE, 0.9)
	blockout.vertex_color_use_as_albedo = true
	# The face colours are palette (sRGB) values, like every albedo in STYLE.md.
	blockout.vertex_color_is_srgb = true
	if wall_inside == null:
		wall_inside = _material(wall_colour, 0.9)
	if wall_outside == null:
		wall_outside = _material(Color(0.55, 0.33, 0.25), 0.85)
	if ceiling == null:
		ceiling = _material(ceiling_colour, 0.95)
	if trim == null:
		trim = _material(Color(0.9, 0.88, 0.83), 0.5)
	if stair_tread == null:
		stair_tread = _material(floor_colour, 0.6)
	if roof == null:
		roof = _material(roof_colour, 0.8)
	if glass == null:
		glass = _material(Color(0.32, 0.38, 0.42), 0.1)
	if family_colours.is_empty():
		family_colours = {&"team_a": Color(0.48, 0.58, 0.45), &"team_b": Color(0.7, 0.4, 0.3)}
	if yard_models.is_empty():
		yard_models = {
			&"team_a/yard_table": &"picnic_table", &"team_b/yard_table": &"barbecue",
			&"team_a/yard_shed": &"shed", &"team_b/yard_shed": &"outhouse",
			&"team_a/yard_bin": &"garden_bin", &"team_b/yard_bin": &"planter",
		}
	if family_roof_colours.is_empty():
		family_roof_colours = {&"team_a": Color(0.44, 0.6, 0.46), &"team_b": Color(0.92, 0.5, 0.36)}
	if dressing_paint == null:
		dressing_paint = _material(Color.WHITE, 0.6)
		dressing_paint.resource_name = "dressing_paint"
		# PT17-3: the pictures' atlas; plain faces sample its white block.
		# PT24-4: its graded copy (tools/grade_kept_textures.gd) when there is one.
		var atlas: String = FurnitureDresser.ATLAS_PATH.get_basename() + "_graded.png"
		if not ResourceLoader.exists(atlas):
			atlas = FurnitureDresser.ATLAS_PATH
		if ResourceLoader.exists(atlas):
			dressing_paint.albedo_texture = load(atlas) as Texture2D
			dressing_paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if dressing_cloth == null:
		var weave: StandardMaterial3D = by_source_name.get("fabric", null)
		dressing_cloth = weave.duplicate() as StandardMaterial3D if weave != null else _material(Color.WHITE, 1.0)
		dressing_cloth.albedo_color = Color.WHITE
		dressing_cloth.resource_name = "dressing_cloth"
	for made: StandardMaterial3D in [dressing_paint, dressing_cloth]:
		made.vertex_color_use_as_albedo = true
		made.vertex_color_is_srgb = true
	if dressing_colours.is_empty():
		dressing_colours = DRESSING_COLOURS

## PT6-13: the dressing's built-in colours (sRGB). Muted, household, nothing
## louder than the family colours on the doors. PT24-4: every one on LOOK.md's
## palette or near it, HSL saturation at most about 0.32 (L4; the style gate
## holds it): walnut wood, palette ochre / dusty rose / sage / dusty blue,
## warm whites.
const DRESSING_COLOURS: Dictionary[StringName, Color] = {
	&"frame_wood": Color(0.36, 0.26, 0.2), &"frame_black": Color(0.12, 0.11, 0.1),
	&"frame_gold": Color(0.7, 0.6, 0.43), &"canvas": Color(0.9, 0.875, 0.824),
	&"ochre": Color(0.706, 0.624, 0.471), &"rust": Color(0.6, 0.47, 0.42),
	&"teal": Color(0.36, 0.49, 0.51), &"navy": Color(0.25, 0.3, 0.4),
	&"sage": Color(0.6, 0.65, 0.56), &"sky": Color(0.64, 0.7, 0.76),
	&"hill": Color(0.36, 0.48, 0.3), &"rose": Color(0.702, 0.604, 0.58),
	&"charcoal": Color(0.22, 0.22, 0.23), &"cream": Color(0.9, 0.875, 0.824),
	&"linen": Color(0.84, 0.8, 0.72), &"mustard": Color(0.72, 0.63, 0.45),
	&"slate": Color(0.4, 0.45, 0.5), &"plum": Color(0.45, 0.33, 0.37),
	&"brass": Color(0.7, 0.62, 0.46), &"shelf": Color(0.5, 0.38, 0.28),
	&"cardboard": Color(0.66, 0.53, 0.39), &"wicker": Color(0.68, 0.57, 0.42),
	&"white": Color(0.94, 0.94, 0.92), &"fruit": Color(0.72, 0.58, 0.46),
	&"apple": Color(0.6, 0.66, 0.44),
	&"gold": Color(0.72, 0.64, 0.47), &"silver": Color(0.80, 0.82, 0.85),
	&"print_edge": Color(0.84, 0.84, 0.83),
	&"oatmeal": Color(0.78, 0.73, 0.64),
	&"walnut": Color(0.361, 0.259, 0.196), &"dusty_blue": Color(0.518, 0.58, 0.635),
	&"warm_white": Color(0.902, 0.875, 0.824),
}

## A dressing colour by name: `family` set and the name one of its palette roles
## (main, second, dark, light) = that family's colour; else the named colour.
func dressing_colour(name: StringName, family: StringName = &"") -> Color:
	if family != &"" and family_palettes.has(family):
		var palette: Dictionary = family_palettes[family]
		if palette.has(name):
			return palette[name]
	return dressing_colours.get(name, DRESSING_COLOURS.get(name, Color(0.6, 0.6, 0.6)))

static func _material(colour: Color, roughness: float) -> StandardMaterial3D:
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_color = colour
	made.roughness = roughness
	return made

## A room kind from a zone id: "kitchen_a" -> "kitchen", "landing_b_a" -> "landing_b".
static func room_kind(zone_id: StringName) -> StringName:
	var text: String = String(zone_id)
	var cut: int = text.rfind("_")
	return StringName(text.substr(0, cut)) if cut > 0 else zone_id

## What `team` has in yard slot `slot` (P3-8); empty if the theme says nothing.
func yard_kind(team: StringName, slot: StringName) -> StringName:
	return yard_models.get(StringName("%s/%s" % [team, slot]), &"")

func family_colour(team: StringName) -> Color:
	return family_colours.get(team, wall_colour)

## PA-1: the built-in colour-blind safe sets (used when the theme file has none).
## Okabe-Ito blue #0072B2 and orange #E69F00: WCAG contrast about 2.3:1 and apart
## for protan and deutan eyes (the standard sage / terracotta are about 1.3:1).
## Outfit roles follow the standard ones: main the family colour, second a paler
## partner, dark and light for trim.
const SAFE_COLOURS: Dictionary[StringName, Color] = {
	&"team_a": Color(0.0, 0.447, 0.698), &"team_b": Color(0.902, 0.624, 0.0),
}
const SAFE_PALETTES: Dictionary[StringName, Dictionary] = {
	&"team_a": {&"main": Color(0.0, 0.42, 0.68), &"second": Color(0.62, 0.78, 0.9),
		&"dark": Color(0.13, 0.18, 0.28), &"light": Color(0.84, 0.9, 0.96)},
	&"team_b": {&"main": Color(0.9, 0.6, 0.0), &"second": Color(0.97, 0.84, 0.55),
		&"dark": Color(0.34, 0.24, 0.1), &"light": Color(0.99, 0.91, 0.76)},
}
const SAFE_ROOF_COLOURS: Dictionary[StringName, Color] = {
	&"team_a": Color(0.42, 0.58, 0.8), &"team_b": Color(0.95, 0.72, 0.3),
}
## PT19-7 (replaces PA-1's rule that team_b's 2D marks were always hatched, so
## the two ends of the cash bar looked different): the pattern a family's 2D
## marks carry (cash bar, map footprint, lobby stripe, name box swatch, receipt
## chip). With the Settings "Colour-blind patterns" switch off (the default)
## none, both plain colour; on, team_a stripes and team_b dots, so the two never
## rely on hue alone. Per machine (PlayerSettings.apply_palette), never sent.
const PATTERN_STRIPES: StringName = &"stripes"
const PATTERN_DOTS: StringName = &"dots"
static var patterns_on: bool = false

static func team_pattern(team: StringName, on: bool = patterns_on) -> StringName:
	if not on:
		return &""
	return PATTERN_STRIPES if team == &"team_a" else PATTERN_DOTS if team == &"team_b" else &""

## Switches the patterns on or off (redrawing the 2D marks, as a palette switch does).
static func use_patterns(on: bool) -> void:
	if on == patterns_on:
		return
	patterns_on = on
	palette_revision += 1

## Bumped on every palette (or pattern) switch, so 2D marks that draw once can redraw.
static var palette_revision: int = 0
## Whether the colour-blind safe set is the one in `family_colours` now.
var safe_palette: bool = false
var _standard_sets: Array = []

## The family colours of a palette, without switching to it.
func colours_of(safe: bool) -> Dictionary[StringName, Color]:
	if safe:
		return safe_family_colours if not safe_family_colours.is_empty() else SAFE_COLOURS
	return (_standard_sets[0] as Dictionary[StringName, Color]) if not _standard_sets.is_empty() \
		else family_colours

## PA-1: makes `safe` (or the standard set) the colours every reader sees. The
## three dictionaries are changed IN PLACE, so places that kept a reference (the
## team-tell overlay) follow at once. What is already built in 3D (outfits,
## doors, roofs, wristbands) keeps its colours until it is built again: the next
## match. Never in the sim, never sent.
func use_palette(safe: bool) -> void:
	if _standard_sets.is_empty():
		_standard_sets = [family_colours.duplicate(), family_palettes.duplicate(true),
			family_roof_colours.duplicate()]
	if safe == safe_palette:
		return
	safe_palette = safe
	palette_revision += 1
	var colours: Dictionary = colours_of(safe)
	var palettes: Dictionary = (safe_family_palettes if not safe_family_palettes.is_empty() \
		else SAFE_PALETTES) if safe else _standard_sets[1]
	var roofs: Dictionary = (safe_family_roof_colours if not safe_family_roof_colours.is_empty() \
		else SAFE_ROOF_COLOURS) if safe else _standard_sets[2]
	family_colours.clear()
	for team: StringName in colours:
		family_colours[team] = colours[team]
	family_palettes.clear()
	for team: StringName in palettes:
		family_palettes[team] = (palettes[team] as Dictionary).duplicate()
	family_roof_colours.clear()
	for team: StringName in roofs:
		family_roof_colours[team] = roofs[team]

## WCAG contrast ratio of two colours (1 = the same brightness, 21 = black on white).
static func contrast(a: Color, b: Color) -> float:
	var la: float = a.srgb_to_linear().get_luminance()
	var lb: float = b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

## A fresh copy of the figure material for one body of `team`.
func figure_material(team: StringName) -> StandardMaterial3D:
	var copy: StandardMaterial3D = figure.duplicate() as StandardMaterial3D
	if figure_family_tint > 0.0 and family_colours.has(team):
		copy.albedo_color = figure.albedo_color.lerp(family_colours[team], figure_family_tint)
	return copy

var _figure_scene: PackedScene = null
var _figure_looked: bool = false

## The theme's figure model, or null when it has none (or it is not built).
func figure_scene() -> PackedScene:
	if not _figure_looked:
		_figure_looked = true
		if figure_model != "" and ResourceLoader.exists(figure_model):
			_figure_scene = load(figure_model) as PackedScene
	return _figure_scene

## The member drawn for roster `slot` of `team`; null when the theme has no
## family (every body is then `figure_model`). `kid_swap` (D3 d) uses the team's
## own order from `family_order_by_team` where it has one.
func member_for(team: StringName, slot: int, kid_swap: bool = false) -> FamilyMember:
	if family.is_empty():
		return null
	var order: PackedStringArray = family_order
	if kid_swap:
		order = family_order_by_team.get(team, family_order)
	if order.is_empty():
		return family[0]
	return member(StringName(order[posmod(slot, order.size())]))

## THE member for a seat (PT15-2): every name, body, icon and gesture asks this,
## so a "Daughter" label is always on the daughter's body. Uses the active Kid
## Swap (`TeamTell.active_kid_swap`: the host's choice in a match).
func member_of(team: StringName, slot: int) -> FamilyMember:
	return member_for(team, slot, TeamTell.active_kid_swap())

## A member by id ("dad", "younger_girl" ...), or null.
func member(id: StringName) -> FamilyMember:
	for each: FamilyMember in family:
		if each != null and each.id == id:
			return each
	return null

var _member_scenes: Dictionary[String, PackedScene] = {}

## The model `who` is drawn as: its own baked body when it exists, else the
## theme's `figure_model`; null when neither is built.
func member_scene(who: FamilyMember) -> PackedScene:
	if who == null or who.model == "":
		return figure_scene()
	if not _member_scenes.has(who.model):
		var found: PackedScene = null
		if ResourceLoader.exists(who.model):
			found = load(who.model) as PackedScene
		_member_scenes[who.model] = found
	var scene: PackedScene = _member_scenes[who.model]
	return scene if scene != null else figure_scene()

## The colours the figure bakes paint each region of a body
## (`tools/rerig_character.gd` PAINT, `autobuild/figure_bake.mjs`): how
## `outfit_figure` knows which vertices are the shirt.
const OUTFIT_REGIONS: Dictionary[StringName, Color] = {
	&"bare": Color8(255, 255, 255),
	&"shirt": Color8(160, 174, 190),
	&"trim": Color8(200, 196, 160),
	&"trousers": Color8(128, 122, 116),
	&"shoes": Color8(80, 76, 72),
	# P2-6: the plain hair shapes; coloured per member (FamilyMember.hair_colour),
	# never by team.
	&"hair": Color8(122, 86, 58),
	# PT6-12: mom's blond streaks and the accessories. `hair_hi`, `glasses` and
	# `mustache` take `accessory_colours` (the same in both families); `apron`,
	# `cap` (also the boys' sweatband) and `backpack` a role in the member's outfit.
	&"hair_hi": Color8(214, 190, 120),
	&"glasses": Color8(30, 30, 34),
	&"mustache": Color8(70, 48, 34),
	&"apron": Color8(232, 226, 210),
	&"cap": Color8(96, 110, 140),
	&"backpack": Color8(110, 96, 80),
}

## Regions worn ON the head that may stand above the crown: left out of a body's
## height box with the hair (P2-6), so they never shrink anybody.
const HEADWEAR_REGIONS: Array[StringName] = [&"hair", &"hair_hi", &"cap"]

var _outfit_meshes: Dictionary[String, ArrayMesh] = {}

## Dresses an instanced figure in `who`'s outfit in `team`'s colours (D3): each
## skinned mesh is swapped for a copy whose painted regions carry the family
## palette's colours. Still one mesh, one material and one draw per body; the
## copies are made once per (body, team, member) and shared. `plain` (D3 option
## c), a theme with outfits off, or a team with no palette leaves the baked
## plain clothes. The member's hair colour (P2-6) is applied in every case, with
## or without a team. Drawn only.
func outfit_figure(art: Node3D, team: StringName, who: FamilyMember, plain: bool = false) -> void:
	if who == null:
		return
	var outfit: Dictionary[StringName, StringName] = {}
	var palette: Dictionary = {}
	if not plain and family_outfits and not who.outfit.is_empty():
		palette = family_palettes.get(team, {})
		if not palette.is_empty():
			outfit = who.outfit
	if outfit.is_empty() and who.hair_colour.a <= 0.0 and accessory_colours.is_empty() \
			and figure_skin.a <= 0.0:
		return
	var wearing: StringName = team if not outfit.is_empty() else &""
	for found: Node in art.find_children("*", "MeshInstance3D", true, false):
		var body: MeshInstance3D = found as MeshInstance3D
		if body.mesh == null or body.skin == null:
			continue
		var key: String = "%d|%s|%s|%s" % [body.mesh.get_instance_id(), wearing, who.id,
			"safe" if safe_palette and wearing != &"" else ""]
		if not _outfit_meshes.has(key):
			_outfit_meshes[key] = _outfit_mesh(body.mesh, outfit, palette, who.hair_colour)
		if _outfit_meshes[key] != null:
			body.mesh = _outfit_meshes[key]

## A copy of `source` with every vertex colour that is a region's paint replaced
## by the colour that region wears. The figure material multiplies the vertex
## colour (as sRGB) by its own putty albedo, so the stored colour is the wanted
## one divided by the albedo in linear light, to come out on screen as asked.
func _outfit_mesh(source: Mesh, outfit: Dictionary[StringName, StringName], palette: Dictionary,
		hair: Color = Color(0.0, 0.0, 0.0, 0.0)) -> ArrayMesh:
	var asked: Dictionary[StringName, Color] = {}
	for region: StringName in outfit:
		if palette.has(outfit[region]) and OUTFIT_REGIONS.has(region):
			asked[region] = palette[outfit[region]] as Color
	if hair.a > 0.0:
		asked[&"hair"] = hair
	for region: StringName in accessory_colours:
		if OUTFIT_REGIONS.has(region):
			asked[region] = accessory_colours[region]
	if figure_skin.a > 0.0:
		asked[&"bare"] = figure_skin
	var wear: Dictionary[StringName, Color] = {}
	var under: Color = figure.albedo_color.srgb_to_linear() if figure != null else Color.WHITE
	for region: StringName in asked:
		var want: Color = asked[region].srgb_to_linear()
		wear[region] = Color(minf(want.r / maxf(under.r, 0.01), 1.0), minf(want.g / maxf(under.g, 0.01), 1.0),
			minf(want.b / maxf(under.b, 0.01), 1.0)).linear_to_srgb()
	if wear.is_empty():
		return null
	var made: ArrayMesh = ArrayMesh.new()
	for surface: int in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(surface)
		if arrays[Mesh.ARRAY_COLOR] != null:
			var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for i: int in colours.size():
				var region: StringName = _outfit_region(colours[i])
				if wear.has(region):
					colours[i] = wear[region]
			arrays[Mesh.ARRAY_COLOR] = colours
		var keep: int = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		if source is ArrayMesh:
			keep &= (source as ArrayMesh).surface_get_format(surface)
		else:
			keep = 0
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _surface_lods(source, surface), keep)
		made.surface_set_material(surface, source.surface_get_material(surface))
	# The copy's hair no longer carries the hair paint: hand on the body's box.
	_body_boxes[made] = _body_box(source)
	return made

## The imported LODs of `source`'s surface (edge length -> indices), so a
## recoloured copy keeps them (PT6-12: the copies had none, so every figure was
## drawn at full detail at any distance). The
## copy keeps the source's vertex order, so the indices still fit.
static func _surface_lods(source: Mesh, surface: int) -> Dictionary:
	var lods: Dictionary = {}
	var data: Dictionary = RenderingServer.mesh_get_surface(source.get_rid(), surface)
	var count: int = int(data.get("index_count", 0))
	var main: PackedByteArray = data.get("index_data", PackedByteArray())
	if count <= 0 or main.is_empty():
		return lods
	var wide: bool = main.size() / count >= 4
	for lod: Dictionary in data.get("lods", []):
		var bytes: PackedByteArray = lod.get("index_data", PackedByteArray())
		var indices: PackedInt32Array = []
		if wide:
			indices = bytes.to_int32_array()
		else:
			for k: int in bytes.size() / 2:
				indices.append(bytes.decode_u16(k * 2))
		if not indices.is_empty():
			lods[float(lod.get("edge_length", 0.0))] = indices
	return lods

static var _body_boxes: Dictionary[Mesh, AABB] = {}

## A figure mesh's box WITHOUT its hair (P2-6). Hair may stand above the crown
## (mom's hairdo, a mohawk); a member's drawn height is its body's, so hair
## never shrinks anybody. A mesh with no hair paint gives its whole box.
static func _body_box(mesh: Mesh) -> AABB:
	if _body_boxes.has(mesh):
		return _body_boxes[mesh]
	var box: AABB = mesh.get_aabb()
	var body: AABB = AABB()
	var any_body: bool = false
	var any_hair: bool = false
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		if arrays[Mesh.ARRAY_COLOR] == null:
			any_hair = false
			break
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i: int in points.size():
			if HEADWEAR_REGIONS.has(_outfit_region(colours[i])):
				any_hair = true
			elif any_body:
				body = body.expand(points[i])
			else:
				body = AABB(points[i], Vector3.ZERO)
				any_body = true
	if any_hair and any_body:
		box = body
	_body_boxes[mesh] = box
	return box

## The painted region a baked vertex colour belongs to (the nearest paint).
static func _outfit_region(colour: Color) -> StringName:
	var best: StringName = &"bare"
	var nearest: float = INF
	for region: StringName in OUTFIT_REGIONS:
		var paint: Color = OUTFIT_REGIONS[region]
		var off: float = Vector3(colour.r - paint.r, colour.g - paint.g, colour.b - paint.b).length_squared()
		if off < nearest:
			nearest = off
			best = region
	return best

## Sizes an instanced figure and applies the bone nudges (the theme's shared
## ones times `who`'s own). Origin stays at the feet, also when a nudge shortens
## the legs. With a member the figure is drawn at exactly the member's height,
## measured AFTER the nudges (a bigger head makes a taller figure, so the body
## is scaled down to make up for it); without one it is only capped at
## `figure_height`, as before P2-1. Only reads local transforms, so it works
## before the figure is in the tree.
func shape_figure(art: Node3D, who: FamilyMember = null) -> void:
	art.scale = Vector3.ONE
	art.position = Vector3.ZERO
	var natural: float = 0.0
	for child: Node in art.get_children():
		natural = maxf(natural, _model_height(child, Transform3D.IDENTITY))
	var scales: Dictionary[StringName, Vector3] = figure_bone_scales.duplicate()
	if who != null:
		for bone_name: StringName in who.bone_scales:
			scales[bone_name] = scales.get(bone_name, Vector3.ONE) * who.bone_scales[bone_name]
	var grown: float = 0.0  # crown raised by the nudges, model units
	var lifted: float = 0.0  # feet raised by the nudges (shorter legs)
	for skeleton: Node in art.find_children("*", "Skeleton3D", true, false):
		var bones: Skeleton3D = skeleton as Skeleton3D
		var kept: Dictionary[StringName, Vector3] = _reshape(art, bones, scales)
		for bone_name: StringName in scales:
			var bone: int = bones.find_bone(bone_name)
			if bone >= 0:
				bones.set_bone_pose_scale(bone, kept[bone_name] if kept.has(bone_name) else bones.get_bone_rest(bone).basis.get_scale())
		var to_art: Transform3D = _chain(art, bones)
		var head: int = bones.find_bone(&"Head")
		if head >= 0:
			var rest_at: Vector3 = to_art * bones.get_bone_global_rest(head).origin
			var posed: Transform3D = bones.get_bone_global_pose(head)
			var stretch: float = posed.basis.get_scale().y / bones.get_bone_global_rest(head).basis.get_scale().y
			grown = maxf(grown, (to_art * posed.origin).y - rest_at.y + (natural - rest_at.y) * (stretch - 1.0))
		var foot: int = bones.find_bone(&"foot_l")
		if foot >= 0:
			lifted = maxf(lifted, (to_art * bones.get_bone_global_pose(foot).origin).y
				- (to_art * bones.get_bone_global_rest(foot).origin).y)
	var drawn: float = natural + grown - lifted
	if drawn <= 0.0:
		return
	var factor: float = 1.0
	if who != null:
		factor = minf(who.height, figure_height) / drawn
	elif drawn > figure_height:
		# Only ever DOWN without a member: a shorter body keeps its own height.
		factor = figure_height / drawn
	art.scale = Vector3.ONE * factor
	art.position = Vector3(0.0, -lifted * factor, 0.0)
## PT14-4: a nudge whose x / y / z differ by more than SHEAR_LIMIT, on a bone
## with bones below it, sheared everything below it whenever one of them turned
## (a scale is in the parent's axes): mom's arms twisted and stretched in carry
## (her spine_03 and upper arms), the legs of every pelvis nudge in a stride.
## Such a nudge moves into the MESH instead: the vertices are put where the
## nudged rig drew them at rest, the bone keeps scale one, and every joint below
## it keeps the place the nudge gave it (a pose position: the clips key only the
## pelvis's), so the rest pose looks exactly as before and nothing shears when it
## moves. Head and hands keep theirs as bone scales (nothing turns below them).
const SHEAR_LIMIT: float = 0.05
## (The pelvis too: moved, the younger girl's carry fell 0.1 cm short of its
## 0.5 cm margin over her crown, and CarryIK is not retuned; its nudges are x / z
## only. The forearms are near-leaf: only the hand and fingers below them.)
const KEEP_AS_BONE: Array[StringName] = [&"Head", &"hand_l", &"hand_r", &"pelvis", &"lowerarm_l", &"lowerarm_r"]
## Reshaped meshes, by source mesh and nudges (each member's body is built once).
static var _reshaped: Dictionary[String, ArrayMesh] = {}

## Whether nudge `s` moves into the mesh on a bone named `bone_name` with
## `children` bones below it.
static func moves_into_mesh(bone_name: StringName, s: Vector3, children: int) -> bool:
	if KEEP_AS_BONE.has(bone_name) or children == 0:
		return false
	return maxf(s.x, maxf(s.y, s.z)) - minf(s.x, minf(s.y, s.z)) > SHEAR_LIMIT + 1e-6

## Applies the mesh half of `scales` to `bones`' skinned meshes under `art` and
## the joint positions it needs; returns the nudges left as bone scales.
func _reshape(art: Node3D, bones: Skeleton3D, scales: Dictionary[StringName, Vector3]) -> Dictionary[StringName, Vector3]:
	var kept: Dictionary[StringName, Vector3] = {}
	var moved: bool = false
	for bone_name: StringName in scales:
		var bone: int = bones.find_bone(bone_name)
		if bone >= 0 and moves_into_mesh(bone_name, scales[bone_name], bones.get_bone_children(bone).size()):
			moved = true
		else:
			kept[bone_name] = scales[bone_name]
	if not moved:
		return kept
	var count: int = bones.get_bone_count()
	var old_g: Array[Transform3D] = []
	var new_g: Array[Transform3D] = []
	old_g.resize(count)
	new_g.resize(count)
	var done: PackedByteArray = []
	done.resize(count)
	var order: Array[int] = []
	# Parents first.
	while order.size() < count:
		for b: int in count:
			var parent: int = bones.get_bone_parent(b)
			if done[b] == 0 and (parent < 0 or done[parent] == 1):
				done[b] = 1
				order.append(b)
	for b: int in order:
		var bone_name: StringName = StringName(bones.get_bone_name(b))
		var rest: Transform3D = bones.get_bone_rest(b)
		var parent: int = bones.get_bone_parent(b)
		var old_p: Transform3D = old_g[parent] if parent >= 0 else Transform3D.IDENTITY
		var new_p: Transform3D = new_g[parent] if parent >= 0 else Transform3D.IDENTITY
		# As Skeleton3D builds a pose: the rest's turn, then the pose scale (a
		# nudge replaces the rest's own scale).
		var rot: Basis = Basis(rest.basis.get_rotation_quaternion())
		var own: Vector3 = rest.basis.get_scale()
		old_g[b] = old_p * Transform3D(rot.scaled_local(scales.get(bone_name, own)), rest.origin)
		var at: Vector3 = new_p.affine_inverse() * old_g[b].origin if parent >= 0 else rest.origin
		new_g[b] = new_p * Transform3D(rot.scaled_local(kept.get(bone_name, own)), at)
		bones.set_bone_pose_position(b, at)
	for found: Node in art.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = found as MeshInstance3D
		if view.mesh == null or view.skin == null or view.mesh.has_meta(&"reshaped"):
			continue
		var key: String = "%d|%s" % [view.mesh.get_instance_id(), str(scales)]
		if not _reshaped.has(key):
			_reshaped[key] = _reshaped_mesh(view.mesh, view.skin, bones, old_g, new_g)
		view.mesh = _reshaped[key]
	return kept

## `mesh` with every vertex (and normal) moved from where the rig `old_g` draws
## it at rest to the bind position that the rig `new_g` draws at the same place.
static func _reshaped_mesh(mesh: Mesh, skin: Skin, bones: Skeleton3D, old_g: Array[Transform3D],
		new_g: Array[Transform3D]) -> ArrayMesh:
	var old_m: Array[Transform3D] = []
	var new_m: Array[Transform3D] = []
	for i: int in skin.get_bind_count():
		var b: int = skin.get_bind_bone(i)
		if b < 0:
			b = bones.find_bone(skin.get_bind_name(i))
		var bind: Transform3D = skin.get_bind_pose(i)
		old_m.append(old_g[maxi(b, 0)] * bind)
		new_m.append(new_g[maxi(b, 0)] * bind)
	var made: ArrayMesh = ArrayMesh.new()
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var ix: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per: int = ix.size() / maxi(verts.size(), 1)
		for v: int in verts.size():
			# The blended skinning transforms, column by column.
			var ac: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			var mc: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			for k: int in per:
				var weight: float = w[v * per + k]
				if weight <= 0.0:
					continue
				var o: Transform3D = old_m[ix[v * per + k]]
				var n: Transform3D = new_m[ix[v * per + k]]
				ac[0] += o.basis.x * weight; ac[1] += o.basis.y * weight; ac[2] += o.basis.z * weight
				ac[3] += o.origin * weight
				mc[0] += n.basis.x * weight; mc[1] += n.basis.y * weight; mc[2] += n.basis.z * weight
				mc[3] += n.origin * weight
			var a: Transform3D = Transform3D(Basis(ac[0], ac[1], ac[2]), ac[3])
			var m: Transform3D = Transform3D(Basis(mc[0], mc[1], mc[2]), mc[3])
			if absf(m.basis.determinant()) < 1e-12:
				continue
			var to: Transform3D = m.affine_inverse() * a
			verts[v] = to * verts[v]
			if v < normals.size():
				normals[v] = (to.basis.inverse().transposed() * normals[v]).normalized()
		arrays[Mesh.ARRAY_VERTEX] = verts
		if not normals.is_empty():
			arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null
		var flags: int = mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		made.surface_set_material(s, mesh.surface_get_material(s))
		made.surface_set_name(s, mesh.surface_get_name(s))
	made.set_meta(&"reshaped", true)
	return made

## The transform from `node`'s space into `top`'s (top's own transform excluded).
static func _chain(top: Node3D, node: Node3D) -> Transform3D:
	var at: Transform3D = Transform3D.IDENTITY
	var walk: Node = node
	while walk != null and walk != top:
		var spatial: Node3D = walk as Node3D
		if spatial != null:
			at = spatial.transform * at
		walk = walk.get_parent()
	return at

## Height of the tallest mesh at or under `node`, in the units of whatever
## `above` maps into (the meshes sit under a scaled armature, so their own AABB
## is in the source's metres).
static func _model_height(node: Node, above: Transform3D) -> float:
	var here: Transform3D = above
	var spatial: Node3D = node as Node3D
	if spatial != null:
		here = above * spatial.transform
	var tallest: float = 0.0
	var mesh_view: MeshInstance3D = node as MeshInstance3D
	if mesh_view != null and mesh_view.mesh != null:
		tallest = (here * _body_box(mesh_view.mesh)).size.y
	for child: Node in node.get_children():
		tallest = maxf(tallest, _model_height(child, here))
	return tallest

## Replaces every material under `root` from the theme. Surfaces whose source
## material is named in `by_source_name` get that; the rest get `fallback`.
## Uses surface overrides, so the imported mesh itself is never modified.
func dress(root: Node, fallback: StandardMaterial3D) -> void:
	var mesh_view: MeshInstance3D = root as MeshInstance3D
	if mesh_view != null and mesh_view.mesh != null:
		for surface: int in mesh_view.mesh.get_surface_count():
			var own: Material = mesh_view.mesh.surface_get_material(surface)
			var named: StandardMaterial3D = null
			if own != null:
				named = by_source_name.get(own.resource_name, null)
			var kept: BaseMaterial3D = own as BaseMaterial3D
			if named == null and kept != null and kept.albedo_texture != null:
				# PT15-12: a prop imported with --keep-textures wears its own maps.
				_note_normal_map(kept)
				mesh_view.set_surface_override_material(surface, kept)
				continue
			mesh_view.set_surface_override_material(surface, named if named != null else fallback)
	for child: Node in root.get_children():
		dress(child, fallback)

## PT15-12: every material drawn with a normal map (the theme's own and the
## props' kept ones), so the Low preset can switch them all off at once. Shared
## resources: one toggle changes every piece that wears them.
static var _normal_mapped: Array[BaseMaterial3D] = []
static var normal_maps_on: bool = true

func _note_normal_map(material: BaseMaterial3D) -> void:
	if material.normal_texture == null or _normal_mapped.has(material):
		return
	_normal_mapped.append(material)
	material.normal_enabled = normal_maps_on

## Normal maps on (High, Medium) or off (Low): one texture fetch fewer per pixel
## on every furniture surface.
func set_normal_maps(on: bool) -> void:
	normal_maps_on = on
	for material: StandardMaterial3D in by_source_name.values():
		_note_normal_map(material)
	# PT22-8: a floor finish with a normal map (the kitchen tile) too.
	for material: StandardMaterial3D in floors.values():
		if material != null:
			_note_normal_map(material)
	for material: BaseMaterial3D in _normal_mapped:
		material.normal_enabled = on

## An imported prop (a `res://art/props/*.glb` written by tools/import_asset.gd),
## instanced and dressed from the theme; null when the file is not there, so the
## caller keeps its primitive (art stays optional, godot/art/README.md). Drawn
## only: an art mesh never has collision and the simulation never reads it.
func prop_instance(path: String) -> Node3D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var made: Node3D = scene.instantiate() as Node3D
	if made == null:
		return null
	dress(made, prop)
	apply_library(made, path)
	return made

## PT24-3: after `dress`, every surface under `root` that the model map
## (`MaterialLibrary.for_model`) names for `model_path` wears the library
## material, or its graded own texture when kept. A surface the theme maps by
## its source name (`by_source_name`, e.g. the fridge's atlas) keeps the
## theme's. Surface overrides only: the imported mesh is never changed.
func apply_library(root: Node, model_path: String) -> void:
	var mesh_view: MeshInstance3D = root as MeshInstance3D
	if mesh_view != null and mesh_view.mesh != null:
		for surface: int in mesh_view.mesh.get_surface_count():
			var own: Material = mesh_view.mesh.surface_get_material(surface)
			if own == null or by_source_name.has(own.resource_name):
				continue
			var swap: Material = MaterialLibrary.for_model(model_path, own)
			if swap == null:
				continue
			if swap is BaseMaterial3D:
				_note_normal_map(swap as BaseMaterial3D)
			mesh_view.set_surface_override_material(surface, swap)
	for child: Node in root.get_children():
		apply_library(child, model_path)

## Puts the D3 (c) wristband on a shaped figure: a short ring on the left
## forearm just above the wrist joint, riding the `lowerarm_l` bone so it follows
## every clip, in a satin copy of the figure material tinted the family colour.
## Returns the band, or null when the figure has no skin or no such bones.
## Drawn only, like the figure.
func add_wristband(art: Node3D, team: StringName) -> MeshInstance3D:
	for found: Node in art.find_children("*", "MeshInstance3D", true, false):
		var body: MeshInstance3D = found as MeshInstance3D
		if body.mesh == null or body.skin == null:
			continue
		var bones: Skeleton3D = body.get_node_or_null(body.skeleton) as Skeleton3D
		if bones == null:
			continue
		# The skinned mesh is in the source's metres under a scaled armature: how
		# many model units one mesh unit is, so width and clearance convert.
		var per_unit: float = _chain(art, body).basis.get_scale().x
		if per_unit <= 0.0:
			per_unit = 1.0
		var fit: Dictionary = _wrist_fit(body, wristband_width / per_unit)
		if fit.is_empty():
			return null
		var attach: BoneAttachment3D = BoneAttachment3D.new()
		attach.bone_name = "lowerarm_l"
		bones.add_child(attach)
		var band: MeshInstance3D = MeshInstance3D.new()
		var ring: CylinderMesh = CylinderMesh.new()
		var widest: float = fit["widest"]
		var radius: float = widest + wristband_clearance / per_unit if widest > 0.0 \
			else wristband_radius / per_unit
		ring.top_radius = radius
		ring.bottom_radius = radius
		ring.height = wristband_width / per_unit
		ring.radial_segments = 14
		ring.rings = 1
		band.mesh = ring
		# The ring is built in the mesh's bind space (where it was measured) and
		# carried into the bone's own space by the bone's bind pose.
		band.transform = fit["bind"] * fit["place"]
		band.material_override = wristband_material(team)
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		attach.add_child(band)
		return band
	return null

## The band's material for `team`: the figure's satin finish in the family colour.
func wristband_material(team: StringName) -> StandardMaterial3D:
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_color = family_colour(team)
	made.roughness = figure.roughness if figure != null else 0.7
	if figure != null and figure.rim_enabled:
		made.rim_enabled = true
		made.rim = figure.rim
		made.rim_tint = figure.rim_tint
	return made

var _wrist_fits: Dictionary[int, Dictionary] = {}

## Where the band goes on `body`'s mesh and how big it is, measured once per
## mesh, all in the mesh's own (bind) units: the ring's centre and axis on the
## elbow->wrist line, and `widest`, the farthest forearm/hand vertex from that
## axis within a slab `width` long (0 when none was found). Only vertices the
## forearm or hand mostly carry are measured: the arms hang beside the hips in
## the rest pose, so a slab alone would catch the thigh. Empty when the skin
## lacks the bones.
func _wrist_fit(body: MeshInstance3D, width: float) -> Dictionary:
	var key: int = body.mesh.get_instance_id()
	if _wrist_fits.has(key):
		return _wrist_fits[key]
	var skin: Skin = body.skin
	var fore: int = -1
	var hand: int = -1
	for i: int in skin.get_bind_count():
		var named: StringName = skin.get_bind_name(i)
		if named == &"lowerarm_l":
			fore = i
		elif named == &"hand_l":
			hand = i
	if fore < 0 or hand < 0:
		_wrist_fits[key] = {}
		return {}
	var elbow: Vector3 = skin.get_bind_pose(fore).affine_inverse().origin
	var wrist: Vector3 = skin.get_bind_pose(hand).affine_inverse().origin
	var axis: Vector3 = (wrist - elbow).normalized()
	var centre: Vector3 = elbow.lerp(wrist, wristband_along)
	var reach: float = width * 0.5
	var widest: float = 0.0
	for surface: int in body.mesh.get_surface_count():
		var arrays: Array = body.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		if joints.is_empty() or points.is_empty():
			continue
		var per: int = joints.size() / points.size()
		for v: int in points.size():
			var carried: float = 0.0
			for k: int in per:
				var joint: int = joints[v * per + k]
				if joint == fore or joint == hand:
					carried += weights[v * per + k]
			if carried < 0.5:
				continue
			var off: Vector3 = points[v] - centre
			var along: float = off.dot(axis)
			if absf(along) > reach:
				continue
			widest = maxf(widest, (off - axis * along).length())
	# Cylinder axis (+y) along the forearm.
	var turn: Basis = Basis(Quaternion(Vector3.UP, axis))
	var fit: Dictionary = {
		"widest": widest,
		"place": Transform3D(turn, centre),
		"bind": skin.get_bind_pose(fore),
	}
	_wrist_fits[key] = fit
	return fit

## Every mesh under `root` drawn in one material (a figure: STYLE §2.3 is a
## single material for the whole body). Through material_override, which the
## body fade (MatchRender._set_opacity) fades in place - hence one copy per body.
static func dress_whole(root: Node, material: StandardMaterial3D) -> void:
	var mesh_view: MeshInstance3D = root as MeshInstance3D
	if mesh_view != null:
		mesh_view.material_override = material
	for child: Node in root.get_children():
		dress_whole(child, material)

## A box of `size`, centred on the origin, with each face coloured by which way
## it faces: up = floor (or lawn), down = ceiling, sides = wall. One surface, so
## one draw call, like the BoxMesh it replaces.
func blockout_box(size: Vector3, top_colour: Color) -> ArrayMesh:
	var half: Vector3 = size * 0.5
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# normal, then the two in-face axes chosen so (u x v) == normal (CCW from outside).
	var faces: Array[Array] = [
		[Vector3.UP, Vector3(0, 0, 1), Vector3(1, 0, 0), top_colour],
		[Vector3.DOWN, Vector3(1, 0, 0), Vector3(0, 0, 1), ceiling_colour],
		[Vector3.RIGHT, Vector3(0, 1, 0), Vector3(0, 0, 1), wall_colour],
		[Vector3.LEFT, Vector3(0, 0, 1), Vector3(0, 1, 0), wall_colour],
		[Vector3.BACK, Vector3(1, 0, 0), Vector3(0, 1, 0), wall_colour],
		[Vector3.FORWARD, Vector3(0, 1, 0), Vector3(1, 0, 0), wall_colour],
	]
	for face: Array in faces:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var colour: Color = face[3]
		var centre: Vector3 = n * half
		var du: Vector3 = u * half
		var dv: Vector3 = v * half
		var corners: Array[Vector3] = [
			centre - du - dv, centre + du - dv, centre + du + dv, centre - du + dv,
		]
		tool.set_normal(n)
		tool.set_color(colour)
		# Godot's front faces are clockwise seen from outside.
		for index: int in [0, 2, 1, 0, 3, 2]:
			tool.set_normal(n)
			tool.set_color(colour)
			tool.add_vertex(corners[index])
	tool.set_material(blockout)
	return tool.commit()
