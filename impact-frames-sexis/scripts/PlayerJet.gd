class_name PlayerJet
extends CharacterBody3D

signal enemy_killed(enemy: Node, from_mega: bool, world_pos: Vector3, score_val: int)
signal enemy_hit(from_mega: bool)
signal mega_beam_started()
signal pillar_destroyed(center: Vector3, size: Vector3, color: Color)
signal player_damaged(amount: float)
signal player_died()
signal heavy_impact_hit(world_pos: Vector3, smear: float)
signal takeoff_started()
signal takeoff_liftoff(perfect: bool, world_pos: Vector3)
signal takeoff_completed(perfect: bool)

enum TakeoffPhase { NONE, IGNITION, ROLL, CLIMB, COMPLETE }

const SPEED_CRUISE: float = 259.55
const SPEED_MIN: float = 126.45
const SPEED_BOOST: float = 545.71
const SPEED_EVADE_BONUS: float = 113.14
const SPEED_SPIN_PROJECTILE: float = 616.0
const MAX_PITCH: float = 1.22

const MEGA_RANGE: float = 2600.0
const MEGA_RADIUS: float = 26.0
const MEGA_DPS: float = 420.0
const PRIMARY_RANGE: float = 1850.0
const PRIMARY_DAMAGE: float = 18.0
const PRIMARY_COOLDOWN: float = 0.127

const MAX_MISSILE_LOCKS: int = 8
const RAYS_PER_LOCK: int = 6
const MAX_MISSILE_RAYS: int = 24
const MAX_MISSILE_CHARGE_TIME: float = 0.77
const MISSILE_LOCK_INTERVAL: float = 0.091
const MISSILE_COOLDOWN: float = 1.69
const MISSILE_LOCK_RANGE: float = 4200.0

var player_variant: int = 0
var _speed_mult: float = 1.0
var _turn_mult: float = 1.0
var _missile_charge_max: float = MAX_MISSILE_CHARGE_TIME
var _mega_dps_mult: float = 1.0

var hp: float = 100.0
var max_hp: float = 100.0
var mega_energy: float = 100.0
var max_mega_energy: float = 100.0
var spin_energy: float = 100.0
var max_spin_energy: float = 100.0
var current_speed: float = SPEED_CRUISE
var speed_ratio: float = 0.35
var is_boosting: bool = false
var is_spin_projectile: bool = false
var is_mega_firing: bool = false
var is_locking_missiles: bool = false
var locked_targets: Array[Node3D] = []
var charged_ray_count: int = 0
var missile_cooldown_timer: float = 0.0
var invert_y: bool = false
var dead: bool = false
var controls_enabled: bool = false

var takeoff_phase: TakeoffPhase = TakeoffPhase.NONE
var is_taking_off: bool = false
var takeoff_charge: float = 0.0
var takeoff_speed_ratio: float = 0.0
var takeoff_pull_ready: bool = false
var takeoff_perfect: bool = false
var takeoff_perfect_boost: float = 0.0

var _takeoff_clock_running: bool = false
var _takeoff_timer: float = 0.0
var _takeoff_phase_timer: float = 0.0
var _takeoff_interacted: bool = false
var _takeoff_spark_accum: float = 0.0
var _takeoff_cam_pos: Vector3 = Vector3.ZERO
var _takeoff_cam_look: Vector3 = Vector3.ZERO
var _takeoff_roll_x: float = 0.0
var _takeoff_pull_mouse_accum: float = 0.0

var visual: JetVisual
var camera_rig: Node3D
var camera: Camera3D
var mega_beam: MegaBeam

var _vfx_root: Node3D
var _map_gen: MapGenerator

var _mouse_delta: Vector2 = Vector2.ZERO
var _yaw: float = 0.0
var _pitch: float = 0.0
var _yaw_vel: float = 0.0
var _pitch_vel: float = 0.0
var _visual_bank: float = 0.0
var _visual_pitch: float = 0.0
var _visual_yaw: float = 0.0
var _visual_pos: Vector3 = Vector3.ZERO
var _anim_time: float = 0.0
var _recoil_z: float = 0.0
var _recoil_roll: float = 0.0
var _recoil_pitch: float = 0.0
var _hit_jolt_roll: float = 0.0
var _hit_jolt_pitch: float = 0.0
var _was_boosting: bool = false
var _move_dir: Vector3 = Vector3.FORWARD

var _primary_timer: float = 0.0
var _primary_cooldown_val: float = PRIMARY_COOLDOWN
var _primary_dmg_mult: float = 1.0
var _max_missile_rays_var: int = MAX_MISSILE_RAYS
var _missile_dmg_mult: float = 1.0
var _gun_side: int = 0
var _primary_shot_count: int = 0
var _mega_active_prev: bool = false
var _mega_power: float = 0.0
var _mega_fire_elapsed: float = 0.0
var _mega_beam_elapsed: float = 0.0
var _scorch_timer: float = 0.0
var _active_scorches: Array[Node3D] = []
var _lock_acquire_timer: float = 0.0
var _missile_charge_time: float = 0.0
var _single_ray_side: int = 1

var _evade_timer: float = 0.0
var _evade_dir: float = 1.0
var _evade_cooldown: float = 0.0
var _spin_hold_active: bool = false
var _spin_active_prev: bool = false
var _spin_roll_angle: float = 0.0
var _spin_speed: float = 0.0
var _spin_dir: float = 1.0
var _spin_time: float = 0.0
var _spin_ram_intensity: float = 0.0
var _boss_ram_cooldowns: Dictionary = {}
var _last_tap_dir: int = 0
var _last_tap_time: float = -1.0

var _collision_grace: float = 0.0
var _damage_regen_delay: float = 0.0
var _shake_trauma: float = 0.0
var _cam_basis: Basis = Basis.IDENTITY
var _cam_yaw: float = 0.0
var _cam_pitch: float = 0.0
var _cam_offset_smooth: Vector3 = Vector3(0.0, 3.8, 16.0)
var _lock_cam_blend: float = 0.0
var _lock_cam_hold_timer: float = 0.0
var _lock_cam_hold_targets: Array[Node3D] = []

# 3D Wind-Slip Speed Streaks
var _streaks_mm: MultiMesh
var _streaks_mmi: MultiMeshInstance3D
var _streak_offsets: Array[Vector3] = []
var _streak_speeds: PackedFloat32Array = PackedFloat32Array()
const STREAK_COUNT: int = 18

func _ready() -> void:
	collision_layer = GameConstants.LAYER_PLAYER
	collision_mask = GameConstants.LAYER_WORLD | GameConstants.LAYER_ENEMY
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 4.2
	col.shape = sphere
	add_child(col)

	visual = JetVisual.new()
	add_child(visual)
	visual.setup(false, 0)

	mega_beam = MegaBeam.new()
	visual.nose_muzzle.add_child(mega_beam)

	_setup_camera()
	_setup_speed_streaks()

func configure(vfx_root: Node3D, map_gen: MapGenerator = null) -> void:
	_vfx_root = vfx_root
	_map_gen = map_gen

func set_player_variant(variant: int) -> void:
	var next_v: int = clampi(variant, 0, 3)
	match next_v:
		0:
			# Cheetah D2 — Equilibrado
			max_hp = 100.0
			max_mega_energy = 100.0
			max_spin_energy = 100.0
			_speed_mult = 1.0
			_turn_mult = 1.0
			_missile_charge_max = MAX_MISSILE_CHARGE_TIME
			_mega_dps_mult = 1.0
			_primary_cooldown_val = PRIMARY_COOLDOWN
			_primary_dmg_mult = 1.0
			_max_missile_rays_var = 24
			_missile_dmg_mult = 1.0
		1:
			# Prota II — Asalto Pesado (cañones lentos de alto calibre + misiles pesados + mega potente)
			max_hp = 140.0
			max_mega_energy = 125.0
			max_spin_energy = 100.0
			_speed_mult = 0.96
			_turn_mult = 0.95
			_missile_charge_max = MAX_MISSILE_CHARGE_TIME
			_mega_dps_mult = 1.25
			_primary_cooldown_val = 0.145
			_primary_dmg_mult = 1.35
			_max_missile_rays_var = 12
			_missile_dmg_mult = 1.35
		2:
			# Prota III — Interceptor Veloz (gatling ultrarrápida + agilidad extrema)
			max_hp = 95.0
			max_mega_energy = 100.0
			max_spin_energy = 110.0
			_speed_mult = 1.18
			_turn_mult = 1.20
			_missile_charge_max = 0.72
			_mega_dps_mult = 1.0
			_primary_cooldown_val = 0.068
			_primary_dmg_mult = 0.78
			_max_missile_rays_var = 10
			_missile_dmg_mult = 1.0
		3:
			# Prota IV — Especialista Misilero (micro-misil en cañón + salva radial de 32 rayos)
			max_hp = 105.0
			max_mega_energy = 105.0
			max_spin_energy = 125.0
			_speed_mult = 1.04
			_turn_mult = 1.05
			_missile_charge_max = 0.52
			_mega_dps_mult = 1.0
			_primary_cooldown_val = 0.105
			_primary_dmg_mult = 1.0
			_max_missile_rays_var = 32
			_missile_dmg_mult = 1.12

	hp = max_hp
	mega_energy = max_mega_energy
	spin_energy = max_spin_energy

	if player_variant == next_v and visual != null:
		return
	player_variant = next_v

	var old_mega_parent: Node = mega_beam.get_parent() if mega_beam != null else null
	if mega_beam != null and old_mega_parent != null:
		old_mega_parent.remove_child(mega_beam)
	if visual != null:
		visual.queue_free()
	visual = JetVisual.new()
	add_child(visual)
	visual.setup(false, player_variant)
	visual.set_afterburner_light_enabled(Main.current_quality != 0)
	if mega_beam != null and visual.nose_muzzle != null:
		visual.nose_muzzle.add_child(mega_beam)

func _apply_orientation() -> void:
	global_basis = (Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)).orthonormalized()

func _set_orientation_from_dir(dir: Vector3) -> void:
	var d: Vector3 = dir.normalized()
	if d.length_squared() < 0.0001:
		return
	_yaw = atan2(-d.x, -d.z)
	_pitch = clampf(asin(clampf(d.y, -0.94, 0.94)), -MAX_PITCH, MAX_PITCH)
	_apply_orientation()

