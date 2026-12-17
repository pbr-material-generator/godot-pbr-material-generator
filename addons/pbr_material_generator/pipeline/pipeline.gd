@tool
extends RefCounted

signal stage_computed(index: int, msec: float)
signal stage_failed(index: int)
signal update_finished

const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")

const SOURCE_INDEX := -1
const MISSING_INDEX := -2
const USEC_PER_MSEC := 1000.0

var _host: Node
var _working_size: int
var _stages: Array[Stage] = []
var _producers: Array[PackedInt32Array] = []
var _source: Image
var _source_version := 0
var _outputs: Array[Image] = []
var _snapshots: Array[Dictionary] = []
var _consumed: Array[Array] = []
var _update_requested := false
var _updating := false


func _init(host: Node, stages: Array[Stage], working_size := Stage.FULL_RESOLUTION) -> void:
	_host = host
	_working_size = working_size
	if working_size < 0:
		push_error("Pipeline: working size %d is negative" % working_size)
	_stages = stages
	var problem := check_wiring(stages)
	if not problem.is_empty():
		push_error("Pipeline: " + problem)
	_producers = _find_producers(stages)
	_outputs.resize(stages.size())
	_snapshots.resize(stages.size())
	_consumed.resize(stages.size())


static func check_wiring(stages: Array[Stage]) -> String:
	var producers := _find_producers(stages)
	for index: int in stages.size():
		var inputs := stages[index].get_inputs()
		if inputs.is_empty():
			return "%s reads no image" % stages[index].get_title()
		for position: int in inputs.size():
			if producers[index][position] == MISSING_INDEX:
				return "%s reads %s, which no earlier stage writes" % [stages[index].get_title(), inputs[position]]
	return ""


func get_stage_count() -> int:
	return _stages.size()


func get_stage(index: int) -> Stage:
	return _stages[index]


func get_host() -> Node:
	return _host


func get_source() -> Image:
	return _source


func get_output(index: int) -> Image:
	return _outputs[index]


func is_updating() -> bool:
	return _updating


func set_source(image: Image) -> void:
	_source = image
	_source_version += 1
	_consumed.fill([])
	if image == null:
		_outputs.fill(null)


func request_update() -> void:
	_update_requested = true
	if _updating:
		return
	_updating = true
	while _update_requested:
		_update_requested = false
		await _update()
	_updating = false
	update_finished.emit()


func _update() -> void:
	if _source == null:
		return
	for index: int in _stages.size():
		if _update_requested or not _host_is_ready():
			return
		var stage := _stages[index]
		var snapshot := stage.get_snapshot()
		var inputs := _gather_inputs(index)
		if _is_current(index, snapshot, inputs):
			continue
		if inputs.has(null):
			_fail(index)
			continue
		var started := Time.get_ticks_usec()
		var source_version := _source_version
		var output: Image
		if not stage.enabled and stage.can_disable():
			output = inputs[0]
		else:
			@warning_ignore("redundant_await")
			output = await stage.apply(_host, inputs, _working_size)
		if _source == null:
			return
		if output == null:
			_fail(index)
			continue
		_outputs[index] = output
		_snapshots[index] = snapshot
		if source_version == _source_version:
			_consumed[index] = inputs.duplicate()
		else:
			_consumed[index] = []
		stage_computed.emit(index, (Time.get_ticks_usec() - started) / USEC_PER_MSEC)


func _gather_inputs(index: int) -> Array[Image]:
	var inputs: Array[Image] = []
	for producer: int in _producers[index]:
		if producer == SOURCE_INDEX:
			inputs.append(_source)
		elif producer == MISSING_INDEX:
			inputs.append(null)
		else:
			inputs.append(_outputs[producer])
	return inputs


func _is_current(index: int, snapshot: Dictionary, inputs: Array[Image]) -> bool:
	if _outputs[index] == null or snapshot != _snapshots[index]:
		return false
	var consumed: Array = _consumed[index]
	if consumed.size() != inputs.size():
		return false
	for position: int in inputs.size():
		if not is_same(inputs[position], consumed[position]):
			return false
	return true


func _fail(index: int) -> void:
	_outputs[index] = null
	_consumed[index] = []
	stage_failed.emit(index)


func _host_is_ready() -> bool:
	return is_instance_valid(_host) and _host.is_inside_tree()


static func _find_producers(stages: Array[Stage]) -> Array[PackedInt32Array]:
	var latest_writer := {Stage.SOURCE: SOURCE_INDEX}
	var producers: Array[PackedInt32Array] = []
	for index: int in stages.size():
		var row := PackedInt32Array()
		for input_name: StringName in stages[index].get_inputs():
			row.append(latest_writer.get(input_name, MISSING_INDEX))
		producers.append(row)
		latest_writer[stages[index].get_output()] = index
	return producers
