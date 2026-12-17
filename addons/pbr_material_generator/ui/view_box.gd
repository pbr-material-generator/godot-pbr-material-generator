@tool
extends AspectRatioContainer

const HEADROOM := 28.0
const EMPTY_PADDING := 6.0

var _min_side := 0.0
var _headroom := 0.0
var _editor_scale := 1.0
var _scroll: ScrollContainer
var _image_view: TextureRect
var _empty_label: Label
var largest_side := 0.0:
	set(value):
		largest_side = value
		_fit()
var _fitted_size := Vector2(-1.0, -1.0)


func _init(view: Control, min_side: float, editor_scale := 1.0, empty_text := "") -> void:
	stretch_mode = STRETCH_FIT
	alignment_vertical = ALIGNMENT_BEGIN
	size_flags_horizontal = SIZE_EXPAND_FILL
	_min_side = min_side
	_headroom = HEADROOM * editor_scale
	_editor_scale = editor_scale
	custom_minimum_size = Vector2.ONE * min_side
	add_child(view)
	_image_view = view as TextureRect
	if _image_view != null:
		_empty_label = Label.new()
		_empty_label.text = empty_text
		_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_empty_label.mouse_filter = MOUSE_FILTER_IGNORE
		_empty_label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_image_view.add_child(_empty_label)
		_empty_label.minimum_size_changed.connect(_fit)
		_image_view.draw.connect(_on_view_draw)
	resized.connect(_fit)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:
		_scroll = _scroll_around()
		if _scroll != null:
			_scroll.resized.connect(_fit)
	elif what == NOTIFICATION_EXIT_TREE and _scroll != null:
		_scroll.resized.disconnect(_fit)
		_scroll = null
	elif what == NOTIFICATION_THEME_CHANGED and _image_view != null:
		_fit.call_deferred()


static func view_size(width: float, height_limit: float, aspect: float, max_width: float, min_side: float) -> Vector2:
	var shown_width := minf(minf(width, max_width), height_limit * aspect)
	var least_width := min_side * maxf(aspect, 1.0)
	shown_width = maxf(shown_width, minf(least_width, width))
	return Vector2(shown_width, shown_width / aspect)


func _fit() -> void:
	var width := size.x
	if width <= 0.0:
		return
	var height_limit := INF
	if _scroll != null:
		height_limit = _scroll.size.y - _headroom
	var texture_size := _texture_size()
	var has_image := texture_size.x > 0.0 and texture_size.y > 0.0
	var shown: Vector2
	if _image_view == null:
		shown = view_size(width, height_limit, 1.0, INF, _min_side)
	elif not has_image:
		shown = Vector2(width, _empty_line_height())
	else:
		var texels := texture_size
		var longest := maxf(texels.x, texels.y)
		if largest_side > 0.0 and longest > largest_side:
			texels *= largest_side / longest
		var widest := texels.x * maxf(1.0, _editor_scale)
		shown = view_size(width, height_limit, texture_size.aspect(), widest, _min_side)
		shown.y = maxf(shown.y, _one_line_height())
	if _empty_label != null:
		_empty_label.visible = not has_image
	_fitted_size = texture_size
	ratio = shown.x / shown.y
	custom_minimum_size.y = shown.y


func _empty_line_height() -> float:
	return _empty_label.get_combined_minimum_size().y + 2.0 * EMPTY_PADDING * _editor_scale


func _one_line_height() -> float:
	var font := _empty_label.get_theme_font(&"font")
	return font.get_height(_empty_label.get_theme_font_size(&"font_size")) + 2.0 * EMPTY_PADDING * _editor_scale


func _texture_size() -> Vector2:
	if _image_view == null or _image_view.texture == null:
		return Vector2.ZERO
	return Vector2(_image_view.texture.get_size())


func _on_view_draw() -> void:
	if _texture_size() != _fitted_size:
		_fit.call_deferred()


func _scroll_around() -> ScrollContainer:
	var node := get_parent()
	while node != null and not (node is ScrollContainer):
		node = node.get_parent()
	return node as ScrollContainer
