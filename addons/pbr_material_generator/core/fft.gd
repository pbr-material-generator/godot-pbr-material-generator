@tool
extends RefCounted

const CHANNELS := 4
const FORWARD := -1.0
const INVERSE := 1.0


static func forward(image: Image) -> Image:
	return _transform(image, FORWARD)


static func inverse(spectrum: Image) -> Image:
	return _transform(spectrum, INVERSE)


static func twiddle_table(length: int) -> PackedFloat32Array:
	var table := PackedFloat32Array()
	table.resize(length)
	for k: int in length >> 1:
		var angle := TAU * k / length
		table[2 * k] = cos(angle)
		table[2 * k + 1] = sin(angle)
	return table


static func size_problem(image: Image) -> String:
	if image == null or image.is_empty():
		return "the image is null or empty"
	if not (_is_power_of_two(image.get_width()) and _is_power_of_two(image.get_height())):
		return "the size %s is not a power of two on both sides" % image.get_size()
	return ""


static func _transform(image: Image, direction: float) -> Image:
	var problem := size_problem(image)
	if not problem.is_empty():
		push_error("FFT: " + problem)
		return null
	var source := image
	if source.get_format() != Image.FORMAT_RGBAF:
		source = image.duplicate() as Image
		source.convert(Image.FORMAT_RGBAF)
	var width := source.get_width()
	var height := source.get_height()
	var values := source.get_data().to_float32_array()
	var row_scale := 1.0 / width if direction == FORWARD else 1.0
	var column_scale := 1.0 / height if direction == FORWARD else 1.0
	_transform_lines(values, width, height, CHANNELS, width * CHANNELS, direction, row_scale)
	_transform_lines(values, height, width, width * CHANNELS, CHANNELS, direction, column_scale)
	return Image.create_from_data(width, height, false, Image.FORMAT_RGBAF, values.to_byte_array())


static func _transform_lines(values: PackedFloat32Array, length: int, count: int,
		element_stride: int, line_stride: int, direction: float, scale: float) -> void:
	var reversed := _bit_reversal(length)
	var half_length := length >> 1
	var cosines := PackedFloat64Array()
	var sines := PackedFloat64Array()
	cosines.resize(half_length)
	sines.resize(half_length)
	for k: int in half_length:
		var angle := TAU * k / length
		cosines[k] = cos(angle)
		sines[k] = direction * sin(angle)
	var real_0 := PackedFloat64Array()
	var imaginary_0 := PackedFloat64Array()
	var real_1 := PackedFloat64Array()
	var imaginary_1 := PackedFloat64Array()
	real_0.resize(length)
	imaginary_0.resize(length)
	real_1.resize(length)
	imaginary_1.resize(length)
	for line: int in count:
		var base := line * line_stride
		for i: int in length:
			var at := base + i * element_stride
			var to := reversed[i]
			real_0[to] = values[at]
			imaginary_0[to] = values[at + 1]
			real_1[to] = values[at + 2]
			imaginary_1[to] = values[at + 3]
		_butterflies(real_0, imaginary_0, real_1, imaginary_1, cosines, sines)
		for i: int in length:
			var at := base + i * element_stride
			values[at] = real_0[i] * scale
			values[at + 1] = imaginary_0[i] * scale
			values[at + 2] = real_1[i] * scale
			values[at + 3] = imaginary_1[i] * scale


static func _butterflies(real_0: PackedFloat64Array, imaginary_0: PackedFloat64Array,
		real_1: PackedFloat64Array, imaginary_1: PackedFloat64Array,
		cosines: PackedFloat64Array, sines: PackedFloat64Array) -> void:
	var length := real_0.size()
	var size := 2
	var table_step := length >> 1
	while size <= length:
		var half := size >> 1
		for j: int in half:
			var twiddle_real := cosines[j * table_step]
			var twiddle_imaginary := sines[j * table_step]
			for a: int in range(j, length, size):
				var b := a + half
				var product_real := twiddle_real * real_0[b] - twiddle_imaginary * imaginary_0[b]
				var product_imaginary := twiddle_real * imaginary_0[b] + twiddle_imaginary * real_0[b]
				real_0[b] = real_0[a] - product_real
				imaginary_0[b] = imaginary_0[a] - product_imaginary
				real_0[a] += product_real
				imaginary_0[a] += product_imaginary
				product_real = twiddle_real * real_1[b] - twiddle_imaginary * imaginary_1[b]
				product_imaginary = twiddle_real * imaginary_1[b] + twiddle_imaginary * real_1[b]
				real_1[b] = real_1[a] - product_real
				imaginary_1[b] = imaginary_1[a] - product_imaginary
				real_1[a] += product_real
				imaginary_1[a] += product_imaginary
		size <<= 1
		table_step >>= 1


static func _bit_reversal(length: int) -> PackedInt32Array:
	var bits := 0
	while (1 << bits) < length:
		bits += 1
	var table := PackedInt32Array()
	table.resize(length)
	for i: int in length:
		var reversed := 0
		var rest := i
		for bit: int in bits:
			reversed = (reversed << 1) | (rest & 1)
			rest >>= 1
		table[i] = reversed
	return table


static func _is_power_of_two(value: int) -> bool:
	return value > 0 and (value & (value - 1)) == 0
