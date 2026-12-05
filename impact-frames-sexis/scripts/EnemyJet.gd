class_name EnemyJet
extends Node3D

signal destroyed(enemy: EnemyJet, mega_kill: bool, world_pos: Vector3, tier: int, score_val: int)

enum AIState { APPROACH, ATTACK, EVADE_BREAK }
enum TacticMode { FREE_HUNT, PINCER_FLANK, DIVE_BOMB_SYNC, BOSS_ESCORT }

var enemy_tier: int = 0
var is_boss: bool = false
var score_value: int = 150
var max_hp: float = 40.0
var hp: float = 40.0
var hit_radius: float = 11.0
var fly_speed: float = 128.0
var turn_rate: float = 1.6

var tactic_mode: TacticMode = TacticMode.FREE_HUNT
var tactic_side: float = 1.0
var tactic_slot: int = 0
var tactic_anchor: Vector3 = Vector3.ZERO
var sync_fire_countdown: float = -1.0

var visual: JetVisual

var _target_player: Node3D
var _vfx_root: Node3D
var _state: AIState = AIState.APPROACH
var _state_timer: float = 0.0
var _fire_timer: float = 1.5
var _fire_interval: float = 2.4
var _ray_timer: float = 0.0
var _avoid_vec: Vector3 = Vector3.ZERO
var _flank_offset: Vector3 = Vector3.ZERO
var _dead: bool = false
var _visual_bank: float = 0.0
var _base_visual_scale: float = 1.45
var _hull_body: AnimatableBody3D
var _hull_col_shapes: Array[CollisionShape3D] = []
var _last_impact_ms: int = 0
var _beam_ray_q: PhysicsRayQueryParameters3D
var _beam_pillar_vfx_ms: int = 0

# Multi-attack & boss beam state
var _attack_index: int = 0
var _burst_left: int = 0
var _burst_timer: float = 0.0
var _charge_timer: float = 0.0
var _charge_max: float = 0.45
var _pending_attack: int = -1
var _dash_timer: float = 0.0
var _dive_flare_timer: float = 0.0

var _boss_beam_state: int = 0 # 0 none, 1 charging, 2 firing
var _boss_beam_timer: float = 0.0
var _boss_beam_target: Vector3 = Vector3.ZERO
var _boss_beam_core: MeshInstance3D
var _boss_beam_sheath: MeshInstance3D
var _obs_ray_q: PhysicsRayQueryParameters3D = null
var _obs_stagger_id: int = 0

func _ready() -> void:
	add_to_group(&"enemies")

func setup(tier: int, player: Node3D, vfx_root: Node3D, idx: int) -> void:
	enemy_tier = tier
	_target_player = player
	_vfx_root = vfx_root
	_obs_stagger_id = idx
	is_boss = (tier == 2 or tier == 3)

	if tier == 0:
		# enemigo1 (Gripen)
		max_hp = 55.0
		fly_speed = 215.0
		turn_rate = 2.35
		_fire_interval = 1.85
		score_value = 150
		hit_radius = 14.0
		_base_visual_scale = 1.45
	elif tier == 1:
		# nave1 (ARC-170)
		max_hp = 110.0
		fly_speed = 245.0
		turn_rate = 2.65
		_fire_interval = 1.55
		score_value = 320
		hit_radius = 20.0
		_base_visual_scale = 1.55
	elif tier == 2:
		# jefe1 (LockdownShip Dreadnought)
		max_hp = 480.0
		fly_speed = 260.0
		turn_rate = 2.15
		_fire_interval = 1.55
		score_value = 1200
		hit_radius = 38.0
		_base_visual_scale = 1.35
	elif tier == 3:
		# jefe2 (ADFX-01 Morgan Ace Boss)
		max_hp = 560.0
		fly_speed = 325.0
		turn_rate = 3.55
		_fire_interval = 1.20
		score_value = 1600
		hit_radius = 22.0
		_base_visual_scale = 1.55
	elif tier == 4:
		# L-19 Novi Avion
		max_hp = 52.0
		fly_speed = 230.0
		turn_rate = 2.60
		_fire_interval = 1.75
		score_value = 140
		hit_radius = 14.0
		_base_visual_scale = 1.40
	elif tier == 5:
		# L-39ZA Albatros
		max_hp = 78.0
		fly_speed = 250.0
		turn_rate = 2.85
		_fire_interval = 1.60
		score_value = 210
		hit_radius = 15.0
		_base_visual_scale = 1.45
	elif tier == 6:
		# Sea Harrier FA2 (AIM-9L / AIM-120B)
		max_hp = 125.0
		fly_speed = 265.0
		turn_rate = 2.95
		_fire_interval = 1.50
		score_value = 340
		hit_radius = 18.0
		_base_visual_scale = 1.55
	elif tier == 7:
		# Jaguar A (BGL-1000)
		max_hp = 165.0
		fly_speed = 252.0
		turn_rate = 2.45
		_fire_interval = 1.45
		score_value = 410
		hit_radius = 20.0
		_base_visual_scale = 1.60
	elif tier == 8:
		# F-117 Nighthawk Stealth
		max_hp = 210.0
		fly_speed = 278.0
		turn_rate = 2.75
		_fire_interval = 1.38
		score_value = 520
		hit_radius = 22.0
		_base_visual_scale = 1.65
	else:
		# Stealth Spaceship JJ-1
		max_hp = 285.0
		fly_speed = 315.0
		turn_rate = 3.30
		_fire_interval = 1.18
		score_value = 680
		hit_radius = 22.0
		_base_visual_scale = 1.65

	fly_speed *= 1.21
	hp = max_hp
	_fire_timer = randf_range(0.8, _fire_interval)
	_ray_timer = float(idx % 5) * 0.035
	var ang: float = float(idx) * 2.15
	_flank_offset = Vector3(cos(ang) * 75.0, randf_range(-25.0, 45.0), sin(ang) * 75.0)

	visual = JetVisual.new()
	add_child(visual)
	visual.setup(true, tier)
	_create_hull_collision(tier)
	if is_boss:
		_create_boss_beam_visuals(tier)
	_update_visual_distance_scale()

func set_squad_tactic(mode: int, side: float, slot: int, anchor: Vector3, sync_delay: float = -1.0) -> void:
	tactic_mode = mode as TacticMode
	tactic_side = -1.0 if side < 0.0 else 1.0
	tactic_slot = slot
	tactic_anchor = anchor
	if sync_delay >= 0.0:
		sync_fire_countdown = sync_delay
		if mode == TacticMode.DIVE_BOMB_SYNC:
			_dive_flare_timer = 1.4

