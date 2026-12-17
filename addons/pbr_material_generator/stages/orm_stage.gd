@tool
extends "res://addons/pbr_material_generator/pipeline/stage.gd"

const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const PREPARE_SHADER := preload("res://addons/pbr_material_generator/shaders/orm_prepare.gdshader")
const BLUR_SHADER := preload("res://addons/pbr_material_generator/shaders/gaussian_blur.gdshader")
const DEVIATION_SHADER := preload("res://addons/pbr_material_generator/shaders/orm_deviation.gdshader")
const COMBINE_SHADER := preload("res://addons/pbr_material_generator/shaders/orm_combine.gdshader")

const OCCLUSION_CHANNEL := 0
const ROUGHNESS_CHANNEL := 1
const METALLIC_CHANNEL := 2

## Neighbourhood size, as a fraction of the image width.
@export_range(0.001, 0.1, 0.001, "or_greater") var radius := 0.01
## Roughness where the albedo is uniform.
@export_range(0.0, 1.0, 0.01) var roughness := 0.6
## How much roughness rises with the albedo's local variation.
@export_range(0.0, 10.0, 0.01, "or_greater") var roughness_strength := 2.0
## How much a cavity darkens.
@export_range(0.0, 20.0, 0.01, "or_greater") var occlusion_strength := 2.0
## 0: stone, wood, brick and fabric are not metal.
@export_range(0.0, 1.0, 0.01) var metallic := 0.0


func get_title() -> String:
	return "Roughness, occlusion, metallic"


func get_inputs() -> Array[StringName]:
	return [ALBEDO, HEIGHT]


func get_output() -> StringName:
	return ORM


func apply(host: Node, inputs: Array[Image], _working_size: int) -> Image:
	var albedo := inputs[0]
	var height := inputs[1]
	if albedo.get_size() != height.get_size():
		push_error("ORM: the albedo is %s and the height %s" % [albedo.get_size(), height.get_size()])
		return null
	var sigma_pixels := radius * albedo.get_width()
	var prepared: Image = await FilterPass.run(host, albedo, PREPARE_SHADER, {&"height_image": _texture(height)})
	if prepared == null:
		return null
	var mean := await _blur(host, prepared, sigma_pixels)
	if mean == null:
		return null
	var deviation: Image = await FilterPass.run(host, prepared, DEVIATION_SHADER, {&"mean_image": _texture(mean)})
	if deviation == null:
		return null
	var variance := await _blur(host, deviation, sigma_pixels)
	if variance == null:
		return null
	return await FilterPass.run(host, variance, COMBINE_SHADER, {
		&"prepared_image": _texture(prepared),
		&"mean_image": _texture(mean),
		&"roughness": roughness,
		&"roughness_strength": roughness_strength,
		&"occlusion_strength": occlusion_strength,
		&"metallic": metallic,
	})


static func _blur(host: Node, image: Image, sigma_pixels: float) -> Image:
	var along_x: Image = await FilterPass.run(host, image, BLUR_SHADER, {&"direction": Vector2i(1, 0), &"sigma_pixels": sigma_pixels})
	if along_x == null:
		return null
	return await FilterPass.run(host, along_x, BLUR_SHADER, {&"direction": Vector2i(0, 1), &"sigma_pixels": sigma_pixels})


static func _texture(image: Image) -> ImageTexture:
	return ImageTexture.create_from_image(image)
