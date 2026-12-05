class_name LaserPulse
extends Node3D

const BEAM_SHADER: Shader = preload("res://shaders/beam_energy.gdshader")

enum Mode { LANCE, BOLT, ORB, HOMING_RIBBON }

static var _shared_core_mesh: CylinderMesh
static var _shared_core_mat: StandardMaterial3D
static var _shared_super_core_mat: StandardMaterial3D
static var _shared_sheath_mesh: CylinderMesh
static var _shared_sheath_mat: ShaderMaterial
static var _shared_super_sheath_mat: ShaderMaterial
static var _shared_impact_mesh: SphereMesh
static var _shared_impact_mat: StandardMaterial3D
static var _shared_bolt_mesh: CylinderMesh
static var _shared_bolt_core_mesh: CylinderMesh
static var _shared_bolt_core_mat: StandardMaterial3D
static var _shared_orb_mesh: SphereMesh
static var _shared_orb_ring: TorusMesh
static var _shared_color_mats: Dictionary = {}
static var _pool: Array[LaserPulse] = []
const MAX_POOL_SIZE: int = 96

static func acquire(parent: Node) -> LaserPulse:
	var lp: LaserPulse = null
	while not _pool.is_empty():
		var cand: LaserPulse = _pool.pop_back()
		if is_instance_valid(cand):
			lp = cand
			break
	if lp == null:
		lp = LaserPulse.new()
	lp._age = 0.0
	lp.visible = true
	lp.set_process(true)
	if parent != null and is_instance_valid(parent):
		if lp.get_parent() != parent:
			if lp.get_parent() != null:
				lp.get_parent().remove_child(lp)
			parent.add_child(lp)
	return lp

static func clear_pool() -> void:
	for p in _pool:
		if is_instance_valid(p):
			p.queue_free()
	_pool.clear()

