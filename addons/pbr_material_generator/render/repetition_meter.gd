@tool
extends RefCounted

const Autocorrelation := preload("res://addons/pbr_material_generator/core/autocorrelation.gd")
const Fft := preload("res://addons/pbr_material_generator/core/fft.gd")
const FftCompute := preload("res://addons/pbr_material_generator/render/fft_compute.gd")
const Worker := preload("res://addons/pbr_material_generator/pipeline/worker.gd")

const MIN_LAG_IN_TILES := 0.5

var _compute: FftCompute


func _init() -> void:
	_compute = FftCompute.new()


func uses_gpu() -> bool:
	return _compute.is_ready()


func measure(image: Image, tile_pixels: float) -> Dictionary:
	var min_lag := tile_pixels * MIN_LAG_IN_TILES
	if _compute.is_ready():
		return Autocorrelation.repetition_peak(image, min_lag, _compute)
	return await Worker.run(func() -> Dictionary: return Autocorrelation.repetition_peak(image, min_lag, Fft))
