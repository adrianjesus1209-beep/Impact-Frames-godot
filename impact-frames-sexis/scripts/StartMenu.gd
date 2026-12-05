class_name StartMenu
extends Control

const EfectoOndaClicScript = preload("res://scripts/EfectoOndaClic.gd")
const UI_DIR: String = "res://assets/ui/menu_inicio"
const BG_VIDEO_PATH: String = UI_DIR + "/fondo_animado.ogv"

const COL_BG := Color(0.04, 0.055, 0.075, 1.0)
const COL_VEIL := Color(0.03, 0.045, 0.065, 0.36)
const COL_DIVIDER := Color(0.54, 0.62, 0.70, 0.28)
const COL_TEXT_WHITE := Color(0.93, 0.96, 0.98, 1.0)
const COL_TEXT_DIM := Color(0.60, 0.67, 0.74, 0.90)
const COL_TEXT_ACTIVE := Color(1.0, 0.94, 0.86, 1.0)
const COL_ORANGE := Color(1.0, 0.56, 0.20, 1.0)

const CAM_DIST_DEFAULT: float = 20.5
const CAM_DIST_MIN: float = 11.5
const CAM_DIST_MAX: float = 32.0
const CAM_DIR_UNIT: Vector3 = Vector3(0.0, 0.125823, 0.992053)

signal start_requested()
signal load_requested()
signal cycle_graphics_requested()
signal cycle_time_requested()
signal toggle_invert_requested()
signal music_volume_changed(vol: float)
signal sfx_volume_changed(vol: float)
signal player_variant_selected(variant: int)
signal quit_requested()

class FrameCanvas:
	extends Control
	var menu_ref: StartMenu

	func _draw() -> void:
		if menu_ref != null:
			menu_ref._draw_grid_overlay(self)

class MenuRow:
	var btn: Button
	var name_lbl: Label
	var tag_lbl: Label

var current_unit_index: int = 0

var _bg_fallback: ColorRect
var _bg_video: VideoStreamPlayer
var _bg_veil: ColorRect
var _viewport_container: SubViewportContainer
var _viewport: SubViewport
var _stage_cam: Camera3D
var _accent_light: DirectionalLight3D
var _model_stage: Node3D
var _frame_canvas: FrameCanvas

var _brand_title_lbl: Label
var _brand_sub_lbl: Label
var _main_box: VBoxContainer
var _options_box: VBoxContainer
var _bottom_btn: Button
var _bottom_row: MenuRow

var _start_row: MenuRow
var _load_row: MenuRow
var _options_row: MenuRow

var _opt_graphics_row: MenuRow
var _opt_time_row: MenuRow
var _opt_invert_row: MenuRow
var _opt_music_row: MenuRow
var _opt_sfx_row: MenuRow
var _opt_controls_row: MenuRow

var _unit_index_lbl: Label
var _unit_title_lbl: Label
var _unit_role_lbl: Label
var _status_lbl: Label
var _stats_box: VBoxContainer
var _stat_bars: Array[ProgressBar] = []
var _stat_val_lbls: Array[Label] = []
var _stat_targets: Array[float] = [0.70, 0.68, 0.76, 0.72]
var _stat_fill_styles: Array[StyleBoxFlat] = []
var _footer_lbl: Label
var _unit_dots: Array[Button] = []

var _tex_btn_normal: Texture2D
var _tex_btn_active: Texture2D
var _tex_logo: Texture2D
var _slot_normal_tex: Array[Texture2D] = []
var _slot_active_tex: Array[Texture2D] = []

var _showcase_units: Array[Node3D] = []
var _showcase_meta: Array[Dictionary] = []
var _showcase_thruster_plumes: Array[Dictionary] = []
var _thruster_anim_time: float = 0.0
var selected_player_variant: int = 0

var _options_open: bool = false
var _has_save: bool = false
var _saved_wave: int = 1
var _saved_score: int = 0
var _music_vol: float = 0.50
var _sfx_vol: float = 1.0
var _invert_y: bool = false
var _time_label: String = "DÍA"
var _graphics_label: String = "MEDIO"

var _anim_time: float = 0.0
var _switch_anim: float = 1.0
var _cam_dist: float = CAM_DIST_DEFAULT
var _cam_dist_target: float = CAM_DIST_DEFAULT
var _is_dragging_model: bool = false
var _stage_pitch: float = 0.0
var _drag_vel_y: float = 0.0
var _auto_spin_cooldown: float = 0.0
var _pending_unit_build: bool = false
var _pending_load_delay: float = 0.0
var _menu_frames_shown: int = 0
var _slot_unit_indices: Array[int] = [0, 1, 2, 3, 4, 5]
var _slot_sb_normal: StyleBox
var _slot_sb_hover: StyleBox
var _slot_sb_active: StyleBox
var _loading_overlay_lbl: Label
var _bg_preload_queue: Array[int] = []
var _bg_active_idx: int = -1
var _bg_cooldown: float = 0.0

func _set_anchor_rect(c: Control, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = l
	c.anchor_top = t
	c.anchor_right = r
	c.anchor_bottom = b
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0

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

func _load_ui_textures() -> void:
	_tex_btn_normal = _load_tex(UI_DIR + "/botones/btn_base_normal.png")
	_tex_btn_active = _load_tex(UI_DIR + "/botones/btn_base_activo.png")
	_tex_logo = _load_tex(UI_DIR + "/navegacion/logo_impact_frames.png")
	_slot_normal_tex.clear()
	_slot_active_tex.clear()
	for i in range(1, 7):
		_slot_normal_tex.append(_load_tex(UI_DIR + "/navegacion/slot_%02d_normal.png" % i))
		_slot_active_tex.append(_load_tex(UI_DIR + "/navegacion/slot_%02d_activo.png" % i))

func _make_btn_style(tex: Texture2D, fallback_bg: Color, fallback_border: Color) -> StyleBox:
	if tex != null:
		var sbt := StyleBoxTexture.new()
		sbt.texture = tex
		sbt.texture_margin_left = 20.0
		sbt.texture_margin_right = 20.0
		sbt.texture_margin_top = 18.0
		sbt.texture_margin_bottom = 18.0
		sbt.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sbt.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		return sbt
	var sb := StyleBoxFlat.new()
	sb.bg_color = fallback_bg
	sb.border_color = fallback_border
	sb.set_border_width_all(1)
	return sb

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_ui_textures()
	_build_background()
	_build_showcase_viewport()
	_build_grid_overlay()
	_build_ui_columns()
	_populate_showcase_units()
	select_unit(0)
	set_options_open(false)
	add_child(EfectoOndaClicScript.new())

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _bg_video != null:
		_bg_video.paused = not visible
		if visible and not _bg_video.is_playing() and _bg_video.stream != null:
			_bg_video.play()

func play_video() -> void:
	if not is_instance_valid(_bg_video):
		return
	if _bg_video.stream == null:
		var vstream: VideoStream = null
		if ResourceLoader.exists(BG_VIDEO_PATH):
			var loaded: Resource = ResourceLoader.load(BG_VIDEO_PATH)
			if loaded is VideoStream:
				vstream = loaded as VideoStream
		if vstream == null and FileAccess.file_exists(BG_VIDEO_PATH):
			var theora := VideoStreamTheora.new()
			theora.file = BG_VIDEO_PATH
			vstream = theora
		if vstream != null:
			_bg_video.stream = vstream
	if _bg_video.stream != null:
		_bg_video.paused = false
		if not _bg_video.is_playing():
			_bg_video.play()

func _build_background() -> void:
	_bg_fallback = ColorRect.new()
	_bg_fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_fallback.color = COL_BG
	_bg_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_fallback)

	_bg_video = VideoStreamPlayer.new()
	_bg_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_video.expand = true
	_bg_video.loop = true
	_bg_video.autoplay = true
	_bg_video.volume_db = -80.0
	_bg_video.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vstream: VideoStream = null
	if ResourceLoader.exists(BG_VIDEO_PATH):
		var loaded: Resource = ResourceLoader.load(BG_VIDEO_PATH)
		if loaded is VideoStream:
			vstream = loaded as VideoStream
	if vstream == null and FileAccess.file_exists(BG_VIDEO_PATH):
		var theora := VideoStreamTheora.new()
		theora.file = BG_VIDEO_PATH
		vstream = theora
	if vstream != null:
		_bg_video.stream = vstream
	add_child(_bg_video)
	_bg_video.play()

	_bg_veil = ColorRect.new()
	_bg_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_veil.color = COL_VEIL
	_bg_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_veil)

