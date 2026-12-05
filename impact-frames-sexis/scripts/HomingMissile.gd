class_name HomingMissile
extends Node3D

const FADE_DURATION: float = 0.22
const SUBSTEPS: int = 1

static var _last_spark_ms: int = 0

static func warm_cache() -> void:
	RibbonTrail.get_shared_soft_material()

var target: Node3D
var damage: float = 24.0

var _owner_player: PlayerJet
var _vfx_root: Node3D
var _beam_trail: RibbonTrail
var _ray_q: PhysicsRayQueryParameters3D

var _radial_dir: Vector3 = Vector3.UP
var _back_dir: Vector3 = Vector3.BACK
var _inherit_vel: Vector3 = Vector3.ZERO
var _last_player_pos: Vector3 = Vector3.ZERO
var _fallback_aim_point: Vector3 = Vector3.ZERO
var _fallback_aim_dir: Vector3 = Vector3.FORWARD
var _has_fallback_aim: bool = false
var _vel: Vector3 = Vector3.FORWARD * 270.0
var _age: float = 0.0
var _max_lifetime: float = 6.5
var _detonated: bool = false
var _fade_timer: float = FADE_DURATION

func setup_zoe(start_pos: Vector3, radial_dir: Vector3, inherit_vel: Vector3, locked_target: Node3D, player: PlayerJet, vfx_root: Node3D, back_dir: Vector3 = Vector3.ZERO, fallback_aim_pt: Vector3 = Vector3.ZERO) -> void:
	warm_cache()
	position = start_pos
	_radial_dir = radial_dir.normalized()
	if _radial_dir.length_squared() < 0.001:
		_radial_dir = Vector3.UP
	_inherit_vel = inherit_vel
	if player != null and is_instance_valid(player):
		_last_player_pos = player.global_position
	if back_dir.length_squared() > 0.001:
		_back_dir = back_dir.normalized()
	elif _inherit_vel.length_squared() > 0.001:
		_back_dir = -_inherit_vel.normalized()
	else:
		_back_dir = Vector3.BACK
	_vel = _inherit_vel + _radial_dir * 88.0 + _back_dir * 12.0

	var init_dir: Vector3 = _vel.normalized() if _vel.length_squared() > 0.001 else Vector3.FORWARD
	var safe_up: Vector3 = Vector3.UP if absf(init_dir.y) < 0.96 else Vector3.RIGHT
	basis = Basis.looking_at(init_dir, safe_up)

	target = locked_target
	_owner_player = player
	_vfx_root = vfx_root
	if target == null:
		_has_fallback_aim = true
		_max_lifetime = 2.4
		_fallback_aim_dir = (-_back_dir).normalized()
		_fallback_aim_point = fallback_aim_pt if fallback_aim_pt != Vector3.ZERO else (start_pos + _fallback_aim_dir * 950.0)

	_ray_q = PhysicsRayQueryParameters3D.new()
	_ray_q.collision_mask = GameConstants.LAYER_WORLD | GameConstants.LAYER_ENEMY

	# Pure finite-length Z.O.E. blue laser line (no missile head sphere)
	_beam_trail = RibbonTrail.new()
	_beam_trail.max_points = 26
	_beam_trail.min_step_dist = 1.0
	_beam_trail.max_trail_length = 52.0
	_beam_trail.base_width = 0.82
	_beam_trail.trail_color = Color(0.12, 0.62, 1.0, 0.98)
	_beam_trail.billboard_to_camera = true
	_beam_trail.double_cross = false
	_beam_trail.beam_mode = true
	_beam_trail.soft_feather = 2.3
	add_child(_beam_trail)

	_beam_trail.add_point(start_pos, basis.x, basis.y, false)

