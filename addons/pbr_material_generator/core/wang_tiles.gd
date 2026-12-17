@tool
extends RefCounted

const MinCut := preload("res://addons/pbr_material_generator/core/min_cut.gd")
const Fft := preload("res://addons/pbr_material_generator/core/fft.gd")
const Autocorrelation := preload("res://addons/pbr_material_generator/core/autocorrelation.gd")

const COLORS := 2
const QUADRANTS := 4
const CUT_SIZE := 256
const OFFSET_SIZE := 64
const MIN_OFFSET := 0.2
const BAND := 0.5
const MIN_SIDE := 4

const OFFSETS := "offsets"
const CUTS := "cuts"
const SIDE := "side"

const NORTH := 0
const EAST := 1
const SOUTH := 2
const WEST := 3


static func build(image: Image) -> Dictionary:
	var side := mini(CUT_SIZE, mini(image.get_width(), image.get_height()))
	side -= side % 2
	if side < MIN_SIDE:
		return {}
	var small := image.duplicate() as Image
	if small.is_compressed():
		small.decompress()
	small.clear_mipmaps()
	small.convert(Image.FORMAT_RGBAF)
	if small.get_size() != Vector2i(side, side):
		small.resize(side, side, Image.INTERPOLATE_CUBIC)
	var offsets := pick_offsets(small, 2 * COLORS)
	var pixels := small.get_data().to_float32_array()
	var rows := side - 1
	var cuts := Image.create_empty(rows, QUADRANTS * COLORS * COLORS, false, Image.FORMAT_RF)
	for across: int in COLORS:
		for along: int in COLORS:
			var errors := layer_errors(pixels, side, offsets[across], offsets[COLORS + along])
			for quadrant: int in QUADRANTS:
				var thresholds := quadrant_cut(errors, side, quadrant)
				var row := cut_row(quadrant, across, along)
				for line: int in rows:
					cuts.set_pixel(line, row, Color(thresholds[line], 0.0, 0.0))
	return {OFFSETS: offsets, CUTS: cuts, SIDE: side}


static func cut_row(quadrant: int, across: int, along: int) -> int:
	return (quadrant * COLORS + across) * COLORS + along


static func pick_offsets(image: Image, count: int) -> Array[Vector2i]:
	var side := image.get_width()
	var fft_side := OFFSET_SIZE
	while fft_side > side:
		fft_side >>= 1
	var small := image.duplicate() as Image
	small.resize(fft_side, fft_side, Image.INTERPOLATE_CUBIC)
	var values := Autocorrelation.luminance(small)
	var mean := 0.0
	for value: float in values:
		mean += value
	mean /= values.size()
	var data := PackedFloat32Array()
	data.resize(values.size() * Fft.CHANNELS)
	for i: int in values.size():
		data[i * Fft.CHANNELS] = values[i] - mean
	var spectrum := Fft.forward(Image.create_from_data(fft_side, fft_side, false, Image.FORMAT_RGBAF, data.to_byte_array()))
	var power := spectrum.get_data().to_float32_array()
	for i: int in range(0, power.size(), Fft.CHANNELS):
		power[i] = power[i] * power[i] + power[i + 1] * power[i + 1]
		power[i + 1] = 0.0
		power[i + 2] = 0.0
		power[i + 3] = 0.0
	var correlation := Fft.inverse(Image.create_from_data(fft_side, fft_side, false, Image.FORMAT_RGBAF,
			power.to_byte_array())).get_data().to_float32_array()
	var order: Array[int] = []
	order.resize(fft_side * fft_side)
	for i: int in order.size():
		order[i] = i
	order.sort_custom(func(a: int, b: int) -> bool:
		return correlation[a * Fft.CHANNELS] > correlation[b * Fft.CHANNELS])
	var chosen: Array[Vector2] = []
	var taken: Array[Vector2] = [Vector2.ZERO]
	for minimum: float in [MIN_OFFSET, 0.0]:
		for i: int in order:
			if chosen.size() == count:
				break
			@warning_ignore("integer_division")
			var lag := Vector2(i % fft_side, i / fft_side) / fft_side
			var free := true
			for other: Vector2 in taken:
				if torus_distance(lag, other) < minimum or (minimum == 0.0 and lag == other):
					free = false
					break
			if free:
				chosen.append(lag)
				taken.append(lag)
	var offsets: Array[Vector2i] = []
	for lag: Vector2 in chosen:
		offsets.append(Vector2i(roundi(lag.x * side) % side, roundi(lag.y * side) % side))
	return offsets


