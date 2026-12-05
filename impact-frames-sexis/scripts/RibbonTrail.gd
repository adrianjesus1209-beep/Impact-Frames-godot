class_name RibbonTrail
extends MeshInstance3D

const SOFT_RIBBON_SHADER: Shader = preload("res://shaders/soft_ribbon.gdshader")

static var _shared_soft_mat: ShaderMaterial

static func get_shared_soft_material() -> ShaderMaterial:
	if _shared_soft_mat == null:
		_shared_soft_mat = ShaderMaterial.new()
		_shared_soft_mat.shader = SOFT_RIBBON_SHADER
		_shared_soft_mat.set_shader_parameter("hdr_boost", 1.28)
		_shared_soft_mat.set_shader_parameter("core_sharpness", 6.5)
		_shared_soft_mat.set_shader_parameter("halo_softness", 2.3)
		_shared_soft_mat.set_shader_parameter("halo_alpha", 0.42)
		_shared_soft_mat.set_shader_parameter("core_tint", Color(0.72, 0.90, 1.0))
		_shared_soft_mat.set_shader_parameter("pulse_speed", 22.0)
		_shared_soft_mat.set_shader_parameter("pulse_freq", 18.0)
	return _shared_soft_mat

var max_points: int = 26
var min_step_dist: float = 2.6
var max_trail_length: float = 0.0
var base_width: float = 0.22
var trail_color: Color = Color(0.58, 0.94, 1.0, 0.75)
var double_cross: bool = false
var billboard_to_camera: bool = false
var beam_mode: bool = false
var electric_jitter: float = 0.0
var hdr_boost: float = 1.0
var soft_feather: float = 0.0
var custom_material: Material
var fade_alpha: float = 1.0
var distance_scale_width: bool = true
var retract_progress: float = 0.0

var _points: Array[Vector3] = []
var _rights: Array[Vector3] = []
var _ups: Array[Vector3] = []
var _imm: ImmediateMesh
var _mat: StandardMaterial3D
var _shader_mat: ShaderMaterial
var _jitter_phase: float = 0.0
var _dirty: bool = false
var _pts_buf: PackedVector3Array = PackedVector3Array()
var _cum_buf: PackedFloat32Array = PackedFloat32Array()
var _billboard_accum: float = 0.0

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	extra_cull_margin = 1000.0
	ignore_occlusion_culling = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_imm = ImmediateMesh.new()
	mesh = _imm

	if custom_material != null:
		material_override = custom_material
	elif soft_feather > 0.0:
		_shader_mat = get_shared_soft_material()
		material_override = _shader_mat
	else:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
		_mat.albedo_color = Color(hdr_boost, hdr_boost, hdr_boost, 1.0)
		material_override = _mat

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _points.size() >= 2 and fade_alpha > 0.005:
		var vp := get_viewport()
		var cam: Camera3D = vp.get_camera_3d() if vp != null else null
		if cam != null and not beam_mode and _points[_points.size() - 1].distance_squared_to(cam.global_position) > 4840000.0:
			_dirty = false
			return
		if electric_jitter > 0.0:
			_jitter_phase += delta * 42.0
			_dirty = true
		elif billboard_to_camera:
			if beam_mode:
				if Main.current_quality == 0:
					_billboard_accum += delta
					if _billboard_accum >= 0.028:
						_billboard_accum = 0.0
						_dirty = true
				else:
					_dirty = true
			else:
				_billboard_accum += delta
				var refresh_dt: float = 0.033
				if cam != null and _points[_points.size() - 1].distance_squared_to(cam.global_position) > 1960000.0:
					refresh_dt = 0.085
				if _billboard_accum >= refresh_dt:
					_billboard_accum = 0.0
					_dirty = true
	if _dirty:
		_dirty = false
		_rebuild()

func clear_trail() -> void:
	_points.clear()
	_rights.clear()
	_ups.clear()
	_dirty = false
	if _imm != null:
		_imm.clear_surfaces()

