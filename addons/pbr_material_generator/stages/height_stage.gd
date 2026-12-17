@tool
extends "res://addons/pbr_material_generator/pipeline/stage.gd"

const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const Histogram := preload("res://addons/pbr_material_generator/core/histogram.gd")
const CropStage := preload("res://addons/pbr_material_generator/stages/crop_stage.gd")
const REDUCE_SHADER := preload("res://addons/pbr_material_generator/shaders/height_reduce.gdshader")
const COMBINE_SHADER := preload("res://addons/pbr_material_generator/shaders/height_combine.gdshader")
const MORPHOLOGY_SHADER := preload("res://addons/pbr_material_generator/shaders/morphology.gdshader")
const JOINTS_SHADER := preload("res://addons/pbr_material_generator/shaders/height_joints.gdshader")

const LEVEL_SIDES: Array[int] = [256, 64, 16, 4]
const LEVEL_UNIFORMS: Array[StringName] = [&"level_1", &"level_2", &"level_3", &"level_4"]
const RANGE_SIZE := 512
const LANCZOS_MIN_FACTOR := 2
const HALF := 2.0
const WORKER_MIN_SORTED_VALUES := 256 * 512
const RANGE_LOW_PERCENTILE := 0.005
const RANGE_HIGH_PERCENTILE := 0.995
const BRIGHTNESS_STEP := 1.0 / 255.0
const MASK_CONTRAST := 1.0
const MID_GREY := 0.5
const OTSU_BINS := 256
const JOINT_EDGE_SOFTNESS := 0.05
const OPENING_THEN_CLOSING: Array[bool] = [false, true, true, false]
const AXES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
const WORKER_MIN_PIXELS := 1024 * 1024

## How strong the relief is, around mid grey. At 1 the height spans from the
## darkest to the brightest part of the image; 0 flattens it.
@export_range(0.0, 4.0, 0.01, "or_greater") var contrast := 1.0
## Off, bright parts are high. On, dark parts are high, as with dark stones in
## light mortar.
@export var invert := false

@export_group("Strength by size")
## Detail finer than 1/256 of the longer side. In a photo it is often colour more
## than shape, so it starts lower.
@export_range(0.0, 2.0, 0.01, "or_greater") var fine_detail := 0.5
## Detail from 1/256 to 1/64 of the longer side.
@export_range(0.0, 2.0, 0.01, "or_greater") var small_detail := 0.75
## Forms from 1/64 to 1/16 of the longer side.
@export_range(0.0, 2.0, 0.01, "or_greater") var medium_forms := 1.0
## Forms from 1/16 to 1/4 of the longer side.
@export_range(0.0, 2.0, 0.01, "or_greater") var large_forms := 1.0

@export_group("Joints & cracks")
## How deep joints and cracks sink, as a fraction of the height range; the rest
## of the surface rises to make room. 0 turns them off. At 1 the rest of the
## surface is flat at the top and only the joints show, at 0. They are found in
## the fine and small detail, so with both at 0 there are none.
@export_range(0.0, 1.0, 0.01) var joint_depth := 0.0
## Moves the automatic threshold: higher marks more of the surface as joints,
## lower marks less. 0 is the threshold Otsu's method finds on the histogram of
## the fine and small detail.
@export_range(-0.5, 0.5, 0.01) var joint_threshold := 0.0
## Cleans the joints: removes specks and cracks thinner than a square, and
## closes gaps narrower than it. The square is 2r + 1 px wide, r being this
## fraction of the image width in pixels (0.002 gives r = 1 on the 512 px
## preview). 0 keeps every crack. An opening, then a closing.
@export_range(0.0, 0.02, 0.0005, "or_greater") var joint_cleanup := 0.002


func get_title() -> String:
	return "Height"


func get_output() -> StringName:
	return HEIGHT


func apply(host: Node, inputs: Array[Image], _working_size: int) -> Image:
	var bands := Vector4(fine_detail, small_detail, medium_forms, large_forms)
	var relief := contrast
	var flip := invert
	var depth := joint_depth
	var threshold_shift := joint_threshold
	var cleanup := joint_cleanup
	var albedo := inputs[0]
	var levels := await _make_levels(host, albedo)
	if levels.is_empty():
		return null
	var range_level := await _range_level(albedo)
	if not is_instance_valid(host):
		return null
	var sorted := await _sorted_raw_heights(host, range_level, levels, bands)
	if sorted.is_empty():
		return null
	var height := await _stretched(host, albedo, levels, bands, _range(sorted, bands), relief, flip)
	if height == null or depth <= 0.0:
		return height
	var thin_bands := Vector4(bands.x, bands.y, 0.0, 0.0)
	var thin_sorted := await _sorted_raw_heights(host, range_level, levels, thin_bands)
	if thin_sorted.is_empty():
		return null
	if _is_flat(thin_sorted, thin_bands):
		return height
	var thin_range := _range(thin_sorted, thin_bands)
	var thin := await _stretched(host, albedo, levels, thin_bands, thin_range, MASK_CONTRAST, flip)
	if thin == null:
		return null
	var mask := await FilterPass.run(host, thin, MORPHOLOGY_SHADER, {
		&"make_mask": true,
		&"threshold": _joint_threshold(thin_sorted, thin_range, flip, threshold_shift),
		&"edge_softness": JOINT_EDGE_SOFTNESS,
	}, false)
	if mask == null:
		return null
	mask = await apply_morphology(host, mask, roundi(cleanup * albedo.get_width()), OPENING_THEN_CLOSING)
	if mask == null:
		return null
	return await FilterPass.run(host, height, JOINTS_SHADER, {
		&"joint_mask": ImageTexture.create_from_image(mask),
		&"depth": depth,
	})


