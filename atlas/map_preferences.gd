extends RefCounted

const PATH := "user://atlas_controls.cfg"
const DEFAULT_KEYS := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "run": KEY_SHIFT}
static var keys := DEFAULT_KEYS.duplicate()
static var response := 1.0
static var font_size := 16
static var initialized := false
static var key_labels := {}

static func initialize(file_path := PATH) -> void:
	if initialized: return
	initialized = true
	var config := ConfigFile.new()
	if config.load(file_path) != OK: return
	key_labels.clear()
	response = clampf(float(config.get_value("view", "response", 1.0)), .5, 2.0)
	font_size = clampi(int(config.get_value("view", "font_size", 16)), 14, 20)
	var saved: Variant = config.get_value("controls", "keys", {})
	if not saved is Dictionary or not saved.has_all(DEFAULT_KEYS.keys()): return
	var used := {}
	for action in DEFAULT_KEYS:
		var value = saved[action]
		if not value is int or value <= 0 or value == KEY_ESCAPE or used.has(value): return
		used[value] = true
	for action in DEFAULT_KEYS: keys[action] = saved[action]

static func save(file_path := PATH) -> Error:
	var config := ConfigFile.new()
	config.set_value("view", "response", response)
	config.set_value("view", "font_size", font_size)
	config.set_value("controls", "keys", keys)
	return config.save(file_path)

static func bind_key(action: String, code: int) -> bool:
	if not keys.has(action) or code <= 0 or code == KEY_ESCAPE:
		return false
	for other in keys:
		if other != action and keys[other] == code: return false
	keys[action] = code
	key_labels.erase(action)
	return true

static func pressed(action: String) -> bool:
	return Input.is_physical_key_pressed(keys[action])

static func movement() -> Vector2:
	return Vector2(int(pressed("right")) - int(pressed("left")), int(pressed("back")) - int(pressed("forward")))

static func key_name(action: String) -> String:
	if not key_labels.has(action):
		var code: Key = keys[action]
		if DisplayServer.get_name() != "headless":
			code = DisplayServer.keyboard_get_keycode_from_physical(code)
		key_labels[action] = OS.get_keycode_string(code)
	return key_labels[action]

static func movement_hint() -> String:
	return "/".join([key_name("forward"), key_name("left"), key_name("back"), key_name("right")])
