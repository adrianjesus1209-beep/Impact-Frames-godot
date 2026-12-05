class_name Main
extends Node3D

const SPEED_LINES_SHADER: Shader = preload("res://shaders/speed_lines.gdshader")
const IMPACT_FRAME_SHADER: Shader = preload("res://shaders/impact_frame.gdshader")
const SCREEN_FILTER_SHADER: Shader = preload("res://shaders/screen_filter.gdshader")
const LoadingScreenScript = preload("res://scripts/LoadingScreen.gd")
const DebrisSystemScript = preload("res://scripts/DebrisSystem.gd")
const SAVE_PATH: String = "user://savegame.cfg"

enum GameState { TITLE, PLAYING, PAUSED, GAME_OVER }
enum TimeOfDay { DAY, SUNSET, NIGHT }
enum GraphicsQuality { LOW, MEDIUM, HIGH }

static var current_quality: int = 1

var state: GameState = GameState.TITLE
var time_of_day: TimeOfDay = TimeOfDay.DAY
var graphics_quality: GraphicsQuality = GraphicsQuality.MEDIUM
var wave: int = 1
var score: int = 0
var kills: int = 0
var combo: int = 0
var _combo_timer: float = 0.0
var _wave_clear_delay: float = 0.0
var _spawned_total: int = 0
var _tactic_timer: float = 0.8
var _tactic_phase: int = 0
var _jefe1_defeated: bool = false
var _jefe2_defeated: bool = false
var _supreme_boss_variant: int = 0

var map_gen: MapGenerator
var player: PlayerJet
var hud: HUD
var impact_ctrl: ImpactFrameController
var audio_mgr: AudioManager
var supreme_boss: SupremeBoss

var _vfx_root: Node3D
var _enemies_root: Node3D
var _speed_lines_mat: ShaderMaterial
var _speed_rect: ColorRect
var _impact_rect: ColorRect
var _screen_filter_mat: ShaderMaterial
var _screen_filter_rect: ColorRect
var _gpu_warmup_node: Node3D
var _gpu_warmup_queue: Array = []
var _gpu_warmup_stage: int = 0
var _gpu_warmup_cooldown: int = 0
var _saved_invert_y: bool = false
var _saved_player_variant: int = 0
var _pending_wave_spawns: Array[Dictionary] = []
var _pending_spawn_supreme: bool = false
var _spawn_stagger_frames: int = 0
var _world_env: WorldEnvironment
var _sun_light: DirectionalLight3D
var _has_completed_initial_loading: bool = false
var _procedural_sky_mat: ProceduralSkyMaterial

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameConstants.ensure_input_map()

	_vfx_root = Node3D.new()
	_vfx_root.name = "VFXRoot"
	_vfx_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_vfx_root)

	var debris := DebrisSystemScript.new()
	debris.name = "DebrisSystem"
	debris.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(debris)

	_enemies_root = Node3D.new()
	_enemies_root.name = "EnemiesRoot"
	_enemies_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_enemies_root)

	_world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	_sun_light = get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if _world_env != null and _world_env.environment != null and _world_env.environment.sky != null:
		_procedural_sky_mat = _world_env.environment.sky.sky_material as ProceduralSkyMaterial

	_setup_screen_effects()
	_setup_hud()
	audio_mgr = AudioManager.new()
	audio_mgr.name = "AudioManager"
	add_child(audio_mgr)
	_apply_saved_settings()
	_enter_title_state()

	var loading = LoadingScreenScript.new()
	loading.name = "LoadingScreen"
	add_child(loading)
	loading.loading_finished.connect(_on_loading_finished)
	var sm: Control = hud.get_start_menu() if hud != null else null
	loading.run_preload_sequence(self, sm)

func _on_loading_finished() -> void:
	_has_completed_initial_loading = true
	await get_tree().process_frame
	await get_tree().process_frame
	AudioManager.play_bgm_fade_in(2.5)

func _ensure_map_ready() -> void:
	if map_gen != null:
		return
	map_gen = MapGenerator.new()
	map_gen.name = "MapGenerator"
	map_gen.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(map_gen)
	map_gen.pillar_destroyed_by_enemy.connect(_on_enemy_pillar_destroyed)
	if player != null:
		player.configure(_vfx_root, map_gen)

func _ensure_player_ready() -> void:
	_ensure_map_ready()
	if player != null:
		return
	player = PlayerJet.new()
	player.name = "PlayerJet"
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	player.configure(_vfx_root, map_gen)
	player.invert_y = _saved_invert_y
	player.set_player_variant(_saved_player_variant)
	player.enemy_killed.connect(_on_enemy_killed)
	player.enemy_hit.connect(_on_enemy_hit)
	player.mega_beam_started.connect(_on_mega_beam_started)
	player.pillar_destroyed.connect(_on_pillar_destroyed)
	player.player_damaged.connect(_on_player_damaged)
	player.player_died.connect(_on_player_died)
	player.heavy_impact_hit.connect(func(wp: Vector3, sm: float) -> void: _trigger_world_impact(wp, true, sm))
	player.takeoff_liftoff.connect(_on_player_takeoff_liftoff)
	player.takeoff_completed.connect(_on_player_takeoff_completed)
	if hud != null:
		hud.bind_player(player)

func _ensure_gameplay_world_ready() -> void:
	_ensure_map_ready()
	_ensure_player_ready()
	if _gpu_warmup_stage == 0:
		_warmup_attack_resources()