func _build_showcase_viewport() -> void:
	_viewport_container = SubViewportContainer.new()
	_set_anchor_rect(_viewport_container, 0.425, 0.13, 0.985, 0.72)
	_viewport_container.stretch = true
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_viewport_container.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_viewport_container.gui_input.connect(_on_showcase_gui_input)
	add_child(_viewport_container)

	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.scaling_3d_scale = 1.0
	_viewport_container.add_child(_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.68, 0.74)
	env.ambient_light_energy = 1.15
	env.glow_enabled = false
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)

	_stage_cam = Camera3D.new()
	_stage_cam.position = Vector3(0.0, 2.6, 20.5)
	_stage_cam.fov = 33.0
	_stage_cam.far = 250.0
	_viewport.add_child(_stage_cam)
	_stage_cam.look_at(Vector3(0.0, -0.1, 0.0), Vector3.UP)

	_accent_light = DirectionalLight3D.new()
	_accent_light.light_color = Color(0.95, 0.97, 1.0)
	_accent_light.light_energy = 2.0
	_accent_light.rotation_degrees = Vector3(-28.0, 34.0, 0.0)
	_viewport.add_child(_accent_light)

	_model_stage = Node3D.new()
	_model_stage.position = Vector3(0.0, 0.35, 0.0)
	_viewport.add_child(_model_stage)

func _build_grid_overlay() -> void:
	_frame_canvas = FrameCanvas.new()
	_frame_canvas.menu_ref = self
	_frame_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame_canvas)

func _draw_grid_overlay(canvas: Control) -> void:
	var vp: Vector2 = canvas.size
	if vp.x < 10.0 or vp.y < 10.0:
		return

	var x_left: float = vp.x * 0.072
	var x_right: float = vp.x * 0.968
	var y_top: float = vp.y * 0.125
	var y_bot: float = vp.y * 0.922

	canvas.draw_line(Vector2(x_left, y_top), Vector2(x_right, y_top), COL_DIVIDER, 1.2)
	canvas.draw_line(Vector2(vp.x * 0.425, y_bot), Vector2(x_right, y_bot), COL_DIVIDER, 1.0)
	canvas.draw_line(Vector2(x_left, y_bot), Vector2(vp.x * 0.405, y_bot), Color(0.54, 0.62, 0.70, 0.18), 1.0)

