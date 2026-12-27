extends SceneTree
## Observe a naturally orphaned fawn in the campaign population register.
func _initialize():run.call_deferred()
func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://after_loss"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	var west:=OS.has_environment("HANMO_WESTERN")
	var place:="武威" if west else "竹里村"
	var day:=94 if west else 220
	if OS.has_environment("HANMO_ALL_HOURS"):
		atlas.advance_time(24.*day)
	else:
		# Reconstruct the herd from day zero on first visit, without
		# simulating every farm shipment for the preceding months.
		atlas.atmosphere_time=24.*day
		atlas.calendar=10.+24.*day
		atlas.season=floori(day/90.)
		atlas.apply_season()
	var id:=21 if west else 18
	var pop:Dictionary=atlas.local_herd(place)
	var record:Dictionary=pop.animals[id]
	var parent:Dictionary=pop.animals[record.mother]
	print("On day ",pop.day," in ",place," ",record," parent ",parent)
	if parent.alive or not record.alive:
		quit(1)
		return
	atlas.visit(atlas.scenario.cities.find_custom(func(c):return c[0]==place))
	var d=atlas.district
	d.select_view(7)
	d.set_clean_view(true)
	var w=d.nature.wildlife
	var calf:Dictionary=w.animals[id]
	var start:Vector3=calf.body.global_position
	var cam:Camera3D=d.camera
	var focus:=start+Vector3.UP*.82
	var dusk:=OS.has_environment("HANMO_LOSS_DUSK")
	var headless:=DisplayServer.get_name()=="headless"
	if dusk:
		for f in 144:atlas._process(1./24.)
		print("Before dusk companion ",calf.escort," fullness ",w.pack_fullness," day ",pop.day," last hunt ",pop.range_state.last_hunt)
		if OS.has_environment("HANMO_ALL_HOURS"):
			d.dusk_button.pressed.emit()
			atlas.automatic=true
		else:
			# Same calendar day, local dusk. Refresh daylight without
			# advancing the freight and settlement clocks across 220 days.
			var hours:float=17.75-w.hour
			atlas.atmosphere_time+=hours
			atlas.calendar+=hours
			atlas._process(0.)
		focus=calf.body.global_position+Vector3.UP*.76
	for f in 192:
		atlas._process(1./24.)
		var eye:Vector3=calf.body.global_position
		var partner:int=calf.get("escort",-1)
		var offset:=Vector3.ZERO
		if partner>=0:offset=w.animals[partner].body.global_position-eye
		var move:=smoothstep(12.,96.,f)
		focus=focus.lerp(eye+Vector3.UP*.72+offset.limit_length(3.)*.31*move,.24)
		var arm:=Vector3(-4.51,1.04,2.13)
		if dusk:
			arm=Vector3(1.5,2.78,6.63)
			if f%12==0:
				print("Prey ",w.animals.find(w.quarry)," caught ",w.animals.find(w.carcass)," cover ",w.family_screen(w.wolves[0].body.position,calf)," adult offset ",offset," wolf ",w.wolves[0].body.position)
		cam.global_position=focus+arm
		cam.look_at(focus)
		cam.fov=41.
		if f%12==0:
			print(f," ",calf.activity," companion ",partner," separation ",offset.length()," pos ",eye," time ",w.hour)
			if headless:continue
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		if not headless:await process_frame
	print(w.history.entries.get("鹿/%d"%id,[]))
	atlas.queue_free()
	await process_frame
	quit()
