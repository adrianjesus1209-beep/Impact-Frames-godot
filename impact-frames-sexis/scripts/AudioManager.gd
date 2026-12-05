class_name AudioManager
extends Node

const POOL_SIZE: int = 18
const BGM_VOLUME_LINEAR: float = 0.50

static var instance: AudioManager = null

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_meta: Array[Dictionary] = []
var _pool_cursor: int = 0
var _last_play_ms: Dictionary = {}

var _bgm_player: AudioStreamPlayer
var _bgm_volume_linear: float = BGM_VOLUME_LINEAR
var _sfx_volume_linear: float = 1.0
var _bgm_duck_timer: float = 0.0
var _bgm_fade_in_timer: float = 0.0
var _bgm_fade_in_total: float = 0.0
var _player_spin_player: AudioStreamPlayer
var _player_spin_was_active: bool = false
var _player_mega_player: AudioStreamPlayer
var _player_mega_stopping: bool = false
var _enemy_mega_player: AudioStreamPlayer
var _enemy_beam_ttl: float = 0.0
var _enemy_beam_intensity: float = 0.0
var _flight_slow_player: AudioStreamPlayer
var _flight_normal_player: AudioStreamPlayer
var _flight_fast_player: AudioStreamPlayer
var _flight_active: bool = false
var _flight_state: int = 0

func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_all_streams()
	_build_players()

func _exit_tree() -> void:
	for p in _pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_pool.clear()
	_pool_meta.clear()
	if is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null
	if is_instance_valid(_player_spin_player):
		_player_spin_player.stop()
		_player_spin_player.stream = null
	if is_instance_valid(_player_mega_player):
		_player_mega_player.stop()
		_player_mega_player.stream = null
	if is_instance_valid(_enemy_mega_player):
		_enemy_mega_player.stop()
		_enemy_mega_player.stream = null
	if is_instance_valid(_flight_slow_player):
		_flight_slow_player.stop()
		_flight_slow_player.stream = null
	if is_instance_valid(_flight_normal_player):
		_flight_normal_player.stop()
		_flight_normal_player.stream = null
	if is_instance_valid(_flight_fast_player):
		_flight_fast_player.stop()
		_flight_fast_player.stream = null
	_flight_active = false
	_bgm_duck_timer = 0.0
	_player_spin_was_active = false
	_player_mega_stopping = false
	_streams.clear()
	_last_play_ms.clear()
	if instance == self:
		instance = null

func _load_mp3(res_path: String, should_loop: bool) -> AudioStream:
	var st: AudioStream = null
	if FileAccess.file_exists(res_path):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
		if not bytes.is_empty():
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			st = mp3
	if st == null and ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is AudioStream:
			st = loaded as AudioStream
	if st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = should_loop
	return st

func _load_all_streams() -> void:
	_streams = {
		&"bgm": _load_mp3("res://assets/audio/fondo.mp3", true),
		&"spin_player": _load_mp3("res://assets/audio/espiral.mp3", false),
		&"laser": _load_mp3("res://assets/audio/laser.mp3", false),
		&"homing": _load_mp3("res://assets/audio/laseres_teledirigidos.mp3", false),
		&"mega_player": _load_mp3("res://assets/audio/mega_rayo_yo.mp3", true),
		&"mega_enemy": _load_mp3("res://assets/audio/mega_rayo_enemigos.mp3", true),
		&"ship_destroy": _load_mp3("res://assets/audio/destruccion_naves.mp3", false),
		&"building_destroy": _load_mp3("res://assets/audio/destruccion_edificios.mp3", false),
		&"boss_destroy": _load_mp3("res://assets/audio/destruccion_jefes.mp3", false),
		&"final_boss_activate": _load_mp3("res://assets/audio/activacion_jefe_final.mp3", false),
		&"final_boss_destroy": _load_mp3("res://assets/audio/destruccion_ultimo_jefe.mp3", false),
		&"flight_slow": _load_mp3("res://assets/audio/vuelos/lento.mp3", true),
		&"flight_normal": _load_mp3("res://assets/audio/vuelos/normal.mp3", true),
		&"flight_fast": _load_mp3("res://assets/audio/vuelos/rapido.mp3", true),
		&"ui_hover": _load_mp3("res://assets/audio/efectos/boton_hover.mp3", false),
		&"ui_click": _load_mp3("res://assets/audio/efectos/boton_click.mp3", false),
		&"ui_start": _load_mp3("res://assets/audio/efectos/iniciar.mp3", false),
		&"ui_pause_pop": _load_mp3("res://assets/audio/efectos/pausa_pop.mp3", false),
		&"ui_pause_click": _load_mp3("res://assets/audio/efectos/pausa_click.mp3", false),
		&"ui_pause_tone": _load_mp3("res://assets/audio/efectos/pausa_tono.mp3", false),
		&"ui_pause_trans": _load_mp3("res://assets/audio/efectos/pausa_transicion.mp3", false),
		&"ui_load_click": _load_mp3("res://assets/audio/efectos/carga_click.mp3", false),
		&"ui_load_start": _load_mp3("res://assets/audio/efectos/carga_inicio.mp3", false)
	}