func reset_jet() -> void:
	dead = false
	hp = max_hp
	mega_energy = max_mega_energy
	spin_energy = max_spin_energy
	current_speed = SPEED_CRUISE
	velocity = Vector3(0.0, 0.0, -SPEED_CRUISE)
	global_position = Vector3(0.0, 145.0, 0.0)
	_yaw = 0.0
	_pitch = 0.0
	_apply_orientation()
	_move_dir = Vector3.FORWARD
	_cam_yaw = 0.0
	_cam_pitch = 0.0
	_cam_basis = global_basis
	_cam_offset_smooth = Vector3(0.0, 3.8, 16.0)
	_yaw_vel = 0.0
	_pitch_vel = 0.0
	_visual_bank = 0.0
	_visual_pitch = 0.0
	_visual_yaw = 0.0
	_visual_pos = Vector3.ZERO
	_anim_time = 0.0
	_recoil_z = 0.0
	_recoil_roll = 0.0
	_recoil_pitch = 0.0
	_hit_jolt_roll = 0.0
	_hit_jolt_pitch = 0.0
	_was_boosting = false
	_mouse_delta = Vector2.ZERO
	_evade_timer = 0.0
	_evade_cooldown = 0.0
	_spin_hold_active = false
	_spin_active_prev = false
	_spin_roll_angle = 0.0
	_spin_speed = 0.0
	_spin_dir = 1.0
	_spin_time = 0.0
	_spin_ram_intensity = 0.0
	_boss_ram_cooldowns.clear()
	is_spin_projectile = false
	_collision_grace = 0.0
	_damage_regen_delay = 0.0
	_shake_trauma = 0.0
	_scorch_timer = 0.0
	_primary_shot_count = 0
	_active_scorches.clear()
	is_mega_firing = false
	_mega_active_prev = false
	_mega_power = 0.0
	_mega_fire_elapsed = 0.0
	_mega_beam_elapsed = 0.0
	is_locking_missiles = false
	locked_targets.clear()
	charged_ray_count = 0
	_missile_charge_time = 0.0
	_lock_cam_blend = 0.0
	_lock_cam_hold_timer = 0.0
	_lock_cam_hold_targets.clear()
	missile_cooldown_timer = 0.0
	_lock_acquire_timer = 0.0
	is_taking_off = false
	takeoff_phase = TakeoffPhase.NONE
	_takeoff_clock_running = false
	takeoff_charge = 0.0
	takeoff_speed_ratio = 0.0
	takeoff_pull_ready = false
	takeoff_perfect = false
	takeoff_perfect_boost = 0.0
	_takeoff_interacted = false
	_takeoff_pull_mouse_accum = 0.0
	if mega_beam:
		mega_beam.set_beam_state(false, 100.0, false, 0.1, 0.0)
	AudioManager.update_player_mega_beam(0.0)
	AudioManager.update_player_spin(false)
	AudioManager.update_player_flight(0, false)
	if visual:
		visual.position = Vector3.ZERO
		visual.rotation = Vector3.ZERO
		visual.clear_trails()
	if camera_rig:
		camera_rig.global_position = global_position + _cam_offset_smooth
		camera_rig.look_at(global_position + Vector3(0.0, 1.4, -55.0), Vector3.UP)
	if camera:
		camera.fov = 82.0
		camera.far = 9500.0

func _setup_camera() -> void:
	camera_rig = Node3D.new()
	camera_rig.name = "CameraRig"
	camera_rig.top_level = true
	add_child(camera_rig)

	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.fov = 82.0
	camera.near = 0.5
	camera.far = 9500.0
	camera.current = true
	camera_rig.add_child(camera)

