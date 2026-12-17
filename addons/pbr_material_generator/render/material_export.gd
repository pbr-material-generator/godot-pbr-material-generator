@tool
extends RefCounted

const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")
const LargeExport := preload("res://addons/pbr_material_generator/render/large_export.gd")
const ApplyMaterial := preload("res://addons/pbr_material_generator/ui/apply_material.gd")
const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const QUANTIZE_SHADER := preload("res://addons/pbr_material_generator/shaders/byte_quantize.gdshader")

enum CompressMode { LOSSLESS = 0, VRAM_COMPRESSED = 2 }
enum NormalMapMode { DETECT = 0, ENABLE = 1, DISABLE = 2 }

const MAPS: Array[StringName] = [Stage.ALBEDO, Stage.NORMAL, Stage.ORM, Stage.HEIGHT]
const MATERIAL_MAPS: Array[StringName] = [Stage.ALBEDO, Stage.NORMAL, Stage.ORM]
const MAP_FILE_FORMAT := "%s_%s.png"
const MATERIAL_FILE_FORMAT := "%s.tres"
const IMPORT_EXTENSION := ".import"
const IMPORTER := "texture"
const IMPORTED_TYPE := "CompressedTexture2D"
const REMAP_SECTION := "remap"
const PARAMS_SECTION := "params"
const IMPORT_TIMEOUT_MSEC := 120000
const STREAMED_IMPORTER := "streamed_texture_2d"
const STREAMED_TYPE := "StreamedTexture2D"
const STREAMED_MAPS: Array[StringName] = [Stage.ALBEDO, Stage.NORMAL, Stage.ORM]
const STREAMING_VERSION := Vector2i(4, 8)
const STREAMING_SETTING := "rendering/textures/streaming/enabled"
const RENDERING_METHOD_SETTING := "rendering/renderer/rendering_method"
const COMPATIBILITY_METHOD := "gl_compatibility"
const STREAMING_DEFINE := "WRITE_STREAMING_LOD"
const INCLUDE_DIRECTIVE := "#include"


