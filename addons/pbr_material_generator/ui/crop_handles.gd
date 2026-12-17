@tool
extends Control

signal region_changed(region: Rect2)
signal region_committed(before: Rect2, after: Rect2)
signal gesture_started

enum Drag { NONE, MOVE, DRAW, RESIZE }

const CropStage := preload("res://addons/pbr_material_generator/stages/crop_stage.gd")

const HANDLE_SIZE := 8.0
const GRAB_RADIUS := 10.0
const INNER_GRAB_FRACTION := 0.25
const DRAG_THRESHOLD := 4.0
const MIN_CROP_PIXELS := 16.0
const PIXEL_TOLERANCE := 0.001
const ACCESSIBILITY_NAME := "Crop region"
const ACCESSIBILITY_DESCRIPTION := "Drag inside to move the crop, an edge or a corner to resize it, outside to draw a new one. Double click for the whole source."
const LINE_WIDTH := 2.0
const LINE_COLOR := Color(1.0, 0.75, 0.2)
const ACTIVE_COLOR := Color(1.0, 1.0, 1.0)
const SHADE_COLOR := Color(0.0, 0.0, 0.0, 0.55)
const SIZE_FORMAT := "%d × %d"
const LABEL_COLOR := Color(1.0, 1.0, 1.0)
const LABEL_MARGIN := 4.0
const LABEL_OUTLINE := 4.0

var region := CropStage.WHOLE_SOURCE:
	set(value):
		region = value.abs().intersection(CropStage.WHOLE_SOURCE)
		queue_redraw()
var image_size := Vector2.ZERO:
	set(value):
		image_size = value
		queue_redraw()
var editor_scale := 1.0

var _drag := Drag.NONE
var _edges := Vector2i.ZERO
var _press_point := Vector2.ZERO
var _press_region := CropStage.WHOLE_SOURCE
var _started := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_CROSS
	focus_mode = FOCUS_CLICK
	accessibility_name = ACCESSIBILITY_NAME
	accessibility_description = ACCESSIBILITY_DESCRIPTION
	resized.connect(queue_redraw)


func image_rect() -> Rect2:
	if image_size.x <= 0.0 or image_size.y <= 0.0:
		return Rect2()
	var fit := minf(size.x / image_size.x, size.y / image_size.y)
	var drawn := image_size * fit
	return Rect2((size - drawn) / 2.0, drawn)


func point_to_uv(point: Vector2) -> Vector2:
	var rect := image_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return Vector2.ZERO
	return ((point - rect.position) / rect.size).clamp(Vector2.ZERO, Vector2.ONE)


func _draw() -> void:
	var rect := image_rect()
	if rect.size == Vector2.ZERO:
		return
	var crop := _crop_rect()
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, crop.position.y - rect.position.y)), SHADE_COLOR)
	draw_rect(Rect2(Vector2(rect.position.x, crop.end.y), Vector2(rect.size.x, rect.end.y - crop.end.y)), SHADE_COLOR)
	draw_rect(Rect2(Vector2(rect.position.x, crop.position.y), Vector2(crop.position.x - rect.position.x, crop.size.y)), SHADE_COLOR)
	draw_rect(Rect2(Vector2(crop.end.x, crop.position.y), Vector2(rect.end.x - crop.end.x, crop.size.y)), SHADE_COLOR)
	var color := LINE_COLOR if _drag == Drag.NONE else ACTIVE_COLOR
	draw_rect(crop, color, false, LINE_WIDTH * editor_scale)
	var half := Vector2.ONE * HANDLE_SIZE * editor_scale / 2.0
	for corner: Vector2 in [crop.position, Vector2(crop.end.x, crop.position.y), crop.end, Vector2(crop.position.x, crop.end.y)]:
		draw_rect(Rect2(corner - half, half * 2.0), color)
	_draw_size(crop)


func _draw_size(crop: Rect2) -> void:
	var pixels := CropStage.pixel_region(Vector2i(image_size), region).size
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var text := SIZE_FORMAT % [pixels.x, pixels.y]
	var margin := LABEL_MARGIN * editor_scale
	var baseline := crop.position + Vector2(margin, margin + font.get_ascent(font_size))
	draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
			roundi(LABEL_OUTLINE * editor_scale), SHADE_COLOR)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, LABEL_COLOR)