func _warmup_attack_resources() -> void:
	LaserPulse.warm_cache()
	HomingMissile.warm_cache()
	ExplosionVFX.warm_cache()
	DestructionVFX.warm_cache()

	_gpu_warmup_queue.clear()
	_gpu_warmup_stage = 0
	_gpu_warmup_cooldown = 1

	# Stagger D3D12 shader PSO compilation with breathing frames to prevent GPU stalls/TDR
	if player != null and player.camera != null:
		if _gpu_warmup_node != null and is_instance_valid(_gpu_warmup_node):
			_gpu_warmup_node.queue_free()
		_gpu_warmup_node = Node3D.new()
		_gpu_warmup_node.name = "GPUShaderWarmup"
		_gpu_warmup_node.position = Vector3(0.0, 0.0, -6.0)
		player.camera.add_child(_gpu_warmup_node)

		var alpha_add_mat := StandardMaterial3D.new()
		alpha_add_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		alpha_add_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		alpha_add_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		alpha_add_mat.albedo_color = Color(0.5, 0.9, 1.0, 0.01)

		var imm_strip := ImmediateMesh.new()
		imm_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		imm_strip.surface_add_vertex(Vector3(-0.01, -0.01, 0.0))
		imm_strip.surface_add_vertex(Vector3(0.01, -0.01, 0.0))
		imm_strip.surface_add_vertex(Vector3(0.0, 0.01, 0.0))
		imm_strip.surface_end()

		_gpu_warmup_queue = [
			[LaserPulse._shared_core_mesh, LaserPulse._shared_core_mat],
			[LaserPulse._shared_impact_mesh, LaserPulse._shared_sheath_mat],
			[LaserPulse._shared_core_mesh, RibbonTrail.get_shared_soft_material()],
			[ExplosionVFX.get_shared_blob_mesh(), ExplosionVFX.get_shared_warm_plume_mat()],
			[ExplosionVFX.get_shared_spark_mesh(), ExplosionVFX.get_shared_spark_mat()],
			[ExplosionVFX.get_shared_shard_mesh(), ExplosionVFX._shared_shard_mat],
			[ExplosionVFX.get_shared_shard_mesh(), DestructionVFX._shared_molten_mat],
			[DestructionVFX._shared_eruption_ring, DestructionVFX._shared_hot_mat],
			[DestructionVFX.get_shared_crater_plane(), DestructionVFX.get_shared_crater_mat()],
			[LaserPulse._shared_core_mesh, JetVisual.get_shared_mach_warmup_mat()],
			[LaserPulse._shared_impact_mesh, SupremeBoss.get_shared_hex_warmup_mat()],
			[LaserPulse._shared_orb_mesh, alpha_add_mat],
			[imm_strip, alpha_add_mat]
		]
		_gpu_warmup_stage = 1

func _step_gpu_warmup() -> void:
	if _gpu_warmup_cooldown > 0:
		_gpu_warmup_cooldown -= 1
		return

	if _gpu_warmup_stage == 1:
		if _gpu_warmup_node != null and is_instance_valid(_gpu_warmup_node):
			for ch in _gpu_warmup_node.get_children():
				ch.queue_free()
			var crater_plane: PlaneMesh = DestructionVFX.get_shared_crater_plane()
			if not _gpu_warmup_queue.is_empty():
				var pair: Array = _gpu_warmup_queue.pop_front()
				var mi := MeshInstance3D.new()
				mi.mesh = pair[0]
				mi.material_override = pair[1]
				mi.scale = Vector3(0.008, 0.008, 0.008)
				if pair[0] == crater_plane:
					mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_gpu_warmup_node.add_child(mi)
		if _gpu_warmup_queue.is_empty():
			_gpu_warmup_stage = 2
		_gpu_warmup_cooldown = 1
	elif _gpu_warmup_stage == 2:
		if _gpu_warmup_node != null and is_instance_valid(_gpu_warmup_node):
			for ch in _gpu_warmup_node.get_children():
				ch.queue_free()
		if player != null and player.mega_beam != null:
			player.mega_beam.scale = Vector3(0.002, 0.002, 0.002)
			player.mega_beam.set_beam_state(true, 16.0, true, 0.35)
		_gpu_warmup_stage = 3
		_gpu_warmup_cooldown = 1
	elif _gpu_warmup_stage == 3:
		if player != null and player.mega_beam != null:
			player.mega_beam.scale = Vector3.ONE
			player.mega_beam.set_beam_state(false, 100.0, false, 1.0)
		if _speed_rect != null and _speed_lines_mat != null:
			_speed_lines_mat.set_shader_parameter("intensity", 0.02)
			_speed_rect.visible = true
		_gpu_warmup_stage = 4
		_gpu_warmup_cooldown = 1
	elif _gpu_warmup_stage == 4:
		if _speed_rect != null and state != GameState.PLAYING:
			_speed_rect.visible = false
		if _impact_rect != null and impact_ctrl != null and impact_ctrl.material != null:
			impact_ctrl.material.set_shader_parameter("invert_mix", 0.5)
			impact_ctrl.material.set_shader_parameter("strength", 0.002)
			_impact_rect.visible = true
		if _screen_filter_rect != null:
			_screen_filter_rect.visible = true
		_gpu_warmup_stage = 5
		_gpu_warmup_cooldown = 1
	elif _gpu_warmup_stage == 5:
		if _gpu_warmup_node != null and is_instance_valid(_gpu_warmup_node):
			_gpu_warmup_node.queue_free()
			_gpu_warmup_node = null
		if impact_ctrl != null and not impact_ctrl._active:
			impact_ctrl.reset_immediately()
		if _speed_rect != null and state != GameState.PLAYING:
			_speed_rect.visible = false
		if _screen_filter_rect != null and state != GameState.PLAYING:
			_screen_filter_rect.visible = false
		_gpu_warmup_stage = 0
		if state == GameState.TITLE:
			get_viewport().disable_3d = true