func launch_from_mothership(launch_dir: Vector3) -> void:
	var n_dir: Vector3 = launch_dir.normalized() if launch_dir.length_squared() > 0.01 else Vector3(0.0, -0.65, -0.75).normalized()
	var safe_up: Vector3 = Vector3.UP if absf(n_dir.y) < 0.95 else Vector3.RIGHT
	look_at(global_position + n_dir * 60.0, safe_up)
	_state = AIState.APPROACH
	_dive_flare_timer = 2.0
	_dash_timer = 1.6
	if _vfx_root != null and is_instance_valid(_vfx_root):
		var sp := ExplosionVFX.new()
		_vfx_root.add_child(sp)
		sp.setup_spark(global_position)

func _create_hull_collision(tier: int) -> void:
	_hull_body = AnimatableBody3D.new()
	_hull_body.name = "EnemyHullBody"
	_hull_body.sync_to_physics = false
	_hull_body.collision_layer = GameConstants.LAYER_ENEMY
	_hull_body.collision_mask = 0
	_hull_body.set_meta(&"enemy_owner", self)
	add_child(_hull_body)

	var parts: Array = []
	if tier == 0:
		parts = [
			{"size": Vector3(6.5, 5.5, 22.0), "pos": Vector3.ZERO},
			{"size": Vector3(16.0, 4.2, 11.0), "pos": Vector3(0.0, 0.0, 2.0)}
		]
	elif tier == 1:
		parts = [
			{"size": Vector3(10.0, 7.5, 29.0), "pos": Vector3.ZERO},
			{"size": Vector3(41.0, 8.5, 14.0), "pos": Vector3(0.0, 0.0, 1.5)}
		]
	elif tier == 2:
		parts = [
			{"size": Vector3(32.0, 22.0, 62.0), "pos": Vector3.ZERO},
			{"size": Vector3(74.0, 14.0, 34.0), "pos": Vector3(0.0, 0.0, 4.0)}
		]
	elif tier == 3:
		parts = [
			{"size": Vector3(10.5, 7.5, 39.0), "pos": Vector3.ZERO},
			{"size": Vector3(27.0, 6.0, 17.0), "pos": Vector3(0.0, 0.0, 2.0)}
		]
	elif tier <= 5:
		parts = [
			{"size": Vector3(7.0, 5.5, 22.5), "pos": Vector3.ZERO},
			{"size": Vector3(17.5, 4.2, 11.0), "pos": Vector3(0.0, 0.0, 1.5)}
		]
	elif tier <= 7:
		parts = [
			{"size": Vector3(8.5, 6.5, 27.0), "pos": Vector3.ZERO},
			{"size": Vector3(22.0, 5.0, 13.0), "pos": Vector3(0.0, 0.0, 2.0)}
		]
	else:
		parts = [
			{"size": Vector3(12.0, 6.8, 30.0), "pos": Vector3.ZERO},
			{"size": Vector3(28.0, 5.5, 16.0), "pos": Vector3(0.0, 0.0, 2.0)}
		]

	for part in parts:
		var box := BoxShape3D.new()
		box.size = part["size"]
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = part["pos"]
		_hull_body.add_child(cs)
		_hull_col_shapes.append(cs)

func _create_boss_beam_visuals(tier: int) -> void:
	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = 1.6 if tier == 2 else 1.1
	core_cyl.bottom_radius = 2.2 if tier == 2 else 1.4
	core_cyl.height = 1.0
	core_cyl.radial_segments = 12
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.7, 1.4, 0.9) if tier == 2 else Color(1.8, 0.75, 0.9)
	_boss_beam_core = MeshInstance3D.new()
	_boss_beam_core.mesh = core_cyl
	_boss_beam_core.material_override = core_mat
	_boss_beam_core.top_level = true
	_boss_beam_core.visible = false
	_boss_beam_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_boss_beam_core)

	var sheath_cyl := CylinderMesh.new()
	sheath_cyl.top_radius = 5.4 if tier == 2 else 3.2
	sheath_cyl.bottom_radius = 6.8 if tier == 2 else 4.0
	sheath_cyl.height = 1.0
	sheath_cyl.radial_segments = 14
	var sheath_mat := StandardMaterial3D.new()
	sheath_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sheath_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheath_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sheath_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheath_mat.albedo_color = Color(1.0, 0.45, 0.12, 0.65) if tier == 2 else Color(1.0, 0.12, 0.35, 0.75)
	_boss_beam_sheath = MeshInstance3D.new()
	_boss_beam_sheath.mesh = sheath_cyl
	_boss_beam_sheath.material_override = sheath_mat
	_boss_beam_sheath.top_level = true
	_boss_beam_sheath.visible = false
	_boss_beam_sheath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_boss_beam_sheath)

func _update_visual_distance_scale() -> void:
	if visual == null:
		return
	var dist_mult: float = 1.0
	if _target_player != null and is_instance_valid(_target_player):
		var d: float = global_position.distance_to(_target_player.global_position)
		var max_boost: float = 1.4 if is_boss else 2.2
		dist_mult = 1.0 + clampf((d - 220.0) / 560.0, 0.0, max_boost)
	visual.scale = Vector3.ONE * (_base_visual_scale * dist_mult)
	if _hull_body != null:
		_hull_body.scale = Vector3.ONE * clampf(dist_mult, 1.0, 2.0)

