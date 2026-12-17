@tool
extends "res://addons/pbr_material_generator/anti_tiling/shader_mode.gd"


func get_title() -> String:
	return "Hex-tiling, albedo and normal only"


func get_defines() -> PackedStringArray:
	return PackedStringArray(["HEX_TILING", "HEX_ALBEDO_NORMAL_ONLY"])