static func _get_additive_mat(col: Color) -> StandardMaterial3D:
	var key := Vector3i(roundi(col.r * 20.0), roundi(col.g * 20.0), roundi(col.b * 20.0))
	if _shared_color_mats.has(key):
		return _shared_color_mats[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = col
	_shared_color_mats[key] = mat
	return mat

static func warm_cache() -> void:
	if _shared_core_mesh == null:
		_shared_core_mesh = CylinderMesh.new()
		_shared_core_mesh.top_radius = 0.14
		_shared_core_mesh.bottom_radius = 0.14
		_shared_core_mesh.height = 1.0
		_shared_core_mesh.radial_segments = 8
		_shared_core_mat = StandardMaterial3D.new()
		_shared_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shared_core_mat.albedo_color = Color(0.85, 1.10, 1.25)

	if _shared_super_core_mat == null:
		_shared_super_core_mat = StandardMaterial3D.new()
		_shared_super_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_super_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shared_super_core_mat.albedo_color = Color(1.45, 1.35, 0.85)

	if _shared_sheath_mesh == null:
		_shared_sheath_mesh = CylinderMesh.new()
		_shared_sheath_mesh.top_radius = 0.30
		_shared_sheath_mesh.bottom_radius = 0.30
		_shared_sheath_mesh.height = 1.0
		_shared_sheath_mesh.radial_segments = 10
		_shared_sheath_mat = ShaderMaterial.new()
		_shared_sheath_mat.shader = BEAM_SHADER
		_shared_sheath_mat.set_shader_parameter("core_color", Color(0.95, 1.0, 1.0, 1.0))
		_shared_sheath_mat.set_shader_parameter("outer_color", Color(0.15, 0.85, 1.0, 1.0))
		_shared_sheath_mat.set_shader_parameter("energy_intensity", 1.15)
		_shared_sheath_mat.set_shader_parameter("alpha_scale", 0.42)
		_shared_sheath_mat.set_shader_parameter("edge_softness", 2.8)
		_shared_sheath_mat.set_shader_parameter("scroll_speed", 18.0)

	if _shared_super_sheath_mat == null:
		_shared_super_sheath_mat = ShaderMaterial.new()
		_shared_super_sheath_mat.shader = BEAM_SHADER
		_shared_super_sheath_mat.set_shader_parameter("core_color", Color(1.0, 0.96, 0.72, 1.0))
		_shared_super_sheath_mat.set_shader_parameter("outer_color", Color(0.18, 0.92, 1.0, 1.0))
		_shared_super_sheath_mat.set_shader_parameter("energy_intensity", 1.55)
		_shared_super_sheath_mat.set_shader_parameter("alpha_scale", 0.62)
		_shared_super_sheath_mat.set_shader_parameter("edge_softness", 2.2)
		_shared_super_sheath_mat.set_shader_parameter("scroll_speed", 26.0)

	if _shared_impact_mesh == null:
		_shared_impact_mesh = SphereMesh.new()
		_shared_impact_mesh.radius = 1.6
		_shared_impact_mesh.height = 3.2
		_shared_impact_mat = StandardMaterial3D.new()
		_shared_impact_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_impact_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shared_impact_mat.albedo_color = Color(0.75, 1.30, 1.55)

	if _shared_bolt_mesh == null:
		_shared_bolt_mesh = CylinderMesh.new()
		_shared_bolt_mesh.top_radius = 0.56
		_shared_bolt_mesh.bottom_radius = 0.22
		_shared_bolt_mesh.height = 10.0
		_shared_bolt_mesh.radial_segments = 8

	if _shared_bolt_core_mesh == null:
		_shared_bolt_core_mesh = CylinderMesh.new()
		_shared_bolt_core_mesh.top_radius = 0.18
		_shared_bolt_core_mesh.bottom_radius = 0.10
		_shared_bolt_core_mesh.height = 8.4
		_shared_bolt_core_mesh.radial_segments = 6
		_shared_bolt_core_mat = _get_additive_mat(Color(1.85, 1.80, 1.70))

	if _shared_orb_mesh == null:
		_shared_orb_mesh = SphereMesh.new()
		_shared_orb_mesh.radius = 4.2
		_shared_orb_mesh.height = 8.4
		_shared_orb_mesh.radial_segments = 16
		_shared_orb_mesh.rings = 10

	if _shared_orb_ring == null:
		_shared_orb_ring = TorusMesh.new()
		_shared_orb_ring.inner_radius = 5.4
		_shared_orb_ring.outer_radius = 6.6
		_shared_orb_ring.rings = 16
		_shared_orb_ring.ring_segments = 8

	# Pre-warm enemy palette materials
	_get_additive_mat(Color(1.65, 0.28, 0.16))
	_get_additive_mat(Color(1.65, 1.10, 0.20))
	_get_additive_mat(Color(1.55, 0.24, 0.85))
	_get_additive_mat(Color(1.55, 0.45, 0.14))

var _mode: Mode = Mode.LANCE
var _age: float = 0.0
var _lifetime: float = 0.12
var _dist: float = 1.0
var _width_scale: float = 1.0
var _supercharged: bool = false
var _follow_muzzle: Node3D = null
var _lance_end_pos: Vector3 = Vector3.ZERO

var _lance_core: MeshInstance3D
var _lance_sheath: MeshInstance3D
var _impact_sphere: MeshInstance3D
var _impact_ring: MeshInstance3D

# Enemy projectile mode
var _velocity: Vector3 = Vector3.ZERO
var _speed: float = 300.0
var _target_player: Node3D = null
var _bolt_damage: float = 11.0
var _vfx_root: Node3D = null
var _orb_radius: float = 1.0
var _gravity_y: float = 0.0
var _bolt_sheath_node: MeshInstance3D = null
var _bolt_core_node: MeshInstance3D = null
var _orb_core_node: MeshInstance3D = null
var _orb_inner_node: MeshInstance3D = null
var _orb_ring_node: MeshInstance3D = null
var _ribbon: RibbonTrail = null
var _ray_q: PhysicsRayQueryParameters3D = null

func _hide_all_visuals() -> void:
	if _lance_core: _lance_core.visible = false
	if _lance_sheath: _lance_sheath.visible = false
	if _impact_sphere: _impact_sphere.visible = false
	if _impact_ring: _impact_ring.visible = false
	if _bolt_sheath_node: _bolt_sheath_node.visible = false
	if _bolt_core_node: _bolt_core_node.visible = false
	if _orb_core_node: _orb_core_node.visible = false
	if _orb_inner_node: _orb_inner_node.visible = false
	if _orb_ring_node: _orb_ring_node.visible = false
	if _ribbon:
		_ribbon.clear_trail()
		_ribbon.visible = false

func _retire() -> void:
	_hide_all_visuals()
	_target_player = null
	_vfx_root = null
	_follow_muzzle = null
	visible = false
	set_process(false)
	if _pool.size() < MAX_POOL_SIZE:
		_pool.append(self)
	else:
		queue_free()

func setup_player_lance(start_pos: Vector3, end_pos: Vector3, hit_something: bool, width_scale: float = 1.0, supercharged: bool = false, follow_muzzle: Node3D = null) -> void:
	warm_cache()
	_hide_all_visuals()
	_mode = Mode.LANCE
	_supercharged = supercharged
	_width_scale = width_scale
	_follow_muzzle = follow_muzzle
	_lance_end_pos = end_pos
	_lifetime = 0.16 if supercharged else 0.12
	var span: Vector3 = end_pos - start_pos
	_dist = maxf(span.length(), 1.0)
	var mid: Vector3 = (start_pos + end_pos) * 0.5
	global_position = mid
	var dir: Vector3 = span / _dist
	var up: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	look_at_from_position(mid, end_pos, up)

	if _lance_core == null:
		_lance_core = MeshInstance3D.new()
		_lance_core.mesh = _shared_core_mesh
		_lance_core.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_lance_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_lance_core)
	_lance_core.visible = true
	_lance_core.material_override = _shared_super_core_mat if supercharged else _shared_core_mat
	_lance_core.scale = Vector3(_width_scale, _dist, _width_scale)

	if _lance_sheath == null:
		_lance_sheath = MeshInstance3D.new()
		_lance_sheath.mesh = _shared_sheath_mesh
		_lance_sheath.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_lance_sheath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_lance_sheath)
	_lance_sheath.visible = true
	_lance_sheath.material_override = _shared_super_sheath_mat if supercharged else _shared_sheath_mat
	_lance_sheath.scale = Vector3(_width_scale * 1.2, _dist, _width_scale * 1.2)

	if hit_something:
		DestructionVFX.warm_cache()
		var imp_m: float = 1.45 if supercharged else 1.0
		if _impact_sphere == null:
			_impact_sphere = MeshInstance3D.new()
			_impact_sphere.mesh = _shared_impact_mesh
			_impact_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_impact_sphere)
		_impact_sphere.visible = true
		_impact_sphere.material_override = _shared_super_core_mat if supercharged else _shared_impact_mat
		_impact_sphere.position = Vector3(0.0, 0.0, -_dist * 0.5)
		_impact_sphere.scale = Vector3.ONE * imp_m

		if _impact_ring == null:
			_impact_ring = MeshInstance3D.new()
			_impact_ring.mesh = DestructionVFX._shared_eruption_ring
			_impact_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			_impact_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_impact_ring)
		_impact_ring.visible = true
		_impact_ring.material_override = _shared_super_core_mat if supercharged else _shared_impact_mat
		_impact_ring.position = Vector3(0.0, 0.0, -_dist * 0.5)
		_impact_ring.scale = Vector3.ONE * (0.25 * imp_m)