func _setup_speed_streaks() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.032, 0.032, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(0.78, 0.94, 1.0, 0.10)

	_streaks_mm = MultiMesh.new()
	_streaks_mm.transform_format = MultiMesh.TRANSFORM_3D
	_streaks_mm.mesh = box
	_streaks_mm.instance_count = STREAK_COUNT

	_streaks_mmi = MultiMeshInstance3D.new()
	_streaks_mmi.name = "SpeedStreaks3D"
	_streaks_mmi.multimesh = _streaks_mm
	_streaks_mmi.material_override = mat
	_streaks_mmi.top_level = true
	_streaks_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_streaks_mmi)

	_streak_speeds.resize(STREAK_COUNT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	for i in range(STREAK_COUNT):
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(18.0, 44.0)
		var z_off: float = rng.randf_range(-140.0, 22.0)
		_streak_offsets.append(Vector3(cos(ang) * rad, sin(ang) * rad, z_off))
		_streak_speeds[i] = rng.randf_range(0.85, 1.35)

func _unhandled_input(event: InputEvent) -> void:
	if (not controls_enabled and not is_taking_off) or dead:
		return
	if event is InputEventMouseMotion:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			var mm := event as InputEventMouseMotion
			_mouse_delta += mm.relative
		return
	elif is_taking_off:
		return
	elif event.is_action_pressed(&"toggle_invert"):
		invert_y = not invert_y
	elif event.is_action_pressed(&"roll_left"):
		_check_double_tap_evade(-1)
	elif event.is_action_pressed(&"roll_right"):
		_check_double_tap_evade(1)

# Guards against "stuck" actions (missed key-up events with Shift/Space combos,
# Windows Sticky Keys, or focus loss): the action only counts if a bound key is
# physically held right now.
func _key_held(action: StringName, keys: Array[Key]) -> bool:
	if not Input.is_action_pressed(action):
		return false
	for k in keys:
		if Input.is_physical_key_pressed(k):
			return true
	Input.action_release(action)
	return false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		for a in [&"boost", &"brake", &"evade", &"homing_missiles", &"fire_primary", &"fire_mega"]:
			Input.action_release(a)

func _check_double_tap_evade(dir: int) -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	if _last_tap_dir == dir and (now - _last_tap_time) < 0.26:
		_trigger_evade(float(dir))
		_last_tap_dir = 0
	else:
		_last_tap_dir = dir
		_last_tap_time = now

func _trigger_evade(dir: float) -> void:
	if _evade_timer > 0.0 or _evade_cooldown > 0.0:
		return
	_evade_timer = 0.40
	_evade_cooldown = 0.85
	_evade_dir = dir if absf(dir) > 0.1 else 1.0
	add_shake(0.28)

func is_evading() -> bool:
	return _evade_timer > 0.0

func add_shake(amount: float) -> void:
	_shake_trauma = clampf(_shake_trauma + amount, 0.0, 1.0)

func apply_damage(amount: float, _from_pos: Vector3 = Vector3.ZERO) -> void:
	if dead or not controls_enabled or is_taking_off or _evade_timer > 0.0 or is_spin_projectile:
		return
	hp = maxf(0.0, hp - amount)
	_damage_regen_delay = 4.2
	_hit_jolt_roll = randf_range(-0.34, 0.34)
	_hit_jolt_pitch = randf_range(-0.14, 0.18)
	add_shake(0.45)
	player_damaged.emit(amount)
	if hp <= 0.0:
		dead = true
		_spin_hold_active = false
		_spin_active_prev = false
		_spin_speed = 0.0
		_spin_ram_intensity = 0.0
		is_spin_projectile = false
		is_mega_firing = false
		_mega_active_prev = false
		_mega_power = 0.0
		_mega_fire_elapsed = 0.0
		_mega_beam_elapsed = 0.0
		is_locking_missiles = false
		locked_targets.clear()
		charged_ray_count = 0
		_missile_charge_time = 0.0
		_lock_cam_hold_timer = 0.0
		_lock_cam_hold_targets.clear()
		if mega_beam:
			mega_beam.set_beam_state(false, 100.0, false, 0.05, 0.0)
		AudioManager.update_player_mega_beam(0.0)
		AudioManager.update_player_spin(false)
		AudioManager.update_player_flight(0, false)
		if _vfx_root:
			var exp_vfx := ExplosionVFX.new()
			_vfx_root.add_child(exp_vfx)
			exp_vfx.setup(global_position, true)
		player_died.emit()

func _physics_process(delta: float) -> void:
	if dead:
		return

	_anim_time += delta
	if is_taking_off:
		_process_takeoff(delta)
		return
	if not controls_enabled:
		# Gentle showcase cruise before takeoff
		if visual:
			visual.position = Vector3(sin(_anim_time * 0.75) * 0.45, sin(_anim_time * 1.4) * 0.28, 0.0)
			visual.rotation = Vector3(sin(_anim_time * 1.1) * 0.04, 0.0, sin(_anim_time * 0.75) * 0.14)
		_update_camera(delta)
		visual.update_effects(delta, 0.35, false, 0.25)
		_update_speed_streaks(delta)
		AudioManager.update_player_flight(0, false)
		return

	_update_timers(delta)
	_process_flight(delta)
	_process_weapons(delta)
	_update_camera(delta)
	_update_speed_streaks(delta)
	var g_load: float = clampf((absf(_yaw_vel) + absf(_pitch_vel)) * 0.34 + (0.85 if _spin_hold_active else (0.75 if _evade_timer > 0.0 else 0.0)), 0.0, 1.5)
	var eff_spin_vis: float = maxf(_spin_ram_intensity, clampf(takeoff_perfect_boost / 2.6, 0.0, 1.0) * 0.45)
	visual.update_effects(delta, speed_ratio, is_boosting or takeoff_perfect_boost > 0.0, g_load, eff_spin_vis, _spin_dir)

func prepare_for_takeoff() -> void:
	reset_jet()
	var c_orig: Vector3 = MapGenerator.CARRIER_START_POS
	global_position = Vector3(c_orig.x, c_orig.y - 3.1, c_orig.z - 18.0)
	_yaw = 0.0
	_pitch = 0.0
	_apply_orientation()
	current_speed = 0.0
	velocity = Vector3.ZERO
	speed_ratio = 0.0
	controls_enabled = false
	is_taking_off = true
	takeoff_phase = TakeoffPhase.IGNITION
	_takeoff_clock_running = false
	_takeoff_timer = 0.0
	_takeoff_phase_timer = 0.0
	_takeoff_roll_x = 0.0
	_takeoff_pull_mouse_accum = 0.0
	_takeoff_spark_accum = 0.0
	_takeoff_cam_pos = global_position + Vector3(14.5, 3.0, -11.5)
	_takeoff_cam_look = global_position + Vector3(0.0, 1.2, -2.0)
	if camera_rig != null:
		camera_rig.global_position = _takeoff_cam_pos
		camera_rig.look_at(_takeoff_cam_look, Vector3.UP)
	if camera != null:
		camera.fov = 66.0
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	if visual != null:
		visual.clear_trails()
		visual.position = Vector3.ZERO
		visual.rotation = Vector3.ZERO
	if MapGenerator.active_instance != null:
		MapGenerator.active_instance.set_launch_pad_intensity(0.65)

func begin_takeoff_sequence() -> void:
	if not is_taking_off:
		prepare_for_takeoff()
	_takeoff_clock_running = true
	_takeoff_timer = 0.0
	_takeoff_phase_timer = 0.0
	AudioManager.play_ui_start()
	AudioManager.update_player_flight(1, true)
	takeoff_started.emit()

func _process_takeoff(delta: float) -> void:
	var boost_in: bool = _key_held(&"boost", [KEY_W, KEY_SHIFT]) or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_action_pressed(&"fire_primary") or Input.is_action_pressed(&"evade")
	var pull_key: bool = Input.is_action_pressed(&"evade") or Input.is_action_pressed(&"pitch_up") or Input.is_action_pressed(&"brake") or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_UP)
	var m_delta: Vector2 = _mouse_delta
	_mouse_delta = Vector2.ZERO
	if absf(m_delta.y) > 0.5:
		_takeoff_pull_mouse_accum += absf(m_delta.y)

	if not _takeoff_clock_running:
		if camera_rig != null:
			camera_rig.global_position = _takeoff_cam_pos
			camera_rig.look_at(_takeoff_cam_look, Vector3.UP)
		if visual != null:
			visual.update_effects(delta, 0.15, false, 0.0)
		return

	_takeoff_timer += delta
	_takeoff_phase_timer += delta

	if takeoff_phase == TakeoffPhase.IGNITION:
		if boost_in:
			_takeoff_interacted = true
			takeoff_charge = minf(1.0, takeoff_charge + 1.25 * delta)
		elif _takeoff_phase_timer > 0.28:
			takeoff_charge = minf(1.0, takeoff_charge + 0.55 * delta)

		if takeoff_charge > 0.55:
			AudioManager.update_player_flight(0, true)

		if visual != null:
			var vib: float = 0.04 * takeoff_charge
			visual.position = Vector3(sin(_anim_time * 58.0), cos(_anim_time * 72.0), 0.0) * vib
			visual.rotation = Vector3(-0.045 * takeoff_charge, 0.0, sin(_anim_time * 36.0) * vib * 0.4)
			visual.update_effects(delta, 0.15 + 0.75 * takeoff_charge, takeoff_charge > 0.65, 0.25 * takeoff_charge, 0.18 * takeoff_charge, 1.0)
			_takeoff_spark_accum += delta
			if _takeoff_spark_accum >= 0.04 and visual.exhaust_point != null:
				_takeoff_spark_accum = 0.0
				DebrisSystem.spawn_spark(
					visual.exhaust_point.global_position,
					Vector3(randf_range(-18.0, 18.0), randf_range(4.0, 24.0), randf_range(55.0, 115.0)),
					Vector3(0.55, 0.55, 0.85),
					0.35
				)

		if MapGenerator.active_instance != null:
			MapGenerator.active_instance.set_launch_pad_intensity(0.65 + takeoff_charge * 1.15)

		var orbit_t: float = smoothstep(0.0, 1.0, clampf(_takeoff_phase_timer / 1.25, 0.0, 1.0))
		var orbit_ang: float = lerpf(deg_to_rad(142.0), deg_to_rad(28.0), orbit_t) + clampf(m_delta.x * 0.002, -0.15, 0.15)
		var orbit_r: float = lerpf(18.5, 16.5, orbit_t)
		var desired_cam: Vector3 = global_position + Vector3(sin(orbit_ang) * orbit_r, lerpf(3.0, 2.5, orbit_t), cos(orbit_ang) * orbit_r)
		var desired_look: Vector3 = global_position + Vector3(0.0, 1.2, lerpf(-2.0, -18.0, orbit_t))
		_takeoff_cam_pos = _takeoff_cam_pos.lerp(desired_cam, 1.0 - exp(-9.0 * delta))
		_takeoff_cam_look = _takeoff_cam_look.lerp(desired_look, 1.0 - exp(-10.0 * delta))
		if camera_rig != null:
			camera_rig.global_position = _takeoff_cam_pos
			camera_rig.look_at(_takeoff_cam_look, Vector3.UP)
		if camera != null:
			camera.fov = lerpf(66.0, 72.0, orbit_t)
			_shake_trauma = maxf(0.0, _shake_trauma - 2.4 * delta)
			add_shake(0.08 * takeoff_charge * delta * 8.0)
			var s_ig: float = _shake_trauma * _shake_trauma
			camera.h_offset = randf_range(-0.6, 0.6) * s_ig
			camera.v_offset = randf_range(-0.4, 0.4) * s_ig

		if _takeoff_phase_timer >= 1.35 or (_takeoff_phase_timer >= 0.65 and takeoff_charge >= 0.88):
			takeoff_phase = TakeoffPhase.ROLL
			_takeoff_phase_timer = 0.0
			_takeoff_pull_mouse_accum = 0.0
			current_speed = 65.0
			_recoil_z = -1.2
			add_shake(0.45)
			AudioManager.update_player_flight(2, true)
			if visual != null and visual.exhaust_point != null:
				for _sp in range(10):
					DebrisSystem.spawn_spark(
						visual.exhaust_point.global_position,
						Vector3(randf_range(-32.0, 32.0), randf_range(6.0, 34.0), randf_range(65.0, 135.0)),
						Vector3(0.65, 0.65, 1.0),
						0.42
					)

	elif takeoff_phase == TakeoffPhase.ROLL:
		if boost_in:
			_takeoff_interacted = true
			takeoff_charge = minf(1.0, takeoff_charge + 0.9 * delta)
		var accel: float = 255.0 if boost_in else 178.0
		current_speed = minf(395.0, current_speed + accel * delta)
		takeoff_speed_ratio = clampf(current_speed / 340.0, 0.0, 1.0)
		speed_ratio = clampf(current_speed / SPEED_BOOST, 0.0, 1.15)

		var steer_x: float = Input.get_axis(&"roll_left", &"roll_right") * 16.0 + clampf(m_delta.x * 0.40, -16.0, 16.0)
		_takeoff_roll_x = clampf(_takeoff_roll_x + steer_x * delta, -7.0, 7.0)
		var c_orig: Vector3 = MapGenerator.CARRIER_START_POS
		var deck_plane_y: float = c_orig.y - 3.1
		global_position = Vector3(lerpf(global_position.x, c_orig.x + _takeoff_roll_x, 1.0 - exp(-6.0 * delta)), deck_plane_y, global_position.z - current_speed * delta)
		velocity = Vector3(0.0, 0.0, -current_speed)

		if MapGenerator.active_instance != null:
			MapGenerator.active_instance.set_launch_pad_intensity(1.25 + takeoff_speed_ratio * 0.75)

		if visual != null:
			_recoil_z = lerpf(_recoil_z, 0.0, 1.0 - exp(-10.0 * delta))
			var vib_r: float = 0.06 * takeoff_speed_ratio
			visual.position = Vector3(sin(_anim_time * 66.0) * vib_r, cos(_anim_time * 80.0) * vib_r * 0.7, _recoil_z)
			visual.rotation = Vector3(lerpf(-0.02, 0.05, takeoff_speed_ratio), 0.0, clampf(-steer_x * 0.012, -0.18, 0.18))
			visual.update_effects(delta, speed_ratio, true, 0.45 + takeoff_speed_ratio * 0.5, 0.32 * takeoff_speed_ratio if boost_in else 0.0, 1.0)
			_takeoff_spark_accum += delta
			if _takeoff_spark_accum >= 0.035 and visual.exhaust_point != null:
				_takeoff_spark_accum = 0.0
				DebrisSystem.spawn_spark(
					visual.exhaust_point.global_position,
					Vector3(randf_range(-14.0, 14.0), randf_range(3.0, 18.0), randf_range(40.0, 95.0)),
					Vector3(0.50, 0.50, 0.80),
					0.30
				)

		_update_speed_streaks(delta)

		var desired_cam: Vector3 = global_position + Vector3(sin(_takeoff_phase_timer * 2.5) * 1.1, 2.35, 14.5 + takeoff_speed_ratio * 3.8)
		var desired_look: Vector3 = global_position + Vector3(0.0, 2.0, -90.0)
		_takeoff_cam_pos = _takeoff_cam_pos.lerp(desired_cam, 1.0 - exp(-11.0 * delta))
		_takeoff_cam_look = _takeoff_cam_look.lerp(desired_look, 1.0 - exp(-12.0 * delta))
		if camera_rig != null:
			camera_rig.global_position = _takeoff_cam_pos
			camera_rig.look_at(_takeoff_cam_look, Vector3.UP)
		if camera != null:
			camera.fov = lerpf(camera.fov, lerpf(72.0, 94.0, takeoff_speed_ratio), 1.0 - exp(-8.0 * delta))
			_shake_trauma = maxf(0.0, _shake_trauma - 2.4 * delta)
			add_shake(0.10 * takeoff_speed_ratio * delta * 8.0)
			var s_rl: float = _shake_trauma * _shake_trauma
			camera.h_offset = randf_range(-0.75, 0.75) * s_rl
			camera.v_offset = randf_range(-0.55, 0.55) * s_rl

		var c_z0: float = MapGenerator.CARRIER_START_POS.z
		if current_speed >= 135.0 or global_position.z <= c_z0 - 42.0:
			takeoff_pull_ready = true

		var manual_pull: bool = takeoff_pull_ready and (pull_key or _takeoff_pull_mouse_accum >= 22.0)
		if manual_pull or global_position.z <= c_z0 - 71.0 or _takeoff_phase_timer >= 1.15:
			takeoff_perfect = manual_pull or (_takeoff_interacted and takeoff_charge >= 0.75)
			_trigger_takeoff_liftoff()

	elif takeoff_phase == TakeoffPhase.CLIMB:
		var climb_u: float = clampf(_takeoff_phase_timer / 1.45, 0.0, 1.0)
		var target_climb_pitch: float = lerpf(0.36, 0.02, smoothstep(0.45, 1.0, climb_u))
		_pitch = lerpf(_pitch, target_climb_pitch, 1.0 - exp(-6.5 * delta))

		var steer_blend: float = smoothstep(0.15, 0.95, climb_u)
		var k_turn: float = Input.get_axis(&"roll_right", &"roll_left") * 1.9
		var m_yaw: float = -m_delta.x * 0.22
		var target_yaw_vel: float = clampf((m_yaw + k_turn) * steer_blend, -2.5, 2.5)
		_yaw_vel = lerpf(_yaw_vel, target_yaw_vel, 1.0 - exp(-10.0 * delta))
		_yaw += _yaw_vel * delta
		_apply_orientation()

		_move_dir = -global_transform.basis.z
		current_speed = lerpf(current_speed, SPEED_BOOST * 0.92 if takeoff_perfect else SPEED_CRUISE * 1.25, 1.0 - exp(-3.2 * delta))
		takeoff_speed_ratio = clampf(current_speed / SPEED_BOOST, 0.0, 1.0)
		speed_ratio = takeoff_speed_ratio
		global_position += _move_dir * current_speed * delta
		velocity = _move_dir * current_speed

		var hero_roll: float = 0.0
		var mach_sp: float = 0.0
		if takeoff_perfect:
			hero_roll = TAU * smoothstep(0.25, 0.85, climb_u)
			mach_sp = lerpf(0.82, 0.25, climb_u)
		_visual_bank = lerpf(_visual_bank, clampf(_yaw_vel * 0.50, -0.95, 0.95), 1.0 - exp(-9.0 * delta))

		if visual != null:
			visual.position = visual.position.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
			visual.rotation = Vector3(0.04 * (1.0 - climb_u), 0.0, _visual_bank + hero_roll)
			visual.update_effects(delta, speed_ratio, true, 0.75 * (1.0 - climb_u * 0.5), mach_sp, 1.0)

		_update_speed_streaks(delta)

		_cam_yaw = lerp_angle(_cam_yaw, _yaw, 1.0 - exp(-6.5 * delta))
		_cam_pitch = lerpf(_cam_pitch, _pitch, 1.0 - exp(-6.5 * delta))
		_cam_basis = (Basis(Vector3.UP, _cam_yaw) * Basis(Vector3.RIGHT, _cam_pitch)).orthonormalized()
		var std_offset: Vector3 = _cam_basis.z * 16.0 + Vector3.UP * 3.8
		var low_offset: Vector3 = _cam_basis.z * 15.0 + Vector3.UP * -1.2
		var cam_blend: float = smoothstep(0.10, 0.92, climb_u)
		var target_offset: Vector3 = low_offset.lerp(std_offset, cam_blend)
		_cam_offset_smooth = _cam_offset_smooth.lerp(target_offset, 1.0 - exp(-10.0 * delta))
		if camera_rig != null:
			camera_rig.global_position = global_position + _cam_offset_smooth
			camera_rig.global_position.y = maxf(camera_rig.global_position.y, 4.0)
			var look_tgt: Vector3 = global_position + (-_cam_basis.z) * 55.0 + Vector3.UP * lerpf(2.2, 1.4, cam_blend)
			camera_rig.look_at(look_tgt, Vector3.UP)
		if camera != null:
			camera.fov = lerpf(camera.fov, 86.0 if takeoff_perfect else 80.0, 1.0 - exp(-5.0 * delta))
			_shake_trauma = maxf(0.0, _shake_trauma - 2.4 * delta)
			var s_cl: float = _shake_trauma * _shake_trauma
			camera.h_offset = randf_range(-0.6, 0.6) * s_cl
			camera.v_offset = randf_range(-0.4, 0.4) * s_cl

		if climb_u >= 1.0:
			_finish_takeoff()

