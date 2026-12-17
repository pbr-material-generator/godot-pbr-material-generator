@tool
extends RefCounted

const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")

const LIGHT_AZIMUTH_DEGREES := 135.0
const LIGHT_ELEVATION_DEGREES := 50.0
const LIGHT_ENERGY := 1.0
const AMBIENT_ENERGY := 0.25
const DRAW_FRAMES := 2


static func make_textures(maps: Dictionary) -> Dictionary:
	var textures := {}
	for map_name: StringName in maps:
		var image: Image = maps[map_name]
		if image == null or image.is_empty():
			continue
		var copy := image.duplicate() as Image
		if copy.is_compressed():
			copy.decompress()
		if copy.get_format() != Image.FORMAT_RGBA8:
			copy.convert(Image.FORMAT_RGBA8)
		copy.generate_mipmaps()
		textures[map_name] = ImageTexture.create_from_image(copy)
	return textures


static func render(host: Node, material: Material, size: int, orientation := Basis.IDENTITY) -> Image:
	if DisplayServer.get_name() == FilterPass.HEADLESS_DISPLAY:
		push_error("Floor render: needs a renderer (--headless draws nothing)")
		return null
	if host == null or not host.is_inside_tree() or material == null or size <= 0:
		push_error("Floor render: needs a host inside the scene tree, a material and a size")
		return null
	var viewport := SubViewport.new()
	viewport.size = Vector2i(size, size)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var pivot := Node3D.new()
	pivot.basis = orientation
	viewport.add_child(pivot)
	pivot.add_child(_camera())
	pivot.add_child(_light())
	var floor_quad := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	floor_quad.mesh = quad
	floor_quad.material_override = material
	pivot.add_child(floor_quad)
	host.add_child(viewport)
	for frame: int in DRAW_FRAMES:
		var drawn: bool = await FilterPass.wait_for_draw(host.get_tree())
		if not is_instance_valid(viewport) or not viewport.is_inside_tree() or not drawn:
			if is_instance_valid(viewport):
				viewport.queue_free()
			push_error("Floor render: the floor did not draw")
			return null
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	image.convert(Image.FORMAT_RGBA8)
	return image


static func _camera() -> Camera3D:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = AMBIENT_ENERGY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var camera := Camera3D.new()
	camera.environment = environment
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	camera.position = Vector3(0.0, 0.0, 1.0)
	camera.current = true
	return camera


static func _light() -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.light_energy = LIGHT_ENERGY
	var azimuth := deg_to_rad(LIGHT_AZIMUTH_DEGREES)
	var elevation := deg_to_rad(LIGHT_ELEVATION_DEGREES)
	var towards_light := Vector3(cos(azimuth) * cos(elevation), sin(azimuth) * cos(elevation), sin(elevation))
	light.transform = Transform3D.IDENTITY.looking_at(-towards_light, Vector3.UP)
	return light
