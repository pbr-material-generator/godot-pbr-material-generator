@tool
extends Resource

const Worker := preload("res://addons/pbr_material_generator/pipeline/worker.gd")

const SOURCE := &"source"
const ALBEDO := &"albedo"
const HEIGHT := &"height"
const NORMAL := &"normal"
const ORM := &"orm"
const FULL_RESOLUTION := 0

@export_storage var enabled := true


func get_title() -> String:
	return "Stage"


func get_inputs() -> Array[StringName]:
	return [ALBEDO]


func get_output() -> StringName:
	return ALBEDO


func apply(_host: Node, inputs: Array[Image], _working_size: int) -> Image:
	return inputs[0]


func can_disable() -> bool:
	var inputs := get_inputs()
	return not inputs.is_empty() and inputs[0] == get_output()


func get_parameters() -> Array[Dictionary]:
	var parameters: Array[Dictionary] = []
	for property: Dictionary in get_property_list():
		var usage: int = property["usage"]
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_EDITOR) != 0:
			parameters.append(property)
	return parameters


func get_snapshot() -> Dictionary:
	var snapshot := {}
	for property: Dictionary in get_property_list():
		var usage: int = property["usage"]
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_STORAGE) != 0:
			var property_name: StringName = property["name"]
			snapshot[property_name] = get(property_name)
	return snapshot.duplicate(true)
