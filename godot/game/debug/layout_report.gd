extends Node
## `--layout-report[=seconds]` (PT13-6, debug): waits, then prints every visible
## text control on screen (rect, font size, physical text height at the window's
## content scale), flags any that pass the screen edge or overlap another, and quits.
##
## Run at the window sizes players use:
##   godot --path godot --resolution 1366x768 -- --solo --layout-report=14
##   godot --path godot --resolution 1440x900 -- --solo --ui-scale=2 --layout-report=14
##
## Only Controls are seen. Text a node draws itself (`draw_string`: the family strip,
## the map, marks) is not listed; those place themselves from the viewport size.
## Presentation only; never in a normal run.

## Text shorter than this on screen (physical pixels) is reported as too small.
const MIN_TEXT_PX: float = 14.0

var _wait: float = 14.0

static func requested(args: PackedStringArray) -> bool:
	for arg: String in args:
		if arg.begins_with("--layout-report"):
			return true
	return false

func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--layout-report="):
			_wait = float(arg.substr(16))
		# A size the screen here cannot open (2560x1440 on a 1080p laptop): set on
		# the root window directly, for a headless run.
		if arg.begins_with("--layout-size="):
			var parts: PackedStringArray = arg.substr(14).split("x")
			get_window().size = Vector2i(int(parts[0]), int(parts[1]))
		# A menu screen opened as its button would (CapturePosing._pose_screen; PA-4
		# moved it off GameMain into `posing`, which left this silently doing nothing
		# until PA-5).
		var main: GameMain = get_parent() as GameMain
		if arg.begins_with("--layout-screen=") and main != null and main.posing != null:
			var screen: String = arg.substr(16)
			if screen == "results":
				# PT15-4: the bill needs the match world, so it opens 3 s before the report.
				get_tree().create_timer(maxf(_wait - 3.0, 0.5), true, false, true).timeout.connect(
					func() -> void: main.posing._pose_screen(screen))
			else:
				main.posing._pose_screen.call_deferred(screen)
	get_tree().create_timer(_wait, true, false, true).timeout.connect(_report)

func _report() -> void:
	var window: Window = get_window()
	var screen: Rect2 = get_viewport().get_visible_rect()
	var scale: float = window.content_scale_factor
	print("LAYOUT window=%s logical=%s content_scale=%.2f" % [window.size, screen.size, scale])
	# PT16-6: the 3D seat views' pixel size and render scale (high-DPI check).
	for node: Node in get_tree().get_nodes_in_group(&"seat_viewport"):
		var seat: SubViewport = node as SubViewport
		print("LAYOUT seat_viewport size=%s scaling_3d_scale=%.3f" % [seat.size, seat.scaling_3d_scale])
	# PT22-3: the receipt's fit scale (one scale for the whole receipt).
	for node: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var panel: ResultsPanel = node as ResultsPanel
		if panel != null and panel.visible:
			print("LAYOUT receipt_scale=%.3f need=%s" % [panel.receipt_scale(), panel.receipt_need()])
	var texts: Array[Control] = []
	_collect(get_tree().root, texts)
	var smallest: float = INF
	var problems: int = 0
	for control: Control in texts:
		var rect: Rect2 = _ink_rect(control)
		var font: int = _font_size(control)
		var shown_px: float = float(font) * scale * _canvas_scale(control)
		smallest = minf(smallest, shown_px)
		var flags: PackedStringArray = PackedStringArray()
		if not screen.grow(1.0).encloses(rect):
			flags.append("OFF-SCREEN")
		if shown_px < MIN_TEXT_PX:
			flags.append("SMALL")
		problems += flags.size()
		print("  %-28s %-40s font %2d -> %4.1f px  %s" % [_name_of(control),
			"(%d,%d %dx%d)" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
			font, shown_px, " ".join(flags)])
	for i: int in texts.size():
		for j: int in range(i + 1, texts.size()):
			var a: Control = texts[i]
			var b: Control = texts[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			var overlap: Rect2 = _ink_rect(a).intersection(_ink_rect(b))
			if overlap.get_area() > 4.0:
				problems += 1
				print("  OVERLAP %s / %s (%dx%d)" % [_name_of(a), _name_of(b), overlap.size.x, overlap.size.y])
	print("LAYOUT texts=%d smallest_px=%.1f problems=%d" % [texts.size(),
		smallest if smallest < INF else 0.0, problems])
	get_tree().quit()

## Visible controls that show text, top-level order.
func _collect(node: Node, into: Array[Control]) -> void:
	var control: Control = node as Control
	if control != null and not control.is_visible_in_tree():
		return
	if node is CanvasLayer and not (node as CanvasLayer).visible:
		return
	if control != null and _text_of(control) != "" and control.get_global_rect().get_area() > 0.0:
		into.append(control)
	for child: Node in node.get_children():
		_collect(child, into)

func _text_of(control: Control) -> String:
	if control is Label:
		return (control as Label).text.strip_edges()
	if control is Button:
		return (control as Button).text.strip_edges()
	if control is RichTextLabel:
		return (control as RichTextLabel).get_parsed_text().strip_edges()
	if control is LineEdit:
		var edit: LineEdit = control as LineEdit
		return edit.text if edit.text != "" else edit.placeholder_text
	return ""

func _font_size(control: Control) -> int:
	if control is Label and (control as Label).label_settings != null:
		return (control as Label).label_settings.font_size
	if control is RichTextLabel:
		return control.get_theme_font_size(&"normal_font_size")
	return control.get_theme_font_size(&"font_size")

## Where a label's text actually is inside its box (a centred word in a wide box
## covers only its middle); other controls are their whole box.
func _ink_rect(control: Control) -> Rect2:
	var rect: Rect2 = control.get_global_rect()
	var label: Label = control as Label
	if label == null:
		return rect
	var font: Font = label.label_settings.font if label.label_settings != null and label.label_settings.font != null \
		else label.get_theme_font(&"font")
	var wrap: float = rect.size.x if label.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
	var ink: Vector2 = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, wrap,
		_font_size(label)) * _canvas_scale(label)
	ink = ink.min(rect.size) if label.clip_text else ink
	var x: float = rect.position.x
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_FILL:
			x += (rect.size.x - ink.x) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += rect.size.x - ink.x
	var y: float = rect.position.y
	match label.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_FILL:
			y += (rect.size.y - ink.y) * 0.5
		VERTICAL_ALIGNMENT_BOTTOM:
			y += rect.size.y - ink.y
	return Rect2(Vector2(x, y), ink)

## A control's own scale times its parents' (a scaled headline is bigger on screen).
func _canvas_scale(control: Control) -> float:
	return absf(control.get_global_transform().get_scale().y)

func _name_of(control: Control) -> String:
	var text: String = _text_of(control).replace("\n", " ")
	return "%s'%s'" % [control.get_class().left(6) + ":", text.left(22)]
