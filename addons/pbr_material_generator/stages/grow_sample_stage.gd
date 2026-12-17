@tool
extends "res://addons/pbr_material_generator/pipeline/stage.gd"

const Quilting := preload("res://addons/pbr_material_generator/core/quilting.gd")
const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const CropStage := preload("res://addons/pbr_material_generator/stages/crop_stage.gd")
const ERROR_SHADER := preload("res://addons/pbr_material_generator/shaders/quilt_error.gdshader")
const PICK_SHADER := preload("res://addons/pbr_material_generator/shaders/quilt_pick.gdshader")
const COST_SHADER := preload("res://addons/pbr_material_generator/shaders/quilt_cost.gdshader")
const RENDER_SHADER := preload("res://addons/pbr_material_generator/shaders/quilt_render.gdshader")

const ANALYSIS_SIZE := 512
const MAX_PASS_ROWS := 8192

@export_range(1.0, 4.0, 0.25) var growth := 2.0
@export_range(0.05, 0.5, 0.01) var patch_size := 0.25
@export var random_seed := 0


func _init() -> void:
	enabled = false


func get_title() -> String:
	return "Grow sample"


func apply(host: Node, inputs: Array[Image], _working_size: int) -> Image:
	var image := inputs[0]
	var output_size := Quilting.grown_size(image.get_size(), growth)
	if output_size == image.get_size():
		return image
	var sample := await analysis_copy(image)
	if sample == null:
		return null
	var translations := await layout(host, sample)
	if translations == null:
		return null
	return await FilterPass.run(host, image, RENDER_SHADER, {
		&"translations": ImageTexture.create_from_image(translations),
		&"output_size": output_size,
		&"analysis_size": sample.get_size(),
	}, true, output_size)


func analysis_copy(image: Image) -> Image:
	var size := Quilting.analysis_size(image.get_size(), ANALYSIS_SIZE)
	if size == image.get_size() and not image.is_compressed() and not image.has_mipmaps():
		return image
	var copy := image.duplicate() as Image
	if copy.is_compressed() and copy.decompress() != OK:
		return null
	copy.clear_mipmaps()
	if size != image.get_size():
		await Worker.run(copy.resize.bind(size.x, size.y, CropStage.INTERPOLATION))
	return copy


func layout(host: Node, sample: Image) -> Image:
	var size := sample.get_size()
	var patch := Quilting.patch_pixels(size, patch_size)
	var overlap := Quilting.overlap_of(patch)
	var output := Quilting.grown_size(size, growth)
	var counts := Quilting.patch_counts(output, patch)
	var canvas_size := Quilting.canvas_size(counts, patch)
	var canvas := Image.create_empty(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGF)
	var candidates := size - Vector2i(patch - 1, patch - 1)
	for level: Array in Quilting.levels(counts):
		for cells: Array in Quilting.chunks(level, maxi(candidates.y, patch), MAX_PASS_ROWS):
			var origins := ImageTexture.create_from_image(Quilting.origins_image(cells, patch))
			var placed := ImageTexture.create_from_image(canvas)
			var error_size := Vector2i(candidates.x, candidates.y * cells.size())
			var errors := await FilterPass.run(host, sample, ERROR_SHADER, {
				&"translations": placed,
				&"origins": origins,
				&"output_size": error_size,
				&"patch_size": patch,
				&"overlap": overlap,
				&"candidate_rows": candidates.y,
			}, true, error_size)
			if errors == null:
				return null
			var score_size := Vector2i(candidates.x, cells.size())
			var scores := await FilterPass.run(host, errors, PICK_SHADER, {
				&"origins": origins,
				&"output_size": score_size,
				&"candidate_rows": candidates.y,
				&"random_seed": random_seed,
			}, true, score_size)
			if scores == null:
				return null
			var picks := Quilting.best_candidates(scores, cells.size())
			var cost_size := Vector2i(patch, patch * cells.size())
			var costs := await FilterPass.run(host, sample, COST_SHADER, {
				&"translations": placed,
				&"origins": origins,
				&"candidates": ImageTexture.create_from_image(Quilting.candidates_image(picks)),
				&"output_size": cost_size,
				&"patch_size": patch,
			}, true, cost_size)
			if costs == null:
				return null
			await Worker.run(Quilting.place.bind(canvas, cells, picks, costs, patch))
	canvas.crop(output.x, output.y)
	return canvas
