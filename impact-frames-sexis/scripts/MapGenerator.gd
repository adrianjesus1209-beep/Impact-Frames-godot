class_name MapGenerator
extends Node3D

signal pillar_destroyed_by_enemy(center: Vector3, size: Vector3, color: Color)

static var active_instance: MapGenerator = null
const RUNWAY_DECK_Y: float = 65.0
const CARRIER_START_POS: Vector3 = Vector3(-3400.0, RUNWAY_DECK_Y, 3800.0)
const CARRIER_MODEL_PATH: String = "res://assets/models/portanaves/empire_destroyer_vigilant.glb"

var mountain_obstacles: Array[Dictionary] = []
var pillars_data: Array[Dictionary] = []
var total_block_count: int = 0

var _floor_body: StaticBody3D
var _pillars_root: Node3D
var _pillars_mm: MultiMesh
var _pillars_mmi: MultiMeshInstance3D

var _carrier_root: Node3D
var _carrier_body: StaticBody3D
var _carrier_departing: bool = false
var _carrier_depart_time: float = 0.0
var _carrier_speed: float = 0.0
var _launch_pad_intensity: float = 0.25

func _ready() -> void:
	active_instance = self
	build_map()

func _exit_tree() -> void:
	if active_instance == self:
		active_instance = null

func build_map() -> void:
	if _floor_body != null:
		return

	_floor_body = StaticBody3D.new()
	_floor_body.name = "FloorStaticBody"
	_floor_body.collision_layer = GameConstants.LAYER_WORLD
	_floor_body.collision_mask = 0
	add_child(_floor_body)

	_pillars_root = Node3D.new()
	_pillars_root.name = "PillarsRoot"
	add_child(_pillars_root)

	_build_flat_ground()
	_generate_pillars()
	_commit_pillars_multimesh()
	_build_launch_runway()

func _build_flat_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(26000.0, 26000.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.11, 0.14, 0.19)
	mat.roughness = 0.94
	mat.metallic = 0.0

	var ground_mesh := MeshInstance3D.new()
	ground_mesh.name = "FlatGroundMesh"
	ground_mesh.mesh = plane
	ground_mesh.material_override = mat
	ground_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_mesh)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(26000.0, 20.0, 26000.0)
	col.shape = box
	col.position = Vector3(0.0, -10.0, 0.0)
	_floor_body.add_child(col)

func _generate_pillars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42077

	# Clean framing monolith pillars ahead of spawn (0, 145, 0) -> -Z
	_add_pillar(Vector2(-260.0, -680.0), 110.0, 110.0, 320.0, rng)
	_add_pillar(Vector2(260.0, -680.0), 110.0, 110.0, 320.0, rng)
	_add_pillar(Vector2(-520.0, -1250.0), 130.0, 130.0, 390.0, rng)
	_add_pillar(Vector2(520.0, -1250.0), 130.0, 130.0, 390.0, rng)
	_add_pillar(Vector2(0.0, -1850.0), 145.0, 145.0, 460.0, rng)

	var placed: int = 0
	var attempts: int = 0
	while placed < 235 and attempts < 3200:
		attempts += 1
		var cx: float = rng.randf_range(-6500.0, 6500.0)
		var cz: float = rng.randf_range(-6500.0, 6500.0)
		var pos := Vector2(cx, cz)

		if pos.length() < 430.0:
			continue
		if absf(cx) < 150.0 and cz < 0.0 and cz > -600.0:
			continue
		if absf(cx - CARRIER_START_POS.x) < 340.0 and cz > 1600.0 and cz < 4500.0:
			continue

		var w: float = rng.randf_range(68.0, 148.0)
		var d: float = w * rng.randf_range(0.85, 1.15)
		var h: float = rng.randf_range(190.0, 560.0)
		if rng.randf() < 0.14:
			h = rng.randf_range(540.0, 660.0)
		var radius: float = maxf(w, d) * 0.78

		var overlaps: bool = false
		for ob in mountain_obstacles:
			var ob_pos: Vector2 = ob["pos"]
			var ob_rad: float = ob["radius"]
			if pos.distance_to(ob_pos) < radius + ob_rad + 95.0:
				overlaps = true
				break
		if overlaps:
			continue

		_add_pillar(pos, w, d, h, rng)
		placed += 1