func _trigger_takeoff_liftoff() -> void:
	takeoff_phase = TakeoffPhase.CLIMB
	_takeoff_phase_timer = 0.0
	takeoff_pull_ready = false
	current_speed = maxf(current_speed, 385.0 if takeoff_perfect else 305.0)
	add_shake(0.58 if takeoff_perfect else 0.36)
	if _vfx_root != null:
		var blast := ExplosionVFX.new()
		_vfx_root.add_child(blast)
		blast.setup_impact_blast(global_position + Vector3(0.0, -1.0, 6.0), 1.35 if takeoff_perfect else 0.9)
		for i in range(16):
			var ang: float = float(i) * (TAU / 16.0)
			var dir := Vector3(cos(ang), randf_range(0.08, 0.45), sin(ang)).normalized()
			DebrisSystem.spawn_spark(global_position + Vector3(0.0, -0.5, 4.0), dir * randf_range(65.0, 130.0), Vector3(0.7, 0.7, 1.1), 0.45)
	if MapGenerator.active_instance != null:
		MapGenerator.active_instance.start_carrier_departure()
	takeoff_liftoff.emit(takeoff_perfect, global_position)

func _finish_takeoff() -> void:
	is_taking_off = false
	takeoff_phase = TakeoffPhase.COMPLETE
	controls_enabled = true
	_mouse_delta = Vector2.ZERO
	if takeoff_perfect:
		takeoff_perfect_boost = 2.6
		mega_energy = max_mega_energy
		spin_energy = max_spin_energy
	if MapGenerator.active_instance != null:
		MapGenerator.active_instance.set_launch_pad_intensity(0.25)
	AudioManager.update_player_flight(2 if takeoff_perfect else 0, true)
	takeoff_completed.emit(takeoff_perfect)

func _update_timers(delta: float) -> void:
	if _primary_timer > 0.0:
		_primary_timer -= delta
	if _scorch_timer > 0.0:
		_scorch_timer -= delta
	if missile_cooldown_timer > 0.0:
		missile_cooldown_timer = maxf(0.0, missile_cooldown_timer - delta)
	if _collision_grace > 0.0:
		_collision_grace -= delta
	if _evade_cooldown > 0.0:
		_evade_cooldown -= delta
	if _evade_timer > 0.0:
		_evade_timer = maxf(0.0, _evade_timer - delta)
	if _damage_regen_delay > 0.0:
		_damage_regen_delay -= delta
	elif hp < max_hp:
		hp = minf(max_hp, hp + 12.0 * delta)
	if takeoff_perfect_boost > 0.0:
		takeoff_perfect_boost = maxf(0.0, takeoff_perfect_boost - delta)

func _update_spin_drive(delta: float, want_spin: bool) -> void:
	if want_spin and ((_spin_active_prev and spin_energy > 0.0) or (not _spin_active_prev and spin_energy >= 12.0)):
		var roll_axis: float = Input.get_axis(&"roll_right", &"roll_left")
		if roll_axis != 0.0:
			_spin_dir = signf(roll_axis)
		if not _spin_hold_active:
			_spin_hold_active = true
			_spin_time = _spin_ram_intensity * 1.6
			if _evade_cooldown <= 0.0:
				_evade_timer = 0.36
				_evade_cooldown = 0.65
				add_shake(0.28)
		spin_energy = maxf(0.0, spin_energy - 10.0 * delta)
		_spin_time += delta
		var spin_in: float = smoothstep(0.0, 1.8, _spin_time)
		var spin_out: float = smoothstep(0.0, 18.0, spin_energy)
		var target_climax: float = clampf(lerpf(0.14, 1.0, spin_in) * spin_out, 0.0, 1.0)
		_spin_ram_intensity = lerpf(_spin_ram_intensity, target_climax, 1.0 - exp(-4.2 * delta))
		if spin_energy <= 0.01:
			_spin_hold_active = false
	else:
		_spin_hold_active = false
		_spin_time = 0.0
		spin_energy = minf(max_spin_energy, spin_energy + 23.4 * delta)
		if _evade_timer > 0.0:
			_spin_ram_intensity = lerpf(_spin_ram_intensity, 0.45, 1.0 - exp(-5.0 * delta))
		else:
			_spin_ram_intensity = move_toward(_spin_ram_intensity, 0.0, delta / 1.45)

	_spin_active_prev = _spin_hold_active
	_spin_speed = lerpf(0.0, TAU * 4.18, _spin_ram_intensity)
	if _spin_ram_intensity > 0.06 or _spin_hold_active:
		_spin_roll_angle += _spin_dir * _spin_speed * delta
	else:
		_spin_roll_angle = wrapf(_spin_roll_angle, -PI, PI)
		_spin_roll_angle = lerpf(_spin_roll_angle, 0.0, 1.0 - exp(-8.0 * delta))
	if _spin_hold_active:
		add_shake((0.02 + 0.07 * _spin_ram_intensity) * delta * 10.0)
	is_spin_projectile = _spin_ram_intensity > 0.12 or _evade_timer > 0.0
	AudioManager.update_player_spin(is_spin_projectile)

