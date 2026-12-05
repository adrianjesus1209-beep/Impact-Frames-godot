class_name DestructionVFX
extends Node3D

enum Mode { SCORCH, ERUPTION, PILLAR_COLLAPSE }

const GROUND_CRATER_SHADER: Shader = preload("res://shaders/ground_crater.gdshader")
const MAX_ACTIVE_CRATERS: int = 18

static var _shared_disc: CylinderMesh
static var _shared_crater_plane: PlaneMesh
static var _shared_eruption_ring: TorusMesh
static var _shared_box: BoxMesh
static var _shared_hot_mat: StandardMaterial3D
static var _shared_molten_mat: StandardMaterial3D
static var _shared_crater_mat: ShaderMaterial
static var _shared_crater_atlas: ImageTexture
static var _shared_stone_mat: StandardMaterial3D
static var _active_craters: Array[DestructionVFX] = []

static func _make_crack_image(sz: int) -> Image:
	var fn := FastNoiseLite.new()
	fn.seed = 1337
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	fn.frequency = 0.045 if sz >= 256 else 0.075
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 2
	return fn.get_seamless_image(sz, sz)

static func _make_grime_image(sz: int) -> Image:
	var fn := FastNoiseLite.new()
	fn.seed = 7331
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.032 if sz >= 256 else 0.055
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 3
	return fn.get_seamless_image(sz, sz)

