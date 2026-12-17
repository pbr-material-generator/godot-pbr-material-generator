@tool
extends RefCounted

const SOURCE_UNIFORM := &"source_image"
const DRAW_TIMEOUT_MSEC := 5000
const HEADLESS_DISPLAY := "headless"


static func run(host: Node, source: Image, shader: Shader, params: Dictionary = {}, hdr: bool = true,
		size: Vector2i = Vector2i.ZERO) -> Image:
	var problem := _check_input(host, source, shader)
	if not problem.is_empty():
		push_error("Filter pass: " + problem)
		return null
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(SOURCE_UNIFORM, ImageTexture.create_from_image(source))
	for uniform_name: StringName in params:
		material.set_shader_parameter(uniform_name, params[uniform_name])

	var output_size := source.get_size() if size == Vector2i.ZERO else size
	var rect := ColorRect.new()
	rect.size = output_size
	rect.material = material

	var viewport := SubViewport.new()
	viewport.size = output_size
	viewport.use_hdr_2d = hdr
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.add_child(rect)
	host.add_child(viewport)

	var drawn: bool = await wait_for_draw(host.get_tree())
	if not is_instance_valid(viewport):
		push_error("Filter pass: the host was freed before the pass drew")
		return null
	if not viewport.is_inside_tree():
		viewport.queue_free()
		push_error("Filter pass: the host left the scene tree before the pass drew")
		return null
	if not drawn:
		viewport.queue_free()
		push_error("Filter pass: no frame drew within %d ms (is the window minimized?)" % DRAW_TIMEOUT_MSEC)
		return null
	var result := viewport.get_texture().get_image()
	viewport.queue_free()
	return result


static func _check_input(host: Node, source: Image, shader: Shader) -> String:
	if DisplayServer.get_name() == HEADLESS_DISPLAY:
		return "needs a renderer (--headless draws nothing)"
	if host == null or not host.is_inside_tree():
		return "the host node is not inside the scene tree"
	if source == null or source.is_empty():
		return "the source image is null or empty"
	if shader == null:
		return "no shader"
	return ""


static func wait_for_draw(tree: SceneTree) -> bool:
	var drawn := [false]
	var mark_drawn := func() -> void: drawn[0] = true
	RenderingServer.frame_post_draw.connect(mark_drawn, CONNECT_ONE_SHOT)
	var deadline := Time.get_ticks_msec() + DRAW_TIMEOUT_MSEC
	while not drawn[0] and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	if not drawn[0]:
		RenderingServer.frame_post_draw.disconnect(mark_drawn)
	return drawn[0]
