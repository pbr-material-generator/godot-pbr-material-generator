@tool
extends "res://addons/pbr_material_generator/pipeline/stage.gd"

const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const SHADER := preload("res://addons/pbr_material_generator/shaders/normal_from_height.gdshader")

enum Format { OPENGL, DIRECTX }

## Depth of the full height range, as a fraction of the image width.
@export_range(0.0, 0.01, 0.0001, "or_greater") var strength := 0.0022
## OpenGL (green up) is what Godot expects.
@export_enum("OpenGL", "DirectX") var format: int = Format.OPENGL


func get_title() -> String:
	return "Normal"


func get_inputs() -> Array[StringName]:
	return [HEIGHT]


func get_output() -> StringName:
	return NORMAL


func apply(host: Node, inputs: Array[Image], _working_size: int) -> Image:
	var params := {&"strength": strength, &"directx": format == Format.DIRECTX}
	return await FilterPass.run(host, inputs[0], SHADER, params)
