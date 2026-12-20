extends SceneTree
## PT17-3: draws the house dressing's picture atlas and writes it to
## art/props/dressing/dressing_atlas.png, then quits. Run WINDOWED (the
## portraits and the lettering are real renders; headless draws nothing),
## through node:  node autobuild/make_portraits.mjs [--preview]
##   godot --path godot --script res://tools/make_portraits.gd -- <out dir> [--preview]
##
## One texture for every picture on the walls, so the dressing's paint material
## takes it and a house's dressing stays two draws (FurnitureDresser; the
## approach view is at 440 of its 445-draw gate). The layout is
## FurnitureDresser.ATLAS_*; index 0 is House A (team_a, classic), 1 House B
## (team_b, modern):
##   portraits      the real family members of each house in their outfits,
##                  blank faces, in front of a studio backdrop (A: a painted
##                  brown backdrop, warm light, varnish and canvas; B: a pale
##                  seamless backdrop, even light, a clean print)
##   certificates   "CERTIFICATE OF EXCELLENCE", gold (A) or silver (B)
##   clocks         a clock face each (A: roman numerals on cream, B: bars on white)
##   pictures       six landscape views, made from CC0 Poly Haven HDRIs
##                  (autobuild/fetch_hdri.mjs): 0-2 painted (A), 3-5 photos (B)
##   white          the block every plain-coloured dressing face samples
## `--preview` writes preview.png instead: each HDRI's horizon band with a tick
## every 30 degrees of yaw (yaw 0 in the middle), to choose the views.

const SETTLE: int = 12
## [slug, yaw deg, pitch deg, horizontal fov deg] per picture, by atlas index.
const PICTURES: Array[Array] = [
	["alps_field", 15.0, 7.0, 62.0],
	["autumn_meadow", -12.0, 8.0, 66.0],
	["autumn_hill_view", -32.0, -2.0, 62.0],
	["drakensberg_solitary_mountain", 28.0, -1.0, 60.0],
	["fish_hoek_beach", -146.0, 3.0, 44.0],
	["farm_field", 36.0, -3.0, 62.0],
	# PT21-2: six more (6-8 A's paintings, 9-11 B's photos), so no floor of a
	# house shows one picture twice.
	["evening_meadow", 60.0, 4.0, 60.0],
	["autumn_hill_view", -120.0, 0.0, 60.0],
	["flower_hillside", 75.0, -4.0, 60.0],
	["fish_hoek_beach", 150.0, 4.0, 50.0],
	["alps_field", 160.0, 6.0, 56.0],
	["autumn_meadow", 125.0, 6.0, 62.0],
]
const PREVIEW_SLUGS: Array[String] = ["alps_field", "autumn_hill_view", "evening_meadow",
	"bloem_hill_01", "drakensberg_solitary_mountain", "fish_hoek_beach", "flower_hillside",
	"autumn_meadow", "farm_field"]
const TEAMS: Array[StringName] = [&"team_a", &"team_b"]
## Studio backdrops: [base, light patch behind the heads].
const BACKDROPS: Array[Array] = [
	[Color(0.20, 0.17, 0.12), Color(0.46, 0.40, 0.29)],
	[Color(0.70, 0.71, 0.72), Color(0.90, 0.90, 0.89)],
]
const GOLD_INK: Color = Color(0.62, 0.47, 0.18)
const SILVER_INK: Color = Color(0.42, 0.45, 0.50)
const TEXT_INK: Color = Color(0.17, 0.14, 0.11)

