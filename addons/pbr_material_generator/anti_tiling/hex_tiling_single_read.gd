@tool
extends "res://addons/pbr_material_generator/anti_tiling/shader_mode.gd"


func get_title() -> String:
	return "One read, rotation per cell"


func get_defines() -> PackedStringArray:
	return PackedStringArray(["HEX_TILING", "HEX_SINGLE_READ"])
