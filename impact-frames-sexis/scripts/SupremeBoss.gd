class_name SupremeBoss
extends Node3D

signal destroyed(boss: SupremeBoss, mega_kill: bool, world_pos: Vector3, tier: int, score_val: int)
signal hex_shield_broken(world_pos: Vector3)
signal global_shield_dropped(world_pos: Vector3)

const MODEL_PATH: String = "res://assets/models/nave_suprema.glb"
const HEX_SHIELD_SHADER: Shader = preload("res://shaders/hex_shield.gdshader")

static var _shared_hex_warmup_mat: ShaderMaterial

var boss_variant: int = 0
var boss_title: String = "NAVE SUPREMA"

static func get_model_scene(variant: int = 0) -> PackedScene:
	var paths := [
		MODEL_PATH,
		JetVisual.CRUCERO_PIRATA_PATH,
		JetVisual.HALCON_CARMESI_PATH,
		JetVisual.SPACESHIP_4_PATH,
	]
	return JetVisual.get_model_scene(paths[clampi(variant, 0, paths.size() - 1)])

static func get_shared_hex_warmup_mat() -> ShaderMaterial:
	if _shared_hex_warmup_mat == null:
		_shared_hex_warmup_mat = ShaderMaterial.new()
		_shared_hex_warmup_mat.shader = HEX_SHIELD_SHADER
		_shared_hex_warmup_mat.set_shader_parameter("hit_flash", 0.0)
		_shared_hex_warmup_mat.set_shader_parameter("base_alpha", 0.02)
	return _shared_hex_warmup_mat

var enemy_tier: int = 4
var is_boss: bool = true
var shield_active: bool = true
var max_hp: float = 2400.0
var hp: float = 2400.0
var hit_radius: float = 300.0
var score_value: int = 8000
var dead: bool = false

var _target_player: Node3D
var _vfx_root: Node3D
var _model_root: Node3D
var _hull_body: AnimatableBody3D
var _hull_shapes: Array[CollisionShape3D] = []
var _hex_shields: Array[Dictionary] = []

var _meshes: Array[MeshInstance3D] = []

var _orbit_time: float = 0.0
var _base_altitude: float = 2850.0
var _patrol_center: Vector3 = Vector3.ZERO
var _visual_bank: float = 0.0
var _thruster_plumes: Array[Dictionary] = []
var _thruster_outer_mat: StandardMaterial3D
var _thruster_ring_mat: StandardMaterial3D
var _base_thruster_col := Color(0.24, 0.88, 1.25, 0.85)
var _base_ring_col := Color(0.45, 0.95, 1.30, 0.88)

var _fire_timer: float = 3.6
var _meteor_timer: float = 1.6
var _ribbon_timer: float = 2.4
var _beam_cycle_timer: float = 3.8
var _beam_state: int = 0 # 0 idle, 1 charging, 2 firing
var _beam_state_timer: float = 0.0
var _beam_target_pos: Vector3 = Vector3.ZERO
var _beam_core: MeshInstance3D
var _beam_sheath: MeshInstance3D
var _beam_core2: MeshInstance3D
var _beam_sheath2: MeshInstance3D
var _beam_charge_orb: MeshInstance3D
var _beam_charge_mat: StandardMaterial3D
var _last_impact_ms: int = 0
var _last_shield_impact_ms: int = 0
var _beam_ray_q: PhysicsRayQueryParameters3D
var _beam_pillar_vfx_ms: int = 0
var _pulse_time: float = 0.0

func _ready() -> void:
	add_to_group(&"supreme_boss")

func setup(player: Node3D, vfx_root: Node3D, variant: int = 0) -> void:
	boss_variant = clampi(variant, 0, 3)
	_target_player = player
	_vfx_root = vfx_root
	match boss_variant:
		1:
			boss_title = "CRUCERO PIRATA ESPECTRO"
			max_hp = 2650.0
			score_value = 9500
		2:
			boss_title = "HALCÓN CARMESÍ"
			max_hp = 2900.0
			score_value = 11000
		3:
			boss_title = "COLOSO ESPACIAL IV"
			max_hp = 3200.0
			score_value = 12500
		_:
			boss_title = "NAVE NODRIZA SUPREMA"
			max_hp = 2400.0
			score_value = 8000
	hp = max_hp
	shield_active = true
	dead = false
	_orbit_time = 0.0
	_patrol_center = Vector3.ZERO
	global_position = _compute_flight_target(0.0)
	var next_p: Vector3 = _compute_flight_target(0.1)
	var dir: Vector3 = (next_p - global_position).normalized()
	if dir.length_squared() > 0.01:
		look_at(global_position + dir * 80.0, Vector3.UP)

	_instantiate_flagship()
	_create_hull_collision()
	_create_hex_shields()
	_create_flagship_thrusters()
	_create_orbital_beam_visuals()

func _compute_flight_target(t: float) -> Vector3:
	# Fast, sweeping high-altitude figure-8 patrol across the upper sky
	var w: float = 0.24 if shield_active else 0.36
	var ang: float = t * w
	var px: float = sin(ang) * 2400.0
	var pz: float = sin(ang * 2.0) * 1350.0 - 300.0
	var py: float = _base_altitude + sin(t * 0.55) * 150.0
	return _patrol_center + Vector3(px, py, pz)

func _instantiate_flagship() -> void:
	var boss_sc: PackedScene = get_model_scene(boss_variant)
	if boss_sc == null:
		return
	_model_root = boss_sc.instantiate() as Node3D
	if _model_root == null:
		return
	var uniform_sc: float = 1080.0 / 30.826
	var raw_center := Vector3(0.0, 0.002, 3.332)
	if boss_variant == 1:
		uniform_sc = 1050.0 / 6.81
		raw_center = Vector3(0.0, 0.11, 0.34)
	elif boss_variant == 2:
		uniform_sc = 1020.0 / 316.22
		raw_center = Vector3(0.0, 20.99, 9.51)
	elif boss_variant == 3:
		uniform_sc = 1120.0 / 0.631
		raw_center = Vector3.ZERO
	var rot_basis := Basis(Vector3.UP, PI)
	_model_root.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_model_root.scale = Vector3.ONE * uniform_sc
	_model_root.position = -(rot_basis * raw_center) * uniform_sc
	add_child(_model_root)
	_prepare_meshes(_model_root)

