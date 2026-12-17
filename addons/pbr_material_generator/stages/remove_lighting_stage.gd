@tool
extends "res://addons/pbr_material_generator/pipeline/stage.gd"

const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const LightFit := preload("res://addons/pbr_material_generator/core/light_fit.gd")
const REDUCE_SHADER := preload("res://addons/pbr_material_generator/shaders/light_reduce.gdshader")
const BLUR_SHADER := preload("res://addons/pbr_material_generator/shaders/gaussian_blur.gdshader")
const REMOVE_SHADER := preload("res://addons/pbr_material_generator/shaders/remove_lighting.gdshader")

const ESTIMATE_SIZE := 128
const MAX_GAIN := 4.0
const LOG_FLOOR := 1.0 / (MAX_GAIN * MAX_GAIN)
const PRIOR_WEIGHT := 1e-3
const MIN_LIGHT := 1e-4
const MIN_SIDE := 2

## How far the local light reaches, as a fraction of the image width (the
## Gaussian's standard deviation). Keep it above half the size of the
## material's largest repeating feature, or that feature passes for light.
@export_range(0.03, 0.5, 0.005) var radius := 0.125
## The smooth part of the light, fitted up to the edges. Blur only leaves it
## all to the blur.
@export_enum("Blur only", "Gradient", "Gradient and vignette") var global_light := LightFit.CURVED
## 0 keeps the image; 1 removes the whole estimate.
@export_range(0.0, 1.0, 0.01) var strength := 1.0


func get_title() -> String:
	return "Remove lighting"


func apply(host: Node, inputs: Array[Image], _working_size: int) -> Image:
	var albedo := inputs[0]
	if albedo.get_width() < MIN_SIDE or albedo.get_height() < MIN_SIDE:
		return albedo
	var target := estimate_size(albedo.get_size())
	var luminance: Image = await FilterPass.run(host, albedo, REDUCE_SHADER, {&"target_size": target}, true, target)
	if luminance == null:
		return null
	var mode := global_light
	var global_part: Dictionary = await Worker.run(func() -> Dictionary: return _fit_global(luminance, mode))
	if not is_instance_valid(host):
		return null
	var surface: PackedFloat64Array = global_part["surface"]
	var log_range: PackedFloat64Array = global_part["log_range"]
	var local := await _blur(host, global_part["residual"], radius * target.x)
	if local == null:
		return null
	var dark: PackedByteArray = global_part["dark"]
	var light_mean: float = await Worker.run(func() -> float: return _light_mean(local, surface, dark))
	if not is_instance_valid(host):
		return null
	local.convert(Image.FORMAT_RGBAH)
	return await FilterPass.run(host, albedo, REMOVE_SHADER, {
		&"local_light": ImageTexture.create_from_image(local),
		&"linear_terms": Vector3(surface[0], surface[1], surface[2]),
		&"quadratic_terms": Vector3(surface[3], surface[4], surface[5]),
		&"cross_terms": Vector3(surface[6], surface[7], surface[8]),
		&"log_range": Vector2(log_range[0], log_range[1]),
		&"light_mean": light_mean,
		&"strength": strength,
		&"max_gain": MAX_GAIN,
		&"min_light": MIN_LIGHT,
		&"prior_weight": PRIOR_WEIGHT,
	})


static func estimate_size(size: Vector2i) -> Vector2i:
	var longest := maxi(size.x, size.y)
	if longest <= ESTIMATE_SIZE:
		return size
	var scale := float(ESTIMATE_SIZE) / float(longest)
	return Vector2i((Vector2(size) * scale).round()).maxi(MIN_SIDE).min(size)


static func _fit_global(luminance: Image, mode: int) -> Dictionary:
	var width := luminance.get_width()
	var height := luminance.get_height()
	var floor_light := _dark_floor(luminance)
	var logs := PackedFloat32Array()
	logs.resize(width * height)
	var dark := PackedByteArray()
	dark.resize(width * height)
	for y: int in height:
		for x: int in width:
			var value := luminance.get_pixel(x, y).r
			if value <= floor_light:
				dark[y * width + x] = 1
			logs[y * width + x] = log(maxf(value, floor_light))
	var surface := LightFit.fit_skipping(logs, width, height, mode, dark)
	var residual := Image.create_empty(width, height, false, Image.FORMAT_RGBAF)
	var lowest := INF
	var highest := -INF
	for y: int in height:
		var v := LightFit.centre(y, height)
		for x: int in width:
			if dark[y * width + x] != 0:
				residual.set_pixel(x, y, Color(0.0, 0.0, 0.0, 1.0))
				continue
			var u := LightFit.centre(x, width)
			var global_log := LightFit.evaluate(surface, u, v)
			lowest = minf(lowest, global_log)
			highest = maxf(highest, global_log)
			if x == 0 or y == 0 or x == width - 1 or y == height - 1:
				var edge_u := u if x > 0 and x < width - 1 else signf(u) * 0.5
				var edge_v := v if y > 0 and y < height - 1 else signf(v) * 0.5
				for edge_log: float in [LightFit.evaluate(surface, edge_u, v), LightFit.evaluate(surface, u, edge_v),
						LightFit.evaluate(surface, edge_u, edge_v)]:
					lowest = minf(lowest, edge_log)
					highest = maxf(highest, edge_log)
			residual.set_pixel(x, y, Color(exp(logs[y * width + x] - global_log), 1.0, 0.0, 1.0))
	var log_range: PackedFloat64Array = [lowest, highest]
	if lowest > highest:
		log_range = [0.0, 0.0]
	return {"surface": surface, "log_range": log_range, "dark": dark, "residual": residual}


static func _dark_floor(luminance: Image) -> float:
	var width := luminance.get_width()
	var height := luminance.get_height()
	var values := PackedFloat32Array()
	values.resize(width * height)
	for y: int in height:
		for x: int in width:
			values[y * width + x] = luminance.get_pixel(x, y).r
	values.sort()
	var brighter_sum := 0.0
	for value: float in values:
		brighter_sum += value
	for index: int in values.size():
		var brighter_mean := brighter_sum / (values.size() - index)
		if values[index] > LOG_FLOOR * brighter_mean:
			return maxf(LOG_FLOOR * brighter_mean, MIN_LIGHT)
		brighter_sum -= values[index]
	return MIN_LIGHT


static func _light_mean(local: Image, surface: PackedFloat64Array, dark: PackedByteArray) -> float:
	var width := local.get_width()
	var height := local.get_height()
	var kept_sum := 0.0
	var kept_count := 0
	for y: int in height:
		var v := LightFit.centre(y, height)
		for x: int in width:
			if dark[y * width + x] != 0:
				continue
			var blurred := local.get_pixel(x, y)
			var local_light := (blurred.r + PRIOR_WEIGHT) / (blurred.g + PRIOR_WEIGHT)
			var light := maxf(exp(LightFit.evaluate(surface, LightFit.centre(x, width), v)) * local_light, MIN_LIGHT)
			kept_sum += light
			kept_count += 1
	return kept_sum / kept_count if kept_count > 0 else 1.0


static func _blur(host: Node, image: Image, sigma_pixels: float) -> Image:
	var along_x: Image = await FilterPass.run(host, image, BLUR_SHADER,
			{&"direction": Vector2i(1, 0), &"sigma_pixels": sigma_pixels, &"mirror_edges": true})
	if along_x == null:
		return null
	return await FilterPass.run(host, along_x, BLUR_SHADER,
			{&"direction": Vector2i(0, 1), &"sigma_pixels": sigma_pixels, &"mirror_edges": true})
