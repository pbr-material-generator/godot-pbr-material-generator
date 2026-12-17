@tool
extends RefCounted

const Pipeline := preload("res://addons/pbr_material_generator/pipeline/pipeline.gd")
const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")
const NormalStage := preload("res://addons/pbr_material_generator/stages/normal_stage.gd")
const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const SHADER := preload("res://addons/pbr_material_generator/shaders/hex_tile_export.gdshader")

enum Kind { COLOR, LINEAR, GRAY, NORMAL, WEIGHTS }

const MAX_SIZE := 16384
const MAPS: Array[StringName] = [Stage.ALBEDO, Stage.NORMAL, Stage.ORM, Stage.HEIGHT]
const WEIGHT_MAP := Stage.HEIGHT
const FILE_FORMAT := "%s_%s_%dx%d.png"
const HEADLESS_DISPLAY := "headless"
const AUTOMATIC := 0
const SAVE_MEMORY_BUDGET := 4.0 * 1024.0 * 1024.0 * 1024.0
const SAVE_BYTES_PER_PIXEL := 5.5


class Settings:
	extends RefCounted
	var size := Vector2i(4096, 4096)
	var repeats := 4.0
	var cells := 1.0
	var rotation := 1.0
	var random_seed := 0
	var directx_normals := false
	var chunk_size := 4096
	var parallel_saves := 0


static func check(settings: Settings) -> String:
	if settings == null:
		return "no settings"
	if settings.size.x < 1 or settings.size.y < 1 or settings.size.x > MAX_SIZE or settings.size.y > MAX_SIZE:
		return "the size must be between 1 and %d px on each side, got %s" % [MAX_SIZE, settings.size]
	if not settings.repeats > 0.0:
		return "the repeats must be above 0, got %s" % settings.repeats
	if not settings.cells > 0.0:
		return "the cells per texture must be above 0, got %s" % settings.cells
	if settings.rotation < 0.0 or settings.rotation > 1.0:
		return "the rotation must be between 0 and 1, got %s" % settings.rotation
	if settings.chunk_size < 1 or settings.chunk_size > MAX_SIZE:
		return "the chunk size must be between 1 and %d px, got %d" % [MAX_SIZE, settings.chunk_size]
	if settings.parallel_saves < AUTOMATIC or settings.parallel_saves > MAPS.size():
		return "the parallel saves must be between %d and %d, got %d" % [AUTOMATIC, MAPS.size(), settings.parallel_saves]
	return ""


static func parallel_saves_for(settings: Settings) -> int:
	if settings.parallel_saves != AUTOMATIC:
		return settings.parallel_saves
	var bytes_per_save := float(settings.size.x) * float(settings.size.y) * SAVE_BYTES_PER_PIXEL
	return clampi(floori(SAVE_MEMORY_BUDGET / bytes_per_save), 1, MAPS.size())


static func kind_of(map_name: StringName) -> Kind:
	match map_name:
		Stage.ALBEDO:
			return Kind.COLOR
		Stage.NORMAL:
			return Kind.NORMAL
		Stage.HEIGHT:
			return Kind.GRAY
	return Kind.LINEAR


static func format_of(map_name: StringName) -> Image.Format:
	return Image.FORMAT_L8 if map_name == Stage.HEIGHT else Image.FORMAT_RGB8


static func file_paths(folder: String, base_name: String, settings: Settings) -> PackedStringArray:
	var paths := PackedStringArray()
	for map_name: StringName in MAPS:
		paths.append(folder.path_join(FILE_FORMAT % [base_name, map_name, settings.size.x, settings.size.y]))
	return paths


static func full_resolution_maps(host: Node, stages: Array[Stage], source: Image) -> Dictionary:
	var copies: Array[Stage] = []
	for stage: Stage in stages:
		copies.append(stage.duplicate(true) as Stage)
	var pipeline := Pipeline.new(host, copies)
	pipeline.set_source(source)
	await pipeline.request_update()
	var maps := {}
	for index: int in pipeline.get_stage_count():
		maps[copies[index].get_output()] = pipeline.get_output(index)
	return maps


static func uses_directx_normals(stages: Array[Stage]) -> bool:
	for stage: Stage in stages:
		if stage is NormalStage and stage.format == NormalStage.Format.DIRECTX:
			return true
	return false