var _out: String = "res://art/props/dressing"
var _frames: int = 0
var _atlas: Image = null
## [atlas rect, viewport, post Callable(Image, int) or invalid, house]
var _jobs: Array[Array] = []
var _hdri_dir: String = ""
var _posed: Array[Node3D] = []

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var preview: bool = args.has("--preview")
	for arg: String in args:
		if not arg.begins_with("--"):
			_out = arg
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_hdri_dir = ProjectSettings.globalize_path("res://").path_join("../autobuild/Incoming/polyhaven_hdri").simplify_path()
	if preview:
		_write_preview()
		quit(0)
		return
	var size: Vector2i = FurnitureDresser.ATLAS_SIZE
	_atlas = Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	_atlas.fill(Color(0.5, 0.5, 0.5))
	_atlas.fill_rect(FurnitureDresser.ATLAS_WHITE, Color.WHITE)
	var started: int = Time.get_ticks_msec()
	for i: int in PICTURES.size():
		_atlas.blit_rect(_picture(i), Rect2i(Vector2i.ZERO, FurnitureDresser.ATLAS_PICTURES[i].size),
			FurnitureDresser.ATLAS_PICTURES[i].position)
	print("pictures in %d ms" % (Time.get_ticks_msec() - started))
	for i: int in FurnitureDresser.ATLAS_RUGS.size():
		_atlas.blit_rect(_rug_fabric(i), Rect2i(Vector2i.ZERO, FurnitureDresser.ATLAS_RUGS[i].size),
			FurnitureDresser.ATLAS_RUGS[i].position)
	for house: int in 2:
		_jobs.append([FurnitureDresser.ATLAS_PORTRAITS[house], _portrait_view(house), _finish_portrait, house])
		var cert: Rect2i = FurnitureDresser.ATLAS_CERTIFICATES[house]
		_jobs.append([cert, _flat_view(_certificate_base(house, cert.size * 2),
			func(on: Control) -> void: _certificate_letters(on, house, cert.size * 2)), Callable(), house])
		var clock: Rect2i = FurnitureDresser.ATLAS_CLOCKS[house]
		_jobs.append([clock, _flat_view(_clock_base(house, clock.size * 2),
			func(on: Control) -> void: _clock_letters(on, house, clock.size * 2)), Callable(), house])

func _process(_delta: float) -> bool:
	_frames += 1
	if _atlas == null:
		return _frames > 60
	if _frames == 3:
		_pose_family()
	if _frames == SETTLE:
		for job: Array in _jobs:
			var rect: Rect2i = job[0]
			var image: Image = (job[1] as SubViewport).get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			image.resize(rect.size.x, rect.size.y, Image.INTERPOLATE_LANCZOS)
			var post: Callable = job[2]
			if post.is_valid():
				post.call(image, int(job[3]))
			_atlas.blit_rect(image, Rect2i(Vector2i.ZERO, rect.size), rect.position)
		_atlas.save_png(_out.path_join("dressing_atlas.png"))
		print("saved dressing_atlas.png %s" % _atlas.get_size())
		return true
	return _frames > 90

# ---------------------------------------------------------------- portraits

## A 3D SubViewport at twice the atlas size: the house's four family members in
## their outfits (as in a match: ArtTheme.member_for, no Kid Swap), parents
## behind and children in front, in the idle pose, before a studio backdrop.
func _portrait_view(house: int) -> SubViewport:
	var rect: Rect2i = FurnitureDresser.ATLAS_PORTRAITS[house]
	var view: SubViewport = SubViewport.new()
	view.size = rect.size * 2
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = BACKDROPS[house][0]
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.56, 0.48) if house == 0 else Color(0.66, 0.68, 0.72)
	environment.ambient_light_energy = 0.55 if house == 0 else 0.5
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	view.add_child(world)
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.9, 0.76) if house == 0 else Color(1.0, 0.98, 0.95)
	key.light_energy = 1.25 if house == 0 else 0.95
	key.shadow_enabled = true
	view.add_child(key)
	# From high front-left (A, a painter's window light) or nearly frontal (B).
	key.look_at_from_position(Vector3(-300.0, 420.0, 520.0) if house == 0 else Vector3(-120.0, 300.0, 600.0),
		Vector3(0.0, 110.0, 0.0), Vector3.UP)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.light_energy = 0.25 if house == 0 else 0.45
	fill.light_color = Color(0.75, 0.8, 0.9)
	view.add_child(fill)
	fill.look_at_from_position(Vector3(400.0, 200.0, 400.0), Vector3(0.0, 110.0, 0.0), Vector3.UP)
	_backdrop(view, house)
	_stand_family(view, TEAMS[house])
	var camera: Camera3D = Camera3D.new()
	camera.fov = 22.0
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 122.0, 640.0), Vector3(0.0, 104.0, 20.0), Vector3.UP)
	camera.current = true
	return view

