@tool
extends EditorPlugin

const GeneratorDock := preload("res://addons/pbr_material_generator/ui/generator_dock.gd")
const Pipeline := preload("res://addons/pbr_material_generator/pipeline/pipeline.gd")
const StageList := preload("res://addons/pbr_material_generator/stages/stage_list.gd")

const WORKING_SIZE := 512

var _dock: GeneratorDock


func _enter_tree() -> void:
	var pipeline := Pipeline.new(EditorInterface.get_base_control(), StageList.create(), WORKING_SIZE)
	_dock = GeneratorDock.new()
	_dock.setup(pipeline, get_undo_redo())
	add_dock(_dock)


func _exit_tree() -> void:
	if is_instance_valid(_dock):
		remove_dock(_dock)
		_dock.queue_free()
	_dock = null
