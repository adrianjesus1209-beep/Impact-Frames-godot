class_name ExplosionVFX
extends Node3D

const EXPLOSION_PLUME_SHADER: Shader = preload("res://shaders/explosion_plume.gdshader")
const MAX_ACTIVE_SPARKS: int = 7
const MAX_ACTIVE_IMPACTS: int = 9

static var _shared_blob_mesh: ArrayMesh
static var _shared_shard_mesh: ArrayMesh
static var _shared_streak_mesh: BoxMesh
static var _shared_spark_mat: StandardMaterial3D
static var _shared_shard_mat: StandardMaterial3D
static var _shared_warm_plume_mat: ShaderMaterial
static var _active_sparks: int = 0
static var _active_impacts: int = 0

static func _build_sculpted_blob_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 10
	var segs: int = 14
	var base_r: float = 1.65

	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for r in range(rings + 1):
		var v: float = float(r) / float(rings)
		var phi: float = v * PI
		var sp: float = sin(phi)
		var cp: float = cos(phi)
		for s in range(segs + 1):
			var u: float = float(s) / float(segs)
			var theta: float = u * TAU
			var dir := Vector3(sp * cos(theta), cp, sp * sin(theta))
			# Organic multi-lobe displacement baked directly into geometry
			var lump: float = 1.0 \
				+ 0.19 * sin(dir.x * 3.1 + dir.y * 2.4) * cos(dir.z * 2.9 - dir.x * 1.7) \
				+ 0.11 * sin(dir.y * 5.2 - dir.z * 4.4) * cos(dir.x * 4.7)
			verts.append(dir * (base_r * lump))
			uvs.append(Vector2(u, v))

	var stride: int = segs + 1
	for r in range(rings):
		for s in range(segs):
			var i0: int = r * stride + s
			var i1: int = i0 + 1
			var i2: int = (r + 1) * stride + s
			var i3: int = i2 + 1
			if r > 0:
				st.set_uv(uvs[i0]); st.add_vertex(verts[i0])
				st.set_uv(uvs[i1]); st.add_vertex(verts[i1])
				st.set_uv(uvs[i2]); st.add_vertex(verts[i2])
			if r < rings - 1:
				st.set_uv(uvs[i1]); st.add_vertex(verts[i1])
				st.set_uv(uvs[i3]); st.add_vertex(verts[i3])
				st.set_uv(uvs[i2]); st.add_vertex(verts[i2])

	st.generate_normals()
	return st.commit()

static func _build_jagged_shard_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 4
	var segs: int = 6
	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for r in range(rings + 1):
		var v: float = float(r) / float(rings)
		var phi: float = v * PI
		var sp: float = sin(phi)
		var cp: float = cos(phi)
		for s in range(segs + 1):
			var u: float = float(s) / float(segs)
			var theta: float = u * TAU
			var dir := Vector3(sp * cos(theta), cp, sp * sin(theta))
			var jag: float = 0.65 + 0.55 * absf(sin(dir.x * 4.3 + dir.z * 3.7) * cos(dir.y * 5.1))
			verts.append(Vector3(dir.x * 1.3 * jag, dir.y * 0.72 * jag, dir.z * 1.05 * jag))
			uvs.append(Vector2(u, v))

	var stride: int = segs + 1
	for r in range(rings):
		for s in range(segs):
			var i0: int = r * stride + s
			var i1: int = i0 + 1
			var i2: int = (r + 1) * stride + s
			var i3: int = i2 + 1
			if r > 0:
				st.set_uv(uvs[i0]); st.add_vertex(verts[i0])
				st.set_uv(uvs[i1]); st.add_vertex(verts[i1])
				st.set_uv(uvs[i2]); st.add_vertex(verts[i2])
			if r < rings - 1:
				st.set_uv(uvs[i1]); st.add_vertex(verts[i1])
				st.set_uv(uvs[i3]); st.add_vertex(verts[i3])
				st.set_uv(uvs[i2]); st.add_vertex(verts[i2])

	st.generate_normals()
	return st.commit()

static func warm_cache() -> void:
	if _shared_blob_mesh == null:
		_shared_blob_mesh = _build_sculpted_blob_mesh()
	if _shared_shard_mesh == null:
		_shared_shard_mesh = _build_jagged_shard_mesh()
	if _shared_streak_mesh == null:
		_shared_streak_mesh = BoxMesh.new()
		_shared_streak_mesh.size = Vector3(0.38, 0.38, 4.8)
	if _shared_spark_mat == null:
		_shared_spark_mat = StandardMaterial3D.new()
		_shared_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shared_spark_mat.albedo_color = Color(1.0, 0.72, 0.24, 1.0)
	if _shared_shard_mat == null:
		_shared_shard_mat = StandardMaterial3D.new()
		_shared_shard_mat.albedo_color = Color(0.22, 0.20, 0.20)
		_shared_shard_mat.roughness = 0.90
	if _shared_warm_plume_mat == null:
		_shared_warm_plume_mat = ShaderMaterial.new()
		_shared_warm_plume_mat.shader = EXPLOSION_PLUME_SHADER

