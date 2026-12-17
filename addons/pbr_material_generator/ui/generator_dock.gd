@tool
extends EditorDock

const Pipeline := preload("res://addons/pbr_material_generator/pipeline/pipeline.gd")
const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")
const Worker := preload("res://addons/pbr_material_generator/pipeline/worker.gd")
const InspectorSection := preload("res://addons/pbr_material_generator/ui/inspector_section.gd")
const StageSection := preload("res://addons/pbr_material_generator/ui/stage_section.gd")
const PageScroll := preload("res://addons/pbr_material_generator/ui/page_scroll.gd")
const ParameterText := preload("res://addons/pbr_material_generator/ui/parameter_text.gd")
const CornerHandles := preload("res://addons/pbr_material_generator/ui/corner_handles.gd")
const CropHandles := preload("res://addons/pbr_material_generator/ui/crop_handles.gd")
const CropStage := preload("res://addons/pbr_material_generator/stages/crop_stage.gd")
const PerspectiveStage := preload("res://addons/pbr_material_generator/stages/perspective_stage.gd")
const CropCorners := preload("res://addons/pbr_material_generator/ui/crop_corners.gd")
const ApplyMaterial := preload("res://addons/pbr_material_generator/ui/apply_material.gd")
const EditHistory := preload("res://addons/pbr_material_generator/ui/edit_history.gd")
const MaterialPreview := preload("res://addons/pbr_material_generator/ui/material_preview.gd")
const LargeExport := preload("res://addons/pbr_material_generator/render/large_export.gd")
const LargeExportDialog := preload("res://addons/pbr_material_generator/ui/large_export_dialog.gd")
const MaterialExport := preload("res://addons/pbr_material_generator/render/material_export.gd")
const Recipe := preload("res://addons/pbr_material_generator/pipeline/recipe.gd")
const RecipeFiles := preload("res://addons/pbr_material_generator/ui/recipe_files.gd")
const PresetList := preload("res://addons/pbr_material_generator/presets/preset_list.gd")
const RepetitionView := preload("res://addons/pbr_material_generator/ui/repetition_view.gd")
const FileDropFilter := preload("res://addons/pbr_material_generator/ui/file_drop_filter.gd")

const DOCK_TITLE := "PBR Generator"
const OPEN_TEXT := "Open…"
const OPEN_TOOLTIP := "Open an image file as the source."
const DIALOG_TITLE := "Open an image"
const IMAGE_EXTENSIONS: PackedStringArray = ["png", "jpg", "jpeg", "webp", "bmp", "tga", "exr", "hdr"]
const IMAGE_FILTER_DESCRIPTION := "Images"
const OPEN_FAILED_FORMAT := "Could not open %s."
const OPEN_FAILED_KEEPING_FORMAT := "Could not open %s; still showing %s."
const PASTE_TEXT := "Paste"
const PASTE_TOOLTIP := "Paste an image from the clipboard, such as a screenshot."
const PASTE_ACTION := &"ui_paste"
const PASTED_TEXT := "Pasted image"
const NO_CLIPBOARD_IMAGE_TEXT := "The clipboard has no image."
const NO_CLIPBOARD_IMAGE_KEEPING_FORMAT := "The clipboard has no image; still showing %s."
const DRAG_FILES_KEY := "files"
const DROP_HIGHLIGHT_WIDTH := 2.0
const UPDATING_TEXT := "Updating…"
const EXPORT_LARGE_TEXT := "Export large PNG…"
const EXPORT_LARGE_TOOLTIP := "Write every map as one large PNG without visible repetition."
const EXPORT_MATERIAL_TEXT := "Export material…"
const EXPORT_MATERIAL_TOOLTIP := "Write the maps at full resolution as PNGs, with import settings, and a hex-tiling material that uses them."
const MATERIAL_DIALOG_TITLE := "Choose a folder for the material"
const WRITING_TEXT := "Writing the PNGs…"
const IMPORTING_TEXT := "Importing the PNGs…"
const MATERIAL_SAVED_FORMAT := "Saved the material to %s."
const MATERIAL_FAILED_FORMAT := "Material export failed: %s."
const RECIPE_FAILED_FORMAT := "Saved the material, but not its recipe: %s."
const OPEN_RECIPE_TEXT := "Open recipe…"
const OPEN_RECIPE_TOOLTIP := "Reopen a recipe saved next to a material: its image and every stage's values."
const RECIPE_DIALOG_TITLE := "Open a recipe"
const RECIPE_FILTERS: PackedStringArray = ["*.tres ; PBR Generator recipes"]
const NOT_A_RECIPE_FORMAT := "%s is not a PBR Generator recipe."
const RECIPE_SOURCE_FAILED_FORMAT := "Could not open %s, the image of %s."
const CREDITS_TITLE := "Credits"
const PRESET_TEXT := "Preset"
const PRESET_TOOLTIP := "Set every stage's parameters to a starting point for a type of surface. Ctrl+Z reverts it."
const PRESET_ACTION_FORMAT := "PBR Generator: Apply preset %s"
const SOURCE_ORIGIN_TEXT := "Source"
const SOURCE_ORIGIN_PLACEHOLDER := "Where the image comes from: URL, author"
const SOURCE_LICENSE_TEXT := "License"
const SOURCE_LICENSE_PLACEHOLDER := "For example CC0"
const DEFAULT_BASE_NAME := "material"
const FULL_RESOLUTION_TEXT := "Running the stages at full resolution…"
const EXPORTING_FORMAT := "Exporting %s (%d/%d)…"
const EXPORTED_FORMAT := "Saved %d PNGs to %s."
const EXPORT_FAILED_FORMAT := "Large export failed: %s."
const REPLACE_TITLE := "Replace files?"
const REPLACE_FORMAT := "These files already exist and will be replaced:\n%s"
const REPLACE_OK_TEXT := "Replace"
const APPLY_TEXT := "Apply to selected"
const APPLY_TOOLTIP := "Sets the material override of the selected MeshInstance3D nodes, with the Tiles of the Material section. Ctrl+Z reverts it."
const NO_SOURCE_TEXT := "Open an image first."
const MAPS_MISSING_TEXT := "A stage failed, so there is no material to apply."
const MAPS_PENDING_TEXT := "The maps are still updating. Try again when they are done."
const UPDATING_DELAY := 0.3
const IMAGE_TITLE := "Image"
const STAGES_TITLE := "Stages"
const MATERIAL_TITLE := "Material"
const IMAGE_KEY := "image"
const CREDITS_KEY := "credits"
const STAGES_KEY := "stages"
const MATERIAL_KEY := "material"
const REPETITION_KEY := "repetition"
const STAGE_KEY_FORMAT := "stage/%s"
const STAGES_START_FOLDED := true
const STAGES_FAILED_FORMAT := "Stages (failed: %s)"
const CORNERS_CAPTION := "Input: drag corners to the surface corners"
const OUTPUT_CAPTION := "Output"
const SOURCE_HEADING := "Source"
const WHOLE_SOURCE_HEADING_FORMAT := "Source (%d × %d)"
const CORNERS_HELD_FORMAT := "Perspective corners held at the crop edge · %s"
const CORNERS_RESET_FORMAT := "Perspective corners reset to the whole crop · %s"
const SOURCE_STAGE := 0
const VIEW_MAX_SIDE := 2048
const CORNERS_PROPERTY := &"corners"
const REGION_PROPERTY := &"region"
const NORMAL_STRENGTH_PROPERTY := &"strength"
const SET_ACTION_FORMAT := "PBR Generator: Set %s %s"
const OPEN_ACTION_FORMAT := "PBR Generator: Open %s"
const ENABLE_ACTION_FORMAT := "PBR Generator: Turn %s on"
const DISABLE_ACTION_FORMAT := "PBR Generator: Turn %s off"

