@tool
extends RefCounted

const Fft := preload("res://addons/pbr_material_generator/core/fft.gd")

const LUMA := Vector3(0.2126, 0.7152, 0.0722)
const PEAK := "peak"
const LAG := "lag"


static func luminance(image: Image) -> PackedFloat32Array:
	var source := image
	if source.get_format() != Image.FORMAT_RGBAF:
		source = image.duplicate() as Image
		source.convert(Image.FORMAT_RGBAF)
	var values := source.get_data().to_float32_array()
	var result := PackedFloat32Array()
	result.resize(source.get_width() * source.get_height())
	for i: int in result.size():
		var at := i * Fft.CHANNELS
		result[i] = LUMA.x * values[at] + LUMA.y * values[at + 1] + LUMA.z * values[at + 2]
	return result


static func normalized(image: Image, fft: Object = Fft) -> Image:
	var width := image.get_width()
	var height := image.get_height()
	var result := Image.create_empty(width, height, false, Image.FORMAT_RF)
	var values := luminance(image)
	var count := values.size()
	var mean := 0.0
	for value: float in values:
		mean += value
	mean /= count
	var variance := 0.0
	for value: float in values:
		variance += (value - mean) * (value - mean)
	variance /= count
	if not (variance > 0.0):
		return result
	var padded_width := _padded_side(width)
	var padded_height := _padded_side(height)
	var padded := PackedFloat32Array()
	padded.resize(padded_width * padded_height * Fft.CHANNELS)
	for y: int in height:
		for x: int in width:
			padded[(y * padded_width + x) * Fft.CHANNELS] = values[y * width + x] - mean
	var spectrum: Image = fft.forward(Image.create_from_data(padded_width, padded_height, false,
			Image.FORMAT_RGBAF, padded.to_byte_array()))
	if spectrum == null:
		return null
	var power := spectrum.get_data().to_float32_array()
	for i: int in range(0, power.size(), Fft.CHANNELS):
		power[i] = power[i] * power[i] + power[i + 1] * power[i + 1]
		power[i + 1] = 0.0
		power[i + 2] = 0.0
		power[i + 3] = 0.0
	var correlation: Image = fft.inverse(Image.create_from_data(padded_width, padded_height, false,
			Image.FORMAT_RGBAF, power.to_byte_array()))
	if correlation == null:
		return null
	var sums := correlation.get_data().to_float32_array()
	var scale := float(padded_width * padded_height) / variance
	var output := PackedFloat32Array()
	output.resize(width * height)
	for y: int in height:
		@warning_ignore("integer_division")
		var lag_y := y - height / 2
		var row := posmod(lag_y, padded_height) * padded_width
		var overlap_y := height - absi(lag_y)
		for x: int in width:
			@warning_ignore("integer_division")
			var lag_x := x - width / 2
			var overlap := (width - absi(lag_x)) * overlap_y
			var at := (row + posmod(lag_x, padded_width)) * Fft.CHANNELS
			output[y * width + x] = sums[at] * scale / overlap
	return Image.create_from_data(width, height, false, Image.FORMAT_RF, output.to_byte_array())


static func repetition_peak(image: Image, min_lag: float, fft: Object = Fft) -> Dictionary:
	var map := normalized(image, fft)
	if map == null:
		return {}
	return find_peak(map, min_lag)


static func find_peak(map: Image, min_lag: float) -> Dictionary:
	var width := map.get_width()
	var height := map.get_height()
	var values := map.get_data().to_float32_array()
	var best := 0.0
	var best_lag := Vector2i.ZERO
	var min_squared := min_lag * min_lag
	for y: int in height:
		@warning_ignore("integer_division")
		var lag_y := y - height / 2
		for x: int in width:
			@warning_ignore("integer_division")
			var lag_x := x - width / 2
			if lag_x * lag_x + lag_y * lag_y < min_squared:
				continue
			var value := values[y * width + x]
			if value > best:
				best = value
				best_lag = Vector2i(lag_x, lag_y)
	return {PEAK: best, LAG: best_lag}


static func _padded_side(side: int) -> int:
	var padded := 1
	while padded < 2 * side:
		padded <<= 1
	return padded
