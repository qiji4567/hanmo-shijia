extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.jump(1)
	atlas.visit_selected()
	var city=atlas.district
	assert(city.town_name=="洛阳")
	city.select_view(1)
	var clock_before=atlas.climate.hours
	for i in range(2):
		city.open_east_market()
		await process_frame
		assert(paused and not city.controls.visible)
		var sample=root.find_child("Luoyang",true,false)
		assert(sample and sample.cam.current and sample.walkers.size()==10)
		await process_frame
		if i==0 and OS.has_environment("HANMO_TEST_SCREEN"):
			for n in 16: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("HANMO_TEST_SCREEN"))
		var event:=InputEventKey.new()
		event.pressed=true
		event.keycode=KEY_ESCAPE
		root.push_input(event)
		await process_frame
		await process_frame
		assert(not paused and city.visible and city.controls.visible)
		assert(city.selection==1 and atlas.district==city and atlas.climate.hours==clock_before)
	print("PASS luoyang preview enter and resume")
	quit()
