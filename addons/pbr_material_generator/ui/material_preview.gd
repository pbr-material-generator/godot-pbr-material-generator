@tool
extends VBoxContainer

const ViewBox := preload("res://addons/pbr_material_generator/ui/view_box.gd")
const COOK_TORRANCE_SHADER := preload("res://addons/pbr_material_generator/shaders/preview_cook_torrance.gdshader")
const PHONG_SHADER := preload("res://addons/pbr_material_generator/shaders/preview_phong.gdshader")

enum Shape { SPHERE, PLANE }
enum Tonemapper { NONE, REINHARD, ACES }

const VIEW_TITLES: PackedStringArray = ["Cook-Torrance (GGX)", "Phong"]
const SHAPE_NAMES: PackedStringArray = ["Sphere", "Plane"]
const TONEMAPPER_NAMES: PackedStringArray = ["No tone mapping", "Reinhard", "ACES"]
const GAMMA_TEXT := "Gamma (sRGB)"
const GAMMA_TOOLTIP := "Off, the linear values go to the screen as they are: midtones look too dark."
const AZIMUTH_TEXT := "Light azimuth"
const ELEVATION_TEXT := "Light elevation"
const EXPOSURE_TEXT := "Exposure"
const RELIEF_TEXT := "Relief"
const RELIEF_TOOLTIP := "Height of the plane's displacement, as a multiple of the relief the normal map implies. The normals scale with it, so the light stays consistent with the shape."
const DRAG_TOOLTIP := "Drag to move the light."
const TILES_TEXT := "Tiles"
const TILES_TOOLTIP := "Copies of the maps across the mesh's UV: on a 10 m PlaneMesh, 10 puts one copy in each metre. Apply to selected, Export material… and the recipe use it too."
const DEFAULT_TILES := 1
const MAX_TILES := 256
const SRGB_HANDLING_METHODS: PackedStringArray = ["forward_plus", "mobile"]

const DEFAULT_AZIMUTH := 45.0
const DEFAULT_ELEVATION := 45.0
const MIN_ELEVATION := -89.0
const MAX_ELEVATION := 89.0
const DRAG_DEGREES_PER_PIXEL := 0.5
const DEFAULT_EXPOSURE := 1.0
const MAX_EXPOSURE := 4.0
const VIEW_MIN_SIZE := 128.0
const CAMERA_DISTANCE := 2.4
const CAMERA_FOV := 30.0
const SPHERE_RADIUS := 0.5
const SPHERE_UV_SCALE := Vector2(2.0, 1.0)
const PLANE_SIZE := 1.1
const PLANE_UV_SCALE := Vector2(2.0, 2.0)
const PLANE_TILT_DEGREES := 45.0
const PLANE_SUBDIVISIONS := 255
const DEFAULT_RELIEF := 1.0
const MAX_RELIEF := 25.0
const BACKGROUND := Color(0.12, 0.12, 0.13)
const MAP_UNIFORMS: Array[StringName] = [&"albedo_map", &"normal_map", &"orm_map", &"height_map"]

var _materials: Array[ShaderMaterial] = []
var _viewports: Array[SubViewport] = []
var _meshes: Array[MeshInstance3D] = []
var _azimuth_slider: HSlider
var _elevation_slider: HSlider
var _exposure_slider: HSlider
var _relief_slider: HSlider
var _relief_label: Label
var _tiles: Range
var _shape := Shape.SPHERE
var _normal_strength := 0.0
var _height_width := 0
var _export_normal: ImageTexture
var _plane_normal: ImageTexture
var _sphere := SphereMesh.new()
var _plane := PlaneMesh.new()


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	_sphere.radius = SPHERE_RADIUS
	_sphere.height = SPHERE_RADIUS * 2.0
	_plane.size = Vector2.ONE * PLANE_SIZE
	_plane.subdivide_width = PLANE_SUBDIVISIONS
	_plane.subdivide_depth = PLANE_SUBDIVISIONS
	_build()
	_set_shape(Shape.SPHERE)
	_aim_light()


func set_maps(albedo: Image, normal: Image, orm: Image, height: Image = null) -> void:
	var maps := {&"albedo_map": albedo, &"normal_map": normal, &"orm_map": orm, &"height_map": height}
	for uniform_name: StringName in maps:
		var image: Image = maps[uniform_name]
		if image == null or image.is_empty():
			continue
		if uniform_name == &"normal_map":
			_export_normal = _to_texture(image)
			_plane_normal = _to_plane_normal_texture(image)
			_apply_normal_map()
			continue
		var texture := _to_height_texture(image) if uniform_name == &"height_map" else _to_texture(image)
		if uniform_name == &"height_map":
			_height_width = image.get_width()
			_apply_relief()
		for shader_material: ShaderMaterial in _materials:
			shader_material.set_shader_parameter(uniform_name, texture)
	_redraw()


func clear_maps() -> void:
	for uniform_name: StringName in MAP_UNIFORMS:
		_set_uniform(null, uniform_name)
	_export_normal = null
	_plane_normal = null
	_height_width = 0
	_apply_relief()


