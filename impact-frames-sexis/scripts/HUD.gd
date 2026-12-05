class_name HUD
extends CanvasLayer

const StartMenuScript = preload("res://scripts/StartMenu.gd")
const PauseMenuScript = preload("res://scripts/PauseMenu.gd")

const RADAR_RADIUS: float = 86.0
const RADAR_MARGIN: float = 24.0
const RADAR_RANGE: float = 2800.0
const ALT_MAX: float = 4000.0

signal start_requested()
signal save_requested()
signal load_requested()
signal resume_requested()
signal restart_requested()
signal menu_requested()
signal cycle_graphics_requested()
signal toggle_invert_requested()
signal cycle_time_requested()
signal music_volume_changed(vol: float)
signal sfx_volume_changed(vol: float)
signal player_variant_selected(variant: int)
signal quit_requested()

class TacticalOverlay:
	extends Control
	var hud_ref: HUD

	func _draw() -> void:
		if hud_ref != null:
			hud_ref.draw_tactical_overlay(self)

var _overlay: TacticalOverlay
var _player: PlayerJet

var _hp_panel: PanelContainer
var _hp_bar: ProgressBar
var _dmg_vignette: ColorRect

var _start_panel: Control
var _start_menu: Control
var _pause_panel: Control
var _pause_menu: Control
var _gameover_panel: Control
var _go_stats_lbl: Label

var _hit_marker_timer: float = 0.0
var _dmg_flash: float = 0.0
var _pulse_time: float = 0.0

var _perf_panel: PanelContainer
var _perf_lbl: Label
var _perf_accum: float = 0.0

var _cinema_top: ColorRect
var _cinema_bot: ColorRect
var _cinema_bar_h: float = 0.0
var _banner_box: VBoxContainer
var _banner_lbl: Label
var _banner_accent: ColorRect
var _banner_timer: float = 0.0
var _banner_total: float = 1.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func bind_player(p: PlayerJet) -> void:
	_player = p

func _build_ui() -> void:
	_dmg_vignette = ColorRect.new()
	_dmg_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dmg_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dmg_vignette.color = Color(0.95, 0.08, 0.05, 0.0)
	add_child(_dmg_vignette)

	_overlay = TacticalOverlay.new()
	_overlay.hud_ref = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)

	# Bottom-Left Minimalist Telemetry: ONLY Health Bar (no text)
	_hp_panel = PanelContainer.new()
	_hp_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hp_panel.offset_left = 20
	_hp_panel.offset_top = -46
	_hp_panel.offset_right = 278
	_hp_panel.offset_bottom = -20
	_hp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_panel_style(_hp_panel)
	var hp_sb := _hp_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if hp_sb != null:
		hp_sb.content_margin_left = 8
		hp_sb.content_margin_right = 8
		hp_sb.content_margin_top = 6
		hp_sb.content_margin_bottom = 6
	add_child(_hp_panel)

	_hp_bar = _make_bar(Color(0.20, 0.92, 0.56))
	_hp_bar.custom_minimum_size = Vector2(240, 14)
	_hp_panel.add_child(_hp_bar)

	_build_overlays()
	_build_perf_monitor()
	_build_cinematic_hud()

func _build_cinematic_hud() -> void:
	_cinema_top = ColorRect.new()
	_cinema_top.anchor_left = 0.0
	_cinema_top.anchor_top = 0.0
	_cinema_top.anchor_right = 1.0
	_cinema_top.anchor_bottom = 0.0
	_cinema_top.offset_left = 0.0
	_cinema_top.offset_top = 0.0
	_cinema_top.offset_right = 0.0
	_cinema_top.offset_bottom = 0.0
	_cinema_top.color = Color(0.01, 0.02, 0.04, 0.92)
	_cinema_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_top.visible = false
	add_child(_cinema_top)

	_cinema_bot = ColorRect.new()
	_cinema_bot.anchor_left = 0.0
	_cinema_bot.anchor_top = 1.0
	_cinema_bot.anchor_right = 1.0
	_cinema_bot.anchor_bottom = 1.0
	_cinema_bot.offset_left = 0.0
	_cinema_bot.offset_top = 0.0
	_cinema_bot.offset_right = 0.0
	_cinema_bot.offset_bottom = 0.0
	_cinema_bot.color = Color(0.01, 0.02, 0.04, 0.92)
	_cinema_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_bot.visible = false
	add_child(_cinema_bot)

	_banner_box = VBoxContainer.new()
	_banner_box.anchor_left = 0.15
	_banner_box.anchor_top = 0.0
	_banner_box.anchor_right = 0.85
	_banner_box.anchor_bottom = 0.0
	_banner_box.offset_left = 0.0
	_banner_box.offset_top = 64.0
	_banner_box.offset_right = 0.0
	_banner_box.offset_bottom = 116.0
	_banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_box.add_theme_constant_override("separation", 4)
	_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_box.visible = false
	add_child(_banner_box)

	_banner_lbl = _make_label("", 22, Color(0.35, 0.96, 1.0))
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.05, 0.95))
	_banner_lbl.add_theme_constant_override("outline_size", 5)
	_banner_box.add_child(_banner_lbl)

	var accent_center := CenterContainer.new()
	accent_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_box.add_child(accent_center)

	_banner_accent = ColorRect.new()
	_banner_accent.custom_minimum_size = Vector2(340.0, 2.0)
	_banner_accent.color = Color(0.35, 0.96, 1.0, 0.85)
	_banner_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent_center.add_child(_banner_accent)