func _setup_screen_effects() -> void:
	var speed_layer := CanvasLayer.new()
	speed_layer.layer = 5
	add_child(speed_layer)
	_speed_lines_mat = ShaderMaterial.new()
	_speed_lines_mat.shader = SPEED_LINES_SHADER
	_speed_rect = ColorRect.new()
	_speed_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_rect.material = _speed_lines_mat
	_speed_rect.visible = false
	speed_layer.add_child(_speed_rect)

	var filter_layer := CanvasLayer.new()
	filter_layer.layer = 7
	filter_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(filter_layer)
	_screen_filter_mat = ShaderMaterial.new()
	_screen_filter_mat.shader = SCREEN_FILTER_SHADER
	_screen_filter_rect = ColorRect.new()
	_screen_filter_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_filter_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_filter_rect.material = _screen_filter_mat
	_screen_filter_rect.visible = false
	filter_layer.add_child(_screen_filter_rect)

	var impact_layer := CanvasLayer.new()
	impact_layer.layer = 8
	impact_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(impact_layer)
	var impact_mat := ShaderMaterial.new()
	impact_mat.shader = IMPACT_FRAME_SHADER
	_impact_rect = ColorRect.new()
	_impact_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_impact_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact_rect.material = impact_mat
	_impact_rect.visible = false
	impact_layer.add_child(_impact_rect)

	impact_ctrl = ImpactFrameController.new()
	impact_ctrl.name = "ImpactFrameController"
	impact_ctrl.material = impact_mat
	impact_ctrl.overlay_rect = _impact_rect
	impact_ctrl.screen_filter_rect = _screen_filter_rect
	add_child(impact_ctrl)

func _setup_hud() -> void:
	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	if player != null:
		hud.bind_player(player)
	hud.start_requested.connect(start_game)
	hud.save_requested.connect(_on_pause_save_requested)
	hud.load_requested.connect(load_saved_game)
	hud.resume_requested.connect(_toggle_pause)
	hud.restart_requested.connect(restart_game)
	hud.menu_requested.connect(_enter_title_state)
	hud.cycle_graphics_requested.connect(cycle_graphics_quality)
	hud.toggle_invert_requested.connect(_on_toggle_invert)
	hud.cycle_time_requested.connect(cycle_time_of_day)
	hud.music_volume_changed.connect(_on_music_volume_changed)
	hud.sfx_volume_changed.connect(_on_sfx_volume_changed)
	hud.player_variant_selected.connect(_on_player_variant_selected)
	hud.quit_requested.connect(_on_quit_requested)

func _enter_title_state() -> void:
	state = GameState.TITLE
	get_tree().paused = true
	AudioManager.stop_all_loops()
	if _screen_filter_rect != null:
		_screen_filter_rect.visible = false
	if _gpu_warmup_stage == 0:
		impact_ctrl.reset_immediately()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if player != null:
		player.reset_jet()
		player.controls_enabled = false
	_jefe1_defeated = false
	_jefe2_defeated = false
	_clear_dynamic_entities()
	if supreme_boss != null and is_instance_valid(supreme_boss):
		supreme_boss.queue_free()
	supreme_boss = null
	if map_gen != null:
		map_gen.reset_pillars()
	_refresh_menu_save_info()
	if _gpu_warmup_stage == 0:
		get_viewport().disable_3d = true
	hud.set_screen_state(true, false, false)
	if hud != null and hud.get_start_menu() != null:
		var sm: Control = hud.get_start_menu()
		if sm.has_method("play_video"):
			sm.play_video()
	if _has_completed_initial_loading:
		AudioManager.play_bgm_fade_in(2.0)

func start_game() -> void:
	_launch_match_with_loading(1, false)

func restart_game() -> void:
	_launch_match_with_loading(1, false)

func load_saved_game() -> void:
	var data: Dictionary = _read_save_data()
	if not bool(data.get("has_save", false)):
		hud.show_menu_status("No hay partida guardada todavía.")
		return
	var w: int = maxi(1, int(data.get("wave", 1)))
	_launch_match_with_loading(w, true)

func _launch_match_with_loading(target_wave: int, is_load: bool) -> void:
	AudioManager.stop_bgm()
	hud.set_screen_state(false, false, false)
	var loading = LoadingScreenScript.new()
	loading.name = "MatchLoadingScreen"
	add_child(loading)
	loading.run_match_loading_sequence(self, target_wave, is_load)

func _perform_fast_shader_warmup() -> void:
	LaserPulse.warm_cache()
	HomingMissile.warm_cache()
	ExplosionVFX.warm_cache()
	DestructionVFX.warm_cache()

	if player != null and player.camera != null:
		var warmup_root := Node3D.new()
		warmup_root.name = "MatchWarmupRoot"
		warmup_root.position = Vector3(0.0, 0.0, -5.0)
		player.camera.add_child(warmup_root)

		var meshes: Array = [
			LaserPulse._shared_core_mesh,
			LaserPulse._shared_impact_mesh,
			ExplosionVFX.get_shared_blob_mesh(),
			ExplosionVFX.get_shared_spark_mesh(),
			ExplosionVFX.get_shared_shard_mesh(),
			DestructionVFX.get_shared_crater_plane()
		]
		var mats: Array = [
			LaserPulse._shared_core_mat,
			LaserPulse._shared_sheath_mat,
			ExplosionVFX.get_shared_warm_plume_mat(),
			ExplosionVFX.get_shared_spark_mat(),
			ExplosionVFX._shared_shard_mat,
			DestructionVFX.get_shared_crater_mat()
		]
		for i in range(mini(meshes.size(), mats.size())):
			var mi := MeshInstance3D.new()
			mi.mesh = meshes[i]
			mi.material_override = mats[i]
			mi.scale = Vector3.ONE * 0.005
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			warmup_root.add_child(mi)

		await get_tree().process_frame
		warmup_root.queue_free()

func _prepare_match_entities(target_wave: int, is_load: bool) -> void:
	AudioManager.stop_all_loops()
	impact_ctrl.reset_immediately(true)
	_clear_dynamic_entities()
	_jefe1_defeated = false
	_jefe2_defeated = false
	_supreme_boss_variant = 0
	combo = 0
	_combo_timer = 0.0
	_wave_clear_delay = 0.0

	if is_load:
		var data: Dictionary = _read_save_data()
		wave = target_wave
		score = maxi(0, int(data.get("score", 0)))
		kills = maxi(0, int(data.get("kills", 0)))
	else:
		wave = target_wave
		score = 0
		kills = 0

	_pending_spawn_supreme = true
	_spawn_wave(wave)
	if player != null:
		player.set_player_variant(_saved_player_variant)
		player.prepare_for_takeoff()