var _pipeline: Pipeline
var _history: EditHistory
var _root: VBoxContainer
var _file_label: Label
var _busy_label: Label
var _apply_label: Label
var _busy_timer: Timer
var _dialog: EditorFileDialog
var _export_button: Button
var _material_button: Button
var _material_dialog: EditorFileDialog
var _recipe_dialog: EditorFileDialog
var _origin_edit: LineEdit
var _license_edit: LineEdit
var _material_name := ""
var _export_label: Label
var _export_dialog: LargeExportDialog
var _replace_dialog: ConfirmationDialog
var _exporting := false
var _pending_export := Callable()
var _source_path := ""
var _open_count := 0
var _decoding := 0
var _scroll: ScrollContainer
var _page: VBoxContainer
var _stages: VBoxContainer
var _source_heading: Label
var _source_view: TextureRect
var _whole_texture: ImageTexture
var _working_texture: ImageTexture
var _drop_highlights: Array[ReferenceRect] = []
var _file_drop: FileDropFilter
var _crop_handles: CropHandles
var _crop_corners := CropCorners.new()
var _corners_stage := -1
var _corners_view: TextureRect
var _corner_handles: CornerHandles
var _material_preview: MaterialPreview
var _repetition: RepetitionView
var _sections: Array[StageSection] = []


func _init() -> void:
	title = DOCK_TITLE
	default_slot = DOCK_SLOT_RIGHT_UL
	available_layouts = DOCK_LAYOUT_ALL
	_build()


func setup(pipeline: Pipeline, undo_redo: Object) -> void:
	_pipeline = pipeline
	_history = EditHistory.new(pipeline, undo_redo)
	_history.values_applied.connect(_on_values_applied)
	_history.source_applied.connect(_on_source_applied)
	_repetition.setup(pipeline)
	pipeline.stage_computed.connect(_on_stage_computed)
	pipeline.stage_failed.connect(_on_stage_failed)
	pipeline.update_finished.connect(_show_busy)
	pipeline.update_finished.connect(_show_material)
	for index: int in pipeline.get_stage_count():
		if _corners_stage < 0 and CORNERS_PROPERTY in pipeline.get_stage(index):
			_corners_stage = index
		_add_stage_section(index, pipeline.get_stage(index))


func _build() -> void:
	var editor_scale := EditorInterface.get_editor_scale()
	_root = VBoxContainer.new()
	add_child(_root)
	_build_toolbar()
	_scroll = PageScroll.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_root.add_child(_scroll)
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_page)
	_build_image(editor_scale)
	_stages = _add_section(_page, STAGES_TITLE, STAGES_KEY, false)
	_material_preview = MaterialPreview.new()
	_add_section(_page, MATERIAL_TITLE, MATERIAL_KEY, false).add_child(_material_preview)
	_repetition = RepetitionView.new(editor_scale)
	_repetition.remember(REPETITION_KEY, true)
	_page.add_child(_repetition)


