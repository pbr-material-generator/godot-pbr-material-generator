@tool
extends FoldableContainer

const METADATA_SECTION := "pbr_material_generator"

var _store: Object
var _key := ""


func _init(heading := "") -> void:
	set_heading(heading)
	title_text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func set_heading(heading: String) -> void:
	title = heading
	accessibility_name = heading


func remember(key: String, folded_by_default: bool, store: Object = editor_store()) -> void:
	_key = key
	_store = store
	var kept: Variant = null if store == null else store.get_project_metadata(METADATA_SECTION, key, folded_by_default)
	folded = kept if kept is bool else folded_by_default
	if store != null and not folding_changed.is_connected(_keep_folded):
		folding_changed.connect(_keep_folded)


static func editor_store() -> Object:
	return EditorInterface.get_editor_settings() if Engine.is_editor_hint() else null


func _keep_folded(folded_now: bool) -> void:
	_store.set_project_metadata(METADATA_SECTION, _key, folded_now)
