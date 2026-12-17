@tool
extends "res://addons/pbr_material_generator/ui/inspector_section.gd"

signal toggled(on: bool)

const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")
const ParameterForm := preload("res://addons/pbr_material_generator/ui/parameter_form.gd")
const ViewBox := preload("res://addons/pbr_material_generator/ui/view_box.gd")

const NO_TIME_TEXT := "—"
const TIME_FORMAT := "%.1f ms"
const FAILED_TEXT := "failed"
const FAILED_TOOLTIP := "The stage returned no image, or reads one that is missing."
const TOGGLE_TOOLTIP := "Off, the stage passes its image through unchanged."
const ALWAYS_RUNS_TEXT := "Makes a new map, so it always runs."
const DISABLED_ALPHA := 0.5
const TITLE_COLORS: Array[StringName] = [&"font_color", &"hover_font_color", &"collapsed_font_color"]
const VIEW_MIN_SIZE := 128.0
const NO_SOURCE_TEXT := "Open, paste or drop an image"
const NO_INPUT_TEXT := "No image yet"
const NO_OUTPUT_TEXT := "No output yet"

var stage: Stage
var view: TextureRect
var form: ParameterForm
var failed := false
var _content: VBoxContainer
var _toggle: CheckBox
var _time: Label
var _restyling := false


func _init(shown_stage: Stage, editor_scale := 1.0) -> void:
	super(shown_stage.get_title())
	stage = shown_stage
	_time = Label.new()
	_time.text = NO_TIME_TEXT
	_time.mouse_filter = MOUSE_FILTER_PASS
	add_title_bar_control(_time)
	_toggle = CheckBox.new()
	_toggle.disabled = not stage.can_disable()
	_toggle.tooltip_text = TOGGLE_TOOLTIP if stage.can_disable() else ALWAYS_RUNS_TEXT
	_toggle.accessibility_name = stage.get_title()
	_toggle.accessibility_description = _toggle.tooltip_text
	_toggle.toggled.connect(toggled.emit)
	add_title_bar_control(_toggle)
	_content = VBoxContainer.new()
	add_child(_content)
	if not stage.can_disable():
		var note := Label.new()
		note.text = ALWAYS_RUNS_TEXT
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content.add_child(note)
	view = new_view(editor_scale)
	_content.add_child(view.get_parent())
	form = ParameterForm.new()
	_content.add_child(form)
	form.build(stage)
	show_enabled()


static func new_view(editor_scale: float, empty_text := NO_OUTPUT_TEXT) -> TextureRect:
	var image_view := TextureRect.new()
	image_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image_view.focus_mode = FOCUS_CLICK
	ViewBox.new(image_view, VIEW_MIN_SIZE * editor_scale, editor_scale, empty_text)
	return image_view


func cap_view(longest_side: float) -> void:
	(view.get_parent() as ViewBox).largest_side = longest_side


func show_input(input_view: Control, input_caption: String, output_caption: String) -> void:
	var at := view.get_parent().get_index()
	for item: Control in [_caption(input_caption), input_view.get_parent(), _caption(output_caption)]:
		_content.add_child(item)
		_content.move_child(item, at)
		at += 1


func show_enabled() -> void:
	_toggle.set_pressed_no_signal(is_on())
	_time.modulate.a = 1.0 if is_on() else DISABLED_ALPHA
	_fade_title()


func is_on() -> bool:
	return stage.enabled or not stage.can_disable()


func show_time(msec: float) -> void:
	failed = false
	_time.text = TIME_FORMAT % msec
	_time.tooltip_text = ""


func show_failed() -> void:
	failed = true
	_time.text = FAILED_TEXT
	_time.tooltip_text = FAILED_TOOLTIP


func clear_time() -> void:
	failed = false
	_time.text = NO_TIME_TEXT
	_time.tooltip_text = ""


func get_time_text() -> String:
	return _time.text


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and not _restyling:
		_fade_title()


func _fade_title() -> void:
	_restyling = true
	for color_name: StringName in TITLE_COLORS:
		remove_theme_color_override(color_name)
	if not is_on():
		for color_name: StringName in TITLE_COLORS:
			var color := get_theme_color(color_name)
			color.a *= DISABLED_ALPHA
			add_theme_color_override(color_name, color)
	_restyling = false


static func _caption(text: String) -> Label:
	var caption := Label.new()
	caption.text = text
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return caption
