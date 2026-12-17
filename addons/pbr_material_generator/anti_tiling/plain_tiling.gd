@tool
extends "res://addons/pbr_material_generator/anti_tiling/mode.gd"

const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")


func get_title() -> String:
	return "Plain tiling"


func make_material(textures: Dictionary, tiles: int, _floor_size := 1.0) -> Material:
	var material := ORMMaterial3D.new()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = Vector3(tiles, tiles, 1.0)
	material.albedo_texture = textures.get(Stage.ALBEDO)
	if textures.has(Stage.NORMAL):
		material.normal_enabled = true
		material.normal_texture = textures[Stage.NORMAL]
	if textures.has(Stage.ORM):
		material.orm_texture = textures[Stage.ORM]
	material.metallic = 0.0
	return material