func _finalize_match_start(_target_wave: int) -> void:
	AudioManager.stop_bgm()
	state = GameState.PLAYING
	get_tree().paused = false
	if _screen_filter_rect != null:
		_screen_filter_rect.visible = (graphics_quality != GraphicsQuality.LOW)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	hud.set_screen_state(false, false, false)
	if player != null:
		player.begin_takeoff_sequence()
	hud.show_banner("SISTEMAS EN LÍNEA — PREPARADO PARA DESPEGUE", Color(0.28, 0.94, 1.0), 1.6)

func _on_player_takeoff_liftoff(perfect: bool, world_pos: Vector3) -> void:
	if perfect:
		_trigger_world_impact(world_pos, false, 0.013)
		hud.show_banner("¡DESPEGUE SUPERSÓNICO! TURBO ACTIVO", Color(0.28, 0.98, 1.0), 2.1)
	else:
		hud.show_banner("¡EN EL AIRE — ASCENSO TÁCTICO!", Color(0.45, 0.94, 1.0), 1.8)

func _on_player_takeoff_completed(_perfect: bool) -> void:
	hud.show_banner("¡OLEADA %d — DESPEJAR EL CIELO!" % wave, Color(1.0, 0.65, 0.25), 2.4)

func _on_music_volume_changed(vol: float) -> void:
	AudioManager.set_music_volume(vol)
	_save_progress(false)

func _on_sfx_volume_changed(vol: float) -> void:
	AudioManager.set_sfx_volume(vol)
	_save_progress(false)

func _on_player_variant_selected(variant: int) -> void:
	_saved_player_variant = clampi(variant, 0, 3)
	if player != null:
		player.set_player_variant(_saved_player_variant)
	_save_progress(false)

func _read_save_data() -> Dictionary:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(SAVE_PATH)
	if err != OK:
		return {
			"has_save": false,
			"wave": 1,
			"score": 0,
			"kills": 0,
			"graphics_quality": int(GraphicsQuality.MEDIUM),
			"time_of_day": int(TimeOfDay.DAY),
			"invert_y": false,
			"player_variant": 0,
			"music_vol": AudioManager.BGM_VOLUME_LINEAR,
			"sfx_vol": 1.0,
		}
	return {
		"has_save": bool(cfg.get_value("progress", "has_save", false)),
		"wave": int(cfg.get_value("progress", "wave", 1)),
		"score": int(cfg.get_value("progress", "score", 0)),
		"kills": int(cfg.get_value("progress", "kills", 0)),
		"graphics_quality": int(cfg.get_value("settings", "graphics_quality", int(GraphicsQuality.MEDIUM))),
		"time_of_day": int(cfg.get_value("settings", "time_of_day", int(TimeOfDay.DAY))),
		"invert_y": bool(cfg.get_value("settings", "invert_y", false)),
		"player_variant": clampi(int(cfg.get_value("settings", "player_variant", 0)), 0, 3),
		"music_vol": float(cfg.get_value("settings", "music_vol", AudioManager.BGM_VOLUME_LINEAR)),
		"sfx_vol": float(cfg.get_value("settings", "sfx_vol", 1.0)),
	}

func _save_progress(save_run: bool = true) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	if save_run:
		cfg.set_value("progress", "has_save", true)
		cfg.set_value("progress", "wave", maxi(1, wave))
		cfg.set_value("progress", "score", maxi(0, score))
		cfg.set_value("progress", "kills", maxi(0, kills))
	cfg.set_value("settings", "graphics_quality", int(graphics_quality))
	cfg.set_value("settings", "time_of_day", int(time_of_day))
	cfg.set_value("settings", "invert_y", player.invert_y if player != null else _saved_invert_y)
	cfg.set_value("settings", "player_variant", _saved_player_variant)
	cfg.set_value("settings", "music_vol", AudioManager.get_music_volume())
	cfg.set_value("settings", "sfx_vol", AudioManager.get_sfx_volume())
	cfg.save(SAVE_PATH)
	_refresh_menu_save_info()

func _apply_saved_settings() -> void:
	var data: Dictionary = _read_save_data()
	var gq_idx: int = clampi(int(data.get("graphics_quality", int(GraphicsQuality.MEDIUM))), 0, 2)
	set_graphics_quality(gq_idx as GraphicsQuality)
	var tod_idx: int = clampi(int(data.get("time_of_day", int(TimeOfDay.DAY))), 0, 2)
	set_time_of_day(tod_idx as TimeOfDay)
	_saved_invert_y = bool(data.get("invert_y", false))
	_saved_player_variant = clampi(int(data.get("player_variant", 0)), 0, 3)
	if player != null:
		player.invert_y = _saved_invert_y
		player.set_player_variant(_saved_player_variant)
	var m_vol: float = clampf(float(data.get("music_vol", AudioManager.BGM_VOLUME_LINEAR)), 0.0, 1.0)
	var s_vol: float = clampf(float(data.get("sfx_vol", 1.0)), 0.0, 1.0)
	AudioManager.set_music_volume(m_vol)
	AudioManager.set_sfx_volume(s_vol)
	if hud != null:
		hud.set_invert_y_label(_saved_invert_y)
		hud.set_selected_player_variant(_saved_player_variant)
		hud.set_audio_volume_labels(m_vol, s_vol)
	_refresh_menu_save_info()

func _refresh_menu_save_info() -> void:
	if hud == null:
		return
	var data: Dictionary = _read_save_data()
	hud.set_save_info(bool(data.get("has_save", false)), int(data.get("wave", 1)), int(data.get("score", 0)))

func _on_pause_save_requested() -> void:
	_save_progress(true)
	if hud != null:
		hud.show_pause_toast("PARTIDA GUARDADA — OLEADA %d" % maxi(1, wave))

func _on_quit_requested() -> void:
	get_tree().paused = false
	AudioManager.stop_all_loops()
	if hud != null and hud.get_start_menu() != null:
		var sm: Control = hud.get_start_menu()
		if sm.has_method("stop_video"):
			sm.stop_video()
	if audio_mgr != null and is_instance_valid(audio_mgr):
		audio_mgr._exit_tree()
	get_tree().quit(0)
	OS.kill(OS.get_process_id())