func _build_ui_columns() -> void:
	# Top-left tactical emblem + title
	var brand_row := HBoxContainer.new()
	_set_anchor_rect(brand_row, 0.032, 0.032, 0.41, 0.115)
	brand_row.add_theme_constant_override("separation", 12)
	add_child(brand_row)

	var logo_rect := TextureRect.new()
	logo_rect.texture = _tex_logo
	logo_rect.custom_minimum_size = Vector2(44, 44)
	logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand_row.add_child(logo_rect)

	var brand_text := VBoxContainer.new()
	brand_text.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_text.add_theme_constant_override("separation", 1)
	brand_row.add_child(brand_text)

	_brand_title_lbl = Label.new()
	_brand_title_lbl.text = "IMPACT FRAMES"
	_brand_title_lbl.add_theme_font_size_override("font_size", 26)
	_brand_title_lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
	_brand_title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	brand_text.add_child(_brand_title_lbl)

	_brand_sub_lbl = Label.new()
	_brand_sub_lbl.text = ""
	_brand_sub_lbl.add_theme_font_size_override("font_size", 11)
	_brand_sub_lbl.add_theme_color_override("font_color", COL_TEXT_DIM)
	brand_text.add_child(_brand_sub_lbl)

	# Left column main menu rows
	_main_box = VBoxContainer.new()
	_set_anchor_rect(_main_box, 0.072, 0.155, 0.408, 0.70)
	_main_box.add_theme_constant_override("separation", 6)
	add_child(_main_box)

	_start_row = _create_menu_row("INICIAR", "", "Despega en una nueva incursión aérea (Oleada 1).", false)
	_start_row.btn.pressed.connect(func() -> void:
		AudioManager.play_ui_start()
		start_requested.emit()
	)
	_main_box.add_child(_start_row.btn)

	_load_row = _create_menu_row("CARGAR", "", "Retoma la última oleada y puntuación guardadas.", false)
	_load_row.btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_on_load_pressed()
	)
	_main_box.add_child(_load_row.btn)

	_options_row = _create_menu_row("OPCIONES", "", "Configura ambiente, controles y volumen de audio.", false)
	_options_row.btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		set_options_open(true)
	)
	_main_box.add_child(_options_row.btn)

	# Inline options rows
	_options_box = VBoxContainer.new()
	_set_anchor_rect(_options_box, 0.072, 0.155, 0.408, 0.835)
	_options_box.add_theme_constant_override("separation", 6)
	_options_box.visible = false
	add_child(_options_box)

	_opt_graphics_row = _create_menu_row("CALIDAD GRÁFICA", _graphics_label, "Ajusta resolución y rendimiento: Bajo (FSR 70%), Medio (FSR 85%) o Alto (Nativo 100%).", false)
	_opt_graphics_row.btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		cycle_graphics_requested.emit()
	)
	_options_box.add_child(_opt_graphics_row.btn)

	_opt_time_row = _create_menu_row("AMBIENTE", _time_label, "Cambia la iluminación del cielo: Día, Atardecer o Noche.", false)
	_opt_time_row.btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		cycle_time_requested.emit()
	)
	_options_box.add_child(_opt_time_row.btn)

	_opt_invert_row = _create_menu_row("INVERTIR EJE Y", "NO", "Invierte el cabeceo vertical de la nave.", false)
	_opt_invert_row.btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_on_toggle_invert_pressed()
	)
	_options_box.add_child(_opt_invert_row.btn)

	_opt_music_row = _create_menu_row("VOLUMEN MÚSICA", "50%", "Ajusta la intensidad de la música del menú (pasos de 10%).", false)
	_opt_music_row.btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_on_cycle_music_volume()
	)
	_options_box.add_child(_opt_music_row.btn)

	_opt_sfx_row = _create_menu_row("VOLUMEN EFECTOS", "100%", "Ajusta el volumen de disparos, rayos y explosiones.", false)
	_opt_sfx_row.btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_on_cycle_sfx_volume()
	)
	_options_box.add_child(_opt_sfx_row.btn)

	_opt_controls_row = _create_menu_row("CONTROLES", "", "Muestra el esquema completo de vuelo y armas.", false)
	_opt_controls_row.btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_show_controls_summary()
	)
	_options_box.add_child(_opt_controls_row.btn)

	# Bottom-left pinned SALIR / VOLVER bar
	_bottom_row = _create_menu_row("SALIR", "", "Cierra la sesión y sale del juego.", true)
	_bottom_btn = _bottom_row.btn
	_set_anchor_rect(_bottom_btn, 0.072, 0.848, 0.408, 0.916)
	_bottom_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		_on_bottom_btn_pressed()
	)
	add_child(_bottom_btn)

	# Top-right unit header above top divider
	var header_bar := HBoxContainer.new()
	_set_anchor_rect(header_bar, 0.425, 0.048, 0.968, 0.115)
	header_bar.add_theme_constant_override("separation", 12)
	add_child(header_bar)

	_unit_index_lbl = Label.new()
	_unit_index_lbl.text = "01 / 15"
	_unit_index_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_unit_index_lbl.add_theme_font_size_override("font_size", 16)
	_unit_index_lbl.add_theme_color_override("font_color", COL_TEXT_DIM)
	header_bar.add_child(_unit_index_lbl)

	_unit_title_lbl = Label.new()
	_unit_title_lbl.text = "CAZA PRINCIPAL"
	_unit_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_unit_title_lbl.add_theme_font_size_override("font_size", 20)
	_unit_title_lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
	header_bar.add_child(_unit_title_lbl)

	_unit_role_lbl = Label.new()
	_unit_role_lbl.text = "ALIADO"
	_unit_role_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_unit_role_lbl.add_theme_font_size_override("font_size", 13)
	_unit_role_lbl.add_theme_color_override("font_color", COL_TEXT_DIM)
	header_bar.add_child(_unit_role_lbl)

	# Unit description readout (hidden when stat bars are shown; kept for status toast compatibility)
	_status_lbl = Label.new()
	_set_anchor_rect(_status_lbl, 0.425, 0.635, 0.955, 0.675)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_status_lbl.visible = false
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
	_status_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	add_child(_status_lbl)

	# 4 tactical stat bars: VIDA, CADENCIA, VELOCIDAD, DAÑO
	_stats_box = VBoxContainer.new()
	_set_anchor_rect(_stats_box, 0.425, 0.680, 0.955, 0.826)
	_stats_box.add_theme_constant_override("separation", 8)
	_stats_box.alignment = BoxContainer.ALIGNMENT_END
	_stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stats_box)

	var stat_names: Array[String] = ["VIDA", "CADENCIA", "VELOCIDAD", "DAÑO"]
	for i in range(4):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stats_box.add_child(row)

		var lbl := Label.new()
		lbl.text = stat_names[i]
		lbl.custom_minimum_size = Vector2(96, 18)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", COL_TEXT_DIM)
		lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
		row.add_child(lbl)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = _stat_targets[i] * 100.0
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(0, 10)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var bg_sb := StyleBoxFlat.new()
		bg_sb.bg_color = Color(0.07, 0.11, 0.16, 0.82)
		bg_sb.border_color = Color(0.32, 0.50, 0.68, 0.45)
		bg_sb.set_border_width_all(1)
		bg_sb.set_corner_radius_all(2)
		bar.add_theme_stylebox_override("background", bg_sb)

		var fill_sb := StyleBoxFlat.new()
		fill_sb.bg_color = Color(0.24, 0.88, 1.0, 0.92)
		fill_sb.set_corner_radius_all(2)
		bar.add_theme_stylebox_override("fill", fill_sb)
		_stat_fill_styles.append(fill_sb)
		row.add_child(bar)
		_stat_bars.append(bar)

		var val_lbl := Label.new()
		val_lbl.text = "%d%%" % roundi(_stat_targets[i] * 100.0)
		val_lbl.custom_minimum_size = Vector2(46, 18)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val_lbl.add_theme_font_size_override("font_size", 13)
		val_lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
		val_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
		row.add_child(val_lbl)
		_stat_val_lbls.append(val_lbl)

	_loading_overlay_lbl = Label.new()
	_set_anchor_rect(_loading_overlay_lbl, 0.425, 0.44, 0.968, 0.52)
	_loading_overlay_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_overlay_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading_overlay_lbl.text = "CARGANDO MODELO 3D..."
	_loading_overlay_lbl.add_theme_font_size_override("font_size", 15)
	_loading_overlay_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0, 0.85))
	_loading_overlay_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_loading_overlay_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_overlay_lbl.visible = false
	add_child(_loading_overlay_lbl)

	# Bottom-right showcase pagination bar: < ANTERIOR   01 02 03 04 05 06   SIGUIENTE >
	var switcher := HBoxContainer.new()
	_set_anchor_rect(switcher, 0.425, 0.848, 0.968, 0.914)
	switcher.add_theme_constant_override("separation", 10)
	switcher.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(switcher)

	var prev_btn := _create_pager_btn("< ANTERIOR")
	prev_btn.custom_minimum_size = Vector2(120, 44)
	prev_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		prev_unit()
	)
	switcher.add_child(prev_btn)

	for i in range(6):
		var dot_btn := _create_slot_btn(i)
		dot_btn.custom_minimum_size = Vector2(46, 46)
		var slot_i: int = i
		dot_btn.pressed.connect(func() -> void:
			AudioManager.play_ui_click()
			if slot_i < _slot_unit_indices.size():
				select_unit(_slot_unit_indices[slot_i])
		)
		switcher.add_child(dot_btn)
		_unit_dots.append(dot_btn)

	var next_btn := _create_pager_btn("SIGUIENTE >")
	next_btn.custom_minimum_size = Vector2(120, 44)
	next_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_click()
		next_unit()
	)
	switcher.add_child(next_btn)

	# Bottom-right key hints footer
	_footer_lbl = Label.new()
	_set_anchor_rect(_footer_lbl, 0.425, 0.932, 0.968, 0.985)
	_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_footer_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer_lbl.text = "[ARRASTRAR] ROTAR    [RUEDA] ZOOM    [A/D] CAMBIAR NAVE    [ENTER] CONFIRMAR    [ESC] ATRÁS"
	_footer_lbl.add_theme_font_size_override("font_size", 12)
	_footer_lbl.add_theme_color_override("font_color", COL_TEXT_DIM)
	add_child(_footer_lbl)

func _create_menu_row(title_txt: String, tag_txt: String, desc_txt: String, _pinned_highlight: bool) -> MenuRow:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 52)
	btn.flat = false
	btn.text = ""
	btn.focus_mode = Control.FOCUS_ALL

	var sb_normal: StyleBox = _make_btn_style(_tex_btn_normal, Color(0.14, 0.17, 0.21, 0.80), Color(0.32, 0.38, 0.44, 0.65))
	var sb_active: StyleBox = _make_btn_style(_tex_btn_active, Color(0.68, 0.34, 0.09, 0.90), COL_ORANGE)

	btn.add_theme_stylebox_override("normal", sb_normal)
	btn.add_theme_stylebox_override("hover", sb_active)
	btn.add_theme_stylebox_override("focus", sb_active)
	btn.add_theme_stylebox_override("pressed", sb_active)

	var pad_left := MarginContainer.new()
	pad_left.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad_left.add_theme_constant_override("margin_left", 24)
	pad_left.add_theme_constant_override("margin_right", 24)
	btn.add_child(pad_left)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 8)
	pad_left.add_child(hbox)

	var name_lbl := Label.new()
	name_lbl.text = title_txt
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
	name_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	hbox.add_child(name_lbl)

	var tag_lbl := Label.new()
	tag_lbl.text = tag_txt
	tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag_lbl.add_theme_font_size_override("font_size", 12)
	tag_lbl.add_theme_color_override("font_color", COL_TEXT_DIM)
	hbox.add_child(tag_lbl)

	var update_row_colors := func(is_focused: bool) -> void:
		name_lbl.add_theme_color_override("font_color", COL_TEXT_ACTIVE if is_focused else COL_TEXT_WHITE)
		tag_lbl.add_theme_color_override("font_color", COL_TEXT_ACTIVE if is_focused else COL_TEXT_DIM)

	btn.focus_entered.connect(func() -> void:
		update_row_colors.call(true)
		if _status_lbl != null:
			_status_lbl.text = desc_txt
	)
	btn.focus_exited.connect(func() -> void:
		update_row_colors.call(false)
	)
	btn.mouse_entered.connect(func() -> void:
		AudioManager.play_ui_hover()
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.gui_release_focus()
		update_row_colors.call(true)
		if _status_lbl != null:
			_status_lbl.text = desc_txt
	)
	btn.mouse_exited.connect(func() -> void:
		update_row_colors.call(btn.has_focus())
	)

	var row := MenuRow.new()
	row.btn = btn
	row.name_lbl = name_lbl
	row.tag_lbl = tag_lbl
	return row