func _physics_process(delta: float) -> void:
	if _dead:
		return

	_state_timer = maxf(0.0, _state_timer - delta)
	_fire_timer = maxf(0.0, _fire_timer - delta)
	_dash_timer = maxf(0.0, _dash_timer - delta)
	_dive_flare_timer = maxf(0.0, _dive_flare_timer - delta)
	if sync_fire_countdown > 0.0:
		sync_fire_countdown = maxf(0.0, sync_fire_countdown - delta)
		if sync_fire_countdown <= 0.0:
			_fire_timer = 0.0
	_ray_timer -= delta

	var forward: Vector3 = -global_transform.basis.z
	if _ray_timer <= 0.0:
		_ray_timer = 0.14
		_check_obstacle_ray(forward)

	var desired_dir: Vector3 = _compute_desired_dir(forward)
	if _avoid_vec.length_squared() > 0.01:
		desired_dir = (desired_dir * 0.35 + _avoid_vec * 0.65).normalized()

	if global_position.y < 68.0:
		desired_dir.y = maxf(desired_dir.y, lerpf(0.35, 0.85, (68.0 - global_position.y) / 45.0))
		desired_dir = desired_dir.normalized()
	elif global_position.y > 3400.0:
		desired_dir.y = minf(desired_dir.y, -0.30)
		desired_dir = desired_dir.normalized()

	var xz := Vector2(global_position.x, global_position.z)
	if xz.length() > GameConstants.ARENA_SOFT_RADIUS - 250.0:
		var back := Vector3(-global_position.x, 220.0 - global_position.y, -global_position.z).normalized()
		desired_dir = desired_dir.lerp(back, 0.72).normalized()

	var cur_fwd: Vector3 = forward.normalized()
	var dot_val: float = clampf(cur_fwd.dot(desired_dir), -1.0, 1.0)
	var angle_to: float = acos(dot_val)
	var eff_turn: float = turn_rate * (1.35 if _state != AIState.EVADE_BREAK else 1.15)
	var max_step: float = eff_turn * delta
	var new_fwd: Vector3 = desired_dir
	if angle_to > 0.001:
		var t: float = clampf(max_step / angle_to, 0.0, 1.0)
		new_fwd = cur_fwd.slerp(desired_dir, t).normalized()

	var right_vec: Vector3 = global_transform.basis.x
	var turn_side: float = desired_dir.dot(right_vec)
	var bank_cap: float = 0.65 if enemy_tier == 2 else 1.12
	var target_bank: float = clampf(-turn_side * (1.05 if enemy_tier == 2 else 1.50), -bank_cap, bank_cap)
	_visual_bank = lerpf(_visual_bank, target_bank, 1.0 - exp(-6.5 * delta))

	var safe_up: Vector3 = Vector3.UP if absf(new_fwd.y) < 0.95 else Vector3.RIGHT
	look_at(global_position + new_fwd * 40.0, safe_up)
	var is_surging: bool = _state == AIState.EVADE_BREAK or _dash_timer > 0.0 or _dive_flare_timer > 0.0 or enemy_tier >= 2
	if visual:
		visual.rotation.z = _visual_bank
		_update_visual_distance_scale()
		visual.update_effects(delta, 0.98 if is_surging else (0.65 if enemy_tier == 0 else 0.85), is_surging, absf(turn_side) * 1.45)

	var eff_speed: float = fly_speed
	if _dash_timer > 0.0:
		eff_speed = 420.0 if enemy_tier >= 3 else fly_speed * 1.35
	elif _state == AIState.EVADE_BREAK:
		eff_speed *= (1.32 if is_boss else 1.40)
	elif _dive_flare_timer > 0.0:
		eff_speed *= 1.28
	global_position += new_fwd * eff_speed * delta

	_process_attacks(delta, new_fwd)

func _compute_desired_dir(forward: Vector3) -> Vector3:
	if _target_player == null or not is_instance_valid(_target_player):
		return forward

	if "is_taking_off" in _target_player and bool(_target_player.get("is_taking_off")):
		var patrol_ang: float = Time.get_ticks_msec() * 0.00045 + float(tactic_slot) * 1.3
		var patrol_pt := Vector3(cos(patrol_ang) * 820.0, 250.0 + float(tactic_slot % 3) * 45.0, -1080.0 + sin(patrol_ang) * 380.0)
		return (patrol_pt - global_position).normalized()

	var p_pos: Vector3 = _target_player.global_position
	var to_player: Vector3 = p_pos - global_position
	var dist: float = to_player.length()
	var to_p_dir: Vector3 = to_player / maxf(dist, 0.01)

	# Standoff ranged combat: break away cleanly when too close or after firing, then turn at safe range
	var min_engage_dist: float = 820.0 if is_boss else 620.0
	var ideal_standoff: float = 1280.0 if is_boss else 940.0
	var extend_goal: float = 1460.0 if is_boss else 1120.0

	var side := to_p_dir.cross(Vector3.UP)
	if side.length_squared() < 0.05:
		side = Vector3.RIGHT
	side = side.normalized()

	if _state == AIState.EVADE_BREAK:
		if (_state_timer <= 0.0 and dist >= min_engage_dist + 120.0) or dist >= extend_goal:
			_state = AIState.APPROACH
		else:
			return (-to_p_dir * 0.84 + side * (tactic_side * 0.42) + Vector3.UP * 0.24).normalized()

	var p_vel: Vector3 = _target_player.get("velocity") if "velocity" in _target_player else Vector3.ZERO
	var closing_speed: float = p_vel.dot(-to_p_dir)
	var overshot: bool = dist < min_engage_dist + 220.0 and forward.dot(to_p_dir) < 0.08
	if dist < min_engage_dist or (dist < ideal_standoff - 110.0 and closing_speed > 95.0) or overshot:
		_state = AIState.EVADE_BREAK
		_state_timer = randf_range(2.6, 3.9)
		return (-to_p_dir * 0.84 + side * (tactic_side * 0.42) + Vector3.UP * 0.24).normalized()

	if dist < (2100.0 if is_boss else 1650.0):
		_state = AIState.ATTACK
	else:
		_state = AIState.APPROACH

	var p_fwd: Vector3 = -_target_player.global_transform.basis.z
	var p_right: Vector3 = _target_player.global_transform.basis.x
	var aim_pos: Vector3 = p_pos + p_fwd * 125.0 + _flank_offset * 0.15

	if dist < ideal_standoff + 240.0:
		var away_xz := Vector3(-to_p_dir.x, 0.0, -to_p_dir.z)
		if away_xz.length_squared() < 0.01:
			away_xz = Vector3.BACK
		else:
			away_xz = away_xz.normalized()
		aim_pos = p_pos + away_xz * (ideal_standoff * 0.62) + side * (tactic_side * (340.0 if is_boss else 260.0)) + Vector3.UP * (120.0 + float(tactic_slot % 3) * 35.0)
	elif not is_boss:
		if tactic_mode == TacticMode.PINCER_FLANK and dist > 900.0:
			var flank_r: float = 280.0 + float(tactic_slot % 3) * 45.0
			aim_pos = p_pos + p_right * (tactic_side * flank_r) + p_fwd * 220.0 + Vector3.UP * float(tactic_slot % 2) * 40.0
		elif tactic_mode == TacticMode.DIVE_BOMB_SYNC and dist > 900.0:
			if sync_fire_countdown > 1.2 and global_position.y < p_pos.y + 220.0:
				aim_pos = p_pos + p_right * (tactic_side * 160.0) + Vector3.UP * (240.0 + float(tactic_slot % 3) * 30.0)
			else:
				aim_pos = p_pos + p_fwd * 210.0 + p_right * (tactic_side * 90.0)
		elif tactic_mode == TacticMode.BOSS_ESCORT and tactic_anchor != Vector3.ZERO and dist > 950.0:
			var ang_off: float = float(tactic_slot) * 1.4
			aim_pos = tactic_anchor.lerp(p_pos, 0.55) + Vector3(cos(ang_off) * 180.0, 55.0, sin(ang_off) * 180.0)

	aim_pos += p_vel * clampf(dist / 420.0, 0.08, 0.70) * 0.25
	return (aim_pos - global_position).normalized()