func _toggle_pause() -> void:
	if state == GameState.PLAYING:
		_save_progress(true)
		state = GameState.PAUSED
		get_tree().paused = true
		impact_ctrl.reset_immediately()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		hud.set_screen_state(false, true, false)
	elif state == GameState.PAUSED:
		state = GameState.PLAYING
		get_tree().paused = false
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		hud.set_screen_state(false, false, false)

func _on_toggle_invert() -> void:
	_saved_invert_y = not _saved_invert_y
	if player != null:
		player.invert_y = _saved_invert_y
	if hud != null:
		hud.set_invert_y_label(_saved_invert_y)
		hud.show_banner("EJE Y INVERTIDO: %s" % ("SÍ" if _saved_invert_y else "NO"), Color(0.8, 0.95, 1.0), 1.5)
	_save_progress(false)

func cycle_graphics_quality() -> void:
	var next_q: GraphicsQuality = (((int(graphics_quality) + 1) % 3) as GraphicsQuality)
	set_graphics_quality(next_q)
	_save_progress(false)

func set_graphics_quality(quality: GraphicsQuality) -> void:
	graphics_quality = quality
	current_quality = int(quality)
	var vp: Viewport = get_viewport()
	var mode_name: String = "MEDIO"
	var in_match: bool = (state == GameState.PLAYING or state == GameState.PAUSED)
	var impact_busy: bool = impact_ctrl != null and impact_ctrl._active

	match quality:
		GraphicsQuality.LOW:
			mode_name = "BAJO"
			if vp != null:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
				vp.scaling_3d_scale = 0.65
				vp.fsr_sharpness = 0.5
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
				vp.mesh_lod_threshold = 4.5
			if player != null and player.camera != null:
				player.camera.far = 5800.0
			if player != null and player.visual != null:
				player.visual.set_afterburner_light_enabled(false)
			if _sun_light != null:
				_sun_light.shadow_enabled = false
			if _world_env != null and _world_env.environment != null:
				_world_env.environment.glow_enabled = false
			if _screen_filter_rect != null:
				_screen_filter_rect.visible = false

		GraphicsQuality.MEDIUM:
			mode_name = "MEDIO"
			if vp != null:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
				vp.scaling_3d_scale = 0.80
				vp.fsr_sharpness = 0.4
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				vp.mesh_lod_threshold = 2.2
			if player != null and player.camera != null:
				player.camera.far = 8500.0
			if player != null and player.visual != null:
				player.visual.set_afterburner_light_enabled(true)
			if _sun_light != null:
				_sun_light.shadow_enabled = true
				_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			if _world_env != null and _world_env.environment != null:
				_world_env.environment.glow_enabled = true
				_world_env.environment.glow_bloom = 0.08
			if _screen_filter_mat != null:
				_screen_filter_mat.set_shader_parameter("scanline_strength", 0.038)
				_screen_filter_mat.set_shader_parameter("chromatic_aberration", 0.0)
			if _screen_filter_rect != null:
				_screen_filter_rect.visible = in_match and not impact_busy

		GraphicsQuality.HIGH:
			mode_name = "ALTO"
			if vp != null:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
				vp.scaling_3d_scale = 1.0
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				vp.mesh_lod_threshold = 1.0
			if player != null and player.camera != null:
				player.camera.far = 13000.0
			if player != null and player.visual != null:
				player.visual.set_afterburner_light_enabled(true)
			if _sun_light != null:
				_sun_light.shadow_enabled = true
				_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			if _world_env != null and _world_env.environment != null:
				_world_env.environment.glow_enabled = true
				_world_env.environment.glow_bloom = 0.16
			if _screen_filter_mat != null:
				_screen_filter_mat.set_shader_parameter("scanline_strength", 0.055)
				_screen_filter_mat.set_shader_parameter("chromatic_aberration", 0.0045)
			if _screen_filter_rect != null:
				_screen_filter_rect.visible = in_match and not impact_busy

	if hud != null:
		hud.set_graphics_label(mode_name)

func cycle_time_of_day() -> void:
	var next_mode := ((int(time_of_day) + 1) % 3) as TimeOfDay
	set_time_of_day(next_mode)
	_save_progress(false)

