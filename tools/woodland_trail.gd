extends SceneTree
## Reproducible sight-line test in the running Luoyang district. At the
## onset of the ordinary dusk hunt, align its three actors with the gate
## tree once. No new animals, extra trees, or overrides after that point.
func _initialize():run.call_deferred()
func run():
	var out:=OS.get_environment("HANMO_OUT")
	if out.is_empty():out="user://woodland_trail"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	atlas.set_process(false)
	atlas.automatic=true
	var d=atlas.district
	d.select_view(7)
	d.set_clean_view(true)
	d.dusk_button.pressed.emit()
	var w=d.nature.wildlife
	for step in 190:
		atlas._process(1./24.)
		if not w.quarry.is_empty():break
	assert(not w.quarry.is_empty())
	var deer:Dictionary=w.quarry
	var centre:=Vector3(-32.,0.,88.)
	for tree:Vector3 in w.trunks.around(centre):
		if tree.x==centre.x and tree.z==centre.z:print("tree ",tree)
	var control:=OS.has_environment("HANMO_NATURAL_TRAIL")
	print("prey ",w.animals.find(deer)," ",deer.stage," hour ",w.hour," natural ",control)
	if not control:
		var i:=0
		for a in [deer,w.wolves[0],w.wolves[1]]:
			a.body.position=centre+[Vector3(5.,0.,0.),Vector3(-5.,0.,-.23),Vector3(-6.9,0.,.22)][i]
			a.body.rotation=Vector3.ZERO
			i+=1
		w.begin_pursuit()
	var cam:Camera3D=d.camera
	var peak:=0.
	var lost:=0
	var reacquired:=-1
	var hunt:=true
	for f in 144:
		atlas._process(lerpf(.38,1.,smoothstep(46.,112.,f))/24.)
		if w.quarry.is_empty():hunt=false
		if hunt and w.hidden_for>0.:
			peak=maxf(peak,w.hidden_for)
			lost+=1
		elif hunt and lost>0 and reacquired<0:reacquired=f
		var leader:Vector3=w.wolves[w.lead_wolf].body.global_position
		var other:Vector3=w.wolves[1-w.lead_wolf].body.global_position
		var prey:Vector3=deer.body.global_position
		var group:=leader.lerp(other,.45)
		var close:=smoothstep(36.,87.,f)*(1.-smoothstep(98.,137.,f))
		var aim:=group.lerp(prey,.50*(1.-close))+Vector3.UP*.72
		var radius:=4.1+.91*group.distance_to(prey)*(1.-close)
		var offset:=Vector3(-.12,.32,.95).normalized()*radius
		cam.global_position=aim+offset
		cam.look_at(aim)
		cam.fov=43.
		if f%8==0 or f==reacquired:
			print(f," hidden ",w.hidden_for," ",w.wolves[0].activity," ",w.wolves[1].activity," ",deer.activity," gap ",leader.distance_to(prey))
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		if DisplayServer.get_name()!="headless":await process_frame
	print("loss frames ",lost," peak ",peak," regained ",reacquired," prey alive ",deer.alive)
	if not control:assert(peak>.24 and reacquired>0)
	atlas.queue_free()
	await process_frame
	quit()