func _check_obstacle_ray(forward: Vector3) -> void:
	if (Engine.get_physics_frames() + _obs_stagger_id) % 4 != 0:
		return
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		_avoid_vec = Vector3.ZERO
		return
	var space := world_3d.direct_space_state
	if _obs_ray_q == null:
		_obs_ray_q = PhysicsRayQueryParameters3D.new()
		_obs_ray_q.collision_mask = GameConstants.LAYER_WORLD
	_obs_ray_q.from = global_position
	_obs_ray_q.to = global_position + forward * 195.0
	var hit := space.intersect_ray(_obs_ray_q)
	if hit.is_empty():
		_avoid_vec = Vector3.ZERO
		return
	var normal: Vector3 = hit["normal"]
	_avoid_vec = (normal * 0.8 + Vector3.UP * 0.85).normalized()

func _trigger_post_shot_disengage() -> void:
	if randf() < 0.82:
		_state = AIState.EVADE_BREAK
		_state_timer = randf_range(2.2, 3.5)

func _process_attacks(delta: float, forward: Vector3) -> void:
	if _target_player != null and is_instance_valid(_target_player) and "is_taking_off" in _target_player and bool(_target_player.get("is_taking_off")):
		return
	if _boss_beam_state > 0:
		_update_boss_beam(delta)
		return

	if _burst_left > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_timer = 0.085
			_burst_left -= 1
			_spawn_crimson_bolt(forward)
			if _burst_left == 0:
				_trigger_post_shot_disengage()
		return

	if _charge_timer > 0.0:
		_charge_timer -= delta
		if visual:
			var amt: float = 1.0 - clampf(_charge_timer / maxf(_charge_max, 0.05), 0.0, 1.0)
			var cc := Color(1.0, 0.28, 0.15)
			if enemy_tier == 1:
				cc = Color(1.0, 0.72, 0.16)
			elif enemy_tier == 2:
				cc = Color(1.0, 0.50, 0.12)
			elif enemy_tier == 3:
				cc = Color(1.0, 0.16, 0.55)
			elif enemy_tier >= 8:
				cc = Color(0.55, 0.28, 1.0)
			elif enemy_tier >= 6:
				cc = Color(0.28, 0.85, 1.0)
			visual.set_charge_fx(amt, cc)
		if _charge_timer <= 0.0:
			if visual:
				visual.set_charge_fx(0.0)
			_execute_pending_attack(forward)
		return

	if _fire_timer > 0.0 or _state == AIState.EVADE_BREAK:
		return
	if _target_player == null or not is_instance_valid(_target_player):
		return
	if "dead" in _target_player and bool(_target_player.get("dead")):
		return

	var to_player: Vector3 = _target_player.global_position - global_position
	var dist: float = to_player.length()
	var max_range: float = 2900.0 if is_boss else 2250.0
	var min_fire_dist: float = 620.0 if is_boss else 460.0
	if dist > max_range or dist < min_fire_dist:
		return
	var aim_dir: Vector3 = to_player / dist
	var fov_deg: float = 48.0 if is_boss else 40.0
	if forward.dot(aim_dir) < cos(deg_to_rad(fov_deg)):
		return

	_fire_timer = _fire_interval + randf_range(-0.15, 0.25)
	_attack_index += 1

	if enemy_tier == 0:
		var pat0: int = _attack_index % 3
		if pat0 == 0:
			_pending_attack = 1
			_charge_max = 0.32
			_charge_timer = 0.32
		elif pat0 == 1:
			_burst_left = 4
			_burst_timer = 0.0
		else:
			_fire_tier0_seeker_pair()
			_trigger_post_shot_disengage()
	elif enemy_tier == 1:
		var pat1: int = _attack_index % 3
		if pat1 == 0:
			_pending_attack = 11
			_charge_max = 0.34
			_charge_timer = 0.34
		elif pat1 == 1:
			_fire_nave1_rail_lances()
			_trigger_post_shot_disengage()
		else:
			_pending_attack = 12
			_charge_max = 0.32
			_charge_timer = 0.32
	elif enemy_tier == 2:
		var pat: int = _attack_index % 4
		if pat == 0:
			_boss_beam_state = 1
			_boss_beam_timer = 0.72
			_boss_beam_target = _target_player.global_position
			_charge_max = 0.72
		elif pat == 1:
			_fire_jefe1_plasma_mortars()
			_trigger_post_shot_disengage()
		elif pat == 2:
			_fire_jefe1_broadside_wall()
			_trigger_post_shot_disengage()
		else:
			_fire_jefe1_homing_salvo()
			_trigger_post_shot_disengage()
	elif enemy_tier == 3:
		var pat: int = _attack_index % 4
		if pat == 0:
			_boss_beam_state = 1
			_boss_beam_timer = 0.62
			_boss_beam_target = _target_player.global_position
			_charge_max = 0.62
		elif pat == 1:
			_fire_jefe2_homing_swarm()
			_trigger_post_shot_disengage()
		elif pat == 2:
			_dash_timer = 1.1
			_fire_jefe2_hyper_lances()
			_trigger_post_shot_disengage()
		else:
			_fire_jefe2_spiral_nova()
			_trigger_post_shot_disengage()
	elif enemy_tier == 4:
		# L-19 Novi: abanico V de 3 tiros, ráfaga veloz y doble cañón
		var pat4: int = _attack_index % 3
		if pat4 == 0:
			_fire_l19_v_fan()
			_trigger_post_shot_disengage()
		elif pat4 == 1:
			_burst_left = 4
			_burst_timer = 0.0
		else:
			_pending_attack = 1
			_charge_max = 0.26
			_charge_timer = 0.26
	elif enemy_tier == 5:
		# L-39ZA Albatros: tijera convergente de 4 tiros, ráfaga de 5 y buscadores
		var pat5: int = _attack_index % 3
		if pat5 == 0:
			_fire_l39_scissor_bolts()
			_trigger_post_shot_disengage()
		elif pat5 == 1:
			_fire_tier0_seeker_pair()
			_trigger_post_shot_disengage()
		else:
			_burst_left = 5
			_burst_timer = 0.0
	elif enemy_tier == 6:
		# Sea Harrier FA2: especialista AIM-9L / AIM-120B (salva cuádruple de misiles)
		var pat6: int = _attack_index % 3
		if pat6 == 0:
			_fire_harrier_aim_quad()
			_trigger_post_shot_disengage()
		elif pat6 == 1:
			_fire_nave1_rail_lances()
			_trigger_post_shot_disengage()
		else:
			_pending_attack = 11
			_charge_max = 0.30
			_charge_timer = 0.30
	elif enemy_tier == 7:
		# Jaguar A: bombardeo pesado en racimo BGL-1000 y dispersión en X
		var pat7: int = _attack_index % 3
		if pat7 == 0:
			_fire_jaguar_bgl_cluster()
			_trigger_post_shot_disengage()
		elif pat7 == 1:
			_pending_attack = 11
			_charge_max = 0.32
			_charge_timer = 0.32
		else:
			_fire_nave1_rail_lances()
			_trigger_post_shot_disengage()
	elif enemy_tier == 8:
		# F-117 Nighthawk: lanzas francotirador de hipervelocidad y bombas de plasma
		var pat8: int = _attack_index % 3
		if pat8 == 0:
			_pending_attack = 81
			_charge_max = 0.34
			_charge_timer = 0.34
		elif pat8 == 1:
			_fire_f117_stealth_bombs()
			_trigger_post_shot_disengage()
		else:
			_fire_tier0_seeker_pair()
			_trigger_post_shot_disengage()
	else:
		# Stealth JJ-1: anillo Nova radial de 6 orbes, lanzas furtivas y enjambre
		var pat9: int = _attack_index % 4
		if pat9 == 0:
			_fire_jj1_nova_ring()
			_trigger_post_shot_disengage()
		elif pat9 == 1:
			_pending_attack = 81
			_charge_max = 0.26
			_charge_timer = 0.26
		elif pat9 == 2:
			_fire_tier0_seeker_pair()
			_trigger_post_shot_disengage()
		else:
			_pending_attack = 12
			_charge_max = 0.28
			_charge_timer = 0.28