static func _add_section(parent: Control, heading: String, key: String, folded_by_default: bool) -> VBoxContainer:
	var section := InspectorSection.new(heading)
	section.remember(key, folded_by_default)
	var column := VBoxContainer.new()
	section.add_child(column)
	parent.add_child(section)
	return column


func _build_image(editor_scale: float) -> void:
	var column := _add_section(_page, IMAGE_TITLE, IMAGE_KEY, false)
	_source_heading = Label.new()
	_source_heading.text = SOURCE_HEADING
	_source_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_source_heading)
	_source_view = StageSection.new_view(editor_scale, StageSection.NO_SOURCE_TEXT)
	_source_view.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	column.add_child(_source_view.get_parent())
	_crop_handles = CropHandles.new()
	_crop_handles.editor_scale = editor_scale
	_crop_handles.visible = false
	_crop_handles.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_crop_handles.gesture_started.connect(_on_crop_gesture_started)
	_crop_handles.region_changed.connect(_on_region_changed)
	_crop_handles.region_committed.connect(_on_region_committed)
	_source_view.add_child(_crop_handles)
	_accept_drops(_source_view, editor_scale, _crop_handles)
	_build_credits(column)


func _accept_drops(view: Control, editor_scale: float, overlay: Control = null) -> void:
	var highlight := ReferenceRect.new()
	highlight.editor_only = false
	highlight.border_color = EditorInterface.get_editor_theme().get_color(&"accent_color", &"Editor")
	highlight.border_width = DROP_HIGHLIGHT_WIDTH * editor_scale
	highlight.mouse_filter = MOUSE_FILTER_IGNORE
	highlight.visible = false
	highlight.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	view.add_child(highlight)
	_drop_highlights.append(highlight)
	for target: Control in [view, overlay]:
		if target != null:
			target.set_drag_forwarding(Callable(), _can_drop_image.bind(highlight), _drop_image)
			target.mouse_exited.connect(highlight.hide)


func _build_corners_view(section: StageSection, editor_scale: float) -> void:
	_corners_view = StageSection.new_view(editor_scale, StageSection.NO_INPUT_TEXT)
	_corner_handles = CornerHandles.new()
	_corner_handles.editor_scale = editor_scale
	_corner_handles.visible = false
	_corner_handles.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_corner_handles.corners_changed.connect(_on_corners_changed)
	_corner_handles.corners_committed.connect(_on_corners_committed)
	_corners_view.add_child(_corner_handles)
	_accept_drops(_corners_view, editor_scale, _corner_handles)
	section.show_input(_corners_view, CORNERS_CAPTION, OUTPUT_CAPTION)


func _build_toolbar() -> void:
	var toolbar := HFlowContainer.new()
	_root.add_child(toolbar)
	var open_button := Button.new()
	open_button.text = OPEN_TEXT
	open_button.tooltip_text = OPEN_TOOLTIP
	open_button.pressed.connect(_on_open_pressed)
	toolbar.add_child(open_button)
	var paste_button := Button.new()
	paste_button.text = PASTE_TEXT
	paste_button.tooltip_text = PASTE_TOOLTIP
	var paste_event := InputEventAction.new()
	paste_event.action = PASTE_ACTION
	paste_event.pressed = true
	paste_button.shortcut = Shortcut.new()
	paste_button.shortcut.events = [paste_event]
	paste_button.shortcut_context = self
	paste_button.pressed.connect(paste_image)
	toolbar.add_child(paste_button)
	var open_recipe_button := Button.new()
	open_recipe_button.text = OPEN_RECIPE_TEXT
	open_recipe_button.tooltip_text = OPEN_RECIPE_TOOLTIP
	open_recipe_button.pressed.connect(_on_open_recipe_pressed)
	toolbar.add_child(open_recipe_button)
	var preset_button := MenuButton.new()
	preset_button.text = PRESET_TEXT
	preset_button.tooltip_text = PRESET_TOOLTIP
	preset_button.flat = false
	for preset_name: String in PresetList.NAMES:
		preset_button.get_popup().add_item(preset_name)
	preset_button.get_popup().index_pressed.connect(apply_preset)
	toolbar.add_child(preset_button)
	_export_button = Button.new()
	_export_button.text = EXPORT_LARGE_TEXT
	_export_button.tooltip_text = EXPORT_LARGE_TOOLTIP
	_export_button.disabled = true
	_export_button.pressed.connect(_on_export_large_pressed)
	toolbar.add_child(_export_button)
	_material_button = Button.new()
	_material_button.text = EXPORT_MATERIAL_TEXT
	_material_button.tooltip_text = EXPORT_MATERIAL_TOOLTIP
	_material_button.disabled = true
	_material_button.pressed.connect(_on_export_material_pressed)
	toolbar.add_child(_material_button)
	var apply_button := Button.new()
	apply_button.text = APPLY_TEXT
	apply_button.tooltip_text = APPLY_TOOLTIP
	apply_button.pressed.connect(_on_apply_pressed)
	toolbar.add_child(apply_button)
	var status_row := HBoxContainer.new()
	_root.add_child(status_row)
	_file_label = Label.new()
	_file_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_file_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_file_label.mouse_filter = MOUSE_FILTER_PASS
	_file_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	status_row.add_child(_file_label)
	_busy_label = Label.new()
	_busy_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	_busy_label.theme_changed.connect(_reserve_busy_width, CONNECT_DEFERRED)
	status_row.add_child(_busy_label)
	_busy_timer = Timer.new()
	_busy_timer.one_shot = true
	_busy_timer.wait_time = UPDATING_DELAY
	_busy_timer.timeout.connect(_on_busy_timer_timeout)
	add_child(_busy_timer)
	_apply_label = Label.new()
	_apply_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	_apply_label.visible = false
	_root.add_child(_apply_label)
	_dialog = EditorFileDialog.new()
	_dialog.title = DIALOG_TITLE
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.filters = image_filters()
	_dialog.file_selected.connect(_on_file_selected)
	add_child(_dialog)
	_export_label = Label.new()
	_export_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_export_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	_export_label.visible = false
	_root.add_child(_export_label)
	_export_dialog = LargeExportDialog.new()
	_export_dialog.export_requested.connect(_on_export_requested)
	add_child(_export_dialog)
	_replace_dialog = ConfirmationDialog.new()
	_replace_dialog.title = REPLACE_TITLE
	_replace_dialog.ok_button_text = REPLACE_OK_TEXT
	_replace_dialog.confirmed.connect(_on_replace_confirmed)
	add_child(_replace_dialog)
	_material_dialog = EditorFileDialog.new()
	_material_dialog.title = MATERIAL_DIALOG_TITLE
	_material_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_material_dialog.access = FileDialog.ACCESS_RESOURCES
	_material_dialog.dir_selected.connect(_on_material_folder_selected)
	add_child(_material_dialog)
	_recipe_dialog = EditorFileDialog.new()
	_recipe_dialog.title = RECIPE_DIALOG_TITLE
	_recipe_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_recipe_dialog.access = FileDialog.ACCESS_RESOURCES
	_recipe_dialog.filters = RECIPE_FILTERS
	_recipe_dialog.file_selected.connect(_on_recipe_selected)
	add_child(_recipe_dialog)