func _build_players() -> void:
	_pool_meta.clear()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPool_%d" % i
		add_child(p)
		_pool.append(p)
		_pool_meta.append({
			"base_db": 0.0,
			"safe_end": 0.0,
			"fade_dur": 0.0,
			"elapsed": 0.0,
			"pitch": 1.0,
		})

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BackgroundMusic"
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.stream = _streams.get(&"bgm")
	_bgm_player.volume_db = -80.0
	add_child(_bgm_player)

	_player_spin_player = AudioStreamPlayer.new()
	_player_spin_player.name = "PlayerSpinSFX"
	_player_spin_player.stream = _streams.get(&"spin_player")
	add_child(_player_spin_player)

	_player_mega_player = AudioStreamPlayer.new()
	_player_mega_player.name = "PlayerMegaBeamSFX"
	_player_mega_player.stream = _streams.get(&"mega_player")
	add_child(_player_mega_player)

	_enemy_mega_player = AudioStreamPlayer.new()
	_enemy_mega_player.name = "EnemyMegaBeamSFX"
	_enemy_mega_player.stream = _streams.get(&"mega_enemy")
	add_child(_enemy_mega_player)

	_flight_slow_player = AudioStreamPlayer.new()
	_flight_slow_player.name = "FlightSlowSFX"
	_flight_slow_player.stream = _streams.get(&"flight_slow")
	_flight_slow_player.volume_db = -80.0
	add_child(_flight_slow_player)

	_flight_normal_player = AudioStreamPlayer.new()
	_flight_normal_player.name = "FlightNormalSFX"
	_flight_normal_player.stream = _streams.get(&"flight_normal")
	_flight_normal_player.volume_db = -80.0
	add_child(_flight_normal_player)

	_flight_fast_player = AudioStreamPlayer.new()
	_flight_fast_player.name = "FlightFastSFX"
	_flight_fast_player.stream = _streams.get(&"flight_fast")
	_flight_fast_player.volume_db = -80.0
	add_child(_flight_fast_player)

func _bgm_base_db() -> float:
	return -80.0 if _bgm_volume_linear <= 0.001 else linear_to_db(_bgm_volume_linear)

func _sfx_gain_db() -> float:
	return -80.0 if _sfx_volume_linear <= 0.001 else linear_to_db(_sfx_volume_linear)

static func set_music_volume(linear: float) -> void:
	if instance == null:
		return
	instance._bgm_volume_linear = clampf(linear, 0.0, 1.0)
	if is_instance_valid(instance._bgm_player):
		if instance._bgm_fade_in_total <= 0.0:
			instance._bgm_player.volume_db = instance._bgm_base_db()

static func warmup_bgm() -> void:
	if instance == null or not is_instance_valid(instance._bgm_player):
		return
	if instance._bgm_player.stream == null:
		return
	instance._bgm_player.volume_db = -80.0
	instance._bgm_player.play()
	instance._bgm_player.seek(0.0)
	instance._bgm_player.stop()

