class_name DebrisSystem
extends Node3D

const MAX_SPARKS: int = 160
const MAX_SHARDS: int = 120

static var active: DebrisSystem = null

var _sparks_mmi: MultiMeshInstance3D
var _sparks_mm: MultiMesh
var _shards_mmi: MultiMeshInstance3D
var _shards_mm: MultiMesh

var _spark_active: PackedByteArray = PackedByteArray()
var _spark_pos: PackedVector3Array = PackedVector3Array()
var _spark_vel: PackedVector3Array = PackedVector3Array()
var _spark_scale: PackedVector3Array = PackedVector3Array()
var _spark_age: PackedFloat32Array = PackedFloat32Array()
var _spark_life: PackedFloat32Array = PackedFloat32Array()
var _spark_cursor: int = 0
var _spark_live_count: int = 0

var _shard_active: PackedByteArray = PackedByteArray()
var _shard_pos: PackedVector3Array = PackedVector3Array()
var _shard_vel: PackedVector3Array = PackedVector3Array()
var _shard_rot: PackedVector3Array = PackedVector3Array()
var _shard_spin: PackedVector3Array = PackedVector3Array()
var _shard_scale: PackedVector3Array = PackedVector3Array()
var _shard_age: PackedFloat32Array = PackedFloat32Array()
var _shard_life: PackedFloat32Array = PackedFloat32Array()
var _shard_gravity: PackedFloat32Array = PackedFloat32Array()
var _shard_bounce: PackedByteArray = PackedByteArray()
var _shard_cursor: int = 0
var _shard_live_count: int = 0

func _ready() -> void:
	active = self
	ExplosionVFX.warm_cache()
	_init_arrays()
	_build_multimeshes()

func _exit_tree() -> void:
	if active == self:
		active = null

func _init_arrays() -> void:
	_spark_active.resize(MAX_SPARKS)
	_spark_active.fill(0)
	_spark_pos.resize(MAX_SPARKS)
	_spark_vel.resize(MAX_SPARKS)
	_spark_scale.resize(MAX_SPARKS)
	_spark_age.resize(MAX_SPARKS)
	_spark_life.resize(MAX_SPARKS)

	_shard_active.resize(MAX_SHARDS)
	_shard_active.fill(0)
	_shard_pos.resize(MAX_SHARDS)
	_shard_vel.resize(MAX_SHARDS)
	_shard_rot.resize(MAX_SHARDS)
	_shard_spin.resize(MAX_SHARDS)
	_shard_scale.resize(MAX_SHARDS)
	_shard_age.resize(MAX_SHARDS)
	_shard_life.resize(MAX_SHARDS)
	_shard_gravity.resize(MAX_SHARDS)
	_shard_bounce.resize(MAX_SHARDS)

func _build_multimeshes() -> void:
	_sparks_mm = MultiMesh.new()
	_sparks_mm.transform_format = MultiMesh.TRANSFORM_3D
	_sparks_mm.instance_count = MAX_SPARKS
	_sparks_mm.visible_instance_count = 0
	_sparks_mm.mesh = ExplosionVFX.get_shared_spark_mesh()

	_sparks_mmi = MultiMeshInstance3D.new()
	_sparks_mmi.name = "SparksMultiMesh"
	_sparks_mmi.multimesh = _sparks_mm
	_sparks_mmi.material_override = ExplosionVFX.get_shared_spark_mat()
	_sparks_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks_mmi.extra_cull_margin = 12000.0
	_sparks_mmi.ignore_occlusion_culling = true
	add_child(_sparks_mmi)

	_shards_mm = MultiMesh.new()
	_shards_mm.transform_format = MultiMesh.TRANSFORM_3D
	_shards_mm.instance_count = MAX_SHARDS
	_shards_mm.visible_instance_count = 0
	_shards_mm.mesh = ExplosionVFX.get_shared_shard_mesh()

	_shards_mmi = MultiMeshInstance3D.new()
	_shards_mmi.name = "ShardsMultiMesh"
	_shards_mmi.multimesh = _shards_mm
	_shards_mmi.material_override = ExplosionVFX._shared_shard_mat
	_shards_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shards_mmi.extra_cull_margin = 12000.0
	_shards_mmi.ignore_occlusion_culling = true
	add_child(_shards_mmi)

func clear_all() -> void:
	_spark_active.fill(0)
	_shard_active.fill(0)
	_spark_live_count = 0
	_shard_live_count = 0
	if _sparks_mm != null:
		_sparks_mm.visible_instance_count = 0
	if _shards_mm != null:
		_shards_mm.visible_instance_count = 0

