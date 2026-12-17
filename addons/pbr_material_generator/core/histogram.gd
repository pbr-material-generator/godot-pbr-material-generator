@tool
extends RefCounted


static func percentile(sorted: PackedFloat32Array, fraction: float) -> float:
	var position := clampf(fraction, 0.0, 1.0) * float(sorted.size() - 1)
	var below := floori(position)
	var above := mini(below + 1, sorted.size() - 1)
	return lerpf(sorted[below], sorted[above], position - below)


static func otsu_threshold(sorted: PackedFloat32Array, low: float, high: float, bins: int) -> float:
	if not high > low:
		return low
	var bin_width := (high - low) / bins
	var counts := _histogram(sorted, low, bin_width, bins)
	var total_sum := 0.0
	for index: int in bins:
		total_sum += counts[index] * index
	var total := float(sorted.size())
	var below_count := 0.0
	var below_sum := 0.0
	var best_variance := 0.0
	var first_best := -1
	var last_best := -1
	for index: int in bins - 1:
		below_count += counts[index]
		below_sum += counts[index] * index
		var above_count := total - below_count
		if below_count == 0.0 or above_count == 0.0:
			continue
		var mean_gap := below_sum / below_count - (total_sum - below_sum) / above_count
		var variance := below_count * above_count * mean_gap * mean_gap
		if variance > best_variance:
			best_variance = variance
			first_best = index
			last_best = index
		elif variance == best_variance and first_best >= 0:
			last_best = index
	if first_best < 0:
		return (low + high) * 0.5
	var best_edge := (first_best + last_best) * 0.5 + 1.0
	return low + best_edge * bin_width


static func _histogram(sorted: PackedFloat32Array, low: float, bin_width: float, bins: int) -> PackedFloat64Array:
	var counts := PackedFloat64Array()
	counts.resize(bins)
	var start := 0
	for index: int in bins:
		var end := sorted.size() if index == bins - 1 else sorted.bsearch(low + (index + 1) * bin_width)
		counts[index] = end - start
		start = end
	return counts
