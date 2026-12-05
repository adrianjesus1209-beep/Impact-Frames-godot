class_name PauseMenu
extends Control

const EfectoOndaClicScript = preload("res://scripts/EfectoOndaClic.gd")
const UI_DIR: String = "res://assets/ui/pausa"
const WHEEL_SRC_SIZE: float = 1664.0
const HOVER_FPS: float = 14.0

const COL_BACKDROP := Color(0.02, 0.035, 0.055, 0.60)
const COL_MODAL_BG := Color(0.06, 0.11, 0.10, 0.94)
const COL_MODAL_BORDER := Color(0.18, 0.48, 0.45, 0.75)
const COL_ORANGE := Color(0.15, 0.88, 0.82, 1.0)
const COL_TEXT_WHITE := Color(0.98, 1.0, 1.0, 1.0)
const COL_TEXT_HOVER := Color(0.30, 0.98, 0.92, 1.0)
const COL_TEXT_DIM := Color(0.65, 0.78, 0.76, 0.92)

signal resume_requested()
signal save_requested()
signal load_requested()
signal restart_requested()
signal menu_requested()
signal cycle_graphics_requested()
signal cycle_time_requested()
signal toggle_invert_requested()
signal music_volume_changed(vol: float)
signal sfx_volume_changed(vol: float)
signal quit_requested()

const SECTOR_ORDER: Array[StringName] = [
	&"guardar",
	&"cargar",
	&"ajustes",
	&"salir",
	&"creditos",
	&"reiniciar",
	&"controles",
	&"menu"
]

const WEDGE_SPECS: Array[Dictionary] = [
	{"id": &"cerrar",    "file": "cerrar",    "label": "CERRAR",    "pos": Vector2(-348.0, -348.0), "size": Vector2(696.0, 696.0), "text_offset": Vector2(348.0, 426.0)},
	{"id": &"guardar",   "file": "guardar",   "label": "GUARDAR",   "pos": Vector2(-20.0,  -832.0), "size": Vector2(619.0, 530.0), "text_offset": Vector2(269.0, 327.0)},
	{"id": &"cargar",    "file": "cargar",    "label": "CARGAR",    "pos": Vector2(302.0,  -600.0), "size": Vector2(529.0, 620.0), "text_offset": Vector2(290.0, 435.0)},
	{"id": &"ajustes",   "file": "ajustes",   "label": "AJUSTES",   "pos": Vector2(302.0,   -20.0), "size": Vector2(530.0, 619.0), "text_offset": Vector2(276.0, 348.0)},
	{"id": &"salir",     "file": "salir",     "label": "SALIR",     "pos": Vector2(-20.0,   302.0), "size": Vector2(620.0, 530.0), "text_offset": Vector2(262.0, 340.0)},
	{"id": &"creditos",  "file": "creditos",  "label": "CRÉDITOS",  "pos": Vector2(-600.0,  302.0), "size": Vector2(620.0, 530.0), "text_offset": Vector2(353.0, 344.0)},
	{"id": &"reiniciar", "file": "reiniciar", "label": "REINICIAR", "pos": Vector2(-832.0,  -20.0), "size": Vector2(530.0, 619.0), "text_offset": Vector2(271.0, 343.0)},
	{"id": &"controles", "file": "controles", "label": "CONTROLES", "pos": Vector2(-832.0, -600.0), "size": Vector2(531.0, 620.0), "text_offset": Vector2(237.0, 429.0)},
	{"id": &"menu",      "file": "menu",      "label": "MENÚ",      "pos": Vector2(-600.0, -832.0), "size": Vector2(619.0, 531.0), "text_offset": Vector2(359.0, 314.0)}
]

var _backdrop: ColorRect
var _wheel_root: Control
var _wedge_nodes: Dictionary = {}
var _wedge_labels: Dictionary = {}
var _wedge_font: SystemFont
var _normal_tex: Dictionary = {}
var _hover_frames: Dictionary = {}

var _hovered_id: StringName = &""
var _hover_time: float = 0.0
var _wheel_scale: float = 0.34
var _normal_loaded: bool = false