static func get_shared_crater_atlas() -> ImageTexture:
	if _shared_crater_atlas == null:
		var g128: PackedByteArray = _make_grime_image(128).get_data()
		var c128: PackedByteArray = _make_crack_image(128).get_data()
		var atlas := PackedByteArray()
		atlas.resize(256 * 256 * 4)
		var inv255: float = 1.0 / 255.0
		var inv63: float = 1.0 / 63.5

		for tile in range(4):
			var tx: int = (tile % 2) * 128
			var ty: int = int(tile / 2) * 128
			for ly in range(128):
				var py: float = float(ly) * inv63 - 1.0
				var row_128: int = ly * 128
				var row_256: int = (ty + ly) * 256 + tx
				for lx in range(128):
					var px: float = float(lx) * inv63 - 1.0
					var n_idx: int = row_128 + lx
					var ng: float = float(g128[n_idx]) * inv255
					var nc: float = float(c128[n_idx]) * inv255

					var base_v: float = 0.0
					var magma_v: float = 0.0
					var tint_v: float = 0.0
					var alpha_v: float = 0.0

					if tile == 0:
						# Style 0: Shattered Magma Crater
						var r: float = sqrt(px * px + py * py)
						var wr: float = r + (ng - 0.5) * 0.36 * clampf((r - 0.15) / 0.72, 0.0, 1.0)
						var edge_m0: float = clampf((0.88 - r) / 0.22, 0.0, 1.0)
						if wr < 0.94 and edge_m0 > 0.001:
							var rim: float = clampf((wr - 0.45) / 0.28, 0.0, 1.0) * clampf((0.94 - wr) / 0.18, 0.0, 1.0)
							var l_crack: float = clampf(1.0 - nc / 0.14, 0.0, 1.0) * clampf((0.88 - wr) / 0.62, 0.0, 1.0)
							var c_glow: float = maxf(0.0, 1.0 - r * 2.5)
							c_glow = c_glow * c_glow
							base_v = rim * (0.28 + 0.44 * ng) + 0.04
							magma_v = clampf(maxf(c_glow * 0.72, l_crack * 0.92), 0.0, 1.0)
							tint_v = rim * 0.5
							alpha_v = clampf((clampf((0.94 - wr) / 0.52, 0.0, 1.0) * 0.92 + rim * 0.45) * edge_m0, 0.0, 1.0)
					elif tile == 1:
						# Style 1: Organic Starburst Scorch Crater (no straight trench lines)
						var r: float = sqrt(px * px + py * py)
						var ang: float = atan2(py, px)
						var rays: float = 0.5 + 0.5 * sin(ang * 7.0 + ng * 4.5) * cos(ang * 4.0 - nc * 3.0)
						var wr: float = r + (ng - 0.5) * 0.30 - rays * 0.14 * clampf((r - 0.12) / 0.55, 0.0, 1.0)
						var edge_fade: float = clampf((0.88 - r) / 0.22, 0.0, 1.0)
						if wr < 0.92 and edge_fade > 0.001:
							var pit: float = clampf((0.52 - wr) / 0.42, 0.0, 1.0)
							var rim: float = clampf((wr - 0.38) / 0.24, 0.0, 1.0) * clampf((0.90 - wr) / 0.22, 0.0, 1.0)
							var fissure: float = clampf(1.0 - nc / 0.13, 0.0, 1.0) * clampf((0.82 - wr) / 0.55, 0.0, 1.0)
							var core_e: float = maxf(0.0, 1.0 - r * 2.6)
							core_e = core_e * core_e
							base_v = clampf((0.05 + rim * (0.28 + 0.38 * ng)) * (1.0 - pit * 0.72), 0.02, 0.72)
							magma_v = clampf(maxf(core_e * 0.65, fissure * 0.85), 0.0, 1.0)
							tint_v = rim * 0.45
							alpha_v = clampf((pit * 0.92 + rim * 0.55 + fissure * 0.50) * edge_fade, 0.0, 1.0)
					elif tile == 2:
						# Style 2: Concrete Spiderweb Shatter
						var r: float = sqrt(px * px + py * py)
						var wr: float = r + (ng - 0.5) * 0.26 * clampf((r - 0.2) / 0.65, 0.0, 1.0)
						var edge_m2: float = clampf((0.88 - r) / 0.22, 0.0, 1.0)
						if wr < 0.94 and edge_m2 > 0.001:
							var web: float = clampf(1.0 - nc / 0.11, 0.0, 1.0) * clampf((0.92 - wr) / 0.72, 0.0, 1.0)
							var chip: float = clampf((nc - 0.08) / 0.08, 0.0, 1.0) * clampf((0.26 - nc) / 0.10, 0.0, 1.0) * clampf((0.88 - wr) / 0.68, 0.0, 1.0)
							var soot: float = maxf(0.0, 1.0 - r * 1.45)
							soot = soot * soot
							base_v = clampf((0.30 + 0.35 * ng) * (1.0 - soot * 0.85 - web * 0.92) + chip * 0.38, 0.02, 0.85)
							magma_v = clampf(web * clampf((0.55 - wr) / 0.48, 0.0, 1.0) * 0.90, 0.0, 1.0)
							tint_v = clampf(chip * 0.8 + 0.35, 0.0, 1.0)
							alpha_v = clampf((soot * 0.88 + web * 0.92 + chip * 0.45) * edge_m2, 0.0, 1.0)
					else:
						# Style 3: Ruined Tower Foundation
						var r: float = sqrt(px * px + py * py)
						var bx: float = absf(px) + (ng - 0.5) * 0.20
						var by: float = absf(py) + (nc - 0.5) * 0.20
						var sd: float = lerpf(maxf(bx, by), r, 0.42)
						var edge_m3: float = clampf((0.88 - maxf(sd, r)) / 0.22, 0.0, 1.0)
						if sd < 0.94 and edge_m3 > 0.001:
							var gf: float = clampf(1.0 - nc / 0.13, 0.0, 1.0)
							var rim_h: float = clampf((sd - 0.42) / 0.32, 0.0, 1.0)
							base_v = clampf((0.28 * smoothstep(0.32, 0.72, ng) + rim_h * 0.32) * (1.0 - gf * 0.85) + 0.04, 0.02, 0.78)
							magma_v = clampf(gf * clampf((0.84 - sd) / 0.62, 0.0, 1.0) * (0.52 + 0.44 * ng), 0.0, 1.0)
							tint_v = 0.45
							alpha_v = clampf((0.90 * clampf((0.94 - sd) / 0.50, 0.0, 1.0) + gf * 0.45) * edge_m3, 0.0, 1.0)

					var dst: int = (row_256 + lx) * 4
					atlas[dst] = clampi(int(base_v * 255.0), 0, 255)
					atlas[dst + 1] = clampi(int(magma_v * 255.0), 0, 255)
					atlas[dst + 2] = clampi(int(tint_v * 255.0), 0, 255)
					atlas[dst + 3] = clampi(int(alpha_v * 255.0), 0, 255)

		var a_img := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, atlas)
		a_img.generate_mipmaps()
		_shared_crater_atlas = ImageTexture.create_from_image(a_img)
	return _shared_crater_atlas

