class_name Look
extends RefCounted
## The overall colour and light of the picture, in one place.

static func grade(env: Environment) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 4.0
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.5
	env.ssao_power = 1.4
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.0
	env.adjustment_saturation = 1.08
