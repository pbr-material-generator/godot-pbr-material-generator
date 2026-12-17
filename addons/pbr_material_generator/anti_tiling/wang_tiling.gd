@tool
extends "res://addons/pbr_material_generator/anti_tiling/mode.gd"

const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")
const WangTiles := preload("res://addons/pbr_material_generator/core/wang_tiles.gd")
const SHADER := preload("res://addons/pbr_material_generator/shaders/wang_tiling.gdshader")

var _albedo: Texture2D
var _tile_set := {}


func get_title() -> String:
	return "Wang tiles"


func get_tile_set() -> Dictionary:
	return _tile_set


func make_material(textures: Dictionary, tiles: int, _floor_size := 1.0) -> Material:
	var albedo: Texture2D = textures.get(Stage.ALBEDO)
	if albedo == null:
		return null
	if albedo != _albedo:
		var image := albedo.get_image()
		_tile_set = {} if image == null or image.is_empty() else WangTiles.build(image)
		_albedo = albedo
	if _tile_set.is_empty():
		return null
	var side: int = _tile_set[WangTiles.SIDE]
	var offsets := PackedVector2Array()
	for offset: Vector2i in _tile_set[WangTiles.OFFSETS]:
		offsets.append(Vector2(offset) / side)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"albedo_texture", albedo)
	material.set_shader_parameter(&"has_normal", textures.has(Stage.NORMAL))
	material.set_shader_parameter(&"normal_texture", textures.get(Stage.NORMAL))
	material.set_shader_parameter(&"has_orm", textures.has(Stage.ORM))
	material.set_shader_parameter(&"orm_texture", textures.get(Stage.ORM))
	material.set_shader_parameter(&"cuts", ImageTexture.create_from_image(_tile_set[WangTiles.CUTS]))
	material.set_shader_parameter(&"cut_size", side)
	material.set_shader_parameter(&"tiles", float(tiles))
	material.set_shader_parameter(&"layer_offsets", offsets)
	return material