## An unshaded backdrop card with a soft light patch behind the heads, and a
## shaded floor of the same colour under the feet (it takes their shadows).
func _backdrop(view: SubViewport, house: int) -> void:
	var size: Vector2i = Vector2i(256, 256)
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var base: Color = BACKDROPS[house][0]
	var light: Color = BACKDROPS[house][1]
	for y: int in size.y:
		for x: int in size.x:
			var p: Vector2 = Vector2(float(x) / size.x - 0.5, float(y) / size.y - 0.42)
			var glow: float = clampf(1.0 - p.length() * 1.9, 0.0, 1.0)
			glow = glow * glow * (3.0 - 2.0 * glow)
			var c: Color = base.lerp(light, glow)
			if house == 0:
				# A painted cloth backdrop: soft mottling.
				var mottle: float = sin(float(x) * 0.09 + sin(float(y) * 0.05) * 2.0) * 0.5 \
					+ sin(float(y) * 0.07 + float(x) * 0.031) * 0.5
				c = c.lerp(c.darkened(0.25), clampf(mottle * 0.35 + 0.2, 0.0, 1.0))
			image.set_pixel(x, y, c)
	var card: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(900.0, 700.0)
	card.mesh = quad
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = ImageTexture.create_from_image(image)
	card.material_override = material
	card.position = Vector3(0.0, 200.0, -160.0)
	view.add_child(card)
	var floor_view: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(900.0, 600.0)
	floor_view.mesh = plane
	var ground: StandardMaterial3D = StandardMaterial3D.new()
	ground.albedo_color = base.lerp(light, 0.35)
	ground.roughness = 1.0
	floor_view.material_override = ground
	floor_view.position = Vector3(0.0, 0.0, 140.0)
	view.add_child(floor_view)

## The four members of `team` built as a match builds them, the two tallest
## behind, the two others in front, each turned a little toward the middle.
func _stand_family(view: SubViewport, team: StringName) -> void:
	var theme: ArtTheme = ArtTheme.current()
	var members: Array[FamilyMember] = []
	for slot: int in 4:
		var who: FamilyMember = theme.member_for(team, slot, false)
		if who != null:
			members.append(who)
	members.sort_custom(func(a: FamilyMember, b: FamilyMember) -> bool: return a.height > b.height)
	# Parents behind, side by side; the children in front and out to each side,
	# so all four heads show.
	var spots: Array[Vector3] = [Vector3(-22.0, 0.0, 0.0), Vector3(24.0, 0.0, 0.0),
		Vector3(-58.0, 0.0, 42.0), Vector3(60.0, 0.0, 40.0)]
	for i: int in members.size():
		var who: FamilyMember = members[i]
		var scene: PackedScene = theme.member_scene(who)
		if scene == null:
			push_error("make_portraits: no model for %s" % who.id)
			continue
		var art: Node3D = scene.instantiate() as Node3D
		ArtTheme.dress_whole(art, theme.figure_material(team))
		theme.outfit_figure(art, team, who, false)
		theme.shape_figure(art, who)
		var holder: Node3D = Node3D.new()
		holder.add_child(art)
		view.add_child(holder)
		var at: Vector3 = spots[mini(i, spots.size() - 1)]
		holder.position = at
		holder.rotation.y = deg_to_rad(-signf(at.x) * 9.0)
		_posed.append(art)

## Poses every member a few frames in (posing in _initialize left them in the
## rest pose).
func _pose_family() -> void:
	for i: int in _posed.size():
		if not FigureAnimation.pose(_posed[i], &"idle", 0.4 + 0.35 * float(i)):
			push_error("make_portraits: no idle clip for a member")

