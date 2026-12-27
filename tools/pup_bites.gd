extends SceneTree
## Frame the ground-level exchange after the adult has released its grip.
const Archive=preload("res://atlas/atlas_save.gd")
var out:=OS.get_environment("HANMO_OUT")
func _initialize():run.call_deferred()
func run():
	if out.is_empty():out="user://pup_bites"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	var slot:=OS.get_environment("HANMO_DEN_SLOT")
	if slot.is_empty():
		atlas.advance_time(24.*60.)
		atlas.visit(atlas.scenario.cities.find_custom(func(c):return c[0]=="邺"))
	elif not Archive.new(slot).load_atlas(atlas):
		quit(1)
		return
	var village:=OS.get_environment("HANMO_DEN_VILLAGE")=="1"
	if village and atlas.district.town_name!="竹里村":
		# A process tick can precede the first draw when the archive is
		# restored during scene startup. Finish drawing the old viewport
		# before releasing its textures on the compatibility renderer.
		await RenderingServer.frame_post_draw
		await process_frame
		atlas.leave_district()
		await process_frame
		atlas.visit(atlas.scenario.cities.find_custom(func(c):return c[0]=="竹里村"))
	var d=atlas.district
	d.set_clean_view(true)
	var w=d.nature.wildlife
	print(d.town_name," pups ",w.pups.size()," day ",w.population.day," delivers ",w.delivering())
	assert(w.population.day==60 and w.pups.size()==(4 if village else 2))
	var cam=d.camera
	var center:Vector3=w.to_global(w.DEN_TABLE)
	for f in (74 if village else 44):atlas._process(1./24.)
	var departure:=village and OS.get_environment("HANMO_DEN_EXIT")=="1"
	var paws:=departure and OS.get_environment("HANMO_DEN_PAWS")=="1"
	if departure:
		for f in 78:atlas._process(1./24.)
	for f in 168:
		atlas._process(1./24.)
		var wide:=smoothstep(103.,162.,f)
		var turn:=.04-.17*smoothstep(6.,127.,f)
		var focus:=center+Vector3.UP*(.149+.18*wide)
		cam.global_position=focus+Vector3(.39+.84*wide,.36+.51*wide,.67+.38*wide).rotated(Vector3.UP,turn)
		if village:
			focus=center+Vector3.UP*.165
			cam.global_position=focus+Vector3(.0,1.42+.91*wide,.88+.35*wide).rotated(Vector3.UP,2.61+.58*smoothstep(4.,145.,f))
		if departure:
			wide=smoothstep(32.,99.,f)
			focus=center+Vector3.UP*.165+Vector3(.43,0.,-.47)*wide
			cam.global_position=focus+Vector3(.0,1.65+3.24*wide,.90+.72*wide).rotated(Vector3.UP,2.92+.28*smoothstep(4.,145.,f))
		if paws:
			var stride:=smoothstep(55.,75.,f)
			focus=center+Vector3(-.27-.16*stride,.115+.13*wide,-.40-.20*stride)
			cam.global_position=focus+Vector3(-.88-1.2*wide,.17+.62*wide,.09-.45*wide)
		cam.look_at(focus)
		cam.fov=34.+8.*wide
		await RenderingServer.frame_post_draw
		if f%8==0 or (departure and f>=53 and f<=73):
			assert(root.get_texture().get_image().save_png(out.path_join(str(f)+".png"))==OK)
			if paws:
				var pup=w.pups[1]
				var marks=d.nature.tracks
				var feet:=[]
				for leg in 4:
					var joint:Transform3D=pup.rig.get_bone_global_pose(pup.rig.LEGS+leg*4+3)
					var point:Vector3=pup.body.transform*(joint*pup.rig.sole_center())
					var pixel:=Vector2i((Vector2(point.x,point.z)-marks.area.position)*marks.PIXELS)
					feet.append([snappedf(point.y,.001),snappedf(marks.image.get_pixelv(pixel).r,.001)])
				print("sole height, field pressure ",feet)
			print(f," ",w.pups.map(func(p):return p.activity)," food ",w.morsel.scale.x," remaining ",w.sharing)
		await process_frame
	atlas.queue_free()
	await process_frame
	quit()
