class_name GroundMissileUnit
extends Node3D

const SAM_PATHS: Array[String] = [
	"res://assets/models/tierra/sam_tierra1.glb",
	"res://assets/models/tierra/sam_tierra2.glb",
	"res://assets/models/tierra/sam_tierra3.glb",
	"res://assets/models/tierra/sam_tierra4.glb",
]

const SAM_SCALES: Array[float] = [
	18.0 / 11.89,
	22.0 / 70.69,
	18.0 / 9.37,
	18.0 / 8.18,
]

const SAM_Y_OFFSETS: Array[float] = [0.0, 0.0, 0.02, 0.0]

static var _shared_beacon_mesh: SphereMesh
static var _shared_beacon_mat: StandardMaterial3D

var unit_variant: int = 0
var enemy_tier: int = 10
var is_boss: bool = false
var is_ground_unit: bool = true
var max_hp: float = 95.0
var hp: float = 95.0
var hit_radius: float = 20.0
var score_value: int = 260
var dead: bool = false

var _target_player: Node3D
var _vfx_root: Node3D
var _model_root: Node3D
var _hull_body: StaticBody3D
var _hull_shape: CollisionShape3D
var _beacon: MeshInstance3D
var _meshes: Array[MeshInstance3D] = []

var _fire_timer: float = 3.2
var _fire_interval: float = 4.4
var _burst_count: int = 0
var _burst_delay: float = 0.0
var _hit_flash_timer: float = 0.0
var _pulse_time: float = 0.0

func _ready() -> void:
	add_to_group(&"enemies")

func setup(variant: int, player: Node3D, vfx_root: Node3D, idx: int) -> void:
	unit_variant = clampi(variant, 0, SAM_PATHS.size() - 1)
	_target_player = player
	_vfx_root = vfx_root

	# Slightly higher armor and salvo size on heavier SAM platforms
	max_hp = 85.0 + float(unit_variant) * 18.0
	hp = max_hp
	_fire_interval = maxf(3.3, 4.6 - float(unit_variant) * 0.35)
	_fire_timer = 2.2 + float(idx % 5) * 0.55
	score_value = 240 + unit_variant * 55

	_instantiate_model()
	_create_hull_collision()
	_create_tactical_beacon()

func _instantiate_model() -> void:
	var path: String = SAM_PATHS[unit_variant]
	var sc: PackedScene = JetVisual.get_model_scene(path)
	if sc == null:
		return
	_model_root = sc.instantiate() as Node3D
	if _model_root == null:
		return
	var s: float = SAM_SCALES[unit_variant]
	_model_root.scale = Vector3.ONE * s
	_model_root.position = Vector3(0.0, SAM_Y_OFFSETS[unit_variant], 0.0)
	add_child(_model_root)
	_prepare_meshes(_model_root)

func _prepare_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_meshes.append(mi)
	for child in node.get_children():
		_prepare_meshes(child)

func _create_hull_collision() -> void:
	_hull_body = StaticBody3D.new()
	_hull_body.name = "SAMHullBody"
	_hull_body.collision_layer = GameConstants.LAYER_ENEMY
	_hull_body.collision_mask = 0
	_hull_body.set_meta(&"enemy_owner", self)
	add_child(_hull_body)

	var box := BoxShape3D.new()
	box.size = Vector3(22.0, 18.0, 22.0)
	_hull_shape = CollisionShape3D.new()
	_hull_shape.shape = box
	_hull_shape.position = Vector3(0.0, 9.0, 0.0)
	_hull_body.add_child(_hull_shape)

func _create_tactical_beacon() -> void:
	if _shared_beacon_mesh == null:
		_shared_beacon_mesh = SphereMesh.new()
		_shared_beacon_mesh.radius = 2.4
		_shared_beacon_mesh.height = 4.8
		_shared_beacon_mesh.radial_segments = 10
		_shared_beacon_mesh.rings = 6
	if _shared_beacon_mat == null:
		_shared_beacon_mat = StandardMaterial3D.new()
		_shared_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_beacon_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shared_beacon_mat.albedo_color = Color(1.5, 0.48, 0.14, 0.72)

	_beacon = MeshInstance3D.new()
	_beacon.mesh = _shared_beacon_mesh
	_beacon.material_override = _shared_beacon_mat
	_beacon.position = Vector3(0.0, 22.0, 0.0)
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon)

func _physics_process(delta: float) -> void:
	if dead:
		return
	_pulse_time += delta

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0:
			for m in _meshes:
				if is_instance_valid(m):
					m.material_override = null

	if _beacon != null and is_instance_valid(_beacon):
		var pulse: float = 0.85 + 0.30 * sin(_pulse_time * 5.2)
		_beacon.scale = Vector3.ONE * pulse

	if _target_player == null or not is_instance_valid(_target_player):
		return
	if "dead" in _target_player and bool(_target_player.get("dead")):
		return
	if "is_taking_off" in _target_player and bool(_target_player.get("is_taking_off")):
		return

	# Track player horizontally on XZ plane
	var to_p := Vector3(
		_target_player.global_position.x - global_position.x,
		0.0,
		_target_player.global_position.z - global_position.z
	)
	var flat_dist: float = to_p.length()
	if flat_dist > 5.0 and _model_root != null:
		var yaw_target: float = atan2(-to_p.x, -to_p.z)
		_model_root.rotation.y = lerp_angle(_model_root.rotation.y, yaw_target, minf(1.0, delta * 2.2))

	# Salvo continuation
	if _burst_count > 0:
		_burst_delay -= delta
		if _burst_delay <= 0.0:
			_fire_sam_attack_step(_burst_count)
			_burst_count -= 1
			_burst_delay = 0.24
		return

	_fire_timer -= delta
	if _fire_timer <= 0.0:
		var dist3d: float = global_position.distance_to(_target_player.global_position)
		if dist3d >= 260.0 and dist3d <= 2650.0:
			_fire_timer = _fire_interval + randf_range(-0.3, 0.5)
			if unit_variant == 1 or unit_variant == 2:
				_burst_count = 3
			elif unit_variant == 3:
				_burst_count = 2
			else:
				_burst_count = 1
			_burst_delay = 0.0
		else:
			_fire_timer = 0.8

