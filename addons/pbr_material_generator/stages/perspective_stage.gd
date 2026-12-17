@tool
extends "res://addons/pbr_material_generator/pipeline/stage.gd"

const Homography := preload("res://addons/pbr_material_generator/core/homography.gd")
const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const SHADER := preload("res://addons/pbr_material_generator/shaders/perspective_warp.gdshader")

const WHOLE_IMAGE: PackedVector2Array = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]

@export_storage var corners: PackedVector2Array = WHOLE_IMAGE


func get_title() -> String:
	return "Perspective"


func apply(host: Node, inputs: Array[Image], _working_size: int) -> Image:
	var image := inputs[0]
	if corners == WHOLE_IMAGE:
		return image
	if not Homography.is_convex(corners):
		return null
	var h := Homography.solve(WHOLE_IMAGE, corners)
	if h.is_empty():
		return null
	var source := image.duplicate() as Image
	await Worker.run(source.generate_mipmaps)
	return await FilterPass.run(host, source, SHADER, {&"homography": Homography.to_basis(h)}, true,
			output_size(image.get_size(), corners))


static func output_size(input_size: Vector2i, quad: PackedVector2Array) -> Vector2i:
	var pixels := Vector2(input_size)
	var width := maxf(((quad[1] - quad[0]) * pixels).length(), ((quad[2] - quad[3]) * pixels).length())
	var height := maxf(((quad[3] - quad[0]) * pixels).length(), ((quad[2] - quad[1]) * pixels).length())
	return Vector2i(roundi(width), roundi(height)).maxi(1)