func _add_pillar(center_xz: Vector2, width: float, depth: float, height: float, rng: RandomNumberGenerator) -> void:
	var idx: int = pillars_data.size()
	var center := Vector3(center_xz.x, height * 0.5, center_xz.y)
	var p_size := Vector3(width, height, depth)
	var xf := Transform3D(Basis.from_scale(p_size), center)

	var v: float = rng.randf_range(0.18, 0.30)
	var col := Color(v, v * 1.03, v * 1.09)

	var body := StaticBody3D.new()
	body.name = "Pillar_%d" % idx
	body.collision_layer = GameConstants.LAYER_WORLD
	body.collision_mask = 0
	body.position = center
	body.set_meta(&"pillar_index", idx)

	var col_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = p_size
	col_shape.shape = box
	body.add_child(col_shape)
	_pillars_root.add_child(body)

	var radius: float = maxf(width, depth) * 0.78
	var ob := {
		"pos": center_xz,
		"radius": radius,
		"max_height": height,
		"destroyed": false
	}
	mountain_obstacles.append(ob)

	pillars_data.append({
		"index": idx,
		"center": center,
		"size": p_size,
		"pos": center_xz,
		"radius": radius,
		"max_height": height,
		"hp": 80.0,
		"max_hp": 80.0,
		"damage_ratio": 0.0,
		"destroyed": false,
		"color": col,
		"xform": xf,
		"body": body,
		"col_shape": col_shape,
		"obstacle": ob
	})
	total_block_count += 1

func _commit_pillars_multimesh() -> void:
	if pillars_data.is_empty():
		return
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3.ONE

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.88
	mat.metallic = 0.04

	_pillars_mm = MultiMesh.new()
	_pillars_mm.transform_format = MultiMesh.TRANSFORM_3D
	_pillars_mm.use_colors = true
	_pillars_mm.mesh = box_mesh
	_pillars_mm.instance_count = pillars_data.size()

	for i in range(pillars_data.size()):
		var p: Dictionary = pillars_data[i]
		_pillars_mm.set_instance_transform(i, p["xform"])
		_pillars_mm.set_instance_color(i, p["color"])

	_pillars_mmi = MultiMeshInstance3D.new()
	_pillars_mmi.name = "PillarsMultiMesh"
	_pillars_mmi.multimesh = _pillars_mm
	_pillars_mmi.material_override = mat
	add_child(_pillars_mmi)

func _build_launch_runway() -> void:
	_carrier_root = Node3D.new()
	_carrier_root.name = "LaunchRunway"
	_carrier_root.position = CARRIER_START_POS
	add_child(_carrier_root)

	# Portanaves Aliado Vigilant en esquina del mapa con su propia cubierta de despegue nativa
	if ResourceLoader.exists(CARRIER_MODEL_PATH):
		var carrier_ps: PackedScene = ResourceLoader.load(CARRIER_MODEL_PATH) as PackedScene
		if carrier_ps != null:
			var carrier := carrier_ps.instantiate() as Node3D
			if carrier != null:
				carrier.name = "VigilantCarrier"
				var c_scale: float = 18.0
				carrier.rotation_degrees = Vector3(0.0, 180.0, 0.0)
				carrier.scale = Vector3.ONE * c_scale
				carrier.position = Vector3(0.0, -1.22 * c_scale, 165.0)
				_disable_shadows_recursive(carrier)
				_carrier_root.add_child(carrier)

	# Colisionador invisible de la cubierta nativa del portanaves
	_carrier_body = StaticBody3D.new()
	_carrier_body.name = "CarrierDeckCollision"
	_carrier_body.collision_layer = GameConstants.LAYER_WORLD
	_carrier_body.collision_mask = 0
	var deck_col := CollisionShape3D.new()
	var deck_box := BoxShape3D.new()
	deck_box.size = Vector3(24.0, 4.0, 160.0)
	deck_col.shape = deck_box
	deck_col.position = Vector3(0.0, -6.26, -10.0)
	_carrier_body.add_child(deck_col)
	_carrier_root.add_child(_carrier_body)

