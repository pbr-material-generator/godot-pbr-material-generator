@tool
extends RefCounted

signal values_applied(indices: PackedInt32Array)
signal source_applied(state: SourceState)

const Pipeline := preload("res://addons/pbr_material_generator/pipeline/pipeline.gd")


class SourceState:
	extends RefCounted
	const KEEP_TILES := 0
	var image: Image
	var path := ""
	var material_name := ""
	var origin := ""
	var license := ""
	var tiles := KEEP_TILES
	var values := {}


var _pipeline: Pipeline
var _undo_redo: Object


func _init(pipeline: Pipeline, undo_redo: Object) -> void:
	_pipeline = pipeline
	_undo_redo = undo_redo


func record(action_name: String, before: Dictionary, after: Dictionary) -> void:
	if before == after:
		return
	_commit(action_name, &"_apply", before.duplicate(true), after.duplicate(true), false)


func open(action_name: String, before: SourceState, after: SourceState) -> void:
	_commit(action_name, &"_apply_source", before, after, true)


func current_values() -> Dictionary:
	var values := {}
	for index: int in _pipeline.get_stage_count():
		values[index] = _pipeline.get_stage(index).get_snapshot()
	return values


func change(action_name: String, after: Dictionary) -> void:
	var before := {}
	for index: int in after:
		var stage := _pipeline.get_stage(index)
		var values := {}
		for property_name: StringName in after[index]:
			values[property_name] = stage.get(property_name)
		before[index] = values
	if before == after:
		return
	_commit(action_name, &"_apply", before.duplicate(true), after.duplicate(true), true)


func _commit(action_name: String, method: StringName, before: Variant, after: Variant, execute: bool) -> void:
	if _undo_redo is EditorUndoRedoManager:
		var manager := _undo_redo as EditorUndoRedoManager
		manager.create_action(action_name, UndoRedo.MERGE_DISABLE, self, false, false)
		manager.add_do_method(self, method, after)
		manager.add_undo_method(self, method, before)
		manager.commit_action(execute)
	else:
		var undo_redo := _undo_redo as UndoRedo
		undo_redo.create_action(action_name)
		undo_redo.add_do_method(Callable(self, method).bind(after))
		undo_redo.add_undo_method(Callable(self, method).bind(before))
		undo_redo.commit_action(execute)


func _apply(values: Dictionary) -> void:
	values_applied.emit(_set_values(values))


func _apply_source(state: SourceState) -> void:
	_set_values(state.values)
	source_applied.emit(state)


func _set_values(values: Dictionary) -> PackedInt32Array:
	var indices := PackedInt32Array()
	for index: int in values:
		var stage := _pipeline.get_stage(index)
		for property_name: StringName in values[index]:
			stage.set(property_name, values[index][property_name])
		indices.append(index)
	return indices
