class_name LoadingScreen
extends CanvasLayer

signal loading_finished()
signal _start_input_received()

const ASSETS_DIR: String = "res://assets/ui/carga"
const BG_PATH: String = ASSETS_DIR + "/logo_inicio-carga.jpg"
const SPINNER_DIR: String = ASSETS_DIR + "/circulo de carga"

const COL_BG_VEIL := Color(0.02, 0.03, 0.05, 0.48)
const COL_ORANGE := Color(1.0, 0.56, 0.20, 1.0)
const COL_TEXT_WHITE := Color(0.95, 0.97, 1.0, 1.0)
const COL_TEXT_DIM := Color(0.60, 0.68, 0.76, 0.90)

var _root: Control
var _bg_rect: TextureRect
var _spinner_rect: TextureRect
var _status_lbl: Label
var _percent_lbl: Label
var _bar_fill: ColorRect
var _bar_bg: ColorRect

var _spinner_frames: Array[Texture2D] = []
var _spinner_frame_idx: int = 0
var _spinner_timer: float = 0.0
const SPINNER_FPS: float = 16.0

var _target_progress: float = 0.0
var _display_progress: float = 0.0
var _bar_box: VBoxContainer
var _loading_corner_box: HBoxContainer
var _loading_txt_lbl: Label
var _press_any_lbl: Label
var _waiting_for_any_input: bool = false
var _pulse_time: float = 0.0

func _init() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_load_assets()
	_build_ui()

func _load_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

func _load_assets() -> void:
	_spinner_frames.clear()
	for i in range(1, 14):
		var p: String = "%s/%d.png" % [SPINNER_DIR, i]
		var tex: Texture2D = _load_tex(p)
		if tex != null:
			_spinner_frames.append(tex)

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# Fullscreen background
	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var bg_tex: Texture2D = _load_tex(BG_PATH)
	if bg_tex != null:
		_bg_rect.texture = bg_tex
	_root.add_child(_bg_rect)

	# Tactical dark tint veil
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = COL_BG_VEIL
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(veil)

	# Top branding header
	var top_box := VBoxContainer.new()
	top_box.anchor_left = 0.05
	top_box.anchor_top = 0.05
	top_box.anchor_right = 0.95
	top_box.anchor_bottom = 0.15
	top_box.offset_left = 0.0
	top_box.offset_top = 0.0
	top_box.offset_right = 0.0
	top_box.offset_bottom = 0.0
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top_box)

	var title_lbl := Label.new()
	title_lbl.text = "IMPACT FRAMES"
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	top_box.add_child(title_lbl)

	# Tactical Progress Bar (bottom center)
	_bar_box = VBoxContainer.new()
	_bar_box.anchor_left = 0.24
	_bar_box.anchor_top = 0.85
	_bar_box.anchor_right = 0.76
	_bar_box.anchor_bottom = 0.90
	_bar_box.offset_left = 0.0
	_bar_box.offset_top = 0.0
	_bar_box.offset_right = 0.0
	_bar_box.offset_bottom = 0.0
	_bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bar_box)

	var bar_container := Control.new()
	bar_container.custom_minimum_size = Vector2(0, 10)
	bar_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_box.add_child(bar_container)

	_bar_bg = ColorRect.new()
	_bar_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar_bg.color = Color(0.08, 0.11, 0.15, 0.85)
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_container.add_child(_bar_bg)

	_bar_fill = ColorRect.new()
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_top = 0.0
	_bar_fill.anchor_right = 0.0
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.color = COL_ORANGE
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_container.add_child(_bar_fill)

	# Bottom-right "LOADING" + spinner corner indicator
	_loading_corner_box = HBoxContainer.new()
	_loading_corner_box.anchor_left = 1.0
	_loading_corner_box.anchor_top = 1.0
	_loading_corner_box.anchor_right = 1.0
	_loading_corner_box.anchor_bottom = 1.0
	_loading_corner_box.offset_left = -310.0
	_loading_corner_box.offset_top = -92.0
	_loading_corner_box.offset_right = -34.0
	_loading_corner_box.offset_bottom = -28.0
	_loading_corner_box.alignment = BoxContainer.ALIGNMENT_END
	_loading_corner_box.add_theme_constant_override("separation", 12)
	_loading_corner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_loading_corner_box)

	_loading_txt_lbl = Label.new()
	_loading_txt_lbl.text = "LOADING..."
	_loading_txt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading_txt_lbl.add_theme_font_size_override("font_size", 20)
	_loading_txt_lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
	_loading_txt_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_loading_txt_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_loading_txt_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_loading_corner_box.add_child(_loading_txt_lbl)

	_spinner_rect = TextureRect.new()
	_spinner_rect.custom_minimum_size = Vector2(54, 54)
	_spinner_rect.pivot_offset = Vector2(27.0, 27.0)
	_spinner_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spinner_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if not _spinner_frames.is_empty():
		_spinner_rect.texture = _spinner_frames[0]
	_loading_corner_box.add_child(_spinner_rect)

	# Prompt shown after loading completes (replaces progress bar)
	_press_any_lbl = Label.new()
	_press_any_lbl.anchor_left = 0.15
	_press_any_lbl.anchor_top = 0.83
	_press_any_lbl.anchor_right = 0.85
	_press_any_lbl.anchor_bottom = 0.91
	_press_any_lbl.offset_left = 0.0
	_press_any_lbl.offset_top = 0.0
	_press_any_lbl.offset_right = 0.0
	_press_any_lbl.offset_bottom = 0.0
	_press_any_lbl.text = "PULSA CUALQUIER BOTÓN PARA EMPEZAR"
	_press_any_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press_any_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var thin_font := SystemFont.new()
	thin_font.font_names = PackedStringArray(["Segoe UI Light", "Calibri Light", "Segoe UI", "Arial"])
	thin_font.font_weight = 200
	_press_any_lbl.add_theme_font_override("font", thin_font)
	_press_any_lbl.add_theme_font_size_override("font_size", 19)
	_press_any_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98, 0.95))
	_press_any_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.90))
	_press_any_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_press_any_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_press_any_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_press_any_lbl.visible = false
	_root.add_child(_press_any_lbl)