var _subpanel_overlay: Control
var _settings_panel: PanelContainer
var _controls_panel: PanelContainer
var _credits_panel: PanelContainer

var _opt_graphics_btn: Button
var _opt_time_btn: Button
var _opt_invert_btn: Button
var _opt_music_btn: Button
var _opt_sfx_btn: Button

var _toast_lbl: Label
var _toast_timer: float = 0.0

var _graphics_label: String = "MEDIO"
var _time_label: String = "DÍA"
var _invert_y: bool = false
var _music_vol: float = 0.50
var _sfx_vol: float = 1.0

func _load_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(res_path):
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_wheel()
	_build_subpanels()
	_build_toast()
	add_child(EfectoOndaClicScript.new())
	resized.connect(_layout_wheel)
	_layout_wheel()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if not visible:
			_hovered_id = &""
			_reset_all_wedges()
			close_subpanels()
		else:
			AudioManager.play_ui_pause_pop()
			_ensure_normal_textures()
			_layout_wheel()

func _ensure_normal_textures() -> void:
	if _normal_loaded:
		return
	_normal_loaded = true
	for spec in WEDGE_SPECS:
		var wid: StringName = spec["id"]
		var fname: String = String(spec["file"])
		var tex: Texture2D = _load_tex("%s/normal/%s.png" % [UI_DIR, fname])
		_normal_tex[wid] = tex
		var tr: TextureRect = _wedge_nodes.get(wid) as TextureRect
		if tr != null and _hovered_id != wid:
			tr.texture = tex

func _ensure_hover_frames(wid: StringName) -> Array:
	if _hover_frames.has(wid):
		return _hover_frames[wid] as Array
	var fname: String = String(wid)
	for spec in WEDGE_SPECS:
		if spec["id"] == wid:
			fname = String(spec["file"])
			break
	var frames: Array[Texture2D] = []
	for f_idx in range(1, 7):
		var ft: Texture2D = _load_tex("%s/hover/%s_%d.png" % [UI_DIR, fname, f_idx])
		if ft != null:
			frames.append(ft)
	_hover_frames[wid] = frames
	return frames

func _build_wheel() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COL_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	_wheel_root = Control.new()
	_wheel_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wheel_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wheel_root)

	_wedge_font = SystemFont.new()
	_wedge_font.font_names = PackedStringArray(["Segoe UI", "Arial", "DejaVu Sans", "Liberation Sans"])
	_wedge_font.font_weight = 700

	for spec in WEDGE_SPECS:
		var wid: StringName = spec["id"]
		var tr := TextureRect.new()
		tr.texture = _normal_tex.get(wid) as Texture2D
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wheel_root.add_child(tr)
		_wedge_nodes[wid] = tr

	for spec in WEDGE_SPECS:
		var wid: StringName = spec["id"]
		var lbl := Label.new()
		lbl.text = String(spec["label"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", _wedge_font)
		lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
		lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.05, 0.98))
		lbl.add_theme_constant_override("outline_size", 5)
		lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.90))
		lbl.add_theme_constant_override("shadow_offset_x", 0)
		lbl.add_theme_constant_override("shadow_offset_y", 2)
		_wheel_root.add_child(lbl)
		_wedge_labels[wid] = lbl

func _layout_wheel() -> void:
	var vp_size: Vector2 = size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		return
	var center: Vector2 = vp_size * 0.5
	_wheel_scale = minf(vp_size.x, vp_size.y) * 0.88 / WHEEL_SRC_SIZE
	var lbl_font_size: int = roundi(clampf(42.0 * _wheel_scale, 14.0, 24.0))
	var lbl_box_size := Vector2(maxf(120.0, 320.0 * _wheel_scale), maxf(24.0, 64.0 * _wheel_scale))

	for spec in WEDGE_SPECS:
		var wid: StringName = spec["id"]
		var src_pos: Vector2 = spec["pos"]
		var src_size: Vector2 = spec["size"]
		var tr: TextureRect = _wedge_nodes.get(wid) as TextureRect
		if tr != null:
			tr.position = center + src_pos * _wheel_scale
			tr.size = src_size * _wheel_scale
		var lbl: Label = _wedge_labels.get(wid) as Label
		if lbl != null:
			var text_center: Vector2 = center + (src_pos + spec["text_offset"]) * _wheel_scale
			lbl.add_theme_font_size_override("font_size", lbl_font_size)
			lbl.size = lbl_box_size
			lbl.position = text_center - lbl_box_size * 0.5