func setup_enemy_bolt(start_pos: Vector3, dir: Vector3, speed: float, target_player: Node3D, damage: float = 11.0, bolt_col: Color = Color(1.65, 0.32, 0.16), len_scale: float = 1.0, rad_scale: float = 1.0) -> void:
	warm_cache()
	_hide_all_visuals()
	_mode = Mode.BOLT
	_lifetime = 4.8
	var n_dir: Vector3 = dir.normalized()
	_speed = speed
	_velocity = n_dir * speed
	_target_player = target_player
	_bolt_damage = damage
	global_position = start_pos
	var up: Vector3 = Vector3.UP if absf(n_dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	look_at_from_position(start_pos, start_pos + n_dir, up)

	if _bolt_sheath_node == null:
		_bolt_sheath_node = MeshInstance3D.new()
		_bolt_sheath_node.mesh = _shared_bolt_mesh
		_bolt_sheath_node.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_bolt_sheath_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_bolt_sheath_node)
	_bolt_sheath_node.visible = true
	_bolt_sheath_node.material_override = _get_additive_mat(bolt_col)
	_bolt_sheath_node.scale = Vector3(rad_scale, len_scale, rad_scale)

	if _bolt_core_node == null:
		_bolt_core_node = MeshInstance3D.new()
		_bolt_core_node.mesh = _shared_bolt_core_mesh
		_bolt_core_node.material_override = _shared_bolt_core_mat
		_bolt_core_node.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_bolt_core_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_bolt_core_node)
	_bolt_core_node.visible = true
	_bolt_core_node.scale = Vector3(rad_scale, len_scale, rad_scale)

