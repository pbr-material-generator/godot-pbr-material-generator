@tool
extends "res://addons/pbr_material_generator/anti_tiling/shader_mode.gd"


func get_title() -> String:
	return "Triplanar hex-tiling"


func get_defines() -> PackedStringArray:
	return PackedStringArray(["TRIPLANAR", "HEX_TILING"])
