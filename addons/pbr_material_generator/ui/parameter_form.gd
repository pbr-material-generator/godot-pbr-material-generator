@tool
extends VBoxContainer

signal parameter_changed(property_name: StringName)
signal parameter_committed(stage: Stage, property_name: StringName, old_value: Variant, new_value: Variant)

enum Kind { NUMBER, TOGGLE, CHOICE, READ_ONLY }

const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")
const ParameterText := preload("res://addons/pbr_material_generator/ui/parameter_text.gd")
const InspectorSection := preload("res://addons/pbr_material_generator/ui/inspector_section.gd")

const FLOAT_STEP_WITHOUT_HINT := 0.001
const INT_STEP_WITHOUT_HINT := 1.0
const RANGE_STEP_POSITION := 2
const RANGE_OR_GREATER := "or_greater"
const RANGE_OR_LESS := "or_less"
const RANGE_EXP := "exp"
const RANGE_HIDE_SLIDER := "hide_slider"
const RANGE_RADIANS_AS_DEGREES := "radians_as_degrees"
const RANGE_DEGREES := "degrees"
const RANGE_SUFFIX := "suffix:"
const DEGREES_SUFFIX := "°"
const SUFFIX_SEPARATOR := " "
const ENUM_VALUE_SEPARATOR := ":"
const UNKNOWN_FLAG_FORMAT := "ignores \"%s\" in its range"
const NO_CONTROL_FORMAT := "has no control for a %s with export hint %d \"%s\", so it shows read-only"
const WARNING_FORMAT := "PBR Material Generator: stage %s, parameter %s %s."
const GROUPS_START_FOLDED := true
const GROUP_KEY_FORMAT := "group/%s/%s"
const NO_PARAMETERS_TEXT := "No parameters."
const REVERT_ICON := &"ReloadSmall"
const EDITOR_ICONS := &"EditorIcons"
const REVERT_TEXT_WITHOUT_ICON := "Revert"
const REVERT_NAME_FORMAT := "Revert %s"
const REVERT_HINT_FORMAT := "Revert to %s"
const ON_TEXT := "On"
const OFF_TEXT := "Off"
const READ_ONLY_REASON := "Read-only: the dock has no control for this kind of parameter."
const HELP_SEPARATOR := "\n"
const TOOLTIP_LINE_LENGTH := 80


class Field:
	var name: StringName
	var label := ""
	var group := ""
	var subgroup := ""
	var kind: Kind = Kind.READ_ONLY
	var value: Variant
	var default_value: Variant
	var integer := false
	var min_value := 0.0
	var max_value := 1.0
	var step := FLOAT_STEP_WITHOUT_HINT
	var allow_greater := false
	var allow_lesser := false
	var exp_edit := false
	var hide_slider := false
	var radians_as_degrees := false
	var suffix := ""
	var choices := PackedStringArray()
	var choice_values := []
	var unsupported := PackedStringArray()
	var doc := ""
	var read_only_reason := ""


static var _reported := {}

var _pending_stage: Stage
var _pending_field: Field
var _pending_old: Variant
var _dragging: Field
var _reverts: Dictionary[Field, Button] = {}


func build(stage: Stage) -> void:
	_commit()
	_dragging = null
	_reverts.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var fields := describe(stage)
	if fields.is_empty():
		var empty := Label.new()
		empty.text = NO_PARAMETERS_TEXT
		add_child(empty)
		return
	var stage_key := (stage.get_script() as Script).resource_path.get_file().get_basename()
	var group := ""
	var subgroup := ""
	var group_box: VBoxContainer = self
	var box: VBoxContainer = self
	for field: Field in fields:
		if field.group != group:
			group = field.group
			subgroup = ""
			group_box = self if group.is_empty() else _add_section(self, group, GROUP_KEY_FORMAT % [stage_key, group])
			box = group_box
		if field.subgroup != subgroup:
			subgroup = field.subgroup
			var subgroup_key := GROUP_KEY_FORMAT % [stage_key, group.path_join(subgroup)]
			box = group_box if subgroup.is_empty() else _add_section(group_box, subgroup, subgroup_key)
		box.add_child(_make_row(stage, field))
		_report(stage, field)