func setup_enemy_orb(start_pos: Vector3, dir: Vector3, speed: float, target_player: Node3D, damage: float, vfx_root: Node3D, orb_col: Color = Color(1.55, 0.26, 0.90), orb_radius: float = 1.0, gravity_y: float = 0.0) -> void:
	warm_cache()
	_hide_all_visuals()
	_mode = Mode.ORB
	_lifetime = 5.6
	var n_dir: Vector3 = dir.normalized()
	_speed = speed
	_velocity = n_dir * speed
	_target_player = target_player
	_bolt_damage = damage
	_vfx_root = vfx_root
	_orb_radius = orb_radius
	_gravity_y = gravity_y
	global_position = start_pos

	if _orb_core_node == null:
		_orb_core_node = MeshInstance3D.new()
		_orb_core_node.mesh = _shared_orb_mesh
		_orb_core_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_orb_core_node)
	_orb_core_node.visible = true
	_orb_core_node.material_override = _get_additive_mat(orb_col)
	_orb_core_node.scale = Vector3.ONE * (orb_radius * 0.85)

	if _orb_inner_node == null:
		_orb_inner_node = MeshInstance3D.new()
		_orb_inner_node.mesh = _shared_orb_mesh
		_orb_inner_node.material_override = _shared_bolt_core_mat
		_orb_inner_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_orb_inner_node)
	_orb_inner_node.visible = true
	_orb_inner_node.scale = Vector3.ONE * (orb_radius * 0.45)

	if _orb_ring_node == null:
		_orb_ring_node = MeshInstance3D.new()
		_orb_ring_node.mesh = _shared_orb_ring
		_orb_ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_orb_ring_node)
	_orb_ring_node.visible = true
	_orb_ring_node.material_override = _get_additive_mat(orb_col * 1.15)
	_orb_ring_node.scale = Vector3.ONE * orb_radius