func set_time_of_day(mode: TimeOfDay) -> void:
	time_of_day = mode
	var env: Environment = _world_env.environment if _world_env != null else null
	if env != null and env.sky != null and _procedural_sky_mat == null:
		_procedural_sky_mat = env.sky.sky_material as ProceduralSkyMaterial
	var sky_mat: ProceduralSkyMaterial = _procedural_sky_mat
	if env != null and env.sky != null and sky_mat != null:
		env.sky.sky_material = sky_mat
	var mode_name: String = "DÍA"

	match mode:
		TimeOfDay.DAY:
			mode_name = "DÍA"
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.03, 0.08, 0.20)
				sky_mat.sky_horizon_color = Color(0.16, 0.34, 0.54)
				sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.06)
				sky_mat.ground_horizon_color = Color(0.10, 0.20, 0.34)
			if env != null:
				env.ambient_light_color = Color(0.24, 0.40, 0.60)
				env.ambient_light_energy = 0.48
				env.fog_light_color = Color(0.14, 0.30, 0.48)
				env.fog_density = 0.000085
			if _sun_light != null:
				_sun_light.light_color = Color(0.95, 0.92, 0.88)
				_sun_light.light_energy = 1.15
				_sun_light.rotation_degrees = Vector3(-45.0, 35.0, 0.0)
		TimeOfDay.SUNSET:
			mode_name = "ATARDECER"
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.05, 0.04, 0.16)
				sky_mat.sky_horizon_color = Color(0.76, 0.28, 0.14)
				sky_mat.ground_bottom_color = Color(0.03, 0.02, 0.04)
				sky_mat.ground_horizon_color = Color(0.32, 0.12, 0.10)
			if env != null:
				env.ambient_light_color = Color(0.45, 0.24, 0.26)
				env.ambient_light_energy = 0.42
				env.fog_light_color = Color(0.48, 0.20, 0.16)
				env.fog_density = 0.00010
			if _sun_light != null:
				_sun_light.light_color = Color(1.0, 0.58, 0.32)
				_sun_light.light_energy = 1.05
				_sun_light.rotation_degrees = Vector3(-14.0, 38.0, 0.0)
		TimeOfDay.NIGHT:
			mode_name = "NOCHE"
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.006, 0.010, 0.028)
				sky_mat.sky_horizon_color = Color(0.03, 0.07, 0.16)
				sky_mat.ground_bottom_color = Color(0.004, 0.006, 0.012)
				sky_mat.ground_horizon_color = Color(0.02, 0.04, 0.09)
			if env != null:
				env.ambient_light_color = Color(0.14, 0.24, 0.44)
				env.ambient_light_energy = 0.32
				env.fog_light_color = Color(0.03, 0.06, 0.14)
				env.fog_density = 0.000115
			if _sun_light != null:
				_sun_light.light_color = Color(0.58, 0.74, 1.0)
				_sun_light.light_energy = 0.52
				_sun_light.rotation_degrees = Vector3(-52.0, -35.0, 0.0)

	if hud != null:
		hud.set_time_of_day_label(mode_name)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"cycle_time_of_day"):
		cycle_time_of_day()
		get_viewport().set_input_as_handled()
		return
	if state == GameState.PLAYING or state == GameState.PAUSED:
		if event.is_action_pressed(&"pause"):
			_toggle_pause()
			get_viewport().set_input_as_handled()
		elif state == GameState.PAUSED and event.is_action_pressed(&"restart"):
			restart_game()
			get_viewport().set_input_as_handled()
	elif state == GameState.GAME_OVER:
		if event.is_action_pressed(&"restart") or event.is_action_pressed(&"fire_primary"):
			restart_game()
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _gpu_warmup_stage > 0:
		_step_gpu_warmup()

	if state == GameState.PLAYING:
		_step_pending_spawns()
		if _combo_timer > 0.0:
			_combo_timer -= delta
			if _combo_timer <= 0.0:
				combo = 0

		var active_enemies: int = get_tree().get_nodes_in_group(&"enemies").size()
		if active_enemies == 0 and _pending_wave_spawns.is_empty():
			_wave_clear_delay += delta
			if _wave_clear_delay >= 1.8:
				_wave_clear_delay = 0.0
				wave += 1
				_save_progress(true)
				_spawn_wave(wave)
				hud.show_banner("¡OLEADA %d — ESCUADRÓN ENEMIGO!" % wave, Color(1.0, 0.55, 0.25), 2.5)
		else:
			_wave_clear_delay = 0.0

		_tactic_timer -= delta
		if _tactic_timer <= 0.0:
			_tactic_timer = 6.0
			_assign_squadron_tactics()

		if _speed_lines_mat != null and _speed_rect != null:
			var base_sp: float = clampf((player.speed_ratio - 0.35) / 0.65, 0.0, 1.0) * 0.18
			var sp_intensity: float = clampf(base_sp + (0.14 if player.is_boosting else 0.0) + (0.09 if player.is_spin_projectile else 0.0), 0.0, 0.36)
			if player.is_taking_off:
				if player.takeoff_phase == PlayerJet.TakeoffPhase.ROLL or player.takeoff_phase == PlayerJet.TakeoffPhase.CLIMB:
					sp_intensity = clampf(player.takeoff_speed_ratio * 0.34, 0.0, 0.36)
				else:
					sp_intensity = 0.0
			var impact_busy: bool = impact_ctrl != null and impact_ctrl._active
			_speed_rect.visible = (sp_intensity > 0.015) and not impact_busy
			if _speed_rect.visible:
				_speed_lines_mat.set_shader_parameter("intensity", sp_intensity)
				_speed_lines_mat.set_shader_parameter("boost_amount", 1.0 if (player.is_boosting or player.is_spin_projectile or player.is_taking_off) else 0.0)
	else:
		if _speed_rect != null:
			_speed_rect.visible = false

	var enemy_count: int = get_tree().get_nodes_in_group(&"enemies").size()
	hud.update_hud_stats(delta, wave, enemy_count, score, combo)

func _spawn_supreme_boss() -> void:
	if supreme_boss != null and is_instance_valid(supreme_boss):
		supreme_boss.queue_free()
	supreme_boss = SupremeBoss.new()
	supreme_boss.name = "SupremeBoss"
	supreme_boss.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(supreme_boss)
	supreme_boss.setup(player, _vfx_root, _supreme_boss_variant)
	supreme_boss.destroyed.connect(_on_supreme_boss_destroyed)
	supreme_boss.hex_shield_broken.connect(func(wp: Vector3) -> void: _trigger_world_impact(wp, true, 0.019))
	supreme_boss.global_shield_dropped.connect(func(wp: Vector3) -> void:
		AudioManager.play_final_boss_activation()
		_trigger_world_impact(wp, true, 0.026)
	)

func _spawn_wave(wave_num: int) -> void:
	var tiers: Array[int] = []
	var sam_variants: Array[int] = []
	if wave_num == 1:
		tiers = [0, 4, 4, 1, 5]
		sam_variants = [0, 1]
	elif wave_num == 2:
		tiers = [4, 5, 1, 6, 7, 2]
		sam_variants = [1, 2]
	elif wave_num == 3:
		tiers = [5, 6, 7, 8, 9, 3]
		sam_variants = [0, 2, 3]
	else:
		var extra: int = mini(wave_num - 3, 5)
		var air_pool := [0, 4, 5, 1, 6, 7, 8, 9]
		var air_count: int = 5 + extra
		for i_air in range(air_count):
			tiers.append(air_pool[(wave_num + i_air) % air_pool.size()])
		if supreme_boss == null or not is_instance_valid(supreme_boss) or supreme_boss.dead:
			_pending_spawn_supreme = true
			tiers.append(2 if wave_num % 2 == 0 else 3)
		elif wave_num % 2 == 0:
			tiers.append(2 if (wave_num / 2) % 2 == 0 else 3)
		var sam_count: int = mini(4, 2 + extra / 2)
		for i_sam in range(sam_count):
			sam_variants.append((wave_num + i_sam) % 4)

	var count: int = tiers.size()
	var base_center: Vector3 = player.global_position
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()

	_pending_wave_spawns.clear()
	_spawn_stagger_frames = 0
	for i in range(count):
		_pending_wave_spawns.append({
			"kind": "jet",
			"tier": tiers[i],
			"base_center": base_center,
			"fwd": fwd,
			"idx": i,
			"total": count
		})
	for s_idx in range(sam_variants.size()):
		_pending_wave_spawns.append({
			"kind": "sam",
			"variant": sam_variants[s_idx],
			"base_center": base_center,
			"fwd": fwd,
			"idx": s_idx,
			"total": sam_variants.size()
		})
	_spawn_next_queued_enemy()
	_tactic_timer = 1.2