func _create_pager_btn(txt: String) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_entered.connect(func() -> void:
		AudioManager.play_ui_hover()
	)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", COL_TEXT_DIM)
	btn.add_theme_color_override("font_hover_color", COL_TEXT_ACTIVE)
	btn.add_theme_color_override("font_pressed_color", COL_TEXT_ACTIVE)

	var sb_n: StyleBox = _make_btn_style(_tex_btn_normal, Color(0.14, 0.17, 0.21, 0.75), Color(0.32, 0.38, 0.44, 0.55))
	var sb_h: StyleBox = _make_btn_style(_tex_btn_active, Color(0.68, 0.34, 0.09, 0.85), COL_ORANGE)

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	return btn

func _make_slot_tex_style(tex: Texture2D, mod_col: Color, fallback_bg: Color, fallback_border: Color, border_w: int) -> StyleBox:
	if tex != null:
		var sbt := StyleBoxTexture.new()
		sbt.texture = tex
		sbt.texture_margin_left = 8.0
		sbt.texture_margin_right = 8.0
		sbt.texture_margin_top = 8.0
		sbt.texture_margin_bottom = 8.0
		sbt.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sbt.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sbt.modulate_color = mod_col
		return sbt
	var sb := StyleBoxFlat.new()
	sb.bg_color = fallback_bg
	sb.border_color = fallback_border
	sb.set_border_width_all(border_w)
	return sb

func _ensure_slot_styles() -> void:
	if _slot_sb_normal != null:
		return
	_slot_sb_normal = _make_slot_tex_style(
		_tex_btn_normal, Color(0.88, 0.92, 0.96, 0.92),
		Color(0.14, 0.17, 0.21, 0.80), Color(0.32, 0.38, 0.44, 0.65), 1
	)
	_slot_sb_hover = _make_slot_tex_style(
		_tex_btn_active, Color(1.0, 0.92, 0.85, 0.92),
		Color(0.45, 0.22, 0.08, 0.86), COL_ORANGE, 2
	)
	_slot_sb_active = _make_slot_tex_style(
		_tex_btn_active, Color(1.0, 1.0, 1.0, 1.0),
		Color(0.68, 0.34, 0.09, 0.92), COL_ORANGE, 2
	)

func _create_slot_btn(idx: int) -> Button:
	_ensure_slot_styles()
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.text = "%02d" % (idx + 1)
	btn.add_theme_font_size_override("font_size", 15)
	btn.add_theme_color_override("font_color", COL_TEXT_DIM)
	btn.add_theme_color_override("font_hover_color", COL_TEXT_WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_TEXT_WHITE)
	btn.add_theme_stylebox_override("normal", _slot_sb_normal)
	btn.add_theme_stylebox_override("hover", _slot_sb_hover)
	btn.add_theme_stylebox_override("pressed", _slot_sb_active)
	btn.mouse_entered.connect(func() -> void:
		AudioManager.play_ui_hover()
	)
	return btn

func _populate_showcase_units() -> void:
	_showcase_units.clear()
	_showcase_meta = [
		{
			"name": "CAZA PRINCIPAL // CHEETAH D2",
			"role": "PROTAGONISTA 01 — EQUILIBRADO",
			"desc": "Caza interceptor equilibrado: cañones gemelos, 24 rayos perseguidores, giro-taladro y Mega Rayo Aniquilador.",
			"light": Color(0.92, 0.96, 1.0),
			"yaw": -0.45, "pitch": 0.14, "scale": 0.92,
			"is_enemy": false, "tier": 0,
		},
		{
			"name": "PROTA II // ASALTO PESADO",
			"role": "PROTAGONISTA 02 — BLINDAJE Y MEGA RAYO",
			"desc": "140 HP de blindaje reforzado y Mega Rayo Aniquilador +25% de energía y potencia destructiva.",
			"light": Color(0.75, 0.92, 1.0),
			"yaw": -0.45, "pitch": 0.14, "scale": 0.95,
			"is_enemy": false, "tier": 1,
		},
		{
			"name": "PROTA III // INTERCEPTOR VELOZ",
			"role": "PROTAGONISTA 03 — ALTA VELOCIDAD",
			"desc": "+18% velocidad máxima y +20% agilidad de maniobra para esquivar descargas y dominar a distancia.",
			"light": Color(0.72, 1.0, 0.94),
			"yaw": -0.45, "pitch": 0.14, "scale": 0.95,
			"is_enemy": false, "tier": 2,
		},
		{
			"name": "PROTA IV // ESPECIALISTA MISILERO",
			"role": "PROTAGONISTA 04 — RECARGA RÁPIDA",
			"desc": "Carga de misiles teledirigidos 32% más rápida (0.52s) y +25% energía de giro supersónico.",
			"light": Color(0.84, 0.90, 1.0),
			"yaw": -0.45, "pitch": 0.14, "scale": 0.95,
			"is_enemy": false, "tier": 3,
		},
		{
			"name": "PORTANAVES VIGILANT",
			"role": "BASE AÉREA ALIADA",
			"desc": "Crucero portanaves colosal con pista electromagnética de lanzamiento flotando sobre el campo de batalla.",
			"light": Color(0.70, 0.90, 1.0),
			"yaw": -0.55, "pitch": 0.20, "scale": 1.0,
			"is_enemy": false, "tier": -1,
			"custom_path": MapGenerator.CARRIER_MODEL_PATH,
			"custom_scale": 0.68, "custom_rot_y": 180.0, "custom_center": Vector3(-0.01, 0.41, -0.73),
		},
		{
			"name": "JEFE SUPREMO",
			"role": "ULTRA JEFE // NODRIZA",
			"desc": "Fortaleza orbital protegida por escudo hexagonal global y andanadas masivas.",
			"light": Color(1.0, 0.52, 0.38),
			"yaw": 0.55, "pitch": 0.18, "scale": 0.82,
			"is_enemy": true, "tier": 100,
			"custom_path": JetVisual.SUPREME_MODEL_PATH,
			"custom_scale": 16.0 / 30.826, "custom_rot_y": 180.0, "custom_center": Vector3(0.0, 0.002, 3.332),
		},
		{
			"name": "L-19 NOVI // CAZA ÁGIL",
			"role": "ENEMIGO // NUEVO",
			"desc": "Interceptor ligero de respuesta rápida con maniobras evasivas de alcance medio.",
			"light": Color(1.0, 0.72, 0.45),
			"yaw": 0.50, "pitch": 0.15, "scale": 0.88,
			"is_enemy": true, "tier": 4,
		},
		{
			"name": "L-39ZA ALBATROS",
			"role": "ENEMIGO // NUEVO",
			"desc": "Caza táctico de escuadrón especializado en flanqueo coordinado y ráfagas gemelas.",
			"light": Color(1.0, 0.75, 0.45),
			"yaw": 0.48, "pitch": 0.15, "scale": 0.85,
			"is_enemy": true, "tier": 5,
		},
		{
			"name": "SEA HARRIER FA2",
			"role": "ENEMIGO MISILERO // NUEVO",
			"desc": "Equipado con misiles AIM-9L y AIM-120B. Dispara a larga distancia y rompe el contacto.",
			"light": Color(1.0, 0.68, 0.42),
			"yaw": 0.46, "pitch": 0.14, "scale": 0.80,
			"is_enemy": true, "tier": 6,
		},
		{
			"name": "JAGUAR A // BGL-1000",
			"role": "CAZABOMBARDERO // NUEVO",
			"desc": "Cazabombardero pesado blindado armado con orbes de plasma y lanzas de riel.",
			"light": Color(1.0, 0.78, 0.40),
			"yaw": 0.45, "pitch": 0.14, "scale": 0.76,
			"is_enemy": true, "tier": 7,
		},
		{
			"name": "F-117 NIGHTHAWK",
			"role": "FURTIVO STEALTH // NUEVO",
			"desc": "Bombardero furtivo de gran altitud que ejecuta ataques de precisión desde la distancia.",
			"light": Color(0.85, 0.72, 1.0),
			"yaw": 0.45, "pitch": 0.14, "scale": 0.70,
			"is_enemy": true, "tier": 8,
		},
		{
			"name": "STEALTH JJ-1",
			"role": "ÉLITE FURTIVA // NUEVO",
			"desc": "Caza espacial furtivo de alto peligro con turbo instantáneo, rieles de plasma y misiles.",
			"light": Color(1.0, 0.45, 0.78),
			"yaw": 0.48, "pitch": 0.15, "scale": 0.62,
			"is_enemy": true, "tier": 9,
		},
		{
			"name": "CRUCERO PIRATA ESPECTRO",
			"role": "ULTRA JEFE GIGANTE I",
			"desc": "Crucero pesado pirata colosal con andanadas laterales masivas y escudos hexagonales.",
			"light": Color(1.0, 0.42, 0.25),
			"yaw": 0.55, "pitch": 0.18, "scale": 1.0,
			"is_enemy": true, "tier": 101,
			"custom_path": JetVisual.CRUCERO_PIRATA_PATH,
			"custom_scale": 16.0 / 6.81, "custom_rot_y": 180.0, "custom_center": Vector3(0.0, 0.11, 0.34),
		},
		{
			"name": "HALCÓN CARMESÍ",
			"role": "ULTRA JEFE GIGANTE II",
			"desc": "Coloso aéreo carmesí de alta velocidad con haces orbitales gemelos y lluvia de meteoros.",
			"light": Color(1.0, 0.28, 0.32),
			"yaw": 0.55, "pitch": 0.18, "scale": 1.0,
			"is_enemy": true, "tier": 102,
			"custom_path": JetVisual.HALCON_CARMESI_PATH,
			"custom_scale": 16.0 / 316.22, "custom_rot_y": 180.0, "custom_center": Vector3(0.0, 20.99, 9.51),
		},
		{
			"name": "COLOSO ESPACIAL IV",
			"role": "ULTRA JEFE GIGANTE III",
			"desc": "Fortaleza orbital alargada con espirales de plasma, enjambre teledirigido y mega-rayo.",
			"light": Color(0.62, 0.78, 1.0),
			"yaw": 0.55, "pitch": 0.18, "scale": 1.0,
			"is_enemy": true, "tier": 103,
			"custom_path": JetVisual.SPACESHIP_4_PATH,
			"custom_scale": 18.0 / 0.631, "custom_rot_y": 180.0, "custom_center": Vector3.ZERO,
		},
	]

	_showcase_units.resize(_showcase_meta.size())
	_showcase_units.fill(null)
	_bg_preload_queue.clear()

