@tool
extends RefCounted

const Mode := preload("res://addons/pbr_material_generator/anti_tiling/mode.gd")

const MODE_SCRIPTS: Array[Script] = [
	preload("res://addons/pbr_material_generator/anti_tiling/plain_tiling.gd"),
	preload("res://addons/pbr_material_generator/anti_tiling/hex_tiling.gd"),
	preload("res://addons/pbr_material_generator/anti_tiling/hex_tiling_albedo_normal.gd"),
	preload("res://addons/pbr_material_generator/anti_tiling/hex_tiling_single_read.gd"),
	preload("res://addons/pbr_material_generator/anti_tiling/histogram_blending.gd"),
	preload("res://addons/pbr_material_generator/anti_tiling/triplanar.gd"),
	preload("res://addons/pbr_material_generator/anti_tiling/triplanar_hex_tiling.gd"),
	preload("res://addons/pbr_material_generator/anti_tiling/wang_tiling.gd"),
]


static func create() -> Array[Mode]:
	var modes: Array[Mode] = []
	for script: Script in MODE_SCRIPTS:
		modes.append(script.new())
	return modes
