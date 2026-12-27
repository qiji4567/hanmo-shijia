extends SceneTree
## Godot --fixed-fps 24 --script tools/ecology_world.gd
## Normal campaign, no save writes. Pause the clock for photographs.
var atlas
var out := OS.get_environment("HANMO_OUT")

func _initialize(): call_deferred("run")

func snap(label:String,frames:=4):
	for i in frames: await process_frame
	await RenderingServer.frame_post_draw
	var file := out.path_join(label+".png")
	var result := root.get_texture().get_image().save_png(file)
	assert(result==OK)
	print("Captured ",label)

func run():
	if out.is_empty(): out="res://docs/世界生态实录/04-山河"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	if OS.get_environment("HANMO_ONLY")!="fish":
		if OS.get_environment("HANMO_ONLY")!="den": await country_deer()
		await litter()
	await lake()
	atlas.queue_free()
	await process_frame
	quit()

func country_deer():
	atlas.focus=atlas.relief.lonlat(115.25,35.38)
	atlas.open_country(.003)
	var c=atlas.country
	var deer := {}
	for k in 28:
		atlas.present_country(0.)
		for tile in c.tiles.values():
			if not tile[1].herd.is_empty():
				deer = tile[1].herd[0]
				break
		if not deer.is_empty(): break
	assert(not deer.is_empty())
	var p:Vector3 = deer.body.global_position
	print("Country deer ",deer.id," ",p)
	c.look_at_site(Vector2(p.x,p.z),4.1,deer.body.rotation.y+.45,.15)
	c.watch_wildlife()
	c.heading = deer.body.rotation.y+.45
	c.view_radius = c.radius
	atlas.present_country(.1)
	await snap("郊野观察")
	assert(deer.has("rig") and deer.rig.visible)
	c.controls.hide()
	await snap("原野")
	atlas.close_country()
	await process_frame

func litter():
	atlas.visit(0)
	var d = atlas.district
	d.fill_animal_menu()
	d.follow_animal(0)
	await snap("跟看鸟兽")
	d.stop_following()
	atlas.open_nature()
	var panel=atlas.nature_panel
	panel.tabs.current_tab = panel.tabs.get_tab_count()-1
	for month in 2:
		panel.herd_ledger.month_button.pressed.emit()
		while atlas.herd_wait_hour>=0: atlas.tick_herd_wait()
		await process_frame
	panel.herd_ledger.refresh()
	print(panel.herd_ledger.summary.text)
	await snap("种群记录")
	atlas.close_nature()
	d.fill_animal_menu()
	var menu:PopupMenu = d.animal_menu.get_popup()
	for i in menu.item_count:
		if menu.get_item_text(i).begins_with("幼狼"):
			d.follow_animal(i)
			d.radius=3.1
			d.heading=PI-.39
			d.refresh_camera()
			d.controls.hide()
			await snap("春日幼狼",10)
			break
	d.leave()
	await process_frame

func lake():
	atlas.focus=Vector3(-7.6,atlas.relief.elevation(-7.6,-6.9),-6.9)
	atlas.open_country(.002)
	var c=atlas.country
	var fish := {}
	for k in 27:
		atlas.present_country(0.)
		for tile in c.tiles.values():
			if not tile[1].fish.is_empty():
				fish=tile[1].fish[0]
				break
		if not fish.is_empty(): break
	if fish.is_empty():
		print("No school near station")
		atlas.close_country()
		return
	var p:Vector3=fish.ring.global_position
	var aim := p+Vector3(fish.dir.x,0.,fish.dir.y)*.45
	var yaw:float = -fish.dir.angle()+.28
	c.look_at_site(Vector2(aim.x,aim.z),.99,yaw,.23)
	c.observed = weakref(fish.ring)
	c.subject_height=.07
	c.view_radius=c.radius
	c.camera.fov=37.
	c.controls.hide()
	var now:float=atlas.atmosphere_time+10.
	# Wait for a feeding window, then the next breach in this school's cycle.
	atlas.advance_time(fposmod(6.4-now-fish.clock_offset,24.))
	now=atlas.atmosphere_time+10.
	var period := 28. if atlas.season==3 else 14.
	var beat:=fposmod(fposmod(now,168.)*20.+float(fish.phase),period)
	atlas.advance_time(fposmod(.5-beat,period)/20.)
	atlas.present_country(0.)
	print("Lake ",fish.id," ",fish.activity," ",fish.body.global_position," ",aim)
	await snap("湖面")
	atlas.advance_time(.4/20.)
	atlas.present_country(0.)
	await snap("入水")
	atlas.close_country()