func _prepare_meshes(node: Node) -> void:
	if boss_variant == 3 and (node.name == "Object_30" or node.name == "Object_32"):
		if node is Node3D:
			(node as Node3D).visible = false
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_meshes.append(mi)
	for child in node.get_children():
		_prepare_meshes(child)

func _create_hull_collision() -> void:
	_hull_body = AnimatableBody3D.new()
	_hull_body.name = "SupremeHullBody"
	_hull_body.sync_to_physics = false
	_hull_body.collision_layer = GameConstants.LAYER_ENEMY
	_hull_body.collision_mask = 0
	_hull_body.set_meta(&"enemy_owner", self)
	add_child(_hull_body)

	var parts := [
		{"size": Vector3(240.0, 175.0, 1090.0), "pos": Vector3(0.0, 0.0, 0.0)},
		{"size": Vector3(490.0, 125.0, 490.0), "pos": Vector3(0.0, 5.0, 110.0)},
		{"size": Vector3(270.0, 130.0, 340.0), "pos": Vector3(0.0, -8.0, -350.0)},
		{"size": Vector3(150.0, 115.0, 290.0), "pos": Vector3(0.0, 96.0, 65.0)}
	]
	for part in parts:
		var box := BoxShape3D.new()
		box.size = part["size"]
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = part["pos"]
		_hull_body.add_child(cs)
		_hull_shapes.append(cs)

func _build_cup_shield_mesh(radius: float, depth_ratio: float = 0.42) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 10
	var segs: int = 28
	var max_ang: float = deg_to_rad(64.0)
	var sin_max: float = sin(max_ang)
	var cos_max: float = cos(max_ang)
	var depth: float = radius * depth_ratio

	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for r_idx in range(rings + 1):
		var u: float = float(r_idx) / float(rings)
		var th: float = u * max_ang
		var r_xy: float = radius * (sin(th) / sin_max)
		var z_val: float = depth * ((cos(th) - cos_max) / (1.0 - cos_max))
		for s_idx in range(segs + 1):
			var phi: float = (float(s_idx) / float(segs)) * TAU
			var nx: float = cos(phi) * r_xy
			var ny: float = sin(phi) * r_xy
			verts.append(Vector3(nx, ny, z_val))
			uvs.append(Vector2(0.5 + (nx / radius) * 0.5, 0.5 + (ny / radius) * 0.5))

	var stride: int = segs + 1
	for r_idx in range(rings):
		for s_idx in range(segs):
			var i0: int = r_idx * stride + s_idx
			var i1: int = i0 + 1
			var i2: int = (r_idx + 1) * stride + s_idx
			var i3: int = i2 + 1
			if r_idx > 0:
				st.set_uv(uvs[i0]); st.add_vertex(verts[i0])
				st.set_uv(uvs[i1]); st.add_vertex(verts[i1])
				st.set_uv(uvs[i2]); st.add_vertex(verts[i2])
			st.set_uv(uvs[i1]); st.add_vertex(verts[i1])
			st.set_uv(uvs[i3]); st.add_vertex(verts[i3])
			st.set_uv(uvs[i2]); st.add_vertex(verts[i2])

	st.generate_normals()
	return st.commit()

func _create_hex_shields() -> void:
	var placements := [
		{"pos": Vector3(0.0, 20.0, -485.0), "dir": Vector3(0.0, 0.0, -1.0), "r": 95.0},
		{"pos": Vector3(0.0, 152.0, 50.0), "dir": Vector3(0.0, 1.0, 0.0), "r": 105.0},
		{"pos": Vector3(-238.0, 18.0, 120.0), "dir": Vector3(-1.0, 0.0, 0.0), "r": 105.0},
		{"pos": Vector3(238.0, 18.0, 120.0), "dir": Vector3(1.0, 0.0, 0.0), "r": 105.0},
		{"pos": Vector3(0.0, 26.0, 495.0), "dir": Vector3(0.0, 0.0, 1.0), "r": 102.0},
		{"pos": Vector3(0.0, -118.0, -165.0), "dir": Vector3(0.0, -1.0, 0.0), "r": 92.0},
		{"pos": Vector3(0.0, -120.0, 185.0), "dir": Vector3(0.0, -1.0, 0.0), "r": 112.0}
	]

	for i in range(placements.size()):
		var cfg: Dictionary = placements[i]
		var r: float = float(cfg["r"])
		var loc_pos: Vector3 = cfg["pos"]
		var out_dir: Vector3 = (cfg["dir"] as Vector3).normalized()
		var up_ref: Vector3 = Vector3.FORWARD if absf(out_dir.y) > 0.96 else Vector3.UP

		var dome_root := Node3D.new()
		dome_root.name = "HexShield_%d" % i
		dome_root.position = loc_pos
		dome_root.basis = Basis.looking_at(-out_dir, up_ref)
		add_child(dome_root)

		var cup_mesh: ArrayMesh = _build_cup_shield_mesh(r, 0.42)

		var mat := ShaderMaterial.new()
		mat.shader = HEX_SHIELD_SHADER
		mat.set_shader_parameter("hit_flash", 0.0)
		mat.set_shader_parameter("damage_ratio", 0.0)
		mat.set_shader_parameter("dome_scale", 14.0)
		mat.set_shader_parameter("base_alpha", 0.80)

		var mi := MeshInstance3D.new()
		mi.mesh = cup_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dome_root.add_child(mi)

		var body := AnimatableBody3D.new()
		body.name = "HexShieldBody_%d" % i
		body.sync_to_physics = false
		body.collision_layer = GameConstants.LAYER_ENEMY
		body.collision_mask = 0
		body.set_meta(&"hex_shield", true)
		body.set_meta(&"shield_idx", i)
		body.set_meta(&"boss_owner", self)
		dome_root.add_child(body)

		var cs := CollisionShape3D.new()
		var col_cyl := CylinderShape3D.new()
		col_cyl.radius = r
		col_cyl.height = r * 0.42
		cs.shape = col_cyl
		cs.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		cs.position = Vector3(0.0, 0.0, r * 0.21)
		body.add_child(cs)

		_hex_shields.append({
			"root": dome_root,
			"mesh": mi,
			"mat": mat,
			"body": body,
			"col_shape": cs,
			"radius": r,
			"hp": 220.0,
			"max_hp": 220.0,
			"flash": 0.0,
			"destroyed": false
		})