func _fire_sam_attack_step(step_left: int) -> void:
	if _vfx_root == null or not is_instance_valid(_vfx_root) or _target_player == null or not is_instance_valid(_target_player):
		return
	var atten: float = clampf(1.0 - global_position.distance_to(_target_player.global_position) / 2800.0, 0.25, 1.0)
	var sp: Vector3 = global_position + Vector3(randf_range(-4.0, 4.0), 14.0, randf_range(-4.0, 4.0))
	var to_p: Vector3 = (_target_player.global_position - sp).normalized()

	if unit_variant == 1:
		# SAM 2: Ráfaga antiaérea (flak rápido en los primeros 2 tiros) + 1 misil guiado
		if step_left > 1:
			AudioManager.play_enemy_laser(atten, false)
			var spread_dir: Vector3 = (to_p + Vector3(randf_range(-0.04, 0.04), randf_range(-0.03, 0.03), randf_range(-0.04, 0.04))).normalized()
			var bolt := LaserPulse.acquire(_vfx_root)
			bolt.setup_enemy_bolt(sp, spread_dir, 520.0, _target_player, 10.5, Color(1.65, 0.72, 0.18), 1.65, 1.15)
		else:
			AudioManager.play_enemy_homing(atten, true)
			var launch_dir: Vector3 = (Vector3.UP * 0.72 + to_p * 0.28).normalized()
			var rib := LaserPulse.acquire(_vfx_root)
			rib.setup_enemy_homing_ribbon(sp, launch_dir, 410.0, _target_player, 12.0, _vfx_root, Color(1.0, 0.58, 0.14, 0.98))
	elif unit_variant == 2:
		# SAM 3: Salva en abanico triple (-22° / 0° / +22°)
		AudioManager.play_enemy_homing(atten, true)
		var fan_ang: float = float(step_left - 2) * deg_to_rad(22.0)
		var side_x: Vector3 = to_p.cross(Vector3.UP).normalized()
		if side_x.length_squared() < 0.01:
			side_x = Vector3.RIGHT
		var launch_dir: Vector3 = (Vector3.UP * 0.74 + to_p * 0.26 + side_x * sin(fan_ang) * 0.42).normalized()
		var rib := LaserPulse.acquire(_vfx_root)
		rib.setup_enemy_homing_ribbon(sp, launch_dir, 405.0, _target_player, 11.5, _vfx_root, Color(1.0, 0.34, 0.16, 0.98))
	elif unit_variant == 3:
		# SAM 4: Orbe pesado de plasma antiaéreo + doble misil interceptor rápido (460 m/s)
		if step_left == 2:
			AudioManager.play_enemy_laser(atten, true)
			var orb := LaserPulse.acquire(_vfx_root)
			orb.setup_enemy_orb(sp, to_p, 385.0, _target_player, 16.5, _vfx_root, Color(1.45, 0.24, 1.65), 1.45, 0.0)
		AudioManager.play_enemy_homing(atten, true)
		var l_dir: Vector3 = (Vector3.UP * 0.65 + to_p * 0.35).normalized()
		var rib := LaserPulse.acquire(_vfx_root)
		rib.setup_enemy_homing_ribbon(sp, l_dir, 460.0, _target_player, 13.0, _vfx_root, Color(1.0, 0.18, 0.72, 0.98))
	else:
		# SAM 1: Misil pesado único vertical de arco alto
		AudioManager.play_enemy_homing(atten, true)
		var launch_dir: Vector3 = (Vector3.UP * 0.75 + to_p * 0.25).normalized()
		var rib := LaserPulse.acquire(_vfx_root)
		rib.setup_enemy_homing_ribbon(sp, launch_dir, 420.0, _target_player, 14.0, _vfx_root, Color(1.0, 0.42, 0.12, 0.98))

func take_damage(amount: float, from_mega: bool = false, hit_world_pos: Vector3 = Vector3.ZERO) -> bool:
	if dead:
		return false
	hp -= amount
	_hit_flash_timer = 0.08
	if JetVisual._shared_hit_flash_mat == null:
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1.4, 0.85, 0.55)
		JetVisual._shared_hit_flash_mat = fm
	for m in _meshes:
		if is_instance_valid(m):
			m.material_override = JetVisual._shared_hit_flash_mat

	if _vfx_root != null and is_instance_valid(_vfx_root) and hit_world_pos != Vector3.ZERO:
		var sp := ExplosionVFX.new()
		_vfx_root.add_child(sp)
		sp.setup_spark(hit_world_pos)

	if hp <= 0.0:
		dead = true
		remove_from_group(&"enemies")
		if _hull_shape != null and is_instance_valid(_hull_shape):
			_hull_shape.set_deferred("disabled", true)
		_spawn_death_fx(from_mega)
		queue_free()
		return true
	return false

func _spawn_death_fx(from_mega: bool) -> void:
	if _vfx_root != null and is_instance_valid(_vfx_root):
		var ex := ExplosionVFX.new()
		_vfx_root.add_child(ex)
		ex.setup(global_position + Vector3(0.0, 6.0, 0.0), from_mega)
		var scorch := DestructionVFX.create_scorch(Vector3(global_position.x, 0.25, global_position.z), Vector3.UP, 42.0, 18.0, 1.2, 2)
		_vfx_root.add_child(scorch)
