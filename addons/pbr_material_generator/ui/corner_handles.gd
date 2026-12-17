@tool
extends Control

const Homography := preload("res://addons/pbr_material_generator/core/homography.gd")

signal corners_changed(corners: PackedVector2Array)
signal corners_committed(before: PackedVector2Array, after: PackedVector2Array)

const HANDLE_RADIUS := 6.0
const GRAB_RADIUS := 14.0
const LINE_WIDTH := 2.0
const LINE_COLOR := Color(1.0, 0.75, 0.2)
const HANDLE_COLOR := Color(1.0, 0.75, 0.2)
const ACTIVE_COLOR := Color(1.0, 1.0, 1.0)

var corners := PackedVector2Array():
	set(value):
		corners = value
		queue_redraw()
var image_size := Vector2.ZERO:
	set(value):
		image_size = value
		queue_redraw()
var editor_scale := 1.0

var _dragging := -1
var _press_corners := PackedVector2Array()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_CROSS
	resized.connect(queue_redraw)


func image_rect() -> Rect2:
	if image_size.x <= 0.0 or image_size.y <= 0.0:
		return Rect2()
	var fit := minf(size.x / image_size.x, size.y / image_size.y)
	var drawn := image_size * fit
	return Rect2((size - drawn) / 2.0, drawn)


func uv_to_point(uv: Vector2) -> Vector2:
	var rect := image_rect()
	return rect.position + uv * rect.size


func point_to_uv(point: Vector2) -> Vector2:
	var rect := image_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return Vector2.ZERO
	return ((point - rect.position) / rect.size).clamp(Vector2.ZERO, Vector2.ONE)


func _draw() -> void:
	if corners.size() != 4 or image_rect().size == Vector2.ZERO:
		return
	var points := PackedVector2Array()
	for uv: Vector2 in corners:
		points.append(uv_to_point(uv))
	points.append(points[0])
	draw_polyline(points, LINE_COLOR, LINE_WIDTH * editor_scale, true)
	for i: int in 4:
		draw_circle(points[i], HANDLE_RADIUS * editor_scale, ACTIVE_COLOR if i == _dragging else HANDLE_COLOR)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_dragging = _nearest(button.position)
			_press_corners = corners
		else:
			if _dragging >= 0 and corners != _press_corners:
				corners_committed.emit(_press_corners, corners)
			_dragging = -1
		queue_redraw()
		if _dragging >= 0:
			accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging >= 0:
		var moved := corners.duplicate()
		moved[_dragging] = point_to_uv(motion.position)
		if Homography.is_convex(moved):
			corners = moved
			corners_changed.emit(moved)
		accept_event()


func _nearest(point: Vector2) -> int:
	var nearest := -1
	var best := GRAB_RADIUS * editor_scale
	for i: int in corners.size():
		var distance := uv_to_point(corners[i]).distance_to(point)
		if distance <= best:
			best = distance
			nearest = i
	return nearest
