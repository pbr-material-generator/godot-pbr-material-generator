@tool
extends "res://addons/pbr_material_generator/pipeline/stage.gd"

const WHOLE_SOURCE := Rect2(0.0, 0.0, 1.0, 1.0)

const INTERPOLATION := Image.INTERPOLATE_LANCZOS
const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const BILATERAL_SHADER := preload("res://addons/pbr_material_generator/shaders/bilateral.gdshader")

@export_storage var region := WHOLE_SOURCE

@export_group("Compression cleanup")
@export var clean_compression := false
@export_range(0.5, 6.0, 0.1, "suffix:px") var cleanup_spatial_sigma := 1.5
@export_range(0.01, 0.5, 0.01) var cleanup_range_sigma := 0.05


func get_title() -> String:
	return "Load & crop"


func get_inputs() -> Array[StringName]:
	return [SOURCE]


func apply(host: Node, inputs: Array[Image], working_size: int) -> Image:
	var source := inputs[0]
	var area := pixel_region(source.get_size(), region)
	if area.size != source.get_size():
		if source.is_compressed():
			source = source.duplicate() as Image
			if source.decompress() != OK:
				return null
		source = source.get_region(area)
		source.clear_mipmaps()
	if clean_compression:
		source = await FilterPass.run(host, source, BILATERAL_SHADER,
				{&"sigma_spatial": cleanup_spatial_sigma, &"sigma_range": cleanup_range_sigma})
		if source == null:
			return null
	var longest := maxi(source.get_width(), source.get_height())
	var reduces := working_size != FULL_RESOLUTION and longest > working_size
	if not reduces and not source.is_compressed() and not source.has_mipmaps():
		return source
	var output := source.duplicate() as Image
	if output.is_compressed() and output.decompress() != OK:
		return null
	output.clear_mipmaps()
	if reduces:
		var scale := float(working_size) / float(longest)
		var size := Vector2i((Vector2(source.get_size()) * scale).round()).maxi(1)
		await Worker.run(output.resize.bind(size.x, size.y, INTERPOLATION))
	return output


static func pixel_region(size: Vector2i, area: Rect2) -> Rect2i:
	var fractions := area.abs()
	var start := Vector2i((fractions.position * Vector2(size)).round()).clamp(Vector2i.ZERO, size - Vector2i.ONE)
	var end := Vector2i((fractions.end * Vector2(size)).round()).clamp(start + Vector2i.ONE, size)
	return Rect2i(start, end - start)


static func remap_points(points: PackedVector2Array, size: Vector2i, from: Rect2, to: Rect2) -> PackedVector2Array:
	var old_area := Rect2(pixel_region(size, from))
	var new_area := Rect2(pixel_region(size, to))
	if new_area == old_area:
		return points
	var moved := PackedVector2Array()
	for point: Vector2 in points:
		moved.append((old_area.position - new_area.position + point * old_area.size) / new_area.size)
	return moved
