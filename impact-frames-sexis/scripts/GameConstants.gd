class_name GameConstants
extends RefCounted

const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_ENEMY: int = 4
const LAYER_ENEMY_PROJ: int = 8

const ARENA_SOFT_RADIUS: float = 6800.0
const ARENA_HARD_RADIUS: float = 7500.0

static func ensure_input_map() -> void:
	_register_keys(&"boost", [KEY_W, KEY_SHIFT])
	_register_keys(&"brake", [KEY_S])
	_register_keys(&"roll_left", [KEY_A])
	_register_keys(&"roll_right", [KEY_D])
	_register_keys(&"evade", [KEY_SPACE, KEY_C])
	_register_keys(&"pitch_up", [KEY_UP])
	_register_keys(&"pitch_down", [KEY_DOWN])
	_register_keys(&"yaw_left", [KEY_LEFT])
	_register_keys(&"yaw_right", [KEY_RIGHT])
	_register_keys(&"toggle_invert", [KEY_I])
	_register_keys(&"restart", [KEY_R])
	_register_keys(&"pause", [KEY_ESCAPE])
	_register_keys(&"homing_missiles", [KEY_E])
	_register_keys(&"cycle_time_of_day", [KEY_T])

	_ensure_action(&"fire_primary")
	if InputMap.action_get_events(&"fire_primary").is_empty():
		_add_mouse(&"fire_primary", MOUSE_BUTTON_LEFT)

	_ensure_action(&"fire_mega")
	if InputMap.action_get_events(&"fire_mega").is_empty():
		_add_mouse(&"fire_mega", MOUSE_BUTTON_RIGHT)
		_add_key(&"fire_mega", KEY_Q)

static func _ensure_action(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)

static func _register_keys(action: StringName, keys: Array[Key]) -> void:
	_ensure_action(action)
	if not InputMap.action_get_events(action).is_empty():
		return
	for k in keys:
		_add_key(action, k)

static func _add_key(action: StringName, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)

static func _add_mouse(action: StringName, button: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