static func play_bgm_fade_in(duration: float = 3.0) -> void:
	if instance == null or not is_instance_valid(instance._bgm_player):
		return
	if instance._bgm_player.stream == null:
		return
	instance._bgm_fade_in_total = maxf(0.1, duration)
	instance._bgm_fade_in_timer = 0.0
	instance._bgm_player.volume_db = -80.0
	if not instance._bgm_player.playing:
		instance._bgm_player.play()

static func stop_bgm() -> void:
	if instance == null:
		return
	instance._bgm_fade_in_total = 0.0
	instance._bgm_fade_in_timer = 0.0
	if is_instance_valid(instance._bgm_player):
		instance._bgm_player.stop()

static func get_music_volume() -> float:
	return instance._bgm_volume_linear if instance != null else BGM_VOLUME_LINEAR

static func set_sfx_volume(linear: float) -> void:
	if instance == null:
		return
	instance._sfx_volume_linear = clampf(linear, 0.0, 1.0)

static func get_sfx_volume() -> float:
	return instance._sfx_volume_linear if instance != null else 1.0

func _process(delta: float) -> void:
	if _bgm_fade_in_total > 0.0 and is_instance_valid(_bgm_player):
		_bgm_fade_in_timer += delta
		var progress: float = clampf(_bgm_fade_in_timer / _bgm_fade_in_total, 0.0, 1.0)
		var current_linear: float = _bgm_volume_linear * progress
		_bgm_player.volume_db = -80.0 if current_linear <= 0.001 else linear_to_db(current_linear)
		if progress >= 1.0:
			_bgm_fade_in_total = 0.0
			_bgm_player.volume_db = _bgm_base_db()

	for i in range(_pool.size()):
		var p: AudioStreamPlayer = _pool[i]
		if not is_instance_valid(p) or not p.playing:
			continue
		var meta: Dictionary = _pool_meta[i]
		var safe_end: float = float(meta["safe_end"])
		if safe_end <= 0.0:
			continue
		var elapsed: float = float(meta["elapsed"]) + delta * float(meta["pitch"])
		meta["elapsed"] = elapsed
		if elapsed >= safe_end:
			p.volume_db = -80.0
			p.stop()
			continue
		var fade_dur: float = float(meta["fade_dur"])
		var fade_start: float = safe_end - fade_dur
		if elapsed > fade_start and fade_dur > 0.001:
			var t: float = clampf((elapsed - fade_start) / fade_dur, 0.0, 1.0)
			# Smooth cosine-style power curve down to -80 dB eliminates MP3 end clicks
			var curve: float = t * t * (3.0 - 2.0 * t)
			p.volume_db = lerpf(float(meta["base_db"]), -80.0, curve)

	if _player_mega_player != null and _player_mega_stopping:
		if _player_mega_player.playing:
			_player_mega_player.volume_db -= (delta / 0.44) * 71.0
			if _player_mega_player.volume_db <= -72.0:
				_player_mega_player.stop()
				_player_mega_stopping = false
		else:
			_player_mega_stopping = false

	if _bgm_duck_timer > 0.0:
		_bgm_duck_timer = maxf(0.0, _bgm_duck_timer - delta)
	if _bgm_fade_in_total <= 0.0 and is_instance_valid(_bgm_player) and _bgm_player.playing:
		var base_bgm_db: float = _bgm_base_db()
		var duck_active: bool = _bgm_duck_timer > 0.0 or _enemy_beam_ttl > 0.0
		var target_bgm_db: float = -80.0 if _bgm_volume_linear <= 0.001 else (base_bgm_db - (6.0 if duck_active else 0.0))
		_bgm_player.volume_db = lerpf(_bgm_player.volume_db, target_bgm_db, 1.0 - exp(-8.0 * delta))

	if _enemy_mega_player == null:
		return
	if _enemy_beam_ttl > 0.0:
		_enemy_beam_ttl = maxf(0.0, _enemy_beam_ttl - delta)
		var target_db: float = lerpf(-8.5, -2.0, clampf(_enemy_beam_intensity, 0.0, 1.0)) + _sfx_gain_db()
		_enemy_mega_player.volume_db = lerpf(_enemy_mega_player.volume_db, target_db, 1.0 - exp(-14.0 * delta))
		if _enemy_beam_ttl <= 0.0:
			_enemy_beam_intensity = 0.0
	else:
		if _enemy_mega_player.playing:
			_enemy_mega_player.volume_db -= (delta / 0.224) * 70.0
			if _enemy_mega_player.volume_db <= -72.0:
				_enemy_mega_player.stop()

	# Player flight audio crossfade (0: normal, 1: slow, 2: fast)
	var sfx_gain: float = _sfx_gain_db()
	var slow_target: float = (-2.0 + sfx_gain) if (_flight_active and _flight_state == 1) else -80.0
	var normal_target: float = (-2.5 + sfx_gain) if (_flight_active and _flight_state == 0) else -80.0
	var fast_target: float = (-6.5 + sfx_gain) if (_flight_active and _flight_state == 2) else -80.0

	if _flight_slow_player != null:
		if _flight_slow_player.playing:
			_flight_slow_player.volume_db = lerpf(_flight_slow_player.volume_db, slow_target, 1.0 - exp(-15.0 * delta))
		elif _flight_active and _flight_state == 1:
			_flight_slow_player.volume_db = slow_target
			_flight_slow_player.play()

	if _flight_normal_player != null:
		if _flight_normal_player.playing:
			_flight_normal_player.volume_db = lerpf(_flight_normal_player.volume_db, normal_target, 1.0 - exp(-15.0 * delta))
		elif _flight_active and _flight_state == 0:
			_flight_normal_player.volume_db = normal_target
			_flight_normal_player.play()

	if _flight_fast_player != null:
		if _flight_fast_player.playing:
			_flight_fast_player.volume_db = lerpf(_flight_fast_player.volume_db, fast_target, 1.0 - exp(-15.0 * delta))
		elif _flight_active and _flight_state == 2:
			_flight_fast_player.volume_db = fast_target
			_flight_fast_player.play()