static func _get_stone_mat(_col: Color) -> StandardMaterial3D:
	if _shared_stone_mat == null:
		_shared_stone_mat = StandardMaterial3D.new()
		_shared_stone_mat.albedo_color = Color(0.24, 0.25, 0.28)
		_shared_stone_mat.roughness = 0.90
	return _shared_stone_mat

static func warm_cache() -> void:
	get_shared_crater_atlas()
	_get_stone_mat(Color(0.24, 0.25, 0.28))
	ExplosionVFX.warm_cache()
	if _shared_disc == null:
		_shared_disc = CylinderMesh.new()
		_shared_disc.top_radius = 1.0
		_shared_disc.bottom_radius = 1.15
		_shared_disc.height = 0.25
		_shared_disc.radial_segments = 14
	if _shared_eruption_ring == null:
		_shared_eruption_ring = TorusMesh.new()
		_shared_eruption_ring.inner_radius = 1.6
		_shared_eruption_ring.outer_radius = 2.4
		_shared_eruption_ring.rings = 16
		_shared_eruption_ring.ring_segments = 8
	if _shared_box == null:
		_shared_box = BoxMesh.new()
		_shared_box.size = Vector3.ONE
	if _shared_hot_mat == null:
		_shared_hot_mat = StandardMaterial3D.new()
		_shared_hot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_hot_mat.albedo_color = Color(1.0, 0.65, 0.18)
	if _shared_molten_mat == null:
		_shared_molten_mat = StandardMaterial3D.new()
		_shared_molten_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_molten_mat.albedo_color = Color(1.0, 0.52, 0.14)
	if _shared_crater_plane == null:
		_shared_crater_plane = PlaneMesh.new()
		_shared_crater_plane.size = Vector2(2.0, 2.0)
	if _shared_crater_mat == null:
		_shared_crater_mat = ShaderMaterial.new()
		_shared_crater_mat.shader = GROUND_CRATER_SHADER
		_shared_crater_mat.set_shader_parameter("crater_atlas", get_shared_crater_atlas())

static func get_shared_crater_plane() -> PlaneMesh:
	warm_cache()
	return _shared_crater_plane

static func get_shared_crater_mat() -> ShaderMaterial:
	warm_cache()
	return _shared_crater_mat

var _mode: Mode = Mode.ERUPTION
var _age: float = 0.0
var _duration: float = 1.0
var _pillar_index: int = -1

var _scorch_mesh: MeshInstance3D
var _scorch_mat: StandardMaterial3D
var _ring_mesh: MeshInstance3D
var _ring_life: float = 0.28
var _ring_start: float = 0.5
var _ring_end: float = 4.0

var _plumes: Array[MeshInstance3D] = []
var _plume_vels: Array[Vector3] = []
var _plume_delays: PackedFloat32Array = PackedFloat32Array()
var _plume_lifetimes: PackedFloat32Array = PackedFloat32Array()
var _plume_start_scales: PackedFloat32Array = PackedFloat32Array()
var _plume_end_scales: PackedFloat32Array = PackedFloat32Array()
var _plume_up_drift: PackedFloat32Array = PackedFloat32Array()

var _sparks: Array[MeshInstance3D] = []
var _spark_vels: Array[Vector3] = []

var _chunks: Array[MeshInstance3D] = []
var _chunk_vels: Array[Vector3] = []
var _chunk_spins: Array[Vector3] = []
var _chunk_base_scales: Array[Vector3] = []
var _gravity: float = -90.0

