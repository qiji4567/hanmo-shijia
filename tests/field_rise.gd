extends SceneTree
func _initialize():call_deferred("run")
func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.advance_time(2.9)
	var sickle=OS.has_environment("SICKLE")
	if sickle:
		var name="桑田乡"
		for i in atlas.farms.plot_count(name):
			var plot=atlas.farms.ledgers[name].plots[i]
			if atlas.farms.scheduled_plot(name,i,0,13.1):
				plot.stage="ripe"
				plot.ripe=120
	atlas.visit(25)
	var d=atlas.district
	d.select_view(1)
	d.street()
	var f=d.households
	var workers=f.street_evening.routines.filter(func(r): return r.eating and r.has("worker_id"))
	assert(not workers.is_empty())
	var r=workers[0]
	if OS.has_environment("SWAP_PLOTS"):
		for farmer in workers:
			if atlas.farms.worker_plot(d.town_name,farmer.worker_id,13.15)!=farmer.assigned_plot:
				r=farmer
				break
	var actor=r.row[0]
	var id=r.worker_id
	var original=r.assigned_plot
	var start=r.position
	d.camera.position=actor.position+Vector3(-2,1.6,-1.48)
	d.camera.look_at(actor.global_position+Vector3.UP*.8)
	for i in 24:f.animate(i/24.,12.95)
	assert(r.visual.active and r.lunch_case.visible)
	var tool=actor.get_meta("field_tool")
	assert(tool.is_visible_in_tree() and r.has("planted"))
	var rest_pose=tool.global_transform
	assert(tool.get_node("Sickle").visible==sickle)
	var toe=Vector3(-.101,0.,-.373) if sickle else Vector3(0.,-.182,-.903)
	var blade=tool.to_global(toe)
	assert(absf(blade.y-f.field_height(blade.x,blade.z)+(.01 if sickle else .022))<.001)
	var grabbed:=0
	var offset:=0.
	var last_tip=blade
	var tip_jump:=0.
	var dest=f.to_global(r.dish_spot)
	atlas.advance_time(.25)
	d.farmsteads.refresh(d,atlas.atmosphere_time+10.,atlas.season)
	var assigned=r.assigned_plot
	if OS.has_environment("SWAP_PLOTS"):assert(assigned!=original)
	var prev=r.meal.global_position
	var worst:=0.
	var grip:=0.
	var rest:=0
	var waiting:=0
	var pivoting:=0
	var worst_turn:=0.
	var last_yaw=actor.rotation.y
	var contact:=0
	for i in 126:
		f.animate(1.+i/24.,13.16)
		assert(r.worker_id==id and r.row[0]==actor and r.assigned_plot==assigned)
		var b=r.visual.model
		if r.has("finish_time"):
			assert(not r.walking and r.position.distance_to(start)<.001)
			waiting+=1
			if r.pivot!=0.:
				pivoting+=1
				worst_turn=maxf(worst_turn,absf(wrapf(actor.rotation.y-last_yaw,-PI,PI)))
			last_yaw=actor.rotation.y
			assert(tool.is_visible_in_tree() and b.haft_active)
			assert(tool.get_node("Sickle").visible==sickle)
			var shaft=b.sleeves[0].materials[0].get_shader_parameter("haft_end")
			assert(b.to_global(shaft).distance_to(tool.to_global(Vector3.FORWARD*(.322 if sickle else .93)))<.001)
			if r.finish_time<=(3.078 if sickle else 3.23):assert(tool.global_transform.is_equal_approx(rest_pose))
			if r.finish_time>=(3.041 if sickle else 3.18):
				grabbed+=1
				offset=maxf(offset,tool.to_global(Vector3.ZERO if sickle else Vector3(0,0,-.2)).distance_to(b.sickle_grip() if sickle else b.palm(0)))
			if r.porch_time>=10.17 and r.porch_time<10.33:
				contact+=1
				grip=maxf(grip,((b.palm(0)+b.palm(1))*.5).distance_to(dest-Vector3.UP*.031))
		var edge=tool.to_global(toe)
		if r.has("finish_time") or r.position.distance_to(start)<.3:tip_jump=maxf(tip_jump,edge.distance_to(last_tip))
		last_tip=edge
		if r.get("left_bowl",false):
			rest+=1
			assert(r.lunch_case.cup.is_visible_in_tree() and not r.meal.visible)
			assert(r.lunch_case.cup.global_position.distance_to(dest)<.001)
		if r.position.distance_to(start)>.001:
			assert(b.kneel<.001)
			assert(absf(actor.position.y-f.field_height(actor.position.x,actor.position.z))<.0001)
			if r.position.distance_to(start)<.48:
				assert(absf(actor.position.y-d.land.height_at(actor.position.x,actor.position.z)-.11)<.0002)
		var displayed=r.lunch_case.cup if r.get("left_bowl",false) else r.meal
		worst=maxf(worst,displayed.global_position.distance_to(prev))
		prev=displayed.global_position
	print("Lunch ",id," plots ",original," to ",assigned," pause ",waiting," rest ",rest," contact ",contact," grip ",grip," max step ",worst," walked ",r.position.distance_to(start))
	print("grasp ",grabbed," drift ",offset," jump ",tip_jump)
	assert(grabbed>10 and offset<.025 and tip_jump<.23)
	assert(rest>60 and waiting>=86 and contact>=3 and worst<.08 and grip<.032 and r.position.distance_to(start)>.66)
	assert(r.stage in ["duty","outward"] and actor.get_meta("field_tool").visible)
	d.camera.position=dest+Vector3(.5,.7,1.)
	for frame in 120:
		f.animate(6.5+frame*.25,13.55)
		assert(r.lunch_case.cup.is_visible_in_tree() and not r.meal.visible)
		assert(r.lunch_case.cup.global_position.distance_to(dest)<.001)
	if OS.has_environment("SWAP_PLOTS"):
		print("Pivot frames ",pivoting," max yaw step ",worst_turn)
		assert(not r.visual.active and pivoting>=12 and worst_turn<.22)
	f.animate(37.,17.1)
	assert(not r.meal.visible and not r.lunch_case.visible)
	print("PASS meal release, rise in place, afternoon plot and evening reset")
	quit()
