@tool
extends ConfirmationDialog

signal export_requested(settings: RefCounted, folder: String)

const LargeExport := preload("res://addons/pbr_material_generator/render/large_export.gd")

const DIALOG_TITLE := "Export large PNG"
const OK_TEXT := "Export"
const INTRO_TEXT := "Writes every map as one large PNG with the texture repeated across it and no visible repetition, for use without the anti-tiling shader."
const SIZES: Array[int] = [1024, 2048, 4096, 8192, 16384]
const DEFAULT_SIZE := 4096
const SIZE_FORMAT := "%d × %d px"
const SIZE_LABEL := "Size"
const REPEATS_LABEL := "Repeats across"
const REPEATS_TOOLTIP := "How many times the texture fits across the width of the PNG."
const DENSITY_FORMAT := "1 texture pixel becomes %.2f PNG pixels"
const ROTATION_LABEL := "Rotate cells"
const ROTATION_TOOLTIP := "Off for bricks, tiles and planks, where a rotated cell breaks the pattern."
const SEED_LABEL := "Seed"
const SEED_TOOLTIP := "Another seed places the cells differently."
const FOLDER_LABEL := "Folder"
const BROWSE_TEXT := "…"
const BROWSE_TOOLTIP := "Choose the folder."
const FOLDER_DIALOG_TITLE := "Choose the folder for the PNGs"
const MIN_REPEATS := 0.25
const MAX_REPEATS := 1024.0
const REPEATS_STEP := 0.25
const MAX_SEED := 999999
const MIN_WIDTH := 420.0

var _source_width := 1
var _size_option: OptionButton
var _repeats: SpinBox
var _density: Label
var _rotation: CheckBox
var _seed: SpinBox
var _folder: LineEdit
var _folder_dialog: EditorFileDialog


func _init() -> void:
	title = DIALOG_TITLE
	ok_button_text = OK_TEXT
	_build()
	confirmed.connect(_on_confirmed)


func open(source_size: Vector2i, folder: String) -> void:
	_source_width = maxi(source_size.x, 1)
	if _folder.text.is_empty():
		_folder.text = folder
	_set_default_repeats()
	_update_state()
	popup_centered(Vector2(MIN_WIDTH * EditorInterface.get_editor_scale(), 0.0))


func get_settings() -> LargeExport.Settings:
	var settings := LargeExport.Settings.new()
	var side := SIZES[_size_option.selected]
	settings.size = Vector2i(side, side)
	settings.repeats = _repeats.value
	settings.rotation = 1.0 if _rotation.button_pressed else 0.0
	settings.random_seed = int(_seed.value)
	return settings


func _build() -> void:
	var column := VBoxContainer.new()
	add_child(column)
	var intro := Label.new()
	intro.text = INTRO_TEXT
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size.x = MIN_WIDTH * EditorInterface.get_editor_scale()
	column.add_child(intro)
	var grid := GridContainer.new()
	grid.columns = 2
	column.add_child(grid)

	_size_option = OptionButton.new()
	for side: int in SIZES:
		_size_option.add_item(SIZE_FORMAT % [side, side])
	_size_option.selected = SIZES.find(DEFAULT_SIZE)
	_size_option.item_selected.connect(_on_size_selected)
	_add_row(grid, SIZE_LABEL, _size_option)

	_repeats = SpinBox.new()
	_repeats.min_value = MIN_REPEATS
	_repeats.max_value = MAX_REPEATS
	_repeats.step = REPEATS_STEP
	_repeats.tooltip_text = REPEATS_TOOLTIP
	_repeats.value_changed.connect(_on_repeats_changed)
	_add_row(grid, REPEATS_LABEL, _repeats)
	grid.add_child(Control.new())
	_density = Label.new()
	grid.add_child(_density)

	_rotation = CheckBox.new()
	_rotation.button_pressed = true
	_rotation.tooltip_text = ROTATION_TOOLTIP
	_add_row(grid, ROTATION_LABEL, _rotation)

	_seed = SpinBox.new()
	_seed.max_value = MAX_SEED
	_seed.tooltip_text = SEED_TOOLTIP
	_add_row(grid, SEED_LABEL, _seed)

	var folder_row := HBoxContainer.new()
	_folder = LineEdit.new()
	_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folder.text_changed.connect(_on_folder_changed)
	folder_row.add_child(_folder)
	var browse := Button.new()
	browse.text = BROWSE_TEXT
	browse.tooltip_text = BROWSE_TOOLTIP
	browse.accessibility_name = BROWSE_TOOLTIP
	browse.pressed.connect(_on_browse_pressed)
	folder_row.add_child(browse)
	_add_row(grid, FOLDER_LABEL, folder_row)

	_folder_dialog = EditorFileDialog.new()
	_folder_dialog.title = FOLDER_DIALOG_TITLE
	_folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_folder_dialog.dir_selected.connect(_on_folder_selected)
	add_child(_folder_dialog)


func _add_row(grid: GridContainer, text: String, control: Control) -> void:
	var label := Label.new()
	label.text = text
	grid.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.accessibility_name = text
	grid.add_child(control)


func _set_default_repeats() -> void:
	_repeats.value = clampf(float(SIZES[_size_option.selected]) / _source_width, MIN_REPEATS, MAX_REPEATS)


func _update_state() -> void:
	var side := SIZES[_size_option.selected]
	_density.text = DENSITY_FORMAT % (side / (_repeats.value * _source_width))
	get_ok_button().disabled = not DirAccess.dir_exists_absolute(_folder.text)


func _on_size_selected(_index: int) -> void:
	_set_default_repeats()
	_update_state()


func _on_repeats_changed(_value: float) -> void:
	_update_state()


func _on_folder_changed(_text: String) -> void:
	_update_state()


func _on_browse_pressed() -> void:
	if DirAccess.dir_exists_absolute(_folder.text):
		_folder_dialog.current_dir = _folder.text
	_folder_dialog.popup_file_dialog()


func _on_folder_selected(folder: String) -> void:
	_folder.text = folder
	_update_state()


func _on_confirmed() -> void:
	export_requested.emit(get_settings(), _folder.text)
