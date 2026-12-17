@tool
extends ScrollContainer

var _by_pointer := false


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	vertical_scroll_mode = SCROLL_MODE_RESERVE
	follow_focus = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:
		get_viewport().gui_focus_changed.connect(_on_focus_changed)
	elif what == NOTIFICATION_EXIT_TREE:
		get_viewport().gui_focus_changed.disconnect(_on_focus_changed)


func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		_by_pointer = button.pressed or button.button_mask != 0
	elif (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		_by_pointer = false


func _on_focus_changed(control: Control) -> void:
	if _by_pointer or not is_ancestor_of(control):
		return
	var section := control as FoldableContainer
	if section == null:
		ensure_control_visible(control)
	else:
		_show_band(section, title_height(section))


static func title_height(section: FoldableContainer) -> float:
	if not section.folded:
		for child: Node in section.get_children():
			var content := child as Control
			if content != null and content.visible:
				return content.position.y
	return section.size.y


func _show_band(control: Control, height: float) -> void:
	var top := control.get_global_rect().position.y - get_global_rect().position.y
	if top < 0.0:
		scroll_vertical += floori(top)
	elif top + height > size.y:
		scroll_vertical += ceili(top + height - size.y)