func _exit_tree() -> void:
	var c_idx: int = _active_craters.find(self)
	if c_idx >= 0:
		_active_craters.remove_at(c_idx)

static func create_scorch(pos: Vector3, normal: Vector3, radius: float, duration: float = 18.0, heat_strength: float = 1.2, style_id: int = -1, pillar_index: int = -1) -> DestructionVFX:
	warm_cache()
	var fx := DestructionVFX.new()
	fx._setup_scorch(pos, normal, radius, duration, heat_strength, style_id, pillar_index)
	return fx

static func clear_craters_for_pillar(p_idx: int, p_center: Vector3 = Vector3.ZERO, p_size: Vector3 = Vector3.ZERO) -> void:
	for i in range(_active_craters.size() - 1, -1, -1):
		var c: DestructionVFX = _active_craters[i]
		if not is_instance_valid(c):
			_active_craters.remove_at(i)
			continue
		var matched: bool = (p_idx >= 0 and c._pillar_index == p_idx)
		if not matched and p_idx < 0 and c._pillar_index >= 0:
			matched = true
		if not matched and p_size.x > 0.0 and c.position.y > 4.0:
			var cp: Vector3 = c.position
			if absf(cp.x - p_center.x) <= p_size.x * 0.5 + 16.0 and absf(cp.z - p_center.z) <= p_size.z * 0.5 + 16.0 and cp.y <= p_size.y + 18.0:
				matched = true
		if matched:
			_active_craters.remove_at(i)
			c.queue_free()

static func create_impact_eruption(pos: Vector3, normal: Vector3, scale_mult: float = 1.0) -> DestructionVFX:
	warm_cache()
	var fx := DestructionVFX.new()
	fx._setup_eruption(pos, normal, scale_mult)
	return fx

static func create_pillar_collapse(center: Vector3, size: Vector3, stone_col: Color) -> DestructionVFX:
	warm_cache()
	var fx := DestructionVFX.new()
	fx._setup_pillar_collapse(center, size, stone_col)
	return fx

static func _basis_from_up(up_dir: Vector3) -> Basis:
	var u: Vector3 = up_dir.normalized()
	if u.length_squared() < 0.01:
		return Basis.IDENTITY
	if u.y > 0.995:
		return Basis.IDENTITY
	if u.y < -0.995:
		return Basis(Vector3.RIGHT, PI)
	var right: Vector3 = u.cross(Vector3.UP).normalized()
	var fwd: Vector3 = right.cross(u).normalized()
	return Basis(right, u, fwd).orthonormalized()

func _spawn_plume(offset: Vector3, vel: Vector3, start_sc: float, end_sc: float, delay: float, life: float, is_smoke: bool, up_drift: float, heat_boost: float = 1.18) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ExplosionVFX.get_shared_blob_mesh()
	mi.material_override = ExplosionVFX.get_shared_warm_plume_mat()
	mi.set_instance_shader_parameter(&"progress", 0.0)
	mi.set_instance_shader_parameter(&"seed", randf_range(0.0, 48.0))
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

func _setup_scorch(pos: Vector3, normal: Vector3, radius: float, duration: float = 18.0, heat_strength: float = 1.2, style_id: int = -1, pillar_index: int = -1) -> void:
	_mode = Mode.SCORCH
	_pillar_index = pillar_index
	var n: Vector3 = normal.normalized()
	if n.length_squared() < 0.01:
		n = Vector3.UP
	var is_wall: bool = absf(n.y) < 0.5 or pillar_index >= 0
	var eff_r: float = minf(radius, 14.0) if is_wall else radius
	_duration = minf(duration, 10.0) if is_wall else duration
	var chosen_style: int = style_id if style_id >= 0 else (randi() % 3)
	position = pos + n * 0.42
	basis = _basis_from_up(n)
	rotate_object_local(Vector3.UP, randf_range(0.0, TAU))

	_scorch_mesh = MeshInstance3D.new()
	_scorch_mesh.mesh = _shared_crater_plane
	_scorch_mesh.material_override = _shared_crater_mat
	_scorch_mesh.set_instance_shader_parameter(&"progress", 0.0)
	_scorch_mesh.set_instance_shader_parameter(&"seed", randf_range(0.0, 60.0))
	_scorch_mesh.set_instance_shader_parameter(&"heat_strength", heat_strength)
	_scorch_mesh.set_instance_shader_parameter(&"style_id", float(chosen_style))
	_scorch_mesh.scale = Vector3(eff_r * randf_range(0.92, 1.10), 1.0, eff_r * randf_range(0.92, 1.10))
	_scorch_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_scorch_mesh)

	_active_craters.append(self)
	while _active_craters.size() > MAX_ACTIVE_CRATERS:
		var oldest: DestructionVFX = _active_craters.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

