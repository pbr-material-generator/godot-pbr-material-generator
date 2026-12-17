@tool
extends RefCounted

const ColorSpace := preload("res://addons/pbr_material_generator/core/color_space.gd")

const GAUSSIAN := &"gaussian"
const LUT := &"lut"
const MEAN := &"mean"
const AXES := &"axes"

const CHANNELS := 3
const STRIDE := 4
const GAUSSIAN_MEAN := 0.5
const GAUSSIAN_DEVIATION := 1.0 / 6.0
const LUT_SIZE := 256
const LUMA := Vector3(0.2126, 0.7152, 0.0722)
const KEY_BITS := 62
const MAX_VALUE_BITS := 30
const JACOBI_SWEEPS := 16
const JACOBI_EPSILON := 1e-12


static func build(image: Image, decorrelate: bool, srgb: bool, random_seed := 0) -> Dictionary:
	if image == null or image.is_empty():
		return {}
	var source := image.duplicate() as Image
	if source.is_compressed():
		source.decompress()
	source.clear_mipmaps()
	source.convert(Image.FORMAT_RGBAF)
	source.generate_mipmaps()
	var size := source.get_size()
	var count := size.x * size.y
	var data := source.get_data().to_float32_array()
	@warning_ignore("integer_division")
	var total := data.size() / STRIDE
	if srgb:
		for index: int in total:
			for channel: int in CHANNELS:
				data[index * STRIDE + channel] = ColorSpace.srgb_to_linear(data[index * STRIDE + channel])

	var mean := Vector3.ZERO
	var axes := Basis.IDENTITY
	if decorrelate:
		mean = _mean(data, count)
		axes = principal_axes(_covariance(data, count, mean))
	var values := _project(data, total, mean, axes)

	var order := _shuffled(count, random_seed)
	var targets := gaussian_targets(count)
	var gaussian := PackedFloat32Array()
	gaussian.resize(count * STRIDE)
	for index: int in count:
		gaussian[index * STRIDE + 3] = clampf(LUMA.dot(Vector3(data[index * STRIDE], data[index * STRIDE + 1], data[index * STRIDE + 2])), 0.0, 1.0)
	for channel: int in CHANNELS:
		var ranked := rank(values[channel].slice(0, count), order)
		for position: int in count:
			gaussian[ranked[position] * STRIDE + channel] = targets[position]

	var original := PackedFloat32Array()
	original.resize(total * STRIDE)
	for channel: int in CHANNELS:
		var channel_values := values[channel]
		for index: int in total:
			original[index * STRIDE + channel] = channel_values[index]

	var gaussian_image := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAF, gaussian.to_byte_array())
	gaussian_image.convert(Image.FORMAT_RGBA8)
	gaussian_image.generate_mipmaps()
	var gaussian_levels := gaussian_image.duplicate() as Image
	gaussian_levels.convert(Image.FORMAT_RGBAF)
	var original_image := Image.create_from_data(size.x, size.y, true, Image.FORMAT_RGBAF, original.to_byte_array())
	var lut := inverse_lut(gaussian_levels, original_image)
	lut.convert(Image.FORMAT_RGBAH)
	return {GAUSSIAN: gaussian_image, LUT: lut, MEAN: mean, AXES: axes}


static func gaussian_targets(count: int) -> PackedFloat32Array:
	var targets := PackedFloat32Array()
	targets.resize(count)
	for position: int in count:
		targets[position] = GAUSSIAN_MEAN + GAUSSIAN_DEVIATION * inverse_normal_cdf((position + 0.5) / count)
	return targets


static func rank(values: PackedFloat32Array, order: PackedInt32Array) -> PackedInt32Array:
	var count := values.size()
	var index_bits := maxi(1, ceili(log(float(count)) / log(2.0)))
	var value_bits := mini(MAX_VALUE_BITS, KEY_BITS - index_bits)
	var levels := float((1 << value_bits) - 1)
	var low := INF
	var high := -INF
	for value: float in values:
		low = minf(low, value)
		high = maxf(high, value)
	var scale := levels / (high - low) if high > low else 0.0
	var keys := PackedInt64Array()
	keys.resize(count)
	for slot: int in count:
		var quantized := int((values[order[slot]] - low) * scale)
		keys[slot] = (quantized << index_bits) | slot
	keys.sort()
	var mask := (1 << index_bits) - 1
	var ranked := PackedInt32Array()
	ranked.resize(count)
	for position: int in count:
		ranked[position] = order[keys[position] & mask]
	return ranked


