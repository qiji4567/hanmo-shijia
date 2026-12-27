extends SceneTree
## Launch using --script tests/world_entry.gd -- --city=洛阳 --street
func _initialize():call_deferred("run")

func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	if not "--street" in OS.get_cmdline_user_args():
		atlas.visit(0)
		atlas.district.select_view(1)
		atlas.district.street()
	var d=atlas.district
	assert(d!=null and d.town_name=="洛阳" and d.on_foot and d.selection==1)
	assert(not paused and atlas.automatic)
	for i in 12:await process_frame
	var start=Time.get_ticks_usec()
	var initial=d.elapsed
	var before=atlas.atmosphere_time
	var frames=180 if DisplayServer.get_name()!="headless" else 4
	for i in frames:await process_frame
	print("Main district real time ",frames*1000000./(Time.get_ticks_usec()-start)," fps ",root.size)
	if OS.has_environment("HANMO_ENTRY_SHOT"):
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(OS.get_environment("HANMO_ENTRY_SHOT"))==OK)
	assert(d.elapsed>initial and atlas.atmosphere_time>before)
	for code in [KEY_F8,KEY_ESCAPE,KEY_F10,KEY_ESCAPE]:
		var press=InputEventKey.new()
		press.pressed=true
		press.keycode=code
		press.physical_keycode=code
		root.push_input(press)
		await process_frame
		assert(atlas.district==d and not paused)
		assert(d.controls.visible==(code==KEY_ESCAPE))
	for expected_pause in [true,false]:
		var press=InputEventKey.new()
		press.pressed=true
		press.keycode=KEY_ESCAPE
		root.push_input(press)
		await process_frame
		assert(atlas.district==d and paused==expected_pause)
	d.return_button.pressed.emit()
	await process_frame
	assert(atlas.district==null and atlas.cam.current)
	print("PASS launched main atlas street, clock, HUD toggle, pause and return")
	quit()