func setup_enemy_homing_ribbon(start_pos: Vector3, init_dir: Vector3, speed: float, target_player: Node3D, damage: float, vfx_root: Node3D, ribbon_col: Color = Color(1.0, 0.14, 0.55, 0.98)) -> void:
	warm_cache()
	_hide_all_visuals()
	RibbonTrail.get_shared_soft_material()
	_mode = Mode.HOMING_RIBBON
	_lifetime = 5.4
	var n_dir: Vector3 = init_dir.normalized()
	_speed = speed
	_velocity = n_dir * speed
	_target_player = target_player
	_bolt_damage = damage
	_vfx_root = vfx_root
	global_position = start_pos

	var safe_up: Vector3 = Vector3.UP if absf(n_dir.y) < 0.96 else Vector3.RIGHT
	basis = Basis.looking_at(n_dir, safe_up)

	if _ribbon == null:
		_ribbon = RibbonTrail.new()
		_ribbon.max_points = 32
		_ribbon.min_step_dist = 0.9
		_ribbon.max_trail_length = 38.0
		_ribbon.base_width = 0.72
		_ribbon.billboard_to_camera = true
		_ribbon.double_cross = false
		_ribbon.beam_mode = true
		_ribbon.soft_feather = 2.2
		add_child(_ribbon)
	_ribbon.visible = true
	_ribbon.trail_color = ribbon_col
	_ribbon.clear_trail()
	_ribbon.add_point(start_pos, basis.x, basis.y, false)

func _spawn_spark_vfx(pos: Vector3) -> void:
	if _vfx_root != null and is_instance_valid(_vfx_root):
		var sp := ExplosionVFX.new()
		_vfx_root.add_child(sp)
		sp.setup_spark(pos)

