extends SceneTree
## Controlled rendering benchmark. Use --disable-render-loop. Freeze
## simulation and camera, retain the same viewport, lighting and wind.
var atlas
var out:=OS.get_environment("HANMO_OUT")
var guards:=[]
var herbs:=[]
var blooms:=[]
var label:=""

func _initialize():run.call_deferred()

func render_pass(key:String,group:Array):
	for node in group:node.visible=false
	var times:=PackedFloat64Array()
	var intervals:=PackedFloat64Array()
	for i in 35:
		var before:=Time.get_ticks_usec()
		RenderingServer.force_draw(false,1./30.)
		if i>=5:times.append((Time.get_ticks_usec()-before)*.001)
		await process_frame
		if i>=5:intervals.append((Time.get_ticks_usec()-before)*.001)
	times.sort()
	intervals.sort()
	var calls:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var count:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	print(label," ",key," submit %.2f ms interval %.2f ms p95 %.2f ms "%[times[15],intervals[15],intervals[28]],calls," draws ",count," primitives")
	if key in ["all","two_splits"] and not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
		assert(root.get_texture().get_image().save_png(out.path_join(label+("_2" if key=="two_splits" else "")+".png"))==OK)
	for node in group:node.visible=true

func run():
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.visit(0)
	var d=atlas.district
	d.fill_animal_menu()
	d.follow_animal(0)
	for i in 18:atlas._process(1./24.)
	var n=d.nature
	for group in [n.wildlife.animals,n.wildlife.wolves,n.wildlife.pups]:
		for member in group:
			if member.has("rig") and member.rig.guard.visible:guards.append(member.rig.guard)
	for plant in n.find_children("*","MultiMeshInstance3D",true,false):
		if plant.material_override!=n.meadow or not plant.is_visible_in_tree():continue
		herbs.append(plant)
		if n.blossoms.is_ancestor_of(plant):blooms.append(plant)
	print(root.size," ",RenderingServer.get_video_adapter_name()," guards ",guards.size()," herbs ",herbs.size()," blooms ",blooms.size())
	if OS.has_environment("HANMO_FOREST_GEOMETRY"):
		d.select_view(7)
		for i in 24:atlas._process(1./24.)
		label="林缘几何"
		var batches:=[]
		var shell:=[]
		for node in d.get_children():
			if node is MultiMeshInstance3D:
				batches.append(node)
				if node.has_meta("city_shell"):shell.append(node)
		print("batches ",batches.size()," shell ",shell.size()," shadow distance ",d.lamp.directional_shadow_max_distance)
		await render_pass("all",[])
		await render_pass("no_city_shell",shell)
		await render_pass("no_direct_batches",batches)
		await render_pass("no_land",[d.land])
		await render_pass("no_nature_land",[n,d.land])
		var mode=d.lamp.directional_shadow_mode
		d.lamp.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		await render_pass("two_splits",[])
		d.lamp.directional_shadow_mode=mode
		await render_pass("repeat",[])
		atlas.queue_free()
		await process_frame
		quit()
		return
	if OS.get_environment("HANMO_FOREST_LAYERS")=="1":
		d.select_view(7)
		for i in 24:atlas._process(1./24.)
		label="林缘"
		var foliage:=[]
		var wood:=[]
		for plant in n.find_children("*","MultiMeshInstance3D",true,false):
			if plant.material_override in [n.canopy,n.needles,n.evergreen_leaf,n.willow_leaf]:
				foliage.append(plant)
			elif plant.material_override in [n.bark,n.willow_bark]:
				wood.append(plant)
		await render_pass("all",[])
		d.lamp.shadow_enabled=false
		await render_pass("no_shadows",[])
		d.lamp.shadow_enabled=true
		await render_pass("no_herbs",herbs)
		await render_pass("no_leaves",foliage)
		await render_pass("no_wood",wood)
		await render_pass("no_wildlife",[n.wildlife])
		await render_pass("no_nature",[n])
		await render_pass("repeat",[])
		atlas.queue_free()
		await process_frame
		quit()
		return
	if OS.get_environment("HANMO_MEADOW_LAYERS")=="1":
		d.select_view(8)
		for i in 24:atlas._process(1./24.)
		label="草甸分层"
		var birds:=[]
		for bird:Dictionary in n.wildlife.birds:birds.append(bird.body)
		await render_pass("all",[])
		await render_pass("no_waders",birds)
		await render_pass("no_wildlife",[n.wildlife])
		await render_pass("no_herbs",herbs)
		await render_pass("no_nature",[n])
		await render_pass("repeat",[])
		atlas.queue_free()
		await process_frame
		quit()
		return
	label="门外鹿"
	await render_pass("all",[])
	await render_pass("no_guard",guards)
	await render_pass("repeat",[])
	await render_pass("no_bloom",blooms)
	await render_pass("no_herbs",herbs)
	await render_pass("last",[])
	d.select_view(8)
	for i in 24:atlas._process(1./24.)
	label="草甸"
	await render_pass("all",[])
	await render_pass("no_bloom",blooms)
	await render_pass("repeat",[])
	quit()