func _build_perf_monitor() -> void:
	_perf_panel = PanelContainer.new()
	_perf_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_perf_panel.offset_left = 14
	_perf_panel.offset_top = 14
	_perf_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.04, 0.07, 0.78)
	sb.border_color = Color(0.20, 0.85, 0.95, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_perf_panel.add_theme_stylebox_override("panel", sb)
	add_child(_perf_panel)

	_perf_lbl = _make_label("", 13, Color(0.75, 0.98, 0.85))
	_perf_panel.add_child(_perf_lbl)

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_F3 and _perf_panel != null:
			_perf_panel.visible = not _perf_panel.visible
			_perf_accum = 0.25
			get_viewport().set_input_as_handled()

func _build_overlays() -> void:
	# Start Screen (Zone of the Enders holographic menu + live 3D enemy/player carousel)
	_start_menu = StartMenuScript.new()
	_start_menu.name = "StartMenu"
	_start_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_panel = _start_menu
	add_child(_start_menu)
	_start_menu.start_requested.connect(func() -> void: start_requested.emit())
	_start_menu.load_requested.connect(func() -> void: load_requested.emit())
	_start_menu.cycle_graphics_requested.connect(func() -> void: cycle_graphics_requested.emit())
	_start_menu.cycle_time_requested.connect(func() -> void: cycle_time_requested.emit())
	_start_menu.toggle_invert_requested.connect(func() -> void: toggle_invert_requested.emit())
	_start_menu.music_volume_changed.connect(func(v: float) -> void: music_volume_changed.emit(v))
	_start_menu.sfx_volume_changed.connect(func(v: float) -> void: sfx_volume_changed.emit(v))
	_start_menu.player_variant_selected.connect(func(v: int) -> void: player_variant_selected.emit(v))
	_start_menu.quit_requested.connect(func() -> void: quit_requested.emit())

	# Radial Pause Menu (assets/ui/pausa)
	_pause_menu = PauseMenuScript.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.visible = false
	_pause_panel = _pause_menu
	add_child(_pause_menu)
	_pause_menu.resume_requested.connect(func() -> void: resume_requested.emit())
	_pause_menu.save_requested.connect(func() -> void: save_requested.emit())
	_pause_menu.load_requested.connect(func() -> void: load_requested.emit())
	_pause_menu.restart_requested.connect(func() -> void: restart_requested.emit())
	_pause_menu.menu_requested.connect(func() -> void: menu_requested.emit())
	_pause_menu.cycle_graphics_requested.connect(func() -> void: cycle_graphics_requested.emit())
	_pause_menu.cycle_time_requested.connect(func() -> void: cycle_time_requested.emit())
	_pause_menu.toggle_invert_requested.connect(func() -> void: toggle_invert_requested.emit())
	_pause_menu.music_volume_changed.connect(func(v: float) -> void: music_volume_changed.emit(v))
	_pause_menu.sfx_volume_changed.connect(func(v: float) -> void: sfx_volume_changed.emit(v))
	_pause_menu.quit_requested.connect(func() -> void: quit_requested.emit())

	# Game Over Screen
	_gameover_panel = _make_center_modal(Vector2(480, 345))
	_gameover_panel.visible = false
	add_child(_gameover_panel)
	var gv := _modal_vbox(_gameover_panel)
	var g_title := _make_label("CAZA DERRIBADO", 30, Color(1.0, 0.30, 0.22))
	g_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gv.add_child(g_title)

	_go_stats_lbl = _make_label("", 18, Color(0.95, 0.97, 1.0))
	_go_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gv.add_child(_go_stats_lbl)

	var g_restart_btn := _make_button("VOLVER A VOLAR [R / CLIC]")
	g_restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	gv.add_child(g_restart_btn)

	var g_quit_btn := _make_button("SALIR")
	g_quit_btn.pressed.connect(func() -> void: quit_requested.emit())
	gv.add_child(g_quit_btn)

func _apply_panel_style(ctrl: Control) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.12, 0.72)
	sb.border_color = Color(0.18, 0.78, 0.96, 0.65)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	ctrl.add_theme_stylebox_override("panel", sb)

