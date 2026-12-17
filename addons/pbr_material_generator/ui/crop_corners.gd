@tool
extends RefCounted

enum Fit { KEPT, HELD, RESET }

const CropStage := preload("res://addons/pbr_material_generator/stages/crop_stage.gd")
const PerspectiveStage := preload("res://addons/pbr_material_generator/stages/perspective_stage.gd")
const Homography := preload("res://addons/pbr_material_generator/core/homography.gd")

var start_region := CropStage.WHOLE_SOURCE
var start_corners := PerspectiveStage.WHOLE_IMAGE
var fit := Fit.KEPT


func begin(region: Rect2, corners: PackedVector2Array) -> void:
	start_region = region
	start_corners = corners
	fit = Fit.KEPT


func corners_for(source_size: Vector2i, region: Rect2) -> PackedVector2Array:
	fit = Fit.KEPT
	if start_corners == PerspectiveStage.WHOLE_IMAGE:
		return start_corners
	var moved := CropStage.remap_points(start_corners, source_size, start_region, region)
	var held := PackedVector2Array()
	for point: Vector2 in moved:
		held.append(point.clamp(Vector2.ZERO, Vector2.ONE))
	if not Homography.is_convex(held) or held == PerspectiveStage.WHOLE_IMAGE:
		fit = Fit.RESET
		return PerspectiveStage.WHOLE_IMAGE
	if held != moved:
		fit = Fit.HELD
	return held


func clear_fit() -> void:
	fit = Fit.KEPT
