@tool
extends "res://addons/pbr_material_generator/anti_tiling/mode.gd"

const Stage := preload("res://addons/pbr_material_generator/pipeline/stage.gd")

const INCLUDE := "res://addons/pbr_material_generator/shaders/anti_tiling.gdshaderinc"
const TEXTURE_UNIFORMS := {
	Stage.ALBEDO: &"albedo_texture",
	Stage.NORMAL: &"normal_texture",
	Stage.ORM: &"orm_texture",
}

var _shader: Shader


func get_defines() -> PackedStringArray:
	return PackedStringArray()


func make_material(textures: Dictionary, tiles: int, floor_size := 1.0) -> Material:
	if _shader == null:
		_shader = make_shader(get_defines())
	var material := ShaderMaterial.new()
	material.shader = _shader
	for map_name: StringName in TEXTURE_UNIFORMS:
		if textures.has(map_name):
			material.set_shader_parameter(TEXTURE_UNIFORMS[map_name], textures[map_name])
	material.set_shader_parameter(&"tiles", float(tiles))
	material.set_shader_parameter(&"tiles_per_metre", tiles / floor_size)
	return material


static func make_shader(defines: PackedStringArray) -> Shader:
	var lines := PackedStringArray(["shader_type spatial;"])
	for define: String in defines:
		lines.append("#define %s" % define)
	lines.append("#include \"%s\"" % INCLUDE)
	var shader := Shader.new()
	shader.code = "\n".join(lines) + "\n"
	return shader
