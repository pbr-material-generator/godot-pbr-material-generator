@tool
extends RefCounted

const WORKING_SIZE := 256
const MIN_SIZE := 16
const EDGE_PERCENTILE := 0.99
const EDGE_FRACTION := 0.25
const THETA_BINS := 180
const VOTE_SPREAD := 3
const PEAK_FRACTION := 0.1
const MAX_LINES := 16
const PEAK_THETA_RADIUS := 6
const PEAK_RHO_RADIUS := 6.0
const REFINE_DISTANCE := 1.5
const REFINE_PASSES := 2
const MIN_REFINE_POINTS := 10
const ALIGN_DEGREES := 20.0
const MAX_OPPOSITE_DEGREES := 40.0
const MIN_CORNER_DEGREES := 30.0
const MIN_AREA_FRACTION := 0.15
const CORNER_MARGIN := 0.05
const MIN_SIDE_LENGTH := 8
const MIN_SIDE_SUPPORT := 0.3
const MIN_SUPPORT := 0.6
const MAX_BORDER_SIDES := 1
const IMAGE_CORNERS := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]


class Result:
	var found := false
	var corners := PackedVector2Array(IMAGE_CORNERS)
	var score := 0.0


class Line:
	var theta := 0.0
	var rho := 0.0
	var normal := Vector2.ZERO
	var direction := Vector2.ZERO
	var forward_hits := PackedInt32Array()
	var backward_hits := PackedInt32Array()
	var is_border := false

	func _init(line_theta: float, line_rho: float, border := false) -> void:
		theta = line_theta
		rho = line_rho
		is_border = border
		normal = Vector2(cos(theta), sin(theta))
		direction = Vector2(-normal.y, normal.x)

	func intersect(other: Line) -> Variant:
		var det := normal.x * other.normal.y - normal.y * other.normal.x
		if absf(det) < 1e-6:
			return null
		return Vector2(
			(rho * other.normal.y - normal.y * other.rho) / det,
			(normal.x * other.rho - rho * other.normal.x) / det)


var _width := 0
var _height := 0
var _rho_max := 0
var _magnitude := PackedFloat32Array()
var _angle := PackedFloat32Array()
var _direction := PackedFloat32Array()
var _is_edge := PackedByteArray()
var _edges := PackedInt32Array()
var _edge_points := PackedVector2Array()


func detect(image: Image) -> Result:
	var result := Result.new()
	var grey := _reduce(image)
	if grey.is_empty():
		return result
	_find_edges(_blur(grey))
	if _edges.is_empty():
		return result
	var lines := _find_lines()
	for line: Line in lines:
		_measure_hits(line)
	lines.append(Line.new(0.0, -_width * 0.5, true))
	lines.append(Line.new(0.0, _width * 0.5, true))
	lines.append(Line.new(PI * 0.5, -_height * 0.5, true))
	lines.append(Line.new(PI * 0.5, _height * 0.5, true))
	var best := _best_quad(lines)
	if best.is_empty():
		return result
	result.score = best[4].x
	if best[4].y < MIN_SUPPORT:
		return result
	result.found = true
	result.corners = _ordered_fractions(best.slice(0, 4))
	return result


func _reduce(image: Image) -> PackedFloat32Array:
	if image == null or image.is_empty():
		return PackedFloat32Array()
	var reduced := image.duplicate() as Image
	if reduced.is_compressed() and reduced.decompress() != OK:
		return PackedFloat32Array()
	reduced.clear_mipmaps()
	reduced.convert(Image.FORMAT_RGB8)
	while maxi(reduced.get_width(), reduced.get_height()) >= WORKING_SIZE * 2:
		reduced.shrink_x2()
	var longest := maxi(reduced.get_width(), reduced.get_height())
	if longest > WORKING_SIZE:
		var scale := float(WORKING_SIZE) / float(longest)
		reduced.resize(
			maxi(1, roundi(reduced.get_width() * scale)),
			maxi(1, roundi(reduced.get_height() * scale)),
			Image.INTERPOLATE_BILINEAR)
	_width = reduced.get_width()
	_height = reduced.get_height()
	if mini(_width, _height) < MIN_SIZE:
		return PackedFloat32Array()
	var data := reduced.get_data()
	var grey := PackedFloat32Array()
	grey.resize(_width * _height)
	for i: int in grey.size():
		grey[i] = (0.2126 * data[3 * i] + 0.7152 * data[3 * i + 1] + 0.0722 * data[3 * i + 2]) / 255.0
	return grey