func _create_flagship_thrusters() -> void:
	_thruster_outer_mat = StandardMaterial3D.new()
	_thruster_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_thruster_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_thruster_outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_thruster_outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if boss_variant == 1:
		_base_thruster_col = Color(1.25, 0.44, 0.16, 0.85)
		_base_ring_col = Color(1.35, 0.58, 0.22, 0.88)
	elif boss_variant == 2:
		_base_thruster_col = Color(1.28, 0.18, 0.34, 0.88)
		_base_ring_col = Color(1.38, 0.28, 0.45, 0.90)
	elif boss_variant == 3:
		_base_thruster_col = Color(0.45, 0.70, 1.32, 0.88)
		_base_ring_col = Color(0.58, 0.82, 1.40, 0.90)
	else:
		_base_thruster_col = Color(0.24, 0.88, 1.25, 0.85)
		_base_ring_col = Color(0.45, 0.95, 1.30, 0.88)
	_thruster_outer_mat.albedo_color = _base_thruster_col

	var inner_mat := StandardMaterial3D.new()
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inner_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	inner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	inner_mat.albedo_color = Color(1.4, 1.32, 1.15, 0.96)

	_thruster_ring_mat = StandardMaterial3D.new()
	_thruster_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_thruster_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_thruster_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_thruster_ring_mat.albedo_color = _base_ring_col

	var specs := [
		{"pos": Vector3(0.0, 6.0, 515.0), "r": 28.0, "len": 220.0},
		{"pos": Vector3(-135.0, -4.0, 445.0), "r": 21.0, "len": 175.0},
		{"pos": Vector3(135.0, -4.0, 445.0), "r": 21.0, "len": 175.0},
		{"pos": Vector3(-68.0, 38.0, 485.0), "r": 13.0, "len": 125.0},
		{"pos": Vector3(68.0, 38.0, 485.0), "r": 13.0, "len": 125.0}
	]
	if boss_variant == 1:
		var ks: float = 1050.0 / 16.0
		specs = [
			{"pos": Vector3(0.0, -0.32, 7.65) * ks, "r": 0.56 * ks, "len": 3.4 * ks},
			{"pos": Vector3(-1.38, -0.22, 7.55) * ks, "r": 0.42 * ks, "len": 2.7 * ks},
			{"pos": Vector3(1.38, -0.22, 7.55) * ks, "r": 0.42 * ks, "len": 2.7 * ks},
			{"pos": Vector3(-0.82, -1.05, 7.45) * ks, "r": 0.32 * ks, "len": 2.2 * ks},
			{"pos": Vector3(0.82, -1.05, 7.45) * ks, "r": 0.32 * ks, "len": 2.2 * ks}
		]
	elif boss_variant == 2:
		var kh: float = 1020.0 / 16.0
		specs = []
		for nx in [-4.013, -3.290, -2.566, 2.590, 3.313, 4.037]:
			specs.append({"pos": Vector3(nx, 0.748, 7.98) * kh, "r": 0.28 * kh, "len": 2.2 * kh})
			specs.append({"pos": Vector3(nx, -0.045, 7.98) * kh, "r": 0.28 * kh, "len": 2.2 * kh})
	elif boss_variant == 3:
		var kc: float = 1120.0 / 18.0
		specs = [
			{"pos": Vector3(-1.21, 0.55, 9.50) * kc, "r": 0.62 * kc, "len": 3.8 * kc},
			{"pos": Vector3(1.21, 0.55, 9.50) * kc, "r": 0.62 * kc, "len": 3.8 * kc}
		]

	for i in range(specs.size()):
		var sp_cfg: Dictionary = specs[i]
		var r: float = float(sp_cfg["r"])
		var plen: float = float(sp_cfg["len"])
		var mount := Node3D.new()
		mount.name = "FlagshipThruster_%d" % i
		mount.position = sp_cfg["pos"]
		add_child(mount)

		var outer_cone := CylinderMesh.new()
		outer_cone.top_radius = 1.5
		outer_cone.bottom_radius = r
		outer_cone.height = plen
		outer_cone.radial_segments = 16
		var outer_mi := MeshInstance3D.new()
		outer_mi.mesh = outer_cone
		outer_mi.material_override = _thruster_outer_mat
		outer_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		outer_mi.position = Vector3(0.0, 0.0, plen * 0.5)
		outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mount.add_child(outer_mi)

		var inner_cone := CylinderMesh.new()
		inner_cone.top_radius = 0.8
		inner_cone.bottom_radius = r * 0.55
		inner_cone.height = plen * 0.58
		inner_cone.radial_segments = 12
		var inner_mi := MeshInstance3D.new()
		inner_mi.mesh = inner_cone
		inner_mi.material_override = inner_mat
		inner_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		inner_mi.position = Vector3(0.0, 0.0, plen * 0.29)
		inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mount.add_child(inner_mi)

		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = r * 0.72
		ring_mesh.outer_radius = r * 1.15
		ring_mesh.rings = 16
		ring_mesh.ring_segments = 8
		var ring_mi := MeshInstance3D.new()
		ring_mi.mesh = ring_mesh
		ring_mi.material_override = _thruster_ring_mat
		ring_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		ring_mi.position = Vector3(0.0, 0.0, 8.0)
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mount.add_child(ring_mi)

		_thruster_plumes.append({
			"mount": mount,
			"outer": outer_mi,
			"inner": inner_mi,
			"ring": ring_mi,
			"plen": plen
		})

