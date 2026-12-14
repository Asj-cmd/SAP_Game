class_name FpsCounter
extends CanvasLayer
## Settings "Show FPS" (PT16-6): frames per second in small text in the top-right
## corner, over every screen (menus and matches), refreshed twice a second.
##
## Exists only while the setting is on: `sync` adds it under the tree's root or
## frees it, so with the setting off there is no node and no per-frame cost.
## Presentation only.

const NODE_NAME: StringName = &"FpsCounter"
const REFRESH_SECONDS: float = 0.5

var _label: Label = null
var _since: float = 0.0

## Adds or removes the counter to match PlayerSettings.show_fps.
static func sync() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var existing: Node = tree.root.get_node_or_null(NodePath(String(NODE_NAME)))
	var wanted: bool = PlayerSettings.current().show_fps
	if wanted and existing == null:
		var counter: FpsCounter = FpsCounter.new()
		counter.name = NODE_NAME
		tree.root.add_child.call_deferred(counter)
	elif not wanted and existing != null:
		existing.queue_free()

func _ready() -> void:
	# Switched off again before the deferred add landed, or a second one: go.
	if not PlayerSettings.current().show_fps or name != String(NODE_NAME):
		queue_free()
		return
	layer = 120 # over the HUD, menus and the screen fade
	_label = Label.new()
	_label.theme = UiTheme.current()
	_label.theme_type_variation = UiTheme.HUD
	_label.add_theme_font_size_override("font_size", 14)
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.offset_left = -96.0
	_label.offset_right = -10.0
	_label.offset_top = 6.0
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_show()

func _process(delta: float) -> void:
	if _label == null:
		return
	_since += delta
	if _since >= REFRESH_SECONDS:
		_since = 0.0
		_show()

func _show() -> void:
	_label.text = "%d FPS" % roundi(Engine.get_frames_per_second())