func _blur(source: PackedFloat32Array) -> PackedFloat32Array:
	var weights := PackedFloat32Array([0.0625, 0.25, 0.375, 0.25, 0.0625])
	var horizontal := PackedFloat32Array()
	horizontal.resize(source.size())
	for y: int in _height:
		var row := y * _width
		for x: int in _width:
			var total := 0.0
			for k: int in weights.size():
				total += weights[k] * source[row + clampi(x + k - 2, 0, _width - 1)]
			horizontal[row + x] = total
	var blurred := PackedFloat32Array()
	blurred.resize(source.size())
	for y: int in _height:
		for x: int in _width:
			var total := 0.0
			for k: int in weights.size():
				total += weights[k] * horizontal[clampi(y + k - 2, 0, _height - 1) * _width + x]
			blurred[y * _width + x] = total
	return blurred


func _find_edges(grey: PackedFloat32Array) -> void:
	var count := _width * _height
	_magnitude = PackedFloat32Array()
	_magnitude.resize(count)
	_angle = PackedFloat32Array()
	_angle.resize(count)
	_direction = PackedFloat32Array()
	_direction.resize(count)
	for y: int in range(1, _height - 1):
		for x: int in range(1, _width - 1):
			var i := y * _width + x
			var top_left := grey[i - _width - 1]
			var top_right := grey[i - _width + 1]
			var bottom_left := grey[i + _width - 1]
			var bottom_right := grey[i + _width + 1]
			var gx := top_right + 2.0 * grey[i + 1] + bottom_right - top_left - 2.0 * grey[i - 1] - bottom_left
			var gy := bottom_left + 2.0 * grey[i + _width] + bottom_right - top_left - 2.0 * grey[i - _width] - top_right
			_magnitude[i] = sqrt(gx * gx + gy * gy)
			_direction[i] = atan2(gy, gx)
			_angle[i] = fposmod(_direction[i], PI)
	var sorted := _magnitude.duplicate()
	sorted.sort()
	var threshold := EDGE_FRACTION * sorted[int(EDGE_PERCENTILE * (count - 1))]
	_is_edge = PackedByteArray()
	_is_edge.resize(count)
	_edges = PackedInt32Array()
	_edge_points = PackedVector2Array()
	if threshold <= 0.0:
		return
	for y: int in range(1, _height - 1):
		for x: int in range(1, _width - 1):
			var i := y * _width + x
			var magnitude := _magnitude[i]
			if magnitude < threshold:
				continue
			var angle := _angle[i]
			var step := 1
			if angle >= PI / 8.0 and angle < 3.0 * PI / 8.0:
				step = _width + 1
			elif angle >= 3.0 * PI / 8.0 and angle < 5.0 * PI / 8.0:
				step = _width
			elif angle >= 5.0 * PI / 8.0 and angle < 7.0 * PI / 8.0:
				step = _width - 1
			if magnitude >= _magnitude[i - step] and magnitude > _magnitude[i + step]:
				_is_edge[i] = 1
				_edges.append(i)
				_edge_points.append(Vector2(x + 0.5 - _width * 0.5, y + 0.5 - _height * 0.5))


static func _angle_between(a: float, b: float) -> float:
	var difference := absf(fposmod(a, PI) - fposmod(b, PI))
	return minf(difference, PI - difference)