func _process_flight(delta: float) -> void:
	# Continuous 10s spin with symmetric gradual ramp-up and ramp-down (Space/C)
	_update_spin_drive(delta, _key_held(&"evade", [KEY_SPACE, KEY_C]))

	# Speed control
	var want_boost: bool = _key_held(&"boost", [KEY_W, KEY_SHIFT]) or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_SHIFT)
	var want_brake: bool = _key_held(&"brake", [KEY_S]) or Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_S)
	is_boosting = want_boost and not want_brake
	var target_speed: float = SPEED_CRUISE
	if is_spin_projectile:
		target_speed = lerpf(SPEED_CRUISE, SPEED_SPIN_PROJECTILE + (33.0 if is_boosting else 0.0), _spin_ram_intensity)
	elif is_boosting:
		target_speed = SPEED_BOOST
	elif want_brake:
		target_speed = SPEED_MIN
	if takeoff_perfect_boost > 0.0 and not want_brake:
		target_speed += 55.0
	target_speed *= _speed_mult

	var accel_rate: float = 6.38 if is_spin_projectile else (5.72 if target_speed > current_speed else 4.4)
	current_speed = lerpf(current_speed, target_speed, 1.0 - exp(-accel_rate * delta))
	speed_ratio = clampf((current_speed - SPEED_MIN) / (SPEED_BOOST - SPEED_MIN), 0.0, 1.45)

	var flight_state: int = 0
	if is_boosting or is_spin_projectile:
		flight_state = 2
	elif want_brake:
		flight_state = 1
	AudioManager.update_player_flight(flight_state, controls_enabled and not dead)

	# Steering inputs (mouse + keyboard)
	var m_yaw: float = -_mouse_delta.x * 0.264
	var m_pitch: float = (-_mouse_delta.y if not invert_y else _mouse_delta.y) * 0.242
	_mouse_delta = Vector2.ZERO

	var k_yaw: float = Input.get_axis(&"yaw_right", &"yaw_left") * 2.145
	var k_pitch: float = Input.get_axis(&"pitch_down", &"pitch_up") * 1.925
	if invert_y:
		k_pitch = -k_pitch
	var k_turn: float = Input.get_axis(&"roll_right", &"roll_left") * 2.585

	var agility: float = (1.45 if want_brake else 1.0) * _turn_mult
	var target_yaw: float = clampf((m_yaw + k_yaw + k_turn) * agility, -3.74 * _turn_mult, 3.74 * _turn_mult)
	var target_pitch: float = clampf((m_pitch + k_pitch) * agility, -2.86 * _turn_mult, 2.86 * _turn_mult)

	var resp: float = 1.0 - exp(-15.4 * delta)
	_yaw_vel = lerpf(_yaw_vel, target_yaw, resp)
	_pitch_vel = lerpf(_pitch_vel, target_pitch, resp)

	_yaw += _yaw_vel * delta
	_pitch = clampf(_pitch + _pitch_vel * delta, -MAX_PITCH, MAX_PITCH)
	_apply_orientation()

	var forward_dir: Vector3 = -global_transform.basis.z
	var grip: float = 3.74 if want_brake else lerpf(4.84, 6.82, speed_ratio)
	_move_dir = _move_dir.slerp(forward_dir, 1.0 - exp(-grip * delta)).normalized()

	# Soft arena perimeter turn-back nudge
	var pos_xz := Vector2(global_position.x, global_position.z)
	if pos_xz.length() > GameConstants.ARENA_HARD_RADIUS:
		var to_center := Vector3(-global_position.x, 160.0 - global_position.y, -global_position.z).normalized()
		var blended: Vector3 = forward_dir.slerp(to_center, 1.0 - exp(-2.4 * delta)).normalized()
		_set_orientation_from_dir(blended)
		_move_dir = _move_dir.slerp(blended, 1.0 - exp(-4.5 * delta)).normalized()

	# Expressive aerodynamic banking, G-sway, boost lunge, and corkscrew evade
	if is_boosting and not _was_boosting:
		_recoil_z -= 0.75
		_recoil_pitch -= 0.04
	_was_boosting = is_boosting

	_recoil_z = lerpf(_recoil_z, 0.0, 1.0 - exp(-12.0 * delta))
	_recoil_roll = lerpf(_recoil_roll, 0.0, 1.0 - exp(-14.0 * delta))
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, 1.0 - exp(-12.0 * delta))
	_hit_jolt_roll = lerpf(_hit_jolt_roll, 0.0, 1.0 - exp(-8.5 * delta))
	_hit_jolt_pitch = lerpf(_hit_jolt_pitch, 0.0, 1.0 - exp(-8.5 * delta))

	var beam_damp: float = 0.12 if is_mega_firing else 1.0
	var desired_bank: float = clampf(_yaw_vel * 0.56, -1.26, 1.26) * (0.45 if is_mega_firing else 1.0)
	var desired_yaw_slip: float = clampf(_yaw_vel * 0.075, -0.20, 0.20) * beam_damp
	var brake_flare: float = (0.12 if want_brake else 0.0) * beam_damp
	var lock_poise: float = (0.045 if is_locking_missiles else 0.0) * beam_damp
	var desired_pitch_lead: float = clampf(_pitch_vel * 0.13, -0.28, 0.28) * beam_damp + brake_flare + lock_poise

	_visual_bank = lerpf(_visual_bank, desired_bank, 1.0 - exp(-10.5 * delta))
	_visual_yaw = lerpf(_visual_yaw, desired_yaw_slip, 1.0 - exp(-10.0 * delta))
	_visual_pitch = lerpf(_visual_pitch, desired_pitch_lead, 1.0 - exp(-11.0 * delta))

	var evade_roll: float = 0.0
	var evade_offset: Vector3 = Vector3.ZERO
	if _spin_hold_active or absf(_spin_roll_angle) > 0.002:
		evade_roll = _spin_roll_angle
		if _spin_ram_intensity > 0.05:
			var spin_amp: float = _spin_ram_intensity
			evade_offset = Vector3(
				-_spin_dir * sin(_spin_time * 14.0) * 1.65 * spin_amp,
				cos(_spin_time * 14.0) * 0.85 * spin_amp,
				-0.85 * spin_amp
			)
	elif _evade_timer > 0.0:
		var p: float = 1.0 - (_evade_timer / 0.36)
		var eased_p: float = p * p * (3.0 - 2.0 * p)
		evade_roll = _evade_dir * TAU * eased_p
		evade_offset = Vector3(-_evade_dir * sin(p * PI) * 2.6, sin(p * TAU) * 0.75, -sin(p * PI) * 1.2)

	var thrust_z: float = (-1.10 if is_boosting else (0.80 if want_brake else 0.0)) + (0.65 if is_mega_firing else 0.0)
	var target_pos := Vector3(
		clampf(-_yaw_vel * 0.42, -1.35, 1.35),
		clampf(_pitch_vel * 0.28, -0.75, 0.75),
		thrust_z
	) + Vector3(sin(_anim_time * 1.9) * 0.12, sin(_anim_time * 2.7) * 0.14, 0.0)
	_visual_pos = _visual_pos.lerp(target_pos, 1.0 - exp(-8.0 * delta))

	var buffet_amp: float = (0.012 * speed_ratio) + (0.018 if is_boosting else 0.0) + (0.020 if is_mega_firing else 0.0)
	visual.position = _visual_pos + evade_offset + Vector3(0.0, 0.0, _recoil_z) + Vector3(sin(_anim_time * 62.0), cos(_anim_time * 74.0), 0.0) * (buffet_amp * 2.5)
	visual.rotation = Vector3(
		_visual_pitch + _recoil_pitch + _hit_jolt_pitch + sin(_anim_time * 58.0) * buffet_amp * 0.35,
		_visual_yaw,
		_visual_bank + evade_roll + _recoil_roll + _hit_jolt_roll + cos(_anim_time * 67.0) * buffet_amp * 0.85
	)

	# Move with aerodynamic drift, supersonic projectile obliteration, or bounce
	var prev_pos: Vector3 = global_position
	velocity = _move_dir * current_speed
	var motion: Vector3 = velocity * delta
	for _pass in range(3):
		var col: KinematicCollision3D = move_and_collide(motion)
		if col == null:
			break
		var collider: Object = col.get_collider()
		if is_spin_projectile and _spin_ram_intensity >= 0.25 and _map_gen != null and collider != null and collider.has_meta(&"pillar_index"):
			var p_idx: int = int(collider.get_meta(&"pillar_index"))
			var res: Dictionary = _map_gen.damage_pillar(p_idx, 9999.0, col.get_position())
			if bool(res.get("destroyed", false)):
				add_shake(0.75)
				pillar_destroyed.emit(res["center"], res["size"], res["color"])
			motion = col.get_remainder()
			if motion.length_squared() < 0.0001:
				break
			continue

		if collider != null and collider.has_meta(&"hex_shield"):
			var b_owner: Node = collider.get_meta(&"boss_owner")
			var s_idx: int = int(collider.get_meta(&"shield_idx"))
			if is_instance_valid(b_owner) and b_owner.has_method("damage_hex_shield"):
				b_owner.call("damage_hex_shield", s_idx, lerpf(40.0, 180.0, _spin_ram_intensity) if is_spin_projectile else 0.0, col.get_position())
		elif collider != null and collider.has_meta(&"enemy_owner"):
			var e_owner: Node = collider.get_meta(&"enemy_owner")
			if is_spin_projectile and is_instance_valid(e_owner):
				var e_is_boss: bool = "is_boss" in e_owner and bool(e_owner.get("is_boss"))
				if not e_is_boss and e_owner.has_method("take_damage"):
					var reg_dmg: float = 9999.0 if _spin_ram_intensity >= 0.35 else lerpf(25.0, 120.0, _spin_ram_intensity / 0.35)
					var killed_ram: bool = e_owner.call("take_damage", reg_dmg, false, col.get_position())
					enemy_hit.emit(false)
					if killed_ram:
						_on_enemy_annihilated(e_owner, false, (e_owner as Node3D).global_position)
					heavy_impact_hit.emit(col.get_position(), 0.020)
					add_shake(0.48)
					motion = col.get_remainder()
					if motion.length_squared() < 0.0001:
						break
					continue
				elif e_is_boss and e_owner.has_method("take_damage"):
					var now_ms_b: int = Time.get_ticks_msec()
					var eid_b: int = e_owner.get_instance_id()
					if now_ms_b - int(_boss_ram_cooldowns.get(eid_b, -9999)) >= 550:
						_boss_ram_cooldowns[eid_b] = now_ms_b
						var killed_boss: bool = e_owner.call("take_damage", lerpf(65.0, 340.0, _spin_ram_intensity), false, col.get_position())
						enemy_hit.emit(false)
						if killed_boss:
							_on_enemy_annihilated(e_owner, false, (e_owner as Node3D).global_position)
						heavy_impact_hit.emit(col.get_position(), 0.022)
						add_shake(0.55)

		var normal: Vector3 = col.get_normal()
		global_position += normal * 2.2
		var reflect_dir: Vector3 = _move_dir.bounce(normal).normalized()
		if normal.y > 0.7 and reflect_dir.y < 0.18:
			reflect_dir.y = 0.24
			reflect_dir = reflect_dir.normalized()
		_set_orientation_from_dir(reflect_dir)
		_move_dir = reflect_dir
		if not is_spin_projectile:
			current_speed = maxf(SPEED_MIN, current_speed * 0.78)
			if _collision_grace <= 0.0:
				_collision_grace = 0.65
				var impact_severity: float = clampf(absf(_move_dir.dot(normal)), 0.15, 1.0)
				apply_damage(10.0 + 18.0 * impact_severity, col.get_position())
				add_shake(0.55)
		break

	if is_spin_projectile:
		_process_spin_projectile_ram(prev_pos, global_position)

	if global_position.y > 4000.0:
		global_position.y = 4000.0
	if is_boosting or is_spin_projectile:
		add_shake((0.09 if is_spin_projectile else 0.06) * delta * 10.0)

func _process_spin_projectile_ram(from_pos: Vector3, to_pos: Vector3) -> void:
	var now_ms: int = Time.get_ticks_msec()
	var targets: Array = get_tree().get_nodes_in_group(&"enemies")
	for sb in get_tree().get_nodes_in_group(&"supreme_boss"):
		if not targets.has(sb):
			targets.append(sb)
	for node in targets:
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var enemy := node as Node3D
		var er: float = (float(enemy.get("hit_radius")) if "hit_radius" in enemy else 11.0) + 8.0
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(enemy.global_position, from_pos, to_pos)
		if closest.distance_to(enemy.global_position) <= er:
			var eid: int = enemy.get_instance_id()
			var is_boss: bool = "is_boss" in enemy and bool(enemy.get("is_boss"))
			if is_boss:
				if now_ms - int(_boss_ram_cooldowns.get(eid, -9999)) < 550:
					continue
				_boss_ram_cooldowns[eid] = now_ms
			var ram_dmg: float = lerpf(65.0, 340.0, _spin_ram_intensity) if is_boss else (9999.0 if _spin_ram_intensity >= 0.35 else lerpf(25.0, 120.0, _spin_ram_intensity / 0.35))
			if enemy.has_method("take_damage"):
				var killed: bool = enemy.call("take_damage", ram_dmg, false, closest)
				enemy_hit.emit(false)
				mega_energy = minf(max_mega_energy, mega_energy + 12.0)
				if _vfx_root:
					var blast := ExplosionVFX.new()
					_vfx_root.add_child(blast)
					blast.setup_impact_blast(closest, 1.35)
				if killed:
					_on_enemy_annihilated(enemy, false, enemy.global_position)
				heavy_impact_hit.emit(closest, 0.020)
				add_shake(0.55 if is_boss else 0.48)

	if _map_gen != null:
		var cone_r: float = 10.5
		for i in range(_map_gen.pillars_data.size()):
			var p: Dictionary = _map_gen.pillars_data[i]
			if bool(p.get("destroyed", false)):
				continue
			var c: Vector3 = p["center"]
			var half: Vector3 = (p["size"] as Vector3) * 0.5 + Vector3(cone_r, cone_r, cone_r)
			if absf(to_pos.x - c.x) > half.x + 90.0 or absf(to_pos.z - c.z) > half.z + 90.0:
				continue
			var clamped_c := Vector3(
				clampf(to_pos.x, c.x - half.x, c.x + half.x),
				clampf(to_pos.y, c.y - half.y, c.y + half.y),
				clampf(to_pos.z, c.z - half.z, c.z + half.z)
			)
			var closest: Vector3 = Geometry3D.get_closest_point_to_segment(clamped_c, from_pos, to_pos)
			if absf(closest.x - c.x) <= half.x and absf(closest.y - c.y) <= half.y and absf(closest.z - c.z) <= half.z:
				var p_dmg: float = 9999.0 if _spin_ram_intensity >= 0.25 else lerpf(20.0, 120.0, _spin_ram_intensity / 0.25)
				var res: Dictionary = _map_gen.damage_pillar(i, p_dmg, closest)
				if bool(res.get("destroyed", false)):
					mega_energy = minf(max_mega_energy, mega_energy + 12.0)
					add_shake(0.75)
					pillar_destroyed.emit(res["center"], res["size"], res["color"])