func set_fade(a: float) -> void:
	fade_alpha = clampf(a, 0.0, 1.0)
	_dirty = true

func set_retract(p: float) -> void:
	retract_progress = clampf(p, 0.0, 1.0)
	_dirty = true

func translate_points(offset: Vector3) -> void:
	if _points.is_empty():
		return
	for i in range(_points.size()):
		_points[i] += offset
	_dirty = true

func get_world_arc_length() -> float:
	var total: float = 0.0
	for i in range(1, _points.size()):
		total += _points[i].distance_to(_points[i - 1])
	return total

func add_point(pos: Vector3, right_axis: Vector3, up_axis: Vector3 = Vector3.UP, immediate_rebuild: bool = true, force: bool = false) -> void:
	if _points.size() >= 2 and not force:
		if _points[_points.size() - 1].distance_squared_to(pos) < min_step_dist * min_step_dist:
			return
	_points.append(pos)
	_rights.append(right_axis)
	_ups.append(up_axis)
	if _points.size() > max_points:
		_points.remove_at(0)
		_rights.remove_at(0)
		_ups.remove_at(0)
	if max_trail_length > 0.0 and _points.size() > 2:
		var acc: float = 0.0
		var cut_idx: int = -1
		for i in range(_points.size() - 1, 0, -1):
			var seg_len: float = _points[i].distance_to(_points[i - 1])
			if acc + seg_len >= max_trail_length:
				var remain: float = maxf(max_trail_length - acc, 0.0)
				var frac: float = clampf(remain / maxf(seg_len, 0.0001), 0.0, 1.0)
				_points[i - 1] = _points[i].lerp(_points[i - 1], frac)
				_rights[i - 1] = _rights[i].lerp(_rights[i - 1], frac).normalized()
				_ups[i - 1] = _ups[i].lerp(_ups[i - 1], frac).normalized()
				cut_idx = i - 1
				break
			acc += seg_len
		for _k in range(cut_idx):
			_points.remove_at(0)
			_rights.remove_at(0)
			_ups.remove_at(0)
	if immediate_rebuild:
		_rebuild()
	else:
		_dirty = true

func _rebuild() -> void:
	if _imm == null:
		return
	if is_inside_tree():
		global_transform = Transform3D.IDENTITY
	if _mat != null:
		_mat.albedo_color = Color(hdr_boost, hdr_boost, hdr_boost, 1.0)
	_imm.clear_surfaces()
	var count: int = _points.size()
	if count < 2 or fade_alpha <= 0.005:
		return

	if billboard_to_camera:
		_emit_billboard_strip(count)
	else:
		_emit_strip(_rights, count)
		if double_cross:
			_emit_strip(_ups, count)