func _spawn_next_queued_enemy() -> void:
	if _pending_wave_spawns.is_empty():
		return
	var spec: Dictionary = _pending_wave_spawns.pop_front()
	var kind: String = String(spec.get("kind", "jet"))
	var base_center: Vector3 = spec["base_center"]
	var fwd: Vector3 = spec["fwd"]
	var i: int = int(spec["idx"])
	var count: int = int(spec["total"])

	if kind == "sam":
		var sam := GroundMissileUnit.new()
		_enemies_root.add_child(sam)
		var ground_pos: Vector3 = _pick_clear_spawn_point(base_center, fwd, i, count, false)
		ground_pos.y = 0.0
		sam.global_position = ground_pos
		_spawned_total += 1
		sam.setup(int(spec.get("variant", 0)), player, _vfx_root, _spawned_total)
		if _pending_wave_spawns.is_empty():
			_assign_squadron_tactics()
		return

	var tier: int = int(spec["tier"])
	var is_mini_boss: bool = (tier == 2 or tier == 3)
	var enemy := EnemyJet.new()
	_enemies_root.add_child(enemy)
	if is_mini_boss and supreme_boss != null and is_instance_valid(supreme_boss) and not supreme_boss.dead:
		var launch: Dictionary = supreme_boss.get_hangar_launch_point()
		var l_pos: Vector3 = launch["pos"]
		var l_dir: Vector3 = launch["dir"]
		enemy.global_position = l_pos
		enemy.look_at(l_pos + l_dir * 80.0, Vector3.UP)
		_spawned_total += 1
		enemy.setup(tier, player, _vfx_root, _spawned_total)
		enemy.launch_from_mothership(l_dir)
	else:
		var spawn_pos: Vector3 = _pick_clear_spawn_point(base_center, fwd, i, count, is_mini_boss)
		enemy.global_position = spawn_pos
		enemy.look_at(base_center + Vector3(0.0, 20.0, 0.0), Vector3.UP)
		_spawned_total += 1
		enemy.setup(tier, player, _vfx_root, _spawned_total)
	if _pending_wave_spawns.is_empty():
		_assign_squadron_tactics()

func _step_pending_spawns() -> void:
	if _pending_spawn_supreme:
		_pending_spawn_supreme = false
		_spawn_supreme_boss()
		return
	if _pending_wave_spawns.is_empty():
		return
	if _spawn_stagger_frames > 0:
		_spawn_stagger_frames -= 1
		return
	_spawn_stagger_frames = 1
	_spawn_next_queued_enemy()

func flush_pending_spawns_for_loading() -> void:
	if _pending_spawn_supreme:
		_pending_spawn_supreme = false
		_spawn_supreme_boss()
	while not _pending_wave_spawns.is_empty():
		_spawn_next_queued_enemy()
		await get_tree().process_frame

func _assign_squadron_tactics() -> void:
	var active_boss: Node3D = null
	var jets: Array[EnemyJet] = []
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if not is_instance_valid(node) or not (node is EnemyJet):
			continue
		var ej := node as EnemyJet
		if ej.is_boss and active_boss == null:
			active_boss = ej
		else:
			jets.append(ej)

	if jets.is_empty():
		return

	_tactic_phase = (_tactic_phase + 1) % 3
	var anchor: Vector3 = active_boss.global_position if active_boss != null else Vector3.ZERO
	for idx in range(jets.size()):
		var ej: EnemyJet = jets[idx]
		var side: float = -1.0 if idx % 2 == 0 else 1.0
		var mode: int = EnemyJet.TacticMode.PINCER_FLANK
		var sync_delay: float = 2.0 + float(idx % 2) * 0.25
		if active_boss != null and idx % 3 == 0:
			mode = EnemyJet.TacticMode.BOSS_ESCORT
		elif _tactic_phase == 1:
			mode = EnemyJet.TacticMode.DIVE_BOMB_SYNC
			sync_delay = 2.4
		elif _tactic_phase == 2:
			mode = EnemyJet.TacticMode.FREE_HUNT if idx % 2 == 0 else EnemyJet.TacticMode.PINCER_FLANK
		ej.set_squad_tactic(mode, side, idx, anchor, sync_delay)

func _pick_clear_spawn_point(center: Vector3, fwd: Vector3, idx: int, total: int, is_boss_spawn: bool = false) -> Vector3:
	var base_ang: float = atan2(fwd.x, fwd.z)
	for attempt in range(14):
		var spread: float = lerpf(-0.78, 0.78, float(idx) / maxf(1.0, float(total - 1))) if total > 1 else 0.0
		var ang: float = base_ang + spread + float(attempt) * 0.25
		var dist: float = randf_range(950.0, 1450.0) if is_boss_spawn else randf_range(760.0, 1250.0)
		var alt: float = randf_range(240.0, 390.0) if is_boss_spawn else randf_range(190.0, 340.0)
		var candidate := Vector3(center.x + sin(ang) * dist, alt, center.z + cos(ang) * dist)
		candidate.x = clampf(candidate.x, -6200.0, 6200.0)
		candidate.z = clampf(candidate.z, -6200.0, 6200.0)
		if map_gen.is_point_clear_of_mountains(candidate, 65.0):
			return candidate
	return Vector3(clampf(center.x + randf_range(-400.0, 400.0), -5900.0, 5900.0), 420.0, clampf(center.z - 750.0, -5900.0, 5900.0))