func _input(event: InputEvent) -> void:
	if not _waiting_for_any_input:
		return
	var triggered: bool = false
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			triggered = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			triggered = true
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			triggered = true
	if triggered:
		_waiting_for_any_input = false
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		AudioManager.play_ui_click()
		_start_input_received.emit()

func _process(delta: float) -> void:
	# Animate spinner circle continuously
	if _spinner_rect != null and _loading_corner_box != null and _loading_corner_box.visible:
		_spinner_rect.rotation += delta * 4.2
	if not _spinner_frames.is_empty():
		_spinner_timer += delta
		if _spinner_timer >= (1.0 / SPINNER_FPS):
			_spinner_timer = 0.0
			_spinner_frame_idx = (_spinner_frame_idx + 1) % _spinner_frames.size()
			if _spinner_rect != null:
				_spinner_rect.texture = _spinner_frames[_spinner_frame_idx]

	# Smooth progress bar interpolation
	_display_progress = lerpf(_display_progress, _target_progress, 1.0 - exp(-14.0 * delta))
	if _bar_fill != null:
		_bar_fill.anchor_right = clampf(_display_progress, 0.0, 1.0)
	if _percent_lbl != null:
		_percent_lbl.text = "%d%%" % roundi(clampf(_display_progress * 100.0, 0.0, 100.0))
	if _waiting_for_any_input and _press_any_lbl != null:
		_pulse_time += delta
		_press_any_lbl.modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(_pulse_time * 3.6))

func set_progress(val: float, status_text: String = "") -> void:
	_target_progress = clampf(val, 0.0, 1.0)
	if not status_text.is_empty() and _status_lbl != null:
		_status_lbl.text = status_text