func _build_credits(parent: Control) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	_add_section(parent, CREDITS_TITLE, CREDITS_KEY, true).add_child(grid)
	_origin_edit = _add_credit_field(grid, SOURCE_ORIGIN_TEXT, SOURCE_ORIGIN_PLACEHOLDER)
	_license_edit = _add_credit_field(grid, SOURCE_LICENSE_TEXT, SOURCE_LICENSE_PLACEHOLDER)


func _add_credit_field(grid: GridContainer, text: String, placeholder: String) -> LineEdit:
	var label := Label.new()
	label.text = text
	grid.add_child(label)
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.accessibility_name = text
	edit.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_child(edit)
	return edit


func _add_stage_section(index: int, stage: Stage) -> void:
	var editor_scale := EditorInterface.get_editor_scale()
	var section := StageSection.new(stage, editor_scale)
	section.remember(STAGE_KEY_FORMAT % (stage.get_script() as Script).resource_path.get_file().get_basename(), STAGES_START_FOLDED)
	section.toggled.connect(_on_stage_toggled.bind(index))
	section.folding_changed.connect(_on_stage_folding_changed.bind(index))
	section.form.parameter_changed.connect(_on_parameter_changed)
	section.form.parameter_committed.connect(_on_parameter_committed)
	if index == _corners_stage:
		_build_corners_view(section, editor_scale)
	_accept_drops(section.view, editor_scale)
	_stages.add_child(section)
	_sections.append(section)


func _on_stage_folding_changed(folded_now: bool, index: int) -> void:
	if not folded_now:
		_set_image(_sections[index].view, _pipeline.get_output(index))


func _show_headings() -> void:
	if _whole_texture == null:
		_source_heading.text = SOURCE_HEADING
		return
	var source := _pipeline.get_source()
	var text := WHOLE_SOURCE_HEADING_FORMAT % [source.get_width(), source.get_height()]
	match _crop_corners.fit:
		CropCorners.Fit.HELD:
			text = CORNERS_HELD_FORMAT % text
		CropCorners.Fit.RESET:
			text = CORNERS_RESET_FORMAT % text
	_source_heading.text = text


static func _set_image(view: TextureRect, image: Image) -> void:
	view.texture = _updated_texture(view.texture as ImageTexture, image)


static func _updated_texture(texture: ImageTexture, image: Image) -> ImageTexture:
	if image == null:
		return null
	if (texture != null and texture.get_size() == Vector2(image.get_size()) and texture.get_format() == image.get_format()
			and texture.has_mipmaps() == image.has_mipmaps()):
		texture.update(image)
		return texture
	return ImageTexture.create_from_image(image)


static func view_copy(source: Image) -> Image:
	var copy := source.duplicate() as Image
	if copy.is_compressed() and copy.decompress() != OK:
		return source
	copy.clear_mipmaps()
	while maxi(copy.get_width(), copy.get_height()) > VIEW_MAX_SIDE and mini(copy.get_width(), copy.get_height()) > 1:
		copy.shrink_x2()
	var longest := maxi(copy.get_width(), copy.get_height())
	if longest > VIEW_MAX_SIDE:
		var factor := float(VIEW_MAX_SIDE) / longest
		copy.resize(maxi(1, roundi(copy.get_width() * factor)), maxi(1, roundi(copy.get_height() * factor)),
				Image.INTERPOLATE_LANCZOS)
	copy.generate_mipmaps()
	return copy


func _on_open_pressed() -> void:
	_dialog.popup_file_dialog()