func _make_beam_pair() -> Array:
	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = 4.5
	core_cyl.bottom_radius = 6.5
	core_cyl.height = 1.0
	core_cyl.radial_segments = 14
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.6, 0.92, 0.72)
	var core_mi := MeshInstance3D.new()
	core_mi.mesh = core_cyl
	core_mi.material_override = core_mat
	core_mi.top_level = true
	core_mi.visible = false
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core_mi)

	var sheath_cyl := CylinderMesh.new()
	sheath_cyl.top_radius = 12.0
	sheath_cyl.bottom_radius = 16.0
	sheath_cyl.height = 1.0
	sheath_cyl.radial_segments = 16
	var sheath_mat := StandardMaterial3D.new()
	sheath_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sheath_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheath_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sheath_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheath_mat.albedo_color = Color(1.0, 0.14, 0.10, 0.62)
	var sheath_mi := MeshInstance3D.new()
	sheath_mi.mesh = sheath_cyl
	sheath_mi.material_override = sheath_mat
	sheath_mi.top_level = true
	sheath_mi.visible = false
	sheath_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheath_mi)
	return [core_mi, sheath_mi]

func _create_orbital_beam_visuals() -> void:
	_beam_charge_mat = StandardMaterial3D.new()
	_beam_charge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_charge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_charge_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_charge_mat.albedo_color = Color(1.0, 0.25, 0.16, 0.92)

	var orb := SphereMesh.new()
	orb.radius = 24.0
	orb.height = 48.0
	_beam_charge_orb = MeshInstance3D.new()
	_beam_charge_orb.mesh = orb
	_beam_charge_orb.material_override = _beam_charge_mat
	_beam_charge_orb.position = Vector3(0.0, -76.0, -60.0)
	_beam_charge_orb.visible = false
	_beam_charge_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_charge_orb)

	var b1 := _make_beam_pair()
	_beam_core = b1[0]
	_beam_sheath = b1[1]
	var b2 := _make_beam_pair()
	_beam_core2 = b2[0]
	_beam_sheath2 = b2[1]

func drop_shield() -> void:
	if not shield_active or dead:
		return
	shield_active = false
	global_shield_dropped.emit(global_position)
	# Unleash immediate relentless multi-attack frenzy when its time arrives
	_fire_timer = 0.35
	_meteor_timer = 0.85
	_ribbon_timer = 1.35
	_beam_cycle_timer = 1.90
	if not is_in_group(&"enemies"):
		add_to_group(&"enemies")
	if _vfx_root != null and is_instance_valid(_vfx_root):
		for i in range(4):
			var off := Vector3((float(i) - 1.5) * 140.0, randf_range(-28.0, 38.0), randf_range(-160.0, 160.0))
			var exp_vfx := ExplosionVFX.new()
			_vfx_root.add_child(exp_vfx)
			exp_vfx.setup(global_position + off, true)

func get_hangar_launch_point() -> Dictionary:
	var spawn_pos: Vector3 = global_transform * Vector3(0.0, -96.0, -90.0)
	var dir: Vector3 = Vector3(0.0, -0.65, -0.75).normalized()
	if _target_player != null and is_instance_valid(_target_player):
		var aim_target: Vector3 = _target_player.global_position + Vector3(0.0, 120.0, 0.0)
		var to_t: Vector3 = aim_target - spawn_pos
		if to_t.length_squared() > 1.0:
			dir = to_t.normalized()
	if _vfx_root != null and is_instance_valid(_vfx_root):
		var sp := ExplosionVFX.new()
		_vfx_root.add_child(sp)
		sp.setup_spark(spawn_pos)
	return {"pos": spawn_pos, "dir": dir}

func damage_hex_shield(idx: int, amount: float, hit_pos: Vector3) -> void:
	if dead or idx < 0 or idx >= _hex_shields.size():
		return
	var s: Dictionary = _hex_shields[idx]
	if bool(s["destroyed"]):
		return
	s["flash"] = 1.0
	if _vfx_root != null and is_instance_valid(_vfx_root):
		var now_s_ms: int = Time.get_ticks_msec()
		if now_s_ms - _last_shield_impact_ms >= 45:
			_last_shield_impact_ms = now_s_ms
			var blast := ExplosionVFX.new()
			_vfx_root.add_child(blast)
			blast.setup_impact_blast(hit_pos, 1.35)

	if amount > 0.0:
		var next_hp: float = maxf(0.0, float(s["hp"]) - amount)
		s["hp"] = next_hp
		var dmg_r: float = clampf(1.0 - next_hp / maxf(1.0, float(s["max_hp"])), 0.0, 1.0)
		(s["mat"] as ShaderMaterial).set_shader_parameter("damage_ratio", dmg_r)
		if next_hp <= 0.0:
			s["destroyed"] = true
			var mi: MeshInstance3D = s["mesh"]
			var cs: CollisionShape3D = s["col_shape"]
			var body: AnimatableBody3D = s["body"]
			mi.visible = false
			cs.disabled = true
			body.collision_layer = 0
			if _vfx_root != null and is_instance_valid(_vfx_root):
				var exp_vfx := ExplosionVFX.new()
				_vfx_root.add_child(exp_vfx)
				exp_vfx.setup(hit_pos, true)
			hex_shield_broken.emit(hit_pos)

			var all_broken: bool = true
			for hs in _hex_shields:
				if not bool(hs["destroyed"]):
					all_broken = false
					break
			if all_broken and shield_active:
				drop_shield()

