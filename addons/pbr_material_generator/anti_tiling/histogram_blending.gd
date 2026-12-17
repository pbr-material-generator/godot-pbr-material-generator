@tool
extends "res://addons/pbr_material_generator/anti_tiling/shader_mode.gd"

const HistogramTransform := preload("res://addons/pbr_material_generator/core/histogram_transform.gd")

const ANISOTROPY_SETTING := "rendering/textures/default_filters/anisotropic_filtering_level"
const DEFAULT_ANISOTROPY_LEVEL := 2
const CACHED_MAPS := 2

var _sources: Array[Texture2D] = []
var _transforms: Array[Dictionary] = []


func get_title() -> String:
	return "Hex-tiling, histogram-preserving blend"


func get_defines() -> PackedStringArray:
	return PackedStringArray(["HEX_TILING", "HISTOGRAM_PRESERVING"])


func make_material(textures: Dictionary, tiles: int, floor_size := 1.0) -> Material:
	var material: ShaderMaterial = super(textures, tiles, floor_size)
	var level: int = ProjectSettings.get_setting(ANISOTROPY_SETTING, DEFAULT_ANISOTROPY_LEVEL)
	material.set_shader_parameter(&"max_anisotropy", float(1 << level))
	if textures.has(Stage.ALBEDO):
		var albedo := _transform(textures[Stage.ALBEDO], true, true)
		var axes: Basis = albedo[HistogramTransform.AXES]
		material.set_shader_parameter(&"albedo_texture", albedo[HistogramTransform.GAUSSIAN])
		material.set_shader_parameter(&"albedo_lut", albedo[HistogramTransform.LUT])
		material.set_shader_parameter(&"albedo_mean", albedo[HistogramTransform.MEAN])
		material.set_shader_parameter(&"albedo_axis_x", axes.x)
		material.set_shader_parameter(&"albedo_axis_y", axes.y)
		material.set_shader_parameter(&"albedo_axis_z", axes.z)
	if textures.has(Stage.ORM):
		var orm := _transform(textures[Stage.ORM], false, false)
		material.set_shader_parameter(&"orm_texture", orm[HistogramTransform.GAUSSIAN])
		material.set_shader_parameter(&"orm_lut", orm[HistogramTransform.LUT])
	return material


func _transform(texture: Texture2D, decorrelate: bool, srgb: bool) -> Dictionary:
	var index := _sources.find(texture)
	if index >= 0:
		return _transforms[index]
	var transform := HistogramTransform.build(texture.get_image(), decorrelate, srgb)
	transform[HistogramTransform.GAUSSIAN] = ImageTexture.create_from_image(transform[HistogramTransform.GAUSSIAN])
	transform[HistogramTransform.LUT] = ImageTexture.create_from_image(transform[HistogramTransform.LUT])
	_sources.append(texture)
	_transforms.append(transform)
	if _sources.size() > CACHED_MAPS:
		_sources.pop_front()
		_transforms.pop_front()
	return transform