static func load_image(path: String) -> Image:
	return await Worker.run(func() -> Image: return Image.load_from_file(path))


static func image_filters() -> PackedStringArray:
	var patterns := PackedStringArray()
	for extension: String in IMAGE_EXTENSIONS:
		patterns.append("*." + extension)
	return PackedStringArray(["%s ; %s" % [", ".join(patterns), IMAGE_FILTER_DESCRIPTION]])


static func image_paths(data: Variant) -> PackedStringArray:
	var paths := PackedStringArray()
	if not (data is Dictionary):
		return paths
	var files: Variant = (data as Dictionary).get(DRAG_FILES_KEY)
	if not (files is PackedStringArray or files is Array):
		return paths
	return image_files(files)


static func image_files(files: Variant) -> PackedStringArray:
	var paths := PackedStringArray()
	for file: Variant in files:
		if file is String and (file as String).get_extension().to_lower() in IMAGE_EXTENSIONS:
			paths.append(file)
	return paths


static func covers_screen_point(control: Control, point: Vector2) -> bool:
	var local := control.get_screen_transform().affine_inverse() * point
	return Rect2(Vector2.ZERO, control.size).has_point(local)


func open_dropped_files(files: PackedStringArray) -> bool:
	if not is_visible_in_tree() or not covers_screen_point(_scroll, Vector2(DisplayServer.mouse_get_position())):
		return false
	var paths := image_files(files)
	if paths.is_empty():
		return false
	_on_file_selected(paths[0])
	return true


func paste_image() -> void:
	var image: Image = DisplayServer.clipboard_get_image() if DisplayServer.clipboard_has_image() else null
	if image != null and not image.is_empty():
		_open_count += 1
		_show_opened("", image)
	elif _pipeline.get_source() == null:
		_show_file_label(NO_CLIPBOARD_IMAGE_TEXT, [])
	else:
		_show_file_label(NO_CLIPBOARD_IMAGE_KEEPING_FORMAT, [_source_name()])


func _can_drop_image(_at_position: Vector2, data: Variant, highlight: ReferenceRect) -> bool:
	var can_drop := not image_paths(data).is_empty()
	highlight.visible = can_drop
	return can_drop


func _drop_image(_at_position: Vector2, data: Variant) -> void:
	_hide_drop_highlight()
	var paths := image_paths(data)
	if not paths.is_empty():
		_on_file_selected(ProjectSettings.globalize_path(paths[0]))


func _hide_drop_highlight() -> void:
	for highlight: ReferenceRect in _drop_highlights:
		highlight.visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_hide_drop_highlight()
	elif what == NOTIFICATION_ENTER_TREE:
		_file_drop = FileDropFilter.new(get_window(), open_dropped_files)
	elif what == NOTIFICATION_EXIT_TREE and _file_drop != null:
		_file_drop.release()
		_file_drop = null


func _on_file_selected(path: String) -> void:
	_open_count += 1
	var count := _open_count
	_decoding += 1
	_show_busy()
	var image := await load_image(path)
	_decoding -= 1
	if count == _open_count:
		_show_opened(path, image)
	_show_busy()


func _show_opened(path: String, image: Image) -> void:
	if image != null and not image.is_empty():
		var before := _source_state()
		_open(before, opened_state(before, image, path, _corners_stage))
	elif _pipeline.get_source() == null:
		_show_file_label(OPEN_FAILED_FORMAT, [path])
	else:
		_show_file_label(OPEN_FAILED_KEEPING_FORMAT, [path, _source_name()])


static func opened_state(before: EditHistory.SourceState, image: Image, path: String,
		corners_stage: int) -> EditHistory.SourceState:
	var state := EditHistory.SourceState.new()
	state.image = image
	state.path = path
	state.values = before.values.duplicate(true)
	state.values[SOURCE_STAGE][REGION_PROPERTY] = CropStage.WHOLE_SOURCE
	if corners_stage >= 0:
		state.values[corners_stage][CORNERS_PROPERTY] = PerspectiveStage.WHOLE_IMAGE
	return state


func _open(before: EditHistory.SourceState, after: EditHistory.SourceState) -> void:
	var opened_name := PASTED_TEXT if after.path.is_empty() else after.path.get_file()
	_history.open(OPEN_ACTION_FORMAT % opened_name, before, after)


func _source_state() -> EditHistory.SourceState:
	var state := EditHistory.SourceState.new()
	state.image = _pipeline.get_source()
	state.path = _source_path
	state.material_name = _material_name
	state.origin = _origin_edit.text
	state.license = _license_edit.text
	state.values = _history.current_values()
	return state


func _on_source_applied(state: EditHistory.SourceState) -> void:
	_source_path = state.path
	_material_name = state.material_name
	_origin_edit.text = state.origin
	_license_edit.text = state.license
	if state.tiles != EditHistory.SourceState.KEEP_TILES:
		_material_preview.set_tiles(state.tiles)
	_pipeline.set_source(state.image)
	if state.image == null:
		_show_no_source()
	else:
		_whole_texture = _updated_texture(_whole_texture, view_copy(state.image))
		_show_file_label("%s", [_source_name()])
	_show_export_buttons()
	_on_values_applied(PackedInt32Array(state.values.keys()))


