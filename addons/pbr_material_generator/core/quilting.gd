@tool
extends RefCounted

const MinCut := preload("res://addons/pbr_material_generator/core/min_cut.gd")

const OVERLAP_FRACTION := 1.0 / 6.0
const MIN_PATCH := 6
const ROW_STEP := 2


static func grown_size(size: Vector2i, growth: float) -> Vector2i:
	return Vector2i((Vector2(size) * growth).round()).maxi(1)


static func analysis_size(size: Vector2i, longest_side: int) -> Vector2i:
	var longest := maxi(size.x, size.y)
	if longest <= longest_side:
		return size
	var scale := float(longest_side) / float(longest)
	return Vector2i((Vector2(size) * scale).round()).maxi(1)


static func patch_pixels(size: Vector2i, fraction: float) -> int:
	var largest := mini(size.x, size.y)
	return clampi(roundi(fraction * size.x), mini(MIN_PATCH, largest), largest)


static func overlap_of(patch: int) -> int:
	return clampi(roundi(patch * OVERLAP_FRACTION), 1, maxi(patch - 1, 1))


static func patch_counts(output: Vector2i, patch: int) -> Vector2i:
	var overlap := overlap_of(patch)
	var step := maxi(patch - overlap, 1)
	return Vector2i(maxi(ceili(float(output.x - overlap) / step), 1), maxi(ceili(float(output.y - overlap) / step), 1))


static func canvas_size(counts: Vector2i, patch: int) -> Vector2i:
	var overlap := overlap_of(patch)
	return counts * (patch - overlap) + Vector2i(overlap, overlap)


static func levels(counts: Vector2i) -> Array[Array]:
	var result: Array[Array] = []
	result.resize(counts.x + ROW_STEP * (counts.y - 1))
	for index: int in result.size():
		result[index] = []
	for row: int in counts.y:
		for column: int in counts.x:
			result[column + ROW_STEP * row].append(Vector2i(column, row))
	return result


static func chunks(level: Array, rows_per_patch: int, max_rows: int) -> Array[Array]:
	var per_chunk := maxi(floori(float(max_rows) / maxi(rows_per_patch, 1)), 1)
	var result: Array[Array] = []
	for start: int in range(0, level.size(), per_chunk):
		result.append(level.slice(start, start + per_chunk))
	return result


static func origins_image(cells: Array, patch: int) -> Image:
	var step := patch - overlap_of(patch)
	var image := Image.create_empty(cells.size(), 1, false, Image.FORMAT_RGBAF)
	for index: int in cells.size():
		var cell: Vector2i = cells[index]
		image.set_pixel(index, 0, Color(cell.x * step, cell.y * step, 1.0 if cell.x > 0 else 0.0, 1.0 if cell.y > 0 else 0.0))
	return image


static func best_candidates(scores: Image, count: int) -> Array[Vector2i]:
	var floats := _floats(scores)
	var width := scores.get_width()
	var picks: Array[Vector2i] = []
	for index: int in count:
		var best := 0
		for column: int in width:
			if floats[(index * width + column) * MinCut.CHANNELS] < floats[(index * width + best) * MinCut.CHANNELS]:
				best = column
		picks.append(Vector2i(best, roundi(floats[(index * width + best) * MinCut.CHANNELS + 1])))
	return picks


static func candidates_image(picks: Array[Vector2i]) -> Image:
	var image := Image.create_empty(picks.size(), 1, false, Image.FORMAT_RGF)
	for index: int in picks.size():
		image.set_pixel(index, 0, Color(picks[index].x, picks[index].y, 0.0))
	return image


static func cut_paths(costs: PackedFloat32Array, offset: int, patch: int, left: bool, top: bool) -> Array[PackedInt32Array]:
	var overlap := overlap_of(patch)
	var left_path := PackedInt32Array()
	var top_path := PackedInt32Array()
	if left:
		var strip := PackedFloat32Array()
		strip.resize(patch * overlap)
		for v: int in patch:
			for u: int in overlap:
				strip[v * overlap + u] = costs[((offset + v) * patch + u) * MinCut.CHANNELS]
		left_path = MinCut.cheapest_path(strip, overlap, patch, false)
	if top:
		var strip := PackedFloat32Array()
		strip.resize(patch * overlap)
		for u: int in patch:
			for v: int in overlap:
				strip[u * overlap + v] = costs[((offset + v) * patch + u) * MinCut.CHANNELS]
		top_path = MinCut.cheapest_path(strip, overlap, patch, false)
	return [left_path, top_path]


static func owned_runs(left_path: PackedInt32Array, top_path: PackedInt32Array, patch: int) -> Array[Vector3i]:
	var overlap := overlap_of(patch)
	var runs: Array[Vector3i] = []
	for v: int in patch:
		var start := left_path[v] if not left_path.is_empty() else 0
		if top_path.is_empty() or v >= overlap:
			runs.append(Vector3i(start, v, patch - start))
			continue
		var run_start := -1
		for u: int in range(start, patch + 1):
			var owned := u < patch and v >= top_path[u]
			if owned and run_start < 0:
				run_start = u
			elif not owned and run_start >= 0:
				runs.append(Vector3i(run_start, v, u - run_start))
				run_start = -1
	return runs


static func place(canvas: Image, cells: Array, picks: Array[Vector2i], costs: Image, patch: int) -> void:
	var step := patch - overlap_of(patch)
	var floats := _floats(costs)
	for index: int in cells.size():
		var cell: Vector2i = cells[index]
		var origin := cell * step
		var translation := picks[index] - origin
		var paths := cut_paths(floats, index * patch, patch, cell.x > 0, cell.y > 0)
		var color := Color(translation.x, translation.y, 0.0)
		for run: Vector3i in owned_runs(paths[0], paths[1], patch):
			canvas.fill_rect(Rect2i(origin.x + run.x, origin.y + run.y, run.z, 1), color)


static func source_pixel(pixel: Vector2i, translations: Image, input_size: Vector2i, analysis: Vector2i,
		output_size: Vector2i) -> Vector2i:
	var layout_size := translations.get_size()
	var cell := Vector2i(floori(float((2 * pixel.x + 1) * layout_size.x) / (2 * output_size.x)),
			floori(float((2 * pixel.y + 1) * layout_size.y) / (2 * output_size.y)))
	var shift := translations.get_pixelv(cell.clamp(Vector2i.ZERO, layout_size - Vector2i.ONE))
	var moved := Vector2i(scaled_shift(roundi(shift.r), input_size.x, analysis.x),
			scaled_shift(roundi(shift.g), input_size.y, analysis.y))
	return (pixel + moved).clamp(Vector2i.ZERO, input_size - Vector2i.ONE)


static func scaled_shift(shift: int, input_side: int, analysis_side: int) -> int:
	return floori(float(2 * shift * input_side + analysis_side) / float(2 * analysis_side))


static func _floats(image: Image) -> PackedFloat32Array:
	if image.get_format() == Image.FORMAT_RGBAF:
		return image.get_data().to_float32_array()
	var converted := image.duplicate() as Image
	converted.convert(Image.FORMAT_RGBAF)
	return converted.get_data().to_float32_array()