func _ensure_showcase_unit(idx: int) -> Node3D:
	if idx < 0 or idx >= _showcase_meta.size():
		return null
	if _showcase_units[idx] != null:
		return _showcase_units[idx]

	var m: Dictionary = _showcase_meta[idx]
	var wrapper := Node3D.new()
	wrapper.name = "ShowcaseUnit_%d" % idx
	wrapper.rotation = Vector3(float(m["pitch"]), float(m["yaw"]), 0.0)
	wrapper.scale = Vector3.ONE * float(m["scale"])
	wrapper.visible = false
	_model_stage.add_child(wrapper)

	if m.has("custom_path"):
		var c_path: String = String(m["custom_path"])
		var c_sc: PackedScene = JetVisual.get_model_scene(c_path)
		var c_model: Node3D = c_sc.instantiate() as Node3D if c_sc != null else null
		if c_model != null:
			var u_sc: float = float(m["custom_scale"])
			var rot_y: float = float(m["custom_rot_y"])
			var ctr: Vector3 = m["custom_center"]
			var r_b := Basis(Vector3.UP, deg_to_rad(rot_y))
			c_model.rotation_degrees = Vector3(0.0, rot_y, 0.0)
			c_model.scale = Vector3.ONE * u_sc
			c_model.position = -(r_b * ctr) * u_sc
			_disable_shadows_recursive(c_model)
			if int(m["tier"]) == 103:
				_hide_stray_boss_meshes(c_model)
			wrapper.add_child(c_model)
			var m_tier: int = int(m["tier"])
			if m_tier == 100 or m_tier == 101 or m_tier == 102 or m_tier == 103:
				_add_supreme_showcase_thrusters(wrapper, m_tier)
	else:
		var jv := JetVisual.new()
		wrapper.add_child(jv)
		jv.setup(bool(m["is_enemy"]), int(m["tier"]))
		if "_left_trail" in jv and jv._left_trail != null:
			jv._left_trail.visible = false
		if "_right_trail" in jv and jv._right_trail != null:
			jv._right_trail.visible = false
		jv.clear_trails()

	_showcase_units[idx] = wrapper
	return wrapper

func preload_showcase_unit(idx: int) -> void:
	var u: Node3D = _ensure_showcase_unit(idx)
	if u != null:
		u.visible = false

func _disable_shadows_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_disable_shadows_recursive(ch)

func _hide_stray_boss_meshes(node: Node) -> void:
	if node.name == "Object_30" or node.name == "Object_32":
		if node is Node3D:
			(node as Node3D).visible = false
		return
	for ch in node.get_children():
		_hide_stray_boss_meshes(ch)

