extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")
var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr(message)

func key_event(code: Key, pressed: bool, echo: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	return event

func tap_escape() -> void:
	root.push_input(key_event(KEY_ESCAPE, true), true)
	root.push_input(key_event(KEY_ESCAPE, false), true)

func hold_walk(held: bool) -> void:
	# District walking polls the Input singleton during physics updates.
	Input.parse_input_event(key_event(KEY_W, held))
	Input.flush_buffered_events()

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	await process_frame
	var map_hour: float = atlas.calendar
	await process_frame
	check(atlas.calendar > map_hour, "The national map should advance time before pausing")

	root.push_input(key_event(KEY_ESCAPE, true), true)
	check(paused and atlas.pause_overlay.visible, "Escape should show the pause overlay on the national map")
	root.push_input(key_event(KEY_ESCAPE, true, true), true)
	root.push_input(key_event(KEY_ESCAPE, false), true)
	map_hour = atlas.calendar
	var map_atmosphere: float = atlas.atmosphere_time
	await create_timer(.15).timeout
	check(paused and atlas.calendar == map_hour and atlas.atmosphere_time == map_atmosphere,
		"Held Escape must not resume the frozen map clock")
	tap_escape()
	check(not paused and not atlas.pause_overlay.visible, "A new Escape press should resume the map and hide the overlay")
	await create_timer(.15).timeout
	check(atlas.calendar > map_hour and atlas.atmosphere_time > map_atmosphere, "The map clock should resume advancing")

	atlas.jump(1)
	atlas.visit_selected()
	var town = atlas.district
	town.city_book.open_book()
	tap_escape()
	check(not town.city_book.visible and not paused and atlas.district == town,
		"Escape should close the city register before offering to pause the game")
	town.heading = 0.
	town.start_walk(Vector3(0., 0., 54.))
	await physics_frame
	await physics_frame
	var starting_point: Vector3 = town.walker.position
	hold_walk(true)
	await create_timer(.15, true, true).timeout
	check(town.walker.position.z < starting_point.z, "Holding W should move the walker along the clear south gate path")

	tap_escape()
	var paused_position: Vector3 = town.walker.position
	var paused_hour: float = atlas.calendar
	var paused_elapsed: float = town.elapsed
	await create_timer(.15, true, true).timeout
	check(paused and atlas.pause_overlay.visible and atlas.district == town, "Escape should pause in the current district")
	check(town.walker.position == paused_position and atlas.calendar == paused_hour and town.elapsed == paused_elapsed,
		"Walking input, the world clock and the district clock must stay frozen while paused")
	tap_escape()
	await create_timer(.15, true, true).timeout
	hold_walk(false)
	check(not paused and not atlas.pause_overlay.visible and town.walker.position.z < paused_position.z,
		"The walker should move again after resuming without leaving the district")
	check(atlas.calendar > paused_hour and town.elapsed > paused_elapsed, "Both clocks should resume inside the district")

	atlas.toggle_clock()
	tap_escape()
	tap_escape()
	check(not paused and not atlas.automatic, "Resuming overall gameplay must preserve disabled automatic simulation")
	if not failed:
		print("PASS Escape pause and resume, held Escape, world and district clocks, walker movement and modal priority")
	quit(int(failed))