static func torus_distance(a: Vector2, b: Vector2) -> float:
	var delta := (a - b).abs()
	return Vector2(minf(delta.x, 1.0 - delta.x), minf(delta.y, 1.0 - delta.y)).length()


static func layer_errors(pixels: PackedFloat32Array, side: int, first: Vector2i, second: Vector2i) -> PackedFloat32Array:
	var errors := PackedFloat32Array()
	errors.resize(side * side)
	for y: int in side:
		var row_a := posmod(y + first.y, side) * side
		var row_b := posmod(y + second.y, side) * side
		for x: int in side:
			var a := (row_a + posmod(x + first.x, side)) * MinCut.CHANNELS
			var b := (row_b + posmod(x + second.x, side)) * MinCut.CHANNELS
			var error := 0.0
			for channel: int in MinCut.COLOR_CHANNELS:
				var difference := pixels[a + channel] - pixels[b + channel]
				error += difference * difference
			errors[y * side + x] = error
	return errors


static func quadrant_cut(errors: PackedFloat32Array, side: int, quadrant: int) -> PackedInt32Array:
	@warning_ignore("integer_division")
	var half := side / 2
	var band := maxi(1, roundi(half * BAND))
	var rows := side - 1
	var columns := 2 * band + 1
	var flip_x := quadrant % 2 == 1
	var flip_y := quadrant >= 2
	var on_line := PackedFloat32Array()
	on_line.resize(2 * half + 4)
	var cost := PackedFloat32Array()
	cost.resize(rows * columns)
	cost.fill(INF)
	for line: int in rows:
		var reach := mini(line, rows - 1 - line)
		on_line.fill(0.0)
		for x: int in range(maxi(0, line - half + 1), mini(line, half - 1) + 1):
			var y := line - x
			var tile_x := side - 1 - x if flip_x else x
			var tile_y := side - 1 - y if flip_y else y
			on_line[x - y + half + 1] = errors[tile_y * side + tile_x]
		var first := -mini(reach, band)
		var last := 0 if reach == 0 else mini(reach - 1, band)
		for threshold: int in range(first, last + 1):
			var low := threshold if (threshold - line) & 1 == 0 else threshold - 1
			cost[line * columns + threshold + band] = on_line[low + half + 1] + on_line[low + half + 3]
	var path := MinCut.cheapest_path(cost, columns, rows, false)
	var thresholds := PackedInt32Array()
	thresholds.resize(rows)
	for line: int in rows:
		thresholds[line] = path[line] - band
	return thresholds


static func edge_at(tile_set: Dictionary, edges: PackedInt32Array, pixel: Vector2i) -> int:
	var side: int = tile_set[SIDE]
	@warning_ignore("integer_division")
	var half := side / 2
	var flip_x := pixel.x >= half
	var flip_y := pixel.y >= half
	var x := side - 1 - pixel.x if flip_x else pixel.x
	var y := side - 1 - pixel.y if flip_y else pixel.y
	var across_edge := SOUTH if flip_y else NORTH
	var along_edge := EAST if flip_x else WEST
	var quadrant := int(flip_x) + 2 * int(flip_y)
	var cuts: Image = tile_set[CUTS]
	var threshold := cuts.get_pixel(x + y, cut_row(quadrant, edges[across_edge], edges[along_edge])).r
	return across_edge if x - y > threshold else along_edge


static func edge_offset(tile_set: Dictionary, edges: PackedInt32Array, edge: int) -> Vector2i:
	var offsets: Array[Vector2i] = tile_set[OFFSETS]
	var color := edges[edge]
	return offsets[color] if edge == NORTH or edge == SOUTH else offsets[COLORS + color]


static func compose(source: Image, tile_set: Dictionary, edges: PackedInt32Array) -> Image:
	var side: int = tile_set[SIDE]
	var small := source.duplicate() as Image
	if small.is_compressed():
		small.decompress()
	small.clear_mipmaps()
	if small.get_size() != Vector2i(side, side):
		small.resize(side, side, Image.INTERPOLATE_CUBIC)
	var tile := Image.create_empty(side, side, false, small.get_format())
	for y: int in side:
		for x: int in side:
			var offset := edge_offset(tile_set, edges, edge_at(tile_set, edges, Vector2i(x, y)))
			tile.set_pixel(x, y, small.get_pixel(posmod(x + offset.x, side), posmod(y + offset.y, side)))
	return tile