func _setup_eruption(pos: Vector3, normal: Vector3, scale_mult: float = 1.0) -> void:
	_mode = Mode.ERUPTION
	_duration = 0.72
	var n: Vector3 = normal.normalized()
	position = pos + n * 0.6
	basis = _basis_from_up(n)

	# Expanding surface shockwave flash ring
	_ring_life = 0.28
	_ring_start = 0.6 * scale_mult
	_ring_end = 5.4 * scale_mult
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.mesh = _shared_eruption_ring
	_ring_mesh.material_override = _shared_hot_mat
	_ring_mesh.position = Vector3(0.0, 0.35, 0.0)
	_ring_mesh.scale = Vector3(_ring_start, 0.45 * scale_mult, _ring_start)
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring_mesh)

	# Sharp anime fireball core + 2 flame lobes + 2 compact charcoal smoke puffs
	_spawn_plume(Vector3.ZERO, Vector3.UP * (6.0 * scale_mult), 1.05 * scale_mult, 5.4 * scale_mult, 0.0, 0.26, false, 4.0 * scale_mult, 1.75)
	_spawn_plume(Vector3(randf_range(-1.4, 1.4), 0.9, randf_range(-1.4, 1.4)) * scale_mult, Vector3(randf_range(-7.0, 7.0), 14.0, randf_range(-7.0, 7.0)) * scale_mult, 0.90 * scale_mult, 4.2 * scale_mult, 0.02, 0.42, false, 8.0 * scale_mult, 1.42)
	_spawn_plume(Vector3(randf_range(-1.4, 1.4), 1.1, randf_range(-1.4, 1.4)) * scale_mult, Vector3(randf_range(-8.0, 8.0), 16.0, randf_range(-8.0, 8.0)) * scale_mult, 0.85 * scale_mult, 3.8 * scale_mult, 0.04, 0.46, false, 10.0 * scale_mult, 1.38)
	_spawn_plume(Vector3(randf_range(-1.6, 1.6), 1.6, randf_range(-1.6, 1.6)) * scale_mult, Vector3(randf_range(-6.0, 6.0), 18.0, randf_range(-6.0, 6.0)) * scale_mult, 1.5 * scale_mult, 6.6 * scale_mult, 0.08, 0.62, true, 16.0 * scale_mult)
	_spawn_plume(Vector3(randf_range(-1.6, 1.6), 1.3, randf_range(-1.6, 1.6)) * scale_mult, Vector3(randf_range(-6.0, 6.0), 14.0, randf_range(-6.0, 6.0)) * scale_mult, 1.3 * scale_mult, 5.8 * scale_mult, 0.13, 0.56, true, 14.0 * scale_mult)

	var spark_mat := ExplosionVFX.get_shared_spark_mat()
	var spark_mesh: BoxMesh = ExplosionVFX.get_shared_spark_mesh()
	for _i in range(8):
		var sdir := Vector3(randf_range(-1.0, 1.0), randf_range(0.30, 1.35), randf_range(-1.0, 1.0)).normalized()
		if sdir.length_squared() < 0.01:
			sdir = Vector3.UP
		var sp := MeshInstance3D.new()
		sp.mesh = spark_mesh
		sp.material_override = spark_mat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sp)
		sp.look_at_from_position(Vector3.ZERO, sdir, Vector3.UP if absf(sdir.y) < 0.95 else Vector3.RIGHT)
		_sparks.append(sp)
		_spark_vels.append(sdir * randf_range(75.0, 175.0) * scale_mult)

	var shard_mesh: ArrayMesh = ExplosionVFX.get_shared_shard_mesh()
	for i in range(6):
		var c := MeshInstance3D.new()
		c.mesh = shard_mesh
		c.material_override = _shared_hot_mat if i < 4 else _shared_molten_mat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sc := Vector3.ONE * randf_range(0.9, 2.2)
		c.scale = sc
		c.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		add_child(c)
		var side := Vector3(randf_range(-1.0, 1.0), randf_range(0.45, 1.35), randf_range(-1.0, 1.0)).normalized()
		_chunks.append(c)
		_chunk_vels.append(side * randf_range(55.0, 145.0))
		_chunk_spins.append(Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)))
		_chunk_base_scales.append(sc)

