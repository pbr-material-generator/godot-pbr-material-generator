@tool
extends "res://addons/pbr_material_generator/ui/inspector_section.gd"

signal measured

const Pipeline := preload("res://addons/pbr_material_generator/pipeline/pipeline.gd")
const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")
const Autocorrelation := preload("res://addons/pbr_material_generator/core/autocorrelation.gd")
const FloorRender := preload("res://addons/pbr_material_generator/render/floor_render.gd")
const RepetitionMeter := preload("res://addons/pbr_material_generator/render/repetition_meter.gd")
const Mode := preload("res://addons/pbr_material_generator/anti_tiling/mode.gd")
const ModeList := preload("res://addons/pbr_material_generator/anti_tiling/mode_list.gd")

const TITLE := "Repetition"
const TILES := 8
const FLOOR_SIZE := 512
const MEASURE_SIZE := 256
const MAPS: Array[StringName] = [Stage.ALBEDO, Stage.NORMAL, Stage.ORM]
const SHOWN_TEXT := "Floor shows:"
const MODE_HEADING := "Mode"
const PEAK_HEADING := "Peak"
const CHANGE_HEADING := "vs plain"
const PEAK_TOOLTIP := "Highest autocorrelation of the floor at least half a tile away from no shift: 1.00 is an exact repeat, and lower means the repetition is harder to see."
const CHANGE_TOOLTIP := "How much lower the peak is than with plain tiling."
const NO_SOURCE_TEXT := "Open an image to measure the repetition."
const MEASURING_TEXT := "Measuring…"
const MEASURED_GPU_TEXT := "%d × %d tiles, measured at %d px with the GPU FFT."
const MEASURED_CPU_TEXT := "%d × %d tiles, measured at %d px with the CPU FFT."
const FAILED_TEXT := "failed"
const NO_VALUE_TEXT := "—"
const PEAK_FORMAT := "%.2f"
const CHANGE_FORMAT := "−%d %%"
const INCREASE_FORMAT := "+%d %%"
const NO_CHANGE_TEXT := "0 %"
const REFERENCE_MODE := 0
const FLOOR_MIN_SIZE := 160.0
const COLUMN_GAP := 12.0
const PERCENT := 100.0

var _pipeline: Pipeline
var _meter: RepetitionMeter
var _modes: Array[Mode] = []
var _renders: Array[Image] = []
var _results: Array = []
var _generation := 0
var _measuring := false
var _stale := true
var _floor_view: TextureRect
var _mode_picker: OptionButton
var _grid: GridContainer
var _status: Label
var _peak_labels: Array[Label] = []
var _change_labels: Array[Label] = []


func _init(editor_scale := 1.0) -> void:
	super(TITLE)
	folded = true
	_modes = ModeList.create()
	_renders.resize(_modes.size())
	_results.resize(_modes.size())
	_build(editor_scale)
	folding_changed.connect(_on_folding_changed)


func setup(pipeline: Pipeline) -> void:
	_pipeline = pipeline
	pipeline.update_finished.connect(_on_update_finished)


func get_modes() -> Array[Mode]:
	return _modes


func get_result(mode: int) -> Dictionary:
	return {} if _results[mode] == null else _results[mode]


func get_render(mode: int) -> Image:
	return _renders[mode]


func is_measuring() -> bool:
	return _measuring


func _build(editor_scale: float) -> void:
	var column := VBoxContainer.new()
	add_child(column)
	var picker_row := HBoxContainer.new()
	column.add_child(picker_row)
	var shown_label := Label.new()
	shown_label.text = SHOWN_TEXT
	picker_row.add_child(shown_label)
	_mode_picker = OptionButton.new()
	_mode_picker.accessibility_name = SHOWN_TEXT
	for mode: Mode in _modes:
		_mode_picker.add_item(mode.get_title())
	_mode_picker.item_selected.connect(_on_mode_selected)
	picker_row.add_child(_mode_picker)
	var body := HFlowContainer.new()
	column.add_child(body)
	_floor_view = TextureRect.new()
	_floor_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_floor_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_floor_view.custom_minimum_size = Vector2.ONE * FLOOR_MIN_SIZE * editor_scale
	_floor_view.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(_floor_view)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override(&"h_separation", roundi(COLUMN_GAP * editor_scale))
	body.add_child(_grid)
	_add_cell(MODE_HEADING, "")
	_add_cell(PEAK_HEADING, PEAK_TOOLTIP)
	_add_cell(CHANGE_HEADING, CHANGE_TOOLTIP)
	for mode: Mode in _modes:
		_add_cell(mode.get_title(), "")
		_peak_labels.append(_add_cell(NO_VALUE_TEXT, PEAK_TOOLTIP))
		_change_labels.append(_add_cell(NO_VALUE_TEXT, CHANGE_TOOLTIP))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.accessibility_live = AccessibilityServer.LIVE_POLITE
	column.add_child(_status)


