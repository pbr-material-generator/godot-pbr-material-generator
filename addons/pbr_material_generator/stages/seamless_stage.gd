@tool
extends "res://addons/pbr_material_generator/pipeline/stage.gd"

const Moisan := preload("res://addons/pbr_material_generator/core/moisan.gd")
const Fft := preload("res://addons/pbr_material_generator/core/fft.gd")
const FftCompute := preload("res://addons/pbr_material_generator/render/fft_compute.gd")
const FilterPass := preload("res://addons/pbr_material_generator/render/filter_pass.gd")
const SUBTRACT_SHADER := preload("res://addons/pbr_material_generator/shaders/moisan_subtract.gdshader")

const INTERPOLATION := Image.INTERPOLATE_LANCZOS

var _compute: FftCompute


func get_title() -> String:
	return "Seamless edges"


func apply(host: Node, inputs: Array[Image], _working_size: int) -> Image:
	var albedo := inputs[0]
	var smooth := await smooth_component(albedo)
	if smooth == null:
		return null
	return await FilterPass.run(host, albedo, SUBTRACT_SHADER, {&"smooth_image": ImageTexture.create_from_image(smooth)})


func smooth_component(image: Image) -> Image:
	var size := image.get_size()
	var fft_size := Vector2i(Moisan.next_power_of_two(size.x), Moisan.next_power_of_two(size.y))
	var source := image
	if fft_size != size:
		source = image.duplicate() as Image
		if source.is_compressed():
			source.decompress()
		source.convert(Image.FORMAT_RGBAF)
		await Worker.run(source.resize.bind(fft_size.x, fft_size.y, INTERPOLATION))
	var boundary: Image = await Worker.run(Moisan.boundary_image.bind(source))
	if _compute == null:
		_compute = FftCompute.new()
	var smooth: Image
	if _compute.is_ready():
		var spectrum := _compute.forward(boundary)
		if spectrum == null:
			return null
		spectrum = await Worker.run(Moisan.smooth_spectrum.bind(spectrum))
		smooth = _compute.inverse(spectrum)
	else:
		smooth = await Worker.run(func() -> Image:
			var spectrum := Fft.forward(boundary)
			return Fft.inverse(Moisan.smooth_spectrum(spectrum)) if spectrum != null else null)
	if smooth == null:
		return null
	if fft_size != size:
		await Worker.run(smooth.resize.bind(size.x, size.y, INTERPOLATION))
	return smooth
