extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	assert(change_scene_to_file("res://luoyang/market.tscn") == OK)
	await scene_changed
	assert(current_scene.town == "洛阳")
	var cities = preload("res://atlas/settlement_catalog.gd").CITIES
	for pair in [[KEY_LEFT, cities[-1][0]], [KEY_RIGHT, "洛阳"], [KEY_RIGHT, "长安"]]:
		var key := InputEventKey.new()
		key.keycode = pair[0]
		key.pressed = true
		root.push_input(key)
		await scene_changed
		assert(current_scene.town == pair[1])
		assert(current_scene.cam.current)
	print("PASS standalone travel across first and last settlements")
	quit()