## A: a varnished oil portrait (warm, darker edges, a faint canvas weave).
## B: a clean print (a touch of contrast).
func _finish_portrait(image: Image, house: int) -> void:
	var w: int = image.get_width()
	var h: int = image.get_height()
	for y: int in h:
		for x: int in w:
			var c: Color = image.get_pixel(x, y)
			if house == 0:
				var p: Vector2 = Vector2(float(x) / w - 0.5, float(y) / h - 0.45)
				var edge: float = clampf(p.length() * 1.6 - 0.25, 0.0, 1.0)
				c = Color(c.r * 1.04, c.g * 0.98, c.b * 0.84).darkened(edge * 0.45)
				var weave: float = (sin(float(x) * 2.1) * sin(float(y) * 2.1)) * 0.025
				c = Color(c.r + weave, c.g + weave, c.b + weave)
			else:
				c = Color(_contrast(c.r), _contrast(c.g), _contrast(c.b))
			image.set_pixel(x, y, c.clamp())

static func _contrast(v: float) -> float:
	return clampf((v - 0.5) * 1.08 + 0.51, 0.0, 1.0)

# ---------------------------------------------------------------- flat pieces

## A SubViewport showing `base` with `letters` drawn over it (a Control's draw).
func _flat_view(base: Image, letters: Callable) -> SubViewport:
	var view: SubViewport = SubViewport.new()
	view.size = base.get_size()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var picture: TextureRect = TextureRect.new()
	picture.texture = ImageTexture.create_from_image(base)
	picture.size = Vector2(base.get_size())
	view.add_child(picture)
	var over: Control = Control.new()
	over.size = Vector2(base.get_size())
	over.draw.connect(func() -> void: letters.call(over))
	view.add_child(over)
	return view

func _hash(p: Vector2) -> float:
	return fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0)

## The certificate's paper: parchment (A) or white card (B), an engraved border
## band of crossing waves, a thin rule inside it, and a foil seal with ribbons.
func _certificate_base(house: int, size: Vector2i) -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var paper: Color = Color(0.94, 0.90, 0.80) if house == 0 else Color(0.96, 0.96, 0.95)
	var ink: Color = GOLD_INK if house == 0 else SILVER_INK
	var seal_c: Vector2 = Vector2(size.x * 0.5, size.y * 0.80)
	var seal_r: float = size.y * 0.095
	for y: int in size.y:
		for x: int in size.x:
			var p: Vector2 = Vector2(x + 0.5, y + 0.5)
			var fibre: float = (_hash(Vector2(floorf(p.x / 3.0), floorf(p.y))) - 0.5) * 0.025
			var c: Color = Color(paper.r + fibre, paper.g + fibre, paper.b + fibre)
			if house == 0:
				var centre: Vector2 = Vector2(size) * 0.5
				c = c.darkened(clampf((p - centre).length() / centre.length() - 0.55, 0.0, 1.0) * 0.18)
			var edge: float = minf(minf(p.x, p.y), minf(size.x - p.x, size.y - p.y))
			if edge > 26.0 and edge < 70.0:
				# Two families of waves crossing: a guilloche band.
				var along: float = p.x + p.y if absf(p.x - size.x * 0.5) / size.x > absf(p.y - size.y * 0.5) / size.y else p.x - p.y
				var wave: float = sin(along * 0.11 + sin(edge * 0.24) * 2.2)
				var wave2: float = sin(along * 0.11 - sin(edge * 0.24) * 2.2)
				var line: float = maxf(1.0 - absf(wave) * 6.0, 1.0 - absf(wave2) * 6.0)
				c = c.lerp(ink, clampf(line, 0.0, 1.0) * 0.8)
			if (edge > 24.0 and edge < 27.0) or (edge > 69.0 and edge < 72.0) or (edge > 84.0 and edge < 87.0):
				c = c.lerp(ink, 0.9)
			# The seal: a foil disc with a notched rim, two ribbon tails.
			var to: Vector2 = p - seal_c
			var angle: float = atan2(to.y, to.x)
			var rim: float = seal_r * (1.0 + 0.06 * sin(angle * 28.0))
			var tail: bool = to.y > 0.0 and to.y < seal_r * 2.1 and absf(absf(to.x) - seal_r * 0.45 - to.y * 0.25) < seal_r * 0.22 \
				and not (to.y > seal_r * 1.8 and absf(absf(to.x) - seal_r * 0.45 - to.y * 0.25) < (to.y - seal_r * 1.8) * 1.2)
			if tail and to.length() > rim * 0.9:
				c = Color(0.55, 0.12, 0.12) if house == 0 else Color(0.14, 0.2, 0.36)
			if to.length() < rim:
				var shine: float = 0.5 + 0.5 * sin(angle * 2.0 + 0.8) * clampf(to.length() / rim, 0.0, 1.0)
				var foil_lo: Color = Color(0.58, 0.42, 0.12) if house == 0 else Color(0.55, 0.57, 0.60)
				var foil_hi: Color = Color(0.93, 0.79, 0.42) if house == 0 else Color(0.90, 0.91, 0.93)
				c = foil_lo.lerp(foil_hi, shine)
				var ring: float = absf(to.length() - seal_r * 0.72)
				if ring < 2.5:
					c = c.darkened(0.3)
			image.set_pixel(x, y, c.clamp())
	return image

