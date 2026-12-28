extends SceneTree
## PT30-2: nothing a camera could see may be left out by RoomCuller. Draws the suburban map
## from many places twice, with it and with everything shown, and counts the pixels that
## differ. Doors stand open or shut at random. Needs a window (a virtual one will do).
##
##   godot --rendering-driver opengl3 --path godot --script res://tools/cull_check.gd -- [views] [folder for bad ones] [seed]

const SIZE: Vector2i = Vector2i(384, 216)
## Fewer pixels than this (of 82944) apart is a thread at the edge of a step, not a wall.
const ALLOWED: int = 100

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var views: int = int(args[0]) if args.size() > 0 else 200
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = int(args[2]) if args.size() > 2 else 1
	var level: MatchLevel = MatchLevel.new(MatchLevel.SafeVariant.B, "res://content/levels/suburban.tres", 4)
	var theme: ArtTheme = ArtTheme.current()
	var view: SubViewport = SubViewport.new()
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world: Node3D = Node3D.new()
	view.add_child(world)
	for part: Node3D in PlainBoxBuilder.build(level, ChaseCamera.FAR_PLANE):
		world.add_child(part)
	for part: Node3D in ExteriorBuilder.build(level, theme, PlainBoxBuilder.ground_top(level.zones)):
		world.add_child(part)
	var swinger: Node3D = load("res://game/art/door_swinger.gd").build(level, theme)
	world.add_child(swinger)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0.0)
	world.add_child(sun)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation = Vector3(-0.5, 3.6, 0.0)
	fill.light_energy = 0.5
	world.add_child(fill)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 75.0
	camera.near = ChaseCamera.NEAR_PLANE
	camera.far = ChaseCamera.FAR_PLANE
	world.add_child(camera)
	camera.current = true
	RenderingServer.set_default_clear_color(Color(1.0, 0.0, 1.0))
	var culler: RoomCuller = RoomCuller.make(level, world.get_children(), swinger)
	world.add_child(culler)
	culler.set_process(false)
	await process_frame
	var bad: int = 0
	var worst: int = 0
	var drawn: float = 0.0
	var whole: float = 0.0
	var spots: Array[Vector3] = _spots(level, random, views)
	for n: int in spots.size():
		# Some doors open: a body in each of them for a while.
		var feet: PackedVector3Array = PackedVector3Array()
		for box: AABB in level.level.doorways:
			if random.randf() < 0.35:
				feet.append(Vector3(box.get_center().x, box.position.y, box.get_center().z) + Vector3(30.0, 0.0, 30.0))
		for step: int in 60:
			swinger.update(feet, 0.05)
		camera.position = spots[n]
		camera.rotation = Vector3(random.randf_range(-0.5, 0.35), random.randf() * TAU, 0.0)
		culler.show_all(false)
		var some: Image = await _drawn(view)
		drawn += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		culler.show_all(true)
		var all: Image = await _drawn(view)
		whole += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var a: PackedByteArray = some.get_data()
		var b: PackedByteArray = all.get_data()
		var apart: int = 0
		if a != b:
			for i: int in range(0, a.size(), 3):
				if absi(a[i] - b[i]) + absi(a[i + 1] - b[i + 1]) + absi(a[i + 2] - b[i + 2]) > 40:
					apart += 1
		worst = maxi(worst, apart)
		if apart > ALLOWED:
			bad += 1
			print("CULL: %d pixels missing at %s turned %s" % [apart, camera.position.round(), camera.rotation])
			if args.size() > 1 and args[1] != "-":
				some.save_png(args[1].path_join("cull_%d_some.png" % n))
				all.save_png(args[1].path_join("cull_%d_all.png" % n))
	print("CULL: %d of %d views wrong, worst %d pixels; %d of %d thousand triangles a view" % [bad, spots.size(), worst,
		int(drawn / spots.size() / 1000.0), int(whole / spots.size() / 1000.0)])
	quit(0 if bad == 0 else 1)

func _drawn(view: SubViewport) -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image

## Places the chase camera can be: anywhere on the lot, its probe clear of the solid boxes, three in four indoors.
func _spots(level: MatchLevel, random: RandomNumberGenerator, many: int) -> Array[Vector3]:
	var rooms: Array[ZoneDef] = RoomArt.zones(level)
	var out: Array[Vector3] = []
	while out.size() < many:
		var box: AABB = level.collision.bounds
		if out.size() % 4 != 0:
			box = rooms[random.randi() % rooms.size()].bounds.grow(25.0)
		var at: Vector3 = box.position + Vector3(random.randf(), random.randf(), random.randf()) * box.size
		if at.y > 1000.0 or at.y < -40.0:
			continue
		var ball: AABB = AABB(at, Vector3.ZERO).grow(ChaseCamera.PROBE_RADIUS)
		if not level.collision.blockers.any(func(solid: AABB) -> bool: return solid.intersects(ball)):
			out.append(at)
	return out
