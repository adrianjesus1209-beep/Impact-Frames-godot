class_name MegaBeam
extends Node3D

const BEAM_SHADER: Shader = preload("res://shaders/beam_energy.gdshader")
const RING_COUNT: int = 6
const ARC_COUNT: int = 3
const ARC_SEGMENTS: int = 18

var _beam_pivot: Node3D
var _core_mesh: MeshInstance3D
var _sheath_mesh: MeshInstance3D
var _aura_mesh: MeshInstance3D
var _muzzle_flare: MeshInstance3D
var _impact_flare: MeshInstance3D
var _impact_ring: MeshInstance3D

var _rings: Array[MeshInstance3D] = []
var _ring_phases: PackedFloat32Array = PackedFloat32Array()

var _arc_meshes: Array[ImmediateMesh] = []
var _arc_nodes: Array[MeshInstance3D] = []

var _core_mat: ShaderMaterial
var _sheath_mat: ShaderMaterial
var _aura_mat: ShaderMaterial

var _power: float = 0.0
var _time: float = 0.0
var current_smoothness: float = 0.0
var current_settle: float = 0.0

func _ready() -> void:
	_beam_pivot = Node3D.new()
	add_child(_beam_pivot)

	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = 1.05
	core_cyl.bottom_radius = 1.05
	core_cyl.height = 1.0
	core_cyl.radial_segments = 14
	core_cyl.cap_top = false
	core_cyl.cap_bottom = false
	_core_mat = ShaderMaterial.new()
	_core_mat.shader = BEAM_SHADER
	_core_mat.set_shader_parameter("core_color", Color(0.95, 0.99, 1.0, 1.0))
	_core_mat.set_shader_parameter("outer_color", Color(0.65, 0.92, 1.0, 1.0))
	_core_mat.set_shader_parameter("energy_intensity", 1.35)
	_core_mat.set_shader_parameter("alpha_scale", 0.95)
	_core_mat.set_shader_parameter("edge_softness", 1.6)
	_core_mat.set_shader_parameter("scroll_speed", 14.0)
	_core_mesh = MeshInstance3D.new()
	_core_mesh.mesh = core_cyl
	_core_mesh.material_override = _core_mat
	_core_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_core_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_pivot.add_child(_core_mesh)

	var sheath_cyl := CylinderMesh.new()
	sheath_cyl.top_radius = 2.75
	sheath_cyl.bottom_radius = 2.75
	sheath_cyl.height = 1.0
	sheath_cyl.radial_segments = 18
	sheath_cyl.cap_top = false
	sheath_cyl.cap_bottom = false
	_sheath_mat = ShaderMaterial.new()
	_sheath_mat.shader = BEAM_SHADER
	_sheath_mat.set_shader_parameter("core_color", Color(0.90, 0.98, 1.0, 1.0))
	_sheath_mat.set_shader_parameter("outer_color", Color(0.08, 0.82, 1.0, 1.0))
	_sheath_mat.set_shader_parameter("energy_intensity", 1.35)
	_sheath_mat.set_shader_parameter("alpha_scale", 0.44)
	_sheath_mat.set_shader_parameter("edge_softness", 2.8)
	_sheath_mat.set_shader_parameter("scroll_speed", 18.0)
	_sheath_mat.set_shader_parameter("pulse_freq", 26.0)
	_sheath_mesh = MeshInstance3D.new()
	_sheath_mesh.mesh = sheath_cyl
	_sheath_mesh.material_override = _sheath_mat
	_sheath_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_sheath_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_pivot.add_child(_sheath_mesh)

	var aura_cyl := CylinderMesh.new()
	aura_cyl.top_radius = 4.6
	aura_cyl.bottom_radius = 4.6
	aura_cyl.height = 1.0
	aura_cyl.radial_segments = 18
	aura_cyl.cap_top = false
	aura_cyl.cap_bottom = false
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = BEAM_SHADER
	_aura_mat.set_shader_parameter("core_color", Color(0.28, 0.85, 1.0, 1.0))
	_aura_mat.set_shader_parameter("outer_color", Color(0.45, 0.25, 1.0, 1.0))
	_aura_mat.set_shader_parameter("energy_intensity", 0.90)
	_aura_mat.set_shader_parameter("scroll_speed", 24.0)
	_aura_mat.set_shader_parameter("alpha_scale", 0.22)
	_aura_mat.set_shader_parameter("edge_softness", 3.4)
	_aura_mesh = MeshInstance3D.new()
	_aura_mesh.mesh = aura_cyl
	_aura_mesh.material_override = _aura_mat
	_aura_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_pivot.add_child(_aura_mesh)

	var flare_sp := SphereMesh.new()
	flare_sp.radius = 1.85
	flare_sp.height = 3.7
	var flare_mat := StandardMaterial3D.new()
	flare_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flare_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flare_mat.albedo_color = Color(0.45, 0.88, 1.15)
	_muzzle_flare = MeshInstance3D.new()
	_muzzle_flare.mesh = flare_sp
	_muzzle_flare.material_override = flare_mat
	_muzzle_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_pivot.add_child(_muzzle_flare)

	var imp_sp := SphereMesh.new()
	imp_sp.radius = 2.5
	imp_sp.height = 5.0
	var imp_flare_mat := StandardMaterial3D.new()
	imp_flare_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	imp_flare_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	imp_flare_mat.albedo_color = Color(0.55, 0.95, 1.25)
	_impact_flare = MeshInstance3D.new()
	_impact_flare.mesh = imp_sp
	_impact_flare.material_override = imp_flare_mat
	_impact_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_pivot.add_child(_impact_flare)

	var imp_ring_mesh := TorusMesh.new()
	imp_ring_mesh.inner_radius = 3.8
	imp_ring_mesh.outer_radius = 5.6
	imp_ring_mesh.rings = 20
	imp_ring_mesh.ring_segments = 8
	var imp_ring_mat := StandardMaterial3D.new()
	imp_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	imp_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	imp_ring_mat.albedo_color = Color(0.45, 0.85, 1.15)
	_impact_ring = MeshInstance3D.new()
	_impact_ring.mesh = imp_ring_mesh
	_impact_ring.material_override = imp_ring_mat
	_impact_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_impact_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_pivot.add_child(_impact_ring)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.1
	ring_mesh.outer_radius = 3.1
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.albedo_color = Color(0.32, 0.78, 1.05)

	_ring_phases.resize(RING_COUNT)
	for i in range(RING_COUNT):
		var r := MeshInstance3D.new()
		r.mesh = ring_mesh
		r.material_override = ring_mat
		r.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam_pivot.add_child(r)
		_rings.append(r)
		_ring_phases[i] = float(i) / float(RING_COUNT)

	var arc_mat := StandardMaterial3D.new()
	arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arc_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	arc_mat.albedo_color = Color(0.50, 0.95, 1.25)
	for i in range(ARC_COUNT):
		var imm := ImmediateMesh.new()
		var node := MeshInstance3D.new()
		node.mesh = imm
		node.material_override = arc_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam_pivot.add_child(node)
		_arc_meshes.append(imm)
		_arc_nodes.append(node)

	visible = false