func _certificate_letters(on: Control, house: int, size: Vector2i) -> void:
	var display: Font = UiTheme.display_font()
	var bold: Font = UiTheme.body_bold()
	var body: Font = UiTheme.body_font()
	var ink: Color = GOLD_INK.darkened(0.25) if house == 0 else SILVER_INK.darkened(0.35)
	var w: float = float(size.x)
	var h: float = float(size.y)
	_centred(on, display, "CERTIFICATE", Rect2(0.0, h * 0.13, w, h * 0.14), 96, ink)
	_centred(on, bold, "OF EXCELLENCE" if house == 0 else "OF ACHIEVEMENT", Rect2(0.0, h * 0.27, w, h * 0.06), 34, ink)
	_centred(on, body, "PROUDLY PRESENTED TO", Rect2(0.0, h * 0.37, w, h * 0.04), 22, TEXT_INK)
	_centred(on, display, "THIS FAMILY", Rect2(0.0, h * 0.43, w, h * 0.09), 60, TEXT_INK)
	on.draw_line(Vector2(w * 0.28, h * 0.535), Vector2(w * 0.72, h * 0.535), ink, 2.0)
	_centred(on, body, "for keeping the cash in the safe, mostly" if house == 0 \
		else "for the tidiest front lawn on the street", Rect2(0.0, h * 0.56, w, h * 0.05), 26, TEXT_INK)
	# Two signature lines either side of the seal, a scrawl on each.
	for side: float in [-1.0, 1.0]:
		var cx: float = w * 0.5 + side * w * 0.29
		var line_y: float = h * 0.82
		on.draw_line(Vector2(cx - 120.0, line_y), Vector2(cx + 120.0, line_y), TEXT_INK, 2.0)
		var scrawl: PackedVector2Array = PackedVector2Array()
		for i: int in 40:
			var t: float = float(i) / 39.0
			scrawl.append(Vector2(cx - 95.0 + t * 190.0,
				line_y - 14.0 - sin(t * 19.0 + side) * 11.0 * (1.0 - t * 0.5) - cos(t * 7.0) * 5.0))
		on.draw_polyline(scrawl, Color(0.12, 0.14, 0.3), 2.5, true)
		_centred(on, body, "NEIGHBOURHOOD WATCH" if side < 0.0 else "RESIDENTS' COMMITTEE",
			Rect2(cx - 140.0, line_y + 8.0, 280.0, 24.0), 16, TEXT_INK)