func _make_center_modal(sz: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -sz.x * 0.5
	p.offset_right = sz.x * 0.5
	p.offset_top = -sz.y * 0.5
	p.offset_bottom = sz.y * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.10, 0.88)
	sb.border_color = Color(0.20, 0.88, 1.0, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	p.add_theme_stylebox_override("panel", sb)
	return p

func _modal_vbox(parent: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	parent.add_child(v)
	return v

func _make_label(txt: String, font_sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l

func _make_bar(fill_col: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.12, 0.18, 0.85)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar

func _make_button(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(220, 44)
	b.add_theme_font_size_override("font_size", 17)
	return b

func set_screen_state(show_start: bool, show_pause: bool, show_gameover: bool, wave: int = 1, score: int = 0, kills: int = 0) -> void:
	_start_panel.visible = show_start
	_pause_panel.visible = show_pause
	if _pause_menu != null and not show_pause:
		_pause_menu.close_subpanels()
	_gameover_panel.visible = show_gameover
	if _hp_panel != null:
		_hp_panel.visible = not show_start
	if show_gameover:
		_go_stats_lbl.text = "Oleada alcanzada: %d\nPuntos totales: %d\nAviones aniquilados: %d" % [wave, score, kills]

func set_graphics_label(mode_name: String) -> void:
	if _start_menu != null and _start_menu.has_method("set_graphics_label"):
		_start_menu.set_graphics_label(mode_name)
	if _pause_menu != null and _pause_menu.has_method("set_graphics_label"):
		_pause_menu.set_graphics_label(mode_name)

func set_time_of_day_label(mode_name: String) -> void:
	if _start_menu != null:
		_start_menu.set_time_of_day_label(mode_name)
	if _pause_menu != null:
		_pause_menu.set_time_of_day_label(mode_name)

func set_save_info(has_save: bool, saved_wave: int, saved_score: int) -> void:
	if _start_menu != null:
		_start_menu.set_save_info(has_save, saved_wave, saved_score)

func set_invert_y_label(inverted: bool) -> void:
	if _start_menu != null:
		_start_menu.set_invert_y(inverted)
	if _pause_menu != null:
		_pause_menu.set_invert_y(inverted)

func set_audio_volume_labels(music_vol: float, sfx_vol: float) -> void:
	if _start_menu != null:
		_start_menu.set_volumes(music_vol, sfx_vol)
	if _pause_menu != null:
		_pause_menu.set_volumes(music_vol, sfx_vol)

func set_selected_player_variant(variant: int) -> void:
	if _start_menu != null and _start_menu.has_method("set_selected_player_variant"):
		_start_menu.set_selected_player_variant(variant)

func get_selected_player_variant() -> int:
	if _start_menu != null and _start_menu.has_method("get_selected_player_variant"):
		return _start_menu.get_selected_player_variant()
	return 0

func show_pause_toast(msg: String) -> void:
	if _pause_menu != null:
		_pause_menu.show_toast(msg)

func show_menu_status(msg: String) -> void:
	if _start_menu != null:
		_start_menu.show_status_message(msg)

func show_banner(txt: String, col: Color = Color(0.35, 0.96, 1.0), duration: float = 2.0) -> void:
	if _banner_box == null or _banner_lbl == null:
		return
	_banner_lbl.text = txt
	_banner_lbl.add_theme_color_override("font_color", col)
	if _banner_accent != null:
		_banner_accent.color = Color(col.r, col.g, col.b, 0.85)
	_banner_total = maxf(0.4, duration)
	_banner_timer = _banner_total
	_banner_box.modulate.a = 0.0
	_banner_box.visible = true

func trigger_hit_marker() -> void:
	_hit_marker_timer = 0.14

func trigger_damage_flash() -> void:
	_dmg_flash = 0.72

func update_hud_stats(delta: float, _wave: int, _enemies_left: int, _score: int, _combo: int) -> void:
	_pulse_time += delta
	if _hit_marker_timer > 0.0:
		_hit_marker_timer = maxf(0.0, _hit_marker_timer - delta)
	if _dmg_flash > 0.0:
		_dmg_flash = maxf(0.0, _dmg_flash - delta * 2.2)
	_dmg_vignette.color.a = _dmg_flash * 0.45

	if _player != null:
		_hp_bar.max_value = maxf(1.0, _player.max_hp)
		_hp_bar.value = _player.hp
		if _hp_panel != null:
			var is_ground_takeoff: bool = _player.is_taking_off and (_player.takeoff_phase == PlayerJet.TakeoffPhase.IGNITION or _player.takeoff_phase == PlayerJet.TakeoffPhase.ROLL)
			var show_start: bool = _start_panel != null and _start_panel.visible
			_hp_panel.visible = (not show_start) and not is_ground_takeoff

	var target_cinema: float = 0.0
	if _player != null and _player.is_taking_off and (_start_panel == null or not _start_panel.visible):
		if _player.takeoff_phase == PlayerJet.TakeoffPhase.IGNITION or _player.takeoff_phase == PlayerJet.TakeoffPhase.ROLL:
			target_cinema = 54.0
		elif _player.takeoff_phase == PlayerJet.TakeoffPhase.CLIMB:
			target_cinema = 18.0
	_cinema_bar_h = lerpf(_cinema_bar_h, target_cinema, 1.0 - exp(-7.0 * delta))
	if _cinema_top != null and _cinema_bot != null:
		var show_cinema: bool = _cinema_bar_h >= 0.5
		_cinema_top.visible = show_cinema
		_cinema_bot.visible = show_cinema
		if show_cinema:
			_cinema_top.offset_bottom = _cinema_bar_h
			_cinema_bot.offset_top = -_cinema_bar_h

	if _banner_box != null and _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
		var elapsed_b: float = _banner_total - _banner_timer
		var alpha_b: float = 1.0
		if elapsed_b < 0.18:
			alpha_b = clampf(elapsed_b / 0.18, 0.0, 1.0)
		elif _banner_timer < 0.35:
			alpha_b = clampf(_banner_timer / 0.35, 0.0, 1.0)
		_banner_box.modulate.a = alpha_b
		if _banner_timer <= 0.0:
			_banner_box.visible = false

	if _overlay != null and (_start_panel == null or not _start_panel.visible):
		_overlay.queue_redraw()

	if _perf_panel != null and _perf_panel.visible and _perf_lbl != null:
		_perf_accum += delta
		if _perf_accum >= 0.25:
			_perf_accum = 0.0
			var fps: int = Engine.get_frames_per_second()
			var frame_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			var vram_mb: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
			_perf_lbl.text = "FPS: %d (%.1f ms)\nDraws: %d | Tris: %dk\nNodos: %d | VRAM: %.1f MB" % [
				fps, frame_ms, draws, roundi(float(prims) / 1000.0), nodes, vram_mb
			]

func _draw_takeoff_hud(canvas: Control, vp_size: Vector2) -> void:
	if _player == null:
		return
	var bar_w: float = 340.0
	var bar_h: float = 12.0
	var bx: float = (vp_size.x - bar_w) * 0.5
	var by: float = vp_size.y - 108.0
	var bg := Rect2(bx, by, bar_w, bar_h)
	canvas.draw_rect(bg, Color(0.02, 0.05, 0.10, 0.85), true)

	var frac: float = _player.takeoff_charge if _player.takeoff_phase == PlayerJet.TakeoffPhase.IGNITION else _player.takeoff_speed_ratio
	frac = clampf(frac, 0.0, 1.0)
	var fill_col: Color = Color(0.24, 0.92, 1.0, 0.94).lerp(Color(1.0, 0.72, 0.18, 0.98), clampf(frac * 1.15 - 0.15, 0.0, 1.0))
	if frac > 0.01:
		canvas.draw_rect(Rect2(bx + 2.0, by + 2.0, (bar_w - 4.0) * frac, bar_h - 4.0), fill_col, true)
	canvas.draw_rect(bg, Color(0.28, 0.94, 1.0, 0.85), false, 1.8)

	var fnt: Font = ThemeDB.fallback_font
	if fnt == null:
		return
	var prompt_txt: String = ""
	var sub_txt: String = ""
	var p_col := Color(0.88, 0.98, 1.0, 0.96)
	if _player.takeoff_phase == PlayerJet.TakeoffPhase.IGNITION:
		prompt_txt = "[W / SHIFT / CLIC] MANTENER PARA POSTQUEMADOR"
		sub_txt = "TURBINAS %d%%" % roundi(_player.takeoff_charge * 100.0)
	elif not _player.takeoff_pull_ready:
		prompt_txt = "ACELERACIÓN DE CATAPULTA — %d KT" % roundi(_player.current_speed * 1.45)
		sub_txt = "POTENCIA DE DESPEGUE"
	else:
		var blink: float = 0.65 + 0.35 * sin(_pulse_time * 16.0)
		prompt_txt = "[ESPACIO / MOUSE ARRIBA] ¡TIRAR PARA DESPEGAR!"
		sub_txt = "V-ROT ALCANZADA — %d KT" % roundi(_player.current_speed * 1.45)
		p_col = Color(1.0, 0.88, 0.32, blink)
		for k in range(3):
			var ay: float = by - 58.0 - float(k) * 9.0 - fmod(_pulse_time * 28.0, 10.0)
			var cx: float = vp_size.x * 0.5
			canvas.draw_polyline(PackedVector2Array([
				Vector2(cx - 18.0, ay + 8.0),
				Vector2(cx, ay),
				Vector2(cx + 18.0, ay + 8.0)
			]), Color(0.35, 0.98, 1.0, blink * (1.0 - float(k) * 0.28)), 2.2)

	var p_size: Vector2 = fnt.get_string_size(prompt_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 17)
	var p_pos := Vector2((vp_size.x - p_size.x) * 0.5, by - 16.0)
	canvas.draw_string(fnt, p_pos + Vector2(1.0, 2.0), prompt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.0, 0.0, 0.0, 0.88))
	canvas.draw_string(fnt, p_pos, prompt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, p_col)

	var s_size: Vector2 = fnt.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
	var s_pos := Vector2((vp_size.x - s_size.x) * 0.5, by + 28.0)
	canvas.draw_string(fnt, s_pos + Vector2(1.0, 1.5), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.0, 0.0, 0.0, 0.85))
	canvas.draw_string(fnt, s_pos, sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.65, 0.90, 1.0, 0.90))

func draw_tactical_overlay(canvas: Control) -> void:
	if _start_panel != null and _start_panel.visible:
		return
	if _player == null or _player.camera == null:
		return
	var vp_size: Vector2 = canvas.get_viewport_rect().size
	if _player.is_taking_off and (_player.takeoff_phase == PlayerJet.TakeoffPhase.IGNITION or _player.takeoff_phase == PlayerJet.TakeoffPhase.ROLL):
		_draw_takeoff_hud(canvas, vp_size)
		return
	var cam: Camera3D = _player.camera
	var aim_world: Vector3 = _player.get_aim_world_point(700.0)
	if not cam.is_position_behind(aim_world):
		var reticle_pos: Vector2 = cam.unproject_position(aim_world)
		var r_col := Color(0.32, 0.96, 1.0, 0.82)
		if _player.is_mega_firing:
			r_col = Color(0.92, 0.99, 1.0, 0.92)
		var rad: float = 18.0 if not _player.is_mega_firing else 25.0
		canvas.draw_arc(reticle_pos, rad, 0.0, TAU, 32, r_col, 1.8)
		canvas.draw_circle(reticle_pos, 2.5, r_col)
		canvas.draw_line(reticle_pos + Vector2(-rad - 8, 0), reticle_pos + Vector2(-rad + 4, 0), r_col, 1.8)
		canvas.draw_line(reticle_pos + Vector2(rad - 4, 0), reticle_pos + Vector2(rad + 8, 0), r_col, 1.8)
		canvas.draw_line(reticle_pos + Vector2(0, -rad - 8), reticle_pos + Vector2(0, -rad + 4), r_col, 1.8)
		canvas.draw_line(reticle_pos + Vector2(0, rad - 4), reticle_pos + Vector2(0, rad + 8), r_col, 1.8)

		if _hit_marker_timer > 0.0:
			var hc := Color(1.0, 0.92, 0.30, clampf(_hit_marker_timer / 0.14, 0.0, 1.0))
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var d := Vector2(sx, sy)
					canvas.draw_line(reticle_pos + d * 8.0, reticle_pos + d * 18.0, hc, 2.5)

	var enemies: Array = []
	var sb_list: Array = []
	if _start_panel == null or not _start_panel.visible:
		enemies = get_tree().get_nodes_in_group(&"enemies")
		sb_list = get_tree().get_nodes_in_group(&"supreme_boss")
		_draw_boss_hp_bar(canvas, vp_size, enemies)
		_draw_elevation_bar(canvas, vp_size, sb_list)
		_draw_minimap(canvas, vp_size, enemies, sb_list)
		_draw_ability_gauges(canvas, vp_size)

	if not _player.is_locking_missiles:
		return

	var center: Vector2 = vp_size * 0.5
	var tri_col := Color(0.55, 0.98, 1.0, 0.58)
	var R: float = 128.0
	var v_top_l := center + Vector2(-R * 0.92, -R * 0.62)
	var v_top_r := center + Vector2(R * 0.92, -R * 0.62)
	var v_mid_r := center + Vector2(R * 0.98, -R * 0.44)
	var v_bot_r := center + Vector2(R * 0.30, R * 0.72)
	var v_bot_l := center + Vector2(-R * 0.30, R * 0.72)
	var v_mid_l := center + Vector2(-R * 0.98, -R * 0.44)
	canvas.draw_polyline(PackedVector2Array([v_top_l, v_top_r, v_mid_r, v_bot_r, v_bot_l, v_mid_l, v_top_l]), tri_col, 2.0)

	var ray_frac: float = clampf(float(_player.charged_ray_count) / float(PlayerJet.MAX_MISSILE_RAYS), 0.0, 1.0)
	if ray_frac > 0.01:
		canvas.draw_arc(center, R * 0.84, -PI * 0.5, -PI * 0.5 + TAU * ray_frac, 36, Color(0.16, 0.62, 1.0, 0.72), 2.8)

	var lock_counts: Dictionary = {}
	for t in _player.locked_targets:
		if is_instance_valid(t):
			var tid: int = t.get_instance_id()
			lock_counts[tid] = int(lock_counts.get(tid, 0)) + 1

	for node in enemies:
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var enemy := node as Node3D
		var eid: int = enemy.get_instance_id()
		var locks: int = int(lock_counts.get(eid, 0))
		if locks <= 0:
			continue
		var e_pos: Vector3 = enemy.global_position
		if cam.is_position_behind(e_pos):
			continue
		var sp: Vector2 = cam.unproject_position(e_pos)
		var z_col := Color(0.72, 1.0, 1.0, 0.90)
		var z_inner := Color(0.30, 0.94, 1.0, 0.76)
		var r_out: float = 26.0
		var r_in: float = 19.0
		canvas.draw_arc(sp, r_out, 0.0, TAU, 32, z_col, 2.0)
		canvas.draw_arc(sp, r_in, 0.0, TAU, 28, z_inner, 1.5)
		canvas.draw_line(sp + Vector2(-r_out - 6, 0), sp + Vector2(-r_in + 3, 0), z_col, 2.0)
		canvas.draw_line(sp + Vector2(r_in - 3, 0), sp + Vector2(r_out + 6, 0), z_col, 2.0)
		canvas.draw_line(sp + Vector2(0, -r_out - 6), sp + Vector2(0, -r_in + 3), z_col, 2.0)
		canvas.draw_line(sp + Vector2(0, r_in - 3), sp + Vector2(0, r_out + 6), z_col, 2.0)

func _draw_boss_hp_bar(canvas: Control, vp_size: Vector2, enemies: Array) -> void:
	var boss_node: Node3D = null
	for node in enemies:
		if is_instance_valid(node) and "is_boss" in node and bool(node.get("is_boss")):
			boss_node = node as Node3D
			break
	if boss_node == null:
		return

	var hp_val: float = float(boss_node.get("hp"))
	var max_hp_val: float = maxf(1.0, float(boss_node.get("max_hp")))
	var frac: float = clampf(hp_val / max_hp_val, 0.0, 1.0)
	var tier: int = int(boss_node.get("enemy_tier")) if "enemy_tier" in boss_node else 2
	var is_supreme: bool = boss_node is SupremeBoss

	var bar_w: float = 420.0 if is_supreme else 320.0
	var bar_h: float = 12.0 if is_supreme else 9.0
	var bx: float = (vp_size.x - bar_w) * 0.5
	var by: float = 20.0

	var bg := Rect2(bx, by, bar_w, bar_h)
	canvas.draw_rect(bg, Color(0.05, 0.04, 0.09, 0.76), true)
	var fill_col := Color(1.0, 0.16, 0.36, 0.94) if is_supreme else (Color(1.0, 0.22, 0.62, 0.92) if tier == 3 else Color(1.0, 0.48, 0.14, 0.92))
	if frac > 0.002:
		canvas.draw_rect(Rect2(bx + 2.0, by + 2.0, (bar_w - 4.0) * frac, bar_h - 4.0), fill_col, true)
	canvas.draw_rect(bg, Color(fill_col.r, fill_col.g, fill_col.b, 0.80), false, 1.5)

func get_ability_fractions() -> Dictionary:
	if _player == null:
		return {"mega": 1.0, "spin": 1.0, "missiles": 1.0}
	return {
		"mega": clampf(_player.mega_energy / maxf(1.0, _player.max_mega_energy), 0.0, 1.0),
		"spin": clampf(_player.spin_energy / maxf(1.0, _player.max_spin_energy), 0.0, 1.0),
		"missiles": 1.0 - clampf(_player.missile_cooldown_timer / maxf(0.01, PlayerJet.MISSILE_COOLDOWN), 0.0, 1.0),
	}

func _draw_ability_gauges(canvas: Control, vp_size: Vector2) -> void:
	if _player == null:
		return
	var fracs: Dictionary = get_ability_fractions()
	var start_x: float = 24.0
	var bar_y: float = vp_size.y - 60.0
	var seg_w: float = 76.0
	var seg_h: float = 5.0
	var gap: float = 11.0

	var entries: Array[Dictionary] = [
		{
			"frac": float(fracs["mega"]),
			"col": Color(0.22, 0.86, 1.0),
			"active": _player.is_mega_firing,
			"threshold": 0.12,
			"kind": 0,
		},
		{
			"frac": float(fracs["spin"]),
			"col": Color(0.32, 0.96, 0.80),
			"active": _player.is_spin_projectile,
			"threshold": 0.12,
			"kind": 1,
		},
		{
			"frac": float(fracs["missiles"]),
			"col": Color(0.55, 0.72, 1.0) if float(fracs["missiles"]) < 0.999 else Color(0.42, 0.92, 1.0),
			"active": _player.is_locking_missiles,
			"threshold": 0.999,
			"kind": 2,
		},
	]

	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		var frac: float = clampf(float(e["frac"]), 0.0, 1.0)
		var base_col: Color = e["col"]
		var is_active: bool = bool(e["active"])
		var is_recharging: bool = frac < 0.995
		var engaged: bool = is_active or is_recharging
		var fill_alpha: float = 0.88 if engaged else 0.44
		var bg_alpha: float = 0.56 if engaged else 0.28
		if frac < float(e["threshold"]):
			fill_alpha *= 0.62

		var x: float = start_x + float(i) * (seg_w + gap)
		var bg_rect := Rect2(x, bar_y, seg_w, seg_h)
		canvas.draw_rect(bg_rect, Color(0.04, 0.08, 0.14, bg_alpha), true)
		canvas.draw_rect(bg_rect, Color(base_col.r, base_col.g, base_col.b, bg_alpha * 0.85), false, 1.0)

		if frac > 0.01:
			var fw: float = maxf(2.0, (seg_w - 2.0) * frac)
			canvas.draw_rect(Rect2(x + 1.0, bar_y + 1.0, fw, seg_h - 2.0), Color(base_col.r, base_col.g, base_col.b, fill_alpha), true)
			if engaged:
				canvas.draw_rect(Rect2(x + fw - 1.0, bar_y + 1.0, 2.0, seg_h - 2.0), Color(0.92, 0.99, 1.0, minf(fill_alpha + 0.1, 1.0)), true)

		# Micro icon centered subtly 6px above left edge
		var ic := Vector2(x + 6.0, bar_y - 6.0)
		var ic_col := Color(base_col.r, base_col.g, base_col.b, fill_alpha * 0.90)
		var kind: int = int(e["kind"])
		if kind == 0:
			canvas.draw_line(ic + Vector2(-4.0, 0.0), ic + Vector2(5.0, 0.0), ic_col, 1.6)
		elif kind == 1:
			canvas.draw_arc(ic, 3.2, -0.4, PI * 1.45, 10, ic_col, 1.4)
		else:
			canvas.draw_circle(ic + Vector2(-3.5, 1.0), 1.3, ic_col)
			canvas.draw_circle(ic + Vector2(0.0, -1.5), 1.3, ic_col)
			canvas.draw_circle(ic + Vector2(3.5, 1.0), 1.3, ic_col)

func _draw_elevation_bar(canvas: Control, vp_size: Vector2, sb_list: Array) -> void:
	if _player == null:
		return
	var bar_w: float = 10.0
	var bar_h: float = 220.0
	var bar_x: float = vp_size.x - 32.0
	var bar_top: float = vp_size.y * 0.5 - bar_h * 0.5 - 35.0
	var bar_bottom: float = bar_top + bar_h

	var outer_rect := Rect2(bar_x, bar_top, bar_w, bar_h)
	canvas.draw_rect(outer_rect, Color(0.03, 0.06, 0.11, 0.72), true)
	canvas.draw_rect(outer_rect, Color(0.22, 0.88, 1.0, 0.68), false, 1.5)

	var tick_col := Color(0.22, 0.88, 1.0, 0.45)
	for i in range(5):
		var ty: float = bar_bottom - (float(i) / 4.0) * bar_h
		var tw: float = 5.0 if i % 2 == 0 else 3.0
		canvas.draw_line(Vector2(bar_x - tw, ty), Vector2(bar_x, ty), tick_col, 1.2)

	# Supreme Mothership altitude marker (820.0)
	if not sb_list.is_empty() and is_instance_valid(sb_list[0]):
		var sb := sb_list[0] as Node3D
		var sb_frac: float = clampf(sb.global_position.y / ALT_MAX, 0.0, 1.0)
		var sb_y: float = bar_bottom - sb_frac * bar_h
		var sb_col := Color(0.35, 0.94, 1.0, 0.85) if bool(sb.get("shield_active")) else Color(1.0, 0.20, 0.40, 0.95)
		canvas.draw_line(Vector2(bar_x - 7.0, sb_y), Vector2(bar_x + bar_w + 2.0, sb_y), sb_col, 2.0)

	var alt: float = _player.global_position.y
	var alt_frac: float = clampf(alt / ALT_MAX, 0.0, 1.0)
	var fill_col := Color(1.0, 0.36, 0.18, 0.90) if alt < 45.0 else Color(0.22, 0.88, 1.0, 0.85)
	var inner_h: float = bar_h - 4.0
	var fill_h: float = alt_frac * inner_h
	if fill_h > 0.5:
		var fill_rect := Rect2(bar_x + 2.0, (bar_top + 2.0) + (inner_h - fill_h), bar_w - 4.0, fill_h)
		canvas.draw_rect(fill_rect, fill_col, true)

	var ptr_y: float = bar_bottom - alt_frac * bar_h
	var ptr_tri := PackedVector2Array([
		Vector2(bar_x - 2.0, ptr_y),
		Vector2(bar_x - 8.5, ptr_y - 4.0),
		Vector2(bar_x - 8.5, ptr_y + 4.0)
	])
	canvas.draw_colored_polygon(ptr_tri, Color(0.92, 0.99, 1.0, 0.95))

func _draw_minimap(canvas: Control, vp_size: Vector2, enemies: Array, sb_list: Array) -> void:
	if _player == null:
		return
	var center := Vector2(vp_size.x - RADAR_RADIUS - RADAR_MARGIN, vp_size.y - RADAR_RADIUS - RADAR_MARGIN)

	# Radar background & range rings
	canvas.draw_circle(center, RADAR_RADIUS, Color(0.03, 0.06, 0.11, 0.74))
	canvas.draw_arc(center, RADAR_RADIUS * 0.33, 0.0, TAU, 32, Color(0.20, 0.72, 0.88, 0.24), 1.0)
	canvas.draw_arc(center, RADAR_RADIUS * 0.66, 0.0, TAU, 40, Color(0.20, 0.72, 0.88, 0.28), 1.0)

	# Crosshair & forward sight-cone (+/- 38 deg from UP)
	var line_col := Color(0.22, 0.75, 0.90, 0.20)
	canvas.draw_line(center + Vector2(-RADAR_RADIUS, 0.0), center + Vector2(RADAR_RADIUS, 0.0), line_col, 1.0)
	canvas.draw_line(center + Vector2(0.0, -RADAR_RADIUS), center + Vector2(0.0, RADAR_RADIUS), line_col, 1.0)
	var cone_ang: float = deg_to_rad(38.0)
	var cone_col := Color(0.30, 0.92, 1.0, 0.30)
	canvas.draw_line(center, center + Vector2(sin(cone_ang), -cos(cone_ang)) * RADAR_RADIUS, cone_col, 1.2)
	canvas.draw_line(center, center + Vector2(-sin(cone_ang), -cos(cone_ang)) * RADAR_RADIUS, cone_col, 1.2)

	# Subtle rotating radar sweep line
	var sweep_ang: float = _pulse_time * 1.4
	canvas.draw_line(
		center,
		center + Vector2(cos(sweep_ang), sin(sweep_ang)) * (RADAR_RADIUS - 2.0),
		Color(0.28, 0.94, 1.0, 0.26),
		1.5
	)
	canvas.draw_arc(center, RADAR_RADIUS, 0.0, TAU, 48, Color(0.22, 0.88, 1.0, 0.80), 2.0)

	# Heading-up XZ projection: ahead = -Y, right = +X
	var p_pos: Vector3 = _player.global_position
	var fwd3: Vector3 = -_player.global_transform.basis.z
	var fwd2 := Vector2(fwd3.x, fwd3.z)
	if fwd2.length_squared() < 0.0001:
		fwd2 = Vector2(0.0, -1.0)
	else:
		fwd2 = fwd2.normalized()
	var right2 := Vector2(-fwd2.y, fwd2.x)

	var locked_ids: Dictionary = {}
	if _player.is_locking_missiles:
		for t in _player.locked_targets:
			if is_instance_valid(t):
				locked_ids[t.get_instance_id()] = true

	for node in enemies:
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var enemy := node as Node3D
		var e_pos: Vector3 = enemy.global_position
		var rel2 := Vector2(e_pos.x - p_pos.x, e_pos.z - p_pos.z)
		var local_right: float = rel2.dot(right2)
		var local_fwd: float = rel2.dot(fwd2)
		var norm := Vector2(local_right, -local_fwd) / RADAR_RANGE
		var clamped: bool = false
		if norm.length() > 0.92:
			norm = norm.normalized() * 0.92
			clamped = true
		var blip_pos: Vector2 = center + norm * RADAR_RADIUS

		if enemy is SupremeBoss:
			continue
		var is_ground: bool = "is_ground_unit" in enemy and bool(enemy.get("is_ground_unit"))
		var tier: int = int(enemy.get("enemy_tier")) if "enemy_tier" in enemy else 0
		var blip_col := Color(1.0, 0.28, 0.16, 0.96)
		var sz: float = 5.2
		if is_ground:
			blip_col = Color(1.0, 0.52, 0.12, 0.96)
			sz = 5.4
		elif tier == 1 or tier == 5:
			blip_col = Color(1.0, 0.68, 0.15, 0.98)
			sz = 5.8
		elif tier == 2 or tier == 3:
			blip_col = Color(1.0, 0.48, 0.12, 1.0) if tier == 2 else Color(1.0, 0.16, 0.62, 1.0)
			sz = 8.0 if tier == 2 else 7.6
		elif tier == 6 or tier == 7:
			blip_col = Color(1.0, 0.42, 0.18, 0.98)
			sz = 6.2
		elif tier >= 8:
			blip_col = Color(0.95, 0.22, 0.92, 0.98)
			sz = 6.6
		if clamped:
			sz *= 0.82
			canvas.draw_arc(blip_pos, sz + 2.0, 0.0, TAU, 16, Color(blip_col.r, blip_col.g, blip_col.b, 0.45), 1.2)

		if is_ground:
			var sq := Rect2(blip_pos.x - sz * 0.65, blip_pos.y - sz * 0.65, sz * 1.3, sz * 1.3)
			canvas.draw_rect(sq, blip_col, true)
		else:
			var e_fwd3: Vector3 = -enemy.global_transform.basis.z
			var e_fwd2 := Vector2(e_fwd3.x, e_fwd3.z)
			var e_dir := Vector2(0.0, -1.0)
			if e_fwd2.length_squared() >= 0.0001:
				e_fwd2 = e_fwd2.normalized()
				var proj := Vector2(e_fwd2.dot(right2), -e_fwd2.dot(fwd2))
				if proj.length_squared() >= 0.0001:
					e_dir = proj.normalized()
			var e_side := Vector2(-e_dir.y, e_dir.x)
			var tri := PackedVector2Array([
				blip_pos + e_dir * sz,
				blip_pos - e_dir * (sz * 0.72) + e_side * (sz * 0.68),
				blip_pos - e_dir * (sz * 0.72) - e_side * (sz * 0.68)
			])
			canvas.draw_colored_polygon(tri, blip_col)

		if locked_ids.has(enemy.get_instance_id()):
			canvas.draw_arc(blip_pos, 9.0, 0.0, TAU, 20, Color(0.45, 0.98, 1.0, 0.95), 1.6)

	# Supreme Mothership overhead diamond on minimap
	for sb_node in sb_list:
		if not is_instance_valid(sb_node) or not (sb_node is Node3D):
			continue
		var sb := sb_node as Node3D
		var rel_sb := Vector2(sb.global_position.x - p_pos.x, sb.global_position.z - p_pos.z)
		var sb_norm := Vector2(rel_sb.dot(right2), -rel_sb.dot(fwd2)) / RADAR_RANGE
		if sb_norm.length() > 0.92:
			sb_norm = sb_norm.normalized() * 0.92
		var sb_pos: Vector2 = center + sb_norm * RADAR_RADIUS
		var shielded: bool = "shield_active" in sb and bool(sb.get("shield_active"))
		var sb_col := Color(0.32, 0.92, 1.0, 0.95) if shielded else Color(1.0, 0.16, 0.36, 1.0)
		var ds: float = 7.5 + 1.2 * sin(_pulse_time * 4.5)
		var diam := PackedVector2Array([
			sb_pos + Vector2(0.0, -ds),
			sb_pos + Vector2(ds, 0.0),
			sb_pos + Vector2(0.0, ds),
			sb_pos + Vector2(-ds, 0.0)
		])
		canvas.draw_colored_polygon(diam, sb_col)
		if shielded:
			canvas.draw_arc(sb_pos, ds + 2.8, 0.0, TAU, 20, Color(0.40, 0.96, 1.0, 0.70), 1.4)

	# Player center chevron pointing up
	var p_tri := PackedVector2Array([
		center + Vector2(0.0, -6.5),
		center + Vector2(4.6, 4.8),
		center + Vector2(0.0, 2.2),
		center + Vector2(-4.6, 4.8)
	])
	canvas.draw_colored_polygon(p_tri, Color(0.38, 0.98, 1.0, 0.98))

func get_start_menu() -> Control:
	return _start_menu
