extends SceneTree
func _initialize():run.call_deferred()

func run():
	var game=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(game)
	game.automatic=false
	game.advance_time(1.73)
	game.visit(0)
	var d=game.district
	d.street()
	await process_frame
	d.observe_resident(14)
	var initial=d.camera.fov
	var key=InputEventKey.new()
	key.pressed=true
	key.physical_keycode=KEY_T
	for level in [1,2,3,0,1,2]:
		d._unhandled_input(key)
		d.refresh_camera()
		var resident=d.townsfolk.states[14]
		var height=d.camera.position.y-resident.position.y
		print("T ",d.RESIDENT_FOCUS[level]," height ",height," fov ",d.camera.fov," radius ",d.radius)
		assert(d.watch_focus==level and d.watched==14 and not d.on_foot and d.camera.current)
		assert("切换全身" in d.instructions.text)
		if level==0:
			assert(d.camera.fov==initial)
		else:
			assert(d.camera.fov==36.)
			if level==2:assert(height>.23 and height<.5)
			var r=d.radius
			d.zoom(true)
			assert(d.radius<r and not d.walking_pending and d.watched==14 and not d.on_foot)
		await process_frame
	d.street()
	assert(d.on_foot and d.watched==-1 and d.camera.fov==initial)
	var old=d.third_person
	d._unhandled_input(key)
	assert(d.third_person!=old and d.watch_focus==0)
	d.leave()
	await process_frame
	assert(game.district==null)
	game.free()
	print("PASS follow camera cycle via T, hands, toe, face, zoom, lens release, third person")
	quit()