## A clock face: cream with a dark chapter ring (A) or plain white (B), the
## minute track, and the hands at ten past ten.
func _clock_base(house: int, size: Vector2i) -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var face: Color = Color(0.93, 0.89, 0.79) if house == 0 else Color(0.97, 0.97, 0.96)
	var centre: Vector2 = Vector2(size) * 0.5
	var r: float = minf(centre.x, centre.y)
	for y: int in size.y:
		for x: int in size.x:
			var p: Vector2 = Vector2(x + 0.5, y + 0.5) - centre
			var d: float = p.length() / r
			var c: Color = face.darkened(clampf(d - 0.75, 0.0, 1.0) * 0.4)
			var angle: float = fposmod(atan2(p.x, -p.y), TAU)
			var minute: float = fposmod(angle / TAU * 60.0 + 0.5, 1.0) - 0.5
			if house == 0:
				if d > 0.9 and d < 0.92 or d > 0.97 and d < 0.99:
					c = TEXT_INK
				if d > 0.92 and d < 0.97 and absf(minute) * TAU / 60.0 * d * r < 1.4:
					c = TEXT_INK
			else:
				var hour: float = fposmod(angle / TAU * 12.0 + 0.5, 1.0) - 0.5
				var long: bool = absf(hour) * TAU / 12.0 * d * r < (9.0 if int(round(angle / TAU * 12.0)) % 3 == 0 else 5.0)
				if d > 0.72 and d < 0.92 and long:
					c = Color(0.08, 0.08, 0.08)
				elif d > 0.88 and d < 0.92 and absf(minute) * TAU / 60.0 * d * r < 1.5:
					c = Color(0.08, 0.08, 0.08)
			image.set_pixel(x, y, c)
	return image

func _clock_letters(on: Control, house: int, size: Vector2i) -> void:
	var centre: Vector2 = Vector2(size) * 0.5
	var r: float = minf(centre.x, centre.y)
	if house == 0:
		var numerals: Array[String] = ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
		var bold: Font = UiTheme.body_bold()
		for i: int in 12:
			var angle: float = TAU * float(i) / 12.0
			var at: Vector2 = centre + Vector2(sin(angle), -cos(angle)) * r * 0.76
			_centred(on, bold, numerals[i], Rect2(at - Vector2(40.0, 20.0), Vector2(80.0, 40.0)), 34, TEXT_INK)
		_centred(on, UiTheme.body_font(), "HALBERG & SONS", Rect2(centre + Vector2(-80.0, -r * 0.42), Vector2(160.0, 20.0)), 15, TEXT_INK)
	var dark: Color = TEXT_INK if house == 0 else Color(0.08, 0.08, 0.08)
	# Ten past ten: the hour hand at 10:10, the minute hand on 2.
	var hour_angle: float = TAU * (10.0 + 10.0 / 60.0) / 12.0
	var minute_angle: float = TAU * 10.0 / 60.0
	_hand(on, centre, hour_angle, r * 0.5, 12.0 if house == 0 else 10.0, dark)
	_hand(on, centre, minute_angle, r * 0.78, 8.0 if house == 0 else 7.0, dark)
	if house == 1:
		_hand(on, centre, TAU * 38.0 / 60.0, r * 0.84, 2.5, Color(0.8, 0.12, 0.1))
	on.draw_circle(centre, 10.0, dark)

func _hand(on: Control, centre: Vector2, angle: float, length: float, width: float, colour: Color) -> void:
	var out: Vector2 = Vector2(sin(angle), -cos(angle))
	on.draw_line(centre - out * length * 0.15, centre + out * length, colour, width, true)

## `text` centred in `box` (cap height centred), shrunk to fit its width.
func _centred(on: Control, font: Font, text: String, box: Rect2, size: int, colour: Color) -> void:
	var measured: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var fit: int = size
	if measured.x > box.size.x * 0.92:
		fit = int(size * box.size.x * 0.92 / measured.x)
		measured = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit)
	var cap: float = font.get_ascent(fit) * 0.72
	var at: Vector2 = Vector2(box.position.x + (box.size.x - measured.x) * 0.5, box.position.y + (box.size.y + cap) * 0.5)
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit, colour)

# ---------------------------------------------------------------- pictures

