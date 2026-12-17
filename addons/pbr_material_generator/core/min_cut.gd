@tool
extends RefCounted

const CHANNELS := 4
const COLOR_CHANNELS := 3


static func cheapest_path(cost: PackedFloat32Array, columns: int, rows: int, wraps: bool) -> PackedInt32Array:
	var start := -1
	if wraps:
		var last_row := (rows - 1) * columns
		start = 0
		for column: int in columns:
			if cost[column] + cost[last_row + column] < cost[start] + cost[last_row + start]:
				start = column
	var total := PackedFloat32Array()
	total.resize(columns * rows)
	for column: int in columns:
		total[column] = cost[column] if start < 0 or column == start else INF
	for row: int in range(1, rows):
		var here := row * columns
		var above := here - columns
		for column: int in columns:
			var best := total[above + column]
			if column > 0:
				best = minf(best, total[above + column - 1])
			if column < columns - 1:
				best = minf(best, total[above + column + 1])
			total[here + column] = best + cost[here + column]

	var path := PackedInt32Array()
	path.resize(rows)
	var last := (rows - 1) * columns
	var first_end := 0 if start < 0 else maxi(start - 1, 0)
	var last_end := columns - 1 if start < 0 else mini(start + 1, columns - 1)
	var column := first_end
	for end: int in range(first_end, last_end + 1):
		if total[last + end] < total[last + column]:
			column = end
	path[rows - 1] = column
	for row: int in range(rows - 2, -1, -1):
		var here := row * columns
		var next := column
		for side: int in [column - 1, column + 1]:
			if side >= 0 and side < columns and total[here + side] < total[here + next]:
				next = side
		column = next
		path[row] = column
	return path


static func band_cuts(image: Image, vertical: bool, half_band: int) -> Image:
	var size := image.get_size()
	var across := size.x if vertical else size.y
	var along := size.y if vertical else size.x
	@warning_ignore("integer_division")
	var seam := across - across / 2
	var half := mini(half_band, mini(seam - 1, across - 1 - seam))
	if half < 1:
		return null
	var pixels := _floats(image)
	var before := cheapest_path(cut_cost(pixels, size, vertical, seam - half, half), half, along, true)
	var after := cheapest_path(cut_cost(pixels, size, vertical, seam + 1, half), half, along, true)
	var cuts := Image.create_empty(along, 1, false, Image.FORMAT_RGBAF)
	for line: int in along:
		cuts.set_pixel(line, 0, Color(seam - half + before[line], seam + 1 + after[line], 0.0, 0.0))
	return cuts


static func cut_cost(pixels: PackedFloat32Array, size: Vector2i, vertical: bool, first: int, count: int) -> PackedFloat32Array:
	var across := size.x if vertical else size.y
	var along := size.y if vertical else size.x
	@warning_ignore("integer_division")
	var shift := across / 2
	var errors := PackedFloat32Array()
	errors.resize(count + 1)
	var cost := PackedFloat32Array()
	cost.resize(along * count)
	for line: int in along:
		for k: int in count + 1:
			var position := first - 1 + k
			var shifted := (position + shift) % across
			var a := _index(position, line, size, vertical)
			var b := _index(shifted, line, size, vertical)
			var error := 0.0
			for channel: int in COLOR_CHANNELS:
				var difference := pixels[a + channel] - pixels[b + channel]
				error += difference * difference
			errors[k] = error
		for k: int in count:
			cost[line * count + k] = errors[k] + errors[k + 1]
	return cost


static func _index(position: int, line: int, size: Vector2i, vertical: bool) -> int:
	var x := position if vertical else line
	var y := line if vertical else position
	return (y * size.x + x) * CHANNELS


static func _floats(image: Image) -> PackedFloat32Array:
	if image.get_format() == Image.FORMAT_RGBAF:
		return image.get_data().to_float32_array()
	var converted := image.duplicate() as Image
	if converted.is_compressed():
		converted.decompress()
	converted.convert(Image.FORMAT_RGBAF)
	return converted.get_data().to_float32_array()