func _play_one_shot(key: StringName, min_gap_ms: int, volume_db: float, pitch_scale: float = 1.0, cooldown_key: StringName = &"") -> void:
	var st: AudioStream = _streams.get(key) as AudioStream
	if st == null or _pool.is_empty():
		return
	var cd_key: StringName = key if cooldown_key == &"" else cooldown_key
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_last_play_ms.get(cd_key, -99999))
	if now_ms - prev_ms < min_gap_ms:
		return
	_last_play_ms[cd_key] = now_ms

	var chosen: AudioStreamPlayer = null
	var chosen_idx: int = -1
	for step in range(_pool.size()):
		var idx: int = (_pool_cursor + step) % _pool.size()
		var cand: AudioStreamPlayer = _pool[idx]
		if not cand.playing:
			chosen = cand
			chosen_idx = idx
			_pool_cursor = (idx + 1) % _pool.size()
			break
	if chosen == null:
		chosen_idx = _pool_cursor
		chosen = _pool[chosen_idx]
		_pool_cursor = (_pool_cursor + 1) % _pool.size()

	var slen: float = st.get_length()
	var safe_end: float = maxf(0.06, slen - 0.032) if slen > 0.0 else 0.0
	var fade_dur: float = clampf(slen * 0.175, 0.064, 0.208) if slen > 0.0 else 0.0
	var eff_db: float = volume_db + _sfx_gain_db()
	if chosen_idx >= 0 and chosen_idx < _pool_meta.size():
		_pool_meta[chosen_idx] = {
			"base_db": eff_db,
			"safe_end": safe_end,
			"fade_dur": fade_dur,
			"elapsed": 0.0,
			"pitch": maxf(0.1, pitch_scale),
		}

	chosen.stream = st
	chosen.volume_db = eff_db
	chosen.pitch_scale = pitch_scale
	chosen.play()

static func play_laser(supercharged: bool = false) -> void:
	if instance == null:
		return
	var vol: float = 2.0 if supercharged else 0.5
	var pitch: float = 0.86 if supercharged else randf_range(0.95, 1.07)
	instance._play_one_shot(&"laser", 50, vol, pitch)

static func play_homing_lasers(ray_count: int = 6) -> void:
	if instance == null:
		return
	var t: float = clampf(float(ray_count) / 24.0, 0.0, 1.0)
	var vol: float = lerpf(-3.5, -0.5, t)
	instance._play_one_shot(&"homing", 120, vol, randf_range(0.95, 1.05))