## Picture `index`: a pinhole view of its HDRI, tonemapped; A's are painted
## (softened, brush-streaked, warm varnish, dark edges), B's are clean photos.
func _picture(index: int) -> Image:
	var spec: Array = PICTURES[index]
	var size: Vector2i = FurnitureDresser.ATLAS_PICTURES[index].size
	var out: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var source: Image = _hdri(String(spec[0]))
	if source == null:
		out.fill(Color(0.5, 0.5, 0.5))
		return out
	var yaw: float = deg_to_rad(float(spec[1]))
	var pitch: float = deg_to_rad(float(spec[2]))
	var focal: float = (float(size.x) * 0.5) / tan(deg_to_rad(float(spec[3])) * 0.5)
	var turn: Basis = Basis(Vector3.UP, -yaw) * Basis(Vector3.RIGHT, pitch)
	var colours: PackedColorArray = PackedColorArray()
	for y: int in size.y:
		for x: int in size.x:
			var d: Vector3 = (turn * Vector3(float(x) + 0.5 - size.x * 0.5, size.y * 0.5 - float(y) - 0.5, -focal)).normalized()
			var lon: float = atan2(d.x, -d.z)
			var lat: float = asin(clampf(d.y, -1.0, 1.0))
			colours.append(_sample(source, lon / TAU + 0.5, 0.5 - lat / PI))
	var shown: PackedColorArray = _tonemap(colours, 0.26)
	for y: int in size.y:
		for x: int in size.x:
			out.set_pixel(x, y, shown[y * size.x + x])
	if FurnitureDresser.HOUSE_PICTURES[0].has(index):
		_paint(out)
	return out

## PT21-2: rug fabric `index` (FurnitureDresser.RUG_FABRICS): the CC0 colour map
## tiled over the region at its real size (times its scale), the region being
## RUG_FABRIC_CM of cloth.
func _rug_fabric(index: int) -> Image:
	var spec: Array = FurnitureDresser.RUG_FABRICS[index]
	var size: Vector2i = FurnitureDresser.ATLAS_RUGS[index].size
	var out: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var dir: String = _hdri_dir.get_base_dir().path_join("polyhaven_tex").path_join(String(spec[0]))
	var source: Image = Image.load_from_file(dir.path_join("%s_diff_1k.jpg" % spec[0]))
	if source == null or source.is_empty():
		push_error("make_portraits: no fabric %s (node autobuild/fetch_texture.mjs %s, then move it to %s)" % [spec[0], spec[0], dir])
		out.fill(Color(0.5, 0.45, 0.4))
		return out
	source.convert(Image.FORMAT_RGB8)
	var real_mm: Vector2 = _fabric_size_mm(dir)
	var tile_cm: Vector2 = real_mm * 0.1 * float(spec[1])
	var cm_per_px: Vector2 = FurnitureDresser.RUG_FABRIC_CM / Vector2(size)
	# Downscale the map once to the tile's size in pixels, then repeat it.
	var tile_px: Vector2i = Vector2i(maxi(8, roundi(tile_cm.x / cm_per_px.x)), maxi(8, roundi(tile_cm.y / cm_per_px.y)))
	source.resize(tile_px.x, tile_px.y, Image.INTERPOLATE_LANCZOS)
	for y: int in size.y:
		for x: int in size.x:
			out.set_pixel(x, y, source.get_pixel(x % tile_px.x, y % tile_px.y))
	return out

## The real size in mm from fetch_texture.mjs's SOURCE.txt (28 cm when missing).
func _fabric_size_mm(dir: String) -> Vector2:
	var text: String = FileAccess.get_file_as_string(dir.path_join("SOURCE.txt"))
	for line: String in text.split("\n"):
		if line.begins_with("real size (mm):"):
			var parts: PackedStringArray = line.get_slice("[", 1).get_slice("]", 0).split(",")
			if parts.size() == 2:
				return Vector2(float(parts[0]), float(parts[1]))
	return Vector2(280.0, 280.0)

