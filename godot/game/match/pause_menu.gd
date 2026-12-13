class_name PauseMenu
extends CanvasLayer
## Esc in a match: Resume, Rules, Settings, Leave to menu. The simulation is never
## paused (DECISIONS: one code path, and online play cannot pause); the seat just
## stands still while this is up (LocalPlayerInput.suspended).
##
## Look (PT2-6): the shared UiTheme, one cream card over a charcoal wash.
##
## Rules (PT6-6): the text is read from RULES_PATH, the one source (HOW_TO_PLAY.md
## says so). A line starting "# " is a heading; a blank line ends a paragraph.

const RULES_PATH: String = "res://content/rules.txt"
const RULES_WIDTH: float = 640.0
const RULES_HEIGHT: float = 460.0

signal resumed
signal left

var _root: Control = null
var _buttons: PanelContainer = null
var _settings: SettingsPanel = null
var _settings_card: PanelContainer = null
var _rules_card: PanelContainer = null
## PT7-2: the first line of the Rules page, the crouch rule this match plays.
var _rule_line: Label = null
## The crouch rule this match plays (`GameModeDef.CrouchRule`), set by the game
## before `open()`.
var crouch_rule: int = GameModeDef.CrouchRule.SNEAK
## PT15-6: open for the game; the layer may still be visible while it fades out.
var _open: bool = false

func _ready() -> void:
	layer = 9
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.current()
	add_child(_root)
	_root.add_child(UiTheme.shade())
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(centre)
	var stack: VBoxContainer = VBoxContainer.new()
	centre.add_child(stack)

	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(340.0, 0.0)
	_buttons = UiTheme.card(column)
	stack.add_child(_buttons)
	var title: Label = Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = UiTheme.TITLE
	column.add_child(title)
	var note: Label = Label.new()
	note.text = Words.say(&"pause_note", "The match keeps running.")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.theme_type_variation = UiTheme.NOTE
	column.add_child(note)
	column.add_child(_button(Words.say(&"resume", "Resume"), func() -> void: resumed.emit()))
	column.add_child(_button("Rules", _show_rules))
	column.add_child(_button("Settings", _show_settings))
	column.add_child(_button(Words.say(&"leave", "Leave to menu"), func() -> void: left.emit()))

	_settings = SettingsPanel.new()
	_settings.closed.connect(_show_buttons)
	_settings_card = UiTheme.card(_settings)
	_settings_card.visible = false
	stack.add_child(_settings_card)

	_rules_card = UiTheme.card(_rules_page())
	_rules_card.visible = false
	stack.add_child(_rules_card)
	UiTheme.animate_buttons(_root)

func open() -> void:
	var was_open: bool = _open
	_open = true
	visible = true
	_show_buttons(false)
	if not was_open:
		UiTheme.open_layer(self, _root)

## PT15-6: closed at once for the game (is_open false, the mouse and focus let
## go); the card fades out over UiTheme.CLOSE_SECONDS behind that.
func close() -> void:
	if not _open:
		return
	_open = false
	UiTheme.close_layer(self, _root)

func is_open() -> bool:
	return _open

## The panel's top control (PA-5: a pad focuses its first button).
func root() -> Control:
	return _root

## True while a key is being rebound: Esc then belongs to the settings screen.
func is_rebinding() -> bool:
	return _settings != null and _settings.is_rebinding()

func _show_settings() -> void:
	_buttons.visible = false
	_rules_card.visible = false
	_settings.refresh()
	_settings_card.visible = true
	UiTheme.fade_in(_settings_card)
	UiTheme.focus_for_pad(_settings_card)

func _show_rules() -> void:
	_rule_line.text = rule_line(crouch_rule)
	_buttons.visible = false
	_settings_card.visible = false
	_rules_card.visible = true
	UiTheme.fade_in(_rules_card)
	UiTheme.focus_for_pad(_rules_card)

## `fade`: coming back from Rules / Settings, the buttons card fades in (PT15-6);
## opening the menu already fades the whole layer.
func _show_buttons(fade: bool = true) -> void:
	_settings_card.visible = false
	_rules_card.visible = false
	_buttons.visible = true
	if fade:
		UiTheme.fade_in(_buttons)
	UiTheme.focus_for_pad(_buttons)

func _button(text: String, on_press: Callable) -> Button:
	var made: Button = Button.new()
	made.text = text
	made.custom_minimum_size = Vector2(0.0, 46.0)
	made.pressed.connect(on_press)
	return made

## The Rules card: a title, the text of RULES_PATH in a scroll box, Back.
func _rules_page() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	var title: Label = Label.new()
	title.text = "RULES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = UiTheme.TITLE
	column.add_child(title)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(RULES_WIDTH + 16.0, RULES_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var text: VBoxContainer = VBoxContainer.new()
	text.add_theme_constant_override(&"separation", 10)
	scroll.add_child(text)
	_rule_line = Label.new()
	_rule_line.text = rule_line(crouch_rule)
	_rule_line.custom_minimum_size = Vector2(RULES_WIDTH, 0.0)
	_rule_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rule_line.theme_type_variation = UiTheme.HEADING
	text.add_child(_rule_line)
	for block: Dictionary in rules_blocks(load_rules(RULES_PATH)):
		var label: Label = Label.new()
		label.text = block["text"]
		label.custom_minimum_size = Vector2(RULES_WIDTH, 0.0)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if block["heading"]:
			label.theme_type_variation = UiTheme.HEADING
		text.add_child(label)
	column.add_child(_button("Back", _show_buttons))
	return column

## "Crouch rule in this feud - Sneak: ..." (words.cfg `rule_active`, PT7-2).
static func rule_line(rule: int) -> String:
	return Words.fill(&"rule_active", "Crouch rule in this match - %s", [Words.crouch_rule_line(rule)])

## The rules file as one string; a short notice if it is missing.
static func load_rules(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "The rules file is missing (%s)." % path
	return FileAccess.get_file_as_string(path)

## Splits the rules text into headings ("# " lines) and paragraphs (runs of
## lines up to a blank line, joined with spaces).
static func rules_blocks(source: String) -> Array[Dictionary]:
	var blocks: Array[Dictionary] = []
	var paragraph: PackedStringArray = PackedStringArray()
	for raw: String in source.replace("\r", "").split("\n"):
		var line: String = raw.strip_edges()
		if line.is_empty() or line.begins_with("# "):
			if not paragraph.is_empty():
				blocks.append({"heading": false, "text": " ".join(paragraph)})
				paragraph = PackedStringArray()
			if not line.is_empty():
				blocks.append({"heading": true, "text": line.substr(2).strip_edges()})
			continue
		paragraph.append(line)
	if not paragraph.is_empty():
		blocks.append({"heading": false, "text": " ".join(paragraph)})
	return blocks