func _physics_process(delta: float) -> void:
	if dead:
		return
	_pulse_time += delta
	_orbit_time += delta * (1.22 if boss_variant == 2 else 1.0) * 1.21

	# Once unshielded, smoothly pull patrol center toward battle quadrant so flagship hunts dynamically
	if not shield_active and _target_player != null and is_instance_valid(_target_player):
		var desired_center := Vector3(_target_player.global_position.x * 0.55, 0.0, _target_player.global_position.z * 0.55)
		_patrol_center = _patrol_center.lerp(desired_center, 1.0 - exp(-0.65 * delta))

	var target_pos: Vector3 = _compute_flight_target(_orbit_time)
	var delta_move: Vector3 = target_pos - global_position
	var cur_fwd: Vector3 = -global_transform.basis.z
	var desired_dir: Vector3 = delta_move.normalized() if delta_move.length_squared() > 1.0 else cur_fwd
	var new_fwd: Vector3 = cur_fwd.slerp(desired_dir, 1.0 - exp(-2.8 * delta)).normalized()
	global_position = global_position.lerp(target_pos, 1.0 - exp(-3.4 * delta))

	var turn_side: float = desired_dir.dot(global_transform.basis.x)
	_visual_bank = lerpf(_visual_bank, clampf(-turn_side * 0.58, -0.36, 0.36), 1.0 - exp(-3.4 * delta))
	var up_ref: Vector3 = Vector3.UP.rotated(new_fwd, _visual_bank)
	look_at(global_position + new_fwd * 80.0, up_ref)

	var overdrive: float = 1.32 if not shield_active else 1.0
	if _thruster_outer_mat != null:
		var t_col := Color(1.35, 0.34, 0.14, 0.94) if not shield_active else _base_thruster_col
		_thruster_outer_mat.albedo_color = _thruster_outer_mat.albedo_color.lerp(t_col, 1.0 - exp(-6.0 * delta))
	if _thruster_ring_mat != null:
		var r_col := Color(1.45, 0.45, 0.18, 0.95) if not shield_active else _base_ring_col
		_thruster_ring_mat.albedo_color = _thruster_ring_mat.albedo_color.lerp(r_col, 1.0 - exp(-6.0 * delta))
	for i in range(_thruster_plumes.size()):
		var tp: Dictionary = _thruster_plumes[i]
		var flk: float = 0.88 + 0.12 * sin(_pulse_time * 48.0 + float(i) * 1.4)
		var l_sc: float = overdrive * flk
		var r_sc: float = 1.0 + (0.18 if not shield_active else 0.0) + 0.07 * sin(_pulse_time * 36.0 + float(i))
		var plen: float = float(tp["plen"])
		var outer_mi: MeshInstance3D = tp["outer"]
		var inner_mi: MeshInstance3D = tp["inner"]
		var ring_mi: MeshInstance3D = tp["ring"]
		outer_mi.scale = Vector3(r_sc, l_sc, r_sc)
		outer_mi.position.z = plen * 0.5 * l_sc
		inner_mi.scale = Vector3(r_sc, l_sc, r_sc)
		inner_mi.position.z = plen * 0.29 * l_sc
		ring_mi.scale = Vector3.ONE * (r_sc * (1.0 + 0.12 * sin(_pulse_time * 30.0)))

	for s in _hex_shields:
		if bool(s["destroyed"]):
			continue
		var fl: float = float(s["flash"])
		if fl > 0.0:
			fl = maxf(0.0, fl - delta * 6.5)
			s["flash"] = fl
			(s["mat"] as ShaderMaterial).set_shader_parameter("hit_flash", fl)

	if _target_player != null and is_instance_valid(_target_player) and "is_taking_off" in _target_player and bool(_target_player.get("is_taking_off")):
		return

	if shield_active:
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_shielded_warning_salvo()
		return

	# Active unshielded frenzy ("cuando sea su hora")
	var enraged: bool = hp < max_hp * 0.5
	_fire_timer -= delta
	if _fire_timer <= 0.0:
		_fire_turret_storm(enraged)

	_meteor_timer -= delta
	if _meteor_timer <= 0.0:
		_fire_meteor_rain(enraged)

	_ribbon_timer -= delta
	if _ribbon_timer <= 0.0:
		_fire_homing_ribbons(enraged)

	_process_orbital_beam(delta, enraged)

func _boss_audio_atten() -> float:
	if _target_player == null or not is_instance_valid(_target_player):
		return 0.6
	return clampf(1.0 - global_position.distance_to(_target_player.global_position) / 6200.0, 0.45, 1.0)

func _fire_shielded_warning_salvo() -> void:
	_fire_timer = 3.6
	if _target_player == null or not is_instance_valid(_target_player) or _vfx_root == null:
		return
	if "dead" in _target_player and bool(_target_player.get("dead")):
		return
	if global_position.distance_to(_target_player.global_position) > 6200.0:
		return
	AudioManager.play_enemy_laser(_boss_audio_atten(), true)
	var origin: Vector3 = global_transform * Vector3(0.0, -72.0, -60.0)
	var base_dir: Vector3 = (_target_player.global_position - origin).normalized()
	var r_v: Vector3 = global_transform.basis.x
	for s in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(origin + r_v * (s * 42.0), (base_dir + r_v * (s * 0.045)).normalized(), 510.0, _target_player, 15.0, Color(1.65, 0.36, 0.16), 1.55, 1.25)
	for s in [-1.0, 1.0]:
		var orb := LaserPulse.acquire(_vfx_root)
		orb.setup_enemy_orb(origin + r_v * (s * 75.0), (base_dir + r_v * (s * 0.06)).normalized(), 350.0, _target_player, 18.0, _vfx_root, Color(1.65, 0.34, 0.14), 1.55, -100.0)

