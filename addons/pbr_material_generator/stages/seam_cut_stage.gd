@tool
extends "res://addons/pbr_material_generator/pipeline/stage.gd"

const MinCut := preload("res://addons/pbr_material_generator/core/min_cut.gd")
const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const SHADER := preload("res://addons/pbr_material_generator/shaders/seam_cut.gdshader")

## Width of the band around each seam where the cuts may run, as a fraction of
## the image width. Wider finds better cuts but moves more of the image.
@export_range(0.02, 0.5, 0.01) var band_width := 0.25


func get_title() -> String:
	return "Seam cut"


func apply(host: Node, inputs: Array[Image], _working_size: int) -> Image:
	var image := inputs[0]
	var half_band := roundi(band_width * image.get_width() / 2.0)
	for vertical: bool in [true, false]:
		var cuts: Image = await Worker.run(MinCut.band_cuts.bind(image, vertical, half_band))
		if cuts == null:
			continue
		image = await FilterPass.run(host, image, SHADER, {&"cuts": ImageTexture.create_from_image(cuts), &"vertical": vertical})
		if image == null:
			return null
	return image