static func play_enemy_laser(atten: float = 1.0, heavy: bool = false) -> void:
	if instance == null:
		return
	var vol: float = lerpf(-13.0, -6.0, clampf(atten, 0.0, 1.0)) + (1.5 if heavy else 0.0)
	var pitch: float = randf_range(0.64, 0.74) if heavy else randf_range(0.76, 0.86)
	instance._play_one_shot(&"laser", 110, vol, pitch, &"enemy_laser")

static func play_enemy_homing(atten: float = 1.0, heavy: bool = false) -> void:
	if instance == null:
		return
	var vol: float = lerpf(-12.0, -5.5, clampf(atten, 0.0, 1.0)) + (1.5 if heavy else 0.0)
	var pitch: float = randf_range(0.70, 0.80) if heavy else randf_range(0.80, 0.90)
	instance._play_one_shot(&"homing", 220, vol, pitch, &"enemy_homing")

static func update_player_mega_beam(power: float, is_firing: bool = false, tail_ratio: float = 1.0) -> void:
	if instance == null or instance._player_mega_player == null:
		return
	var p: AudioStreamPlayer = instance._player_mega_player
	if p.stream == null:
		return
	if is_firing and power > 0.008:
		var was_stopping: bool = instance._player_mega_stopping
		instance._player_mega_stopping = false
		var clamped_p: float = clampf(power, 0.0, 1.0)
		var end_inv: float = 1.0 - clampf(tail_ratio, 0.0, 1.0)
		var fade_curve: float = end_inv * end_inv
		var target_db: float = lerpf(-1.0, -72.0, fade_curve) + instance._sfx_gain_db()
		p.pitch_scale = lerpf(0.94, 1.04, clamped_p)
		if not p.playing or was_stopping:
			p.volume_db = target_db
			p.play(0.0)
		else:
			p.volume_db = lerpf(p.volume_db, target_db, 0.28)
	else:
		if p.playing:
			instance._player_mega_stopping = true

static func keep_enemy_beam_alive(intensity: float = 1.0) -> void:
	if instance == null or instance._enemy_mega_player == null:
		return
	var p: AudioStreamPlayer = instance._enemy_mega_player
	if p.stream == null:
		return
	instance._enemy_beam_ttl = 0.16
	instance._enemy_beam_intensity = maxf(instance._enemy_beam_intensity, clampf(intensity, 0.25, 1.0))
	if not p.playing:
		p.volume_db = lerpf(-8.5, -2.0, clampf(instance._enemy_beam_intensity, 0.0, 1.0)) + instance._sfx_gain_db()
		p.play(0.0)

static func play_ship_destroy() -> void:
	if instance == null:
		return
	instance._play_one_shot(&"ship_destroy", 60, -3.5, randf_range(0.92, 1.08))

static func play_building_destroy(atten: float = 1.0) -> void:
	if instance == null:
		return
	var vol: float = lerpf(-4.5, 4.0, clampf(atten, 0.0, 1.0))
	instance._play_one_shot(&"building_destroy", 75, vol, randf_range(0.92, 1.06))

static func play_boss_destroy() -> void:
	if instance == null:
		return
	instance._bgm_duck_timer = maxf(instance._bgm_duck_timer, 2.0)
	instance._play_one_shot(&"boss_destroy", 100, 1.5, 1.0)

static func play_final_boss_activation() -> void:
	if instance == null:
		return
	instance._bgm_duck_timer = maxf(instance._bgm_duck_timer, 4.2)
	instance._play_one_shot(&"final_boss_activate", 400, 2.0, 1.0)

static func play_final_boss_destroy() -> void:
	if instance == null:
		return
	instance._bgm_duck_timer = maxf(instance._bgm_duck_timer, 5.5)
	instance._play_one_shot(&"final_boss_destroy", 400, 2.5, 1.0)