static func get_shared_blob_mesh() -> ArrayMesh:
	warm_cache()
	return _shared_blob_mesh

static func get_shared_shard_mesh() -> ArrayMesh:
	warm_cache()
	return _shared_shard_mesh

static func get_shared_spark_mesh() -> BoxMesh:
	warm_cache()
	return _shared_streak_mesh

static func get_shared_spark_mat() -> StandardMaterial3D:
	warm_cache()
	return _shared_spark_mat

static func get_shared_warm_plume_mat() -> ShaderMaterial:
	warm_cache()
	return _shared_warm_plume_mat

var _age: float = 0.0
var _duration: float = 1.65
var _is_spark: bool = false
var _is_impact: bool = false

var _plumes: Array[MeshInstance3D] = []
var _plume_vels: Array[Vector3] = []
var _plume_delays: PackedFloat32Array = PackedFloat32Array()
var _plume_lifetimes: PackedFloat32Array = PackedFloat32Array()
var _plume_start_scales: PackedFloat32Array = PackedFloat32Array()
var _plume_end_scales: PackedFloat32Array = PackedFloat32Array()
var _plume_up_drift: PackedFloat32Array = PackedFloat32Array()

var _sparks: Array[MeshInstance3D] = []
var _spark_vels: Array[Vector3] = []

var _shards: Array[MeshInstance3D] = []
var _shard_vels: Array[Vector3] = []
var _shard_spins: Array[Vector3] = []
var _shard_scales: Array[Vector3] = []
var _shock_ring: MeshInstance3D
var _shock_life: float = 0.24
var _shock_start: float = 0.6
var _shock_end: float = 4.5

func _exit_tree() -> void:
	if _is_spark:
		_is_spark = false
		_active_sparks = maxi(0, _active_sparks - 1)
	if _is_impact:
		_is_impact = false
		_active_impacts = maxi(0, _active_impacts - 1)

static func create_hit_spark(pos: Vector3) -> ExplosionVFX:
	var fx := ExplosionVFX.new()
	fx.setup_spark(pos)
	return fx

func _spawn_plume(offset: Vector3, vel: Vector3, start_sc: float, end_sc: float, delay: float, life: float, is_smoke: bool, up_drift: float, heat_boost: float = 1.15) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _shared_blob_mesh
	mi.material_override = _shared_warm_plume_mat
	mi.set_instance_shader_parameter(&"progress", 0.0)
	mi.set_instance_shader_parameter(&"seed", randf_range(0.0, 42.0))
	mi.set_instance_shader_parameter(&"is_smoke", 1.0 if is_smoke else 0.0)
	mi.set_instance_shader_parameter(&"heat_boost", heat_boost)
	mi.position = offset
	mi.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
	mi.scale = Vector3.ONE * start_sc
	mi.visible = delay <= 0.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	_plumes.append(mi)
	_plume_vels.append(vel)
	_plume_delays.append(delay)
	_plume_lifetimes.append(life)
	_plume_start_scales.append(start_sc)
	_plume_end_scales.append(end_sc)
	_plume_up_drift.append(up_drift)