func _process(delta: float) -> void:
	_age += delta
	if _age >= _lifetime:
		if _mode == Mode.ORB:
			_spawn_spark_vfx(global_position)
		_retire()
		return

	if _mode == Mode.LANCE:
		if _follow_muzzle != null and is_instance_valid(_follow_muzzle) and _follow_muzzle.is_inside_tree():
			var cur_start: Vector3 = _follow_muzzle.global_position
			var span: Vector3 = _lance_end_pos - cur_start
			if span.length_squared() > 1.0:
				_dist = span.length()
				var mid: Vector3 = (cur_start + _lance_end_pos) * 0.5
				var dir: Vector3 = span / _dist
				var up: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
				look_at_from_position(mid, _lance_end_pos, up)
				if _impact_sphere:
					_impact_sphere.position = Vector3(0.0, 0.0, -_dist * 0.5)
				if _impact_ring:
					_impact_ring.position = Vector3(0.0, 0.0, -_dist * 0.5)
		var t: float = 1.0 - (_age / _lifetime)
		var w: float = _width_scale
		var imp_m: float = 1.45 if _supercharged else 1.0
		if _lance_core:
			_lance_core.scale = Vector3(t * w, _dist, t * w)
		if _lance_sheath:
			_lance_sheath.scale = Vector3(t * 1.25 * w, _dist, t * 1.25 * w)
		if _impact_sphere:
			_impact_sphere.scale = Vector3.ONE * ((0.4 + 1.2 * t) * imp_m)
		if _impact_ring:
			var r_sc: float = lerpf(0.25, 1.15, 1.0 - t) * imp_m
			_impact_ring.scale = Vector3.ONE * r_sc
		return

	if _mode == Mode.ORB:
		_velocity.y += _gravity_y * delta
		if _orb_ring_node != null:
			_orb_ring_node.rotate_y(delta * 9.0)
			_orb_ring_node.rotate_x(delta * 6.5)
	elif _mode == Mode.HOMING_RIBBON:
		if _age >= 0.22 and _age <= 2.7 and _target_player != null and is_instance_valid(_target_player):
			var cur_dir: Vector3 = _velocity.normalized()
			var des_dir: Vector3 = (_target_player.global_position - global_position).normalized()
			var dot_v: float = clampf(cur_dir.dot(des_dir), -1.0, 1.0)
			var ang: float = acos(dot_v)
			if ang > 0.001:
				var max_step: float = 3.1 * delta
				var new_dir: Vector3 = cur_dir.slerp(des_dir, clampf(max_step / ang, 0.0, 1.0)).normalized()
				_velocity = new_dir * _speed

	var prev_pos: Vector3 = global_position
	var step: Vector3 = _velocity * delta
	var next_pos: Vector3 = prev_pos + step

	if prev_pos.y <= 680.0 or next_pos.y <= 680.0:
		var world_3d: World3D = get_world_3d()
		if world_3d != null:
			if _ray_q == null:
				_ray_q = PhysicsRayQueryParameters3D.new()
				_ray_q.collision_mask = GameConstants.LAYER_WORLD
			_ray_q.from = prev_pos
			_ray_q.to = next_pos
			var hit := world_3d.direct_space_state.intersect_ray(_ray_q)
			if not hit.is_empty():
				var col: Object = hit["collider"]
				var hit_pos: Vector3 = hit["position"]
				var hit_nrm: Vector3 = hit["normal"]
				var vfx_parent: Node = _vfx_root if (_vfx_root != null and is_instance_valid(_vfx_root)) else get_parent()
				var hit_p_idx: int = -1
				var skip_scorch: bool = false
				if col != null and col.has_meta(&"pillar_index") and MapGenerator.active_instance != null:
					hit_p_idx = int(col.get_meta(&"pillar_index"))
					var p_dmg: float = _bolt_damage * (2.6 if _mode == Mode.ORB else (1.8 if _mode == Mode.HOMING_RIBBON else 1.35))
					var p_res: Dictionary = MapGenerator.active_instance.damage_pillar(hit_p_idx, p_dmg, hit_pos, false)
					skip_scorch = bool(p_res.get("destroyed", false))
					if vfx_parent != null and is_instance_valid(vfx_parent):
						var blast := ExplosionVFX.new()
						vfx_parent.add_child(blast)
						blast.setup_impact_blast(hit_pos, 0.75 if _mode == Mode.BOLT else 1.25)
				elif _mode != Mode.BOLT:
					if vfx_parent != null and is_instance_valid(vfx_parent):
						var erup := DestructionVFX.create_impact_eruption(hit_pos, hit_nrm, 1.1)
						vfx_parent.add_child(erup)
				if not skip_scorch and vfx_parent != null and is_instance_valid(vfx_parent):
					var cr_r: float = randf_range(15.0, 22.0) if _mode == Mode.ORB else (randf_range(11.0, 16.0) if _mode == Mode.HOMING_RIBBON else randf_range(7.0, 10.0))
					var st_id: int = 0 if _mode == Mode.ORB else (1 if _mode == Mode.HOMING_RIBBON else 2)
					var crater := DestructionVFX.create_scorch(hit_pos, hit_nrm, cr_r, 15.0, 1.25, st_id, hit_p_idx)
					vfx_parent.add_child(crater)
				_retire()
				return

	global_position = next_pos
	if _mode == Mode.HOMING_RIBBON and _ribbon != null:
		var vel_dir: Vector3 = _velocity.normalized() if _velocity.length_squared() > 0.001 else Vector3.FORWARD
		var safe_up: Vector3 = Vector3.UP if absf(vel_dir.y) < 0.96 else Vector3.RIGHT
		var b := Basis.looking_at(vel_dir, safe_up)
		_ribbon.add_point(next_pos, b.x, b.y, false)

	if _target_player != null and is_instance_valid(_target_player):
		var hit_r: float = (8.5 * _orb_radius) if _mode == Mode.ORB else (6.5 if _mode == Mode.HOMING_RIBBON else 6.2)
		var dist_to_player: float = _closest_point_segment_dist(prev_pos, next_pos, _target_player.global_position)
		if dist_to_player <= hit_r:
			if _target_player.has_method("apply_damage"):
				_target_player.call("apply_damage", _bolt_damage, prev_pos)
			if _mode != Mode.BOLT:
				_spawn_spark_vfx(next_pos)
			_retire()

func _closest_point_segment_dist(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab: Vector3 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)
