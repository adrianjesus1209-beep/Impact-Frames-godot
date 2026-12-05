class_name ImpactFrameController
extends Node

var material: ShaderMaterial
var overlay_rect: ColorRect
var screen_filter_rect: ColorRect

var _active: bool = false
var _heavy: bool = false
var _start_usec: int = 0
var _duration_sec: float = 0.27
var _heavy_cooldown: float = 0.0
var _light_cooldown: float = 0.0
var _power: float = 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func trigger_impact(screen_uv: Vector2, heavy_hit: bool = true, smear: float = 0.016) -> void:
	if material == null:
		return
	if heavy_hit:
		if _heavy_cooldown > 0.0:
			return
		_active = true
		_heavy = true
		_power = clampf(smear / 0.024, 0.62, 1.15)
		_start_usec = Time.get_ticks_usec()
		_duration_sec = lerpf(0.185, 0.245, clampf(_power, 0.0, 1.0))
		_heavy_cooldown = _duration_sec + 0.16
		_light_cooldown = _duration_sec + 0.25
		Engine.time_scale = 0.14
	else:
		if _active or _light_cooldown > 0.0:
			return
		_active = true
		_heavy = false
		_power = clampf(smear / 0.020, 0.45, 0.85)
		_start_usec = Time.get_ticks_usec()
		_duration_sec = 0.125
		_light_cooldown = 0.48
		Engine.time_scale = 0.28

	if screen_filter_rect != null:
		screen_filter_rect.visible = false
	if overlay_rect != null:
		overlay_rect.visible = true

	var clamped_uv: Vector2 = screen_uv.clamp(Vector2(0.12, 0.12), Vector2(0.88, 0.88))
	material.set_shader_parameter("epicentre", clamped_uv)
	material.set_shader_parameter("seed", randf_range(0.0, 100.0))
	material.set_shader_parameter("progress", 0.0)
	material.set_shader_parameter("smear_strength", smear * 1.18)
	material.set_shader_parameter("invert_mix", 0.0)
	material.set_shader_parameter("zoom_punch", (0.052 if _heavy else 0.034) * _power)
	material.set_shader_parameter("shake", Vector2.ZERO)
	material.set_shader_parameter("strength", 1.0)

func reset_immediately(clear_cooldowns: bool = false) -> void:
	_active = false
	_heavy = false
	if clear_cooldowns:
		_heavy_cooldown = 0.0
		_light_cooldown = 0.0
	Engine.time_scale = 1.0
	if overlay_rect != null:
		overlay_rect.visible = false
	if screen_filter_rect != null:
		var main_node = get_parent()
		var allow_filter: bool = Main.current_quality != 0
		if main_node != null and "state" in main_node:
			if (main_node.state == 1 or main_node.state == 2) and allow_filter: # GameState.PLAYING or PAUSED
				screen_filter_rect.visible = true
			else:
				screen_filter_rect.visible = false
		else:
			screen_filter_rect.visible = allow_filter
	if material != null:
		material.set_shader_parameter("strength", 0.0)
		material.set_shader_parameter("invert_mix", 0.0)
		material.set_shader_parameter("progress", 0.0)
		material.set_shader_parameter("zoom_punch", 0.0)
		material.set_shader_parameter("shake", Vector2.ZERO)

func _process(delta: float) -> void:
	var raw_dt: float = delta / maxf(Engine.time_scale, 0.05)
	if _heavy_cooldown > 0.0:
		_heavy_cooldown = maxf(0.0, _heavy_cooldown - raw_dt)
	if _light_cooldown > 0.0:
		_light_cooldown = maxf(0.0, _light_cooldown - raw_dt)

	if not _active or material == null:
		return

	var elapsed: float = float(Time.get_ticks_usec() - _start_usec) * 0.000001
	if elapsed >= _duration_sec:
		reset_immediately(false)
		return

	var u: float = clampf(elapsed / _duration_sec, 0.0, 1.0)
	material.set_shader_parameter("progress", u)
	var base_zoom: float = 0.052 if _heavy else 0.034
	material.set_shader_parameter("zoom_punch", base_zoom * _power * (1.0 - smoothstep(0.0, 0.75, u)))
	var shake_amp: float = (0.0055 if _heavy else 0.0035) * _power * (1.0 - u)
	material.set_shader_parameter("shake", Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_amp)

	if _heavy:
		if u < 0.34:
			material.set_shader_parameter("invert_mix", 0.0)
			material.set_shader_parameter("strength", 1.0)
		elif u < 0.70:
			material.set_shader_parameter("invert_mix", 1.0)
			material.set_shader_parameter("strength", 1.0)
		else:
			material.set_shader_parameter("invert_mix", 0.0)
			material.set_shader_parameter("strength", lerpf(1.0, 0.0, (u - 0.70) / 0.30))

		if u >= 0.65:
			Engine.time_scale = lerpf(0.14, 1.0, smoothstep(0.65, 1.0, u))
	else:
		if u < 0.48:
			material.set_shader_parameter("invert_mix", 0.0)
			material.set_shader_parameter("strength", 1.0)
		elif u < 0.68:
			material.set_shader_parameter("invert_mix", 1.0)
			material.set_shader_parameter("strength", 0.9)
		else:
			material.set_shader_parameter("invert_mix", 0.0)
			material.set_shader_parameter("strength", lerpf(0.9, 0.0, (u - 0.68) / 0.32))

		if u >= 0.55:
			Engine.time_scale = lerpf(0.30, 1.0, smoothstep(0.55, 1.0, u))