static func map_paths(folder: String, base_name: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for map_name: StringName in MAPS:
		paths.append(folder.path_join(MAP_FILE_FORMAT % [base_name, map_name]))
	return paths


static func material_path(folder: String, base_name: String) -> String:
	return folder.path_join(MATERIAL_FILE_FORMAT % base_name)


static func file_paths(folder: String, base_name: String) -> PackedStringArray:
	var paths := map_paths(folder, base_name)
	paths.append(material_path(folder, base_name))
	return paths


static func streaming_supported(version: Dictionary) -> bool:
	return Vector2i(version.get("major", 0), version.get("minor", 0)) == STREAMING_VERSION


static func streaming_active() -> bool:
	if not streaming_supported(Engine.get_version_info()) or not ProjectSettings.get_setting(STREAMING_SETTING, false):
		return false
	return ProjectSettings.get_setting_with_override(RENDERING_METHOD_SETTING) != COMPATIBILITY_METHOD


static func streams(map_name: StringName, directx_normals: bool, streaming: bool) -> bool:
	return streaming and STREAMED_MAPS.has(map_name) and not (map_name == Stage.NORMAL and directx_normals)


static func import_params(map_name: StringName, directx_normals: bool, streamed := false) -> Dictionary:
	if streamed:
		return {"compress/normal_map": NormalMapMode.ENABLE if map_name == Stage.NORMAL else NormalMapMode.DISABLE}
	var params := {
		"compress/mode": CompressMode.VRAM_COMPRESSED,
		"compress/normal_map": NormalMapMode.DISABLE,
		"process/normal_map_invert_y": false,
		"mipmaps/generate": true,
		"detect_3d/compress_to": 0,
	}
	match map_name:
		Stage.NORMAL:
			params["compress/normal_map"] = NormalMapMode.ENABLE
			params["process/normal_map_invert_y"] = directx_normals
		Stage.HEIGHT:
			params["compress/mode"] = CompressMode.LOSSLESS
	return params


static func write_import_file(png_path: String, params: Dictionary, streamed := false) -> Error:
	var import_path := png_path + IMPORT_EXTENSION
	var importer := STREAMED_IMPORTER if streamed else IMPORTER
	var config := ConfigFile.new()
	if FileAccess.file_exists(import_path) and config.load(import_path) != OK:
		config = ConfigFile.new()
	if config.get_value(REMAP_SECTION, "importer", importer) != importer and config.has_section(PARAMS_SECTION):
		config.erase_section(PARAMS_SECTION)
	config.set_value(REMAP_SECTION, "importer", importer)
	config.set_value(REMAP_SECTION, "type", STREAMED_TYPE if streamed else IMPORTED_TYPE)
	for key: String in params:
		config.set_value(PARAMS_SECTION, key, params[key])
	return config.save(import_path)


static func file_image(host: Node, map: Image, map_name: StringName) -> Image:
	var source := map
	if map.is_compressed() or map.has_mipmaps():
		source = map.duplicate() as Image
		if source.is_compressed():
			source.decompress()
		source.clear_mipmaps()
	var image: Image = await FilterPass.run(host, source, QUANTIZE_SHADER, {}, false)
	if image != null:
		image.convert(LargeExport.format_of(map_name))
	return image


static func export_maps(host: Node, maps: Dictionary, folder: String, base_name: String, directx_normals: bool,
		streaming := streaming_active()) -> Dictionary:
	var problem := ""
	if not DirAccess.dir_exists_absolute(folder):
		problem = "the folder %s does not exist" % folder
	for map_name: StringName in MAPS:
		var map: Image = maps.get(map_name)
		if problem.is_empty() and (map == null or map.is_empty()):
			problem = "the %s map is missing" % map_name
	if not problem.is_empty():
		return {"files": PackedStringArray(), "error": problem}
	var images: Array[Image] = []
	for map_name: StringName in MAPS:
		var image: Image = await file_image(host, maps[map_name], map_name)
		if image == null:
			return {"files": PackedStringArray(), "error": "the %s map did not render" % map_name}
		images.append(image)
	var paths := map_paths(folder, base_name)
	var results: Array[Error] = []
	results.resize(MAPS.size())
	var save_map := func(index: int) -> void:
		results[index] = images[index].save_png(paths[index])
	var group := WorkerThreadPool.add_group_task(save_map, MAPS.size())
	var tree := Engine.get_main_loop() as SceneTree
	while not WorkerThreadPool.is_group_task_completed(group):
		await tree.process_frame
	WorkerThreadPool.wait_for_group_task_completion(group)
	var written := PackedStringArray()
	var error := ""
	for index: int in MAPS.size():
		var result := results[index]
		if result == OK:
			var streamed := streams(MAPS[index], directx_normals, streaming)
			result = write_import_file(paths[index], import_params(MAPS[index], directx_normals, streamed), streamed)
		if result == OK:
			written.append(paths[index])
		elif error.is_empty():
			error = "could not write %s (%s)" % [paths[index], error_string(result)]
	return {"files": written, "error": error}


static func wait_for_import(filesystem: EditorFileSystem, paths: PackedStringArray) -> bool:
	var reimported := {}
	var changed := [false]
	var on_reimported := func(files: PackedStringArray) -> void:
		for file: String in files:
			reimported[file] = true
	var on_changed := func() -> void: changed[0] = true
	filesystem.resources_reimported.connect(on_reimported)
	filesystem.filesystem_changed.connect(on_changed)
	filesystem.scan()
	var tree := Engine.get_main_loop() as SceneTree
	var started := Time.get_ticks_msec()
	var done := false
	while not done and Time.get_ticks_msec() - started < IMPORT_TIMEOUT_MSEC:
		await tree.process_frame
		var all_reimported := true
		var all_exist := true
		for path: String in paths:
			all_reimported = all_reimported and reimported.has(path)
			all_exist = all_exist and ResourceLoader.exists(path)
		done = all_reimported or (changed[0] and not filesystem.is_scanning() and all_exist)
	filesystem.resources_reimported.disconnect(on_reimported)
	filesystem.filesystem_changed.disconnect(on_changed)
	return done


static func save_material(folder: String, base_name: String, tiles: int) -> String:
	var paths := map_paths(folder, base_name)
	var textures: Array[Texture2D] = []
	for map_name: StringName in MATERIAL_MAPS:
		var map_path := paths[MAPS.find(map_name)]
		var texture := ResourceLoader.load(map_path, "", ResourceLoader.CACHE_MODE_REPLACE) as Texture2D
		if texture == null:
			return "could not load %s" % map_path
		textures.append(texture)
	var material := material_for(textures, tiles)
	var path := material_path(folder, base_name)
	var result := ResourceSaver.save(material, path)
	if result != OK:
		return "could not write %s (%s)" % [path, error_string(result)]
	return ""


static func material_for(textures: Array[Texture2D], tiles := 1) -> ShaderMaterial:
	var material := ApplyMaterial.material_from_textures(textures[0], textures[1], textures[2], tiles)
	if uses_streaming(textures, Engine.get_version_info()):
		material.shader = streaming_shader()
	return material


static func uses_streaming(textures: Array[Texture2D], version: Dictionary) -> bool:
	return streaming_supported(version) and textures.any(
			func(texture: Texture2D) -> bool: return texture != null and texture.is_class(STREAMED_TYPE))


static func streaming_shader_code() -> String:
	var code := ApplyMaterial.SHADER.code
	return code.insert(code.find(INCLUDE_DIRECTIVE), "#define %s\n" % STREAMING_DEFINE)


static func streaming_shader() -> Shader:
	var shader := Shader.new()
	shader.code = streaming_shader_code()
	return shader