func set_normal_strength(strength: float) -> void:
	if is_equal_approx(strength, _normal_strength):
		return
	_normal_strength = strength
	_apply_relief()


func set_relief(relief: float) -> void:
	_relief_slider.value = relief


func get_relief_uniforms() -> Dictionary:
	var shader_material := _materials[0]
	return {
		&"relief_depth": shader_material.get_shader_parameter(&"relief_depth"),
		&"normal_slope_scale": shader_material.get_shader_parameter(&"normal_slope_scale"),
		&"height_lod": shader_material.get_shader_parameter(&"height_lod"),
	}


func capture() -> Array[Image]:
	_redraw()
	await RenderingServer.frame_post_draw
	var images: Array[Image] = []
	for viewport: SubViewport in _viewports:
		images.append(viewport.get_texture().get_image())
	return images


func set_light(azimuth_degrees: float, elevation_degrees: float) -> void:
	_azimuth_slider.value = azimuth_degrees
	_elevation_slider.value = elevation_degrees


func get_tiles() -> int:
	return int(_tiles.value)


func set_tiles(tiles: int) -> void:
	_tiles.set_value_no_signal(tiles)
	_apply_tiles()


func _build() -> void:
	var editor_scale := EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	var views := HBoxContainer.new()
	add_child(views)
	var handles_srgb := RenderingServer.get_current_rendering_method() in SRGB_HANDLING_METHODS
	for index: int in VIEW_TITLES.size():
		var shader_material := ShaderMaterial.new()
		shader_material.shader = COOK_TORRANCE_SHADER if index == 0 else PHONG_SHADER
		shader_material.set_shader_parameter(&"renderer_handles_srgb", handles_srgb)
		_materials.append(shader_material)
		views.add_child(_build_view(VIEW_TITLES[index], shader_material, editor_scale))

	var options := HFlowContainer.new()
	add_child(options)
	var shape := OptionButton.new()
	for shape_name: String in SHAPE_NAMES:
		shape.add_item(shape_name)
	shape.accessibility_name = "Shape"
	shape.item_selected.connect(_set_shape)
	options.add_child(shape)
	var tonemapper := OptionButton.new()
	for tonemapper_name: String in TONEMAPPER_NAMES:
		tonemapper.add_item(tonemapper_name)
	tonemapper.selected = Tonemapper.ACES
	tonemapper.accessibility_name = "Tone mapping"
	tonemapper.item_selected.connect(_set_uniform.bind(&"tonemapper"))
	options.add_child(tonemapper)
	var gamma := CheckBox.new()
	gamma.text = GAMMA_TEXT
	gamma.tooltip_text = GAMMA_TOOLTIP
	gamma.button_pressed = true
	gamma.toggled.connect(_set_uniform.bind(&"apply_gamma"))
	options.add_child(gamma)

	var sliders := GridContainer.new()
	sliders.columns = 2
	add_child(sliders)
	_tiles = _add_tiles(sliders)
	_azimuth_slider = _add_slider(sliders, AZIMUTH_TEXT, -180.0, 180.0, DEFAULT_AZIMUTH)
	_elevation_slider = _add_slider(sliders, ELEVATION_TEXT, MIN_ELEVATION, MAX_ELEVATION, DEFAULT_ELEVATION)
	_exposure_slider = _add_slider(sliders, EXPOSURE_TEXT, 0.0, MAX_EXPOSURE, DEFAULT_EXPOSURE)
	_azimuth_slider.value_changed.connect(_aim_light.unbind(1))
	_elevation_slider.value_changed.connect(_aim_light.unbind(1))
	_exposure_slider.value_changed.connect(_set_uniform.bind(&"exposure"))
	_relief_slider = _add_slider(sliders, RELIEF_TEXT, 0.0, MAX_RELIEF, DEFAULT_RELIEF)
	_relief_slider.step = 0.0
	_relief_slider.tooltip_text = RELIEF_TOOLTIP
	_relief_label = sliders.get_child(_relief_slider.get_index() - 1) as Label
	_relief_label.tooltip_text = RELIEF_TOOLTIP
	_relief_label.mouse_filter = MOUSE_FILTER_PASS
	_relief_slider.value_changed.connect(_apply_relief.unbind(1))


func _build_view(title: String, shader_material: ShaderMaterial, editor_scale: float) -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	var heading := Label.new()
	heading.text = title
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(heading)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.tooltip_text = DRAG_TOOLTIP
	container.mouse_filter = MOUSE_FILTER_STOP
	container.gui_input.connect(_on_view_input)
	container.resized.connect(_redraw)
	column.add_child(ViewBox.new(container, VIEW_MIN_SIZE * editor_scale, editor_scale))

	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	container.add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = BACKGROUND
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var camera := Camera3D.new()
	camera.environment = environment
	camera.fov = CAMERA_FOV
	camera.position = Vector3(0.0, 0.0, CAMERA_DISTANCE)
	viewport.add_child(camera)
	var mesh := MeshInstance3D.new()
	mesh.material_override = shader_material
	viewport.add_child(mesh)
	_viewports.append(viewport)
	_meshes.append(mesh)
	return column