func _emit_billboard_strip(count: int) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() != null else null
	if cam == null:
		_emit_strip(_rights, count)
		return
	var cam_pos: Vector3 = cam.global_position

	if _pts_buf.size() != count:
		_pts_buf.resize(count)
	var pts := _pts_buf
	pts[0] = _points[0]
	pts[count - 1] = _points[count - 1]
	if beam_mode and count >= 3:
		for i in range(1, count - 1):
			pts[i] = _points[i - 1] * 0.22 + _points[i] * 0.56 + _points[i + 1] * 0.22
	else:
		for i in range(1, count - 1):
			pts[i] = _points[i]

	if _cum_buf.size() != count:
		_cum_buf.resize(count)
	var cum_len := _cum_buf
	cum_len[0] = 0.0
	for i in range(1, count):
		cum_len[i] = cum_len[i - 1] + pts[i].distance_to(pts[i - 1])
	var total_len: float = maxf(cum_len[count - 1], 0.001)

	var prev_side: Vector3 = Vector3.ZERO
	_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(count):
		var u: float = cum_len[i] / total_len
		var u_vis: float = clampf((u - retract_progress) / maxf(1.0 - retract_progress, 0.05), 0.0, 1.0) if retract_progress > 0.001 else u
		var tail_fade: float = smoothstep(0.0, 0.20, u_vis) if beam_mode else pow(u_vis, 1.35)
		var head_cap: float = 1.0 - 0.15 * smoothstep(0.95, 1.0, u_vis)

		var p: Vector3 = pts[i]
		var prev_p: Vector3 = pts[maxi(0, i - 1)]
		var next_p: Vector3 = pts[mini(count - 1, i + 1)]
		var tan_dir: Vector3 = next_p - prev_p
		if tan_dir.length_squared() < 0.0001:
			tan_dir = Vector3.FORWARD
		else:
			tan_dir = tan_dir.normalized()

		var to_cam: Vector3 = (cam_pos - p).normalized()
		var side: Vector3 = tan_dir.cross(to_cam)
		if side.length_squared() < 0.015:
			side = prev_side if prev_side.length_squared() > 0.5 else _rights[i]
		else:
			side = side.normalized()
			if i > 0 and prev_side.length_squared() > 0.5 and side.dot(prev_side) < 0.0:
				side = -side
		prev_side = side

		var w: float
		var alpha: float
		if beam_mode:
			var d_scale: float = clampf(0.88 + (p.distance_to(cam_pos) - 35.0) * 0.0042, 0.85, 2.85) if distance_scale_width else 1.0
			w = base_width * d_scale * lerpf(0.60, 1.0, tail_fade) * head_cap * (0.20 + 0.80 * fade_alpha)
			alpha = trail_color.a * tail_fade * fade_alpha
		else:
			var c_scale: float = clampf(1.0 + (p.distance_to(cam_pos) - 60.0) * 0.0048, 1.0, 4.2) if distance_scale_width else 1.0
			w = base_width * c_scale * (0.18 + 0.82 * u_vis)
			alpha = trail_color.a * tail_fade * fade_alpha

		var col := Color(trail_color.r, trail_color.g, trail_color.b, alpha)
		var r: Vector3 = side * w
		_imm.surface_set_color(col)
		_imm.surface_set_uv(Vector2(0.0, u_vis))
		_imm.surface_add_vertex(p - r)
		_imm.surface_set_color(col)
		_imm.surface_set_uv(Vector2(1.0, u_vis))
		_imm.surface_add_vertex(p + r)
	_imm.surface_end()

func _emit_strip(axes: Array[Vector3], count: int) -> void:
	_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(count):
		var t: float = float(i) / float(count - 1)
		var w: float
		var alpha: float
		var tail_fade: float = 1.0
		if beam_mode:
			tail_fade = clampf(t / 0.12, 0.0, 1.0)
			w = base_width * lerpf(0.55, 1.0, tail_fade) * (0.15 + 0.85 * fade_alpha)
			alpha = trail_color.a * tail_fade * fade_alpha
		else:
			w = base_width * (0.15 + 0.85 * t)
			alpha = trail_color.a * pow(t, 1.35) * fade_alpha

		var col := Color(trail_color.r, trail_color.g, trail_color.b, alpha)
		var p: Vector3 = _points[i]
		if electric_jitter > 0.0:
			var j_amp: float = electric_jitter * tail_fade * fade_alpha
			p += (sin(float(i) * 2.7 + _jitter_phase) * _rights[i] + cos(float(i) * 3.3 - _jitter_phase * 1.3) * _ups[i]) * j_amp
		var r: Vector3 = axes[i] * w
		_imm.surface_set_color(col)
		_imm.surface_set_uv(Vector2(0.0, t))
		_imm.surface_add_vertex(p - r)
		_imm.surface_set_color(col)
		_imm.surface_set_uv(Vector2(1.0, t))
		_imm.surface_add_vertex(p + r)
	_imm.surface_end()
