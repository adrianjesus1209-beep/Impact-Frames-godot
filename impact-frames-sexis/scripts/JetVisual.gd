class_name JetVisual
extends Node3D

const JET_MODEL_PATH: String = "res://assets/models/cheetah_d2_south_africa.glb"
const PROTA_ASALTO_PATH: String = "res://assets/models/protas/prota_asalto.glb"
const PROTA_VELOZ_PATH: String = "res://assets/models/protas/prota_veloz.glb"
const PROTA_MISILERO_PATH: String = "res://assets/models/protas/prota_misilero.glb"

const ENEMIGO1_PATH: String = "res://assets/models/enemigo1.glb"
const NAVE1_PATH: String = "res://assets/models/nave1.glb"
const JEFE1_PATH: String = "res://assets/models/jefe1.glb"
const JEFE2_PATH: String = "res://assets/models/jefe2.glb"
const L19_PATH: String = "res://assets/models/enemigos/l19_novi.glb"
const L39_PATH: String = "res://assets/models/enemigos/l39_albatros.glb"
const HARRIER_PATH: String = "res://assets/models/enemigos/sea_harrier.glb"
const JAGUAR_PATH: String = "res://assets/models/enemigos/jaguar_a.glb"
const F117_PATH: String = "res://assets/models/enemigos/f117_stealth.glb"
const JJ1_PATH: String = "res://assets/models/enemigos/stealth_jj1.glb"

const SUPREME_MODEL_PATH: String = "res://assets/models/nave_suprema.glb"
const CRUCERO_PIRATA_PATH: String = "res://assets/models/jefes/crucero_pirata.glb"
const HALCON_CARMESI_PATH: String = "res://assets/models/jefes/halcon_carmesi.glb"
const SPACESHIP_4_PATH: String = "res://assets/models/jefes/spaceship_4.glb"

const MACH_CONE_SHADER: Shader = preload("res://shaders/mach_cone.gdshader")

static var _scene_cache: Dictionary = {}
static var _threaded_requests: Dictionary = {}
static var _failed_requests: Dictionary = {}
static var _shared_mach_warmup_mat: ShaderMaterial
static var _shared_hit_flash_mat: StandardMaterial3D
static var _shared_inner_plume_mat: StandardMaterial3D
static var _shared_beacon_sphere_player: SphereMesh
static var _shared_beacon_sphere_enemy: SphereMesh
static var _shared_beacon_mats: Dictionary = {}

static func is_model_ready(path: String) -> bool:
	return _scene_cache.has(path)

static func is_model_failed(path: String) -> bool:
	return _failed_requests.has(path)

static func get_model_load_progress(path: String) -> float:
	if _scene_cache.has(path):
		return 1.0
	if not _threaded_requests.has(path):
		return 0.0
	var prog := []
	var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path, prog)
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		return 1.0
	if prog.size() > 0:
		return clampf(float(prog[0]), 0.0, 0.99)
	return 0.0

static func request_model_async(path: String) -> void:
	if path.is_empty() or _scene_cache.has(path) or _threaded_requests.has(path) or _failed_requests.has(path):
		return
	if not ResourceLoader.exists(path):
		_failed_requests[path] = true
		return
	var err: Error = ResourceLoader.load_threaded_request(path, "PackedScene")
	if err == OK:
		_threaded_requests[path] = true
	else:
		_failed_requests[path] = true

