@tool
extends RefCounted


static func boundary_image(image: Image) -> Image:
	var source := _as_float(image)
	var width := source.get_width()
	var height := source.get_height()
	var u := source.get_data().to_float32_array()
	var v := PackedFloat32Array()
	v.resize(u.size())
	const CHANNELS := 4
	for y: int in height:
		var first := y * width * CHANNELS
		var last := first + (width - 1) * CHANNELS
		for c: int in CHANNELS:
			var jump := u[last + c] - u[first + c]
			v[first + c] += jump
			v[last + c] -= jump
	for x: int in width:
		var first := x * CHANNELS
		var last := ((height - 1) * width + x) * CHANNELS
		for c: int in CHANNELS:
			var jump := u[last + c] - u[first + c]
			v[first + c] += jump
			v[last + c] -= jump
	return Image.create_from_data(width, height, false, Image.FORMAT_RGBAF, v.to_byte_array())


static func smooth_spectrum(boundary_spectrum: Image) -> Image:
	var width := boundary_spectrum.get_width()
	var height := boundary_spectrum.get_height()
	var values := _as_float(boundary_spectrum).get_data().to_float32_array()
	var column_terms := PackedFloat64Array()
	column_terms.resize(width)
	for q: int in width:
		column_terms[q] = 2.0 * cos(TAU * q / width)
	var row_terms := PackedFloat64Array()
	row_terms.resize(height)
	for r: int in height:
		row_terms[r] = 2.0 * cos(TAU * r / height) - 4.0
	var at := 0
	for r: int in height:
		var row_term := row_terms[r]
		for q: int in width:
			var denominator := column_terms[q] + row_term
			var factor := 0.0 if r == 0 and q == 0 else 1.0 / denominator
			values[at] *= factor
			values[at + 1] *= factor
			values[at + 2] *= factor
			values[at + 3] *= factor
			at += 4
	return Image.create_from_data(width, height, false, Image.FORMAT_RGBAF, values.to_byte_array())


static func next_power_of_two(value: int) -> int:
	var power := 1
	while power < value:
		power <<= 1
	return power


static func _as_float(image: Image) -> Image:
	if image.get_format() == Image.FORMAT_RGBAF:
		return image
	var copy := image.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBAF)
	return copy