func set_beam_state(active: bool, length: float, hit_terrain: bool, delta: float, power_override: float = -1.0, fire_elapsed: float = 0.0) -> void:
	_time += delta
	if power_override >= 0.0:
		_power = clampf(power_override, 0.0, 1.0)
	else:
		var target_power: float = 1.0 if active else 0.0
		var rate: float = 18.0 if active else 14.0
		_power = lerpf(_power, target_power, 1.0 - exp(-rate * delta))

	if _power <= 0.015:
		current_smoothness = 0.0
		current_settle = 0.0
		visible = false
		return
	visible = true

	var smooth_in: float = smoothstep(4.8, 5.5, fire_elapsed)
	var settle: float = smoothstep(5.85, 6.95, fire_elapsed)
	var blue_boost: float = smooth_in * lerpf(0.45, 1.0, settle)
	current_smoothness = lerpf(0.0, lerpf(1.0, 0.78, settle), smooth_in)
	current_settle = settle

	if _core_mat != null:
		_core_mat.set_shader_parameter(&"smoothness", current_smoothness)
		_core_mat.set_shader_parameter(&"energy_intensity", lerpf(1.35, 2.85, blue_boost))
		_core_mat.set_shader_parameter(&"core_color", Color(0.95, 0.99, 1.0, 1.0))
		_core_mat.set_shader_parameter(&"outer_color", Color(0.65, 0.92, 1.0, 1.0).lerp(Color(0.18, 0.68, 1.0, 1.0), blue_boost))
	if _sheath_mat != null:
		_sheath_mat.set_shader_parameter(&"smoothness", current_smoothness)
		_sheath_mat.set_shader_parameter(&"energy_intensity", lerpf(1.35, 3.10, blue_boost))
		_sheath_mat.set_shader_parameter(&"core_color", Color(0.90, 0.98, 1.0, 1.0).lerp(Color(0.35, 0.82, 1.0, 1.0), blue_boost))
		_sheath_mat.set_shader_parameter(&"outer_color", Color(0.08, 0.82, 1.0, 1.0).lerp(Color(0.04, 0.45, 1.0, 1.0), blue_boost))
		_sheath_mat.set_shader_parameter(&"alpha_scale", lerpf(0.44, 0.68, blue_boost))
	if _aura_mat != null:
		_aura_mat.set_shader_parameter(&"smoothness", current_smoothness)
		_aura_mat.set_shader_parameter(&"energy_intensity", lerpf(0.90, 2.15, blue_boost))
		_aura_mat.set_shader_parameter(&"core_color", Color(0.28, 0.85, 1.0, 1.0).lerp(Color(0.08, 0.58, 1.0, 1.0), blue_boost))
		_aura_mat.set_shader_parameter(&"outer_color", Color(0.45, 0.25, 1.0, 1.0).lerp(Color(0.04, 0.34, 1.0, 1.0), blue_boost))
		_aura_mat.set_shader_parameter(&"alpha_scale", lerpf(0.22, 0.40, blue_boost))

	var pulse_amp: float = lerpf(0.16, lerpf(0.008, 0.025, settle), smooth_in)
	var pulse: float = 1.0 + pulse_amp * sin(_time * lerpf(48.0, 18.0, smooth_in))
	var rad: float = _power * pulse
	var core_mul: float = lerpf(1.0, lerpf(1.18, 1.65, settle), smooth_in)
	var sheath_mul: float = lerpf(1.0, lerpf(0.68, 1.55, settle), smooth_in)
	var aura_mul: float = lerpf(1.0, lerpf(0.48, 1.48, settle), smooth_in)
	var half_len: float = length * 0.5

	_core_mesh.scale = Vector3(rad * core_mul, length, rad * core_mul)
	_core_mesh.position = Vector3(0.0, 0.0, -half_len)

	_sheath_mesh.scale = Vector3(rad * sheath_mul, length, rad * sheath_mul)
	_sheath_mesh.position = Vector3(0.0, 0.0, -half_len)

	_aura_mesh.scale = Vector3(rad * aura_mul, length, rad * aura_mul)
	_aura_mesh.position = Vector3(0.0, 0.0, -half_len)

	var muzzle_wobble: float = lerpf(0.28, 0.04, smooth_in)
	_muzzle_flare.scale = Vector3.ONE * (_power * (0.85 + muzzle_wobble * sin(_time * 60.0)))

	_impact_flare.visible = hit_terrain
	_impact_ring.visible = hit_terrain
	if hit_terrain:
		_impact_flare.position = Vector3(0.0, 0.0, -length)
		var imp_wobble: float = lerpf(0.8, 0.14, smooth_in)
		_impact_flare.scale = Vector3.ONE * (_power * (3.2 + imp_wobble * sin(_time * 55.0)))
		var ir_sc: float = _power * (1.4 + 0.7 * fmod(_time * 4.5, 1.0))
		_impact_ring.position = Vector3(0.0, 0.0, -length + 1.5)
		_impact_ring.scale = Vector3(ir_sc, ir_sc, ir_sc)

	var travel_span: float = minf(length, 540.0)
	var ring_vis: float = lerpf(1.0, lerpf(0.0, 0.55, settle), smooth_in)
	var ring_speed: float = lerpf(2.6, 1.35, smooth_in)
	for i in range(RING_COUNT):
		var ph: float = fmod(_ring_phases[i] + delta * ring_speed, 1.0)
		_ring_phases[i] = ph
		var r: MeshInstance3D = _rings[i]
		if ring_vis <= 0.03:
			r.visible = false
			continue
		r.visible = true
		r.position = Vector3(0.0, 0.0, -ph * travel_span)
		var ring_scale: float = _power * ring_vis * lerpf(lerpf(0.65, 2.2, ph), lerpf(1.15, 1.65, ph), smooth_in)
		r.scale = Vector3(ring_scale, ring_scale, ring_scale)

	var arc_vis: float = lerpf(1.0, lerpf(0.0, 0.85, settle), smooth_in)
	var arc_calm: float = smooth_in * settle
	_rebuild_lightning_arcs(minf(length, 850.0), arc_vis, arc_calm)