func _show_no_source() -> void:
	_whole_texture = null
	_working_texture = null
	_material_preview.clear_maps()
	for section: StageSection in _sections:
		section.clear_time()
		_set_image(section.view, null)
	_show_failures()
	_show_file_label("", [])
	_show_apply_message("")
	_export_label.visible = false


func _source_name() -> String:
	return PASTED_TEXT if _source_path.is_empty() else _source_path


func _show_file_label(format: String, paths: Array[String]) -> void:
	var names: Array[String] = []
	for path: String in paths:
		names.append(path.get_file())
	_file_label.text = format % names
	_file_label.tooltip_text = format % paths


func _request_update() -> void:
	_pipeline.request_update()
	_show_busy()


func _is_busy() -> bool:
	return _decoding > 0 or _pipeline.is_updating()


func _show_busy() -> void:
	if not _is_busy():
		_busy_timer.stop()
		_busy_label.text = ""
	elif _busy_label.text.is_empty() and _busy_timer.is_stopped():
		_busy_timer.start()


func _on_busy_timer_timeout() -> void:
	if _is_busy():
		_busy_label.text = UPDATING_TEXT


func _reserve_busy_width() -> void:
	reserve_width(_busy_label, UPDATING_TEXT)


static func reserve_width(label: Label, text: String) -> void:
	var shown := label.text
	label.text = text
	var width := label.get_minimum_size().x
	label.text = shown
	label.custom_minimum_size.x = width


func _on_stage_computed(index: int, msec: float) -> void:
	var section := _sections[index]
	var was_failed := section.failed
	section.show_time(msec)
	if was_failed:
		_show_failures()
	if not section.folded:
		_set_image(section.view, _pipeline.get_output(index))
	if index == SOURCE_STAGE:
		_working_texture = _updated_texture(_working_texture, _pipeline.get_output(index))
		_show_source_view()
		_cap_stage_views(_pipeline.get_output(index))


func _cap_stage_views(working: Image) -> void:
	var longest := 0.0 if working == null else float(maxi(working.get_width(), working.get_height()))
	for section: StageSection in _sections:
		section.cap_view(longest)


func _on_stage_failed(index: int) -> void:
	_sections[index].show_failed()
	_show_failures()


func _show_failures() -> void:
	var failed := PackedStringArray()
	for section: StageSection in _sections:
		if section.failed:
			failed.append(section.stage.get_title())
	var heading := STAGES_TITLE if failed.is_empty() else STAGES_FAILED_FORMAT % ", ".join(failed)
	(_stages.get_parent() as InspectorSection).set_heading(heading)


func _on_apply_pressed() -> void:
	_show_apply_message(_apply_to_selection())


func _apply_to_selection() -> String:
	if _pipeline.get_source() == null:
		return NO_SOURCE_TEXT
	var maps := _latest_maps(true)
	var built_material := ApplyMaterial.build_material(maps.get(Stage.ALBEDO), maps.get(Stage.NORMAL), maps.get(Stage.ORM), _material_preview.get_tiles())
	if built_material == null:
		return MAPS_PENDING_TEXT if _is_busy() else MAPS_MISSING_TEXT
	var nodes := EditorInterface.get_selection().get_selected_nodes()
	return ApplyMaterial.apply(EditorInterface.get_editor_undo_redo(), nodes, built_material)


func _show_apply_message(message: String) -> void:
	_apply_label.text = message
	_apply_label.visible = not message.is_empty()


func _show_material() -> void:
	var maps := _latest_maps(false)
	_material_preview.set_maps(maps.get(Stage.ALBEDO), maps.get(Stage.NORMAL), maps.get(Stage.ORM), maps.get(Stage.HEIGHT))
	for index: int in _pipeline.get_stage_count():
		var stage := _pipeline.get_stage(index)
		if stage.get_output() == Stage.NORMAL and NORMAL_STRENGTH_PROPERTY in stage:
			_material_preview.set_normal_strength(stage.get(NORMAL_STRENGTH_PROPERTY))


func _latest_maps(skip_failed: bool) -> Dictionary:
	var maps := {}
	for index: int in _pipeline.get_stage_count():
		if skip_failed and _sections[index].failed:
			continue
		var output := _pipeline.get_output(index)
		if output != null:
			maps[_pipeline.get_stage(index).get_output()] = output
	return maps


func _on_stage_toggled(on: bool, index: int) -> void:
	var stage := _pipeline.get_stage(index)
	var was_on := stage.enabled
	stage.enabled = on
	_sections[index].show_enabled()
	_request_update()
	var action_format := ENABLE_ACTION_FORMAT if on else DISABLE_ACTION_FORMAT
	_history.record(action_format % stage.get_title(), {index: {&"enabled": was_on}}, {index: {&"enabled": on}})


func _on_parameter_changed(_property_name: StringName) -> void:
	_request_update()


func _show_source_view() -> void:
	_source_view.texture = _whole_texture
	_crop_handles.visible = _whole_texture != null
	if _crop_handles.visible:
		_crop_handles.image_size = Vector2(_pipeline.get_source().get_size())
		_crop_handles.region = _pipeline.get_stage(SOURCE_STAGE).get(REGION_PROPERTY)
	if _corners_view != null:
		_corners_view.texture = _working_texture
		_corner_handles.visible = _working_texture != null
		if _corner_handles.visible:
			_corner_handles.image_size = _working_texture.get_size()
			_corner_handles.corners = _pipeline.get_stage(_corners_stage).get(CORNERS_PROPERTY)
	_show_headings()