func _physics_process(delta: float) -> void:
	if _detonated:
		_fade_timer -= delta
		var fade_t: float = clampf(_fade_timer / FADE_DURATION, 0.0, 1.0)
		if _beam_trail:
			_beam_trail.set_fade(fade_t)
			_beam_trail.set_retract(1.0 - fade_t)
		if _fade_timer <= 0.0:
			queue_free()
		return

	if (target == null or not is_instance_valid(target)) and not _has_fallback_aim:
		target = _find_nearest_enemy()

	var sub_dt: float = delta / float(SUBSTEPS)
	var world_3d: World3D = get_world_3d()
	var space: PhysicsDirectSpaceState3D = world_3d.direct_space_state if world_3d != null else null
	var cached_enemies: Array = get_tree().get_nodes_in_group(&"enemies")

	var frame_player_delta := Vector3.ZERO
	var p_vel: Vector3 = _inherit_vel
	if _owner_player != null and is_instance_valid(_owner_player):
		frame_player_delta = _owner_player.global_position - _last_player_pos
		_last_player_pos = _owner_player.global_position
		p_vel = _owner_player.velocity
	var sub_player_delta: Vector3 = frame_player_delta / float(SUBSTEPS)

	for _s in range(SUBSTEPS):
		_age += sub_dt
		if _age >= _max_lifetime:
			_detonate(global_position, Vector3.UP, false, false, false)
			return

		var prev_pos: Vector3 = global_position
		var next_pos: Vector3
		var vel_dir: Vector3

		if _age < 0.15:
			# Stage 1: Jet-attached rear-back radial starburst right in front of camera
			prev_pos += sub_player_delta
			global_position = prev_pos
			if _beam_trail and sub_player_delta.length_squared() > 0.0:
				_beam_trail.translate_points(sub_player_delta)
			var burst_local: Vector3 = _radial_dir * 88.0 + _back_dir * 12.0
			next_pos = prev_pos + burst_local * sub_dt
			_vel = p_vel + burst_local
			vel_dir = _vel.normalized() if _vel.length_squared() > 0.001 else Vector3.FORWARD
		else:
			var desired_vel: Vector3
			var steer_rate: float
			var fwd_fallback: Vector3 = _vel.normalized() if _vel.length_squared() > 0.001 else Vector3.FORWARD

			if _age < 0.28:
				# Stage 2: Detach & tight Z.O.E. fish-hook snap-turn forward
				var hook_t: float = (_age - 0.15) / 0.13
				var target_speed: float = lerpf(360.0, 1120.0, hook_t)
				var aim_pt: Vector3
				if target != null and is_instance_valid(target):
					aim_pt = target.global_position + _radial_dir * (18.0 * (1.0 - hook_t))
				elif _has_fallback_aim:
					aim_pt = _fallback_aim_point + _radial_dir * (18.0 * (1.0 - hook_t))
				else:
					aim_pt = global_position + fwd_fallback * 100.0
				var to_aim: Vector3 = aim_pt - global_position
				var dir: Vector3 = to_aim.normalized() if to_aim.length_squared() > 0.001 else (_fallback_aim_dir if _has_fallback_aim else fwd_fallback)
				desired_vel = dir * target_speed
				steer_rate = 26.0
			else:
				# Stage 3: Blazing straight crisscrossing laser lance
				var dir: Vector3
				if target != null and is_instance_valid(target):
					var to_t: Vector3 = target.global_position - global_position
					dir = to_t.normalized() if to_t.length_squared() > 0.001 else fwd_fallback
				elif _has_fallback_aim:
					var to_fb: Vector3 = _fallback_aim_point - global_position
					if to_fb.dot(_fallback_aim_dir) > 40.0 and to_fb.length_squared() > 0.001:
						dir = to_fb.normalized()
					else:
						dir = _fallback_aim_dir
				else:
					dir = fwd_fallback
				desired_vel = dir * 1280.0
				steer_rate = 38.0

			_vel = _vel.lerp(desired_vel, 1.0 - exp(-steer_rate * sub_dt))
			vel_dir = _vel.normalized() if _vel.length_squared() > 0.001 else Vector3.FORWARD
			next_pos = prev_pos + _vel * sub_dt

		var safe_up: Vector3 = Vector3.UP if absf(vel_dir.y) < 0.96 else Vector3.RIGHT
		var step_basis: Basis = Basis.looking_at(vel_dir, safe_up)

		var hit_via_ray := false
		if space != null:
			if _ray_q == null:
				_ray_q = PhysicsRayQueryParameters3D.new()
				_ray_q.collision_mask = GameConstants.LAYER_WORLD | GameConstants.LAYER_ENEMY
			_ray_q.from = prev_pos
			_ray_q.to = next_pos
			var ray_hit := space.intersect_ray(_ray_q)
			if not ray_hit.is_empty():
				hit_via_ray = true
				var col: Object = ray_hit["collider"]
				var hit_pos: Vector3 = ray_hit["position"]
				if col != null and col.has_meta(&"hex_shield"):
					global_position = hit_pos
					global_basis = step_basis
					if _beam_trail:
						_beam_trail.add_point(hit_pos, step_basis.x, step_basis.y, false, true)
					var b_owner: Node = col.get_meta(&"boss_owner")
					var s_idx: int = int(col.get_meta(&"shield_idx"))
					if is_instance_valid(b_owner) and b_owner.has_method("damage_hex_shield"):
						b_owner.call("damage_hex_shield", s_idx, damage, hit_pos)
					_detonate(hit_pos, Vector3.UP, false, false, false)
					return

				var hit_enemy_ray: Node3D = _check_enemy_collision(prev_pos, hit_pos, cached_enemies)
				if hit_enemy_ray == null and col != null and col.has_meta(&"enemy_owner"):
					var e_own: Node = col.get_meta(&"enemy_owner")
					if is_instance_valid(e_own) and e_own is Node3D:
						hit_enemy_ray = e_own as Node3D

				if hit_enemy_ray != null:
					var e_pos: Vector3 = hit_enemy_ray.global_position
					var impact_pos: Vector3 = hit_pos if (col != null and col.has_meta(&"enemy_owner")) else e_pos
					var pierce_pos: Vector3 = impact_pos + vel_dir * 16.0
					global_position = pierce_pos
					global_basis = step_basis
					if _beam_trail:
						_beam_trail.add_point(impact_pos, step_basis.x, step_basis.y, false, true)
						_beam_trail.add_point(pierce_pos, step_basis.x, step_basis.y, false, true)
					var killed_ray: bool = false
					if hit_enemy_ray.has_method("take_damage"):
						killed_ray = hit_enemy_ray.call("take_damage", damage, false, impact_pos)
						if _owner_player != null and is_instance_valid(_owner_player):
							_owner_player.notify_missile_hit(hit_enemy_ray, killed_ray, impact_pos)
					_apply_splash_damage(impact_pos, hit_enemy_ray, cached_enemies)
					_detonate(impact_pos, Vector3.UP, true, false, killed_ray)
					return

				var w_normal: Vector3 = ray_hit["normal"]
				global_position = hit_pos
				global_basis = step_basis
				if _beam_trail:
					_beam_trail.add_point(hit_pos, step_basis.x, step_basis.y, false, true)
				var hit_p_idx: int = -1
				if _owner_player != null and is_instance_valid(_owner_player) and col != null and col.has_meta(&"pillar_index"):
					hit_p_idx = int(col.get_meta(&"pillar_index"))
					_owner_player.notify_missile_pillar_hit(hit_p_idx, 28.0, hit_pos)
					if MapGenerator.active_instance != null and hit_p_idx >= 0 and hit_p_idx < MapGenerator.active_instance.pillars_data.size() and bool(MapGenerator.active_instance.pillars_data[hit_p_idx]["destroyed"]):
						_detonate(hit_pos, w_normal, false, true, false, -2)
						return
				_detonate(hit_pos, w_normal, false, true, false, hit_p_idx)
				return

		if not hit_via_ray:
			var hit_enemy: Node3D = _check_enemy_collision(prev_pos, next_pos, cached_enemies)
			if hit_enemy != null:
				var hit_pos: Vector3 = hit_enemy.global_position
				var pierce_pos: Vector3 = hit_pos + vel_dir * 16.0
				global_position = pierce_pos
				global_basis = step_basis
				if _beam_trail:
					_beam_trail.add_point(hit_pos, step_basis.x, step_basis.y, false, true)
					_beam_trail.add_point(pierce_pos, step_basis.x, step_basis.y, false, true)
				var killed: bool = false
				if hit_enemy.has_method("take_damage"):
					killed = hit_enemy.call("take_damage", damage, false, hit_pos)
					if _owner_player != null and is_instance_valid(_owner_player):
						_owner_player.notify_missile_hit(hit_enemy, killed, hit_pos)
				_apply_splash_damage(hit_pos, hit_enemy, cached_enemies)
				_detonate(hit_pos, Vector3.UP, true, false, killed)
				return

		global_position = next_pos
		global_basis = step_basis
		if _beam_trail:
			_beam_trail.add_point(next_pos, step_basis.x, step_basis.y, false)