func _update_mega_drive(delta: float, want_mega: bool, apply_beam: bool = true) -> void:
	if want_mega and ((_mega_active_prev and mega_energy > 0.0) or (not _mega_active_prev and mega_energy >= 12.0)):
		if not _mega_active_prev:
			_mega_fire_elapsed = _mega_power * 1.6
		is_mega_firing = true
		mega_energy = maxf(0.0, mega_energy - 10.0 * delta)
		_mega_fire_elapsed += delta
		_mega_beam_elapsed = _mega_fire_elapsed
		var ramp_in: float = smoothstep(0.0, 1.8, _mega_fire_elapsed)
		var ramp_out: float = smoothstep(0.0, 18.0, mega_energy)
		var target_p: float = clampf(lerpf(0.14, 1.0, ramp_in) * ramp_out, 0.0, 1.0)
		_mega_power = lerpf(_mega_power, target_p, 1.0 - exp(-5.0 * delta))
		if mega_energy <= 0.01:
			is_mega_firing = false
	else:
		is_mega_firing = false
		_mega_fire_elapsed = 0.0
		mega_energy = minf(max_mega_energy, mega_energy + 23.4 * delta)
		_mega_power = move_toward(_mega_power, 0.0, delta / 1.45)
		if _mega_power <= 0.02:
			_mega_beam_elapsed = 0.0

	if is_mega_firing and not _mega_active_prev:
		_recoil_z = minf(_recoil_z + 0.55, 0.90)
		add_shake(0.45)
		if _vfx_root and visual != null and visual.nose_muzzle != null:
			var muzzle_sp := ExplosionVFX.new()
			_vfx_root.add_child(muzzle_sp)
			muzzle_sp.setup_spark(visual.nose_muzzle.global_position)
		mega_beam_started.emit()
	_mega_active_prev = is_mega_firing

	if apply_beam:
		var mega_audio_tail: float = smoothstep(0.0, 14.4, mega_energy)
		AudioManager.update_player_mega_beam(_mega_power, is_mega_firing, mega_audio_tail)
		if _mega_power > 0.02:
			_update_mega_beam(delta, _mega_power)
		elif mega_beam:
			mega_beam.set_beam_state(false, 100.0, false, delta, 0.0)

func _process_weapons(delta: float) -> void:
	_update_mega_drive(delta, Input.is_action_pressed(&"fire_mega"), true)

	if Input.is_action_pressed(&"fire_primary") and _primary_timer <= 0.0 and not is_mega_firing:
		_primary_timer = _primary_cooldown_val
		_fire_primary_lance()

	_process_homing_missiles(delta)

func _process_homing_missiles(delta: float) -> void:
	# Prune invalid or out-of-FOV locked targets
	for i in range(locked_targets.size() - 1, -1, -1):
		var tgt: Node3D = locked_targets[i]
		if not is_instance_valid(tgt) or not _is_enemy_in_fov(tgt, 36.0):
			locked_targets.remove_at(i)

	var want_lock: bool = Input.is_action_pressed(&"homing_missiles")
	if want_lock and missile_cooldown_timer <= 0.0:
		is_locking_missiles = true
		_missile_charge_time = minf(_missile_charge_time + delta, _missile_charge_max)
		charged_ray_count = clampi(2 + int(floor((_missile_charge_time / maxf(0.05, _missile_charge_max)) * float(_max_missile_rays_var - 2))), 2, _max_missile_rays_var)
		var max_locks_allowed: int = mini(MAX_MISSILE_LOCKS, charged_ray_count)
		_lock_acquire_timer -= delta
		if _lock_acquire_timer <= 0.0 and locked_targets.size() < max_locks_allowed:
			var next_t: Node3D = _pick_next_lock_target()
			if next_t != null:
				locked_targets.append(next_t)
				_lock_acquire_timer = MISSILE_LOCK_INTERVAL
			else:
				_lock_acquire_timer = 0.08
	elif is_locking_missiles:
		is_locking_missiles = false
		_lock_acquire_timer = 0.0
		var launch_count: int = maxi(charged_ray_count, 2)
		if locked_targets.is_empty():
			var auto_t: Node3D = _pick_next_lock_target()
			if auto_t != null:
				locked_targets.append(auto_t)
		if not locked_targets.is_empty():
			_lock_cam_hold_targets = locked_targets.duplicate()
			_lock_cam_hold_timer = 0.65
		_launch_zoe_radial_burst(locked_targets, launch_count)
		locked_targets.clear()
		missile_cooldown_timer = lerpf(0.45, 1.65, float(launch_count - 2) / maxf(1.0, float(_max_missile_rays_var - 2)))
		_missile_charge_time = 0.0
		charged_ray_count = 0

func _launch_zoe_radial_burst(targets: Array[Node3D], ray_count: int = -1) -> void:
	if _vfx_root == null:
		return
	var num_targets: int = targets.size()
	var total_rays: int = clampi(ray_count if ray_count > 0 else maxi(num_targets * RAYS_PER_LOCK, 2), 2, _max_missile_rays_var)
	var ray_dmg: float = (28.0 if total_rays <= 6 else (24.0 if total_rays <= 16 else 21.0)) * _missile_dmg_mult
	var b: Basis = global_transform.basis
	var back_origin: Vector3 = (visual.global_transform * Vector3(0.0, 0.72, 2.2)) if visual != null else (global_position + b.z * 2.2 + b.y * 0.72)
	var back_dir: Vector3 = b.z.normalized()
	var forward_aim: Vector3 = get_aim_world_point(950.0)

	for slot in range(total_rays):
		var ring_offset: float = 0.0 if slot % 2 == 0 else (PI / float(total_rays)) * 0.35
		var ang: float = ((float(slot) + 0.5) / float(total_rays)) * TAU + ring_offset
		var ring_rad: float = 0.44 if slot % 2 == 0 else 0.78
		var radial: Vector3 = (b.x * cos(ang) + b.y * sin(ang) + (back_dir * (0.14 if slot % 2 == 1 else -0.06))).normalized()
		var spawn_pos: Vector3 = back_origin + (b.x * cos(ang) + b.y * sin(ang)) * ring_rad

		var ray := HomingMissile.new()
		ray.damage = ray_dmg
		_vfx_root.add_child(ray)
		var tgt: Node3D = targets[slot % num_targets] if num_targets > 0 else null
		ray.setup_zoe(spawn_pos, radial, velocity, tgt, self, _vfx_root, back_dir, forward_aim)

	_recoil_z -= 0.72
	_recoil_pitch += 0.13
	add_shake(0.22)
	AudioManager.play_homing_lasers(total_rays)

func _is_enemy_in_fov(enemy: Node3D, margin_px: float = 0.0) -> bool:
	if not is_instance_valid(enemy):
		return false
	var to_e: Vector3 = enemy.global_position - global_position
	var dist: float = to_e.length()
	if dist > MISSILE_LOCK_RANGE or dist < 12.0:
		return false
	var fwd: Vector3 = (-global_transform.basis.z).normalized()
	if fwd.dot(to_e / dist) < cos(deg_to_rad(58.0)):
		return false
	if camera != null:
		if camera.is_position_behind(enemy.global_position):
			return false
		var vp: Viewport = get_viewport()
		if vp != null:
			var vp_size: Vector2 = vp.get_visible_rect().size
			if vp_size.x > 1.0 and vp_size.y > 1.0:
				var sp: Vector2 = camera.unproject_position(enemy.global_position)
				var vp_rect := Rect2(Vector2.ZERO, vp_size).grow(margin_px)
				if not vp_rect.has_point(sp):
					return false
	return true

func _pick_next_lock_target() -> Node3D:
	var enemies := get_tree().get_nodes_in_group(&"enemies")
	for sb in get_tree().get_nodes_in_group(&"supreme_boss"):
		if not enemies.has(sb):
			enemies.append(sb)
	if enemies.is_empty():
		return null

	var lock_counts: Dictionary = {}
	for t in locked_targets:
		if is_instance_valid(t):
			var tid: int = t.get_instance_id()
			lock_counts[tid] = int(lock_counts.get(tid, 0)) + 1

	var fwd: Vector3 = (-global_transform.basis.z).normalized()
	var best_cone: Node3D = null
	var best_cone_locks: int = 9999
	var best_cone_dot: float = -2.0

	for node in enemies:
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var enemy := node as Node3D
		if not _is_enemy_in_fov(enemy, 0.0):
			continue
		var to_e: Vector3 = enemy.global_position - global_position
		var dist: float = to_e.length()
		var eid: int = enemy.get_instance_id()
		var cnt: int = int(lock_counts.get(eid, 0))
		var d: float = fwd.dot(to_e / dist)

		if cnt < best_cone_locks or (cnt == best_cone_locks and d > best_cone_dot):
			best_cone_locks = cnt
			best_cone_dot = d
			best_cone = enemy

	return best_cone

func notify_missile_hit(enemy: Node, killed: bool, world_pos: Vector3) -> void:
	enemy_hit.emit(false)
	if killed:
		_on_enemy_annihilated(enemy, false, world_pos)

func notify_missile_pillar_hit(p_idx: int, dmg: float, w_pos: Vector3) -> void:
	if _map_gen == null:
		return
	var res: Dictionary = _map_gen.damage_pillar(p_idx, dmg, w_pos)
	if bool(res.get("destroyed", false)):
		add_shake(0.65)
		pillar_destroyed.emit(res["center"], res["size"], res["color"])