func _add_supreme_showcase_thrusters(wrapper: Node3D, m_tier: int = 100) -> void:
	var k: float = 16.0 / 1080.0
	var outer_col := Color(0.24, 0.88, 1.25, 0.85)
	var ring_col := Color(0.45, 0.95, 1.30, 0.88)
	if m_tier == 101:
		outer_col = Color(1.25, 0.44, 0.16, 0.85)
		ring_col = Color(1.35, 0.58, 0.22, 0.88)
	elif m_tier == 102:
		outer_col = Color(1.28, 0.18, 0.34, 0.88)
		ring_col = Color(1.38, 0.28, 0.45, 0.90)
	elif m_tier == 103:
		outer_col = Color(0.45, 0.70, 1.32, 0.88)
		ring_col = Color(0.58, 0.82, 1.40, 0.90)

	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	outer_mat.albedo_color = outer_col

	var inner_mat := StandardMaterial3D.new()
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inner_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	inner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	inner_mat.albedo_color = Color(1.4, 1.32, 1.15, 0.96)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.albedo_color = ring_col

	var specs := []
	if m_tier == 101:
		# Crucero Pirata Espectro: 5 toberas reales
		specs = [
			{"pos": Vector3(0.0, -0.32, 7.65), "r": 0.56, "len": 3.4, "raw": true},
			{"pos": Vector3(-1.38, -0.22, 7.55), "r": 0.42, "len": 2.7, "raw": true},
			{"pos": Vector3(1.38, -0.22, 7.55), "r": 0.42, "len": 2.7, "raw": true},
			{"pos": Vector3(-0.82, -1.05, 7.45), "r": 0.32, "len": 2.2, "raw": true},
			{"pos": Vector3(0.82, -1.05, 7.45), "r": 0.32, "len": 2.2, "raw": true}
		]
	elif m_tier == 102:
		# Halcón Carmesí: 12 toberas reales (2 bloques de 3x2)
		for nx in [-4.013, -3.290, -2.566, 2.590, 3.313, 4.037]:
			specs.append({"pos": Vector3(nx, 0.748, 7.98), "r": 0.28, "len": 2.2, "raw": true})
			specs.append({"pos": Vector3(nx, -0.045, 7.98), "r": 0.28, "len": 2.2, "raw": true})
	elif m_tier == 103:
		# Coloso Espacial IV: 2 propulsores traseros principales
		specs = [
			{"pos": Vector3(-1.21, 0.55, 9.50), "r": 0.62, "len": 3.8, "raw": true},
			{"pos": Vector3(1.21, 0.55, 9.50), "r": 0.62, "len": 3.8, "raw": true}
		]
	else:
		specs = [
			{"pos": Vector3(0.0, 6.0, 515.0), "r": 28.0, "len": 220.0},
			{"pos": Vector3(-135.0, -4.0, 445.0), "r": 21.0, "len": 175.0},
			{"pos": Vector3(135.0, -4.0, 445.0), "r": 21.0, "len": 175.0},
			{"pos": Vector3(-68.0, 38.0, 485.0), "r": 13.0, "len": 125.0},
			{"pos": Vector3(68.0, 38.0, 485.0), "r": 13.0, "len": 125.0}
		]

	for i in range(specs.size()):
		var sp_cfg: Dictionary = specs[i]
		var sc_f: float = 1.0 if bool(sp_cfg.get("raw", false)) else k
		var r: float = float(sp_cfg["r"]) * sc_f
		var plen: float = float(sp_cfg["len"]) * sc_f
		var mount := Node3D.new()
		mount.name = "ShowcaseFlagshipThruster_%d" % i
		mount.position = (sp_cfg["pos"] as Vector3) * sc_f
		wrapper.add_child(mount)

		var outer_cone := CylinderMesh.new()
		outer_cone.top_radius = 1.5 * k
		outer_cone.bottom_radius = r
		outer_cone.height = plen
		outer_cone.radial_segments = 16
		var outer_mi := MeshInstance3D.new()
		outer_mi.mesh = outer_cone
		outer_mi.material_override = outer_mat
		outer_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		outer_mi.position = Vector3(0.0, 0.0, plen * 0.5)
		outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mount.add_child(outer_mi)

		var inner_cone := CylinderMesh.new()
		inner_cone.top_radius = 0.8 * k
		inner_cone.bottom_radius = r * 0.55
		inner_cone.height = plen * 0.58
		inner_cone.radial_segments = 12
		var inner_mi := MeshInstance3D.new()
		inner_mi.mesh = inner_cone
		inner_mi.material_override = inner_mat
		inner_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		inner_mi.position = Vector3(0.0, 0.0, plen * 0.29)
		inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mount.add_child(inner_mi)

		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = r * 0.72
		ring_mesh.outer_radius = r * 1.15
		ring_mesh.rings = 16
		ring_mesh.ring_segments = 8
		var ring_mi := MeshInstance3D.new()
		ring_mi.mesh = ring_mesh
		ring_mi.material_override = ring_mat
		ring_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		ring_mi.position = Vector3(0.0, 0.0, 8.0 * k)
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mount.add_child(ring_mi)

		_showcase_thruster_plumes.append({
			"wrapper": wrapper,
			"outer": outer_mi,
			"inner": inner_mi,
			"ring": ring_mi,
			"plen": plen
		})

func get_unit_count() -> int:
	return _showcase_meta.size()

func get_current_unit_name() -> String:
	if current_unit_index >= 0 and current_unit_index < _showcase_meta.size():
		return String(_showcase_meta[current_unit_index]["name"])
	return ""

func _get_unit_model_path(idx: int) -> String:
	if idx >= 0 and idx < _showcase_meta.size():
		var m: Dictionary = _showcase_meta[idx]
		if m.has("custom_path"):
			return String(m["custom_path"])
		if not bool(m["is_enemy"]):
			match int(m["tier"]):
				0: return JetVisual.JET_MODEL_PATH
				1: return JetVisual.PROTA_ASALTO_PATH
				2: return JetVisual.PROTA_VELOZ_PATH
				3: return JetVisual.PROTA_MISILERO_PATH
		else:
			match int(m["tier"]):
				0: return JetVisual.ENEMIGO1_PATH
				1: return JetVisual.NAVE1_PATH
				2: return JetVisual.JEFE1_PATH
				3: return JetVisual.JEFE2_PATH
				4: return JetVisual.L19_PATH
				5: return JetVisual.L39_PATH
				6: return JetVisual.HARRIER_PATH
				7: return JetVisual.JAGUAR_PATH
				8: return JetVisual.F117_PATH
				9: return JetVisual.JJ1_PATH
	return JetVisual.JET_MODEL_PATH

func set_selected_player_variant(variant: int) -> void:
	selected_player_variant = clampi(variant, 0, 3)

func get_selected_player_variant() -> int:
	return selected_player_variant

func _update_pagination_slots() -> void:
	_ensure_slot_styles()
	var total: int = _showcase_meta.size()
	var visible_slots: int = _unit_dots.size()
	if _slot_unit_indices.size() != visible_slots:
		_slot_unit_indices.resize(visible_slots)
	var win_start: int = clampi(current_unit_index - 2, 0, maxi(0, total - visible_slots))
	for slot_i in range(visible_slots):
		var u_idx: int = win_start + slot_i
		_slot_unit_indices[slot_i] = u_idx
		var d_btn: Button = _unit_dots[slot_i]
		d_btn.visible = (u_idx < total)
		if not d_btn.visible:
			continue
		d_btn.text = "%02d" % (u_idx + 1)
		var is_sel: bool = (u_idx == current_unit_index)
		d_btn.add_theme_stylebox_override("normal", _slot_sb_active if is_sel else _slot_sb_normal)
		d_btn.add_theme_color_override("font_color", COL_TEXT_WHITE if is_sel else COL_TEXT_DIM)

func _enqueue_bg_preload(idx: int, front: bool = false) -> void:
	if idx < 0 or idx >= _showcase_units.size() or _showcase_units[idx] != null:
		return
	_bg_preload_queue.erase(idx)
	if front:
		_bg_preload_queue.push_front(idx)
	else:
		_bg_preload_queue.append(idx)

