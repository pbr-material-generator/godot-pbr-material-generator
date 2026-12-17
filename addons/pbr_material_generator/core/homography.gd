@tool
extends RefCounted

const SIZE := 9
const UNKNOWNS := 8
const SINGULAR := 1e-9


static func solve(from: PackedVector2Array, to: PackedVector2Array) -> PackedFloat64Array:
	var rows: Array[PackedFloat64Array] = []
	for i: int in 4:
		var p := from[i]
		var q := to[i]
		rows.append(PackedFloat64Array([p.x, p.y, 1.0, 0.0, 0.0, 0.0, -p.x * q.x, -p.y * q.x, q.x]))
		rows.append(PackedFloat64Array([0.0, 0.0, 0.0, p.x, p.y, 1.0, -p.x * q.y, -p.y * q.y, q.y]))
	for column: int in UNKNOWNS:
		var pivot := column
		for row: int in range(column + 1, UNKNOWNS):
			if absf(rows[row][column]) > absf(rows[pivot][column]):
				pivot = row
		if absf(rows[pivot][column]) < SINGULAR:
			return PackedFloat64Array()
		var swap := rows[column]
		rows[column] = rows[pivot]
		rows[pivot] = swap
		for row: int in range(column + 1, UNKNOWNS):
			var factor := rows[row][column] / rows[column][column]
			for k: int in range(column, UNKNOWNS + 1):
				rows[row][k] -= factor * rows[column][k]
	var h := PackedFloat64Array()
	h.resize(SIZE)
	for row: int in range(UNKNOWNS - 1, -1, -1):
		var value := rows[row][UNKNOWNS]
		for k: int in range(row + 1, UNKNOWNS):
			value -= rows[row][k] * h[k]
		h[row] = value / rows[row][row]
	h[8] = 1.0
	var determinant := h[0] * (h[4] * h[8] - h[5] * h[7]) - h[1] * (h[3] * h[8] - h[5] * h[6]) 			+ h[2] * (h[3] * h[7] - h[4] * h[6])
	if absf(determinant) < SINGULAR:
		return PackedFloat64Array()
	return h


static func apply(h: PackedFloat64Array, point: Vector2) -> Vector2:
	var w := h[6] * point.x + h[7] * point.y + h[8]
	return Vector2(h[0] * point.x + h[1] * point.y + h[2], h[3] * point.x + h[4] * point.y + h[5]) / w


static func to_basis(h: PackedFloat64Array) -> Basis:
	return Basis(Vector3(h[0], h[3], h[6]), Vector3(h[1], h[4], h[7]), Vector3(h[2], h[5], h[8]))


static func is_convex(points: PackedVector2Array) -> bool:
	if points.size() != 4:
		return false
	var turning := 0.0
	for i: int in 4:
		var edge := points[(i + 1) % 4] - points[i]
		var next := points[(i + 2) % 4] - points[(i + 1) % 4]
		var turn := edge.cross(next)
		if is_zero_approx(turn) or turn * turning < 0.0:
			return false
		turning = turn
	return true