func _fire_turret_storm(enraged: bool) -> void:
	_fire_timer = 0.72 if enraged else 0.98
	if _target_player == null or not is_instance_valid(_target_player) or _vfx_root == null:
		return
	if "dead" in _target_player and bool(_target_player.get("dead")):
		return
	if global_position.distance_to(_target_player.global_position) > 6200.0:
		return
	AudioManager.play_enemy_laser(_boss_audio_atten(), true)

	var emitters := [
		Vector3(-90.0, -52.0, -260.0), Vector3(90.0, -52.0, -260.0),
		Vector3(-150.0, -48.0, 20.0), Vector3(150.0, -48.0, 20.0),
		Vector3(-85.0, -52.0, 290.0), Vector3(85.0, -52.0, 290.0),
		Vector3(0.0, -68.0, -340.0), Vector3(0.0, -68.0, 340.0)
	]
	var bolt_speed: float = 650.0 if enraged else 590.0
	var bolt_col := Color(1.70, 0.42, 0.16)
	var bolt_w: float = 1.65
	var lead_factor: float = 0.50

	if boss_variant == 1:
		# Crucero Pirata Espectro: andanadas laterales pesadas de 10 cañones
		emitters = [
			Vector3(-240.0, -25.0, -280.0), Vector3(-240.0, -25.0, -140.0), Vector3(-240.0, -25.0, 0.0),
			Vector3(-240.0, -25.0, 140.0), Vector3(-240.0, -25.0, 280.0),
			Vector3(240.0, -25.0, -280.0), Vector3(240.0, -25.0, -140.0), Vector3(240.0, -25.0, 0.0),
			Vector3(240.0, -25.0, 140.0), Vector3(240.0, -25.0, 280.0)
		]
		bolt_speed = 620.0 if enraged else 560.0
		bolt_col = Color(1.75, 0.62, 0.14)
		bolt_w = 2.0
	elif boss_variant == 3:
		# Coloso Espacial IV: 10 lanzas de plasma en cruz de hipervelocidad
		emitters = [
			Vector3(-210.0, 0.0, -180.0), Vector3(210.0, 0.0, -180.0),
			Vector3(-210.0, 0.0, 180.0), Vector3(210.0, 0.0, 180.0),
			Vector3(0.0, 130.0, -220.0), Vector3(0.0, -130.0, -220.0),
			Vector3(-120.0, 85.0, 40.0), Vector3(120.0, 85.0, 40.0),
			Vector3(-120.0, -85.0, 40.0), Vector3(120.0, -85.0, 40.0)
		]
		bolt_speed = 730.0 if enraged else 670.0
		bolt_col = Color(0.75, 0.38, 1.85)
		bolt_w = 1.9

	var p_vel: Vector3 = _target_player.get("velocity") if "velocity" in _target_player else Vector3.ZERO
	for em_local in emitters:
		var em_world: Vector3 = global_transform * em_local
		var dist: float = em_world.distance_to(_target_player.global_position)
		var lead: Vector3 = _target_player.global_position + p_vel * (dist / bolt_speed) * lead_factor
		var dir: Vector3 = (lead - em_world).normalized()
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(em_world, dir, bolt_speed, _target_player, 18.5, bolt_col, bolt_w, 1.35)

func _fire_meteor_rain(enraged: bool) -> void:
	_meteor_timer = 1.85 if enraged else 2.5
	if _target_player == null or not is_instance_valid(_target_player) or _vfx_root == null:
		return
	if "dead" in _target_player and bool(_target_player.get("dead")):
		return
	if global_position.distance_to(_target_player.global_position) > 6200.0:
		return
	AudioManager.play_enemy_laser(_boss_audio_atten(), true)

	if boss_variant == 1:
		# Crucero Pirata: alfombra de 12 morteros pesados
		for i in range(12):
			var em_local := Vector3((float(i % 6) - 2.5) * 95.0, -68.0, -220.0 + float(i / 6) * 420.0)
			var em_world: Vector3 = global_transform * em_local
			var aim: Vector3 = _target_player.global_position + Vector3(randf_range(-130.0, 130.0), 45.0, randf_range(-130.0, 130.0))
			var orb := LaserPulse.acquire(_vfx_root)
			orb.setup_enemy_orb(em_world, (aim - em_world).normalized(), 385.0, _target_player, 21.0, _vfx_root, Color(1.70, 0.48, 0.12), 1.65, -120.0)
	elif boss_variant == 2:
		# Halcón Carmesí: vórtice en espiral de 10 orbes carmesí
		for i in range(10):
			var ang: float = _pulse_time * 1.6 + float(i) * (TAU / 10.0)
			var em_world: Vector3 = global_transform * Vector3(cos(ang) * 190.0, -52.0, sin(ang) * 210.0)
			var aim: Vector3 = _target_player.global_position + Vector3(cos(ang) * 75.0, sin(ang) * 45.0, 0.0)
			var orb := LaserPulse.acquire(_vfx_root)
			orb.setup_enemy_orb(em_world, (aim - em_world).normalized(), 430.0, _target_player, 20.5, _vfx_root, Color(1.75, 0.14, 0.34), 1.55, 0.0)
	elif boss_variant == 3:
		# Coloso Espacial IV: anillo estelar expansivo de 12 orbes violeta-cian
		var origin_w: Vector3 = global_transform * Vector3(0.0, -60.0, -80.0)
		var base_dir: Vector3 = (_target_player.global_position - origin_w).normalized()
		var r_v: Vector3 = global_transform.basis.x
		var u_v: Vector3 = global_transform.basis.y
		for i in range(12):
			var ang: float = float(i) * (TAU / 12.0)
			var ring_v: Vector3 = r_v * cos(ang) + u_v * sin(ang)
			var orb := LaserPulse.acquire(_vfx_root)
			orb.setup_enemy_orb(origin_w + ring_v * 110.0, (base_dir + ring_v * 0.08).normalized(), 415.0, _target_player, 22.0, _vfx_root, Color(0.55, 0.45, 1.85), 1.70, 0.0)
	else:
		for i in range(8):
			var em_local := Vector3((float(i % 4) - 1.5) * 95.0, -68.0, -180.0 + float(i / 4) * 320.0)
			var em_world: Vector3 = global_transform * em_local
			var aim: Vector3 = _target_player.global_position + Vector3(randf_range(-85.0, 85.0), 40.0, randf_range(-85.0, 85.0))
			var dir: Vector3 = (aim - em_world).normalized()
			var orb := LaserPulse.acquire(_vfx_root)
			orb.setup_enemy_orb(em_world, dir, 395.0, _target_player, 22.0, _vfx_root, Color(1.65, 0.34, 0.14), 1.65, -110.0)

