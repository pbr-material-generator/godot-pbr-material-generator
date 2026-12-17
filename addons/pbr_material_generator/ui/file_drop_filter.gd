@tool
extends RefCounted

var _window: Window
var _claim: Callable
var _handlers: Array[Dictionary] = []


func _init(window: Window, claim: Callable) -> void:
	_window = window
	_claim = claim
	for connection: Dictionary in window.files_dropped.get_connections():
		window.files_dropped.disconnect(connection.callable)
		_handlers.append(connection)
	window.files_dropped.connect(_on_files_dropped)


func release() -> void:
	if is_instance_valid(_window) and _window.files_dropped.is_connected(_on_files_dropped):
		_window.files_dropped.disconnect(_on_files_dropped)
		for connection: Dictionary in _handlers:
			var handler: Callable = connection.callable
			if handler.is_valid() and not _window.files_dropped.is_connected(handler):
				_window.files_dropped.connect(handler, connection.flags)
	_handlers.clear()


func _on_files_dropped(files: PackedStringArray) -> void:
	if _claim.call(files):
		return
	for connection: Dictionary in _handlers:
		var handler: Callable = connection.callable
		if not handler.is_valid():
			continue
		if connection.flags & CONNECT_DEFERRED:
			handler.call_deferred(files)
		else:
			handler.call(files)
