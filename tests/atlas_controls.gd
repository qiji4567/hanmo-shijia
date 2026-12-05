extends SceneTree

const Pref = preload("res://atlas/map_preferences.gd")
const Settings = preload("res://atlas/settings_panel.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var path := "user://test-atlas-controls-%d.cfg" % OS.get_process_id()
	Pref.initialize(path)
	var settings := Settings.new()
	root.add_child(settings)
	settings.prompt_key("forward")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_I
	event.pressed = true
	settings._input(event)
	assert(Pref.keys.forward == KEY_I and settings.awaiting == "")
	assert(not Pref.bind_key("back", KEY_I) and not Pref.bind_key("left", KEY_ESCAPE))
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	assert(Pref.movement() == Vector2.UP)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	assert(Pref.movement() == Vector2.ZERO)
	Pref.font_size = 20
	Pref.response = .5
	assert(Pref.save(path) == OK)
	Pref.keys = Pref.DEFAULT_KEYS.duplicate()
	Pref.font_size = 16
	Pref.response = 1.
	Pref.initialized = false
	Pref.initialize(path)
	assert(Pref.keys.forward == KEY_I and Pref.font_size == 20 and Pref.response == .5)
	DirAccess.remove_absolute(path)
	print("PASS rebind physical walking keys, reject conflicts, persist font size and camera response")
	quit()
