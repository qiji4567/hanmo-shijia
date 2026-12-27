extends SceneTree
## Walk towards the spring den and back away. The tracking camera is
## independent of the player's feet, so the whole litter stays in view.
const Archive=preload("res://atlas/atlas_save.gd")
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://den_watch"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	var slot:=OS.get_environment("HANMO_DEN_SLOT")
	if not slot.is_empty():
		var save:=Archive.new(slot)
		if not save.load_atlas(atlas):
			print(save.message)
			quit(1)
			return
	else:
		atlas.advance_time(24.*60.)
		atlas.visit(atlas.scenario.cities.find_custom(func(c):return c[0]=="邺"))
	var d=atlas.district
	d.set_clean_view(true)
	if not d.third_person:d.toggle_third_person()
	var w=d.nature.wildlife
	print(d.town_name," day ",w.population.day," pups ",w.pups.size())
	assert(w.population.day==60 and w.pups.size()>=2)
	var cam=d.camera
	var center:Vector3=w.WOLF_DEN
	d.start_walk(center+Vector3.FORWARD*12.)
	for f in 286:
		var gap:=12.-7.6*smoothstep(14.,76.,f)+8.6*smoothstep(98.,153.,f)
		var next:=center+Vector3.FORWARD*gap
		d.walker.velocity=(next-d.walker.position)*24.
		d.walker.velocity.y=0.
		d.heading=PI*(1.-smoothstep(86.,100.,f))
		d.walker.position=next
		d.walker.position.y=d.walk_height(d.walker.position.x,d.walker.position.z)
		atlas._process(1./24.)
		var wide:=smoothstep(24.,76.,f)*(1.-smoothstep(103.,157.,f))
		cam.global_position=center+Vector3(6.3+1.55*wide,3.18,-2.74)
		cam.look_at(center+Vector3(.25,.49,-.19-1.32*wide))
		cam.fov=33.+5.*wide
		if f%10==0:
			print(f," ",gap," ",w.wolves[1].activity," ",w.pups[0].activity," ",w.pups[1].activity," ",w.pack_fullness)
		await RenderingServer.frame_post_draw
		if f in [11,42,64,92,122,160,202,224,252,281]:
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
		await process_frame
	atlas.queue_free()
	await process_frame
	quit()