static func poll_model_async(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not _threaded_requests.has(path):
		return null
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_threaded_requests.erase(path)
		var res: Resource = ResourceLoader.load_threaded_get(path)
		if res is PackedScene:
			var ps: PackedScene = res as PackedScene
			_scene_cache[path] = ps
			return ps
		_failed_requests[path] = true
		return null
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_threaded_requests.erase(path)
		_failed_requests[path] = true
		return null
	return null

static func preload_model_sync(path: String) -> void:
	if not _scene_cache.has(path):
		get_model_scene(path)

static func get_model_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if _threaded_requests.has(path):
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_threaded_requests.erase(path)
			var threaded_res: Resource = ResourceLoader.load_threaded_get(path)
			if threaded_res is PackedScene:
				var threaded_ps: PackedScene = threaded_res as PackedScene
				_scene_cache[path] = threaded_ps
				return threaded_ps
	var res: Resource = ResourceLoader.load(path)
	if res is PackedScene:
		var ps: PackedScene = res as PackedScene
		_scene_cache[path] = ps
		return ps
	return null

static func get_shared_mach_warmup_mat() -> ShaderMaterial:
	if _shared_mach_warmup_mat == null:
		_shared_mach_warmup_mat = ShaderMaterial.new()
		_shared_mach_warmup_mat.shader = MACH_CONE_SHADER
		_shared_mach_warmup_mat.set_shader_parameter("intensity", 0.05)
	return _shared_mach_warmup_mat

static func get_shared_hit_flash_mat() -> StandardMaterial3D:
	if _shared_hit_flash_mat == null:
		_shared_hit_flash_mat = StandardMaterial3D.new()
		_shared_hit_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_hit_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_hit_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shared_hit_flash_mat.albedo_color = Color(0.95, 0.85, 0.72, 0.72)
	return _shared_hit_flash_mat

var nose_muzzle: Marker3D
var left_gun_muzzle: Marker3D
var right_gun_muzzle: Marker3D
var left_wingtip: Marker3D
var right_wingtip: Marker3D
var exhaust_point: Marker3D

var _model_root: Node3D
var _outer_plume: MeshInstance3D
var _inner_plume: MeshInstance3D
var _plume_ring: MeshInstance3D
var _plume_ring_mat: StandardMaterial3D
var _afterburner_light: OmniLight3D
var _plume_outer_mat: StandardMaterial3D
var _left_trail: RibbonTrail
var _right_trail: RibbonTrail

var _is_enemy: bool = false
var _enemy_meshes: Array[MeshInstance3D] = []
var _muzzle_charge_orb: MeshInstance3D
var _muzzle_charge_mat: StandardMaterial3D
var _muzzle_charge_amount: float = 0.0
var _enemy_ring: MeshInstance3D
var _enemy_ring_mat: StandardMaterial3D
var _extra_outer_plumes: Array[MeshInstance3D] = []
var _extra_inner_plumes: Array[MeshInstance3D] = []
var _extra_enemy_rings: Array[MeshInstance3D] = []
var _hit_flash_timer: float = 0.0
var _pulse_time: float = 0.0
var _outer_base_z: float = 1.5
var _inner_base_z: float = 0.85

var _mach_aura_root: Node3D
var _mach_parts: Array[MeshInstance3D] = []
var _mach_aura_mats: Array[ShaderMaterial] = []
var _mach_base_scrolls: PackedFloat32Array = PackedFloat32Array()
var _mach_collars: Array[MeshInstance3D] = []
var _mach_intensity: float = 0.0
var _mach_time: float = 0.0

func setup(is_enemy: bool, enemy_tier: int = 0) -> void:
	_is_enemy = is_enemy
	_create_markers()
	_instantiate_model(is_enemy, enemy_tier)
	_create_thruster_plume(is_enemy, enemy_tier)
	_create_wingtip_beacons(is_enemy, enemy_tier)
	if not is_enemy or Main.current_quality != 0:
		_create_contrails(is_enemy, enemy_tier)
	if not is_enemy:
		_create_mach_wind_aura()

func set_afterburner_light_enabled(enabled: bool) -> void:
	if _afterburner_light != null:
		_afterburner_light.visible = enabled

func _create_markers() -> void:
	nose_muzzle = Marker3D.new()
	nose_muzzle.position = Vector3(0.0, 0.08, -7.25)
	add_child(nose_muzzle)

	left_gun_muzzle = Marker3D.new()
	left_gun_muzzle.position = Vector3(-0.58, 0.05, -2.4)
	add_child(left_gun_muzzle)

	right_gun_muzzle = Marker3D.new()
	right_gun_muzzle.position = Vector3(0.58, 0.05, -2.4)
	add_child(right_gun_muzzle)

	left_wingtip = Marker3D.new()
	left_wingtip.position = Vector3(-3.36, 0.0, 4.04)
	add_child(left_wingtip)

	right_wingtip = Marker3D.new()
	right_wingtip.position = Vector3(3.36, 0.0, 4.04)
	add_child(right_wingtip)

	exhaust_point = Marker3D.new()
	exhaust_point.position = Vector3(0.0, 0.47, 6.14)
	add_child(exhaust_point)

func _instantiate_model(is_enemy: bool, enemy_tier: int) -> void:
	if not is_enemy:
		var p_variant: int = clampi(enemy_tier, 0, 3)
		if p_variant == 0:
			var player_sc: PackedScene = get_model_scene(JET_MODEL_PATH)
			_model_root = player_sc.instantiate() as Node3D
			_model_root.rotation_degrees = Vector3(0.0, 90.0, 0.0)
			_model_root.scale = Vector3.ONE * 0.075
			add_child(_model_root)
			_configure_model_nodes(_model_root, false, 0)
			return

		var p_path: String = PROTA_ASALTO_PATH
		var p_rot: float = 180.0
		var p_scale: float = 0.563
		var p_ctr := Vector3(0.00, 0.82, 2.05)
		var w_x: float = 5.42
		var w_y: float = -0.17
		var w_z: float = 2.45
		var ex_y: float = -0.46
		var ex_z: float = 5.22
		var gun_x: float = 0.72
		var gun_y: float = -0.22
		var gun_z: float = -2.2
		if p_variant == 2:
			p_path = PROTA_VELOZ_PATH
			p_scale = 2.73
			p_ctr = Vector3(0.00, 0.27, 0.00)
			w_x = 3.85
			w_y = -1.32
			w_z = 2.01
			ex_y = -0.88
			ex_z = 5.52
			gun_x = 0.78
			gun_y = -0.58
			gun_z = -2.5
		elif p_variant == 3:
			p_path = PROTA_MISILERO_PATH
			p_scale = 0.104
			p_ctr = Vector3(-0.02, 14.91, 44.73)
			w_x = 5.52
			w_y = -0.01
			w_z = 2.71
			ex_y = 0.00
			ex_z = 5.55
			gun_x = 5.46
			gun_y = -0.01
			gun_z = 1.30

		var p_sc: PackedScene = get_model_scene(p_path)
		if p_sc != null:
			_model_root = p_sc.instantiate() as Node3D
			var p_basis := Basis(Vector3.UP, deg_to_rad(p_rot))
			_model_root.rotation_degrees = Vector3(0.0, p_rot, 0.0)
			_model_root.scale = Vector3.ONE * p_scale
			_model_root.position = -(p_basis * p_ctr) * p_scale
			add_child(_model_root)
			_configure_model_nodes(_model_root, false, p_variant)
		left_wingtip.position = Vector3(-w_x, w_y, w_z)
		right_wingtip.position = Vector3(w_x, w_y, w_z)
		left_gun_muzzle.position = Vector3(-gun_x, gun_y, gun_z)
		right_gun_muzzle.position = Vector3(gun_x, gun_y, gun_z)
		exhaust_point.position = Vector3(0.0, ex_y, ex_z)
		nose_muzzle.position = Vector3(0.0, 0.08, -6.8)
		return

	var model_path: String = ENEMIGO1_PATH
	var rot_y_deg: float = 90.0
	var uniform_scale: float = 14.0 / 152.251
	var raw_center := Vector3(31.12, 3.44, 0.0)
	var half_span: float = 4.2
	var half_len: float = 7.2

	if enemy_tier == 1:
		model_path = NAVE1_PATH
		rot_y_deg = 0.0
		uniform_scale = 17.5 / 918.985
		raw_center = Vector3(0.0, 37.11, -2.78)
		half_span = 12.5
		half_len = 8.8
	elif enemy_tier == 2:
		model_path = JEFE1_PATH
		rot_y_deg = 90.0
		uniform_scale = 44.0 / 98.587
		raw_center = Vector3(-4.25, 6.72, 0.0)
		half_span = 26.5
		half_len = 22.0
	elif enemy_tier == 3:
		model_path = JEFE2_PATH
		rot_y_deg = 180.0
		uniform_scale = 24.0 / 24.003
		raw_center = Vector3(0.0, 0.02, 3.97)
		half_span = 7.8
		half_len = 12.2
	elif enemy_tier == 4:
		model_path = L19_PATH
		rot_y_deg = 90.0
		uniform_scale = 14.0 / 111.90
		raw_center = Vector3(0.33, 4.78, 0.00)
		half_span = 4.4
		half_len = 7.0
	elif enemy_tier == 5:
		model_path = L39_PATH
		rot_y_deg = 180.0
		uniform_scale = 15.0 / 12.15
		raw_center = Vector3(0.00, 0.90, 0.22)
		half_span = 5.8
		half_len = 7.5
	elif enemy_tier == 6:
		model_path = HARRIER_PATH
		rot_y_deg = 180.0
		uniform_scale = 16.5 / 14.01
		raw_center = Vector3(0.00, 0.57, -0.42)
		half_span = 4.5
		half_len = 8.2
	elif enemy_tier == 7:
		model_path = JAGUAR_PATH
		rot_y_deg = 180.0
		uniform_scale = 18.0 / 17.13
		raw_center = Vector3(0.00, 1.04, 1.28)
		half_span = 4.6
		half_len = 9.0
	elif enemy_tier == 8:
		model_path = F117_PATH
		rot_y_deg = 180.0
		uniform_scale = 20.5 / 20.70
		raw_center = Vector3(0.00, 0.74, -0.12)
		half_span = 6.5
		half_len = 10.2
	elif enemy_tier >= 9:
		model_path = JJ1_PATH
		rot_y_deg = 180.0
		uniform_scale = 26.0 / 19.06
		raw_center = Vector3(0.00, 0.16, 2.93)
		half_span = 8.2
		half_len = 13.0

	var scene: PackedScene = get_model_scene(model_path)
	if scene == null:
		return
	_model_root = scene.instantiate() as Node3D
	var rot_basis := Basis(Vector3.UP, deg_to_rad(rot_y_deg))
	_model_root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	_model_root.scale = Vector3.ONE * uniform_scale
	_model_root.position = -(rot_basis * raw_center) * uniform_scale
	add_child(_model_root)

	nose_muzzle.position = Vector3(0.0, 0.1, -half_len)
	left_gun_muzzle.position = Vector3(-half_span * 0.42, 0.0, -half_len * 0.35)
	right_gun_muzzle.position = Vector3(half_span * 0.42, 0.0, -half_len * 0.35)
	if enemy_tier == 0:
		left_wingtip.position = Vector3(-3.85, -0.48, 4.95)
		right_wingtip.position = Vector3(3.85, -0.48, 4.95)
		exhaust_point.position = Vector3(0.0, -0.26, 6.96)
	elif enemy_tier == 1:
		left_wingtip.position = Vector3(-13.94, -0.64, 0.22)
		right_wingtip.position = Vector3(13.94, -0.64, 0.22)
		exhaust_point.position = Vector3(0.0, 0.0, 6.58)
	elif enemy_tier == 2:
		left_wingtip.position = Vector3(-28.55, -7.55, -6.25)
		right_wingtip.position = Vector3(28.55, -7.55, -6.25)
		exhaust_point.position = Vector3(0.0, -2.24, 16.43)
	elif enemy_tier == 3:
		left_wingtip.position = Vector3(-7.77, -0.02, 2.45)
		right_wingtip.position = Vector3(7.77, -0.02, 2.45)
		exhaust_point.position = Vector3(0.0, -0.02, 11.95)
	elif enemy_tier == 4:
		left_wingtip.position = Vector3(-4.34, -0.64, 2.92)
		right_wingtip.position = Vector3(4.34, -0.64, 2.92)
		exhaust_point.position = Vector3(0.0, -0.38, 6.82)
	elif enemy_tier == 5:
		left_wingtip.position = Vector3(-5.79, -1.56, 0.34)
		right_wingtip.position = Vector3(5.79, -1.56, 0.34)
		exhaust_point.position = Vector3(0.0, -1.14, 6.58)
	elif enemy_tier == 6:
		left_wingtip.position = Vector3(-4.43, -1.07, 2.17)
		right_wingtip.position = Vector3(4.43, -1.07, 2.17)
		exhaust_point.position = Vector3(0.0, -0.68, 1.45)
	elif enemy_tier == 7:
		left_wingtip.position = Vector3(-4.48, -0.59, 4.05)
		right_wingtip.position = Vector3(4.48, -0.59, 4.05)
		exhaust_point.position = Vector3(0.0, -1.08, 6.04)
	elif enemy_tier == 8:
		left_wingtip.position = Vector3(-6.45, -0.55, 7.10)
		right_wingtip.position = Vector3(6.45, -0.55, 7.10)
		exhaust_point.position = Vector3(0.0, -0.48, 7.02)
	elif enemy_tier >= 9:
		left_wingtip.position = Vector3(-7.85, 0.15, 2.20)
		right_wingtip.position = Vector3(7.85, 0.15, 2.20)
		exhaust_point.position = Vector3(0.0, -0.44, 10.65)

	_configure_model_nodes(_model_root, true, enemy_tier)

func _configure_model_nodes(node: Node, is_enemy: bool, enemy_tier: int) -> void:
	if not is_enemy and "mesh_164" in node.name:
		if node is Node3D:
			(node as Node3D).visible = false
		for child in node.get_children():
			_configure_model_nodes(child, is_enemy, enemy_tier)
		return

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if is_enemy:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_apply_enemy_tint(mi, enemy_tier)
		elif "mesh_315" in mi.name:
			_apply_player_canopy_glow(mi)
	for child in node.get_children():
		_configure_model_nodes(child, is_enemy, enemy_tier)

func _apply_player_canopy_glow(mi: MeshInstance3D) -> void:
	var m := mi.get_active_material(0)
	if m is StandardMaterial3D:
		var dup := m.duplicate() as StandardMaterial3D
		dup.emission_enabled = true
		dup.emission = Color(0.10, 0.65, 0.95)
		dup.emission_energy_multiplier = 0.65
		mi.set_surface_override_material(0, dup)

func _apply_enemy_tint(mi: MeshInstance3D, _enemy_tier: int) -> void:
	_enemy_meshes.append(mi)

func _create_thruster_plume(is_enemy: bool, enemy_tier: int) -> void:
	var plume_col := Color(0.18, 0.85, 1.0, 0.78)
	if is_enemy:
		if enemy_tier == 2:
			plume_col = Color(1.0, 0.12, 0.06, 0.95)
		elif enemy_tier < 2:
			plume_col = Color(1.0, 0.30, 0.08, 0.90)
		else:
			plume_col = Color(1.0, 0.15, 0.55, 0.92)

	var outer_top_r: float = 0.03
	var outer_r: float = 0.36
	var outer_h: float = 3.2
	var inner_top_r: float = 0.02
	var inner_r: float = 0.21
	var inner_h: float = 1.8
	var ring_in: float = 0.24
	var ring_out: float = 0.40
	var ring_z: float = 0.08
	var plume_x_offsets: Array[float] = []

	if not is_enemy:
		if enemy_tier == 1:
			_outer_base_z = 1.25
			_inner_base_z = 0.70
			outer_r = 0.24
			outer_h = 2.6
			inner_r = 0.14
			inner_h = 1.45
			ring_in = 0.16
			ring_out = 0.26
			plume_x_offsets.assign([-0.80, 0.80])
		elif enemy_tier == 2:
			_outer_base_z = 1.25
			_inner_base_z = 0.70
			outer_r = 0.34
			outer_h = 2.6
			inner_r = 0.19
			inner_h = 1.45
			ring_in = 0.22
			ring_out = 0.36
			plume_x_offsets.assign([0.0])
		elif enemy_tier == 3:
			_outer_base_z = 1.35
			_inner_base_z = 0.74
			outer_r = 0.34
			outer_h = 2.8
			inner_r = 0.19
			inner_h = 1.55
			ring_in = 0.24
			ring_out = 0.36
			plume_x_offsets.assign([-1.55, 1.55])
		else:
			_outer_base_z = 1.48
			_inner_base_z = 0.82
			plume_x_offsets.assign([0.0])
	elif enemy_tier == 0:
		_outer_base_z = 1.98
		_inner_base_z = 1.12
		outer_top_r = 0.03
		outer_r = 0.40
		outer_h = 4.2
		inner_top_r = 0.02
		inner_r = 0.22
		inner_h = 2.4
		ring_in = 0.28
		ring_out = 0.44
		ring_z = 0.10
		plume_x_offsets.assign([0.0])
	elif enemy_tier == 1:
		_outer_base_z = 2.15
		_inner_base_z = 1.20
		outer_top_r = 0.03
		outer_r = 0.39
		outer_h = 4.6
		inner_top_r = 0.02
		inner_r = 0.22
		inner_h = 2.6
		ring_in = 0.28
		ring_out = 0.44
		ring_z = 0.10
		plume_x_offsets.assign([-2.76, 2.76])
	elif enemy_tier == 2:
		_outer_base_z = 5.40
		_inner_base_z = 2.85
		outer_top_r = 0.08
		outer_r = 1.48
		outer_h = 11.5
		inner_top_r = 0.05
		inner_r = 0.78
		inner_h = 6.2
		ring_in = 1.10
		ring_out = 1.58
		ring_z = 0.15
		plume_x_offsets.assign([-7.88, 7.88])
	elif enemy_tier == 4 or enemy_tier == 5:
		_outer_base_z = 1.78
		_inner_base_z = 1.00
		outer_top_r = 0.03
		outer_r = 0.32
		outer_h = 3.8
		inner_top_r = 0.02
		inner_r = 0.18
		inner_h = 2.1
		ring_in = 0.22
		ring_out = 0.36
		ring_z = 0.08
		plume_x_offsets.assign([0.0])
	elif enemy_tier == 6:
		# Sea Harrier: doble tobera vectorial lateral Pegasus
		_outer_base_z = 1.15
		_inner_base_z = 0.65
		outer_top_r = 0.02
		outer_r = 0.22
		outer_h = 2.4
		inner_top_r = 0.015
		inner_r = 0.12
		inner_h = 1.35
		ring_in = 0.14
		ring_out = 0.24
		ring_z = 0.06
		plume_x_offsets.assign([-0.88, 0.88])
	elif enemy_tier == 8:
		# F-117: escapes furtivos sin conos traseros
		plume_x_offsets.clear()
	elif enemy_tier == 7:
		_outer_base_z = 1.60
		_inner_base_z = 0.90
		outer_top_r = 0.02
		outer_r = 0.24
		outer_h = 3.4
		inner_top_r = 0.015
		inner_r = 0.13
		inner_h = 1.9
		ring_in = 0.16
		ring_out = 0.26
		ring_z = 0.08
		plume_x_offsets.assign([-0.35, 0.35])
	elif enemy_tier >= 9:
		_outer_base_z = 2.75
		_inner_base_z = 1.52
		outer_top_r = 0.05
		outer_r = 0.88
		outer_h = 5.8
		inner_top_r = 0.03
		inner_r = 0.50
		inner_h = 3.2
		ring_in = 0.65
		ring_out = 0.94
		ring_z = 0.10
		plume_x_offsets.assign([0.0])
	else:
		_outer_base_z = 2.95
		_inner_base_z = 1.65
		outer_top_r = 0.04
		outer_r = 0.50
		outer_h = 6.2
		inner_top_r = 0.02
		inner_r = 0.28
		inner_h = 3.5
		ring_in = 0.36
		ring_out = 0.56
		ring_z = 0.10
		plume_x_offsets.assign([-2.04, 2.04])

	_plume_outer_mat = StandardMaterial3D.new()
	_plume_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_plume_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_plume_outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_plume_outer_mat.albedo_color = plume_col
	_plume_outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var outer_cone := CylinderMesh.new()
	outer_cone.top_radius = outer_top_r
	outer_cone.bottom_radius = outer_r
	outer_cone.height = outer_h
	outer_cone.radial_segments = 14

	if _shared_inner_plume_mat == null:
		_shared_inner_plume_mat = StandardMaterial3D.new()
		_shared_inner_plume_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_inner_plume_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_inner_plume_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shared_inner_plume_mat.albedo_color = Color(1.0, 0.98, 0.88, 0.95)
	var inner_cone := CylinderMesh.new()
	inner_cone.top_radius = inner_top_r
	inner_cone.bottom_radius = inner_r
	inner_cone.height = inner_h
	inner_cone.radial_segments = 12

	for idx in range(plume_x_offsets.size()):
		var x_off: float = plume_x_offsets[idx]
		var outer_mi := MeshInstance3D.new()
		outer_mi.mesh = outer_cone
		outer_mi.material_override = _plume_outer_mat
		outer_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		outer_mi.position = Vector3(x_off, 0.0, _outer_base_z)
		outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		exhaust_point.add_child(outer_mi)

		var inner_mi := MeshInstance3D.new()
		inner_mi.mesh = inner_cone
		inner_mi.material_override = _shared_inner_plume_mat
		inner_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		inner_mi.position = Vector3(x_off, 0.0, _inner_base_z)
		inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		exhaust_point.add_child(inner_mi)

		if idx == 0:
			_outer_plume = outer_mi
			_inner_plume = inner_mi
		else:
			_extra_outer_plumes.append(outer_mi)
			_extra_inner_plumes.append(inner_mi)

	if not plume_x_offsets.is_empty():
		if not is_enemy:
			var ring_mesh := TorusMesh.new()
			ring_mesh.inner_radius = ring_in
			ring_mesh.outer_radius = ring_out
			ring_mesh.rings = 16
			ring_mesh.ring_segments = 8
			_plume_ring_mat = StandardMaterial3D.new()
			_plume_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_plume_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_plume_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_plume_ring_mat.albedo_color = Color(0.25, 0.90, 1.15, 0.65)
			for idx in range(plume_x_offsets.size()):
				var ring_mi := MeshInstance3D.new()
				ring_mi.mesh = ring_mesh
				ring_mi.material_override = _plume_ring_mat
				ring_mi.position = Vector3(plume_x_offsets[idx], 0.0, ring_z)
				ring_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				exhaust_point.add_child(ring_mi)
				if idx == 0:
					_plume_ring = ring_mi

			_afterburner_light = OmniLight3D.new()
			_afterburner_light.light_color = Color(0.25, 0.88, 1.0)
			_afterburner_light.light_energy = 2.5
			_afterburner_light.omni_range = 14.0
			_afterburner_light.position = Vector3(0.0, 0.0, 1.8)
			exhaust_point.add_child(_afterburner_light)
		else:
			var e_ring_mesh := TorusMesh.new()
			e_ring_mesh.inner_radius = ring_in
			e_ring_mesh.outer_radius = ring_out
			e_ring_mesh.rings = 14
			e_ring_mesh.ring_segments = 6
			_enemy_ring_mat = StandardMaterial3D.new()
			_enemy_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_enemy_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_enemy_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_enemy_ring_mat.albedo_color = Color(plume_col.r, plume_col.g, plume_col.b, 0.72)
			for idx in range(plume_x_offsets.size()):
				var x_off: float = plume_x_offsets[idx]
				var ring_mi := MeshInstance3D.new()
				ring_mi.mesh = e_ring_mesh
				ring_mi.material_override = _enemy_ring_mat
				ring_mi.position = Vector3(x_off, 0.0, ring_z)
				ring_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				exhaust_point.add_child(ring_mi)
				if idx == 0:
					_enemy_ring = ring_mi
				else:
					_extra_enemy_rings.append(ring_mi)

	if is_enemy:
		var charge_sp := SphereMesh.new()
		charge_sp.radius = 1.45 if enemy_tier < 2 else 2.6
		charge_sp.height = charge_sp.radius * 2.0
		_muzzle_charge_mat = StandardMaterial3D.new()
		_muzzle_charge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_muzzle_charge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_muzzle_charge_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_muzzle_charge_mat.albedo_color = Color(1.0, 0.45, 0.18, 0.0)
		_muzzle_charge_orb = MeshInstance3D.new()
		_muzzle_charge_orb.mesh = charge_sp
		_muzzle_charge_orb.material_override = _muzzle_charge_mat
		_muzzle_charge_orb.visible = false
		_muzzle_charge_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nose_muzzle.add_child(_muzzle_charge_orb)

func _create_wingtip_beacons(is_enemy: bool, enemy_tier: int) -> void:
	# Omitir luces en puntas de ala en diseños furtivos o especiales
	if (not is_enemy and enemy_tier == 2) or (is_enemy and (enemy_tier == 8 or enemy_tier == 9)):
		return
	var key: int = 0 if not is_enemy else (1 if enemy_tier < 2 else (2 if enemy_tier == 2 else 3))
	var mat: StandardMaterial3D = _shared_beacon_mats.get(key) as StandardMaterial3D
	if mat == null:
		var col := Color(0.25, 0.92, 1.0)
		if is_enemy:
			if enemy_tier == 2:
				col = Color(1.0, 0.10, 0.06)
			elif enemy_tier < 2:
				col = Color(1.0, 0.22, 0.12)
			else:
				col = Color(1.0, 0.12, 0.60)
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = col * (3.8 if is_enemy else 3.0)
		_shared_beacon_mats[key] = mat
	var sp: SphereMesh
	if not is_enemy:
		if _shared_beacon_sphere_player == null:
			_shared_beacon_sphere_player = SphereMesh.new()
			_shared_beacon_sphere_player.radius = 0.15
			_shared_beacon_sphere_player.height = 0.30
		sp = _shared_beacon_sphere_player
	else:
		if _shared_beacon_sphere_enemy == null:
			_shared_beacon_sphere_enemy = SphereMesh.new()
			_shared_beacon_sphere_enemy.radius = 0.16
			_shared_beacon_sphere_enemy.height = 0.32
		sp = _shared_beacon_sphere_enemy
	for tip in [left_wingtip, right_wingtip]:
		var mi := MeshInstance3D.new()
		mi.mesh = sp
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tip.add_child(mi)

func _create_contrails(is_enemy: bool, enemy_tier: int) -> void:
	var trail_col := Color(0.50, 0.94, 1.0, 0.46)
	if is_enemy:
		if enemy_tier == 0:
			trail_col = Color(1.0, 0.30, 0.12, 0.72)
		elif enemy_tier == 1:
			trail_col = Color(1.0, 0.66, 0.14, 0.78)
		elif enemy_tier == 2:
			trail_col = Color(1.0, 0.14, 0.08, 0.85)
		else:
			trail_col = Color(1.0, 0.16, 0.58, 0.85)

	_left_trail = RibbonTrail.new()
	_left_trail.max_points = 28 if is_enemy else 22
	_left_trail.min_step_dist = 3.0 if is_enemy else 2.6
	_left_trail.base_width = 0.36 if is_enemy else 0.16
	_left_trail.trail_color = trail_col
	if is_enemy:
		_left_trail.billboard_to_camera = true
		_left_trail.distance_scale_width = true
		_left_trail.soft_feather = 2.4
	left_wingtip.add_child(_left_trail)

	_right_trail = RibbonTrail.new()
	_right_trail.max_points = 28 if is_enemy else 22
	_right_trail.min_step_dist = 3.0 if is_enemy else 2.6
	_right_trail.base_width = 0.36 if is_enemy else 0.16
	_right_trail.trail_color = trail_col
	if is_enemy:
		_right_trail.billboard_to_camera = true
		_right_trail.distance_scale_width = true
		_right_trail.soft_feather = 2.4
	right_wingtip.add_child(_right_trail)

func flash_hit() -> void:
	pass

func clear_trails() -> void:
	if _left_trail:
		_left_trail.clear_trail()
	if _right_trail:
		_right_trail.clear_trail()

func set_charge_fx(amount: float, col: Color = Color(1.0, 0.45, 0.18)) -> void:
	_muzzle_charge_amount = clampf(amount, 0.0, 1.0)
	if _muzzle_charge_orb == null or _muzzle_charge_mat == null:
		return
	_muzzle_charge_orb.visible = _muzzle_charge_amount > 0.01
	if _muzzle_charge_orb.visible:
		var pulse: float = 0.88 + 0.18 * sin(_pulse_time * 48.0)
		_muzzle_charge_orb.scale = Vector3.ONE * (lerpf(0.25, 1.35, _muzzle_charge_amount) * pulse)
		_muzzle_charge_mat.albedo_color = Color(col.r, col.g, col.b, clampf(_muzzle_charge_amount * 0.95, 0.0, 1.0))

func update_effects(delta: float, speed_ratio: float, boosting: bool, g_load: float = 0.0, spin_intensity: float = 0.0, spin_dir: float = 1.0) -> void:
	_pulse_time += delta
	_mach_time += delta
	var flicker: float = 0.90 + 0.10 * sin(_pulse_time * 52.0)

	if not _is_enemy:
		_mach_intensity = lerpf(_mach_intensity, spin_intensity, 1.0 - exp(-4.2 * delta))
		if _mach_aura_root != null:
			_mach_aura_root.visible = _mach_intensity > 0.01
			if _mach_aura_root.visible:
				var pulse_r: float = 1.0 + 0.05 * sin(_mach_time * 42.0) * _mach_intensity
				_mach_aura_root.scale = Vector3(pulse_r, pulse_r, 0.90 + 0.20 * _mach_intensity)
				for idx in range(_mach_collars.size()):
					var col_mesh := _mach_collars[idx]
					var base_z: float = -0.8 if idx == 0 else 3.2
					col_mesh.position.z = base_z + sin(_mach_time * 28.0 + float(idx) * 1.9) * 0.45 * _mach_intensity
				for idx in range(_mach_parts.size()):
					var part: MeshInstance3D = _mach_parts[idx]
					var mat: ShaderMaterial = _mach_aura_mats[idx]
					var layer_t: float = 0.0
					if idx == 1:
						layer_t = smoothstep(0.04, 0.58, _mach_intensity)
					elif idx == 0:
						layer_t = smoothstep(0.24, 0.88, _mach_intensity)
					elif idx == 2:
						layer_t = smoothstep(0.45, 0.96, _mach_intensity)
					else:
						layer_t = smoothstep(0.62, 1.00, _mach_intensity)
					part.visible = layer_t > 0.005
					if part.visible:
						var sc_r: float = lerpf(0.58, 1.0, layer_t)
						var sc_len: float = lerpf(0.65, 1.0, layer_t)
						part.scale = Vector3(sc_r, sc_len, sc_r)
					mat.set_shader_parameter("intensity", layer_t)
					mat.set_shader_parameter("spin_dir", spin_dir)
					mat.set_shader_parameter("scroll_speed", _mach_base_scrolls[idx] * lerpf(0.45, 1.0, _mach_intensity))

	if _outer_plume and _inner_plume:
		var spin_plume_boost: float = 1.0 + 0.55 * _mach_intensity
		var len_scale: float = lerpf(0.65, 1.55, clampf(speed_ratio, 0.0, 1.0)) * (1.55 if boosting else 1.0) * spin_plume_boost * flicker
		var rad_scale: float = lerpf(0.85, 1.18, clampf(speed_ratio, 0.0, 1.0)) * (1.28 if boosting else 1.0) * (1.0 + 0.32 * _mach_intensity)
		_outer_plume.scale = Vector3(rad_scale, len_scale, rad_scale)
		_outer_plume.position.z = _outer_base_z * len_scale
		_inner_plume.scale = Vector3(rad_scale, len_scale, rad_scale)
		_inner_plume.position.z = _inner_base_z * len_scale
		for p in _extra_outer_plumes:
			p.scale = Vector3(rad_scale, len_scale, rad_scale)
			p.position.z = _outer_base_z * len_scale
		for ip in _extra_inner_plumes:
			ip.scale = Vector3(rad_scale, len_scale, rad_scale)
			ip.position.z = _inner_base_z * len_scale

	if not _is_enemy and _plume_outer_mat != null:
		var base_plume := Color(0.16, 0.80, 1.0, 0.72)
		var boost_plume := Color(0.75, 0.99, 1.35, 0.98)
		_plume_outer_mat.albedo_color = _plume_outer_mat.albedo_color.lerp(boost_plume if (boosting or _mach_intensity > 0.2) else base_plume, 1.0 - exp(-10.0 * delta))

	if _plume_ring and _plume_ring_mat:
		var ring_pulse: float = 1.0 + 0.16 * sin(_pulse_time * 36.0)
		var ring_sc: float = (lerpf(0.85, 1.30, clampf(speed_ratio, 0.0, 1.0)) + (0.45 if boosting else 0.0) + 0.65 * _mach_intensity + clampf(g_load * 0.20, 0.0, 0.3)) * ring_pulse
		_plume_ring.scale = Vector3(ring_sc, ring_sc, ring_sc)
		_plume_ring_mat.albedo_color.a = clampf(0.35 + speed_ratio * 0.35 + (0.30 if boosting else 0.0) + 0.25 * _mach_intensity, 0.20, 0.98)

	if _enemy_ring and _enemy_ring_mat:
		var e_pulse: float = 1.0 + 0.20 * sin(_pulse_time * 40.0)
		var e_sc: float = (lerpf(0.8, 1.4, clampf(speed_ratio, 0.0, 1.0)) + (0.55 if boosting else 0.0) + clampf(g_load * 0.35, 0.0, 0.5)) * e_pulse
		_enemy_ring.scale = Vector3.ONE * e_sc
		for r in _extra_enemy_rings:
			r.scale = Vector3.ONE * e_sc
		_enemy_ring_mat.albedo_color.a = clampf(0.32 + speed_ratio * 0.40 + (0.35 if boosting else 0.0), 0.25, 0.96)

	if _afterburner_light:
		_afterburner_light.light_energy = lerpf(1.6, 5.5, clampf(speed_ratio, 0.0, 1.0)) * (1.4 if boosting else 1.0) * (1.0 + 0.6 * _mach_intensity)

	if _left_trail and _right_trail and is_inside_tree():
		if not _is_enemy:
			var vortex: float = clampf(g_load * 0.75 + (0.45 if boosting else 0.0) + 0.65 * _mach_intensity, 0.0, 1.6)
			var vortex_u: float = clampf(vortex, 0.0, 1.0)
			var target_w: float = lerpf(0.11, 0.56, vortex_u)
			var target_a: float = lerpf(0.24, 0.90, vortex_u)
			var blend_t: float = 1.0 - exp(-8.0 * delta)
			_left_trail.base_width = lerpf(_left_trail.base_width, target_w, blend_t)
			_right_trail.base_width = lerpf(_right_trail.base_width, target_w, blend_t)
			_left_trail.trail_color.a = lerpf(_left_trail.trail_color.a, target_a, blend_t)
			_right_trail.trail_color.a = lerpf(_right_trail.trail_color.a, target_a, blend_t)
		var right_axis: Vector3 = global_transform.basis.x
		_left_trail.add_point(left_wingtip.global_position, right_axis, Vector3.UP, false)
		_right_trail.add_point(right_wingtip.global_position, right_axis, Vector3.UP, false)

func _add_mach_cone_part(top_r: float, bot_r: float, h: float, z_pos: float, scroll: float, wind_col: Color, accent_col: Color) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = h
	cyl.radial_segments = 28
	cyl.rings = 2
	cyl.cap_top = false
	cyl.cap_bottom = false

	var mat := ShaderMaterial.new()
	mat.shader = MACH_CONE_SHADER
	mat.set_shader_parameter("intensity", 0.0)
	mat.set_shader_parameter("scroll_speed", scroll)
	mat.set_shader_parameter("wind_color", wind_col)
	mat.set_shader_parameter("accent_color", accent_col)
	_mach_aura_mats.append(mat)
	_mach_base_scrolls.append(scroll)

	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = mat
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mi.position = Vector3(0.0, 0.05, z_pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mach_aura_root.add_child(mi)
	_mach_parts.append(mi)
	return mi

func _create_mach_wind_aura() -> void:
	_mach_aura_root = Node3D.new()
	_mach_aura_root.name = "MachWindAura"
	_mach_aura_root.visible = false
	add_child(_mach_aura_root)

	# 1. Outer supersonic Mach vapor cone enveloping nose and wings
	_add_mach_cone_part(0.25, 6.2, 17.5, 0.55, 6.5, Color(0.84, 0.97, 1.0, 1.0), Color(0.28, 0.86, 1.0, 1.0))
	# 2. Inner high-speed air-drill sheath
	_add_mach_cone_part(0.12, 3.1, 14.0, -0.4, 10.5, Color(0.95, 0.99, 1.0, 1.0), Color(0.55, 0.94, 1.0, 1.0))
	# 3. Two Prandtl-Glauert condensation shock collars
	_mach_collars.append(_add_mach_cone_part(2.6, 5.8, 2.6, -0.8, 8.2, Color(0.92, 0.99, 1.0, 1.0), Color(0.36, 0.90, 1.0, 1.0)))
	_mach_collars.append(_add_mach_cone_part(3.6, 7.8, 3.2, 3.2, 7.4, Color(0.86, 0.97, 1.0, 1.0), Color(0.26, 0.82, 1.0, 1.0)))
