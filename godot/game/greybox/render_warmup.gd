class_name RenderWarmup
extends RefCounted
## Draws what the chase camera will see once, off screen, while the lineup is
## still up (PT6-3).
##
## The Compatibility renderer compiles a shader variant the first time something
## is drawn with it. The lineup camera stands in front of the family; when play
## starts the seat switches to the chase camera behind the player's own body, and
## everything that view adds (the far side of the street, the other house, the
## figures' backs in the sun's shadow) used to compile in the first frame of
## play. Here a small SubViewport sharing the match's World3D renders the chase
## camera's view once, a second or so before play starts, so those compiles
## land under the static lineup instead.
##
## Presentation only: it reads the chase camera and draws into a texture nobody
## shows; it touches no world and nothing on screen.

## Small: compiling depends on what is drawn, not on how many pixels.
const SIZE: Vector2i = Vector2i(320, 180)
## Frames the viewport is kept before it is freed (it renders on the first).
const KEEP_FRAMES: int = 3

var _viewport: SubViewport = null
var _camera: Camera3D = null
var _frames_left: int = 0
var done: bool = false

## Starts the off-screen draw under `host`, in `world`, through a copy of `chase`.
func start(host: Node, world: World3D, chase: Camera3D) -> void:
	if _viewport != null or done or chase == null or world == null:
		return
	_viewport = SubViewport.new()
	_viewport.size = SIZE
	_viewport.world_3d = world
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_viewport.handle_input_locally = false
	_viewport.gui_disable_input = true
	_viewport.audio_listener_enable_3d = false
	host.add_child(_viewport)
	_camera = Camera3D.new()
	_camera.fov = chase.fov
	_camera.near = chase.near
	_camera.far = chase.far
	_camera.cull_mask = chase.cull_mask
	_camera.environment = chase.environment
	_viewport.add_child(_camera)
	_camera.global_transform = chase.global_transform
	_camera.current = true
	_frames_left = KEEP_FRAMES

## Once per frame; frees the viewport after it has drawn.
func update() -> void:
	if _viewport == null:
		return
	_frames_left -= 1
	if _frames_left > 0:
		return
	_viewport.queue_free()
	_viewport = null
	_camera = null
	done = true

## Drops a warm-up in progress (a match torn down).
func cancel() -> void:
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
	_viewport = null
	_camera = null
	_frames_left = 0
	done = false