func _fire_primary_lance() -> void:
	_primary_shot_count += 1
	var super_mod: int = 3 if player_variant == 1 else (6 if player_variant == 2 else 4)
	var is_super: bool = (_primary_shot_count % super_mod) == 0
	var dmg: float = (32.0 if is_super else PRIMARY_DAMAGE) * _primary_dmg_mult

	var recoil_scale: float = 0.60 if player_variant == 2 else (1.20 if player_variant == 1 else 1.0)
	_recoil_z = minf(_recoil_z + (0.48 if is_super else 0.30) * recoil_scale, 0.85)
	_recoil_roll += (0.065 if _gun_side == 0 else -0.065) * recoil_scale
	_recoil_pitch += (0.028 if is_super else 0.016) * recoil_scale
	add_shake((0.14 if is_super else 0.06) * recoil_scale)
	AudioManager.play_laser(is_super)

	var left_origin: Vector3 = visual.left_gun_muzzle.global_position
	var right_origin: Vector3 = visual.right_gun_muzzle.global_position
	_gun_side = 1 - _gun_side

	var aim_origin: Vector3 = global_position
	var aim_dir: Vector3 = (-global_transform.basis.z).normalized()

	# Subtle smart aim-assist cone (2.4 deg) toward enemy near crosshair
	var best_enemy: Node3D = null
	var best_dot: float = cos(deg_to_rad(2.4))
	var enemies := get_tree().get_nodes_in_group(&"enemies")
	for sb in get_tree().get_nodes_in_group(&"supreme_boss"):
		if not enemies.has(sb):
			enemies.append(sb)
	for node in enemies:
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var enemy := node as Node3D
		var to_e: Vector3 = enemy.global_position - aim_origin
		var dist: float = to_e.length()
		if dist > PRIMARY_RANGE or dist < 10.0:
			continue
		var d: float = aim_dir.dot(to_e / dist)
		if d > best_dot:
			best_dot = d
			best_enemy = enemy
	if best_enemy != null:
		aim_dir = (best_enemy.global_position - aim_origin).normalized()

	var end_pos: Vector3 = aim_origin + aim_dir * PRIMARY_RANGE
	var max_dist: float = PRIMARY_RANGE
	var hit_anything: bool = false

	var space := get_world_3d().direct_space_state
	var ray_q := PhysicsRayQueryParameters3D.create(aim_origin, aim_origin + aim_dir * PRIMARY_RANGE, GameConstants.LAYER_WORLD | GameConstants.LAYER_ENEMY)
	var world_hit := space.intersect_ray(ray_q)
	var hit_shield_col: Object = null
	var hit_shield_pos := Vector3.ZERO
	var hit_hull_enemy: Node3D = null
	var hit_hull_pos := Vector3.ZERO
	if not world_hit.is_empty():
		var w_col: Object = world_hit["collider"]
		var w_pos: Vector3 = world_hit["position"]
		max_dist = aim_origin.distance_to(w_pos)
		end_pos = w_pos
		hit_anything = true
		if w_col != null and w_col.has_meta(&"hex_shield"):
			hit_shield_col = w_col
			hit_shield_pos = w_pos
		elif w_col != null and w_col.has_meta(&"enemy_owner"):
			var e_own: Node = w_col.get_meta(&"enemy_owner")
			if is_instance_valid(e_own) and e_own is Node3D:
				hit_hull_enemy = e_own as Node3D
				hit_hull_pos = w_pos

	var hit_enemy: Node3D = null
	var hit_enemy_dist: float = max_dist
	var shield_boss_owner: Node = hit_shield_col.get_meta(&"boss_owner") if hit_shield_col != null else null
	for node in enemies:
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var enemy := node as Node3D
		if shield_boss_owner != null and enemy == shield_boss_owner:
			continue
		var er: float = float(enemy.get("hit_radius")) if "hit_radius" in enemy else 11.0
		var to_e: Vector3 = enemy.global_position - aim_origin
		var along: float = to_e.dot(aim_dir)
		if along < -er * 0.3 or along > hit_enemy_dist:
			continue
		var closest: Vector3 = aim_origin + aim_dir * maxf(along, 0.0)
		var perp: float = closest.distance_to(enemy.global_position)
		if perp <= er:
			hit_enemy = enemy
			hit_enemy_dist = along
			end_pos = closest
			hit_anything = true

	if hit_enemy == null and hit_hull_enemy != null:
		hit_enemy = hit_hull_enemy
		end_pos = hit_hull_pos
	elif hit_enemy != null and hit_enemy == hit_hull_enemy:
		end_pos = hit_hull_pos
	elif hit_enemy == null and hit_shield_col != null:
		end_pos = hit_shield_pos

	var lmb_pillar_idx: int = -1
	var lmb_pillar_destroyed: bool = false
	if hit_enemy != null and hit_enemy.has_method("take_damage"):
		var killed: bool = hit_enemy.call("take_damage", dmg, false, end_pos)
		enemy_hit.emit(false)
		if killed:
			_on_enemy_annihilated(hit_enemy, false, end_pos)
	elif hit_shield_col != null:
		var b_owner: Node = hit_shield_col.get_meta(&"boss_owner")
		var s_idx: int = int(hit_shield_col.get_meta(&"shield_idx"))
		if is_instance_valid(b_owner) and b_owner.has_method("damage_hex_shield"):
			b_owner.call("damage_hex_shield", s_idx, dmg, hit_shield_pos)
			enemy_hit.emit(false)
	elif not world_hit.is_empty():
		var w_col_hit: Object = world_hit["collider"]
		if _map_gen != null and w_col_hit != null and w_col_hit.has_meta(&"pillar_index"):
			lmb_pillar_idx = int(w_col_hit.get_meta(&"pillar_index"))
			var p_res: Dictionary = _map_gen.damage_pillar(lmb_pillar_idx, 22.0 if is_super else 10.0, end_pos)
			if bool(p_res.get("destroyed", false)):
				lmb_pillar_destroyed = true
				add_shake(0.65)
				pillar_destroyed.emit(p_res["center"], p_res["size"], p_res["color"])

	if is_super and hit_anything:
		for node in enemies:
			if not is_instance_valid(node) or not (node is Node3D) or node == hit_enemy:
				continue
			var splash_e := node as Node3D
			if splash_e.global_position.distance_to(end_pos) <= 24.0 and splash_e.has_method("take_damage"):
				var sp_killed: bool = splash_e.call("take_damage", 12.0, false, end_pos)
				enemy_hit.emit(false)
				if sp_killed:
					_on_enemy_annihilated(splash_e, false, splash_e.global_position)

	if _vfx_root:
		var w_scale: float = 1.35 if is_super else 0.85
		if player_variant == 1:
			w_scale = 1.65 if is_super else 1.15
		elif player_variant == 2:
			w_scale = 1.05 if is_super else 0.65
		var pulse_l := LaserPulse.acquire(_vfx_root)
		pulse_l.setup_player_lance(left_origin, end_pos, hit_anything, w_scale, is_super, visual.left_gun_muzzle)
		var pulse_r := LaserPulse.acquire(_vfx_root)
		pulse_r.setup_player_lance(right_origin, end_pos, false, w_scale, is_super, visual.right_gun_muzzle)

		# Prota IV (Misilero): cada 3er tiro de cañón dispara un micro-misil buscador extra
		if player_variant == 3 and (_primary_shot_count % 3) == 0:
			var auto_tgt: Node3D = best_enemy if best_enemy != null else _pick_next_lock_target()
			var bonus_m := HomingMissile.new()
			bonus_m.damage = 19.0
			_vfx_root.add_child(bonus_m)
			var b_up: Vector3 = global_transform.basis.y
			var b_fwd: Vector3 = (-global_transform.basis.z + b_up * 0.25).normalized()
			bonus_m.setup_zoe(global_position + b_up * 1.1, b_fwd, velocity, auto_tgt, self, _vfx_root, -global_transform.basis.z, end_pos)

		if is_super and hit_anything:
			var blast := ExplosionVFX.new()
			_vfx_root.add_child(blast)
			blast.setup_impact_blast(end_pos, 1.35)
		if not world_hit.is_empty() and hit_enemy == null and hit_shield_col == null and not lmb_pillar_destroyed:
			var cr_rad: float = randf_range(12.0, 16.0) if is_super else randf_range(7.0, 10.5)
			var cr_style: int = 0 if is_super else 2
			var crater := DestructionVFX.create_scorch(end_pos, world_hit["normal"], cr_rad, 13.0 if is_super else 11.0, 1.25 if is_super else 1.0, cr_style, lmb_pillar_idx)
			_vfx_root.add_child(crater)