func select_unit(idx: int) -> void:
	if _showcase_meta.is_empty():
		return
	current_unit_index = posmod(idx, _showcase_meta.size())
	_switch_anim = 0.0
	_cam_dist_target = CAM_DIST_DEFAULT
	_stage_pitch = 0.0
	_drag_vel_y = 0.0
	_auto_spin_cooldown = 0.0

	for i in range(_showcase_units.size()):
		if _showcase_units[i] != null:
			_showcase_units[i].visible = false

	_update_pagination_slots()

	if _showcase_units[current_unit_index] != null:
		_showcase_units[current_unit_index].visible = true
		_pending_unit_build = false
		if _loading_overlay_lbl != null:
			_loading_overlay_lbl.visible = false
	else:
		var unit_path: String = _get_unit_model_path(current_unit_index)
		if JetVisual.is_model_ready(unit_path):
			_ensure_showcase_unit(current_unit_index)
			if _showcase_units[current_unit_index] != null:
				_showcase_units[current_unit_index].visible = true
			_pending_unit_build = false
			if _loading_overlay_lbl != null:
				_loading_overlay_lbl.visible = false
		elif JetVisual.is_model_failed(unit_path):
			_pending_unit_build = false
			if _loading_overlay_lbl != null:
				_loading_overlay_lbl.visible = false
		else:
			_pending_unit_build = true
			_pending_load_delay = 0.08
			if _loading_overlay_lbl != null:
				_loading_overlay_lbl.text = "CARGANDO MODELO 3D... 0%"
				_loading_overlay_lbl.visible = true

	_bg_cooldown = 0.45
	_enqueue_bg_preload(posmod(current_unit_index - 1, _showcase_meta.size()), true)
	_enqueue_bg_preload(posmod(current_unit_index + 1, _showcase_meta.size()), true)

	var m: Dictionary = _showcase_meta[current_unit_index]
	var m_tier: int = int(m["tier"])
	var is_playable: bool = (not bool(m["is_enemy"])) and m_tier >= 0 and m_tier <= 3
	if is_playable:
		selected_player_variant = m_tier
		player_variant_selected.emit(selected_player_variant)

	if _unit_index_lbl != null:
		_unit_index_lbl.text = "%02d / %02d" % [current_unit_index + 1, _showcase_meta.size()]
	if _unit_title_lbl != null:
		_unit_title_lbl.text = String(m["name"])
	if _unit_role_lbl != null:
		var role_txt: String = String(m["role"])
		if is_playable:
			role_txt += "  [EQUIPADA PARA DESPEGAR]"
		_unit_role_lbl.text = role_txt
		var col: Color = Color(0.32, 0.96, 1.0, 1.0) if is_playable else (COL_TEXT_DIM if not bool(m["is_enemy"]) else Color(1.0, 0.62, 0.28, 0.98))
		_unit_role_lbl.add_theme_color_override("font_color", col)
	var show_stats: bool = is_playable or bool(m["is_enemy"])
	if _stats_box != null:
		_stats_box.visible = show_stats
	if _status_lbl != null:
		_status_lbl.visible = not show_stats
		if not show_stats:
			_status_lbl.text = String(m["desc"])
	if show_stats:
		var st_vals: Array[float] = _get_unit_stat_values(bool(m["is_enemy"]), m_tier)
		var bar_col := Color(0.24, 0.88, 1.0, 0.92) if not bool(m["is_enemy"]) else (Color(1.0, 0.28, 0.36, 0.94) if m_tier >= 100 else Color(1.0, 0.58, 0.24, 0.92))
		for i in range(mini(4, st_vals.size())):
			_stat_targets[i] = st_vals[i]
			if i < _stat_fill_styles.size():
				_stat_fill_styles[i].bg_color = bar_col
			if i < _stat_val_lbls.size():
				_stat_val_lbls[i].text = "%d%%" % roundi(st_vals[i] * 100.0)
	if _accent_light != null:
		_accent_light.light_color = Color(0.95, 0.97, 1.0).lerp(m["light"], 0.35)

func _get_unit_stat_values(is_enemy: bool, tier: int) -> Array[float]:
	if not is_enemy:
		match tier:
			0: return [0.70, 0.68, 0.76, 0.72]
			1: return [0.98, 0.45, 0.70, 0.96]
			2: return [0.64, 0.98, 0.98, 0.58]
			3: return [0.74, 0.66, 0.80, 0.84]
			_: return [1.00, 0.35, 0.25, 0.65]
	match tier:
		4: return [0.38, 0.72, 0.82, 0.44]
		5: return [0.46, 0.76, 0.74, 0.52]
		6: return [0.55, 0.60, 0.72, 0.68]
		7: return [0.72, 0.54, 0.64, 0.78]
		8: return [0.62, 0.50, 0.68, 0.82]
		9: return [0.80, 0.84, 0.92, 0.88]
		100: return [0.92, 0.74, 0.45, 0.90]
		101: return [0.95, 0.78, 0.48, 0.92]
		102: return [0.98, 0.86, 0.65, 0.96]
		103: return [1.00, 0.82, 0.52, 1.00]
		_: return [0.50, 0.50, 0.50, 0.50]

func next_unit() -> void:
	select_unit(current_unit_index + 1)

func prev_unit() -> void:
	select_unit(current_unit_index - 1)

func set_options_open(open: bool) -> void:
	_options_open = open
	if _main_box != null:
		_main_box.visible = not open
	if _options_box != null:
		_options_box.visible = open
	if _brand_sub_lbl != null:
		_brand_sub_lbl.text = "CONFIGURACIÓN DE SISTEMA" if open else ""
	if _bottom_row != null:
		_bottom_row.name_lbl.text = "VOLVER" if open else "SALIR"
		_bottom_row.tag_lbl.text = ""
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.gui_release_focus()
	if open and _status_lbl != null:
		_status_lbl.text = "Ajusta los parámetros del combate."
	elif not open:
		select_unit(current_unit_index)

func is_options_open() -> bool:
	return _options_open

func set_save_info(has_save: bool, saved_wave: int, saved_score: int) -> void:
	_has_save = has_save
	_saved_wave = saved_wave
	_saved_score = saved_score
	if _load_row != null:
		_load_row.tag_lbl.text = ""
		_load_row.name_lbl.add_theme_color_override("font_color", COL_TEXT_WHITE if has_save else COL_TEXT_DIM)

func set_graphics_label(mode_name: String) -> void:
	_graphics_label = mode_name.to_upper()
	if _opt_graphics_row != null and _opt_graphics_row.tag_lbl != null:
		_opt_graphics_row.tag_lbl.text = _graphics_label

func set_time_of_day_label(mode_name: String) -> void:
	_time_label = mode_name.to_upper()
	if _opt_time_row != null:
		_opt_time_row.tag_lbl.text = _time_label

func set_invert_y(inverted: bool) -> void:
	_invert_y = inverted
	if _opt_invert_row != null:
		_opt_invert_row.tag_lbl.text = "SÍ" if inverted else "NO"

func set_volumes(music_vol: float, sfx_vol: float) -> void:
	_music_vol = clampf(music_vol, 0.0, 1.0)
	_sfx_vol = clampf(sfx_vol, 0.0, 1.0)
	if _opt_music_row != null:
		_opt_music_row.tag_lbl.text = "%d%%" % roundi(_music_vol * 100.0)
	if _opt_sfx_row != null:
		_opt_sfx_row.tag_lbl.text = "%d%%" % roundi(_sfx_vol * 100.0)