func _fire_homing_ribbons(enraged: bool) -> void:
	_ribbon_timer = (2.0 if enraged else 2.8) if boss_variant == 2 else (2.5 if enraged else 3.4)
	if _target_player == null or not is_instance_valid(_target_player) or _vfx_root == null:
		return
	if "dead" in _target_player and bool(_target_player.get("dead")):
		return
	if global_position.distance_to(_target_player.global_position) > 6200.0:
		return
	AudioManager.play_enemy_homing(_boss_audio_atten(), true)

	var wings := [
		Vector3(-190.0, 12.0, 60.0), Vector3(190.0, 12.0, 60.0),
		Vector3(-140.0, 22.0, -140.0), Vector3(140.0, 22.0, -140.0),
		Vector3(-140.0, 22.0, 240.0), Vector3(140.0, 22.0, 240.0),
		Vector3(-75.0, -35.0, -240.0), Vector3(75.0, -35.0, -240.0)
	]
	var spd: float = 510.0 if boss_variant == 2 else 470.0
	var rib_col := Color(1.0, 0.14, 0.42, 0.98) if boss_variant == 2 else (Color(0.45, 0.72, 1.0, 0.98) if boss_variant == 3 else Color(1.0, 0.22, 0.18, 0.98))
	if boss_variant == 2:
		wings.append_array([
			Vector3(-240.0, 18.0, -40.0), Vector3(240.0, 18.0, -40.0),
			Vector3(-240.0, 18.0, 140.0), Vector3(240.0, 18.0, 140.0)
		])
	for i in range(wings.size()):
		var em_world: Vector3 = global_transform * wings[i]
		var out_v: Vector3 = (global_transform.basis.x * (-1.0 if i % 2 == 0 else 1.0) * 0.65 - Vector3.UP * 0.45).normalized()
		var rib := LaserPulse.acquire(_vfx_root)
		rib.setup_enemy_homing_ribbon(em_world, out_v, spd, _target_player, 17.5, _vfx_root, rib_col)

func _process_orbital_beam(delta: float, enraged: bool) -> void:
	if _target_player == null or not is_instance_valid(_target_player) or ("dead" in _target_player and bool(_target_player.get("dead"))):
		_hide_beam_visuals()
		return

	var muzzle: Vector3 = global_transform * Vector3(0.0, -76.0, -60.0)
	var muzzle2: Vector3 = global_transform * Vector3(120.0, -52.0, 40.0)
	if _beam_state == 0:
		_beam_cycle_timer -= delta
		if _beam_cycle_timer <= 0.0 and global_position.distance_to(_target_player.global_position) <= 6200.0:
			_beam_state = 1
			_beam_state_timer = 0.90
			_beam_target_pos = _target_player.global_position
			_beam_charge_orb.visible = true
			_beam_core.visible = true
			_beam_sheath.visible = false
	elif _beam_state == 1:
		_beam_state_timer -= delta
		var ch_t: float = 1.0 - clampf(_beam_state_timer / 0.90, 0.0, 1.0)
		_beam_charge_orb.scale = Vector3.ONE * lerpf(0.35, 1.85, ch_t)
		_beam_target_pos = _beam_target_pos.lerp(_target_player.global_position, 1.0 - exp(-2.5 * delta))
		var b_dir: Vector3 = (_beam_target_pos - muzzle).normalized()
		_align_beam_mesh(_beam_core, muzzle, b_dir, 5800.0, Vector3(0.20, 5800.0, 0.20))
		if _beam_state_timer <= 0.0:
			_beam_state = 2
			_beam_state_timer = 2.35 if enraged else 1.90
			_beam_sheath.visible = true
	else:
		AudioManager.keep_enemy_beam_alive(1.0)
		_beam_state_timer -= delta
		_beam_target_pos = _beam_target_pos.lerp(_target_player.global_position, 1.0 - exp(-2.6 * delta))
		var b_dir: Vector3 = (_beam_target_pos - muzzle).normalized()
		var beam_len: float = _apply_orbital_beam_world_hit(muzzle, b_dir, 5800.0, delta, 240.0)
		_align_beam_mesh(_beam_core, muzzle, b_dir, beam_len, Vector3(1.0, beam_len, 1.0))
		_align_beam_mesh(_beam_sheath, muzzle, b_dir, beam_len, Vector3(1.0 + 0.18 * sin(_pulse_time * 38.0), beam_len, 1.0 + 0.18 * cos(_pulse_time * 38.0)))

		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(_target_player.global_position, muzzle, muzzle + b_dir * beam_len)
		if closest.distance_to(_target_player.global_position) <= 26.0:
			if _target_player.has_method("apply_damage"):
				_target_player.call("apply_damage", 105.0 * delta, closest)

		_beam_core2.visible = true
		_beam_sheath2.visible = true
		var b_dir2: Vector3 = ((_beam_target_pos + global_transform.basis.x * 55.0) - muzzle2).normalized()
		var beam_len2: float = _apply_orbital_beam_world_hit(muzzle2, b_dir2, 5800.0, delta, 200.0)
		_align_beam_mesh(_beam_core2, muzzle2, b_dir2, beam_len2, Vector3(0.85, beam_len2, 0.85))
		_align_beam_mesh(_beam_sheath2, muzzle2, b_dir2, beam_len2, Vector3(0.95, beam_len2, 0.95))
		var c2: Vector3 = Geometry3D.get_closest_point_to_segment(_target_player.global_position, muzzle2, muzzle2 + b_dir2 * beam_len2)
		if c2.distance_to(_target_player.global_position) <= 22.0 and _target_player.has_method("apply_damage"):
			_target_player.call("apply_damage", 85.0 * delta, c2)

		if _beam_state_timer <= 0.0:
			_beam_state = 0
			_beam_cycle_timer = (2.1 if enraged else 2.8) if boss_variant == 2 else (2.9 if enraged else 3.8)
			_hide_beam_visuals()