static func inverse_lut(gaussian: Image, original: Image) -> Image:
	var levels := gaussian.get_mipmap_count() + 1
	var lut := PackedFloat32Array()
	lut.resize(LUT_SIZE * levels * STRIDE)
	var gaussian_data := gaussian.get_data()
	var original_data := original.get_data()
	var size := gaussian.get_size()
	for level: int in levels:
		var level_size := Vector2i(maxi(1, size.x >> level), maxi(1, size.y >> level))
		var count := level_size.x * level_size.y
		var gaussian_level := _mip_floats(gaussian, gaussian_data, level, count)
		var original_level := _mip_floats(original, original_data, level, count)
		for channel: int in CHANNELS:
			var from := _channel(gaussian_level, count, channel)
			var to := _channel(original_level, count, channel)
			from.sort()
			to.sort()
			for entry: int in LUT_SIZE:
				lut[(level * LUT_SIZE + entry) * STRIDE + channel] = _match(from, to, float(entry) / (LUT_SIZE - 1))
			for entry: int in LUT_SIZE:
				lut[(level * LUT_SIZE + entry) * STRIDE + 3] = 1.0
	return Image.create_from_data(LUT_SIZE, levels, false, Image.FORMAT_RGBAF, lut.to_byte_array())


static func lookup(transform: Dictionary, gaussian_value: Vector3, level: int) -> Vector3:
	var lut: Image = transform[LUT]
	var row := clampi(level, 0, lut.get_height() - 1)
	var value := Vector3.ZERO
	for channel: int in CHANNELS:
		var position := clampf(gaussian_value[channel], 0.0, 1.0) * (LUT_SIZE - 1)
		var below := floori(position)
		var above := mini(below + 1, LUT_SIZE - 1)
		value[channel] = lerpf(lut.get_pixel(below, row)[channel], lut.get_pixel(above, row)[channel], position - below)
	var axes: Basis = transform[AXES]
	return transform[MEAN] + axes * value


static func principal_axes(covariance: Basis) -> Basis:
	var a := [
		[covariance.x.x, covariance.y.x, covariance.z.x],
		[covariance.x.y, covariance.y.y, covariance.z.y],
		[covariance.x.z, covariance.y.z, covariance.z.z],
	]
	var v := [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]
	for sweep: int in JACOBI_SWEEPS:
		var off: float = a[0][1] * a[0][1] + a[0][2] * a[0][2] + a[1][2] * a[1][2]
		if off < JACOBI_EPSILON:
			break
		for pair: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)]:
			var p := pair.x
			var q := pair.y
			if absf(a[p][q]) < JACOBI_EPSILON:
				continue
			var theta: float = 0.5 * atan2(2.0 * a[p][q], a[q][q] - a[p][p])
			var c := cos(theta)
			var s := sin(theta)
			for k: int in CHANNELS:
				var akp: float = a[k][p]
				var akq: float = a[k][q]
				a[k][p] = c * akp - s * akq
				a[k][q] = s * akp + c * akq
			for k: int in CHANNELS:
				var apk: float = a[p][k]
				var aqk: float = a[q][k]
				a[p][k] = c * apk - s * aqk
				a[q][k] = s * apk + c * aqk
			for k: int in CHANNELS:
				var vkp: float = v[k][p]
				var vkq: float = v[k][q]
				v[k][p] = c * vkp - s * vkq
				v[k][q] = s * vkp + c * vkq
	var columns: Array[Vector3] = []
	for column: int in CHANNELS:
		columns.append(Vector3(v[0][column], v[1][column], v[2][column]).normalized())
	var variances := [a[0][0], a[1][1], a[2][2]]
	var sorted := [0, 1, 2]
	sorted.sort_custom(func(first: int, second: int) -> bool: return variances[first] > variances[second])
	var axes := Basis(columns[sorted[0]], columns[sorted[1]], columns[sorted[2]])
	if axes.determinant() < 0.0:
		axes.z = -axes.z
	return axes


