@tool
extends RefCounted

const MEAN := 0
const PLANE := 1
const CURVED := 2
const TERM_COUNT := 9
const TERM_MODES: PackedInt32Array = [MEAN, PLANE, PLANE, CURVED, CURVED, CURVED, CURVED, CURVED, CURVED]
const MIN_PIVOT := 1e-9


static func fit(values: PackedFloat32Array, width: int, height: int, mode: int) -> PackedFloat64Array:
	return fit_skipping(values, width, height, mode, PackedByteArray())


static func fit_skipping(values: PackedFloat32Array, width: int, height: int, mode: int,
		skipped: PackedByteArray) -> PackedFloat64Array:
	var coefficients := PackedFloat64Array()
	coefficients.resize(TERM_COUNT)
	if width <= 0 or height <= 0 or values.size() != width * height:
		push_error("Light fit: %d values for a %d x %d grid" % [values.size(), width, height])
		return coefficients
	if not skipped.is_empty() and skipped.size() != values.size():
		push_error("Light fit: %d skip flags for %d values" % [skipped.size(), values.size()])
		return coefficients
	var count := 0
	while count < TERM_COUNT and TERM_MODES[count] <= mode:
		count += 1
	var mean_uu := _mean_of_squares(width)
	var mean_vv := _mean_of_squares(height)
	var stride := count + 1
	var system := PackedFloat64Array()
	system.resize(count * stride)
	var terms := PackedFloat64Array()
	terms.resize(TERM_COUNT)
	for y: int in height:
		var v := centre(y, height)
		for x: int in width:
			var index := y * width + x
			if not skipped.is_empty() and skipped[index] != 0:
				continue
			_centred_terms(terms, centre(x, width), v, mean_uu, mean_vv)
			var value := values[index]
			for row: int in count:
				var start := row * stride
				var term := terms[row]
				for column: int in range(row, count):
					system[start + column] += term * terms[column]
				system[start + count] += term * value
	for row: int in count:
		for column: int in row:
			system[row * stride + column] = system[column * stride + row]
	var k := _solve(system, count)
	coefficients[0] = k[0] - k[3] * mean_uu - k[4] * mean_vv + k[8] * mean_uu * mean_vv
	coefficients[1] = k[1] - k[6] * mean_vv
	coefficients[2] = k[2] - k[7] * mean_uu
	coefficients[3] = k[3] - k[8] * mean_vv
	coefficients[4] = k[4] - k[8] * mean_uu
	coefficients[5] = k[5]
	coefficients[6] = k[6]
	coefficients[7] = k[7]
	coefficients[8] = k[8]
	return coefficients


static func evaluate(coefficients: PackedFloat64Array, u: float, v: float) -> float:
	var uu := u * u
	var vv := v * v
	return (coefficients[0] + coefficients[1] * u + coefficients[2] * v + coefficients[3] * uu
			+ coefficients[4] * vv + coefficients[5] * u * v + coefficients[6] * u * vv
			+ coefficients[7] * uu * v + coefficients[8] * uu * vv)


static func centre(index: int, count: int) -> float:
	return (index + 0.5) / count - 0.5


static func _solve(system: PackedFloat64Array, count: int) -> PackedFloat64Array:
	var stride := count + 1
	var norms := PackedFloat64Array()
	norms.resize(count)
	for term: int in count:
		norms[term] = system[term * stride + term]
	var is_pivot_row := PackedByteArray()
	is_pivot_row.resize(count)
	var pivot_rows := PackedInt32Array()
	pivot_rows.resize(count)
	pivot_rows.fill(-1)
	for column: int in count:
		var best := -1
		var best_size := 0.0
		for row: int in count:
			var size := absf(system[row * stride + column])
			if is_pivot_row[row] == 0 and size > best_size:
				best = row
				best_size = size
		if best < 0 or best_size <= MIN_PIVOT * norms[column]:
			continue
		is_pivot_row[best] = 1
		pivot_rows[column] = best
		var pivot := system[best * stride + column]
		for row: int in count:
			var factor := system[row * stride + column] / pivot
			if row == best or factor == 0.0:
				continue
			for entry: int in range(column, stride):
				system[row * stride + entry] -= factor * system[best * stride + entry]
	var k := PackedFloat64Array()
	k.resize(TERM_COUNT)
	for column: int in count:
		var row := pivot_rows[column]
		if row >= 0:
			k[column] = system[row * stride + count] / system[row * stride + column]
	return k


static func _mean_of_squares(count: int) -> float:
	var sum := 0.0
	for index: int in count:
		var coordinate := centre(index, count)
		sum += coordinate * coordinate
	return sum / count


static func _centred_terms(terms: PackedFloat64Array, u: float, v: float, mean_uu: float, mean_vv: float) -> void:
	var big_u := u * u - mean_uu
	var big_v := v * v - mean_vv
	terms[0] = 1.0
	terms[1] = u
	terms[2] = v
	terms[3] = big_u
	terms[4] = big_v
	terms[5] = u * v
	terms[6] = u * big_v
	terms[7] = big_u * v
	terms[8] = big_u * big_v