func setup_spark(pos: Vector3) -> void:
	var max_sparks: int = 4 if Main.current_quality == 0 else (6 if Main.current_quality == 1 else MAX_ACTIVE_SPARKS)
	if _active_sparks >= max_sparks:
		queue_free()
		return
	_is_spark = true
	_active_sparks += 1
	warm_cache()
	_duration = 0.28
	if is_inside_tree():
		global_position = pos
	else:
		position = pos

	_spawn_plume(Vector3.ZERO, Vector3.ZERO, 0.38, 2.1, 0.0, 0.26, false, 1.5, 1.3)

	var cnt: int = 2 if Main.current_quality == 0 else 4
	for _i in range(cnt):
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.0), randf_range(-1.0, 1.0)).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
		if DebrisSystem.active != null:
			DebrisSystem.spawn_spark(pos, dir * randf_range(45.0, 105.0), Vector3(0.45, 0.45, 0.55), 0.26)
		else:
			var d := MeshInstance3D.new()
			d.mesh = _shared_streak_mesh
			d.material_override = _shared_spark_mat
			d.scale = Vector3(0.45, 0.45, 0.55)
			d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(d)
			d.look_at_from_position(Vector3.ZERO, dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
			_sparks.append(d)
			_spark_vels.append(dir * randf_range(45.0, 105.0))

func setup_impact_blast(pos: Vector3, scale_mult: float = 1.0) -> void:
	var max_imp: int = 5 if Main.current_quality == 0 else (7 if Main.current_quality == 1 else MAX_ACTIVE_IMPACTS)
	if _active_impacts >= max_imp:
		queue_free()
		return
	_is_impact = true
	_active_impacts += 1
	warm_cache()
	DestructionVFX.warm_cache()
	_duration = 0.52
	if is_inside_tree():
		global_position = pos
	else:
		position = pos

	_shock_life = 0.24
	_shock_start = 0.55 * scale_mult
	_shock_end = 4.2 * scale_mult
	_shock_ring = MeshInstance3D.new()
	_shock_ring.mesh = DestructionVFX._shared_eruption_ring
	_shock_ring.material_override = DestructionVFX._shared_hot_mat
	_shock_ring.rotation_degrees = Vector3(randf_range(-25.0, 25.0), randf_range(0.0, TAU), randf_range(-25.0, 25.0))
	_shock_ring.scale = Vector3(_shock_start, 0.35 * scale_mult, _shock_start)
	_shock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shock_ring)

	_spawn_plume(Vector3.ZERO, Vector3.ZERO, 0.70 * scale_mult, 3.4 * scale_mult, 0.0, 0.22, false, 2.0, 1.85)

	var p_dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.9), randf_range(-1.0, 1.0)).normalized()
	if p_dir.length_squared() < 0.01:
		p_dir = Vector3.UP
	_spawn_plume(p_dir * (0.8 * scale_mult), p_dir * (randf_range(12.0, 24.0) * scale_mult), 0.48 * scale_mult, 2.6 * scale_mult, 0.02, 0.30, false, 4.5, 1.45)

	var p_dir2 := Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 0.8), randf_range(-1.0, 1.0)).normalized()
	if p_dir2.length_squared() < 0.01:
		p_dir2 = Vector3.RIGHT
	_spawn_plume(p_dir2 * (0.9 * scale_mult), p_dir2 * (randf_range(14.0, 26.0) * scale_mult), 0.45 * scale_mult, 3.1 * scale_mult, 0.04, 0.32, false, 5.0, 1.40)

	var s_dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.1, 1.0), randf_range(-1.0, 1.0)).normalized()
	if s_dir.length_squared() < 0.01:
		s_dir = Vector3.UP
	_spawn_plume(s_dir * (0.6 * scale_mult), s_dir * (randf_range(8.0, 18.0) * scale_mult), 0.72 * scale_mult, 3.6 * scale_mult, 0.06, 0.44, true, 9.0)

	for _i in range(8):
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.0), randf_range(-1.0, 1.0)).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
		var d := MeshInstance3D.new()
		d.mesh = _shared_streak_mesh
		d.material_override = _shared_spark_mat
		d.scale = Vector3(0.55 * scale_mult, 0.55 * scale_mult, 0.72 * scale_mult)
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(d)
		d.look_at_from_position(Vector3.ZERO, dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		_sparks.append(d)
		_spark_vels.append(dir * (randf_range(60.0, 145.0) * scale_mult))

	for _i in range(3):
		var sdir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 1.0), randf_range(-1.0, 1.0)).normalized()
		if sdir.length_squared() < 0.01:
			sdir = Vector3.UP
		var sh := MeshInstance3D.new()
		sh.mesh = _shared_shard_mesh
		sh.material_override = DestructionVFX._shared_molten_mat
		var sc := Vector3.ONE * (randf_range(0.65, 1.35) * scale_mult)
		sh.scale = sc
		sh.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sh)
		_shards.append(sh)
		_shard_vels.append(sdir * (randf_range(40.0, 110.0) * scale_mult))
		_shard_spins.append(Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)))
		_shard_scales.append(sc)

