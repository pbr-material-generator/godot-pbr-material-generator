@tool
extends RefCounted

const Fft := preload("res://addons/pbr_material_generator/core/fft.gd")

const GROUP_SIZE := 64
const STAGE_SHADER_BODY := """
layout(local_size_x = GROUP_SIZE, local_size_y = 1, local_size_z = 1) in;

layout(set = 0, binding = 0, std430) restrict readonly buffer Source {
	vec4 values[];
} source;

layout(set = 0, binding = 1, std430) restrict writeonly buffer Target {
	vec4 values[];
} target;

// cos and sin of TAU * k / table_length, for k below table_length / 2.
layout(set = 0, binding = 2, std430) restrict readonly buffer Twiddles {
	vec2 values[];
} twiddles;

layout(push_constant, std430) uniform Params {
	uint width;
	uint height;
	uint along_columns;
	// Length of the sub-transforms the previous stages finished: 1, 2, 4...
	uint span;
	uint table_length;
	// -1 forward, +1 inverse.
	float direction;
	// 0.5 forward, so the whole forward transform divides by its length; 1 inverse.
	float stage_scale;
	float unused;
} params;

vec2 complex_multiply(vec2 a, vec2 b) {
	return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}

uint pixel_index(uint position, uint line) {
	return params.along_columns == 1u ? position * params.width + line : line * params.width + position;
}

void main() {
	uint line_length = params.along_columns == 1u ? params.height : params.width;
	uint half_length = line_length / 2u;
	uint butterfly = gl_GlobalInvocationID.x;
	uint line = gl_GlobalInvocationID.y;
	if (butterfly >= half_length) {
		return;
	}
	uint offset = butterfly % params.span;
	uint first_output = (butterfly - offset) * 2u + offset;
	vec2 table_entry = twiddles.values[offset * (params.table_length / (2u * params.span))];
	vec2 twiddle = vec2(table_entry.x, params.direction * table_entry.y);
	vec4 a = source.values[pixel_index(butterfly, line)];
	vec4 b = source.values[pixel_index(butterfly + half_length, line)];
	vec4 product = vec4(complex_multiply(twiddle, b.xy), complex_multiply(twiddle, b.zw));
	target.values[pixel_index(first_output, line)] = (a + product) * params.stage_scale;
	target.values[pixel_index(first_output + params.span, line)] = (a - product) * params.stage_scale;
}
"""
const STAGE_SHADER_HEADER := "#version 450\n#define GROUP_SIZE %d\n"
const ROWS := 0
const COLUMNS := 1
const SOURCE_BINDING := 0
const TARGET_BINDING := 1
const TWIDDLE_BINDING := 2
const FORWARD_STAGE_SCALE := 0.5
const INVERSE_STAGE_SCALE := 1.0
const COMPATIBILITY := "gl_compatibility"

var _device: RenderingDevice
var _shader := RID()
var _pipeline := RID()


func _init() -> void:
	if RenderingServer.get_current_rendering_method() == COMPATIBILITY:
		return
	_device = RenderingServer.create_local_rendering_device()
	if _device == null:
		return
	var source := RDShaderSource.new()
	source.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	source.source_compute = STAGE_SHADER_HEADER % GROUP_SIZE + STAGE_SHADER_BODY
	var spirv := _device.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		push_error("FFT compute: the shader does not compile: " + spirv.compile_error_compute)
		_device.free()
		_device = null
		return
	_shader = _device.shader_create_from_spirv(spirv)
	_pipeline = _device.compute_pipeline_create(_shader)


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or _device == null:
		return
	if _shader.is_valid():
		_device.free_rid(_shader)
	_device.free()


func is_ready() -> bool:
	return _device != null and _pipeline.is_valid()


func forward(image: Image) -> Image:
	return _transform(image, Fft.FORWARD, FORWARD_STAGE_SCALE)


func inverse(spectrum: Image) -> Image:
	return _transform(spectrum, Fft.INVERSE, INVERSE_STAGE_SCALE)


func _transform(image: Image, direction: float, stage_scale: float) -> Image:
	if not is_ready():
		push_error("FFT compute: no RenderingDevice (Compatibility or --headless); use the CPU FFT")
		return null
	var problem := Fft.size_problem(image)
	if not problem.is_empty():
		push_error("FFT compute: " + problem)
		return null
	var source := image
	if source.get_format() != Image.FORMAT_RGBAF:
		source = image.duplicate() as Image
		source.convert(Image.FORMAT_RGBAF)
	var width := source.get_width()
	var height := source.get_height()
	var data := source.get_data()
	var table_length := maxi(width, height)
	var twiddles := Fft.twiddle_table(table_length).to_byte_array()
	var buffers: Array[RID] = [
		_device.storage_buffer_create(data.size(), data),
		_device.storage_buffer_create(data.size()),
		_device.storage_buffer_create(twiddles.size(), twiddles),
	]
	if buffers.any(func(buffer: RID) -> bool: return not buffer.is_valid()):
		for buffer: RID in buffers:
			if buffer.is_valid():
				_device.free_rid(buffer)
		push_error("FFT compute: the GPU could not allocate %d x %d px; use the CPU FFT" % [width, height])
		return null
	var uniform_sets: Array[RID] = [
		_uniform_set(buffers[0], buffers[1], buffers[2]),
		_uniform_set(buffers[1], buffers[0], buffers[2]),
	]
	var current := 0
	var list := _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list, _pipeline)
	for axis: int in [ROWS, COLUMNS]:
		var line_length := width if axis == ROWS else height
		var line_count := height if axis == ROWS else width
		var groups := ceili(line_length / 2.0 / GROUP_SIZE)
		var span := 1
		while span < line_length:
			var push_constant := _push_constant(width, height, axis, span, table_length, direction, stage_scale)
			_device.compute_list_bind_uniform_set(list, uniform_sets[current], 0)
			_device.compute_list_set_push_constant(list, push_constant, push_constant.size())
			_device.compute_list_dispatch(list, groups, line_count, 1)
			_device.compute_list_add_barrier(list)
			current = 1 - current
			span <<= 1
	_device.compute_list_end()
	_device.submit()
	_device.sync()
	var result := _device.buffer_get_data(buffers[current])
	for buffer: RID in buffers:
		_device.free_rid(buffer)
	return Image.create_from_data(width, height, false, Image.FORMAT_RGBAF, result)


func _uniform_set(source: RID, target: RID, twiddles: RID) -> RID:
	var uniforms: Array[RDUniform] = []
	var buffer_of := {SOURCE_BINDING: source, TARGET_BINDING: target, TWIDDLE_BINDING: twiddles}
	for binding: int in buffer_of:
		var uniform := RDUniform.new()
		uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		uniform.binding = binding
		uniform.add_id(buffer_of[binding])
		uniforms.append(uniform)
	return _device.uniform_set_create(uniforms, _shader, 0)


static func _push_constant(width: int, height: int, axis: int, span: int, table_length: int,
		direction: float, stage_scale: float) -> PackedByteArray:
	var bytes := PackedInt32Array([width, height, axis, span, table_length]).to_byte_array()
	bytes.append_array(PackedFloat32Array([direction, stage_scale, 0.0]).to_byte_array())
	return bytes