static func spawn_spark(pos: Vector3, vel: Vector3, sc: Vector3, life: float) -> void:
	if active == null:
		return
	active._add_spark(pos, vel, sc, life)

static func spawn_shard(pos: Vector3, vel: Vector3, rot: Vector3, spin: Vector3, sc: Vector3, life: float, gravity: float = 55.0, bounce: bool = false) -> void:
	if active == null:
		return
	active._add_shard(pos, vel, rot, spin, sc, life, gravity, bounce)

func _add_spark(pos: Vector3, vel: Vector3, sc: Vector3, life: float) -> void:
	var idx: int = _spark_cursor
	_spark_cursor = (_spark_cursor + 1) % MAX_SPARKS
	if _spark_active[idx] == 0:
		_spark_live_count += 1
	_spark_active[idx] = 1
	_spark_pos[idx] = pos
	_spark_vel[idx] = vel
	_spark_scale[idx] = sc
	_spark_age[idx] = 0.0
	_spark_life[idx] = maxf(0.05, life)

func _add_shard(pos: Vector3, vel: Vector3, rot: Vector3, spin: Vector3, sc: Vector3, life: float, gravity: float, bounce: bool) -> void:
	var idx: int = _shard_cursor
	_shard_cursor = (_shard_cursor + 1) % MAX_SHARDS
	if _shard_active[idx] == 0:
		_shard_live_count += 1
	_shard_active[idx] = 1
	_shard_pos[idx] = pos
	_shard_vel[idx] = vel
	_shard_rot[idx] = rot
	_shard_spin[idx] = spin
	_shard_scale[idx] = sc
	_shard_age[idx] = 0.0
	_shard_life[idx] = maxf(0.05, life)
	_shard_gravity[idx] = gravity
	_shard_bounce[idx] = 1 if bounce else 0

func _process(delta: float) -> void:
	if _spark_live_count > 0 and _sparks_mm != null:
		var vis_sparks: int = 0
		for i in range(MAX_SPARKS):
			if _spark_active[i] == 0:
				continue
			var age: float = _spark_age[i] + delta
			var life: float = _spark_life[i]
			if age >= life:
				_spark_active[i] = 0
				_spark_live_count -= 1
				continue
			_spark_age[i] = age
			var v: Vector3 = _spark_vel[i] * exp(-2.4 * delta)
			v.y -= 18.0 * delta
			_spark_vel[i] = v
			var p: Vector3 = _spark_pos[i] + v * delta
			_spark_pos[i] = p
			var u: float = age / life
			var fade: float = maxf(0.02, 1.0 - u)
			var base_sc: Vector3 = _spark_scale[i]
			var sc := Vector3(base_sc.x * fade, base_sc.y * fade, base_sc.z * maxf(0.1, 1.0 - u * 0.5))
			var dir: Vector3 = v.normalized() if v.length_squared() > 0.01 else Vector3.UP
			var up_v: Vector3 = Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
			var b: Basis = Basis.looking_at(dir, up_v).scaled(sc)
			_sparks_mm.set_instance_transform(vis_sparks, Transform3D(b, p))
			vis_sparks += 1
		_sparks_mm.visible_instance_count = vis_sparks

	if _shard_live_count > 0 and _shards_mm != null:
		var vis_shards: int = 0
		for i in range(MAX_SHARDS):
			if _shard_active[i] == 0:
				continue
			var age: float = _shard_age[i] + delta
			var life: float = _shard_life[i]
			if age >= life:
				_shard_active[i] = 0
				_shard_live_count -= 1
				continue
			_shard_age[i] = age
			var v: Vector3 = _shard_vel[i]
			v.y -= _shard_gravity[i] * delta
			var p: Vector3 = _shard_pos[i] + v * delta
			if _shard_bounce[i] == 1 and p.y < 1.8:
				p.y = 1.8
				v.y = absf(v.y) * 0.34
				v.x *= 0.68
				v.z *= 0.68
			_shard_vel[i] = v
			_shard_pos[i] = p
			var r: Vector3 = _shard_rot[i] + _shard_spin[i] * delta
			_shard_rot[i] = r
			var u: float = age / life
			var sc: Vector3 = _shard_scale[i] * maxf(0.05, 1.0 - smoothstep(0.65, 1.0, u))
			var b: Basis = Basis.from_euler(r).scaled(sc)
			_shards_mm.set_instance_transform(vis_shards, Transform3D(b, p))
			vis_shards += 1
		_shards_mm.visible_instance_count = vis_shards
