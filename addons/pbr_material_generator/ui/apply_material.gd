@tool
extends RefCounted

const SHADER := preload("res://addons/pbr_material_generator/shaders/hex_tiling_material.gdshader")
const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")
const FloorRender := preload("res://addons/pbr_material_generator/render/floor_render.gd")

const ACTION_NAME := "Apply PBR material"
const PROPERTY := &"material_override"
const TILES_UNIFORM := &"tiles"
const NOTHING_SELECTED_TEXT := "Nothing is selected. Select a MeshInstance3D in the scene."
const NOT_A_MESH_FORMAT := "%s is not a MeshInstance3D. Select a mesh in the scene."
const NONE_ARE_MESHES_TEXT := "None of the selected nodes is a MeshInstance3D. Select a mesh in the scene."
const APPLIED_ONE_FORMAT := "Applied to %s."
const APPLIED_MANY_FORMAT := "Applied to %d meshes."
const SKIPPED_FORMAT := " Skipped %d that are not a MeshInstance3D."


static func build_material(albedo: Image, normal: Image, orm: Image, tiles := 1) -> ShaderMaterial:
	if not (_has_pixels(albedo) and _has_pixels(normal) and _has_pixels(orm)):
		return null
	var textures := FloorRender.make_textures({Stage.ALBEDO: albedo, Stage.NORMAL: normal, Stage.ORM: orm})
	return material_from_textures(textures.get(Stage.ALBEDO), textures.get(Stage.NORMAL), textures.get(Stage.ORM), tiles)


static func material_from_textures(albedo: Texture2D, normal: Texture2D, orm: Texture2D, tiles := 1) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"albedo_texture", albedo)
	material.set_shader_parameter(&"normal_texture", normal)
	material.set_shader_parameter(&"orm_texture", orm)
	material.set_shader_parameter(TILES_UNIFORM, float(tiles))
	return material


static func meshes_in(nodes: Array) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for node: Variant in nodes:
		if node is MeshInstance3D:
			meshes.append(node)
	return meshes


static func selection_problem(nodes: Array) -> String:
	if nodes.is_empty():
		return NOTHING_SELECTED_TEXT
	if not meshes_in(nodes).is_empty():
		return ""
	if nodes.size() == 1:
		return NOT_A_MESH_FORMAT % (nodes[0] as Node).name
	return NONE_ARE_MESHES_TEXT


static func apply(undo_redo: Object, nodes: Array, material: Material) -> String:
	var problem := selection_problem(nodes)
	if not problem.is_empty():
		return problem
	var meshes := meshes_in(nodes)
	undo_redo.create_action(ACTION_NAME)
	for mesh: MeshInstance3D in meshes:
		undo_redo.add_do_property(mesh, PROPERTY, material)
		undo_redo.add_undo_property(mesh, PROPERTY, mesh.material_override)
	undo_redo.commit_action()
	var message := APPLIED_ONE_FORMAT % meshes[0].name if meshes.size() == 1 else APPLIED_MANY_FORMAT % meshes.size()
	var skipped := nodes.size() - meshes.size()
	if skipped > 0:
		message += SKIPPED_FORMAT % skipped
	return message


static func _has_pixels(image: Image) -> bool:
	return image != null and not image.is_empty()