func _gui_input(event: InputEvent) -> void:
	if image_rect().size == Vector2.ZERO:
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.double_click:
			_reset()
		elif button.pressed:
			_press(button.position)
		else:
			_release()
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion == null:
		return
	if _drag == Drag.NONE:
		mouse_default_cursor_shape = _cursor_at(motion.position)
		return
	_drag_to(motion.position)
	accept_event()


func _press(point: Vector2) -> void:
	gesture_started.emit()
	_press_point = point
	_press_region = region
	_started = false
	_edges = _edges_at(point)
	if _edges != Vector2i.ZERO:
		_drag = Drag.RESIZE
	elif _can_move() and _crop_rect().has_point(point):
		_drag = Drag.MOVE
	else:
		_drag = Drag.DRAW
	queue_redraw()


func _drag_to(point: Vector2) -> void:
	if not _started:
		if point.distance_to(_press_point) < DRAG_THRESHOLD * editor_scale:
			return
		_started = true
	var moved := region
	match _drag:
		Drag.MOVE:
			var offset := (point - _press_point) / image_rect().size
			moved.position = (_press_region.position + offset).clamp(Vector2.ZERO, Vector2.ONE - _press_region.size)
		Drag.DRAW:
			moved = Rect2(point_to_uv(_press_point), Vector2.ZERO).expand(point_to_uv(point))
		Drag.RESIZE:
			var uv := point_to_uv(point)
			var start := _press_region.position
			var end := _press_region.end
			if _edges.x < 0:
				start.x = uv.x
			elif _edges.x > 0:
				end.x = uv.x
			if _edges.y < 0:
				start.y = uv.y
			elif _edges.y > 0:
				end.y = uv.y
			moved = Rect2(start, end - start).abs()
	var grows := moved.size.x >= region.size.x and moved.size.y >= region.size.y
	if moved != region and (_drag == Drag.MOVE or grows or _is_large_enough(moved)):
		region = moved
		region_changed.emit(region)


func _can_move() -> bool:
	return region.size.x < 1.0 or region.size.y < 1.0


func _is_large_enough(area: Rect2) -> bool:
	var pixels := area.size * image_size
	return (pixels.x >= minf(MIN_CROP_PIXELS, image_size.x) - PIXEL_TOLERANCE
			and pixels.y >= minf(MIN_CROP_PIXELS, image_size.y) - PIXEL_TOLERANCE)


func _release() -> void:
	if _drag == Drag.NONE:
		return
	_drag = Drag.NONE
	queue_redraw()
	if region != _press_region:
		region_committed.emit(_press_region, region)


func _reset() -> void:
	gesture_started.emit()
	_drag = Drag.NONE
	var before := region
	region = CropStage.WHOLE_SOURCE
	if region != before:
		region_changed.emit(region)
		region_committed.emit(before, region)


func _crop_rect() -> Rect2:
	var rect := image_rect()
	return Rect2(rect.position + region.position * rect.size, region.size * rect.size)


func _edges_at(point: Vector2) -> Vector2i:
	var crop := _crop_rect()
	var grab := GRAB_RADIUS * editor_scale
	if not crop.grow(grab).has_point(point):
		return Vector2i.ZERO
	var inner := Vector2(minf(grab, crop.size.x * INNER_GRAB_FRACTION), minf(grab, crop.size.y * INNER_GRAB_FRACTION))
	var edges := Vector2i.ZERO
	if _near_edge(point.x - crop.position.x, grab, inner.x):
		edges.x = -1
	elif _near_edge(crop.end.x - point.x, grab, inner.x):
		edges.x = 1
	if _near_edge(point.y - crop.position.y, grab, inner.y):
		edges.y = -1
	elif _near_edge(crop.end.y - point.y, grab, inner.y):
		edges.y = 1
	return edges


static func _near_edge(inward: float, outer: float, inner: float) -> bool:
	return inward >= -outer and inward <= inner


func _cursor_at(point: Vector2) -> CursorShape:
	var edges := _edges_at(point)
	if edges.x != 0 and edges.y != 0:
		return CURSOR_FDIAGSIZE if edges.x == edges.y else CURSOR_BDIAGSIZE
	if edges.x != 0:
		return CURSOR_HSIZE
	if edges.y != 0:
		return CURSOR_VSIZE
	return CURSOR_MOVE if _can_move() and _crop_rect().has_point(point) else CURSOR_CROSS
