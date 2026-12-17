@tool
extends RefCounted


func get_title() -> String:
	return "Mode"


func make_material(_textures: Dictionary, _tiles: int, _floor_size := 1.0) -> Material:
	return null