## An oil-painting look on a photo: soften (half size and back), streak along a
## slow brush direction, warm varnish, darker edges.
func _paint(image: Image) -> void:
	var w: int = image.get_width()
	var h: int = image.get_height()
	var soft: Image = image.duplicate() as Image
	soft.resize(w / 3, h / 3, Image.INTERPOLATE_LANCZOS)
	soft.resize(w, h, Image.INTERPOLATE_CUBIC)
	for y: int in h:
		for x: int in w:
			var p: Vector2 = Vector2(x, y)
			# Dabs: a little lighter or darker per 3x2 patch, like brush marks.
			var streak: float = (_hash(Vector2(floorf(p.x / 3.0), floorf(p.y / 2.0))) - 0.5) * 0.05
			var c: Color = soft.get_pixel(x, y).lerp(image.get_pixel(x, y), 0.35)
			var q: Vector2 = Vector2(float(x) / w - 0.5, float(y) / h - 0.5)
			var edge: float = clampf(q.length() * 1.5 - 0.3, 0.0, 1.0)
			c = Color(c.r * 1.03 + streak, c.g * 0.99 + streak, c.b * 0.86 + streak).darkened(edge * 0.35)
			image.set_pixel(x, y, c.clamp())

# ---------------------------------------------------------------- HDRIs

func _hdri(slug: String) -> Image:
	var path: String = _hdri_dir.path_join("%s_2k.hdr" % slug)
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		push_error("make_portraits: cannot read %s (node autobuild/fetch_hdri.mjs %s)" % [path, slug])
		return null
	image.convert(Image.FORMAT_RGBF)
	return image

## Bilinear sample of an equirect image at (u, v) in 0..1, u wrapping.
func _sample(image: Image, u: float, v: float) -> Color:
	var w: int = image.get_width()
	var h: int = image.get_height()
	var x: float = fposmod(u, 1.0) * float(w) - 0.5
	var y: float = clampf(v, 0.0, 1.0) * float(h) - 0.5
	var x0: int = floori(x)
	var y0: int = floori(y)
	var fx: float = x - float(x0)
	var fy: float = y - float(y0)
	var ya: int = clampi(y0, 0, h - 1)
	var yb: int = clampi(y0 + 1, 0, h - 1)
	var xa: int = posmod(x0, w)
	var xb: int = posmod(x0 + 1, w)
	var top: Color = image.get_pixel(xa, ya).lerp(image.get_pixel(xb, ya), fx)
	var bottom: Color = image.get_pixel(xa, yb).lerp(image.get_pixel(xb, yb), fx)
	return top.lerp(bottom, fy)

static func _aces(x: float) -> float:
	return clampf(x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0)

static func _luma(c: Color) -> float:
	return c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722

## Linear HDR colours to display sRGB, exposed so the log-average lands at `key`.
static func _tonemap(colours: PackedColorArray, key: float) -> PackedColorArray:
	var total: float = 0.0
	for c: Color in colours:
		total += log(maxf(_luma(c), 0.0001))
	var average: float = exp(total / float(maxi(colours.size(), 1)))
	var exposure: float = key / maxf(average, 0.0001)
	var out: PackedColorArray = PackedColorArray()
	out.resize(colours.size())
	for i: int in colours.size():
		var c: Color = colours[i] * exposure
		out[i] = Color(_aces(c.r), _aces(c.g), _aces(c.b)).linear_to_srgb()
	return out

func _write_preview() -> void:
	var w: int = 1024
	var band: int = 200
	var sheet: Image = Image.create(w, band * PREVIEW_SLUGS.size(), false, Image.FORMAT_RGB8)
	for row: int in PREVIEW_SLUGS.size():
		var source: Image = _hdri(PREVIEW_SLUGS[row])
		if source == null:
			continue
		var colours: PackedColorArray = PackedColorArray()
		for y: int in band:
			# latitude +40 (top) .. -20 (bottom)
			var lat: float = deg_to_rad(40.0 - 60.0 * (float(y) + 0.5) / float(band))
			for x: int in w:
				colours.append(_sample(source, (float(x) + 0.5) / float(w), 0.5 - lat / PI))
		var shown: PackedColorArray = _tonemap(colours, 0.3)
		for y: int in band:
			for x: int in w:
				sheet.set_pixel(x, row * band + y, shown[y * w + x])
		for tick: int in 13:
			var tx: int = clampi(int(float(tick) / 12.0 * float(w)), 0, w - 1)
			for y: int in 14:
				sheet.set_pixel(tx, row * band + y, Color.RED if tick == 6 else Color.WHITE)
	sheet.save_png(_out.path_join("preview.png"))
	print("saved preview.png")