static func update_player_spin(active: bool) -> void:
	if instance == null or instance._player_spin_player == null:
		return
	var p: AudioStreamPlayer = instance._player_spin_player
	if p.stream == null:
		return
	if active:
		if not instance._player_spin_was_active:
			p.volume_db = 2.0 + instance._sfx_gain_db()
			p.pitch_scale = 1.0
			p.play(0.0)
		instance._player_spin_was_active = true
	else:
		if p.playing:
			p.stop()
		instance._player_spin_was_active = false

static func update_player_flight(state: int, active: bool = true) -> void:
	if instance == null:
		return
	var prev_state: int = instance._flight_state
	var prev_active: bool = instance._flight_active
	instance._flight_active = active
	instance._flight_state = state
	if active:
		var sfx_gain: float = instance._sfx_gain_db()
		var target_player: AudioStreamPlayer = null
		var target_db: float = 0.0
		if state == 0:
			target_player = instance._flight_normal_player
			target_db = -2.5 + sfx_gain
		elif state == 1:
			target_player = instance._flight_slow_player
			target_db = -2.0 + sfx_gain
		elif state == 2:
			target_player = instance._flight_fast_player
			target_db = -6.5 + sfx_gain

		if target_player != null:
			if not target_player.playing:
				target_player.volume_db = target_db
				target_player.play()
			elif not prev_active:
				target_player.volume_db = target_db

		if instance._flight_slow_player != null and not instance._flight_slow_player.playing:
			instance._flight_slow_player.volume_db = -80.0
			instance._flight_slow_player.play()
		if instance._flight_normal_player != null and not instance._flight_normal_player.playing:
			instance._flight_normal_player.volume_db = -80.0
			instance._flight_normal_player.play()
		if instance._flight_fast_player != null and not instance._flight_fast_player.playing:
			instance._flight_fast_player.volume_db = -80.0
			instance._flight_fast_player.play()

static func stop_all_loops() -> void:
	if instance == null:
		return
	instance._enemy_beam_ttl = 0.0
	instance._enemy_beam_intensity = 0.0
	instance._bgm_duck_timer = 0.0
	instance._player_mega_stopping = false
	instance._player_spin_was_active = false
	instance._flight_active = false
	if instance._flight_slow_player != null and instance._flight_slow_player.playing:
		instance._flight_slow_player.stop()
	if instance._flight_normal_player != null and instance._flight_normal_player.playing:
		instance._flight_normal_player.stop()
	if instance._flight_fast_player != null and instance._flight_fast_player.playing:
		instance._flight_fast_player.stop()
	if instance._player_spin_player != null and instance._player_spin_player.playing:
		instance._player_spin_player.stop()
	if instance._player_mega_player != null and instance._player_mega_player.playing:
		instance._player_mega_player.stop()
	if instance._enemy_mega_player != null and instance._enemy_mega_player.playing:
		instance._enemy_mega_player.stop()

# ==========================================
# UI & BUTTON SOUND EFFECTS
# ==========================================
static func play_ui_hover() -> void:
	if instance == null:
		return
	instance._play_one_shot(&"ui_hover", 35, -2.5, randf_range(0.97, 1.03))

static func play_ui_click() -> void:
	if instance == null:
		return
	instance._play_one_shot(&"ui_click", 45, 1.0, 1.0)

static func play_ui_start() -> void:
	if instance == null:
		return
	instance._play_one_shot(&"ui_start", 100, 2.0, 1.0)

static func play_ui_pause_pop() -> void:
	if instance == null:
		return
	instance._play_one_shot(&"ui_pause_pop", 100, 2.0, 1.0)

static func play_ui_pause_click() -> void:
	if instance == null:
		return
	instance._play_one_shot(&"ui_pause_click", 45, 1.2, 1.0)

static func play_ui_pause_tone() -> void:
	if instance == null:
		return
	instance._play_one_shot(&"ui_pause_tone", 60, 1.0, 1.0)

static func play_ui_pause_trans() -> void:
	if instance == null:
		return
	instance._play_one_shot(&"ui_pause_trans", 60, 1.0, 1.0)

static func play_ui_load_click() -> void:
	if instance == null:
		return
	instance._play_one_shot(&"ui_load_click", 50, 1.2, 1.0)

static func play_ui_load_start() -> void:
	if instance == null:
		return
	instance._play_one_shot(&"ui_load_start", 100, 1.8, 1.0)