static func inverse_normal_cdf(probability: float) -> float:
	const A := [-39.69683028665376, 220.9460984245205, -275.9285104469687, 138.3577518672690, -30.66479806614716, 2.506628277459239]
	const B := [-54.47609879822406, 161.5858368580409, -155.6989798598866, 66.80131188771972, -13.28068155288572]
	const C := [-0.007784894002430293, -0.3223964580411365, -2.400758277161838, -2.549732539343734, 4.374664141464968, 2.938163982698783]
	const D := [0.007784695709041462, 0.3224671290700398, 2.445134137142996, 3.754408661907416]
	const LOW := 0.02425
	var p := clampf(probability, 1e-12, 1.0 - 1e-12)
	if p < LOW:
		var tail := sqrt(-2.0 * log(p))
		return (((((C[0] * tail + C[1]) * tail + C[2]) * tail + C[3]) * tail + C[4]) * tail + C[5]) / ((((D[0] * tail + D[1]) * tail + D[2]) * tail + D[3]) * tail + 1.0)
	if p > 1.0 - LOW:
		var tail := sqrt(-2.0 * log(1.0 - p))
		return -(((((C[0] * tail + C[1]) * tail + C[2]) * tail + C[3]) * tail + C[4]) * tail + C[5]) / ((((D[0] * tail + D[1]) * tail + D[2]) * tail + D[3]) * tail + 1.0)
	var center := p - 0.5
	var r := center * center
	return (((((A[0] * r + A[1]) * r + A[2]) * r + A[3]) * r + A[4]) * r + A[5]) * center / (((((B[0] * r + B[1]) * r + B[2]) * r + B[3]) * r + B[4]) * r + 1.0)


static func _mean(data: PackedFloat32Array, count: int) -> Vector3:
	var sum := Vector3.ZERO
	for index: int in count:
		sum += Vector3(data[index * STRIDE], data[index * STRIDE + 1], data[index * STRIDE + 2])
	return sum / count


static func _covariance(data: PackedFloat32Array, count: int, mean: Vector3) -> Basis:
	var xx := 0.0
	var xy := 0.0
	var xz := 0.0
	var yy := 0.0
	var yz := 0.0
	var zz := 0.0
	for index: int in count:
		var x := data[index * STRIDE] - mean.x
		var y := data[index * STRIDE + 1] - mean.y
		var z := data[index * STRIDE + 2] - mean.z
		xx += x * x
		xy += x * y
		xz += x * z
		yy += y * y
		yz += y * z
		zz += z * z
	return Basis(Vector3(xx, xy, xz), Vector3(xy, yy, yz), Vector3(xz, yz, zz)) * (1.0 / count)


static func _project(data: PackedFloat32Array, count: int, mean: Vector3, axes: Basis) -> Array[PackedFloat32Array]:
	var first_values := PackedFloat32Array()
	var second_values := PackedFloat32Array()
	var third_values := PackedFloat32Array()
	first_values.resize(count)
	second_values.resize(count)
	third_values.resize(count)
	var first := axes.x
	var second := axes.y
	var third := axes.z
	for index: int in count:
		var centered := Vector3(data[index * STRIDE], data[index * STRIDE + 1], data[index * STRIDE + 2]) - mean
		first_values[index] = first.dot(centered)
		second_values[index] = second.dot(centered)
		third_values[index] = third.dot(centered)
	return [first_values, second_values, third_values]


static func _shuffled(count: int, random_seed: int) -> PackedInt32Array:
	var order := PackedInt32Array()
	order.resize(count)
	for index: int in count:
		order[index] = index
	var random := RandomNumberGenerator.new()
	random.seed = random_seed
	for index: int in range(count - 1, 0, -1):
		var other := random.randi_range(0, index)
		var kept := order[index]
		order[index] = order[other]
		order[other] = kept
	return order


static func _mip_floats(image: Image, data: PackedByteArray, level: int, count: int) -> PackedFloat32Array:
	var offset := image.get_mipmap_offset(level)
	return data.slice(offset, offset + count * STRIDE * 4).to_float32_array()


static func _channel(data: PackedFloat32Array, count: int, channel: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(count)
	for index: int in count:
		values[index] = data[index * STRIDE + channel]
	return values


static func _match(from: PackedFloat32Array, to: PackedFloat32Array, value: float) -> float:
	var above := from.bsearch(value)
	var past := from.bsearch(value, false)
	if past > above:
		return lerpf(to[above], to[past - 1], 0.5)
	if above <= 0:
		return to[0]
	if above >= from.size():
		return to[to.size() - 1]
	var span := from[above] - from[above - 1]
	var t := (value - from[above - 1]) / span if span > 0.0 else 0.0
	return lerpf(to[above - 1], to[above], t)