func _execute_pending_attack(forward: Vector3) -> void:
	if _target_player == null or not is_instance_valid(_target_player) or _vfx_root == null:
		return
	if _pending_attack == 1:
		_dive_flare_timer = 0.75
		_spawn_crimson_bolt(forward, true)
	elif _pending_attack == 11:
		_fire_nave1_xwing_spread()
	elif _pending_attack == 12:
		_fire_nave1_plasma_orb()
	elif _pending_attack == 81:
		_fire_f117_sniper_lances()
	_pending_attack = -1
	_trigger_post_shot_disengage()

func _fire_l19_v_fan() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(), false)
	var lead: Vector3 = _lead_target_pos(510.0, 0.42)
	var base_dir: Vector3 = (lead - global_position).normalized()
	var r_v: Vector3 = global_transform.basis.x
	var sp: Vector3 = visual.nose_muzzle.global_position if visual else global_position
	for s in [-1.0, 0.0, 1.0]:
		var dir: Vector3 = (base_dir + r_v * (s * 0.065)).normalized()
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(sp + r_v * (s * 2.5), dir, 510.0, _target_player, 9.5, Color(1.65, 0.42, 0.18), 1.30, 1.0)

func _fire_l39_scissor_bolts() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(), true)
	var lead: Vector3 = _lead_target_pos(525.0, 0.45)
	var r_v: Vector3 = global_transform.basis.x
	var u_v: Vector3 = global_transform.basis.y
	var corners := [Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1)]
	for c in corners:
		var sp: Vector3 = global_position + r_v * (c.x * 6.5) + u_v * (c.y * 2.4)
		var aim: Vector3 = lead + r_v * (-c.x * 4.0) + u_v * (-c.y * 2.0)
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(sp, (aim - sp).normalized(), 525.0, _target_player, 10.5, Color(1.65, 0.25, 0.48), 1.40, 1.05)

func _fire_harrier_aim_quad() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_homing(_enemy_audio_atten(), true)
	var r_v: Vector3 = global_transform.basis.x
	var u_v: Vector3 = global_transform.basis.y
	var fwd: Vector3 = -global_transform.basis.z
	var dirs := [
		(fwd - r_v * 0.48 + u_v * 0.22).normalized(),
		(fwd + r_v * 0.48 + u_v * 0.22).normalized(),
		(fwd - r_v * 0.30 - u_v * 0.18).normalized(),
		(fwd + r_v * 0.30 - u_v * 0.18).normalized()
	]
	for idx in range(4):
		var side: float = -1.0 if idx % 2 == 0 else 1.0
		var sp: Vector3 = global_position + r_v * (side * (6.5 + float(idx / 2) * 2.5))
		var rib := LaserPulse.acquire(_vfx_root)
		rib.setup_enemy_homing_ribbon(sp, dirs[idx], 415.0, _target_player, 11.5, _vfx_root, Color(0.28, 0.88, 1.0, 0.98))

func _fire_jaguar_bgl_cluster() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(), true)
	var lead: Vector3 = _lead_target_pos(365.0, 0.46)
	var r_v: Vector3 = global_transform.basis.x
	for s in [-1.0, 0.0, 1.0]:
		var sp: Vector3 = global_position + r_v * (s * 5.0) + Vector3(0.0, -2.0, 0.0)
		var dir: Vector3 = ((lead + r_v * (s * 24.0) + Vector3(0.0, 18.0, 0.0)) - sp).normalized()
		var orb := LaserPulse.acquire(_vfx_root)
		orb.setup_enemy_orb(sp, dir, 365.0, _target_player, 15.0, _vfx_root, Color(1.65, 0.72, 0.14), 1.30, -45.0)

func _fire_f117_sniper_lances() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(), true)
	var lead: Vector3 = _lead_target_pos(680.0, 0.52)
	var r_v: Vector3 = global_transform.basis.x
	for s in [-1.0, 1.0]:
		var sp: Vector3 = global_position + r_v * (s * 5.2)
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(sp, (lead - sp).normalized(), 680.0, _target_player, 16.0, Color(1.15, 0.32, 1.85), 2.35, 1.25)