func show_status_message(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg

func _on_load_pressed() -> void:
	if _has_save:
		load_requested.emit()
	else:
		show_status_message("No hay ninguna partida guardada todavía.")

func _exit_tree() -> void:
	stop_video()

func stop_video() -> void:
	if is_instance_valid(_bg_video):
		_bg_video.stop()

func _on_bottom_btn_pressed() -> void:
	if _options_open:
		set_options_open(false)
	else:
		stop_video()
		quit_requested.emit()

func _on_toggle_invert_pressed() -> void:
	set_invert_y(not _invert_y)
	toggle_invert_requested.emit()

func _on_cycle_music_volume() -> void:
	var step: int = (roundi(_music_vol * 10.0) + 1) % 11
	var next_v: float = float(step) * 0.1
	set_volumes(next_v, _sfx_vol)
	music_volume_changed.emit(next_v)

func _on_cycle_sfx_volume() -> void:
	var step: int = (roundi(_sfx_vol * 10.0) + 1) % 11
	var next_v: float = float(step) * 0.1
	set_volumes(_music_vol, next_v)
	sfx_volume_changed.emit(next_v)

func _show_controls_summary() -> void:
	show_status_message(
		"Ratón/Flechas: Volar | W/Shift: Turbo | S: Freno | Espacio/C: Espiral\n" +
		"Clic Izq: Cañones | Clic Der/Q: Mega Rayo | E: Perseguidores | Esc: Pausa"
	)

func _on_showcase_gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_dragging_model = mb.pressed
			if mb.pressed:
				_drag_vel_y = 0.0
				_auto_spin_cooldown = 2.4
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist_target = clampf(_cam_dist_target - 1.8, CAM_DIST_MIN, CAM_DIST_MAX)
			if _viewport_container != null:
				_viewport_container.accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist_target = clampf(_cam_dist_target + 1.8, CAM_DIST_MIN, CAM_DIST_MAX)
			if _viewport_container != null:
				_viewport_container.accept_event()
	elif event is InputEventMouseMotion and _is_dragging_model:
		var mm := event as InputEventMouseMotion
		if _model_stage != null:
			_model_stage.rotation.y += mm.relative.x * 0.0085
			_stage_pitch = clampf(_stage_pitch + mm.relative.y * 0.0065, -0.82, 0.82)
			_model_stage.rotation.x = _stage_pitch
		_drag_vel_y = clampf(mm.relative.x * 0.16, -6.0, 6.0)
		_auto_spin_cooldown = 2.4

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_is_dragging_model = false
	elif event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_UP or kev.keycode == KEY_DOWN or kev.keycode == KEY_W or kev.keycode == KEY_S:
				var vp: Viewport = get_viewport()
				if vp != null and vp.gui_get_focus_owner() == null:
					var target_row: MenuRow = _opt_time_row if _options_open else _start_row
					if target_row != null and target_row.btn != null:
						target_row.btn.grab_focus()
						vp.set_input_as_handled()
						return
			if kev.keycode == KEY_LEFT or kev.keycode == KEY_A:
				prev_unit()
				get_viewport().set_input_as_handled()
			elif kev.keycode == KEY_RIGHT or kev.keycode == KEY_D:
				next_unit()
				get_viewport().set_input_as_handled()
			elif kev.keycode == KEY_ESCAPE and _options_open:
				set_options_open(false)
				get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:
		if _bg_video != null and not _bg_video.paused:
			_bg_video.paused = true
		return
	if _bg_video != null:
		if _bg_video.paused:
			_bg_video.paused = false
		if not _bg_video.is_playing() and _bg_video.stream != null:
			_bg_video.play()

	_anim_time += delta
	_menu_frames_shown += 1
	_switch_anim = minf(1.0, _switch_anim + delta * 4.2)
	_cam_dist = lerpf(_cam_dist, _cam_dist_target, 1.0 - exp(-10.0 * delta))

	if _stage_cam != null:
		_stage_cam.position = CAM_DIR_UNIT * _cam_dist
		_stage_cam.look_at(Vector3(0.0, -0.1, 0.0), Vector3.UP)

	if _model_stage != null:
		if not _is_dragging_model:
			_model_stage.rotation.y += _drag_vel_y * delta
			_drag_vel_y = lerpf(_drag_vel_y, 0.0, 1.0 - exp(-5.0 * delta))
			_auto_spin_cooldown = maxf(0.0, _auto_spin_cooldown - delta)
			if _auto_spin_cooldown <= 0.0:
				_model_stage.rotation.y += delta * 0.42
			_model_stage.rotation.x = lerpf(_model_stage.rotation.x, _stage_pitch, 1.0 - exp(-10.0 * delta))
		_model_stage.position.y = 0.35 + sin(_anim_time * 1.45) * 0.18

	if current_unit_index >= 0 and current_unit_index < _showcase_units.size():
		if _pending_unit_build:
			if _showcase_units[current_unit_index] != null:
				_showcase_units[current_unit_index].visible = true
				_pending_unit_build = false
				if _loading_overlay_lbl != null:
					_loading_overlay_lbl.visible = false
			else:
				if _pending_load_delay > 0.0:
					_pending_load_delay -= delta
				else:
					var cur_path: String = _get_unit_model_path(current_unit_index)
					JetVisual.request_model_async(cur_path)
					var loaded_ps: PackedScene = JetVisual.poll_model_async(cur_path)
					if loaded_ps != null or JetVisual.is_model_ready(cur_path):
						_ensure_showcase_unit(current_unit_index)
						if _showcase_units[current_unit_index] != null:
							_showcase_units[current_unit_index].visible = true
						_switch_anim = 0.0
						_pending_unit_build = false
						if _loading_overlay_lbl != null:
							_loading_overlay_lbl.visible = false
					elif JetVisual.is_model_failed(cur_path):
						_pending_unit_build = false
						if _loading_overlay_lbl != null:
							_loading_overlay_lbl.visible = false
						if _status_lbl != null:
							_status_lbl.text = "Error al cargar el modelo 3D."
					elif _loading_overlay_lbl != null:
						var pct: int = roundi(JetVisual.get_model_load_progress(cur_path) * 100.0)
						_loading_overlay_lbl.text = "CARGANDO MODELO 3D... %d%%" % pct
		elif _menu_frames_shown >= 4:
			_bg_cooldown = maxf(0.0, _bg_cooldown - delta)
			if _bg_cooldown <= 0.0:
				if _bg_active_idx >= 0:
					if _showcase_units[_bg_active_idx] != null:
						_bg_active_idx = -1
					else:
						var bg_path: String = _get_unit_model_path(_bg_active_idx)
						var bg_ps: PackedScene = JetVisual.poll_model_async(bg_path)
						if bg_ps != null or JetVisual.is_model_ready(bg_path):
							_ensure_showcase_unit(_bg_active_idx)
							_bg_active_idx = -1
							_bg_cooldown = 0.08
				elif not _bg_preload_queue.is_empty():
					while not _bg_preload_queue.is_empty():
						var next_idx: int = int(_bg_preload_queue.pop_front())
						if next_idx >= 0 and next_idx < _showcase_units.size() and _showcase_units[next_idx] == null:
							var next_path: String = _get_unit_model_path(next_idx)
							if JetVisual.is_model_ready(next_path):
								_ensure_showcase_unit(next_idx)
								_bg_cooldown = 0.08
							else:
								JetVisual.request_model_async(next_path)
								_bg_active_idx = next_idx
							break
		_thruster_anim_time += delta
		for bi in range(mini(_stat_bars.size(), _stat_targets.size())):
			_stat_bars[bi].value = lerpf(_stat_bars[bi].value, _stat_targets[bi] * 100.0, 1.0 - exp(-12.0 * delta))
		var active_wrap: Node3D = _showcase_units[current_unit_index]
		if active_wrap != null:
			var target_sc: float = float(_showcase_meta[current_unit_index]["scale"])
			var ease_sc: float = lerpf(target_sc * 0.88, target_sc, _switch_anim)
			active_wrap.scale = Vector3.ONE * ease_sc
			for ch in active_wrap.get_children():
				if ch is JetVisual:
					var jv := ch as JetVisual
					jv.update_effects(delta, 0.45, false, 0.1)
					if "_left_trail" in jv and jv._left_trail != null:
						jv._left_trail.visible = false
					if "_right_trail" in jv and jv._right_trail != null:
						jv._right_trail.visible = false
			for i in range(_showcase_thruster_plumes.size()):
				var tp: Dictionary = _showcase_thruster_plumes[i]
				if tp["wrapper"] != active_wrap:
					continue
				var flk: float = 0.88 + 0.12 * sin(_thruster_anim_time * 48.0 + float(i) * 1.4)
				var r_sc: float = 1.0 + 0.07 * sin(_thruster_anim_time * 36.0 + float(i))
				var plen: float = float(tp["plen"])
				var outer_mi: MeshInstance3D = tp["outer"]
				var inner_mi: MeshInstance3D = tp["inner"]
				var ring_mi: MeshInstance3D = tp["ring"]
				outer_mi.scale = Vector3(r_sc, flk, r_sc)
				outer_mi.position.z = plen * 0.5 * flk
				inner_mi.scale = Vector3(r_sc, flk, r_sc)
				inner_mi.position.z = plen * 0.29 * flk
				ring_mi.scale = Vector3.ONE * (r_sc * (1.0 + 0.12 * sin(_thruster_anim_time * 30.0)))