func run_preload_sequence(main_ref: Node, start_menu: Control) -> void:
	# 1. Enlace base
	set_progress(0.05, "INICIALIZANDO MOTOR TÁCTICO...")
	await get_tree().process_frame
	await get_tree().process_frame

	var sel_var: int = 0
	if start_menu != null and start_menu.has_method("get_selected_player_variant"):
		sel_var = clampi(int(start_menu.get_selected_player_variant()), 0, 3)

	# 2. Precarga fluida en hilo secundario de todas las unidades del catálogo (01..15)
	var total_units: int = 0
	if start_menu != null and start_menu.has_method("get_unit_count"):
		total_units = int(start_menu.get_unit_count())

	for i in range(total_units):
		var u_name: String = ""
		var u_path: String = ""
		if start_menu.has_method("get_unit_count") and "_showcase_meta" in start_menu:
			u_name = String(start_menu._showcase_meta[i]["name"])
		if start_menu.has_method("_get_unit_model_path"):
			u_path = String(start_menu._get_unit_model_path(i))

		var base_p: float = 0.06 + (float(i) / maxf(1.0, float(total_units))) * 0.78
		var span_p: float = 0.78 / maxf(1.0, float(total_units))
		var label_txt: String = "PRECARGANDO %02d/%02d: %s..." % [i + 1, total_units, u_name]
		set_progress(base_p, label_txt)
		await get_tree().process_frame

		if not u_path.is_empty():
			await _preload_model_yielding(u_path, base_p, span_p, label_txt)

		if start_menu != null and i == sel_var and start_menu.has_method("preload_showcase_unit"):
			start_menu.preload_showcase_unit(i)
		await get_tree().process_frame

	# 2b. Precargar las 4 unidades SAM terrestres (GroundMissileUnit)
	for sam_i in range(GroundMissileUnit.SAM_PATHS.size()):
		var s_base: float = 0.84 + float(sam_i) * 0.01
		set_progress(s_base, "PRECARGANDO BATERÍA SAM %02d/04..." % (sam_i + 1))
		await _preload_model_yielding(GroundMissileUnit.SAM_PATHS[sam_i], s_base, 0.01, "")
		await get_tree().process_frame

	# 3. Mapa táctico (Portanaves Vigilant + rampa), Armas, VFX, Shaders y Audio en VRAM
	set_progress(0.88, "DESPLEGANDO PORTANAVES VIGILANT Y SHADERS...")
	await get_tree().process_frame
	if main_ref != null and main_ref.has_method("_ensure_map_ready"):
		main_ref._ensure_map_ready()
	if main_ref != null and main_ref.has_method("_ensure_player_ready"):
		main_ref._ensure_player_ready()
	LaserPulse.warm_cache()
	HomingMissile.warm_cache()
	ExplosionVFX.warm_cache()
	DestructionVFX.warm_cache()
	AudioManager.warmup_bgm()
	if start_menu != null and start_menu.has_method("select_unit"):
		start_menu.select_unit(sel_var)
	await get_tree().process_frame
	await get_tree().process_frame

	# 9. Conclusión: ocultar barra/spinner y esperar a que el jugador pulse cualquier botón
	set_progress(1.0, "¡TODO CARGADO EN MEMORIA!")
	_display_progress = 1.0
	if _loading_corner_box != null:
		_loading_corner_box.visible = false
	if _bar_box != null:
		_bar_box.visible = false
	if _press_any_lbl != null:
		_press_any_lbl.visible = true
	if _root != null:
		_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_waiting_for_any_input = true
	await _start_input_received

	# Smoothly fade out loading screen
	if _root != null:
		var tw_fade := create_tween()
		tw_fade.tween_property(_root, "modulate:a", 0.0, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await tw_fade.finished

	loading_finished.emit()
	queue_free()

func _preload_model_yielding(u_path: String, base_p: float, span_p: float, label_txt: String) -> void:
	if u_path.is_empty() or JetVisual.is_model_ready(u_path) or JetVisual.is_model_failed(u_path):
		return
	JetVisual.request_model_async(u_path)
	var t_start: int = Time.get_ticks_msec()
	while not JetVisual.is_model_ready(u_path) and not JetVisual.is_model_failed(u_path):
		JetVisual.poll_model_async(u_path)
		var sub_p: float = JetVisual.get_model_load_progress(u_path)
		set_progress(base_p + span_p * sub_p, label_txt)
		await get_tree().process_frame
		if Time.get_ticks_msec() - t_start > 4500:
			JetVisual.preload_model_sync(u_path)
			break

func run_match_loading_sequence(main_ref: Node, target_wave: int, is_load: bool) -> void:
	set_progress(0.08, "INICIALIZANDO ESPACIO AÉREO Y MONOLITOS...")
	await get_tree().process_frame
	await get_tree().process_frame

	if main_ref.has_method("_ensure_map_ready"):
		main_ref._ensure_map_ready()
	if "map_gen" in main_ref and main_ref.map_gen != null:
		main_ref.map_gen.reset_pillars()
	set_progress(0.28, "MAPA TÁCTICO DESPLEGADO.")
	await get_tree().process_frame

	set_progress(0.48, "CALIBRANDO SISTEMAS DE PROPULSIÓN Y ARMAMENTO...")
	if main_ref.has_method("_ensure_player_ready"):
		main_ref._ensure_player_ready()
	if "player" in main_ref and main_ref.player != null:
		main_ref.player.reset_jet()
		main_ref.player.controls_enabled = false
	await get_tree().process_frame

	set_progress(0.68, "SINCRONIZANDO SHADERS Y BÚFERES DE RENDERIZADO...")
	main_ref.get_viewport().disable_3d = false
	if main_ref.has_method("_perform_fast_shader_warmup"):
		await main_ref._perform_fast_shader_warmup()
	await get_tree().process_frame

	set_progress(0.86, "RADAR: DESPLEGANDO ESCUADRÓN Y PORTANAVES (OLEADA %d)..." % target_wave)
	if main_ref.has_method("_prepare_match_entities"):
		main_ref._prepare_match_entities(target_wave, is_load)
	if main_ref.has_method("flush_pending_spawns_for_loading"):
		await main_ref.flush_pending_spawns_for_loading()
	for _warmup_f in range(3):
		await get_tree().process_frame

	set_progress(1.0, "¡DESPEGUE CONFIRMADO! BUENA CAZA, PILOTO.")
	_display_progress = 1.0
	await get_tree().create_timer(0.35).timeout

	if _root != null:
		var tw_fade := create_tween()
		tw_fade.tween_property(_root, "modulate:a", 0.0, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await tw_fade.finished

	if main_ref.has_method("_finalize_match_start"):
		main_ref._finalize_match_start(target_wave)

	loading_finished.emit()
	queue_free()