func _add_cell(text: String, tooltip: String) -> Label:
	var label := Label.new()
	label.text = text
	label.tooltip_text = tooltip
	if not tooltip.is_empty():
		label.mouse_filter = MOUSE_FILTER_PASS
	_grid.add_child(label)
	return label


func measure() -> void:
	_generation += 1
	var generation := _generation
	_stale = false
	var maps := _maps()
	if not maps.has(Stage.ALBEDO) or _pipeline.get_host() == null:
		_clear()
		_status.text = NO_SOURCE_TEXT
		_finish(generation)
		return
	if _meter == null:
		_meter = RepetitionMeter.new()
	_measuring = true
	_status.text = MEASURING_TEXT
	var textures := FloorRender.make_textures(maps)
	for index: int in _modes.size():
		var floor_material := _modes[index].make_material(textures, TILES)
		var image: Image = await FloorRender.render(_pipeline.get_host(), floor_material, FLOOR_SIZE)
		if generation != _generation:
			return
		_renders[index] = image
		if index == _mode_picker.selected:
			_show_floor()
		var result := {}
		if image != null:
			var small := image.duplicate() as Image
			small.resize(MEASURE_SIZE, MEASURE_SIZE, Image.INTERPOLATE_LANCZOS)
			result = await _meter.measure(small, float(MEASURE_SIZE) / TILES)
			if generation != _generation:
				return
		_results[index] = result
		_show_results()
	var format := MEASURED_GPU_TEXT if _meter.uses_gpu() else MEASURED_CPU_TEXT
	_status.text = format % [TILES, TILES, MEASURE_SIZE]
	_finish(generation)


func _finish(generation: int) -> void:
	if generation != _generation:
		return
	_measuring = false
	measured.emit()


func _maps() -> Dictionary:
	var maps := {}
	if _pipeline == null:
		return maps
	var seen := {}
	for index: int in range(_pipeline.get_stage_count() - 1, -1, -1):
		var map_name := _pipeline.get_stage(index).get_output()
		if seen.has(map_name) or not MAPS.has(map_name):
			continue
		seen[map_name] = true
		var output := _pipeline.get_output(index)
		if output != null:
			maps[map_name] = output
	return maps


func _clear() -> void:
	_renders.fill(null)
	_results.fill(null)
	_show_floor()
	_show_results()


func _show_floor() -> void:
	var image := _renders[_mode_picker.selected]
	_floor_view.texture = null if image == null else ImageTexture.create_from_image(image)


func _show_results() -> void:
	var reference := _peak(REFERENCE_MODE)
	for index: int in _modes.size():
		var peak := _peak(index)
		_peak_labels[index].text = _peak_text(index, peak)
		_change_labels[index].text = change_text(index, peak, reference)


func _peak(index: int) -> float:
	var result: Variant = _results[index]
	if result == null or result.is_empty():
		return NAN
	return result[Autocorrelation.PEAK]


func _peak_text(index: int, peak: float) -> String:
	if _results[index] == null:
		return NO_VALUE_TEXT
	return FAILED_TEXT if is_nan(peak) else PEAK_FORMAT % peak


static func change_text(index: int, peak: float, reference: float) -> String:
	if index == REFERENCE_MODE or is_nan(peak) or is_nan(reference) or not (reference > 0.0):
		return NO_VALUE_TEXT
	var change := roundi((1.0 - peak / reference) * PERCENT)
	if change == 0:
		return NO_CHANGE_TEXT
	return CHANGE_FORMAT % change if change > 0 else INCREASE_FORMAT % -change


func _on_update_finished() -> void:
	_stale = true
	if not folded:
		measure()


func _on_folding_changed(folded_now: bool) -> void:
	if not folded_now and _stale:
		measure()


func _on_mode_selected(_index: int) -> void:
	_show_floor()
