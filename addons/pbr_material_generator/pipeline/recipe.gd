@tool
extends Resource

const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")

const ENABLED := &"enabled"
const NUMBER_TYPES: Array[int] = [TYPE_INT, TYPE_FLOAT]
const DEFAULT_TILES := 1

@export var source_path := ""
@export var source_origin := ""
@export var source_license := ""
@export var stage_values: Dictionary = {}
@export var tiles := DEFAULT_TILES


static func stage_id(stage: Stage) -> String:
	return stage.get_script().resource_path.get_file().get_basename()


func capture(stages: Array[Stage]) -> void:
	stage_values = {}
	for stage: Stage in stages:
		var values := {}
		var snapshot := stage.get_snapshot()
		for property_name: StringName in snapshot:
			values[String(property_name)] = snapshot[property_name]
		stage_values[stage_id(stage)] = values


func capture_parameters(stages: Array[Stage]) -> void:
	capture(stages)
	for stage: Stage in stages:
		var allowed := _parameter_names(stage)
		var values: Dictionary = stage_values[stage_id(stage)]
		for key: String in values.keys():
			if not allowed.has(StringName(key)):
				values.erase(key)


func values_for(stages: Array[Stage], parameters_only := false) -> Dictionary:
	var values := {}
	for index: int in stages.size():
		var stage := stages[index]
		var defaults: Dictionary = (stage.get_script().new() as Stage).get_snapshot()
		var allowed: Array[StringName] = _parameter_names(stage) if parameters_only else _snapshot_names(defaults)
		var saved: Dictionary = stage_values.get(stage_id(stage), {})
		var stage_result := {}
		for property_name: StringName in allowed:
			stage_result[property_name] = _value_or_default(saved, property_name, defaults[property_name])
		values[index] = stage_result
	return values


static func apply_values(stages: Array[Stage], values: Dictionary) -> void:
	for index: int in values:
		var stage := stages[index]
		var stage_result: Dictionary = values[index]
		for property_name: StringName in stage_result:
			stage.set(property_name, stage_result[property_name])


static func _parameter_names(stage: Stage) -> Array[StringName]:
	var names: Array[StringName] = [ENABLED]
	for property: Dictionary in stage.get_parameters():
		names.append(StringName(property["name"]))
	return names


static func _snapshot_names(snapshot: Dictionary) -> Array[StringName]:
	var names: Array[StringName] = []
	for property_name: StringName in snapshot:
		names.append(property_name)
	return names


static func _value_or_default(saved: Dictionary, property_name: StringName, default: Variant) -> Variant:
	var key := String(property_name)
	if not saved.has(key):
		return default
	var value: Variant = saved[key]
	if typeof(value) == typeof(default):
		return value
	if NUMBER_TYPES.has(typeof(value)) and NUMBER_TYPES.has(typeof(default)):
		return type_convert(value, typeof(default))
	return default