static func describe(stage: Stage) -> Array[Field]:
	var parameter_names := {}
	for parameter: Dictionary in stage.get_parameters():
		parameter_names[parameter["name"]] = true
	var fields: Array[Field] = []
	var style := ParameterText.name_style()
	var docs := ParameterText.read_docs(stage.get_script())
	var group := ""
	var group_prefix := ""
	var subgroup := ""
	var subgroup_prefix := ""
	for property: Dictionary in stage.get_property_list():
		var usage: int = property["usage"]
		var property_name: String = property["name"]
		if (usage & (PROPERTY_USAGE_CATEGORY | PROPERTY_USAGE_GROUP)) != 0:
			var is_group := (usage & PROPERTY_USAGE_GROUP) != 0
			group = property_name if is_group else ""
			group_prefix = property["hint_string"] if is_group else ""
			subgroup = ""
			subgroup_prefix = ""
		elif (usage & PROPERTY_USAGE_SUBGROUP) != 0:
			subgroup = property_name
			subgroup_prefix = property["hint_string"]
		elif parameter_names.has(property_name):
			var label := property_name
			if not subgroup.is_empty() and not subgroup_prefix.is_empty():
				if label.begins_with(subgroup_prefix):
					label = label.trim_prefix(subgroup_prefix)
				elif not subgroup_prefix.begins_with(label):
					subgroup = ""
					subgroup_prefix = ""
			if subgroup.is_empty() and not group.is_empty() and not group_prefix.is_empty():
				if label.begins_with(group_prefix):
					label = label.trim_prefix(group_prefix)
				elif not group_prefix.begins_with(label):
					group = ""
					group_prefix = ""
			var field := _make_field(stage, property, group, subgroup, ParameterText.label(label, style))
			field.doc = docs.get(property_name, "")
			fields.append(field)
	return fields


static func store_value(stage: Stage, field: Field, raw: Variant) -> void:
	_write(stage, field, stored_value(field, raw))


static func _write(stage: Stage, field: Field, value: Variant) -> void:
	stage.set(field.name, value)
	field.value = value


static func stored_value(field: Field, raw: Variant) -> Variant:
	match field.kind:
		Kind.NUMBER:
			if field.integer:
				return roundi(raw)
			if field.radians_as_degrees:
				return deg_to_rad(float(raw))
			return float(raw)
		Kind.TOGGLE:
			return bool(raw)
		Kind.CHOICE:
			if field.integer:
				return int(raw)
			return str(raw)
	return raw


static func shown_value(field: Field) -> Variant:
	return _shown(field, field.value)


static func is_default(field: Field) -> bool:
	if field.kind == Kind.READ_ONLY or field.default_value == null:
		return true
	if typeof(field.value) == TYPE_FLOAT:
		return is_equal_approx(field.value, float(field.default_value))
	return field.value == field.default_value


static func value_text(field: Field, value: Variant) -> String:
	match field.kind:
		Kind.TOGGLE:
			return ON_TEXT if value else OFF_TEXT
		Kind.CHOICE:
			var index := field.choice_values.find(value)
			return field.choices[index] if index >= 0 else str(value)
		Kind.NUMBER:
			if field.integer:
				return str(value) + field.suffix
			return String.num(float(_shown(field, value)), step_decimals(field.step)) + field.suffix
	return str(value)


static func _shown(field: Field, value: Variant) -> Variant:
	return rad_to_deg(value) if field.radians_as_degrees else value


static func _make_field(stage: Stage, property: Dictionary, group: String, subgroup: String, label: String) -> Field:
	var field := Field.new()
	field.name = StringName(property["name"])
	field.label = label
	field.group = group
	field.subgroup = subgroup
	field.value = stage.get(field.name)
	field.default_value = (stage.get_script() as Script).get_property_default_value(field.name)
	var type: int = property["type"]
	var hint: int = property["hint"]
	var hint_string: String = property["hint_string"]
	field.integer = type == TYPE_INT
	if type == TYPE_BOOL and hint == PROPERTY_HINT_NONE:
		field.kind = Kind.TOGGLE
	elif (type == TYPE_INT or type == TYPE_STRING) and hint == PROPERTY_HINT_ENUM:
		field.kind = Kind.CHOICE
		_read_choices(field, hint_string)
	elif (type == TYPE_INT or type == TYPE_FLOAT) and (hint == PROPERTY_HINT_NONE or hint == PROPERTY_HINT_RANGE):
		field.kind = Kind.NUMBER
		_read_range(field, hint, hint_string)
	else:
		field.unsupported.append(NO_CONTROL_FORMAT % [type_string(type), hint, hint_string])
		field.read_only_reason = READ_ONLY_REASON
	return field