func _disable_shadows_recursive(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children():
		_disable_shadows_recursive(ch)

func set_launch_pad_intensity(val: float) -> void:
	_launch_pad_intensity = clampf(val, 0.15, 2.0)

func start_carrier_departure() -> void:
	if _carrier_departing:
		return
	_carrier_departing = true
	_carrier_depart_time = 0.0
	_carrier_speed = 45.0
	if _carrier_body != null and is_instance_valid(_carrier_body):
		_carrier_body.collision_layer = 0

func _process(delta: float) -> void:
	if not _carrier_departing or _carrier_root == null or not is_instance_valid(_carrier_root):
		return
	_carrier_depart_time += delta
	_carrier_speed = minf(340.0, _carrier_speed + 95.0 * delta)
	# Gira suavemente hacia afuera del mapa y asciende rumbo al horizonte lejano
	var turn_t: float = clampf(_carrier_depart_time / 6.5, 0.0, 1.0)
	var target_yaw: float = lerpf(0.0, deg_to_rad(52.0), smoothstep(0.0, 1.0, turn_t))
	_carrier_root.rotation.y = target_yaw
	var fwd: Vector3 = (-_carrier_root.global_transform.basis.z + Vector3(0.0, 0.08, 0.0)).normalized()
	_carrier_root.position += fwd * _carrier_speed * delta
	if _carrier_depart_time > 32.0 or _carrier_root.position.distance_to(CARRIER_START_POS) > 10500.0:
		_carrier_root.visible = false
		_carrier_departing = false

func damage_pillar(idx: int, dmg: float, _hit_pos: Vector3, by_player: bool = true) -> Dictionary:
	if idx < 0 or idx >= pillars_data.size():
		return {"destroyed": false}
	var p: Dictionary = pillars_data[idx]
	if bool(p["destroyed"]):
		return {"destroyed": false}

	var next_hp: float = float(p["hp"]) - dmg
	p["hp"] = next_hp

	if next_hp <= 0.0:
		p["destroyed"] = true
		var ob: Dictionary = p["obstacle"]
		ob["destroyed"] = true
		var body: StaticBody3D = p["body"]
		var col_shape: CollisionShape3D = p["col_shape"]
		body.collision_layer = 0
		col_shape.disabled = true
		if _pillars_mm != null:
			_pillars_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0.0, -2000.0, 0.0)))
		DestructionVFX.clear_craters_for_pillar(idx, p["center"], p["size"])
		if not by_player:
			pillar_destroyed_by_enemy.emit(p["center"], p["size"], p["color"])
		return {
			"destroyed": true,
			"center": p["center"],
			"size": p["size"],
			"color": p["color"]
		}

	if _pillars_mm != null:
		var dmg_t: float = 1.0 - clampf(next_hp / float(p["max_hp"]), 0.0, 1.0)
		p["damage_ratio"] = dmg_t
		var base_col: Color = p["color"]
		var heated_col: Color = base_col.lerp(Color(0.12, 0.11, 0.11), dmg_t * 0.45)
		_pillars_mm.set_instance_color(idx, heated_col)

	return {"destroyed": false}

func reset_pillars() -> void:
	DestructionVFX.clear_craters_for_pillar(-1)
	_carrier_departing = false
	_carrier_depart_time = 0.0
	_carrier_speed = 0.0
	if _carrier_root != null and is_instance_valid(_carrier_root):
		_carrier_root.position = CARRIER_START_POS
		_carrier_root.rotation = Vector3.ZERO
		_carrier_root.visible = true
	if _carrier_body != null and is_instance_valid(_carrier_body):
		_carrier_body.collision_layer = GameConstants.LAYER_WORLD
	for i in range(pillars_data.size()):
		var p: Dictionary = pillars_data[i]
		p["destroyed"] = false
		p["hp"] = p["max_hp"]
		p["damage_ratio"] = 0.0
		var ob: Dictionary = p["obstacle"]
		ob["destroyed"] = false
		var body: StaticBody3D = p["body"]
		var col_shape: CollisionShape3D = p["col_shape"]
		body.collision_layer = GameConstants.LAYER_WORLD
		col_shape.disabled = false
		if _pillars_mm != null:
			_pillars_mm.set_instance_transform(i, p["xform"])
			_pillars_mm.set_instance_color(i, p["color"])

func is_point_clear_of_mountains(pos: Vector3, margin: float = 45.0) -> bool:
	var p2 := Vector2(pos.x, pos.z)
	for ob in mountain_obstacles:
		if bool(ob.get("destroyed", false)):
			continue
		var ob_pos: Vector2 = ob["pos"]
		var ob_rad: float = ob["radius"]
		var ob_h: float = ob["max_height"]
		if pos.y < ob_h + margin and p2.distance_to(ob_pos) < ob_rad + margin:
			return false
	return true