func _check_enemy_collision(a: Vector3, b: Vector3, cached_enemies: Array = []) -> Node3D:
	if target != null and is_instance_valid(target):
		var tr: float = maxf(12.5, float(target.get("hit_radius")) * 0.85) if "hit_radius" in target else 12.5
		if _closest_point_segment_dist(a, b, target.global_position) <= tr:
			return target
	var enemies: Array = cached_enemies if not cached_enemies.is_empty() else get_tree().get_nodes_in_group(&"enemies")
	for node in enemies:
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var enemy := node as Node3D
		var er: float = maxf(9.5, float(enemy.get("hit_radius")) * 0.80) if "hit_radius" in enemy else 9.5
		if _closest_point_segment_dist(a, b, enemy.global_position) <= er:
			return enemy
	return null

func _find_nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_d2: float = INF
	var enemies := get_tree().get_nodes_in_group(&"enemies")
	for node in enemies:
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var enemy := node as Node3D
		var d2: float = global_position.distance_squared_to(enemy.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = enemy
	return best

func _apply_splash_damage(pos: Vector3, exclude_enemy: Node3D, cached_enemies: Array) -> void:
	for node in cached_enemies:
		if not is_instance_valid(node) or not (node is Node3D) or node == exclude_enemy:
			continue
		var enemy := node as Node3D
		if enemy.global_position.distance_to(pos) <= 26.0 and enemy.has_method("take_damage"):
			var k: bool = enemy.call("take_damage", 14.0, false, pos)
			if _owner_player != null and is_instance_valid(_owner_player):
				_owner_player.notify_missile_hit(enemy, k, enemy.global_position)

func _detonate(pos: Vector3, normal: Vector3, enemy_hit: bool, terrain_hit: bool = false, killed: bool = false, pillar_idx: int = -1) -> void:
	_detonated = true
	if _vfx_root and is_instance_valid(_vfx_root):
		if terrain_hit:
			var erup := DestructionVFX.create_impact_eruption(pos, normal, 1.2)
			_vfx_root.add_child(erup)
			if pillar_idx != -2:
				var scorch := DestructionVFX.create_scorch(pos, normal, randf_range(12.0, 17.0), 15.0, 1.3, 2, pillar_idx)
				_vfx_root.add_child(scorch)
		elif enemy_hit and killed:
			var exp_vfx := ExplosionVFX.new()
			_vfx_root.add_child(exp_vfx)
			exp_vfx.setup(pos, true)

func _closest_point_segment_dist(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab: Vector3 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)