func _add_slider(grid: GridContainer, text: String, minimum: float, maximum: float, value: float) -> HSlider:
	var label := Label.new()
	label.text = text
	grid.add_child(label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.0 if maximum - minimum < 10.0 else 1.0
	slider.value = value
	slider.scrollable = false
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	slider.accessibility_name = text
	grid.add_child(slider)
	return slider


func _add_tiles(grid: GridContainer) -> Range:
	var label := Label.new()
	label.text = TILES_TEXT
	label.tooltip_text = TILES_TOOLTIP
	label.mouse_filter = MOUSE_FILTER_PASS
	grid.add_child(label)
	var number: Range
	if Engine.is_editor_hint():
		var slider := EditorSpinSlider.new()
		slider.editing_integer = true
		number = slider
	else:
		number = SpinBox.new()
	number.min_value = 1.0
	number.max_value = MAX_TILES
	number.step = 1.0
	number.value = DEFAULT_TILES
	number.tooltip_text = TILES_TOOLTIP
	number.accessibility_name = TILES_TEXT
	number.size_flags_horizontal = SIZE_EXPAND_FILL
	number.size_flags_vertical = SIZE_SHRINK_CENTER
	number.value_changed.connect(_apply_tiles.unbind(1))
	grid.add_child(number)
	return number


func _set_shape(shape: int) -> void:
	_shape = shape as Shape
	var is_plane := shape == Shape.PLANE
	var shape_mesh: Mesh = _sphere
	if is_plane:
		shape_mesh = _plane
	for mesh: MeshInstance3D in _meshes:
		mesh.mesh = shape_mesh
		mesh.rotation_degrees.x = 90.0 - PLANE_TILT_DEGREES if is_plane else 0.0
	_relief_slider.visible = is_plane
	_relief_label.visible = is_plane
	_apply_normal_map()
	_apply_tiles()


func _apply_tiles() -> void:
	var uv_scale := PLANE_UV_SCALE if _shape == Shape.PLANE else SPHERE_UV_SCALE
	_set_uniform(uv_scale * get_tiles(), &"uv_scale")
	_apply_relief()


func _apply_relief() -> void:
	var on_plane := _shape == Shape.PLANE
	var relief := _relief_slider.value if on_plane else DEFAULT_RELIEF
	var plane_repeats := PLANE_UV_SCALE.x * get_tiles()
	var texture_width := PLANE_SIZE / plane_repeats
	var depth := relief * _normal_strength * texture_width if on_plane else 0.0
	_set_uniform(depth, &"relief_depth")
	_set_uniform(relief, &"normal_slope_scale")
	_set_uniform(height_lod_for(_height_width, plane_repeats, PLANE_SUBDIVISIONS), &"height_lod")


func _apply_normal_map() -> void:
	var texture := _plane_normal if _shape == Shape.PLANE else _export_normal
	if texture != null:
		_set_uniform(texture, &"normal_map")


static func height_lod_for(texture_width: int, uv_scale: float, subdivisions: int) -> float:
	var texels_per_quad := texture_width * uv_scale / (subdivisions + 1)
	return maxf(0.0, log(texels_per_quad) / log(2.0)) if texels_per_quad > 0.0 else 0.0


func _set_uniform(value: Variant, uniform_name: StringName) -> void:
	for shader_material: ShaderMaterial in _materials:
		shader_material.set_shader_parameter(uniform_name, value)
	_redraw()


func _aim_light() -> void:
	var azimuth := deg_to_rad(_azimuth_slider.value)
	var elevation := deg_to_rad(_elevation_slider.value)
	var towards_light := Vector3(cos(azimuth) * cos(elevation), sin(azimuth) * cos(elevation), sin(elevation))
	_set_uniform(towards_light, &"light_direction")


func _on_view_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion == null or (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
		return
	_azimuth_slider.value = wrapf(_azimuth_slider.value - motion.relative.x * DRAG_DEGREES_PER_PIXEL, -180.0, 180.0)
	_elevation_slider.value = _elevation_slider.value - motion.relative.y * DRAG_DEGREES_PER_PIXEL
	accept_event()


func _redraw() -> void:
	for viewport: SubViewport in _viewports:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


static func _to_height_texture(image: Image) -> ImageTexture:
	return _to_float_texture(image, Image.FORMAT_RH)


static func _to_texture(image: Image) -> ImageTexture:
	var copy := image.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	copy.generate_mipmaps()
	return ImageTexture.create_from_image(copy)


static func _to_plane_normal_texture(image: Image) -> ImageTexture:
	return _to_float_texture(image, Image.FORMAT_RGBAH)


static func _to_float_texture(image: Image, format: Image.Format) -> ImageTexture:
	var copy := image.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.clear_mipmaps()
	copy.convert(format)
	copy.generate_mipmaps()
	return ImageTexture.create_from_image(copy)