func _rebuild_lightning_arcs(arc_len: float, arc_vis: float = 1.0, arc_calm: float = 0.0) -> void:
	for a_idx in range(ARC_COUNT):
		var imm: ImmediateMesh = _arc_meshes[a_idx]
		imm.clear_surfaces()
		if arc_len < 10.0 or arc_vis <= 0.02:
			continue
		var phase_off: float = float(a_idx) * PI
		var ribbon_w: float = 0.42 * _power * arc_vis
		var arc_rad_mul: float = lerpf(lerpf(0.45, 1.0, arc_vis), 1.38, arc_calm)
		imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for s in range(ARC_SEGMENTS + 1):
			var t: float = float(s) / float(ARC_SEGMENTS)
			var z: float = -t * arc_len
			var spiral_ang: float = t * 14.0 - _time * lerpf(18.0, 10.0, arc_calm) + phase_off
			var jitter: float = 0.7 + lerpf(0.6, 0.14, arc_calm) * sin(t * 29.0 + _time * lerpf(45.0, 18.0, arc_calm) + phase_off)
			var rad: float = (2.4 + 1.8 * jitter) * _power * arc_rad_mul * (0.35 + 0.65 * sin(t * PI))
			var center := Vector3(cos(spiral_ang) * rad, sin(spiral_ang) * rad, z)
			var side := Vector3(-sin(spiral_ang), cos(spiral_ang), 0.0) * ribbon_w
			imm.surface_add_vertex(center - side)
			imm.surface_add_vertex(center + side)
		imm.surface_end()