func _build_toast() -> void:
	_toast_lbl = Label.new()
	_toast_lbl.anchor_left = 0.25
	_toast_lbl.anchor_top = 0.04
	_toast_lbl.anchor_right = 0.75
	_toast_lbl.anchor_bottom = 0.10
	_toast_lbl.offset_left = 0.0
	_toast_lbl.offset_top = 0.0
	_toast_lbl.offset_right = 0.0
	_toast_lbl.offset_bottom = 0.0
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 18)
	_toast_lbl.add_theme_color_override("font_color", COL_ORANGE)
	_toast_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_toast_lbl.visible = false
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_lbl)

func _make_modal(min_sz: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_sz
	p.anchor_left = 0.5
	p.anchor_top = 0.5
	p.anchor_right = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = -min_sz.x * 0.5
	p.offset_top = -min_sz.y * 0.5
	p.offset_right = min_sz.x * 0.5
	p.offset_bottom = min_sz.y * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_MODAL_BG
	sb.border_color = COL_MODAL_BORDER
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	p.add_theme_stylebox_override("panel", sb)
	p.visible = false
	return p

func _make_modal_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(300, 42)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", COL_TEXT_WHITE)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.86, 1.0))

	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.14, 0.17, 0.21, 0.92)
	sb_n.border_color = Color(0.36, 0.43, 0.50, 0.70)
	sb_n.set_border_width_all(1)

	var sb_h := StyleBoxFlat.new()
	sb_h.bg_color = Color(0.68, 0.34, 0.09, 0.92)
	sb_h.border_color = COL_ORANGE
	sb_h.set_border_width_all(1)

	b.add_theme_stylebox_override("normal", sb_n)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_h)
	b.mouse_entered.connect(func() -> void:
		AudioManager.play_ui_hover()
	)
	b.pressed.connect(func() -> void:
		AudioManager.play_ui_pause_click()
	)
	return b

