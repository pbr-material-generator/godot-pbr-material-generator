@tool
extends RefCounted

const NAMES: PackedStringArray = ["Stone", "Wood", "Brick", "Fabric", "Hand painted"]
const RECIPES: Array[Resource] = [
	preload("res://addons/pbr_material_generator/presets/stone.tres"),
	preload("res://addons/pbr_material_generator/presets/wood.tres"),
	preload("res://addons/pbr_material_generator/presets/brick.tres"),
	preload("res://addons/pbr_material_generator/presets/fabric.tres"),
	preload("res://addons/pbr_material_generator/presets/hand_painted.tres"),
]