func _on_corners_changed(corners: PackedVector2Array) -> void:
	_pipeline.get_stage(_corners_stage).set(CORNERS_PROPERTY, corners)
	_crop_corners.clear_fit()
	_show_headings()
	_request_update()


func _on_corners_committed(before: PackedVector2Array, after: PackedVector2Array) -> void:
	var action_name := SET_ACTION_FORMAT % [_pipeline.get_stage(_corners_stage).get_title(), ParameterText.label(CORNERS_PROPERTY, ParameterText.name_style())]
	_history.record(action_name, {_corners_stage: {CORNERS_PROPERTY: before}}, {_corners_stage: {CORNERS_PROPERTY: after}})


func _on_crop_gesture_started() -> void:
	if _corners_stage >= 0:
		_crop_corners.begin(_pipeline.get_stage(SOURCE_STAGE).get(REGION_PROPERTY),
				_pipeline.get_stage(_corners_stage).get(CORNERS_PROPERTY))


func _on_region_changed(region: Rect2) -> void:
	_pipeline.get_stage(SOURCE_STAGE).set(REGION_PROPERTY, region)
	if _corners_stage >= 0:
		var corners := _crop_corners.corners_for(_pipeline.get_source().get_size(), region)
		_pipeline.get_stage(_corners_stage).set(CORNERS_PROPERTY, corners)
		_show_headings()
	_request_update()


func _on_region_committed(before: Rect2, after: Rect2) -> void:
	var corners := PackedVector2Array()
	if _corners_stage >= 0:
		corners = _pipeline.get_stage(_corners_stage).get(CORNERS_PROPERTY)
	var step := crop_step(before, after, _corners_stage, _crop_corners.start_corners, corners)
	var stage_title := _pipeline.get_stage(SOURCE_STAGE).get_title()
	_history.record(SET_ACTION_FORMAT % [stage_title, ParameterText.label(REGION_PROPERTY, ParameterText.name_style())], step[0], step[1])


static func crop_step(before: Rect2, after: Rect2, corners_stage: int, start_corners: PackedVector2Array,
		corners: PackedVector2Array) -> Array[Dictionary]:
	var old_values := {SOURCE_STAGE: {REGION_PROPERTY: before}}
	var new_values := {SOURCE_STAGE: {REGION_PROPERTY: after}}
	if corners_stage >= 0 and corners != start_corners:
		old_values[corners_stage] = {CORNERS_PROPERTY: start_corners}
		new_values[corners_stage] = {CORNERS_PROPERTY: corners}
	return [old_values, new_values]


func _on_parameter_committed(stage: Stage, property_name: StringName, old_value: Variant, new_value: Variant) -> void:
	for index: int in _pipeline.get_stage_count():
		if _pipeline.get_stage(index) == stage:
			var action_name := SET_ACTION_FORMAT % [stage.get_title(), ParameterText.label(property_name, ParameterText.name_style())]
			_history.record(action_name, {index: {property_name: old_value}}, {index: {property_name: new_value}})
			return


func _on_values_applied(indices: PackedInt32Array) -> void:
	for index: int in indices:
		_sections[index].show_enabled()
		_sections[index].form.build(_pipeline.get_stage(index))
	_crop_corners.clear_fit()
	_show_source_view()
	_request_update()


func _on_export_large_pressed() -> void:
	var folder := _source_path.get_base_dir()
	if folder.is_empty():
		folder = ProjectSettings.globalize_path("res://")
	var region: Rect2 = _pipeline.get_stage(SOURCE_STAGE).get(REGION_PROPERTY)
	_export_dialog.open(CropStage.pixel_region(_pipeline.get_source().get_size(), region).size, folder)


func _base_name() -> String:
	if not _material_name.is_empty():
		return _material_name
	var base_name := _source_path.get_file().get_basename()
	return DEFAULT_BASE_NAME if base_name.is_empty() else base_name


func _on_export_requested(settings: LargeExport.Settings, folder: String) -> void:
	var existing := PackedStringArray()
	for path: String in LargeExport.file_paths(folder, _base_name(), settings):
		if FileAccess.file_exists(path):
			existing.append(path.get_file())
	_export_or_ask(existing, _export_large.bind(settings, folder))


func _export_or_ask(existing: PackedStringArray, export: Callable) -> void:
	if existing.is_empty():
		export.call()
		return
	_pending_export = export
	_replace_dialog.dialog_text = REPLACE_FORMAT % "\n".join(existing)
	_replace_dialog.popup_centered()


func _on_replace_confirmed() -> void:
	var export := _pending_export
	_pending_export = Callable()
	if export.is_valid():
		export.call()


func _show_export_buttons() -> void:
	var disabled := _exporting or _pipeline.get_source() == null
	_export_button.disabled = disabled
	_material_button.disabled = disabled


func _current_stages() -> Array[Stage]:
	var stages: Array[Stage] = []
	for index: int in _pipeline.get_stage_count():
		stages.append(_pipeline.get_stage(index))
	return stages


func _on_export_material_pressed() -> void:
	_material_dialog.popup_file_dialog()


func _on_material_folder_selected(folder: String) -> void:
	var existing := PackedStringArray()
	var paths := MaterialExport.file_paths(folder, _base_name())
	paths.append_array(RecipeFiles.files_to_write(folder, _base_name(), _source_path))
	for path: String in paths:
		if FileAccess.file_exists(path):
			existing.append(path.get_file())
	_export_or_ask(existing, _export_material.bind(folder))