func _apply_orbital_beam_world_hit(origin: Vector3, dir: Vector3, max_len: float, delta: float, dps: float) -> float:
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		return max_len
	if _beam_ray_q == null:
		_beam_ray_q = PhysicsRayQueryParameters3D.new()
		_beam_ray_q.collision_mask = GameConstants.LAYER_WORLD
	_beam_ray_q.from = origin
	_beam_ray_q.to = origin + dir * max_len
	var hit := world_3d.direct_space_state.intersect_ray(_beam_ray_q)
	if hit.is_empty():
		return max_len
	var w_pos: Vector3 = hit["position"]
	var w_normal: Vector3 = hit["normal"]
	var col: Object = hit["collider"]
	var hit_p_idx: int = -1
	var skip_scorch: bool = false
	var is_pillar: bool = col != null and col.has_meta(&"pillar_index") and MapGenerator.active_instance != null
	if is_pillar:
		hit_p_idx = int(col.get_meta(&"pillar_index"))
		var p_res: Dictionary = MapGenerator.active_instance.damage_pillar(hit_p_idx, dps * delta, w_pos, false)
		skip_scorch = bool(p_res.get("destroyed", false))
	var now_ms_b: int = Time.get_ticks_msec()
	if now_ms_b - _beam_pillar_vfx_ms >= 100 and _vfx_root != null and is_instance_valid(_vfx_root):
		_beam_pillar_vfx_ms = now_ms_b
		if not skip_scorch:
			var scorch := DestructionVFX.create_scorch(w_pos, w_normal, randf_range(24.0, 36.0), 22.0, 1.65, 1, hit_p_idx)
			_vfx_root.add_child(scorch)
		var erup := DestructionVFX.create_impact_eruption(w_pos, w_normal)
		_vfx_root.add_child(erup)
	return clampf(origin.distance_to(w_pos), 24.0, max_len)

func _hide_beam_visuals() -> void:
	if _beam_charge_orb != null:
		_beam_charge_orb.visible = false
	if _beam_core != null:
		_beam_core.visible = false
	if _beam_sheath != null:
		_beam_sheath.visible = false
	if _beam_core2 != null:
		_beam_core2.visible = false
	if _beam_sheath2 != null:
		_beam_sheath2.visible = false

func _align_beam_mesh(mesh_node: MeshInstance3D, start_pos: Vector3, dir: Vector3, length: float, sc: Vector3) -> void:
	if mesh_node == null:
		return
	var mid: Vector3 = start_pos + dir * (length * 0.5)
	var up_ref: Vector3 = Vector3.FORWARD if absf(dir.y) > 0.96 else Vector3.UP
	var look_b := Basis.looking_at(dir, up_ref)
	mesh_node.global_transform = Transform3D(look_b * Basis(Vector3.RIGHT, PI * 0.5), mid)
	mesh_node.scale = sc

func flash_hit() -> void:
	pass

func take_damage(amount: float, from_mega: bool, hit_pos: Vector3) -> bool:
	if dead:
		return false
	if shield_active:
		if _vfx_root != null and is_instance_valid(_vfx_root):
			var now_ms_s: int = Time.get_ticks_msec()
			if now_ms_s - _last_shield_impact_ms >= 55:
				_last_shield_impact_ms = now_ms_s
				var blast := ExplosionVFX.new()
				_vfx_root.add_child(blast)
				blast.setup_impact_blast(hit_pos, 1.1)
		return false
	hp -= amount
	if hp > 0.0 and _vfx_root != null and is_instance_valid(_vfx_root):
		var now_ms: int = Time.get_ticks_msec()
		var min_gap: int = 55 if from_mega else 20
		if now_ms - _last_impact_ms >= min_gap:
			_last_impact_ms = now_ms
			var blast := ExplosionVFX.new()
			_vfx_root.add_child(blast)
			blast.setup_impact_blast(hit_pos, 2.1)
	if hp <= 0.0:
		dead = true
		_hide_beam_visuals()
		for tp in _thruster_plumes:
			(tp["mount"] as Node3D).visible = false
		for cs in _hull_shapes:
			cs.disabled = true
		if _hull_body != null:
			_hull_body.collision_layer = 0
		for s in _hex_shields:
			(s["col_shape"] as CollisionShape3D).disabled = true
			(s["body"] as AnimatableBody3D).collision_layer = 0
			(s["mesh"] as MeshInstance3D).visible = false
		if is_in_group(&"enemies"):
			remove_from_group(&"enemies")
		if _vfx_root != null and is_instance_valid(_vfx_root):
			for i in range(8):
				var off := Vector3(randf_range(-190.0, 190.0), randf_range(-55.0, 55.0), randf_range(-340.0, 340.0))
				var exp_vfx := ExplosionVFX.new()
				_vfx_root.add_child(exp_vfx)
				exp_vfx.setup(global_position + off, true)
		destroyed.emit(self, true if from_mega else false, global_position, enemy_tier, score_value)
		queue_free()
		return true
	return false