func setup(pos: Vector3, mega_kill: bool = false) -> void:
	warm_cache()
	_duration = 1.95 if mega_kill else 1.60
	global_position = pos

	var mult: float = 1.38 if mega_kill else 1.0
	var low_q: bool = Main.current_quality == 0
	var fire_count: int = (2 if low_q else 4) if mega_kill else (2 if low_q else 3)
	var smoke_count: int = (2 if low_q else 4) if mega_kill else (2 if low_q else 3)
	var spark_count: int = (5 if low_q else 8) if mega_kill else (4 if low_q else 6)
	var shard_count: int = (2 if low_q else 4) if mega_kill else (2 if low_q else 3)

	# Core flash fireball lobe
	_spawn_plume(Vector3.ZERO, Vector3.ZERO, 1.2 * mult, 6.4 * mult, 0.0, 0.52, false, 4.0, 1.35)

	# Clustered organic fireball lobes
	for i in range(fire_count):
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.45, 0.95), randf_range(-1.0, 1.0)).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
		var off: Vector3 = dir * randf_range(1.2, 4.2) * mult
		var vel: Vector3 = dir * randf_range(16.0, 38.0) * mult
		var delay: float = 0.02 + float(i) * 0.024
		var life: float = randf_range(0.55, 0.88)
		_spawn_plume(off, vel, 0.9 * mult, randf_range(4.2, 6.8) * mult, delay, life, false, 8.5, 1.20)

	# Billowing dark charcoal smoke plumes rising with heat
	for i in range(smoke_count):
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.15, 1.0), randf_range(-1.0, 1.0)).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
		var off: Vector3 = dir * randf_range(1.8, 5.5) * mult
		var vel: Vector3 = dir * randf_range(10.0, 26.0) * mult
		var delay: float = 0.08 + float(i) * 0.035
		var life: float = randf_range(1.10, _duration - delay)
		_spawn_plume(off, vel, 1.8 * mult, randf_range(6.8, 10.5) * mult, delay, life, true, randf_range(14.0, 26.0))

	# Fiery ember spark streaks arcing outward
	for _i in range(spark_count):
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 1.0), randf_range(-1.0, 1.0)).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
		var speed: float = randf_range(75.0, 195.0) * mult
		if DebrisSystem.active != null:
			DebrisSystem.spawn_spark(pos, dir * speed, Vector3.ONE, _duration)
		else:
			var d := MeshInstance3D.new()
			d.mesh = _shared_streak_mesh
			d.material_override = _shared_spark_mat
			d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(d)
			d.look_at_from_position(Vector3.ZERO, dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
			_sparks.append(d)
			_spark_vels.append(dir * speed)

	# Jagged charred hull shards tumbling outward
	for _i in range(shard_count):
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.35, 1.0), randf_range(-1.0, 1.0)).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
		var sc := Vector3.ONE * randf_range(1.4, 2.8) * mult
		var rot := Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		var spin := Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		if DebrisSystem.active != null:
			DebrisSystem.spawn_shard(pos, dir * randf_range(42.0, 125.0) * mult, rot, spin, sc, _duration, 55.0, false)
		else:
			var s := MeshInstance3D.new()
			s.mesh = _shared_shard_mesh
			s.material_override = _shared_shard_mat
			s.scale = sc
			s.rotation = rot
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(s)
			_shards.append(s)
			_shard_vels.append(dir * randf_range(42.0, 125.0) * mult)
			_shard_spins.append(spin)
			_shard_scales.append(sc)

func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	var u: float = _age / _duration

	if _shock_ring != null:
		if _age >= _shock_life:
			_shock_ring.visible = false
		else:
			var ru: float = _age / _shock_life
			var ease_r: float = 1.0 - (1.0 - ru) * (1.0 - ru)
			var r_sc: float = lerpf(_shock_start, _shock_end, ease_r)
			_shock_ring.scale = Vector3(r_sc, maxf(0.02, 0.35 * (1.0 - ru)), r_sc)

	for i in range(_plumes.size()):
		var delay: float = _plume_delays[i]
		var mi: MeshInstance3D = _plumes[i]
		if _age < delay:
			mi.visible = false
			continue
		var local_age: float = _age - delay
		var life: float = _plume_lifetimes[i]
		if local_age >= life:
			mi.visible = false
			continue
		mi.visible = true
		var p: float = clampf(local_age / life, 0.0, 1.0)
		var ease_p: float = 1.0 - pow(1.0 - p, 2.8)
		var sc: float = lerpf(_plume_start_scales[i], _plume_end_scales[i], ease_p)
		mi.scale = Vector3.ONE * sc
		_plume_vels[i] *= exp(-2.4 * delta)
		_plume_vels[i].y += _plume_up_drift[i] * delta
		mi.position += _plume_vels[i] * delta
		mi.set_instance_shader_parameter(&"progress", p)

	var spark_fade: float = maxf(0.0, 1.0 - u * 1.15)
	for i in range(_sparks.size()):
		var d: MeshInstance3D = _sparks[i]
		_spark_vels[i] *= exp(-2.3 * delta)
		_spark_vels[i].y -= 55.0 * delta
		d.position += _spark_vels[i] * delta
		var s_xy: float = spark_fade * 0.95
		d.scale = Vector3(s_xy, s_xy, spark_fade * (1.0 + u * 0.35))

	var shard_shrink: float = 1.0 - smoothstep(0.55, 1.0, u)
	for i in range(_shards.size()):
		var sh: MeshInstance3D = _shards[i]
		_shard_vels[i].y -= 75.0 * delta
		sh.position += _shard_vels[i] * delta
		sh.rotation += _shard_spins[i] * delta
		sh.scale = _shard_scales[i] * shard_shrink