func _find_lines() -> Array[Line]:
	_rho_max = ceili(Vector2(_width, _height).length() * 0.5) + 1
	var rho_bins := 2 * _rho_max + 1
	var cosines := PackedFloat32Array()
	var sines := PackedFloat32Array()
	for t: int in THETA_BINS:
		cosines.append(cos(PI * t / THETA_BINS))
		sines.append(sin(PI * t / THETA_BINS))
	var votes := PackedFloat32Array()
	votes.resize(THETA_BINS * rho_bins)
	for e: int in _edges.size():
		var i := _edges[e]
		var point := _edge_points[e]
		var center := roundi(_angle[i] / PI * THETA_BINS)
		for offset: int in range(-VOTE_SPREAD, VOTE_SPREAD + 1):
			var t := posmod(center + offset, THETA_BINS)
			var rho := point.x * cosines[t] + point.y * sines[t]
			votes[t * rho_bins + roundi(rho) + _rho_max] += _magnitude[i]
	var strongest := 0.0
	for vote: float in votes:
		strongest = maxf(strongest, vote)
	var peaks: Array[Vector3] = []
	for t: int in THETA_BINS:
		for r: int in range(1, rho_bins - 1):
			var vote := votes[t * rho_bins + r]
			if vote < PEAK_FRACTION * strongest or not _is_local_peak(votes, rho_bins, t, r, vote):
				continue
			peaks.append(Vector3(PI * t / THETA_BINS, r - _rho_max, vote))
	peaks.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
	var lines: Array[Line] = []
	for peak: Vector3 in peaks:
		if lines.size() == MAX_LINES:
			break
		var line := Line.new(peak.x, peak.y)
		if _is_near_any(line, lines):
			continue
		line = _refine(line)
		if not _is_near_any(line, lines):
			lines.append(line)
	return lines


static func _is_local_peak(votes: PackedFloat32Array, rho_bins: int, t: int, r: int, vote: float) -> bool:
	for dt: int in range(-1, 2):
		if t + dt < 0 or t + dt >= THETA_BINS:
			continue
		for dr: int in range(-1, 2):
			if (dt != 0 or dr != 0) and votes[(t + dt) * rho_bins + r + dr] > vote:
				return false
	return true


static func _is_near_any(line: Line, lines: Array[Line]) -> bool:
	for other: Line in lines:
		var rho := other.rho
		if absf(line.theta - other.theta) > PI * 0.5:
			rho = -rho
		if _angle_between(line.theta, other.theta) <= PEAK_THETA_RADIUS * PI / THETA_BINS \
				and absf(line.rho - rho) <= PEAK_RHO_RADIUS:
			return true
	return false


func _refine(line: Line) -> Line:
	var align := deg_to_rad(ALIGN_DEGREES)
	for _pass: int in REFINE_PASSES:
		var weight := 0.0
		var mean := Vector2.ZERO
		var xx := 0.0
		var yy := 0.0
		var xy := 0.0
		var count := 0
		for e: int in _edges.size():
			var i := _edges[e]
			var point := _edge_points[e]
			if absf(point.dot(line.normal) - line.rho) > REFINE_DISTANCE \
					or _angle_between(_angle[i], line.theta) > align:
				continue
			var w := _magnitude[i]
			weight += w
			mean += w * point
			xx += w * point.x * point.x
			yy += w * point.y * point.y
			xy += w * point.x * point.y
			count += 1
		if count < MIN_REFINE_POINTS:
			return line
		mean /= weight
		var cxx := xx / weight - mean.x * mean.x
		var cyy := yy / weight - mean.y * mean.y
		var cxy := xy / weight - mean.x * mean.y
		var theta := fposmod(0.5 * atan2(2.0 * cxy, cxx - cyy) + PI * 0.5, PI)
		line = Line.new(theta, mean.dot(Vector2(cos(theta), sin(theta))))
	return line


func _measure_hits(line: Line) -> void:
	var align := cos(deg_to_rad(ALIGN_DEGREES))
	var origin := line.rho * line.normal + Vector2(_width * 0.5 - 0.5, _height * 0.5 - 0.5)
	line.forward_hits = PackedInt32Array()
	line.forward_hits.resize(2 * _rho_max + 2)
	line.backward_hits = PackedInt32Array()
	line.backward_hits.resize(2 * _rho_max + 2)
	for k: int in 2 * _rho_max + 1:
		var point := origin + (k - _rho_max) * line.direction
		var x := roundi(point.x)
		var y := roundi(point.y)
		var forward := 0
		var backward := 0
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				if x + dx < 0 or x + dx >= _width or y + dy < 0 or y + dy >= _height:
					continue
				var i := (y + dy) * _width + x + dx
				if _is_edge[i] == 0:
					continue
				var alignment := cos(_direction[i] - line.theta)
				if alignment >= align:
					forward = 1
				elif alignment <= -align:
					backward = 1
		line.forward_hits[k + 1] = line.forward_hits[k] + forward
		line.backward_hits[k + 1] = line.backward_hits[k] + backward


