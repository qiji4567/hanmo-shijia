extends SceneTree
## Capture only the original campaign district. No scene substitution.
var output:=OS.get_environment("WORLD_SHOTS")
func _initialize():call_deferred("run")

func verify_actor(body):
	assert(body.is_visible_in_tree() and body.ground_height.is_valid())
	assert(body.rig.get_bone_count()==39 and body.rig.binding.get_bind_count()==39)
	assert(body.fabric.points.size()==50 and body.sleeves.size()==2)
	assert(body.face_layers.size()>=3 and body.skin_layer!=null)

func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	var cities=atlas.scenario.cities
	var indices=range(cities.size())
	var tile_total=0
	var motifs={}
	var roofs:=0
	var styles:={}
	if OS.has_environment("WORLD_LIST"):
		indices=[]
		for n in OS.get_environment("WORLD_LIST").split(","):indices.append(int(n))
	for i in indices:
		atlas.visit(i)
		var d=atlas.district
		d.select_view(1)
		d.street()
		if i%3==0 and d.town_rank>=3:
			d.start_walk(Vector3(-3.86,0,22.41))
			d.heading=-.238
			d.elevation=.079
		elif d.town_rank<=2:
			d.start_walk(Vector3(5.92,0,8.54))
			d.heading=-.45
			d.elevation=.054
		else:
			d.start_walk(Vector3(6.01,0,6.6))
			d.heading=-1.04
			d.elevation=.087
		d.refresh_camera()
		for frame in 3:await process_frame
		assert(d.camera.current and d.on_foot and d.visible and not paused)
		assert(d.street_details.root.get_child_count()>18)
		var canopies=d.street_details.awnings
		assert(canopies.count==[2,4,10,8,10,12,12][d.town_rank])
		for j in canopies.count:
			var canopy=d.street_details.root.get_node("MarketCanopy"+str(j))
			assert(canopy.mesh==canopies.shape() and canopy.is_visible_in_tree())
			assert(canopy.material_override.get_shader_parameter("style")==float(canopies.style))
		roofs+=canopies.count
		styles[canopies.style]=true
		if d.households.village_world!=null:
			var rooms=preload("res://atlas/village_street.gd").HOUSE_ROOMS
			var world=d.households.village_world.state
			for house in rooms:
				var site=rooms[house]
				var board=d.get_node("RoomPlaque_"+site)
				var front:Transform3D=d.households.public_sites[site]
				assert(board.text=="%s · %s" % [world.households[house].name,world.places[site]])
				assert(board.billboard==BaseMaterial3D.BILLBOARD_DISABLED)
				assert(board.basis.z.dot(front.basis.z)>.999)
				assert(absf((front.affine_inverse()*board.position).x)<.001)
			for child in d.get_children():
				if child is Label3D:assert(child.text!="村舍")
		var ends=d.get_node("RoofEnds")
		var tile_count=0
		for cell in ends.get_children():
			assert(cell.multimesh.mesh==preload("res://atlas/roof_ends.gd").shape())
			assert(cell.visibility_range_end==31. and cell.material_override in d.exposed_surfaces)
			assert(cell.material_override.get_shader_parameter("surface_kind")==10)
			motifs[cell.material_override.get_shader_parameter("petals")]=true
			tile_count+=cell.multimesh.instance_count
		assert(tile_count==ends.get_meta("tile_count") and tile_count>100)
		tile_total+=tile_count
		assert(d.street_details.wicks.size()>0 and d.street_details.lights.size()==6)
		assert(root.find_child("Luoyang",true,false)==null)
		assert(d.town_name==cities[i][0])
		var count=0
		for r in d.households.street_evening.routines:
			if r.has("visual") and r.visual.get("active",false) and r.row[0].visible:
				verify_actor(r.visual.model)
				if r.load_prop!=null and r.load_prop.visible:
					assert(r.baskets.is_visible_in_tree() and r.baskets.hooks.size()==2)
					for node in r.load_prop.get_children():assert(node.visible==(node==r.baskets))
					for hook in r.baskets.hooks:
						assert(hook.global_transform.is_finite() and hook.global_basis.determinant()>.8)
				count+=1
		for resident in d.households.residents.values():
			if resident.high_detail and resident.visible:
				verify_actor(resident.near_body)
				count+=1
		assert(count>0,d.town_name+" has no detailed residents")
		if not output.is_empty():
			await RenderingServer.frame_post_draw
			var file=output.path_join(d.town_name+".jpg")
			assert(root.get_texture().get_image().save_jpg(file,.935)==OK)
		print("ACTIVE ",i," ",d.town_name," near ",count," meshes ",d.street_details.root.get_child_count())
		d.leave()
		await process_frame
		await process_frame
		assert(atlas.district==null and atlas.cam.current)
	print("Ceramic eaves ",tile_total," motifs ",motifs.keys())
	if indices.size()==cities.size():assert(motifs.size()==4)
	print("PASS live districts ",indices.size()," awnings ",roofs," styles ",styles.size())
	quit()
