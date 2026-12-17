@tool
extends RefCounted

const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")

const STAGE_SCRIPTS: Array[Script] = [
	preload("res://addons/pbr_material_generator/stages/crop_stage.gd"),
	preload("res://addons/pbr_material_generator/stages/perspective_stage.gd"),
	preload("res://addons/pbr_material_generator/stages/remove_lighting_stage.gd"),
	preload("res://addons/pbr_material_generator/stages/grow_sample_stage.gd"),
	preload("res://addons/pbr_material_generator/stages/seamless_stage.gd"),
	preload("res://addons/pbr_material_generator/stages/seam_cut_stage.gd"),
	preload("res://addons/pbr_material_generator/stages/height_stage.gd"),
	preload("res://addons/pbr_material_generator/stages/normal_stage.gd"),
	preload("res://addons/pbr_material_generator/stages/orm_stage.gd"),
]


static func create() -> Array[Stage]:
	var stages: Array[Stage] = []
	for script: Script in STAGE_SCRIPTS:
		stages.append(script.new())
	return stages