static func tooltip(field: Field) -> String:
	return _join_help([field.label, ParameterText.wrap(field.doc, TOOLTIP_LINE_LENGTH),
			ParameterText.wrap(field.read_only_reason, TOOLTIP_LINE_LENGTH)])


static func description(field: Field) -> String:
	var value_text_of_read_only := str(field.value) if field.kind == Kind.READ_ONLY else ""
	return _join_help([value_text_of_read_only, field.read_only_reason, field.doc])


static func _join_help(parts: Array[String]) -> String:
	return HELP_SEPARATOR.join(parts.filter(func(part: String) -> bool: return not part.is_empty()))


static func _read_range(field: Field, hint: int, hint_string: String) -> void:
	field.step = INT_STEP_WITHOUT_HINT if field.integer else FLOAT_STEP_WITHOUT_HINT
	var parts := hint_string.split(",")
	if hint != PROPERTY_HINT_RANGE or parts.size() < RANGE_STEP_POSITION:
		field.min_value = 0.0
		field.max_value = 0.0
		field.allow_greater = true
		field.allow_lesser = true
		field.hide_slider = not field.integer
		return
	field.min_value = parts[0].to_float()
	field.max_value = parts[1].to_float()
	var degrees := false
	for index: int in range(RANGE_STEP_POSITION, parts.size()):
		var part := parts[index].strip_edges()
		if index == RANGE_STEP_POSITION and part.is_valid_float():
			field.step = part.to_float()
		elif part == RANGE_OR_GREATER:
			field.allow_greater = true
		elif part == RANGE_OR_LESS:
			field.allow_lesser = true
		elif part == RANGE_EXP:
			field.exp_edit = true
		elif part == RANGE_HIDE_SLIDER:
			field.hide_slider = true
		elif part == RANGE_RADIANS_AS_DEGREES and not field.integer:
			field.radians_as_degrees = true
		elif part == RANGE_DEGREES:
			degrees = true
		elif part.begins_with(RANGE_SUFFIX):
			field.suffix = SUFFIX_SEPARATOR + part.trim_prefix(RANGE_SUFFIX).strip_edges()
		else:
			field.unsupported.append(UNKNOWN_FLAG_FORMAT % part)
	if (degrees or field.radians_as_degrees) and field.suffix.is_empty():
		field.suffix = DEGREES_SUFFIX


static func _read_choices(field: Field, hint_string: String) -> void:
	var next_value := 0
	for item: String in hint_string.split(","):
		if not field.integer:
			field.choices.append(item)
			field.choice_values.append(item)
			continue
		var parts := item.split(ENUM_VALUE_SEPARATOR)
		if parts.size() > 1:
			next_value = parts[1].to_int()
		field.choices.append(parts[0])
		field.choice_values.append(next_value)
		next_value += 1


static func _report(stage: Stage, field: Field) -> void:
	if field.unsupported.is_empty():
		return
	var key := "%s:%s:%s" % [(stage.get_script() as Script).resource_path, field.name, "; ".join(field.unsupported)]
	if _reported.has(key):
		return
	_reported[key] = true
	push_warning(WARNING_FORMAT % [stage.get_title(), field.name, "; ".join(field.unsupported)])


static func _add_section(parent: Control, text: String, key: String) -> VBoxContainer:
	var section := InspectorSection.new(text)
	section.remember(key, GROUPS_START_FOLDED)
	var box := VBoxContainer.new()
	section.add_child(box)
	parent.add_child(section)
	return box


func _make_row(stage: Stage, field: Field) -> Control:
	var row := HBoxContainer.new()
	row.name = field.name
	var name_box := HBoxContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = field.label
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text = tooltip(field)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	name_box.add_child(label)
	row.add_child(name_box)
	var control := _make_control(stage, field)
	if field.kind != Kind.READ_ONLY and field.default_value != null:
		name_box.add_child(_make_revert(stage, field, control))
	control.accessibility_name = field.label
	control.accessibility_description = description(field)
	if field.kind == Kind.READ_ONLY:
		control.tooltip_text = label.tooltip_text
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _make_control(stage: Stage, field: Field) -> Control:
	match field.kind:
		Kind.NUMBER:
			var number := _make_number(field)
			number.value_changed.connect(_on_edited.bind(stage, field))
			number.connect(&"grabbed", _on_grabbed.bind(field))
			number.connect(&"ungrabbed", _on_ungrabbed.bind(field))
			number.connect(&"value_focus_entered", _on_value_focus_entered.bind(field))
			return number
		Kind.TOGGLE:
			var check := CheckBox.new()
			check.button_pressed = field.value
			check.toggled.connect(_on_edited.bind(stage, field))
			return check
		Kind.CHOICE:
			var options := OptionButton.new()
			for choice: String in field.choices:
				options.add_item(choice)
			options.select(field.choice_values.find(field.value))
			options.item_selected.connect(_on_choice_selected.bind(stage, field))
			return options
	var text := Label.new()
	text.text = str(field.value)
	return text