func _fire_f117_stealth_bombs() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(), false)
	var lead: Vector3 = _lead_target_pos(390.0, 0.45)
	var r_v: Vector3 = global_transform.basis.x
	for s in [-1.0, 1.0]:
		var sp: Vector3 = global_position + r_v * (s * 4.5)
		var orb := LaserPulse.acquire(_vfx_root)
		orb.setup_enemy_orb(sp, (lead - sp).normalized(), 390.0, _target_player, 17.5, _vfx_root, Color(0.95, 0.25, 1.75), 1.40, 0.0)

func _fire_jj1_nova_ring() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(), true)
	var lead: Vector3 = _lead_target_pos(380.0, 0.42)
	var center_dir: Vector3 = (lead - global_position).normalized()
	var r_v: Vector3 = global_transform.basis.x
	var u_v: Vector3 = global_transform.basis.y
	for i in range(6):
		var ang: float = float(i) * (TAU / 6.0)
		var ring_off: Vector3 = r_v * cos(ang) + u_v * sin(ang)
		var sp: Vector3 = global_position + ring_off * 6.5
		var dir: Vector3 = (center_dir + ring_off * 0.085).normalized()
		var orb := LaserPulse.acquire(_vfx_root)
		orb.setup_enemy_orb(sp, dir, 380.0, _target_player, 14.5, _vfx_root, Color(1.45, 0.22, 1.65), 1.15, 0.0)

func _lead_target_pos(speed: float, lead_scale: float = 0.34) -> Vector3:
	var p_pos: Vector3 = _target_player.global_position
	var p_vel: Vector3 = _target_player.get("velocity") if "velocity" in _target_player else Vector3.ZERO
	var dist: float = global_position.distance_to(p_pos)
	return p_pos + p_vel * clampf(dist / speed, 0.05, 1.2) * lead_scale

func _enemy_audio_atten(max_dist: float = 2800.0) -> float:
	if _target_player == null or not is_instance_valid(_target_player):
		return 0.5
	return clampf(1.0 - global_position.distance_to(_target_player.global_position) / max_dist, 0.25, 1.0)

func _spawn_crimson_bolt(_forward: Vector3, twin: bool = false) -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(), twin)
	var lead: Vector3 = _lead_target_pos(530.0 if twin else 485.0, 0.45)
	var col := Color(1.65, 0.25, 0.16)
	if twin and visual != null:
		for sp in [visual.left_gun_muzzle.global_position, visual.right_gun_muzzle.global_position]:
			var bolt := LaserPulse.acquire(_vfx_root)
			bolt.setup_enemy_bolt(sp, (lead - sp).normalized(), 530.0, _target_player, 11.5, col, 1.45, 1.15)
	else:
		var sp: Vector3 = visual.nose_muzzle.global_position if visual else global_position
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(sp, (lead - sp).normalized(), 485.0, _target_player, 10.0, col, 1.15, 1.0)

func _fire_tier0_seeker_pair() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_homing(_enemy_audio_atten(), false)
	var r_v: Vector3 = global_transform.basis.x
	var u_v: Vector3 = global_transform.basis.y
	var fwd: Vector3 = -global_transform.basis.z
	for s in [-1.0, 1.0]:
		var dir: Vector3 = (fwd + r_v * (s * 0.45) + u_v * 0.18).normalized()
		var sp: Vector3 = global_position + r_v * (s * 7.5)
		var rib := LaserPulse.acquire(_vfx_root)
		rib.setup_enemy_homing_ribbon(sp, dir, 385.0, _target_player, 11.0, _vfx_root, Color(1.0, 0.28, 0.14, 0.98))

func _fire_nave1_rail_lances() -> void:
	if _vfx_root == null:
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(), false)
	var lead: Vector3 = _lead_target_pos(540.0, 0.48)
	var col := Color(1.65, 1.12, 0.18)
	var origins := [visual.left_gun_muzzle.global_position, visual.right_gun_muzzle.global_position] if visual else [global_position]
	for sp in origins:
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(sp, (lead - sp).normalized(), 540.0, _target_player, 13.5, col, 2.1, 1.15)

func _fire_nave1_xwing_spread() -> void:
	if _vfx_root == null:
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(), false)
	var lead: Vector3 = _lead_target_pos(440.0, 0.44)
	var col := Color(1.65, 0.95, 0.16)
	var center_dir: Vector3 = (lead - global_position).normalized()
	var r_v: Vector3 = global_transform.basis.x
	var u_v: Vector3 = global_transform.basis.y
	var offsets := [
		Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0)
	]
	for idx in range(offsets.size()):
		var off2: Vector2 = offsets[idx]
		var sp: Vector3 = global_position + r_v * (off2.x * 8.0) + u_v * (off2.y * 4.5)
		var dir: Vector3 = (center_dir + r_v * (off2.x * 0.055) + u_v * (off2.y * 0.045)).normalized()
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(sp, dir, 440.0, _target_player, 10.5, col, 1.5, 1.0)

func _fire_nave1_plasma_orb() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(), false)
	var lead: Vector3 = _lead_target_pos(350.0, 0.45)
	var sp_base: Vector3 = visual.nose_muzzle.global_position if visual else global_position
	var orb := LaserPulse.acquire(_vfx_root)
	orb.setup_enemy_orb(sp_base, (lead - sp_base).normalized(), 350.0, _target_player, 16.0, _vfx_root, Color(1.65, 0.86, 0.18), 1.25, 0.0)
	var b_lead: Vector3 = _lead_target_pos(460.0, 0.45)
	var col := Color(1.65, 1.05, 0.18)
	var wings := [visual.left_gun_muzzle.global_position, visual.right_gun_muzzle.global_position] if visual else [global_position]
	for sp in wings:
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(sp, (b_lead - sp).normalized(), 460.0, _target_player, 9.5, col, 1.4, 0.95)

func _fire_jefe1_plasma_mortars() -> void:
	if _vfx_root == null:
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(3600.0), true)
	var lead: Vector3 = _lead_target_pos(350.0, 0.48)
	var sp_base: Vector3 = visual.nose_muzzle.global_position if visual else global_position
	var base_dir: Vector3 = (lead - sp_base).normalized()
	var r_v: Vector3 = global_transform.basis.x
	for s in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		var orb := LaserPulse.acquire(_vfx_root)
		var d: Vector3 = (base_dir + r_v * (s * 0.085)).normalized()
		orb.setup_enemy_orb(sp_base + r_v * (s * 12.0), d, 350.0, _target_player, 20.0, _vfx_root, Color(1.55, 0.34, 0.88), 1.35, 0.0)