static func render(host: Node, map: Image, weight_map: Image, kind: Kind, settings: Settings,
		format := Image.FORMAT_RGBA8) -> Image:
	var problem := _check_render(host, map, weight_map, settings)
	if not problem.is_empty():
		push_error("Large export: " + problem)
		return null
	var material := ShaderMaterial.new()
	material.shader = SHADER
	var map_texture := _texture(map)
	material.set_shader_parameter(&"source_image", map_texture)
	material.set_shader_parameter(&"weight_image", map_texture if weight_map == map else _texture(weight_map))
	material.set_shader_parameter(&"kind", kind)
	material.set_shader_parameter(&"output_size", Vector2(settings.size))
	material.set_shader_parameter(&"repeats", settings.repeats)
	material.set_shader_parameter(&"aspect", float(map.get_width()) / float(map.get_height()))
	material.set_shader_parameter(&"cells", settings.cells)
	material.set_shader_parameter(&"rotation", settings.rotation)
	material.set_shader_parameter(&"cell_seed", settings.random_seed)
	material.set_shader_parameter(&"directx_normals", settings.directx_normals)

	var rect := ColorRect.new()
	rect.material = material
	var viewport := SubViewport.new()
	viewport.use_hdr_2d = false
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.add_child(rect)
	host.add_child(viewport)

	var tree := host.get_tree()
	var output := Image.create_empty(settings.size.x, settings.size.y, false, format)
	for y: int in range(0, settings.size.y, settings.chunk_size):
		for x: int in range(0, settings.size.x, settings.chunk_size):
			var piece := Vector2i(mini(settings.chunk_size, settings.size.x - x), mini(settings.chunk_size, settings.size.y - y))
			viewport.size = piece
			rect.size = piece
			material.set_shader_parameter(&"chunk_origin", Vector2(x, y))
			material.set_shader_parameter(&"chunk_size", Vector2(piece))
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			var drawn: bool = await FilterPass.wait_for_draw(tree)
			if not is_instance_valid(viewport) or not viewport.is_inside_tree():
				if is_instance_valid(viewport):
					viewport.queue_free()
				push_error("Large export: the host left the scene tree before the export drew")
				return null
			if not drawn:
				viewport.queue_free()
				push_error("Large export: no frame drew within %d ms (is the window minimized?)" % FilterPass.DRAW_TIMEOUT_MSEC)
				return null
			var image := viewport.get_texture().get_image()
			if image.get_format() != format:
				image.convert(format)
			output.blit_rect(image, Rect2i(Vector2i.ZERO, piece), Vector2i(x, y))
	viewport.queue_free()
	return output


static func export_maps(host: Node, maps: Dictionary, settings: Settings, folder: String, base_name: String,
		progress := Callable()) -> Dictionary:
	var problem := check(settings)
	if problem.is_empty() and not DirAccess.dir_exists_absolute(folder):
		problem = "the folder %s does not exist" % folder
	var weight_map: Image = maps.get(WEIGHT_MAP)
	for map_name: StringName in MAPS:
		var map: Image = maps.get(map_name)
		if problem.is_empty() and (map == null or map.is_empty()):
			problem = "the %s map is missing" % map_name
	if not problem.is_empty():
		return {"files": PackedStringArray(), "error": problem}
	var paths := file_paths(folder, base_name, settings)
	var saves: Array[Dictionary] = []
	var most_running := parallel_saves_for(settings) - 1
	var error := ""
	for index: int in MAPS.size():
		var map_name := MAPS[index]
		if progress.is_valid():
			progress.call(map_name, index, MAPS.size())
		var image := await render(host, maps[map_name], weight_map, kind_of(map_name), settings, format_of(map_name))
		if image == null:
			error = "the %s map did not render" % map_name
			break
		saves.append(_start_save(image, paths[index]))
		image = null
		await _wait_for_saves(saves, most_running)
	await _wait_for_saves(saves, 0)
	var written := PackedStringArray()
	for save: Dictionary in saves:
		var result: Error = save["result"][0]
		if result == OK:
			written.append(save["path"])
		elif error.is_empty():
			error = "could not write %s (%s)" % [save["path"], error_string(result)]
	return {"files": written, "error": error}


static func _start_save(image: Image, path: String) -> Dictionary:
	var result: Array = [null]
	var task := WorkerThreadPool.add_task(func() -> void: result[0] = image.save_png(path))
	return {"task": task, "result": result, "path": path, "done": false}


static func _wait_for_saves(saves: Array[Dictionary], most_running: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	while true:
		var running := 0
		for save: Dictionary in saves:
			if save["done"]:
				continue
			if WorkerThreadPool.is_task_completed(save["task"]):
				WorkerThreadPool.wait_for_task_completion(save["task"])
				save["done"] = true
			else:
				running += 1
		if running <= most_running:
			return
		await tree.process_frame


static func _check_render(host: Node, map: Image, weight_map: Image, settings: Settings) -> String:
	if DisplayServer.get_name() == HEADLESS_DISPLAY:
		return "needs a renderer (--headless draws nothing)"
	if host == null or not host.is_inside_tree():
		return "the host node is not inside the scene tree"
	if map == null or map.is_empty():
		return "the map is null or empty"
	if weight_map == null or weight_map.is_empty():
		return "the weight map is null or empty"
	return check(settings)


static func _texture(image: Image) -> ImageTexture:
	var copy := image
	if image.is_compressed() or not image.has_mipmaps():
		copy = image.duplicate() as Image
		if copy.is_compressed():
			copy.decompress()
		copy.generate_mipmaps()
	return ImageTexture.create_from_image(copy)