func _best_quad(lines: Array[Line]) -> Array:
	var opposite := deg_to_rad(MAX_OPPOSITE_DEGREES)
	var corner := deg_to_rad(MIN_CORNER_DEGREES)
	var best: Array = []
	var best_score := 0.0
	var count := lines.size()
	for a: int in count:
		for b: int in range(a + 1, count):
			if _angle_between(lines[a].theta, lines[b].theta) > opposite:
				continue
			for c: int in range(a + 1, count):
				if c == b:
					continue
				for d: int in range(c + 1, count):
					if d == b or _angle_between(lines[c].theta, lines[d].theta) > opposite:
						continue
					if [lines[a], lines[b], lines[c], lines[d]].filter(func(line: Line) -> bool: return line.is_border).size() > MAX_BORDER_SIDES:
						continue
					if minf(
							minf(_angle_between(lines[a].theta, lines[c].theta), _angle_between(lines[a].theta, lines[d].theta)),
							minf(_angle_between(lines[b].theta, lines[c].theta), _angle_between(lines[b].theta, lines[d].theta))) < corner:
						continue
					var quad := _score_quad(lines[a], lines[c], lines[b], lines[d])
					if not quad.is_empty() and quad[4].x > best_score:
						best_score = quad[4].x
						best = quad
	return best


func _score_quad(a: Line, c: Line, b: Line, d: Line) -> Array:
	var sides: Array[Line] = [a, c, b, d]
	var corners: Array[Vector2] = []
	for k: int in 4:
		var point: Variant = sides[k].intersect(sides[(k + 1) % 4])
		if point == null:
			return []
		var fraction := _to_fraction(point)
		if fraction.x < -CORNER_MARGIN or fraction.x > 1.0 + CORNER_MARGIN \
				or fraction.y < -CORNER_MARGIN or fraction.y > 1.0 + CORNER_MARGIN:
			return []
		corners.append(point)
	var area := 0.0
	var winding := 0.0
	for k: int in 4:
		var previous := corners[(k + 3) % 4]
		var current := corners[k]
		var next := corners[(k + 1) % 4]
		var turn := (current - previous).cross(next - current)
		if turn == 0.0 or (winding != 0.0 and signf(turn) != winding):
			return []
		winding = signf(turn)
		if absf((previous - current).angle_to(next - current)) < deg_to_rad(MIN_CORNER_DEGREES):
			return []
		area += current.cross(next)
	var area_fraction := absf(area) * 0.5 / float(_width * _height)
	if area_fraction < MIN_AREA_FRACTION:
		return []
	var total_hits := 0
	var total_length := 0
	for k: int in 4:
		var line := sides[k]
		var start := clampi(roundi(corners[(k + 3) % 4].dot(line.direction)) + _rho_max, 0, 2 * _rho_max + 1)
		var end := clampi(roundi(corners[k].dot(line.direction)) + _rho_max, 0, 2 * _rho_max + 1)
		var length := absi(end - start)
		if length < MIN_SIDE_LENGTH:
			return []
		if line.is_border:
			total_length += length
			continue
		var hits := maxi(
				absi(line.forward_hits[end] - line.forward_hits[start]),
				absi(line.backward_hits[end] - line.backward_hits[start]))
		if float(hits) / float(length) < MIN_SIDE_SUPPORT:
			return []
		total_hits += hits
		total_length += length
	var support := float(total_hits) / float(total_length)
	corners.append(Vector2(support * sqrt(area_fraction), support))
	return corners


func _to_fraction(point: Vector2) -> Vector2:
	return Vector2((point.x + _width * 0.5) / _width, (point.y + _height * 0.5) / _height)


func _ordered_fractions(corners: Array) -> PackedVector2Array:
	var points: Array[Vector2] = []
	for point: Vector2 in corners:
		points.append(_to_fraction(point))
	var area := 0.0
	for k: int in 4:
		area += points[k].cross(points[(k + 1) % 4])
	if area < 0.0:
		points.reverse()
	var first := 0
	for k: int in 4:
		if points[k].x + points[k].y < points[first].x + points[first].y:
			first = k
	var ordered := PackedVector2Array()
	for k: int in 4:
		ordered.append(points[(first + k) % 4])
	return ordered