func _clear_dynamic_entities() -> void:
	_pending_wave_spawns.clear()
	_pending_spawn_supreme = false
	_spawn_stagger_frames = 0
	for c in _enemies_root.get_children():
		c.queue_free()
	for c in _vfx_root.get_children():
		c.queue_free()
	if DebrisSystem.active != null:
		DebrisSystem.active.clear_all()
	LaserPulse.clear_pool()
	if supreme_boss != null and is_instance_valid(supreme_boss):
		supreme_boss.queue_free()
		supreme_boss = null

func _on_enemy_hit(_from_mega: bool) -> void:
	hud.trigger_hit_marker()

func _on_mega_beam_started() -> void:
	pass

func _trigger_world_impact(world_pos: Vector3, heavy: bool, smear: float) -> void:
	if impact_ctrl == null:
		return
	var uv := Vector2(0.5, 0.5)
	if player != null and player.camera != null and not player.camera.is_position_behind(world_pos):
		var sp: Vector2 = player.camera.unproject_position(world_pos)
		var vp_sz: Vector2 = get_viewport().get_visible_rect().size
		if vp_sz.x > 1.0 and vp_sz.y > 1.0:
			uv = sp / vp_sz
	impact_ctrl.trigger_impact(uv, heavy, smear)

func _on_pillar_destroyed(center: Vector3, p_size: Vector3, stone_col: Color) -> void:
	if _vfx_root:
		var collapse := DestructionVFX.create_pillar_collapse(center, p_size, stone_col)
		_vfx_root.add_child(collapse)
		var xz: float = maxf(p_size.x, p_size.z)
		var crater := DestructionVFX.create_scorch(Vector3(center.x, 0.25, center.z), Vector3.UP, maxf(xz * 1.15, 68.0), 26.0, 1.5, 3)
		_vfx_root.add_child(crater)
	score += 200
	AudioManager.play_building_destroy(1.0)
	_trigger_world_impact(center, true, 0.024)
	hud.show_banner("¡PILAR ANIQUILADO!", Color(1.0, 0.72, 0.25), 1.4)

func _on_enemy_pillar_destroyed(center: Vector3, p_size: Vector3, stone_col: Color) -> void:
	if _vfx_root:
		var collapse := DestructionVFX.create_pillar_collapse(center, p_size, stone_col)
		_vfx_root.add_child(collapse)
		var xz: float = maxf(p_size.x, p_size.z)
		var crater := DestructionVFX.create_scorch(Vector3(center.x, 0.25, center.z), Vector3.UP, maxf(xz * 1.15, 68.0), 26.0, 1.5, 3)
		_vfx_root.add_child(crater)
	if player != null and is_instance_valid(player):
		var d: float = player.global_position.distance_to(center)
		AudioManager.play_building_destroy(clampf(1.0 - d / 2600.0, 0.25, 1.0))
		if d < 1400.0:
			player.add_shake(lerpf(0.45, 0.08, d / 1400.0))
		if d < 1200.0 and player.camera != null and not player.camera.is_position_behind(center):
			_trigger_world_impact(center, false, 0.016)

func _on_enemy_killed(enemy: Node, from_mega: bool, world_pos: Vector3, score_val: int) -> void:
	kills += 1
	combo += 1
	_combo_timer = 3.8
	var mult: int = mini(combo, 5)
	score += score_val * mult * (2 if from_mega else 1)

	var tier: int = int(enemy.get("enemy_tier")) if "enemy_tier" in enemy else 0
	var is_mini_boss: bool = (tier == 2 or tier == 3)
	if "is_boss" in enemy:
		is_mini_boss = bool(enemy.get("is_boss"))
	if tier == 2:
		_jefe1_defeated = true
	elif tier == 3:
		_jefe2_defeated = true

	if is_mini_boss:
		AudioManager.play_boss_destroy()
	else:
		AudioManager.play_ship_destroy()

	if _jefe1_defeated and _jefe2_defeated and supreme_boss != null and is_instance_valid(supreme_boss) and supreme_boss.shield_active:
		supreme_boss.drop_shield()
		player.add_shake(0.85)

	var heavy_impact: bool = from_mega or is_mini_boss
	if is_mini_boss:
		_trigger_world_impact(world_pos, true, 0.024)
	elif from_mega:
		_trigger_world_impact(world_pos, true, 0.016)
	else:
		_trigger_world_impact(world_pos, false, 0.014)
	player.add_shake(0.52 if heavy_impact else 0.28)

	if from_mega:
		hud.show_banner("¡ANIQUILACIÓN SUPREMA!" if combo < 2 else "¡COMBO x%d — ANIQUILADO!" % combo, Color(0.25, 0.96, 1.0), 1.5)
	elif combo >= 2:
		hud.show_banner("¡RACHA x%d!" % combo, Color(1.0, 0.86, 0.25), 1.3)

func _on_supreme_boss_destroyed(_boss: SupremeBoss, from_mega: bool, world_pos: Vector3, _tier: int, score_val: int) -> void:
	kills += 1
	score += score_val * (2 if from_mega else 1)
	_supreme_boss_variant = (_supreme_boss_variant + 1) % 4
	AudioManager.play_final_boss_destroy()
	_trigger_world_impact(world_pos, true, 0.030)
	player.add_shake(0.95)
	supreme_boss = null

func _on_player_damaged(amount: float) -> void:
	hud.trigger_damage_flash()
	if amount >= 18.0 and impact_ctrl != null:
		impact_ctrl.trigger_impact(Vector2(0.5, 0.5), false, 0.015)

func _on_player_died() -> void:
	_save_progress(true)
	state = GameState.GAME_OVER
	AudioManager.stop_all_loops()
	player.controls_enabled = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.set_screen_state(false, false, true, wave, score, kills)