static func _make_number(field: Field) -> Range:
	var number: Range
	if Engine.is_editor_hint():
		var slider := EditorSpinSlider.new()
		slider.hide_slider = field.hide_slider
		slider.editing_integer = field.integer
		slider.suffix = field.suffix
		number = slider
	else:
		var spin_box := SpinBox.new()
		for signal_name: StringName in [&"grabbed", &"ungrabbed", &"value_focus_entered"]:
			spin_box.add_user_signal(signal_name)
		spin_box.suffix = field.suffix.strip_edges()
		number = spin_box
	number.min_value = field.min_value
	number.max_value = field.max_value
	number.step = field.step
	number.allow_greater = field.allow_greater
	number.allow_lesser = field.allow_lesser
	number.exp_edit = field.exp_edit
	number.value = shown_value(field)
	return number


func _make_revert(stage: Stage, field: Field, control: Control) -> Button:
	var revert := Button.new()
	revert.flat = true
	if Engine.is_editor_hint():
		revert.icon = EditorInterface.get_editor_theme().get_icon(REVERT_ICON, EDITOR_ICONS)
	else:
		revert.text = REVERT_TEXT_WITHOUT_ICON
	var hint := REVERT_HINT_FORMAT % value_text(field, field.default_value)
	revert.tooltip_text = hint
	revert.accessibility_name = REVERT_NAME_FORMAT % field.label
	revert.accessibility_description = hint
	revert.visible = not is_default(field)
	revert.pressed.connect(_on_revert_pressed.bind(stage, field, control, revert))
	_reverts[field] = revert
	return revert


static func _show_value(control: Control, field: Field) -> void:
	match field.kind:
		Kind.NUMBER:
			(control as Range).set_value_no_signal(shown_value(field))
		Kind.TOGGLE:
			(control as BaseButton).set_pressed_no_signal(field.value)
		Kind.CHOICE:
			(control as OptionButton).select(field.choice_values.find(field.value))


static func _focus_target(control: Control) -> Control:
	return (control as SpinBox).get_line_edit() if control is SpinBox else control


func _on_edited(raw: Variant, stage: Stage, field: Field) -> void:
	_begin_edit(stage, field)
	store_value(stage, field, raw)
	_end_edit(field)


func _begin_edit(stage: Stage, field: Field) -> void:
	if _pending_field != field:
		_commit()
		_pending_stage = stage
		_pending_field = field
		_pending_old = stage.get(field.name)


func _end_edit(field: Field) -> void:
	if _reverts.has(field):
		_reverts[field].visible = not is_default(field)
	parameter_changed.emit(field.name)
	if _dragging != field:
		_commit()


func _on_revert_pressed(stage: Stage, field: Field, control: Control, revert: Button) -> void:
	if revert.has_focus():
		_focus_target(control).grab_focus()
	_begin_edit(stage, field)
	_write(stage, field, field.default_value)
	_end_edit(field)
	_show_value(control, field)


func _commit() -> void:
	if _pending_field == null:
		return
	var stage := _pending_stage
	var property_name := _pending_field.name
	var old_value: Variant = _pending_old
	_pending_stage = null
	_pending_field = null
	_pending_old = null
	var new_value: Variant = stage.get(property_name)
	if new_value != old_value:
		parameter_committed.emit(stage, property_name, old_value, new_value)


func _on_grabbed(field: Field) -> void:
	_commit()
	_dragging = field


func _on_ungrabbed(field: Field) -> void:
	if _dragging != field:
		return
	_dragging = null
	_commit.call_deferred()


func _on_value_focus_entered(field: Field) -> void:
	if _dragging == field:
		_dragging = null


func _on_choice_selected(index: int, stage: Stage, field: Field) -> void:
	_on_edited(field.choice_values[index], stage, field)