func _fire_jefe1_broadside_wall() -> void:
	if _vfx_root == null:
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(3600.0), true)
	var lead: Vector3 = _lead_target_pos(440.0, 0.46)
	var sp_base: Vector3 = visual.nose_muzzle.global_position if visual else global_position
	var base_dir: Vector3 = (lead - sp_base).normalized()
	var r_v: Vector3 = global_transform.basis.x
	var u_v: Vector3 = global_transform.basis.y
	for i in range(9):
		var s: float = float(i) - 4.0
		var bolt := LaserPulse.acquire(_vfx_root)
		var d: Vector3 = (base_dir + r_v * (s * 0.05)).normalized()
		bolt.setup_enemy_bolt(sp_base + r_v * (s * 6.5), d, 440.0, _target_player, 14.5, Color(1.65, 0.48, 0.14), 1.55, 1.25)
	for ys in [-1.0, 1.0]:
		var bolt_v := LaserPulse.acquire(_vfx_root)
		var d_v: Vector3 = (base_dir + u_v * (ys * 0.05)).normalized()
		bolt_v.setup_enemy_bolt(sp_base + u_v * (ys * 7.0), d_v, 440.0, _target_player, 14.5, Color(1.65, 0.58, 0.16), 1.55, 1.25)

func _fire_jefe1_homing_salvo() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_homing(_enemy_audio_atten(3600.0), true)
	var r_v: Vector3 = global_transform.basis.x
	var u_v: Vector3 = global_transform.basis.y
	var fwd: Vector3 = -global_transform.basis.z
	var dirs := [
		(fwd - r_v * 0.60 + u_v * 0.30).normalized(),
		(fwd + r_v * 0.60 + u_v * 0.30).normalized(),
		(fwd - r_v * 0.50 - u_v * 0.25).normalized(),
		(fwd + r_v * 0.50 - u_v * 0.25).normalized()
	]
	for d in dirs:
		var rib := LaserPulse.acquire(_vfx_root)
		rib.setup_enemy_homing_ribbon(global_position + d * 10.0, d, 395.0, _target_player, 16.0, _vfx_root, Color(1.0, 0.55, 0.12, 0.98))
	var lead: Vector3 = _lead_target_pos(470.0, 0.46)
	var sp_base: Vector3 = visual.nose_muzzle.global_position if visual else global_position
	for s in [-1.0, 1.0]:
		var bolt := LaserPulse.acquire(_vfx_root)
		var sp: Vector3 = sp_base + r_v * (s * 12.0)
		bolt.setup_enemy_bolt(sp, (lead - sp).normalized(), 470.0, _target_player, 13.0, Color(1.65, 0.52, 0.16), 1.6, 1.2)

func _fire_jefe2_homing_swarm() -> void:
	if _vfx_root == null:
		return
	AudioManager.play_enemy_homing(_enemy_audio_atten(3600.0), true)
	var r_v: Vector3 = global_transform.basis.x
	var u_v: Vector3 = global_transform.basis.y
	var fwd: Vector3 = -global_transform.basis.z
	var dirs := [
		(fwd - r_v * 0.55 + u_v * 0.35).normalized(),
		(fwd + r_v * 0.55 + u_v * 0.35).normalized(),
		(fwd - r_v * 0.48 - u_v * 0.25).normalized(),
		(fwd + r_v * 0.48 - u_v * 0.25).normalized(),
		(fwd + u_v * 0.58).normalized(),
		(fwd - u_v * 0.48).normalized()
	]
	for d in dirs:
		var rib := LaserPulse.acquire(_vfx_root)
		rib.setup_enemy_homing_ribbon(global_position + d * 6.0, d, 430.0, _target_player, 16.5, _vfx_root, Color(1.0, 0.14, 0.55, 0.98))

func _fire_jefe2_hyper_lances() -> void:
	if _vfx_root == null:
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(3600.0), true)
	var lead: Vector3 = _lead_target_pos(610.0, 0.50)
	var col := Color(1.60, 0.18, 0.72)
	var origins := [visual.left_gun_muzzle.global_position, visual.right_gun_muzzle.global_position, visual.nose_muzzle.global_position] if visual else [global_position]
	for sp in origins:
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(sp, (lead - sp).normalized(), 610.0, _target_player, 16.0, col, 2.2, 1.2)

func _fire_jefe2_spiral_nova() -> void:
	if _vfx_root == null or _target_player == null or not is_instance_valid(_target_player):
		return
	AudioManager.play_enemy_laser(_enemy_audio_atten(3600.0), true)
	var lead: Vector3 = _lead_target_pos(490.0, 0.48)
	var sp_base: Vector3 = visual.nose_muzzle.global_position if visual else global_position
	var base_dir: Vector3 = (lead - sp_base).normalized()
	var r_v: Vector3 = global_transform.basis.x
	var u_v: Vector3 = global_transform.basis.y
	for i in range(6):
		var ang: float = (float(i) / 6.0) * TAU
		var d: Vector3 = (base_dir + r_v * (cos(ang) * 0.085) + u_v * (sin(ang) * 0.085)).normalized()
		var bolt := LaserPulse.acquire(_vfx_root)
		bolt.setup_enemy_bolt(sp_base + r_v * (cos(ang) * 7.0) + u_v * (sin(ang) * 7.0), d, 490.0, _target_player, 13.0, Color(1.65, 0.16, 0.58), 1.55, 1.15)
	for s in [-1.0, 1.0]:
		var orb := LaserPulse.acquire(_vfx_root)
		var od: Vector3 = (base_dir + r_v * (s * 0.075)).normalized()
		orb.setup_enemy_orb(sp_base + r_v * (s * 10.0), od, 390.0, _target_player, 17.5, _vfx_root, Color(1.65, 0.18, 0.65), 1.15, 0.0)