func _update_mega_beam(delta: float, beam_power: float = 1.0) -> void:
	var bp: float = clampf(beam_power, 0.0, 1.0)
	var eff_dmg_scale: float = lerpf(0.18, 1.0, bp * bp)
	var eff_radius: float = lerpf(8.0, MEGA_RADIUS, bp)
	var stab_shake: float = lerpf(1.0, 0.34, smoothstep(4.8, 5.5, _mega_beam_elapsed))
	add_shake(0.32 * bp * stab_shake * delta * 12.0)
	var origin: Vector3 = visual.nose_muzzle.global_position
	var dir: Vector3 = (-global_transform.basis.z).normalized()
	var beam_len: float = MEGA_RANGE
	var hit_terrain: bool = false

	var space := get_world_3d().direct_space_state
	var ray_q := PhysicsRayQueryParameters3D.create(origin, origin + dir * MEGA_RANGE, GameConstants.LAYER_WORLD)
	var world_hit := space.intersect_ray(ray_q)
	if not world_hit.is_empty():
		var w_pos: Vector3 = world_hit["position"]
		var w_normal: Vector3 = world_hit["normal"]
		beam_len = clampf(origin.distance_to(w_pos), 12.0, MEGA_RANGE)
		hit_terrain = true

		var collider: Object = world_hit["collider"]
		var mega_p_idx: int = -1
		var mega_p_destroyed: bool = false
		if _map_gen != null and collider != null and collider.has_meta(&"pillar_index"):
			mega_p_idx = int(collider.get_meta(&"pillar_index"))
			var res: Dictionary = _map_gen.damage_pillar(mega_p_idx, 285.0 * eff_dmg_scale * delta, w_pos)
			if bool(res.get("destroyed", false)):
				mega_p_destroyed = true
				add_shake(0.65)
				pillar_destroyed.emit(res["center"], res["size"], res["color"])

		if _scorch_timer <= 0.0 and _vfx_root != null:
			_scorch_timer = 0.10
			var eruption := DestructionVFX.create_impact_eruption(w_pos, w_normal, lerpf(0.55, 1.35, bp))
			_vfx_root.add_child(eruption)
			if not mega_p_destroyed:
				var scorch := DestructionVFX.create_scorch(w_pos, w_normal, randf_range(16.0, 26.0) * lerpf(0.5, 1.0, bp), 18.0, 1.45 * bp, 1, mega_p_idx)
				_vfx_root.add_child(scorch)

	if mega_beam:
		mega_beam.set_beam_state(true, beam_len, hit_terrain, delta, bp, _mega_beam_elapsed)

	var shield_hit_q := PhysicsRayQueryParameters3D.create(origin, origin + dir * beam_len, GameConstants.LAYER_ENEMY)
	var shield_hit := space.intersect_ray(shield_hit_q)
	var blocked_by_hex: bool = false
	var mega_hit_ids: Dictionary = {}
	if not shield_hit.is_empty():
		var sh_col: Object = shield_hit["collider"]
		var sh_pos: Vector3 = shield_hit["position"]
		if sh_col != null and sh_col.has_meta(&"hex_shield"):
			var b_owner: Node = sh_col.get_meta(&"boss_owner")
			var s_idx: int = int(sh_col.get_meta(&"shield_idx"))
			if is_instance_valid(b_owner) and b_owner.has_method("damage_hex_shield"):
				b_owner.call("damage_hex_shield", s_idx, MEGA_DPS * _mega_dps_mult * eff_dmg_scale * delta, sh_pos)
				enemy_hit.emit(true)
			beam_len = clampf(origin.distance_to(sh_pos), 12.0, beam_len)
			if mega_beam:
				mega_beam.set_beam_state(true, beam_len, true, 0.0, bp, _mega_beam_elapsed)
			blocked_by_hex = true
		elif sh_col != null and sh_col.has_meta(&"enemy_owner"):
			var e_owner: Node = sh_col.get_meta(&"enemy_owner")
			if is_instance_valid(e_owner) and e_owner.has_method("take_damage"):
				mega_hit_ids[e_owner.get_instance_id()] = true
				var killed_col: bool = e_owner.call("take_damage", MEGA_DPS * _mega_dps_mult * eff_dmg_scale * delta, true, sh_pos)
				enemy_hit.emit(true)
				if killed_col:
					_on_enemy_annihilated(e_owner, true, (e_owner as Node3D).global_position)

	var enemies := get_tree().get_nodes_in_group(&"enemies")
	for sb in get_tree().get_nodes_in_group(&"supreme_boss"):
		if not enemies.has(sb):
			enemies.append(sb)
	for node in enemies:
		if mega_hit_ids.has(node.get_instance_id()):
			continue
		if blocked_by_hex and node.is_in_group(&"supreme_boss"):
			continue
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var enemy := node as Node3D
		var extra_r: float = float(enemy.get("hit_radius")) * 0.72 if "hit_radius" in enemy else 0.0
		var to_e: Vector3 = enemy.global_position - origin
		var along: float = to_e.dot(dir)
		if along < -extra_r - 5.0 or along > beam_len + extra_r + 18.0:
			continue
		var closest: Vector3 = origin + dir * clampf(along, 0.0, beam_len)
		if closest.distance_to(enemy.global_position) <= eff_radius + extra_r:
			if enemy.has_method("take_damage"):
				var killed: bool = enemy.call("take_damage", MEGA_DPS * _mega_dps_mult * eff_dmg_scale * delta, true, closest)
				enemy_hit.emit(true)
				if killed:
					_on_enemy_annihilated(enemy, true, enemy.global_position)

func _on_enemy_annihilated(enemy: Node, from_mega: bool, world_pos: Vector3) -> void:
	mega_energy = minf(max_mega_energy, mega_energy + 20.0)
	var score_val: int = 150
	if "score_value" in enemy:
		score_val = int(enemy.get("score_value"))
	enemy_killed.emit(enemy, from_mega, world_pos, score_val)

func get_aim_world_point(dist: float = 700.0) -> Vector3:
	return global_position + (-global_transform.basis.z) * dist

func _compute_lock_camera_focus(targets: Array[Node3D]) -> Dictionary:
	var seen_ids: Dictionary = {}
	var unique_dirs: Array[Vector3] = []
	var dir_sum: Vector3 = Vector3.ZERO
	var dist_sum: float = 0.0
	var last_valid_dir: Vector3 = Vector3.FORWARD

	for t in targets:
		if not is_instance_valid(t) or not (t is Node3D):
			continue
		var tid: int = t.get_instance_id()
		if seen_ids.has(tid):
			continue
		seen_ids[tid] = true

		var to_t: Vector3 = t.global_position - global_position
		var d_len: float = to_t.length()
		if d_len < 2.0:
			continue
		var u_dir: Vector3 = to_t / d_len
		unique_dirs.append(u_dir)
		dir_sum += u_dir
		dist_sum += d_len
		last_valid_dir = u_dir

	if unique_dirs.is_empty():
		return {"valid": false}

	var focus_dir: Vector3 = dir_sum.normalized() if dir_sum.length_squared() > 0.12 else last_valid_dir
	var avg_dist: float = clampf(dist_sum / float(unique_dirs.size()), 55.0, 700.0)
	var max_ang: float = 0.0
	for u_dir in unique_dirs:
		max_ang = maxf(max_ang, acos(clampf(focus_dir.dot(u_dir), -1.0, 1.0)))

	return {
		"valid": true,
		"dir": focus_dir,
		"dist": avg_dist,
		"spread": max_ang
	}

func _update_camera(delta: float) -> void:
	if camera_rig == null or camera == null:
		return

	if _lock_cam_hold_timer > 0.0:
		_lock_cam_hold_timer = maxf(0.0, _lock_cam_hold_timer - delta)
		if _lock_cam_hold_timer <= 0.0:
			_lock_cam_hold_targets.clear()

	var active_lock_list: Array[Node3D] = []
	if is_locking_missiles and not locked_targets.is_empty():
		active_lock_list = locked_targets
	elif _lock_cam_hold_timer > 0.0 and not _lock_cam_hold_targets.is_empty():
		active_lock_list = _lock_cam_hold_targets

	var lock_focus: Dictionary = _compute_lock_camera_focus(active_lock_list) if not active_lock_list.is_empty() else {"valid": false}
	var has_lock_focus: bool = bool(lock_focus.get("valid", false))
	_lock_cam_blend = lerpf(_lock_cam_blend, 1.0 if has_lock_focus else 0.0, 1.0 - exp(-(8.5 if has_lock_focus else 4.2) * delta))

	var desired_yaw: float = _yaw
	var desired_pitch: float = _pitch
	var yaw_rate: float = 3.1
	var pitch_rate: float = 3.8
	var focus_dist: float = 55.0
	var spread_ang: float = 0.0

	if has_lock_focus:
		var f_dir: Vector3 = lock_focus["dir"]
		desired_yaw = atan2(-f_dir.x, -f_dir.z)
		desired_pitch = clampf(asin(clampf(f_dir.y, -0.92, 0.92)), -1.12, 1.12)
		yaw_rate = 9.0
		pitch_rate = 9.0
		focus_dist = float(lock_focus["dist"])
		spread_ang = float(lock_focus["spread"])

	var yaw_diff: float = wrapf(_yaw - _cam_yaw, -PI, PI)
	_cam_yaw = lerp_angle(_cam_yaw, desired_yaw, 1.0 - exp(-yaw_rate * delta))
	_cam_pitch = lerpf(_cam_pitch, desired_pitch, 1.0 - exp(-pitch_rate * delta))
	_cam_basis = (Basis(Vector3.UP, _cam_yaw) * Basis(Vector3.RIGHT, _cam_pitch)).orthonormalized()

	var spread_pull: float = clampf(rad_to_deg(spread_ang) / 45.0, 0.0, 1.0) * _lock_cam_blend
	var back_dist: float = lerpf(15.0, 18.2, speed_ratio) + (1.6 if is_boosting else 0.0) + absf(yaw_diff) * (2.5 * (1.0 - _lock_cam_blend * 0.6)) + (2.0 + 4.0 * spread_pull) * _lock_cam_blend
	var up_dist: float = lerpf(3.4, 4.1, speed_ratio) + (1.35 + 0.8 * spread_pull) * _lock_cam_blend

	var up_axis: Vector3 = Vector3.UP.lerp(_cam_basis.y, _lock_cam_blend).normalized()
	var target_offset: Vector3 = _cam_basis.z * back_dist + up_axis * up_dist
	_cam_offset_smooth = _cam_offset_smooth.lerp(target_offset, 1.0 - exp(-12.0 * delta))
	camera_rig.global_position = global_position + _cam_offset_smooth
	camera_rig.global_position.y = maxf(camera_rig.global_position.y, 4.0)

	var look_dist: float = lerpf(55.0, focus_dist, _lock_cam_blend)
	var look_target: Vector3 = global_position + (-_cam_basis.z) * look_dist + Vector3.UP * lerpf(1.4, 0.0, _lock_cam_blend)
	if camera_rig.global_position.distance_squared_to(look_target) > 1.0:
		var fwd_cam: Vector3 = (look_target - camera_rig.global_position).normalized()
		var cam_up: Vector3 = Vector3.UP.rotated(fwd_cam, -_visual_bank * 0.03 * (1.0 - _lock_cam_blend))
		if absf(fwd_cam.dot(cam_up)) > 0.98:
			cam_up = _cam_basis.y
		camera_rig.look_at(look_target, cam_up)

	# Dynamic FOV speed effect
	var target_fov: float = lerpf(70.0, 96.0, clampf(speed_ratio, 0.0, 1.0)) + (9.0 if is_boosting else 0.0) + 11.0 * _spin_ram_intensity
	if is_mega_firing:
		target_fov -= 3.5
	if _lock_cam_blend > 0.01:
		target_fov += lerpf(-5.0, 14.0, spread_pull) * _lock_cam_blend
	target_fov = clampf(target_fov, 62.0, 110.0)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-7.5 * delta))

	# Trauma camera shake
	_shake_trauma = maxf(0.0, _shake_trauma - 2.4 * delta)
	var s: float = _shake_trauma * _shake_trauma
	if s > 0.001:
		camera.h_offset = randf_range(-0.85, 0.85) * s
		camera.v_offset = randf_range(-0.65, 0.65) * s
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0

func _update_speed_streaks(delta: float) -> void:
	if _streaks_mmi == null or _streaks_mm == null or camera_rig == null:
		return
	_streaks_mmi.global_transform = Transform3D(global_basis, global_position)
	var streak_len: float = lerpf(2.2, 10.5, speed_ratio) * (1.25 if is_boosting else 1.0)
	var flow_speed: float = lerpf(120.0, 390.0, speed_ratio) * (1.25 if is_boosting else 1.0)

	var mat := _streaks_mmi.material_override as StandardMaterial3D
	if mat:
		mat.albedo_color.a = lerpf(0.0, 0.10, speed_ratio) * (1.25 if is_boosting else 1.0)

	for i in range(STREAK_COUNT):
		var off: Vector3 = _streak_offsets[i]
		off.z += flow_speed * _streak_speeds[i] * delta
		if off.z > 24.0:
			off.z = -140.0
		_streak_offsets[i] = off
		var xf := Transform3D(Basis.from_scale(Vector3(1.0, 1.0, streak_len)), off)
		_streaks_mm.set_instance_transform(i, xf)