func _export_material(folder: String) -> void:
	_exporting = true
	_show_export_buttons()
	_show_export_status(FULL_RESOLUTION_TEXT)
	var base_name := _base_name()
	var stages := _current_stages()
	var tiles := _material_preview.get_tiles()
	var directx := LargeExport.uses_directx_normals(stages)
	var host := EditorInterface.get_base_control()
	var maps: Dictionary = await LargeExport.full_resolution_maps(host, stages, _pipeline.get_source())
	_show_export_status(WRITING_TEXT)
	var result: Dictionary = await MaterialExport.export_maps(host, maps, folder, base_name, directx)
	var error: String = result["error"]
	var files: PackedStringArray = result["files"]
	if not files.is_empty():
		_show_export_status(IMPORTING_TEXT)
		var imported: bool = await MaterialExport.wait_for_import(EditorInterface.get_resource_filesystem(), files)
		if error.is_empty() and not imported:
			error = "the PNGs did not finish importing"
	if error.is_empty():
		error = MaterialExport.save_material(folder, base_name, tiles)
	if error.is_empty():
		EditorInterface.get_resource_filesystem().update_file(MaterialExport.material_path(folder, base_name))
		var recipe_error := _save_recipe(folder, base_name, tiles)
		if recipe_error.is_empty():
			_show_export_status(MATERIAL_SAVED_FORMAT % MaterialExport.material_path(folder, base_name))
		else:
			_show_export_status(RECIPE_FAILED_FORMAT % recipe_error)
	else:
		_show_export_status(MATERIAL_FAILED_FORMAT % error)
	_exporting = false
	_show_export_buttons()


func _export_large(settings: LargeExport.Settings, folder: String) -> void:
	_exporting = true
	_show_export_buttons()
	_show_export_status(FULL_RESOLUTION_TEXT)
	var host := EditorInterface.get_base_control()
	var stages := _current_stages()
	settings.directx_normals = LargeExport.uses_directx_normals(stages)
	var maps: Dictionary = await LargeExport.full_resolution_maps(host, stages, _pipeline.get_source())
	var result: Dictionary = await LargeExport.export_maps(host, maps, settings, folder, _base_name(), _on_export_progress)
	_exporting = false
	_show_export_buttons()
	var files: PackedStringArray = result["files"]
	var error: String = result["error"]
	if error.is_empty():
		_show_export_status(EXPORTED_FORMAT % [files.size(), folder])
	else:
		_show_export_status(EXPORT_FAILED_FORMAT % error)
	if not files.is_empty() and ProjectSettings.localize_path(folder).begins_with("res://"):
		EditorInterface.get_resource_filesystem().scan()


func _save_recipe(folder: String, base_name: String, tiles: int) -> String:
	var destination := RecipeFiles.source_destination(folder, base_name, _source_path)
	var copied := RecipeFiles.copy_source(_source_path, _pipeline.get_source(), destination)
	if copied != OK:
		return "could not copy the image to %s (%s)" % [destination, error_string(copied)]
	var recipe := Recipe.new()
	recipe.capture(_current_stages())
	recipe.source_path = destination
	recipe.source_origin = _origin_edit.text
	recipe.source_license = _license_edit.text
	recipe.tiles = tiles
	var path := RecipeFiles.recipe_path(folder, base_name)
	var saved := RecipeFiles.save_recipe(recipe, path)
	if saved != OK:
		return "could not write %s (%s)" % [path, error_string(saved)]
	_material_name = base_name
	_source_path = ProjectSettings.globalize_path(destination)
	_show_file_label("%s", [_source_path])
	EditorInterface.get_resource_filesystem().scan()
	return ""


func apply_preset(index: int) -> void:
	var recipe := PresetList.RECIPES[index] as Recipe
	var values := recipe.values_for(_current_stages(), true)
	_history.change(PRESET_ACTION_FORMAT % PresetList.NAMES[index], values)


func _on_open_recipe_pressed() -> void:
	_recipe_dialog.popup_file_dialog()


func _on_recipe_selected(path: String) -> void:
	var recipe := RecipeFiles.load_recipe(path)
	if recipe == null:
		_show_file_label(NOT_A_RECIPE_FORMAT, [path])
		return
	var image_path := ProjectSettings.globalize_path(recipe.source_path)
	_open_count += 1
	var count := _open_count
	_decoding += 1
	_show_busy()
	var image := await load_image(image_path)
	_decoding -= 1
	if count == _open_count:
		if image == null or image.is_empty():
			_show_file_label(RECIPE_SOURCE_FAILED_FORMAT, [image_path, path])
		else:
			var before := _source_state()
			before.tiles = _material_preview.get_tiles()
			var state := opened_state(before, image, image_path, _corners_stage)
			state.material_name = RecipeFiles.base_name_of(path)
			state.origin = recipe.source_origin
			state.license = recipe.source_license
			state.tiles = recipe.tiles
			state.values = recipe.values_for(_current_stages())
			_open(before, state)
	_show_busy()


func _on_export_progress(map_name: StringName, index: int, count: int) -> void:
	_show_export_status(EXPORTING_FORMAT % [map_name, index + 1, count])


func _show_export_status(text: String) -> void:
	_export_label.text = text
	_export_label.visible = true