func _update_boss_beam(delta: float) -> void:
	if _target_player == null or not is_instance_valid(_target_player) or ("dead" in _target_player and bool(_target_player.get("dead"))):
		_hide_boss_beam()
		return
	var muzzle: Vector3 = visual.nose_muzzle.global_position if visual else global_position
	_boss_beam_timer -= delta
	if _boss_beam_state == 1:
		var ch_u: float = 1.0 - clampf(_boss_beam_timer / maxf(_charge_max, 0.05), 0.0, 1.0)
		if visual:
			var cc := Color(1.0, 0.55, 0.15) if enemy_tier == 2 else Color(1.0, 0.16, 0.42)
			visual.set_charge_fx(ch_u, cc)
		_boss_beam_target = _boss_beam_target.lerp(_target_player.global_position, 1.0 - exp(-3.6 * delta))
		var b_dir: Vector3 = (_boss_beam_target - muzzle).normalized()
		var reach: float = 2200.0 if enemy_tier == 2 else 2300.0
		_align_boss_beam(_boss_beam_core, muzzle, b_dir, reach, Vector3(0.22, reach, 0.22))
		_boss_beam_core.visible = true
		if _boss_beam_sheath != null:
			_boss_beam_sheath.visible = false
		if _boss_beam_timer <= 0.0:
			if visual:
				visual.set_charge_fx(0.0)
			_boss_beam_state = 2
			_boss_beam_timer = 1.35
	else:
		AudioManager.keep_enemy_beam_alive(0.85)
		_boss_beam_target = _boss_beam_target.lerp(_target_player.global_position, 1.0 - exp(-3.4 * delta))
		var b_dir: Vector3 = (_boss_beam_target - muzzle).normalized()
		var beam_len: float = 2200.0 if enemy_tier == 2 else 2300.0
		var world_3d: World3D = get_world_3d()
		if world_3d != null:
			if _beam_ray_q == null:
				_beam_ray_q = PhysicsRayQueryParameters3D.new()
				_beam_ray_q.collision_mask = GameConstants.LAYER_WORLD
			_beam_ray_q.from = muzzle
			_beam_ray_q.to = muzzle + b_dir * beam_len
			var w_hit := world_3d.direct_space_state.intersect_ray(_beam_ray_q)
			if not w_hit.is_empty():
				var w_pos: Vector3 = w_hit["position"]
				var w_nrm: Vector3 = w_hit["normal"]
				beam_len = clampf(muzzle.distance_to(w_pos), 12.0, beam_len)
				var w_col: Object = w_hit["collider"]
				var hit_p_idx: int = -1
				var skip_scorch: bool = false
				if w_col != null and w_col.has_meta(&"pillar_index") and MapGenerator.active_instance != null:
					hit_p_idx = int(w_col.get_meta(&"pillar_index"))
					var p_res: Dictionary = MapGenerator.active_instance.damage_pillar(hit_p_idx, 135.0 * delta, w_pos, false)
					skip_scorch = bool(p_res.get("destroyed", false))
				var now_ms_b: int = Time.get_ticks_msec()
				if now_ms_b - _beam_pillar_vfx_ms >= 105 and _vfx_root != null and is_instance_valid(_vfx_root):
					_beam_pillar_vfx_ms = now_ms_b
					if not skip_scorch:
						var crater := DestructionVFX.create_scorch(w_pos, w_nrm, randf_range(18.0, 26.0), 18.0, 1.4, 1, hit_p_idx)
						_vfx_root.add_child(crater)
					var erup := DestructionVFX.create_impact_eruption(w_pos, w_nrm, 1.15)
					_vfx_root.add_child(erup)
		_align_boss_beam(_boss_beam_core, muzzle, b_dir, beam_len, Vector3(1.0, beam_len, 1.0))
		if _boss_beam_sheath != null:
			_boss_beam_sheath.visible = true
			_align_boss_beam(_boss_beam_sheath, muzzle, b_dir, beam_len, Vector3(1.15, beam_len, 1.15))

		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(_target_player.global_position, muzzle, muzzle + b_dir * beam_len)
		var hit_rad: float = 15.0 if enemy_tier == 2 else 11.0
		if closest.distance_to(_target_player.global_position) <= hit_rad:
			if _target_player.has_method("apply_damage"):
				_target_player.call("apply_damage", (80.0 if enemy_tier == 2 else 90.0) * delta, closest)
		if _boss_beam_timer <= 0.0:
			_hide_boss_beam()
			_trigger_post_shot_disengage()

func _align_boss_beam(mesh_node: MeshInstance3D, start_pos: Vector3, dir: Vector3, length: float, sc: Vector3) -> void:
	if mesh_node == null:
		return
	var mid: Vector3 = start_pos + dir * (length * 0.5)
	var up_ref: Vector3 = Vector3.FORWARD if absf(dir.y) > 0.96 else Vector3.UP
	var look_b := Basis.looking_at(dir, up_ref)
	mesh_node.global_transform = Transform3D(look_b * Basis(Vector3.RIGHT, PI * 0.5), mid)
	mesh_node.scale = sc

func _hide_boss_beam() -> void:
	_boss_beam_state = 0
	if visual:
		visual.set_charge_fx(0.0)
	if _boss_beam_core != null:
		_boss_beam_core.visible = false
	if _boss_beam_sheath != null:
		_boss_beam_sheath.visible = false

func take_damage(amount: float, from_mega: bool, hit_pos: Vector3) -> bool:
	if _dead:
		return false
	hp -= amount
	if hp > 0.0 and _vfx_root != null and is_instance_valid(_vfx_root):
		var now_ms: int = Time.get_ticks_msec()
		var min_gap: int = 55 if from_mega else 20
		if now_ms - _last_impact_ms >= min_gap:
			_last_impact_ms = now_ms
			var blast := ExplosionVFX.new()
			_vfx_root.add_child(blast)
			blast.setup_impact_blast(hit_pos, 1.45 if is_boss else 0.95)
	if hp <= 0.0:
		_dead = true
		_hide_boss_beam()
		remove_from_group(&"enemies")
		for cs in _hull_col_shapes:
			cs.disabled = true
		if _hull_body != null:
			_hull_body.collision_layer = 0
		if _vfx_root:
			if is_boss:
				for i in range(4):
					var off := Vector3(randf_range(-14.0, 14.0), randf_range(-8.0, 8.0), randf_range(-18.0, 18.0))
					var exp_vfx := ExplosionVFX.new()
					_vfx_root.add_child(exp_vfx)
					exp_vfx.setup(global_position + off, true)
			else:
				var exp_vfx := ExplosionVFX.new()
				_vfx_root.add_child(exp_vfx)
				exp_vfx.setup(global_position, from_mega)
		destroyed.emit(self, from_mega, global_position, enemy_tier, score_value)
		queue_free()
		return true
	return false