func _make_modal_title(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", COL_ORANGE)
	return l

func _build_subpanels() -> void:
	_subpanel_overlay = Control.new()
	_subpanel_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_subpanel_overlay.visible = false
	_subpanel_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_subpanel_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.58)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subpanel_overlay.add_child(dim)

	# 1. AJUSTES
	_settings_panel = _make_modal(Vector2(420, 390))
	_subpanel_overlay.add_child(_settings_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(sv)
	sv.add_child(_make_modal_title("AJUSTES DEL SISTEMA"))

	_opt_graphics_btn = _make_modal_btn("GRÁFICOS: %s" % _graphics_label)
	_opt_graphics_btn.pressed.connect(func() -> void: cycle_graphics_requested.emit())
	sv.add_child(_opt_graphics_btn)

	_opt_time_btn = _make_modal_btn("AMBIENTE: %s" % _time_label)
	_opt_time_btn.pressed.connect(func() -> void: cycle_time_requested.emit())
	sv.add_child(_opt_time_btn)

	_opt_invert_btn = _make_modal_btn("INVERTIR EJE Y: NO")
	_opt_invert_btn.pressed.connect(func() -> void: toggle_invert_requested.emit())
	sv.add_child(_opt_invert_btn)

	_opt_music_btn = _make_modal_btn("VOLUMEN MÚSICA: 50%")
	_opt_music_btn.pressed.connect(_on_cycle_music_vol)
	sv.add_child(_opt_music_btn)

	_opt_sfx_btn = _make_modal_btn("VOLUMEN EFECTOS: 100%")
	_opt_sfx_btn.pressed.connect(_on_cycle_sfx_vol)
	sv.add_child(_opt_sfx_btn)

	var s_back := _make_modal_btn("VOLVER")
	s_back.pressed.connect(close_subpanels)
	sv.add_child(s_back)

	# 2. CONTROLES
	_controls_panel = _make_modal(Vector2(500, 310))
	_subpanel_overlay.add_child(_controls_panel)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	_controls_panel.add_child(cv)
	cv.add_child(_make_modal_title("CONTROLES DE VUELO"))

	var c_lbl := Label.new()
	c_lbl.text = (
		"Ratón / Flechas:  Control de vuelo\n" +
		"W / Shift:  Turbo de poscombustión\n" +
		"S:  Freno aéreo\n" +
		"Espacio / C:  Espiral perforadora\n" +
		"Clic Izq:  Cañones gemelos\n" +
		"Clic Der / Q:  Mega Rayo Aniquilador\n" +
		"E:  Enjambre de rayos perseguidores\n" +
		"ESC:  Pausa / Volver"
	)
	c_lbl.add_theme_font_size_override("font_size", 15)
	c_lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
	cv.add_child(c_lbl)

	var c_back := _make_modal_btn("VOLVER")
	c_back.pressed.connect(close_subpanels)
	cv.add_child(c_back)

	# 3. CREDITOS
	_credits_panel = _make_modal(Vector2(460, 260))
	_subpanel_overlay.add_child(_credits_panel)
	var crv := VBoxContainer.new()
	crv.add_theme_constant_override("separation", 14)
	_credits_panel.add_child(crv)
	crv.add_child(_make_modal_title("CRÉDITOS"))

	var cr_lbl := Label.new()
	cr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cr_lbl.text = (
		"IMPACT FRAMES\n\n" +
		"Motor: Godot Engine 4.7\n" +
		"Combate aéreo táctico y efectos de impacto\n" +
		"Edición Especial 2026"
	)
	cr_lbl.add_theme_font_size_override("font_size", 15)
	cr_lbl.add_theme_color_override("font_color", COL_TEXT_DIM)
	crv.add_child(cr_lbl)

	var cr_back := _make_modal_btn("VOLVER")
	cr_back.pressed.connect(close_subpanels)
	crv.add_child(cr_back)

func _open_subpanel(panel: PanelContainer) -> void:
	close_subpanels()
	if _subpanel_overlay != null:
		_subpanel_overlay.visible = true
	if panel != null:
		panel.visible = true
	if _wheel_root != null:
		_wheel_root.modulate = Color(1.0, 1.0, 1.0, 0.25)

func close_subpanels() -> void:
	if _subpanel_overlay != null:
		_subpanel_overlay.visible = false
	if _settings_panel != null:
		_settings_panel.visible = false
	if _controls_panel != null:
		_controls_panel.visible = false
	if _credits_panel != null:
		_credits_panel.visible = false
	if _wheel_root != null:
		_wheel_root.modulate = Color(1.0, 1.0, 1.0, 1.0)

func has_open_subpanel() -> bool:
	return _subpanel_overlay != null and _subpanel_overlay.visible

func show_toast(msg: String, duration: float = 2.2) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = duration

func set_graphics_label(mode_name: String) -> void:
	_graphics_label = mode_name.to_upper()
	if _opt_graphics_btn != null:
		_opt_graphics_btn.text = "GRÁFICOS: %s" % _graphics_label

func set_time_of_day_label(mode_name: String) -> void:
	_time_label = mode_name.to_upper()
	if _opt_time_btn != null:
		_opt_time_btn.text = "AMBIENTE: %s" % _time_label

func set_invert_y(inverted: bool) -> void:
	_invert_y = inverted
	if _opt_invert_btn != null:
		_opt_invert_btn.text = "INVERTIR EJE Y: %s" % ("SÍ" if inverted else "NO")

func set_volumes(music_vol: float, sfx_vol: float) -> void:
	_music_vol = clampf(music_vol, 0.0, 1.0)
	_sfx_vol = clampf(sfx_vol, 0.0, 1.0)
	if _opt_music_btn != null:
		_opt_music_btn.text = "VOLUMEN MÚSICA: %d%%" % roundi(_music_vol * 100.0)
	if _opt_sfx_btn != null:
		_opt_sfx_btn.text = "VOLUMEN EFECTOS: %d%%" % roundi(_sfx_vol * 100.0)

func _on_cycle_music_vol() -> void:
	var step: int = (roundi(_music_vol * 10.0) + 1) % 11
	var next_v: float = float(step) * 0.1
	set_volumes(next_v, _sfx_vol)
	music_volume_changed.emit(next_v)

func _on_cycle_sfx_vol() -> void:
	var step: int = (roundi(_sfx_vol * 10.0) + 1) % 11
	var next_v: float = float(step) * 0.1
	set_volumes(_music_vol, next_v)
	sfx_volume_changed.emit(next_v)

func _hit_test_wedge(local_pos: Vector2) -> StringName:
	if _wheel_scale <= 0.0001:
		return &""
	var rel: Vector2 = (local_pos - size * 0.5) / _wheel_scale
	var dist: float = rel.length()
	if dist <= 320.0:
		return &"cerrar"
	if dist >= 455.0 and dist <= 808.0:
		var ang_deg: float = fposmod(rad_to_deg(atan2(rel.x, -rel.y)), 360.0)
		var sector: int = int(floor(ang_deg / 45.0)) % SECTOR_ORDER.size()
		return SECTOR_ORDER[sector]
	return &""

func _trigger_wedge(wid: StringName) -> void:
	AudioManager.play_ui_pause_click()
	match wid:
		&"cerrar":
			resume_requested.emit()
		&"guardar":
			save_requested.emit()
		&"cargar":
			load_requested.emit()
		&"ajustes":
			_open_subpanel(_settings_panel)
		&"salir":
			quit_requested.emit()
		&"creditos":
			_open_subpanel(_credits_panel)
		&"reiniciar":
			restart_requested.emit()
		&"controles":
			_open_subpanel(_controls_panel)
		&"menu":
			menu_requested.emit()

func _reset_all_wedges() -> void:
	for wid in _wedge_nodes.keys():
		var tr: TextureRect = _wedge_nodes[wid] as TextureRect
		if tr != null:
			tr.texture = _normal_tex.get(wid) as Texture2D
		var lbl: Label = _wedge_labels.get(wid) as Label
		if lbl != null:
			lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)