static func range_size(size: Vector2i) -> Vector2i:
	var longer := float(maxi(size.x, size.y))
	var scale := minf(1.0, maxf(RANGE_SIZE, LEVEL_SIDES[0]) / longer)
	return Vector2i((Vector2(size) * scale).round()).maxi(1)


static func apply_morphology(host: Node, mask: Image, radius: int, steps: Array[bool]) -> Image:
	if radius <= 0:
		return mask
	var result := mask
	for dilate: bool in steps:
		for axis: Vector2i in AXES:
			if result == null:
				return null
			result = await FilterPass.run(host, result, MORPHOLOGY_SHADER, {
				&"radius": radius,
				&"axis": axis,
				&"dilate": dilate,
			}, false)
	return result


func _make_levels(host: Node, albedo: Image) -> Array[Image]:
	var levels: Array[Image] = []
	var proportions := Vector2(albedo.get_size()) / float(_longer_side(albedo))
	var level := albedo
	for side: int in LEVEL_SIDES:
		while _longer_side(level) > side:
			var next_side := maxi(floori(_longer_side(level) / HALF), side)
			level = await _shrink(host, level, Vector2i((proportions * next_side).round()).maxi(1))
			if level == null:
				return []
		levels.append(level)
	return levels


static func _longer_side(image: Image) -> int:
	return maxi(image.get_width(), image.get_height())


func _shrink(host: Node, image: Image, size: Vector2i) -> Image:
	var blurred := await FilterPass.run(host, image, REDUCE_SHADER)
	if blurred == null:
		return null
	if blurred.get_width() * blurred.get_height() >= WORKER_MIN_PIXELS:
		await Worker.run(blurred.resize.bind(size.x, size.y, Image.INTERPOLATE_BILINEAR))
		if not is_instance_valid(host):
			return null
	else:
		blurred.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	return blurred


static func reduce_for_range(image: Image, size: Vector2i) -> void:
	while floori(image.get_width() / HALF) >= LANCZOS_MIN_FACTOR * size.x:
		image.resize(floori(image.get_width() / HALF), maxi(floori(image.get_height() / HALF), 1),
				Image.INTERPOLATE_BILINEAR)
	image.resize(size.x, size.y, CropStage.INTERPOLATION)


static func _range_level(albedo: Image) -> Image:
	var size := range_size(albedo.get_size())
	if size == albedo.get_size():
		return albedo
	var level := albedo.duplicate() as Image
	await Worker.run(func() -> void: reduce_for_range(level, size))
	return level


static func _sorted_raw_heights(host: Node, range_level: Image, levels: Array[Image],
		bands: Vector4) -> PackedFloat32Array:
	var heights := await FilterPass.run(host, range_level, COMBINE_SHADER, _combine_params(levels, bands))
	if heights == null:
		return PackedFloat32Array()
	if heights.get_width() * heights.get_height() < WORKER_MIN_SORTED_VALUES:
		return _sorted_values(heights)
	var sorted: PackedFloat32Array = await Worker.run(func() -> PackedFloat32Array: return _sorted_values(heights))
	if not is_instance_valid(host):
		return PackedFloat32Array()
	return sorted


static func _stretched(host: Node, albedo: Image, levels: Array[Image], bands: Vector4,
		raw_range: Vector2, stretch_contrast: float, flip: bool) -> Image:
	var params := _combine_params(levels, bands)
	params[&"stretch"] = true
	params[&"range_low"] = raw_range.x
	params[&"range_high"] = raw_range.y
	params[&"contrast"] = stretch_contrast
	params[&"invert"] = flip
	return await FilterPass.run(host, albedo, COMBINE_SHADER, params)


static func _combine_params(levels: Array[Image], bands: Vector4) -> Dictionary:
	var params := {
		&"band_weights": bands,
		&"stretch": false,
	}
	for index: int in levels.size():
		params[LEVEL_UNIFORMS[index]] = ImageTexture.create_from_image(levels[index])
	return params


static func _sorted_values(heights: Image) -> PackedFloat32Array:
	heights.convert(Image.FORMAT_RF)
	var sorted := heights.get_data().to_float32_array()
	sorted.sort()
	return sorted


static func _range(sorted: PackedFloat32Array, bands: Vector4) -> Vector2:
	if _is_flat(sorted, bands):
		return Vector2.ZERO
	return _percentile_range(sorted)


static func _percentile_range(sorted: PackedFloat32Array) -> Vector2:
	return Vector2(Histogram.percentile(sorted, RANGE_LOW_PERCENTILE),
			Histogram.percentile(sorted, RANGE_HIGH_PERCENTILE))


static func _is_flat(sorted: PackedFloat32Array, bands: Vector4) -> bool:
	var raw_range := _percentile_range(sorted)
	var strongest := maxf(maxf(bands.x, bands.y), maxf(bands.z, bands.w))
	return raw_range.y - raw_range.x <= BRIGHTNESS_STEP * strongest


static func _joint_threshold(sorted: PackedFloat32Array, raw_range: Vector2, flip: bool, shift: float) -> float:
	var raw := Histogram.otsu_threshold(sorted, raw_range.x, raw_range.y, OTSU_BINS)
	var stretched := (raw - raw_range.x) / (raw_range.y - raw_range.x)
	var mapped := clampf((stretched - MID_GREY) * MASK_CONTRAST + MID_GREY, 0.0, 1.0)
	if flip:
		mapped = 1.0 - mapped
	return clampf(mapped + shift, 0.0, 1.0)