func _setup_pillar_collapse(center: Vector3, size: Vector3, stone_col: Color) -> void:
	_mode = Mode.PILLAR_COLLAPSE
	_duration = 2.80
	position = center

	var xz: float = maxf(size.x, size.z)
	var base_rad: float = maxf(xz * 0.42, 16.0)

	# Ground-level shockwave ring at tower base
	_ring_life = 0.42
	_ring_start = maxf(xz * 0.14, 4.0)
	_ring_end = clampf(xz * 0.65, 22.0, 52.0)
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.mesh = _shared_eruption_ring
	_ring_mesh.material_override = _shared_hot_mat
	_ring_mesh.position = Vector3(0.0, -size.y * 0.48 + 1.5, 0.0)
	_ring_mesh.scale = Vector3(_ring_start, 0.65, _ring_start)
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring_mesh)

	# 3 staggered fiery fireball lobes distributed vertically along the structure
	for i in range(3):
		var y_frac: float = lerpf(-0.38, 0.36, float(i) / 2.0)
		var off := Vector3(
			randf_range(-base_rad * 0.60, base_rad * 0.60),
			size.y * y_frac,
			randf_range(-base_rad * 0.60, base_rad * 0.60)
		)
		var out_dir := Vector3(off.x, randf_range(4.0, 20.0), off.z).normalized()
		var vel: Vector3 = out_dir * randf_range(18.0, 52.0)
		var delay: float = float(i) * 0.045
		var life: float = randf_range(0.75, 1.15)
		var start_s: float = maxf(xz * 0.14, 4.5)
		var end_s: float = clampf(xz * randf_range(0.45, 0.72), 20.0, 56.0)
		_spawn_plume(off, vel, start_s, end_s, delay, life, false, randf_range(10.0, 22.0), 1.45)

	# 3 compact dark smoke plumes drifting upward and outward
	for i in range(3):
		var ang: float = (float(i) / 3.0) * TAU + randf_range(-0.25, 0.25)
		var y_frac: float = lerpf(-0.40, 0.38, float(i) / 2.0)
		var off := Vector3(
			cos(ang) * randf_range(base_rad * 0.25, base_rad * 0.85),
			size.y * y_frac,
			sin(ang) * randf_range(base_rad * 0.25, base_rad * 0.85)
		)
		var out_dir := Vector3(cos(ang), randf_range(0.25, 0.85), sin(ang)).normalized()
		var vel: Vector3 = out_dir * randf_range(14.0, 38.0)
		var delay: float = 0.08 + float(i) * 0.05
		var life: float = randf_range(1.65, _duration - delay)
		var start_s: float = maxf(xz * 0.18, 6.0)
		var end_s: float = clampf(xz * randf_range(0.50, 0.78), 22.0, 62.0)
		_spawn_plume(off, vel, start_s, end_s, delay, life, true, randf_range(16.0, 32.0))

	# 8 jagged stone & molten debris chunks blasting outward and bouncing
	var stone_mat := _get_stone_mat(stone_col)
	var shard_mesh: ArrayMesh = ExplosionVFX.get_shared_shard_mesh()

	for i in range(8):
		var c := MeshInstance3D.new()
		c.mesh = shard_mesh
		c.material_override = _shared_molten_mat if i % 4 == 0 else stone_mat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var local_p := Vector3(
			randf_range(-size.x * 0.40, size.x * 0.40),
			randf_range(-size.y * 0.45, size.y * 0.45),
			randf_range(-size.z * 0.40, size.z * 0.40)
		)
		var sc := Vector3(randf_range(7.0, 21.0), randf_range(7.0, 21.0), randf_range(7.0, 21.0))
		c.position = local_p
		c.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		c.scale = sc
		add_child(c)
		var out_dir := Vector3(local_p.x, randf_range(16.0, 62.0), local_p.z).normalized()
		_chunks.append(c)
		_chunk_vels.append(out_dir * randf_range(70.0, 205.0))
		_chunk_spins.append(Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0)))
		_chunk_base_scales.append(sc)

	# 7 hot flying embers & sparks
	var shared_spark_mat := ExplosionVFX.get_shared_spark_mat()
	var spark_mesh: BoxMesh = ExplosionVFX.get_shared_spark_mesh()
	for _i in range(7):
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.15, 1.0), randf_range(-1.0, 1.0)).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
		var d := MeshInstance3D.new()
		d.mesh = spark_mesh
		d.material_override = shared_spark_mat
		d.position = Vector3(randf_range(-base_rad * 0.4, base_rad * 0.4), randf_range(-size.y * 0.3, size.y * 0.3), randf_range(-base_rad * 0.4, base_rad * 0.4))
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(d)
		d.look_at_from_position(d.position, d.position + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		_sparks.append(d)
		_spark_vels.append(dir * randf_range(95.0, 240.0))

func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	var u: float = _age / _duration

	if _mode == Mode.SCORCH:
		if _scorch_mesh != null:
			_scorch_mesh.set_instance_shader_parameter(&"progress", u)
		return

	if _ring_mesh != null:
		if _age >= _ring_life:
			_ring_mesh.visible = false
		else:
			var ru: float = _age / _ring_life
			var ease_r: float = 1.0 - (1.0 - ru) * (1.0 - ru)
			var r_sc: float = lerpf(_ring_start, _ring_end, ease_r)
			_ring_mesh.scale = Vector3(r_sc, maxf(0.02, 0.45 * (1.0 - ru)), r_sc)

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
		var ease_p: float = 1.0 - pow(1.0 - p, 2.6)
		var sc: float = lerpf(_plume_start_scales[i], _plume_end_scales[i], ease_p)
		mi.scale = Vector3.ONE * sc
		_plume_vels[i] *= exp(-2.1 * delta)
		_plume_vels[i].y += _plume_up_drift[i] * delta
		mi.position += _plume_vels[i] * delta
		mi.set_instance_shader_parameter(&"progress", p)

	var spark_fade: float = maxf(0.0, 1.0 - u * 1.25)
	for i in range(_sparks.size()):
		var sp: MeshInstance3D = _sparks[i]
		_spark_vels[i] *= exp(-1.9 * delta)
		_spark_vels[i].y += _gravity * 0.65 * delta
		sp.position += _spark_vels[i] * delta
		var s_xy: float = spark_fade * 1.6
		sp.scale = Vector3(s_xy, s_xy, spark_fade * (1.8 + u * 0.5))

	var shrink: float = 1.0 - smoothstep(0.68, 1.0, u)
	for i in range(_chunks.size()):
		var c: MeshInstance3D = _chunks[i]
		_chunk_vels[i].y += _gravity * delta
		c.position += _chunk_vels[i] * delta
		if _mode == Mode.PILLAR_COLLAPSE:
			var floor_local_y: float = -global_position.y + 5.0
			if c.position.y < floor_local_y:
				c.position.y = floor_local_y
				_chunk_vels[i].y = absf(_chunk_vels[i].y) * 0.25
				_chunk_vels[i].x *= 0.7
				_chunk_vels[i].z *= 0.7
		c.rotation += _chunk_spins[i] * delta
		c.scale = _chunk_base_scales[i] * shrink