func _set_hovered(wid: StringName) -> void:
	if _hovered_id == wid:
		return
	if _hovered_id != &"":
		var prev_tr: TextureRect = _wedge_nodes.get(_hovered_id) as TextureRect
		if prev_tr != null:
			prev_tr.texture = _normal_tex.get(_hovered_id) as Texture2D
		var prev_lbl: Label = _wedge_labels.get(_hovered_id) as Label
		if prev_lbl != null:
			prev_lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
	_hovered_id = wid
	_hover_time = 0.0
	if _hovered_id != &"":
		AudioManager.play_ui_hover()
		var cur_tr: TextureRect = _wedge_nodes.get(_hovered_id) as TextureRect
		var frames: Array = _ensure_hover_frames(_hovered_id)
		if cur_tr != null and not frames.is_empty():
			cur_tr.texture = frames[0] as Texture2D
		var cur_lbl: Label = _wedge_labels.get(_hovered_id) as Label
		if cur_lbl != null:
			cur_lbl.add_theme_color_override("font_color", COL_TEXT_HOVER)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hovered_id != &"" else Control.CURSOR_ARROW

func _gui_input(event: InputEvent) -> void:
	if not visible or has_open_subpanel():
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_set_hovered(_hit_test_wedge(mm.position))
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var wid: StringName = _hit_test_wedge(mb.position)
			_set_hovered(wid)
			if wid != &"":
				_trigger_wedge(wid)
				accept_event()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE and has_open_subpanel():
			close_subpanels()
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:
		return
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_lbl != null:
			_toast_lbl.visible = false

	if _hovered_id != &"" and not has_open_subpanel():
		_hover_time += delta
		var frames: Array = _hover_frames.get(_hovered_id, [])
		if not frames.is_empty():
			var idx: int = int(floor(_hover_time * HOVER_FPS)) % frames.size()
			var tr: TextureRect = _wedge_nodes.get(_hovered_id) as TextureRect
			if tr != null:
				tr.texture = frames[idx] as Texture2D
