@tool
extends RefCounted

const SRGB_LINEAR_SEGMENT_END := 0.04045
const LINEAR_SEGMENT_END := 0.0031308
const LINEAR_SEGMENT_SLOPE := 12.92
const GAMMA_OFFSET := 0.055
const GAMMA_SCALE := 1.055
const GAMMA_EXPONENT := 2.4


static func srgb_to_linear(value: float) -> float:
	if value <= SRGB_LINEAR_SEGMENT_END:
		return value / LINEAR_SEGMENT_SLOPE
	return pow((value + GAMMA_OFFSET) / GAMMA_SCALE, GAMMA_EXPONENT)


static func linear_to_srgb(value: float) -> float:
	if value <= LINEAR_SEGMENT_END:
		return value * LINEAR_SEGMENT_SLOPE
	return GAMMA_SCALE * pow(value, 1.0 / GAMMA_EXPONENT) - GAMMA_OFFSET
